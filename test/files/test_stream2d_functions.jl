# ORIGINAL: white-box rows for the pl-stream.c functions ported by STREAM2-D (src/os/pl-stream.jl); upstream tests its streams through Prolog (tests/files).
# test/files/test_stream2d_functions.jl — Sread_pipe, Swrite_pipe, Scontrol_file, Sclosehook, run_close_hooks, S__close(s, flags)
# (the upstream-filter refusal, the close hooks, Sclose(s) == S__close(s, 0)), Sgcclose, unallocStream, Sopen_iri_or_file.
# THE EXPECTED VALUES are hand-written from pl-stream.c as read in ~/dev-zone/swipl-devel (the line of each C function is in
# the testset's name; the checkout's HEAD was cf6960c295 when this was written, the pin is 18168e629eab: the function texts were not
# diffed against the pin). swipl is not asked: a row calls a C function with its C arguments and reads its C result, the
# hook calls and the stream's fields, which a Prolog query does not see. A value marked "GUESS" is what the Julia IO does
# where C's `read(2)` or `fstat(2)` would answer in a way the Julia IO cannot show; it is pinned as the port's choice.
# TERM TYPES PER CHUNK: REFERENCE — the stream layer's functions over no term (src/os/pl-stream.jl); every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test, LogicKernel
const LK = LogicKernel

"A buffer stream with room for `n` bytes (output)."
_s2d_buf(n::Int=8)::LK.IOSTREAM = LK.Sopen_buffer(zeros(UInt8, n), n)

@testset "Sread_pipe (pl-stream.c:3995): what is there, at most `size`; 0 at the end; a closed IO is -1" begin
    buf = zeros(UInt8, 8)
    h = LK.Sjulia_io(IOBuffer("abc"), false)
    @test LK.Sread_pipe(h, buf, 1, 8) == 3                # asked for 8, three there: read(2) answers 3
    @test buf[1:3] == UInt8[0x61, 0x62, 0x63]
    @test LK.Sread_pipe(h, buf, 1, 8) == 0                # the end
    h2 = LK.Sjulia_io(IOBuffer("abcdef"), false)
    @test LK.Sread_pipe(h2, buf, 4, 2) == 2               # `size` limits, `from` is where the bytes go
    @test buf[4:5] == UInt8[0x61, 0x62]
    @test buf[6] == 0x00                                  # beyond the two bytes: untouched
    @test LK.Sread_pipe(h2, buf, 1, 0) == 0               # GUESS: read(fd, buf, 0) is 0
    c = IOBuffer("abc")
    close(c)
    @test LK.Sread_pipe(LK.Sjulia_io(c, false), buf, 1, 8) == -1   # EBADF
    # a real pipe: a partial read answers what the writer sent, it does not wait for `size` bytes (Sread_julia_io does)
    p = Base.Pipe()
    Base.link_pipe!(p)
    wr = LK.Sjulia_io(p.in, false)
    rd = LK.Sjulia_io(p.out, false)
    @test LK.Swrite_pipe(wr, UInt8[0x61, 0x62], 1, 2) == 2
    fill!(buf, 0x00)
    @test LK.Sread_pipe(rd, buf, 3, 6) == 2               # the six bytes `buf` has from the third on
    @test buf == UInt8[0, 0, 0x61, 0x62, 0, 0, 0, 0]
    close(p.in)
    @test LK.Sread_pipe(rd, buf, 1, 8) == 0               # the writer is gone: the end
    close(p.out)
    @test LK.Sread_pipe(rd, buf, 1, 8) == -1
end

@testset "Swrite_pipe (pl-stream.c:4007): the count; a closed IO is -1" begin
    w = IOBuffer()
    h = LK.Sjulia_io(w, false)
    @test LK.Swrite_pipe(h, UInt8[0x7a, 0x61, 0x62, 0x63], 2, 3) == 3     # from index 2, three bytes
    @test String(take!(w)) == "abc"
    @test LK.Swrite_pipe(h, UInt8[0x61], 1, 0) == 0
    close(w)
    @test LK.Swrite_pipe(h, UInt8[0x61], 1, 1) == -1       # EBADF
end

