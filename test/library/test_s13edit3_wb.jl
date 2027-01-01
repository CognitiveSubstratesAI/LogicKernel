# ORIGINAL: S13EDIT4 — the refusals and the DIVERGES lines of packages/libedit/libedit4pl.jl, and the predicates that need no
# terminal. Values of el_version/1, el_history_encoded/2 and the errors are from /usr/local/bin/swipl, library(editline). That
# swipl is 10.1.12, not the pinned 10.1.20, and links the bundled libedit fork.
# TERM TYPES PER CHUNK: ALL — packages/libedit/libedit4pl.jl, included by src/LogicKernel.jl
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _E3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _e3_engine()
    gd = LK.setupProlog(_E3)
    ld = LK.PL_local_data{_E3}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"`n` consecutive term references, each made from its Prolog text (`nothing`: left a variable)."
function _e3_terms(ld, texts::Union{Nothing, String}...)
    t = LK.PL_new_term_refs(ld, length(texts))
    for (i, s) in enumerate(texts)
        s === nothing && continue
        b = Vector{UInt8}(s)
        @assert LK.PL_put_term_from_chars(
            ld, t + i - 1, LK.CVT_EXCEPTION | LK.REP_UTF8, length(b), b)
    end
    return t
end

"A context as `el_wrap` leaves it, over /dev/null and the system libedit, on file number `fd`."
function _e3_wrap(gd, fd::Int)
    ctx = LK.alloc_context(gd, fd)
    f = [@ccall(fopen("/dev/null"::Cstring, "r+"::Cstring)::Ptr{Cvoid}) for _ in 1:3]
    ctx.el = @ccall LK.libedit.el_init(
        "s13edit3"::Cstring, f[1]::Ptr{Cvoid}, f[2]::Ptr{Cvoid}, f[3]::Ptr{Cvoid}
    )::Ptr{Cvoid}
    ctx.history = @ccall LK.libedit.history_init()::Ptr{Cvoid}
    return ctx
end

_e3_call(f, ld, t, n) =
    f(ld, t, n, LK.foreign_context{_E3}(LK.FRG_FIRST_CALL, UInt(0), nothing))

"The name and arity of the formal of the pending `error(Formal, _)`, and the term reference holding it."
function _e3_formal(ld)
    f = LK.PL_new_term_ref(ld)
    @assert LK.PL_get_arg(ld, 1, ld.exception_term, f)
    name, arity = LK.PL_get_name_arity(ld, f)
    return name, arity, f
end

"Whether argument `i` of `t` is the atom `a`."
function _e3_is_arg(ld, t, i::Int, a::Symbol)
    x = LK.PL_new_term_ref(ld)
    @assert LK.PL_get_arg(ld, i, t, x)
    na = LK.PL_get_name_arity(ld, x)
    return na !== nothing && lk_eq(na[1], LK.mk_sym(_E3, a)) && na[2] == 0
end

"`user_error` of `ld` turned into memory, and `bootsession` set so a warning is written there; returns the text so far."
function _e3_capture_user_error(gd, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    gd.bootsession = true                                 # no print_message/2 in this engine
    return () -> begin
        LK.Sflush(s)
        bufp[] === nothing ? "" : String(bufp[][1:sizep[]])
    end
end

@testset "el_set wordchars and attrs: a silent FALSE, as upstream's SYSTEM_LIBEDIT build" begin
    gd, ld = _e3_engine()
    text = _e3_capture_user_error(gd, ld)
    LK.alloc_context(gd, 4713)
    set(option) = _e3_call(LK.pl_el_set2_va, ld, _e3_terms(ld, "4713", option), 2)
    for option in ("wordchars(\"_\")", "attrs('', '')", "attrs('')", "nosuch")
        @test set(option) == LK.FFALSE
    end
    @test text() == ""
    @test ld.exception_term == 0                          # `ignore/1` in el_wrap/1 goes on
end

@testset "the system library is looked for, and named when missing (DIVERGES)" begin
    _, ld = _e3_engine()
    @test LK.el_find_library(ld, LK.libedit)
    @test ld.exception_term == 0
    @test !LK.el_find_library(ld, "libedit_s13edit4_absent.so.2")
    name, arity, f = _e3_formal(ld)
    @test lk_eq(name, LK.mk_sym(_E3, :shared_object)) && arity == 2
    @test _e3_is_arg(ld, f, 1, :open)
    msg = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 2, f, msg)
    text = String(copy(Vector{UInt8}(LK.PL_get_chars(ld, msg, LK.CVT_ATOM))))
    @test startswith(
        text, "library(editline) needs the system library libedit_s13edit4_absent.so.2: "
    )
