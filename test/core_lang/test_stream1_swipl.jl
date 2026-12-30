# ORIGINAL: STREAM1's gate: the close hooks of pl-stream.c (src/os/pl-stream.jl), swipl-devel 18168e629eab.
# test/core_lang/test_stream1_swipl.jl — STRYLOCK, unallocStream, Sclosehook, run_close_hooks, Scleanup (and the close hooks' place in S__close).
#   * EXPECTED VALUES: none of these is reachable from a predicate (swipl 10.1.20 cannot be asked: the close hooks are a C registry, `Sclosehook` is
#     called by pl-file.c's `initIO` for `freeStream` only), so every value is derived from the C at the pin (src/os/pl-stream.c: STRYLOCK 149-161
#     (the `#else` arm), unallocStream 2224-2243, S__close 2262-2330 (`run_close_hooks(s)` runs BEFORE `s->magic = SIO_CMAGIC`), run_close_hooks
#     4599-4609 (the stream's own hook, then the list, newest first), Sclosehook 4611-4622, Scleanup 4646-4680).
#   * LEFT OUT here: Svfscanf (`#if 0` in the C), print_trace (glibc backtrace), poll and S__wait (fd and timeouts), Swinhandle and the
#     other Swin* and win_isatty (Windows), SinitStreams (marked on `_std_stream`, src/os/pl-file.jl: its arms are `initIO`'s).
#   * `close_hooks` is the process's registry, as upstream's: every testset starts and ends with `Scleanup`.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _S1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and a local data of it."
function _s1_dbs()
    gd = LK.PL_global_data{_S1T}()
    ld = LK.PL_local_data{_S1T}(gd)
    return gd, ld
end

"A fresh input stream over the bytes of `text`."
_s1_in(text::String) = LK.Sopen_string(Vector{UInt8}(text), -1, "r")::LK.IOSTREAM
"A fresh output stream over a buffer of 16 bytes."
_s1_out() = LK.Sopen_string(zeros(UInt8, 16), 16, "w")::LK.IOSTREAM

"`f()` with an empty hook registry before and after."
function _s1_clean(f)
    LK.Scleanup()
    try
        return f()
    finally
        LK.Scleanup()
    end
end

@testset "STRYLOCK" begin
    s = _s1_in("a")
    # no mutex: upstream's `#else` arm `(true)`; the lock is taken whatever the state of the stream
    @test LK.STRYLOCK(s) === true
    @test LK.Sclose(s) == 0
    @test LK.STRYLOCK(s) === true            # a closed stream as well: the macro looks at nothing
end

@testset "unallocStream" begin
    s = _s1_in("a")
    io = IOBuffer()
    @test LK.unallocStream(s, io) === true   # not SIO_STATIC: upstream frees it
    @test isempty(take!(io))                 # no context: no warning
    s.context = 3                            # a stream Prolog still knows
    @test LK.unallocStream(s, io) === true
    # the C: Sdprintf("WARNING: unallocStream(): stream %p has context??\n", s) (SYNC 11.0.4: 244c67ec1)
    @test occursin(
        r"^WARNING: unallocStream\(\): stream 0x[0-9a-f]+ has context\?\?\n$",
        String(take!(io))
    )
    @test s.context == 3                     # the function clears nothing
    s.flags |= LK.SIO_STATIC                 # `if ( !(s->flags & SIO_STATIC) ) PL_free(s)`
    s.context = 0
    @test LK.unallocStream(s, io) === false
    @test isempty(take!(io))
end

@testset "Sclosehook, run_close_hooks, S__close" begin
    _s1_clean() do
        @test isempty(LK.close_hooks)
        log = Tuple{Symbol, Any, Int}[]
        h1(s) = push!(log, (:h1, s, s.magic))
        h2(s) = push!(log, (:h2, s, s.magic))
        @test LK.Sclosehook(h1) == 0
        @test length(LK.close_hooks) == 1
        s = _s1_in("abc")
        @test LK.Sclose(s) == 0
        @test length(log) == 1
        @test log[1][1] === :h1
        @test log[1][2] === s
        @test log[1][3] == LK.SIO_MAGIC       # S__close runs the hooks before it marks the stream closed
        @test s.magic == LK.SIO_CMAGIC

        # newest first (upstream conses at the head of the list)
        @test LK.Sclosehook(h2) == 0
        @test length(LK.close_hooks) == 2
        empty!(log)
        t = _s1_out()
        # -1 for every string stream opened with "w": S__removebuf sets bufp and limitp to NULL before the close function runs,
        # and Sclose_string asks `bufp < limitp` (pl-stream.c); the hooks run all the same
        @test LK.Sclose(t) == -1
        @test [e[1] for e in log] == [:h2, :h1]
        @test all(e -> e[2] === t, log)

        # a stream already closed: S__close answers -1 at its first test, the hooks do not run again
        empty!(log)
        @test LK.Sclose(t) == -1
        @test isempty(log)

        # both hooks, called for every stream closed
        for _ in 1:3
            LK.Sclose(_s1_in("x"))
        end
        @test length(log) == 6                # two hooks, three streams
    end