@testset "Scontrol_file (pl-stream.c:3433): GETSIZE, SETENCODING, FLUSHOUTPUT, GETFILENO, the rest" begin
    mktemp() do path, f
        write(f, "hello")
        close(f)
        open(path) do file
            h = LK.Sjulia_io(file, false)
            arg = Ref(Int64(-1))
            @test LK.Scontrol_file(h, LK.SIO_GETSIZE, arg) == 0     # fstat's st_size
            @test arg[] == 5
            arg = Ref(Int64(-1))
            @test LK.Scontrol_file(h, LK.SIO_GETFILENO, arg) == 0   # `*p = fd`
            @test arg[] == Int64(Base.cconvert(Cint, Base.fd(file)))
            @test arg[] > 2
        end
    end
    h = LK.Sjulia_io(IOBuffer("hello"), false)
    arg = Ref(Int64(-1))
    @test LK.Scontrol_file(h, LK.SIO_GETSIZE, arg) == -1            # GUESS: a buffer has no fstat
    @test arg[] == -1
    @test LK.Scontrol_file(h, LK.SIO_GETFILENO, arg) == -1          # GUESS: a buffer has no descriptor
    @test arg[] == -1
    @test LK.Scontrol_file(h, LK.SIO_SETENCODING, arg) == 0
    @test LK.Scontrol_file(h, LK.SIO_FLUSHOUTPUT, arg) == 0
    @test LK.Scontrol_file(h, 99, arg) == -1                        # `default:`
    @test arg[] == -1
end

# the closure of a stream's close hook is a caller's struct (`IOSTREAM.closure` holds an `AbstractCloseClosure`)
struct _S2dClosure <: LK.AbstractCloseClosure
    name::String
end

# S13AY: initIO registers the close hook of pl-file.c (`LK._freeStream_hook`), so a process that built an engine holds it: the file
# starts from an empty list (its counts are of its own hooks) and puts the process's hooks back at its end.
_s2d_saved_hooks = copy(LK.close_hooks)
empty!(LK.close_hooks)

@testset "Sclosehook, run_close_hooks (pl-stream.c:4617-4640): both called, newest first, the stream still open" begin
    seen = Tuple{Symbol, Int}[]
    h1 = s -> push!(seen, (:first, s.magic))
    h2 = s -> push!(seen, (:second, s.magic))
    try
        @test LK.Sclosehook(h1) == 0
        @test LK.Sclosehook(h2) == 0
        @test length(LK.close_hooks) == 2
        s = _s2d_buf()
        @test LK.Sclose(s) == 0
        # `close_hooks` is a list whose head is the hook registered last; each is called with the stream before its magic changes
        @test seen == [(:second, LK.SIO_MAGIC), (:first, LK.SIO_MAGIC)]
        @test s.magic == LK.SIO_CMAGIC
        # a second close finds the stream closed: no hook runs again
        @test LK.Sclose(s) == -1
        @test length(seen) == 2
        # a second stream is a second round
        @test LK.Sclose(_s2d_buf()) == 0
        @test length(seen) == 4
    finally
        empty!(LK.close_hooks)
    end
    # the stream's own hook: called with `closure`, once, BEFORE the registered ones, then cleared
    calls = Any[]
    order = Symbol[]
    own = x -> (push!(calls, x); push!(order, :own))
    reg = s -> push!(order, :registered)
    try
        LK.Sclosehook(reg)
        t = _s2d_buf()
        t.close_hook = Ref{Function}(own)
        t.closure = Ref{LK.AbstractCloseClosure}(_S2dClosure("the closure"))
        @test LK.Sclose(t) == 0
        @test calls == Any[_S2dClosure("the closure")]
        @test order == [:own, :registered]
        @test t.close_hook === nothing
    finally
        empty!(LK.close_hooks)
    end
    # nothing registered: closing is the plain close
    @test isempty(LK.close_hooks)
    @test LK.Sclose(_s2d_buf()) == 0
    # run_close_hooks by itself: the hooks run, the stream is not closed
    u = _s2d_buf()
    n = Ref(0)
    u.close_hook = Ref{Function}(_ -> (n[] += 1))
    @test LK.run_close_hooks(u) === nothing          # a NULL closure (`nothing`) is what the hook gets
    @test n[] == 1
    @test u.close_hook === nothing
    @test u.magic == LK.SIO_MAGIC
    @test LK.run_close_hooks(u) === nothing               # its own hook was cleared: not called again
    @test n[] == 1
end