end

@testset "el_version/1 (the system library's histedit.h numbers)" begin
    _, ld = _e3_engine()
    t = _e3_terms(ld, nothing)
    @test _e3_call(LK.pl_el_version1_va, ld, t, 1) == LK.FTRUE
    @test LK.PL_get_integer(ld, t) == 21100
end

"""
Whether the system libedit saves a history to a stream without a file number. Ubuntu 24.04's answers -1 and writes
nothing (probably its fchmod(2) of the file); `el_history_encoded/2` then fails, by the C as here.
"""
function _e3_saves_to_memory()::Bool
    hist = @ccall LK.libedit.history_init()::Ptr{Cvoid}
    ev = Ref(LK.HistEvent(0, C_NULL))
    LK.el_history_int(hist, ev, LK.H_SETSIZE, 1)
    LK.el_history_str(hist, ev, LK.H_ENTER, Vector{UInt8}("a"))
    es = Ref{Ptr{UInt8}}(C_NULL)
    len = Ref{Csize_t}(0)
    rc = GC.@preserve es len begin
        fd = @ccall open_memstream(es::Ref{Ptr{UInt8}}, len::Ref{Csize_t})::Ptr{Cvoid}
        r = @ccall LK.libedit.history(
            hist::Ptr{Cvoid}, ev::Ref{LK.HistEvent}; LK.H_SAVE_FP::Cint, fd::Ptr{Cvoid}
        )::Cint
        @ccall fclose(fd::Ptr{Cvoid})::Cint
        r
    end
    Libc.free(es[])
    @ccall LK.libedit.history_end(hist::Ptr{Cvoid})::Cvoid
    return rc != -1
end

@testset "el_history_encoded/2" begin
    _, ld = _e3_engine()
    function encoded(text)
        t = _e3_terms(ld, text, nothing)
        @test _e3_call(LK.pl_el_history_encoded2_va, ld, t, 2) == LK.FTRUE
        return Vector{UInt8}(LK.PL_get_chars(ld, t + 1, LK.CVT_STRING))
    end
    if _e3_saves_to_memory()
        @test encoded("'a b\\\\c'") == Vector{UInt8}("a\\040b\\134c\n")
        @test encoded("\"s t\"") == Vector{UInt8}("s\\040t\n")
    else
        t = _e3_terms(ld, "'a b'", nothing)
        @test _e3_call(LK.pl_el_history_encoded2_va, ld, t, 2) == LK.FFALSE
        @test ld.exception_term == 0
    end
    t = _e3_terms(ld, "f(x)", nothing)
    @test _e3_call(LK.pl_el_history_encoded2_va, ld, t, 2) == LK.FFALSE
    name, arity, f = _e3_formal(ld)
    @test lk_eq(name, LK.mk_sym(_E3, :type_error)) && arity == 2
    @test _e3_is_arg(ld, f, 1, :string)
end

@testset "a stream that is not wrapped" begin
    _, ld = _e3_engine()
    t = _e3_terms(ld, "user_input")
    @test _e3_call(LK.pl_is_wrapped1_va, ld, t, 1) == LK.FFALSE
    @test ld.exception_term == 0
    @test _e3_call(LK.pl_unwrap1_va, ld, t, 1) == LK.FFALSE
    name, arity, f = _e3_formal(ld)
    @test lk_eq(name, LK.mk_sym(_E3, :domain_error)) && arity == 2
    @test _e3_is_arg(ld, f, 1, :libedit_input)
    @test _e3_is_arg(ld, f, 2, :user_input)
end

@testset "the registered predicates (libedit4pl.c install_libedit4pl)" begin
    @test [(e.predicate_name, e.arity) for e in LK.libedit4pl_extension] == [
        ("el_wrap", 5), ("el_wrapped", 1), ("el_unwrap", 1), ("el_source", 2),
        ("el_addfn", 4), ("el_bind", 2), ("el_set", 2), ("el_get", 2), ("el_cursor", 2),
        ("el_line", 2), ("el_insertstr", 2), ("el_deletestr", 2), ("el_add_history", 2),
        ("el_write_history", 2), ("el_read_history", 2), ("el_history_events", 2),
        ("el_history", 2), ("el_getc", 2), ("el_push", 2), ("el_editmode", 2),
        ("el_version", 1), ("el_history_encoded", 2)]
    @test LK.q0_action(LK.mk_sym(_E3, :first)) == LK.H_FIRST
    @test LK.q0_action(LK.mk_sym(_E3, :nosuch)) === nothing