end

@testset "the stream's own close hook" begin
    _s1_clean() do
        log = Symbol[]
        LK.Sclosehook(s -> push!(log, :registered))
        s = _s1_in("abc")
        s.close_hook = Ref{Function}(_ -> push!(log, :own))
        @test LK.IOSTREAM().close_hook === nothing   # a new stream has none (`close_hook` NULL)
        @test LK.Sclose(s) == 0
        @test log == [:own, :registered]              # the stream's own first, then the list
        @test s.close_hook === nothing                # `s->close_hook = NULL` once it has run

        # a stream without one: the list only
        empty!(log)
        @test LK.Sclose(_s1_in("def")) == 0
        @test log == [:registered]

        # run_close_hooks by itself: the own hook is called once
        empty!(log)
        u = _s1_in("g")
        u.close_hook = Ref{Function}(_ -> push!(log, :own))
        @test LK.run_close_hooks(u) === nothing
        @test LK.run_close_hooks(u) === nothing
        @test log == [:own, :registered, :registered]
        @test u.magic == LK.SIO_MAGIC                 # run_close_hooks closes nothing
    end
end

@testset "a hook that registers a hook" begin
    _s1_clean() do
        log = Symbol[]
        late(s) = push!(log, :late)
        LK.Sclosehook(s -> (push!(log, :early); LK.Sclosehook(late)))
        @test LK.Sclose(_s1_in("a")) == 0
        # the new hook is at the head of upstream's list, which the loop has passed
        @test log == [:early]
        empty!(log)
        @test LK.Sclose(_s1_in("b")) == 0
        @test log == [:late, :early]                  # and it is the newest for the next stream
    end
end

@testset "Scleanup" begin
    LK.Scleanup()
    log = Int[]
    LK.Sclosehook(s -> push!(log, 1))
    LK.Sclosehook(s -> push!(log, 2))
    @test length(LK.close_hooks) == 2
    @test LK.Scleanup() === nothing
    @test isempty(LK.close_hooks)
    @test LK.Sclose(_s1_in("a")) == 0
    @test isempty(log)                                # nothing is called after the cleanup
    @test LK.Scleanup() === nothing                   # twice is fine (`close_hooks = NULL`)
    # a hook registered after the cleanup is the only one
    LK.Sclosehook(s -> push!(log, 3))
    LK.Sclose(_s1_in("b"))
    @test log == [3]
    LK.Scleanup()
end

@testset "the kernel's closers run the hooks, then freeStream" begin
    _s1_clean() do
        gd, ld = _s1_dbs()
        seen = Tuple{Int, Bool}[]
        # the hook sees the stream still in the database's table: freeStream runs after Sclose
        s = _s1_out()
        ctx = LK.getStreamContext(gd, s)
        @test ctx > 0
        LK.Sclosehook(x -> x === s && push!(seen, (x.context, gd.stream_table[ctx] === s)))
        @test !LK.closeStream(ld, s)                  # (Sclose is -1 for a string stream opened with "w", as above)
        @test seen == [(ctx, true)]
        @test gd.stream_table[ctx] === nothing        # freeStream: the entry is gone
        # do_close with force takes the same road
        t = _s1_out()
        ctx2 = LK.getStreamContext(gd, t)
        empty!(seen)
        LK.Sclosehook(x -> x === t && push!(seen, (x.context, gd.stream_table[ctx2] === t)))
        @test LK.do_close(ld, t, true)
        @test seen == [(ctx2, true)]
        @test gd.stream_table[ctx2] === nothing
        # freeStream took the context away (the C sets it to NULL; here `context_closed`, swipl-devel 964abee0d): unallocStream is silent
        io = IOBuffer()
        @test s.context_closed
        @test LK.unallocStream(s, io) === true
        @test isempty(take!(io))
    end
end