@testset "S__close (pl-stream.c:2277): the upstream filter refuses; flags; recursion; Sclose(s) == S__close(s, 0)" begin
    hooked = Ref(0)
    try
        LK.Sclosehook(s -> (hooked[] += 1))
        s = _s2d_buf()
        up = _s2d_buf()
        s.upstream = up
        @test LK.Sclose(s) == -1
        @test (s.flags & LK.SIO_FERR) != 0
        @test s.message == "Locked by upstream filter"
        @test s.magic == LK.SIO_MAGIC                      # still open: refused before anything is done
        @test (s.flags & LK.SIO_CLOSING) == 0
        @test hooked[] == 0                                # no close hook ran
        @test LK.S__close(s, LK.SIO_CLOSE_FORCE) == -1     # the flags do not lift the refusal
        @test s.magic == LK.SIO_MAGIC
        @test hooked[] == 0
        s.upstream = nothing                               # the filter gone: the close goes through, once
        @test LK.S__close(s, 0) == 0
        @test s.magic == LK.SIO_CMAGIC
        @test hooked[] == 1
        # recursive: a stream already closing answers 0 and does nothing
        r = _s2d_buf()
        r.flags |= LK.SIO_CLOSING
        @test LK.S__close(r, 0) == 0
        @test r.magic == LK.SIO_MAGIC
        @test hooked[] == 1
        # already closed
        @test LK.S__close(s, 0) == -1
        @test hooked[] == 1
        # Sclose(s) is S__close(s, 0): the same result and the same state on two equal streams
        a = _s2d_buf()
        b = _s2d_buf()
        @test LK.Sclose(a) == LK.S__close(b, 0) == 0
        @test (a.magic, a.flags, a.message, a.erased) ==
            (b.magic, b.flags, b.message, b.erased)
        @test a.erased && b.erased                         # 10.1.21: `s->erased = true` whether a reference is held or not
        @test hooked[] == 3
        # a reference held: the stream is `erased` as it closes (`s->erased = true`)
        k = _s2d_buf()
        LK.Sreference(k)
        @test LK.S__close(k, 0) == 0
        @test k.erased
        @test hooked[] == 4
    finally
        empty!(LK.close_hooks)
    end
end

@testset "Sgcclose (pl-stream.c:2357): S__close with SIO_CLOSE_GC or-ed in; the result is Sclose's" begin
    @test LK.SIO_CLOSE_GC == 0x4                           # pl-stream.c:2255
    @test (LK.SIO_CLOSE_TRYLOCK, LK.SIO_CLOSE_FORCE) == (0x1, 0x2)   # SWI-Stream.h:370-371
    hooked = Ref(0)
    try
        LK.Sclosehook(s -> (hooked[] += 1))
        for flags in (
            0,
            LK.SIO_CLOSE_TRYLOCK,
            LK.SIO_CLOSE_FORCE,
            LK.SIO_CLOSE_TRYLOCK | LK.SIO_CLOSE_FORCE
        )
            s = _s2d_buf()
            before = hooked[]
            @test LK.Sgcclose(s, flags) == 0
            @test s.magic == LK.SIO_CMAGIC
            @test hooked[] == before + 1                   # the hooks run for a garbage collector's close too
            @test LK.Sgcclose(s, flags) == -1              # closed already
            @test hooked[] == before + 1
        end
        # the refusal holds for it too
        u = _s2d_buf()
        u.upstream = _s2d_buf()
        before = hooked[]
        @test LK.Sgcclose(u, 0) == -1
        @test u.magic == LK.SIO_MAGIC
        @test hooked[] == before
    finally
        empty!(LK.close_hooks)
    end
end

@testset "unallocStream (pl-stream.c:2224): a warning for a stream Prolog still holds; false for a static one" begin
    s = _s2d_buf()
    err = IOBuffer()
    @test LK.unallocStream(s, err) == true                 # `PL_free(s)`: it would have been freed
    @test isempty(take!(err))                              # context 0: no warning
    @test LK.unallocStream(s) == true                      # the stderr form: context 0 writes nothing
    s.context = 3
    @test LK.unallocStream(s, err) == true
    @test occursin(
        r"^WARNING: unallocStream\(\): stream 0x[0-9a-f]+ has context\?\?\n$",
        String(take!(err))
    )  # SYNC 11.0.4: 244c67ec1
    s.context = 0
    s.flags |= LK.SIO_STATIC
    @test LK.unallocStream(s, err) == false                # a static stream is not freed
    @test isempty(take!(err))
    s.context = 3
    @test LK.unallocStream(s, err) == false                # the warning does not depend on SIO_STATIC
    @test occursin(
        r"^WARNING: unallocStream\(\): stream 0x[0-9a-f]+ has context\?\?\n$",
        String(take!(err))
    )  # SYNC 11.0.4: 244c67ec1
    # closing does not call it: the kernel's closers clear `context` after Sclose (the port's DIVERGES): context is kept
    t = _s2d_buf()
    t.context = 5
    @test LK.Sclose(t) == 0
    @test t.context == 5
end