end

@testset "do_read answers EINTR when a signal waits, and the character else" begin
    gd, ld = _e3_engine()
    ctx = _e3_wrap(gd, 4714)
    fds = zeros(Cint, 2)
    @test (@ccall pipe(fds::Ptr{Cint})::Cint) == 0
    buf = zeros(UInt8, 4)
    oreader = ctx.reader
    ctx.sig_no = 0
    GC.@preserve buf begin
        @atomic ld.gc.sig_pending = 1                           # a Prolog signal: upstream's `read` ends with EINTR
        @test LK.do_read(ld, ctx, Int(fds[1]), pointer(buf), 4) == -1
        @test Libc.errno() == LK.EL_EINTR
        @atomic ld.gc.sig_pending = 0
        # no signal: several slices pass, nothing is painted and the wait goes on until there is a character
        ctx.line_hidden = true
        # (another process writes it: no Julia task runs while `do_read` waits)
        late = @ccall popen("sleep 0.35; printf y"::Cstring, "r"::Cstring)::Ptr{Cvoid}
        fd = Int(@ccall fileno(late::Ptr{Cvoid})::Cint)
        @test LK.do_read(ld, ctx, fd, pointer(buf), 4) == 1
        @test buf[1] == UInt8('y')
        @test ctx.line_hidden
        @ccall pclose(late::Ptr{Cvoid})::Cint
        @test (@ccall write(fds[2]::Cint, "x"::Cstring, 1::Csize_t)::Cssize_t) == 1
        @test LK.do_read(ld, ctx, Int(fds[1]), pointer(buf), 4) == 1
    end
    @test buf[1] == UInt8('x')
    @test ctx.reader == oreader
    foreach(fd -> @ccall(close(fd::Cint)::Cint), fds)
end

@testset "do_read does not repaint without a signal; a poll cut short is not input" begin
    gd, ld = _e3_engine()
    ctx = _e3_wrap(gd, 4718)
    fds = zeros(Cint, 2)
    @test (@ccall pipe(fds::Ptr{Cint})::Cint) == 0
    @test LK.el_poll(Int(fds[1]), 0) == 0
    @test LK.wait_for_input(ctx.el, 0)                  # /dev/null: a read would not wait
    buf = zeros(UInt8, 4)
    ctx.sig_no = LK.EL_SIGWINCH                         # what another thread's output leaves for the next key
    ctx.line_hidden = true
    @atomic ld.gc.sig_pending = 1
    GC.@preserve buf begin
        @test LK.do_read(ld, ctx, Int(fds[1]), pointer(buf), 4) == -1
    end
    @atomic ld.gc.sig_pending = 0
    @test ctx.sig_no == LK.EL_SIGWINCH && ctx.line_hidden
    foreach(fd -> @ccall(close(fd::Cint)::Cint), fds)
    @test LK.el_poll(Int(fds[1]), 0) != 0               # a closed descriptor: `read` tells the error
    rc, e = GC.@preserve buf (
        LK.do_read(ld, ctx, Int(fds[1]), pointer(buf), 4), Libc.errno()
    )
    @test rc == -1 && e == Libc.EBADF
end

@testset "S13ROWS11: the read without the line editor waits: a signal is its EINTR, a task may write the byte" begin
    gd, ld = _e3_engine()
    ctx = _e3_wrap(gd, 4720)
    fds = zeros(Cint, 2)
    @test (@ccall pipe(fds::Ptr{Cint})::Cint) == 0
    s, _ = LK.Sfdopen(Int(fds[1]), "r")                 # not user_input: PL_ttymode() is PL_NOTTY
    @test s isa LK.IOSTREAM && LK.PL_ttymode(ld, s) == LK.PL_NOTTY
    ctx.istream = s
    es = LK.el_stream{_E3}(ctx, s, s.functions, nothing)
    mem = zeros(UInt8, 4)
    @atomic ld.gc.sig_pending = 1
    # should the read not see the signal and wait, another process writes it a byte after 30 s, and the row fails
    late = run(
        pipeline(
            `sh -c 'sleep 30; printf z'`; stdout=Base.fdio(Int(fds[2])), stderr=devnull
        );
        wait=false
    )
    rc, e = LK.Sread_libedit(es, mem, 1, 4), Libc.errno()
    kill(late)
    wait(late)
    @test rc == -1 && e == LK.EL_EINTR
    @atomic ld.gc.sig_pending = 0
    @async (sleep(0.1); @ccall write(fds[2]::Cint, "x"::Cstring, 1::Csize_t)::Cssize_t)
    @test LK.Sread_libedit(es, mem, 1, 4) == 1          # (on this very Julia thread)
    @test mem[1] == UInt8('x')
    ctx.istream = nothing
    LK.Sclose(s, ld)                                    # (it owns the reading end)
    @ccall close(fds[2]::Cint)::Cint
end

@testset "get_key compares signed characters" begin
    @test LK.get_key(Vector{UInt8}("^A")) == 1
    @test LK.get_key(UInt8['^', 0xc3]) === nothing       # `s[1] >= '@'` fails for a negative char
    @test LK.get_key(UInt8['^', 'A', 0xc3]) == 1         # `s[2] <= 'Z'` holds for one
    @test LK.get_key(UInt8[0xc3]) == 0xc3
end

@testset "el_debug: the trace of an output write" begin
    gd, ld = _e3_engine()
    ctx = LK.alloc_context(gd, 4719)
    calls = Ref(0)
    withenv("SWIPL_LIBEDIT_DEBUG" => nothing) do
        LK.el_debug(() -> (calls[] += 1; "x"))
    end
    @test calls[] == 0
    mktemp() do name, io
        close(io)
        withenv("SWIPL_LIBEDIT_DEBUG" => name) do
            LK.el_debug(() -> "one ")
            LK.el_debug(() -> "two")
        end
        @test read(name, String) == "one two"
    end
    bytes = Vector{UInt8}("\e[1mab\r\n\x01")
    @test LK.el_debug_tail(ctx, bytes, 1, length(bytes)) == "<ESC>[1mab<CR><NL><0001>"
    long = Vector{UInt8}("0123456789"^3)
    @test LK.el_debug_tail(ctx, long, 1, 30) == "6789" * "0123456789"^2      # 24 units
    escs = fill(0x1b, 30)
    @test LK.el_debug_tail(ctx, escs, 1, 30) == "<ESC>"^12                   # while n < 58
    @test LK.el_debug_tail(ctx, long, 1, 0) == ""
end

@testset "a wrapped stream keeps its own seek, close and control (DIVERGES: out and err)" begin
    gd, ld = _e3_engine()
    ctx = LK.alloc_context(gd, 4715)
    other = LK.alloc_context(gd, 4716)
    s = LK.Suser_output(ld)
    own, filter = s.functions, s.filter
    LK.el_replace_functions(s, ctx)
    es = s.filter[]
    @test es.orig_functions === own
    @test es.orig_filter === filter
    @test LK.el_with_orig(x -> x.functions === own && x.filter === filter, es)
    @test s.filter[] === es                              # put back after the call
    LK.el_restore_functions(s, other)                    # not the context that wrapped it
    @test s.filter[] === es
    LK.el_restore_functions(s, ctx)
    @test s.functions === own
    @test s.filter === filter
end

@testset "activating a static extension that leaves an exception is FALSE (DIVERGES: pl-load.jl)" begin
    gd, ld = _e3_engine()
    activate(t) = _e3_call(LK.pl_activate_static_extension1_va, ld, t, 1)
    @test activate(_e3_terms(ld, "files")) == LK.FTRUE
    @test ld.exception_term == 0
    t = _e3_terms(ld, "files")
    LK.PL_domain_error(ld, "lk_pending", t)              # what an install function leaves behind
    @test activate(t) == LK.FFALSE
    @test lk_eq(_e3_formal(ld)[1], LK.mk_sym(_E3, :domain_error))   # that exception, not an existence_error
end

@testset "el_addfn/4 keeps the name and help bytes libedit points into (DIVERGES)" begin
    gd, ld = _e3_engine()
    ctx = _e3_wrap(gd, 4720)
    add(name, help) =
        _e3_call(LK.pl_el_addfn4_va, ld, _e3_terms(ld, "4720", name, help, "true"), 4)
    @test add("lk_fn", "'a help'") == LK.FTRUE
    @test ctx.addfn_strings == [b"lk_fn\0", b"a help\0"]
    @test add("lk_fn2", "h") == LK.FTRUE
    @test ctx.addfn_strings == [b"lk_fn\0", b"a help\0", b"lk_fn2\0", b"h\0"]
end