@testset "Sopen_iri_or_file (pl-stream.c:3788): a plain path is Sopen_file; an IRI goes to the hook, `how[1:]` adjusts" begin
    asked = Tuple{String, Symbol}[]
    function mk(path::String, mname::Symbol)::Union{Nothing, LK.IOSTREAM}
        push!(asked, (path, mname))
        s = LK.Sopen_julia_io(IOBuffer("x"), "r", false)::LK.IOSTREAM
        s.newline = LK.SIO_NL_DOS
        return s
    end
    # a plain path: Sopen_file's answer, the hook is not called
    mktemp() do path, f
        close(f)
        s, e = LK.Sopen_iri_or_file(path, "r", mk)
        @test e == 0
        @test s isa LK.IOSTREAM
        @test (s.flags & LK.SIO_INPUT) != 0
        @test LK.Sclose(s) == 0
        T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
        ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
        s2, e2 = LK.Sopen_iri_or_file(ld, path, "r")       # the form with the engine's own hook
        @test e2 == 0 && s2 isa LK.IOSTREAM
        @test LK.Sclose(s2) == 0
    end
    @test isempty(asked)
    @test LK.Sopen_iri_or_file("/no-such-directory-stream2d/x", "r", mk) ==
        LK.Sopen_file("/no-such-directory-stream2d/x", "r")
    @test LK.Sopen_iri_or_file("/no-such-directory-stream2d/x", "r", mk) ==
        (nothing, LK.ENOENT)
    # one letter before "://" is not an IRI (file_name_is_iri: two letters at least)
    LK.Sopen_iri_or_file("c://stream2d-none", "r", mk)
    @test isempty(asked)
    # an IRI: the hook decides; `how[1] == 'r'` is :read, anything else :write
    s, e = LK.Sopen_iri_or_file("http://example/x", "r", mk)
    @test e == 0
    @test asked == [("http://example/x", :read)]
    @test s.newline == LK.SIO_NL_DOS                       # the hook's stream, untouched by a plain "r"
    @test (s.flags & LK.SIO_TEXT) != 0
    @test (s.flags & LK.SIO_RECORDPOS) != 0 && s.position !== nothing
    s, _ = LK.Sopen_iri_or_file("http://example/x", "w", mk)
    @test asked[end] == ("http://example/x", :write)
    s, _ = LK.Sopen_iri_or_file("http://example/x", "a", mk)
    @test asked[end][2] == :write                          # "a" is not 'r'
    s, _ = LK.Sopen_iri_or_file("http://example/x", "u", mk)
    @test asked[end][2] == :write
    # 'b': binary (no SIO_TEXT, octets, POSIX newline); the position stays
    s, e = LK.Sopen_iri_or_file("http://example/x", "rb", mk)
    @test e == 0
    @test (s.flags & LK.SIO_TEXT) == 0
    @test s.encoding == LK.ENC_OCTET
    @test s.newline == LK.SIO_NL_POSIX
    @test (s.flags & LK.SIO_RECORDPOS) != 0 && s.position !== nothing
    # 'r': no position record; the text flags stay
    s, _ = LK.Sopen_iri_or_file("http://example/x", "rr", mk)
    @test (s.flags & LK.SIO_RECORDPOS) == 0
    @test s.position === nothing
    @test (s.flags & LK.SIO_TEXT) != 0
    @test s.encoding == LK.ENC_UTF8
    @test s.newline == LK.SIO_NL_DOS
    # both, in either order; the first character of `how` is the mode and not looked at as an option
    for how in ("rbr", "rrb")
        s, _ = LK.Sopen_iri_or_file("http://example/x", how, mk)
        @test (s.flags & (LK.SIO_TEXT | LK.SIO_RECORDPOS)) == 0
        @test s.position === nothing
        @test s.encoding == LK.ENC_OCTET
        @test s.newline == LK.SIO_NL_POSIX
    end
    s, _ = LK.Sopen_iri_or_file("http://example/x", "bb", mk)    # `&how[1]`: the 'b' at index 0 is the mode, the second one an option
    @test (s.flags & LK.SIO_TEXT) == 0
    s, _ = LK.Sopen_iri_or_file("http://example/x", "wm", mk)    # an unknown option character changes nothing
    @test (s.flags & LK.SIO_TEXT) != 0 && s.newline == LK.SIO_NL_DOS
    # a hook that does not open it: NULL, errno untouched (here 0)
    @test LK.Sopen_iri_or_file("http://example/y", "r", (p, m) -> nothing) == (nothing, 0)
end

# S13AY: the process's hooks (the close hook of pl-file.c among them) come back for the files that run after this one
append!(empty!(LK.close_hooks), _s2d_saved_hooks)