@testset "a Julia exception does not cross libedit's frames; el_getc/2 rethrows it (DIVERGES: ctx.thrown)" begin
    gd, ld = _e3_engine()
    ctx = _e3_wrap(gd, 4721)                              # no `istream`: `read_char` throws
    @ccall LK.libedit.el_set(
        ctx.el::Ptr{Cvoid}, LK.EL_CLIENTDATA::Cint; pointer_from_objref(ctx)::Ptr{Cvoid}
    )::Cint
    wc = Ref{Cwchar_t}(Cwchar_t(65))
    rc = GC.@preserve ctx wc LK.read_char(ctx.el, Base.unsafe_convert(Ptr{Cwchar_t}, wc))
    @test rc == -1
    @test wc[] == 0
    @test length(ctx.thrown) == 1
    empty!(ctx.thrown)
    push!(ctx.thrown, ErrorException("lk_thrown"))
    getc() = _e3_call(LK.pl_el_getc2_va, ld, _e3_terms(ld, "4721", nothing), 2)
    @test_throws ErrorException("lk_thrown") getc()
    @test isempty(ctx.thrown)
end

# The action of one signal, read without changing it.
function _e3_handler(sig::Int)
    old = Ref(LK.SigAction())
    @assert ccall(
        (:sigaction, LK.LIBC), Cint, (Cint, Ptr{Cvoid}, Ref{LK.SigAction}), sig, C_NULL, old
    ) == 0
    return old[].handler
end

const _E3_SIGNAL = 10                                   # SIGUSR1: read here, never raised
const _E3_SEEN = Ptr{Cvoid}[]                           # its action at each character read
const _E3_INPUT = Cwchar_t['x', '\n']

"An `EL_GETCFN` that hands out `_E3_INPUT` and records the action of `_E3_SIGNAL` while the line is read."
function _e3_getc(::Ptr{Cvoid}, cp::Ptr{Cwchar_t})::Cint
    push!(_E3_SEEN, _e3_handler(_E3_SIGNAL))
    n = length(_E3_SEEN)
    n > length(_E3_INPUT) && return Cint(0)
    unsafe_store!(cp, _E3_INPUT[n])
    return Cint(1)
end

# swipl 10.1.20 (a build with O_SIGNALS, libedit4pl.c pl_wrap and el_siggets): `alert_signo(10)` puts signal 10 at
# el_signals[0], and while el_gets reads a line its action is `el_sighandler`. Ours is libuv's handler for that time.
# DIVERGES (pinned): SIGUSR2, Prolog's alert signal, gets no handler (test_s13edsig_wb.jl).
@testset "el_wrap/5 alert_signo: a handler while the line is read" begin
    gd, ld = _e3_engine()
    empty!(_E3_SEEN)
    before = _e3_handler(_E3_SIGNAL)
    t = _e3_terms(
        ld, "lk", "user_input", "user_output", "user_error",
        "[pipes(true), alert_signo($_E3_SIGNAL)]"
    )
    @test _e3_call(LK.pl_wrap5_va, ld, t, 5) == LK.FTRUE
    ctx = LK.get_context(gd, 0)
    @test ctx !== nothing
    if ctx !== nothing
        getc = @cfunction(_e3_getc, Cint, (Ptr{Cvoid}, Ptr{Cwchar_t}))
        el = ctx.el
        @ccall LK.libedit.el_wset(
            el::Ptr{Cvoid}, LK.EL_GETCFN::Cint; getc::Ptr{Cvoid}
        )::Cint
        count = Ref{Cint}(0)
        @test LK.el_siggets(ld, ctx.el, count) != C_NULL
        @test !isempty(_E3_SEEN)
        @test all(!=(before), _E3_SEEN)
        LK.el_signals[1] = 12                           # SIGUSR2, the default
        @test _e3_handler(_E3_SIGNAL) == before
        @test _e3_call(LK.pl_unwrap1_va, ld, t + 1, 1) == LK.FTRUE
    end
    # SYNC: 11.1.3 9207684: without `alert_signo` there is no alert signal; the last wrap's is not kept
    t = _e3_terms(ld, "lk", "user_input", "user_output", "user_error", "[pipes(true)]")
    LK.el_signals[1] = _E3_SIGNAL
    @test _e3_call(LK.pl_wrap5_va, ld, t, 5) == LK.FTRUE
    @test LK.el_signals[1] == 0
    @test _e3_call(LK.pl_unwrap1_va, ld, t + 1, 1) == LK.FTRUE
end
