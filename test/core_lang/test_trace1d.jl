# ORIGINAL: LK-ONLY — TRACE1D: the tracer's interrupt handler (pl-trace.c restoreStandardStreams :1951, interruptHandler :1990-2110, PL_interrupt, prolog_interrupt), the terminal reset it calls (pl-os.c ResetStdin :2301, ResetTty :2349) and `LD->trace.find->searching = false` in `tracemode` (:2199), target af9e2e7e. Expected values are hand-written from the C: the handler reads single keys from `user_input` and writes to `user_error`; swipl's own handler cannot be asked for them (it reads the terminal after a signal), so each testset names the lines it follows.
# allow-new-artifact: TRACE1D, the test of the interrupt handler (pl-trace.c:1951-2110, 2199)
# test/core_lang/test_trace1d.jl — what TRACE1D added, checked on the code:
#   * `tracemode`: a second call with the tracer already on clears the `/` search (`searching`) and sets the skip level; the other calls leave the search alone;
#   * `interruptHandler`: every key of the unsafe loop (c, p, h, b, t, g, s, e, EOF, a, an unknown key) with its text, the first-time warning once, and the exit and end-of-file rows;
#   * the safe loop: the message `interrupt(begin)` before each key, `interrupt(end)` for `c`, `interrupt(trace)` and the tracer for `t` (messages collected on `ld.messages`: a bare database has no print_message/2);
#   * `PL_interrupt`, `prolog_interrupt/0`, `restoreStandardStreams`, `ResetStdin`, `ResetTty`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl, src/os/pl-os.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# frames as test_trace1c.jl's `_tchand`: z (off the stack) <- fr1 (thra9p/0, a clause, level 1) <- fr2 (thra9p/0, no clause, level 2)
# an UNBOOTED database (`setupProlog`): a booted copy (`PL_global_data{T}()`) defines print_message/2, which prints nothing for kind `debug`, and
# `printMessage` then collects nothing on `ld.messages` (pl-error.c printMessagev)
function _tdhand(::Type{T}) where {T}
    gd = LK.setupProlog(T)
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    user = LK.MODULE_user(gd)
    head = LK.mk_sym(T, :thra9p)
    proc = LK.lookupProcedure(head, 0, user)
    cl = LK.compileClause(gd, ld, head, nothing, proc, user)
    cref = LK.ClauseRef{T}(nothing, LK.word(0), cl, nothing)
    z = LK.pushFrame!(ld, ld.lTop)
    ld.frames[z].predicate = cl.predicate
    ld.frames[z].parent = 0
    ld.frames[z].level = UInt32(0)
    ld.lTop = LK.argFrameP(ld.frames[z].base, 0)
    function push(pred, clause, parent, level, nargs)
        fr = LK.pushFrame!(ld, ld.lTop)
        ld.frames[fr].predicate = pred
        ld.frames[fr].clause = clause
        ld.frames[fr].parent = parent
        ld.frames[fr].level = UInt32(level)
        ld.lTop = LK.argFrameP(ld.frames[fr].base, nargs)
        return fr
    end
    fr1 = push(cl.predicate, cref, z, 1, Int(cl.variables))
    fr2 = push(cl.predicate, nothing, fr1, 2, 0)
    ld.frames[z].base = 1 << 60
    LK.PL_open_foreign_frame(ld)
    ld.frames[fr2].programPointer = LK.Code(cl, 3)
    ld.environment_frame = fr2
    gd.bootsession = true
    gd.initialised = true                                     # the handler halts a system that is still starting
    gd.halt_exit = false                                      # PL_halt records the status, the process stays
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)        # a key is a line: getSingleChar reads up to the newline
    return gd, ld, cl, (; z, fr1, fr2)
end

# what `f()` writes to the stream slot `slot`, the slot restored afterwards
function _tdcap(f, ld, slot::Int)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    orig = ld.IO_streams[slot + 1]
    ld.IO_streams[slot + 1] = s
    try
        f()
    finally
        ld.IO_streams[slot + 1] = orig
    end
    LK.Sflush(s)
    b = bufp[]
    out = b === nothing ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return out
end

# run `f()` with `user_input` reading `text`, the slot restored afterwards
function _tdkeys(f, ld, text::String)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(codeunits(text)))
    s = LK.Sopenmem(bufp, Ref(sizeof(text)), "r")
    orig = ld.IO_streams[LK.SNO_USER_INPUT + 1]
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = s
    try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_INPUT + 1] = orig
    end
    LK.Sclose(s)
    return nothing
end

# what `interruptHandler(ld, 2)` writes to user_error when the user types `text`: safe, as a synchronous signal; not safe, as an
# asynchronous one that was pending already (Control-C twice)
function _tdint(ld, text::String, safe::Bool)
    sync = ld.signal_is_sync
    ld.signal_is_sync = safe
    safe || LK.raiseSignal(ld, 2)
    txt = _tdcap(
        () -> _tdkeys(() -> LK.interruptHandler(ld, 2), ld, text),
        ld,
        LK.SNO_USER_ERROR
    )
    ld.signal_is_sync = sync
    safe || LK.clearGcSignal!(ld, 2)       # an exit request returns before the bit is read
    return txt
end

# the texts of the collected messages: entry k of a printMessage's four (text, term, newline, backtrace)
_tdtext(ld, i::Int) = LK.sym_text(ld.messages[i][2])
_tdrecursive(ld, n0::Int) = count(
    i -> _tdtext(ld, i) == "print_message/2: recursive call: ",
    (n0 + 1):4:length(ld.messages)
)

_tdctx(::Type{T}) where {T} = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)

const _TD_AKEY = "abort"                                     # the key's echo, pl-trace.c:2064
const _TD_WARN = string(                                      # pl-trace.c:2037-2041, the first-time text of an unsafe interrupt
    "\n",
    "WARNING: By typing Control-C twice, you have forced an asynchronous\n",
    "WARNING: interrupt.  Your only SAFE operations are: c(ontinue), p(id),\n",
    "WARNING: s(stack) and e(xit).  Notably a(abort) often works, but\n",
    "WARNING: leaves the system in an UNSTABLE state\n\n"
)
const _TD_PROMPT = "Action (h for help) ? "                   # pl-trace.c:2043

@testset "TRACE1D tracemode clears the search (pl-trace.c:2189-2205)" begin
    gd, ld, cl, h = _tdhand(_TD)
    P = LK
    @test ld.trace_find === nothing
    @test P.tracemode(ld, true, nothing)                      # no search: nothing to clear (if ( LD->trace.find ))
    @test ld.debugstatus_tracing
    find = P.find_data{_TD}()
    find.searching = true
    ld.trace_find = find
    ld.debugstatus_skiplevel = UInt(0)
    @test P.tracemode(ld, true, nothing)                      # the tracer is on already: `doit` reaches the skip level and the search
    @test ld.debugstatus_skiplevel == P.SKIP_VERY_DEEP
    @test !find.searching
    # switching the tracer on or off does not reach it (the mode differs: the early return)
    find.searching = true
    @test P.tracemode(ld, false, nothing)
    @test !ld.debugstatus_tracing && find.searching
    # off and off again: `doit` is false, the search stays
    @test P.tracemode(ld, false, nothing)
    @test find.searching
    # on from off: the mode differs, the search stays
    @test P.tracemode(ld, true, nothing)
    @test ld.debugstatus_tracing && find.searching
end

@testset "TRACE1D interruptHandler, unsafe: the keys c, p, h (pl-trace.c:2034-2050, 2062-2112)" begin
    gd, ld, cl, h = _tdhand(_TD)
    n0 = length(ld.messages)
    # c: the warning, the prompt, "continue", and no message (the unsafe branch prints none)
    ld.prompt_next = false
    @test _tdint(ld, "c\n", false) == _TD_WARN * _TD_PROMPT * "continue\n"
    @test length(ld.messages) == n0
    @test ld.prompt_next                                       # ResetTty before the key
    # p: the pid, then the prompt again WITHOUT the warning (`first`)
    pid = string(Libc.getpid())
    @test _tdint(ld, "p\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * "PID: " * pid * "\n" * _TD_PROMPT * "continue\n"
    # h and ?: the help text, then the prompt
    help = string(
        "Options:\n",
        "a:           " * _TD_AKEY * "         b:           break\n",
        "c:           continue      e:           exit\n",
        "g:           goals         s:           C-backtrace\n",
        "t:           trace         p:\t\t  Show PID\n",
        "h (?):       help\n"
    )
    @test _tdint(ld, "h\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * help * _TD_PROMPT * "continue\n"
    @test _tdint(ld, "?\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * help * _TD_PROMPT * "continue\n"
    # an unknown key
    @test _tdint(ld, "x\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * "Unknown option (h for help)\n" * _TD_PROMPT *
          "continue\n"
    # the keys that follow the first one are read in order: nothing is lost between two
    @test _tdint(ld, "x\ny\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * "Unknown option (h for help)\n" * _TD_PROMPT *
          "Unknown option (h for help)\n" * _TD_PROMPT * "continue\n"
end

@testset "TRACE1D interruptHandler, unsafe: b, t refuse; g and s (pl-trace.c:2066-2105)" begin
    gd, ld, cl, h = _tdhand(_TD)
    @test _tdint(ld, "b\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * "break\n" * "Cannot break from forced interrupt\n" *
          _TD_PROMPT * "continue\n"
    @test _tdint(ld, "t\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * "Cannot start tracer from forced interrupt\n" *
          _TD_PROMPT * "continue\n"
    @test !ld.debugstatus_tracing                              # the tracer was not started
    # g: "goals", then PL_backtrace(5, PL_BT_USER) to user_error
    bt = LK.PL_backtrace_string(ld, 5, LK.PL_BT_USER)
    @test bt !== nothing && !isempty(bt)                       # both sides non-empty: three frames of the hand
    @test _tdint(ld, "g\nc\n", false) ==
        _TD_WARN * _TD_PROMPT * "goals\n" * bt * _TD_PROMPT * "continue\n"
    # s: the saved C backtrace is printed through the fallback, which collects its text
    n0 = length(ld.messages)
    @test _tdint(ld, "s\nc\n", false) == _TD_WARN * _TD_PROMPT * _TD_PROMPT * "continue\n"
    @test length(ld.messages) == n0 + 1
    @test _tdtext(ld, n0 + 1) == LK._CSTACK_UNSUPPORTED_BACKTRACE_NAMED
    @test !isempty(LK._CSTACK_UNSUPPORTED_BACKTRACE_NAMED)   # non-vacuity of the row above
end

@testset "TRACE1D interruptHandler, unsafe: e, end of file and the key a (pl-trace.c:2060-2076)" begin
    gd, ld, cl, h = _tdhand(_TD)
    # the hand's frames have no query below them, and PL_cleanup's resetProfiler walks from the environment to its query (pl-prof.c)
    env, ld.environment_frame = ld.environment_frame, 0
    # e: exitFromDebugger("", 4): "exit (status 4)", PL_halt(4), and the handler returns (no further key is read)
    n0 = length(gd.halt_exited)
    @test _tdint(ld, "e\nc\n", false) == _TD_WARN * _TD_PROMPT * "exit (status 4)\n"
    @test length(gd.halt_exited) == n0 + 1 && (gd.halt_exited[end] & 0xffff) == 4
    # end of file: "EOF: " first, then the same exit
    n1 = length(gd.halt_exited)
    @test _tdint(ld, "", false) == _TD_WARN * _TD_PROMPT * "EOF: " * "exit (status 4)\n"
    @test length(gd.halt_exited) == n1 + 1
    ld.environment_frame = env
    # a second thread: "exit session" and the request recorded, then the unwind: the exception is pending, no halt
    n2 = length(gd.halt_exited)
    tid = ld.thread_info.pl_tid
    ld.thread_info.pl_tid = 2
    try
        @test _tdint(ld, "e\n", false) == _TD_WARN * _TD_PROMPT * "exit session\n"
    finally
        ld.thread_info.pl_tid = tid
    end
    @test ld.thread_exit_requested == LK.EXIT_REQ_THREAD
    @test length(gd.halt_exited) == n2
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # a: its echo, and the unwind exception is raised
    ld.thread_exit_requested = 0
    @test LK.PL_exception(ld, 0) == 0
    @test _tdint(ld, "a\n", false) == _TD_WARN * _TD_PROMPT * _TD_AKEY * "\n"
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # forced: the key leaves the OS thread's signal mask as it is (upstream: unblockSignal(sig), of the OS handler it runs in; S13RULE1J)
    if !Sys.iswindows()
        old, now = Ref(LK.SigSet()), Ref(LK.SigSet())
        task = current_task()
        sticky, task.sticky = task.sticky, true                     # stay on this OS thread
        LK._c_sigprocmask(LK.SIG_BLOCK, nothing, old)
        LK.blockSignal(2)
        try
            _tdint(ld, "a\n", false)
        finally
            LK._c_sigprocmask(LK.SIG_SETMASK, old, now)
            task.sticky = sticky
        end
        @test LK._c_sigismember(now, 2) == 1
        LK.PL_clear_exception(ld)
    end
    # the main thread is asked to end already: the handler answers at once, no key is read, nothing is written
    ld.thread_exit_requested = LK.EXIT_REQ_THREAD
    n3 = length(ld.messages)
    @test _tdint(ld, "c\n", false) == ""
    @test _tdint(ld, "c\n", true) == ""
    @test length(ld.messages) == n3
    ld.thread_exit_requested = 0
end

@testset "TRACE1D interruptHandler, safe: interrupt(begin), interrupt(end) (pl-trace.c:2043-2062)" begin
    gd, ld, cl, h = _tdhand(_TD)
    n0 = length(ld.messages)
    # c: printMessage(debug, interrupt(begin)) before the key and interrupt(end) after: two messages of four entries. Their texts go to
    # Serror, the process's stream; user_error gets the PL_backtrace(5, 1) of each (pl-error.c:1033-1038, pl-trace.c:1442)
    sb = LK.PL_backtrace_string(ld, 5, LK.PL_BT_SAFE)
    @test sb !== nothing && !isempty(sb)
    @test _tdint(ld, "c\n", true) == sb * sb
    @test length(ld.messages) - n0 == 8
    @test _tdrecursive(ld, n0) == 2
    @test occursin("interrupt", sprint(show, ld.messages[n0 + 2][2])) &&
        occursin("begin", sprint(show, ld.messages[n0 + 2][2]))
    @test occursin("interrupt", sprint(show, ld.messages[n0 + 6][2])) &&
        occursin("end", sprint(show, ld.messages[n0 + 6][2]))
    # p: the begin message is printed again for the next key
    n1 = length(ld.messages)
    @test _tdint(ld, "p\nc\n", true) ==
        sb * "PID: " * string(Libc.getpid()) * "\n" * sb * sb
    @test length(ld.messages) - n1 == 12
    @test _tdrecursive(ld, n1) == 3
    # h: the help, no prompt
    n2 = length(ld.messages)
    @test startswith(_tdint(ld, "h\nc\n", true), sb * "Options:\n")
    @test length(ld.messages) - n2 == 12
    # g in the safe loop is the same as the unsafe one, without the warning and the prompt
    bt = LK.PL_backtrace_string(ld, 5, LK.PL_BT_USER)
    @test bt !== nothing && !isempty(bt)
    @test _tdint(ld, "g\nc\n", true) == sb * "goals\n" * bt * sb * sb
    # t: "trace", the message interrupt(trace), the tracer is switched on, the handler returns
    n3 = length(ld.messages)
    @test !ld.debugstatus_tracing
    tt = _tdint(ld, "t\nc\n", true)
    @test startswith(tt, sb * "trace\n" * sb) && replace(tt, sb => "") == "trace\n"     # (debug_mode and trace_mode follow)
    @test ld.debugstatus_tracing
    @test occursin("trace", sprint(show, ld.messages[n3 + 6][2]))
    # a: the exception is pending, as the unsafe one. The key t left the tracer on, so this key turns two modes off (pl-pro.c:588-589),
    # tracemode and debugmode, and each prints a message (pl-trace.c)
    n4 = length(ld.messages)
    @test _tdint(ld, "a\n", true) == sb * _TD_AKEY * "\n" * sb * sb
    @test length(ld.messages) - n4 == 12
    @test !ld.debugstatus_tracing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end

@testset "TRACE1D PL_interrupt and prolog_interrupt/0 (pl-trace.c:2113-2125)" begin
    gd, ld, cl, h = _tdhand(_TD)
    P = LK
    n0 = length(ld.messages)
    r = Ref(-1)
    # called from Prolog, no signal is being handled: the interrupt is made pending for the next safe point (pl-trace.c:1957-1965)
    r[] = P.pl_prolog_interrupt0_va(ld, 0, 0, _tdctx(_TD))
    @test r[] == P.FTRUE && length(ld.messages) == n0
    @test P.pendingSignal(ld, 2) == 1
    # the second one is forced: the bit goes, the unsafe prompt is written
    txt = _tdcap(
        () -> _tdkeys(() -> P.PL_interrupt(ld, 2), ld, "c\n"), ld, P.SNO_USER_ERROR
    )
    @test occursin("Action (h for help) ? ", txt) && P.pendingSignal(ld, 2) == 0
    ld.signal_is_sync = true                                   # while a signal is handled at a safe point
    n0 = length(ld.messages)
    txt = _tdcap(
        () -> _tdkeys(() -> P.PL_interrupt(ld, 2), ld, "c\n"), ld, P.SNO_USER_ERROR
    )
    sb = P.PL_backtrace_string(ld, 5, P.PL_BT_SAFE)
    @test txt == sb * sb && length(ld.messages) - n0 == 8     # the safe path: begin and end (their backtraces, see above)
    _tdcap(
        () -> _tdkeys(
            () -> r[] = P.pl_prolog_interrupt0_va(ld, 0, 0, _tdctx(_TD)), ld, "c\n"
        ),
        ld,
        P.SNO_USER_ERROR
    )
    @test r[] == P.FTRUE                                       # no exception left
    _tdcap(
        () -> _tdkeys(
            () -> r[] = P.pl_prolog_interrupt0_va(ld, 0, 0, _tdctx(_TD)), ld, "a\n"
        ),
        ld,
        P.SNO_USER_ERROR
    )
    @test r[] == P.FFALSE                                      # `!PL_exception(0)`: the unwind is pending
    @test P.PL_exception(ld, 0) != 0
    P.PL_clear_exception(ld)
end

@testset "TRACE1D restoreStandardStreams (pl-trace.c:1951-1957)" begin
    gd, ld, cl, h = _tdhand(_TD)
    P = LK
    err0 = ld.IO_streams[P.SNO_USER_ERROR + 1]
    out0 = ld.IO_streams[P.SNO_USER_OUTPUT + 1]
    P.restoreStandardStreams(ld)                               # the flag epilog is off: nothing
    @test ld.IO_streams[P.SNO_USER_ERROR + 1] === err0 &&
        ld.IO_streams[P.SNO_USER_OUTPUT + 1] === out0
    P.setPrologFlagMask!(ld, P.PLFLAG_EPILOG)
    tid = ld.thread_info.pl_tid
    ld.thread_info.pl_tid = 2                                  # a second thread: nothing
    try
        P.restoreStandardStreams(ld)
    finally
        ld.thread_info.pl_tid = tid
    end
    @test ld.IO_streams[P.SNO_USER_ERROR + 1] === err0 &&
        ld.IO_streams[P.SNO_USER_OUTPUT + 1] === out0
    P.setStandardStream(ld, P.SNO_USER_ERROR, out0)
    P.setStandardStream(ld, P.SNO_USER_OUTPUT, err0)
    P.restoreStandardStreams(ld)                               # the main thread with the flag: Serror and Soutput are put back
    @test ld.IO_streams[P.SNO_USER_ERROR + 1] === P.process_stream(ld, P.SNO_USER_ERROR)
    @test ld.IO_streams[P.SNO_USER_OUTPUT + 1] === P.process_stream(ld, P.SNO_USER_OUTPUT)
end

# a read stream of `text` that is a terminal (`tty`) or not
function _tdstream(text::String, tty::Bool)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(codeunits(text)))
    s = LK.Sopenmem(bufp, Ref(sizeof(text)), "r")
    LK.Sfeof(s)                  # a memory stream is filled on the first read (pl-stream.c Sfeof, S__fillbuf): the text waits in the buffer
    tty && (s.flags |= LK.SIO_ISATTY)
    return s
end

@testset "TRACE1D ResetStdin and ResetTty (pl-os.c:2301-2360)" begin
    gd, ld, cl, h = _tdhand(_TD)
    P = LK
    orig = ld.IO_streams[P.SNO_USER_INPUT + 1]
    porig = ld.S__iob[P.SNO_USER_INPUT + 1]
    try
        for (fn, tty) in Iterators.product((P.ResetStdin, P.ResetTty), (true, false))
            # Sinput, a terminal or not: the typed-ahead text is dropped (bufp = limitp = buffer). swipl given three goals through a pipe,
            # writeln(b), the goal that returns to the top level and writeln(a), prints b only: the text after the second is lost
            s = _tdstream("abc\n", tty)
            ld.S__iob[P.SNO_USER_INPUT + 1] = s
            # user_input, when it is another stream: its text is left alone
            s2 = _tdstream("abc\n", tty)
            ld.IO_streams[P.SNO_USER_INPUT + 1] = s2
            b0, l0 = s2.bufp, s2.limitp
            @test s.bufp != s.limitp && b0 != l0               # non-vacuity: text is waiting in both
            fn(ld)
            @test s.bufp == s.limitp
            @test s2.bufp == b0 && s2.limitp == l0
            P.Sclose(s)
            P.Sclose(s2)
        end
    finally
        ld.IO_streams[P.SNO_USER_INPUT + 1] = orig
        ld.S__iob[P.SNO_USER_INPUT + 1] = porig
    end
    # ResetTty asks for the prompt, ResetStdin does not
    ld.prompt_next = false
    P.ResetStdin(ld)
    @test !ld.prompt_next
    P.ResetTty(ld)
    @test ld.prompt_next
end

@testset "TRACE1D interruptHandler empties the process's streams (pl-trace.c:1974, pl-stream.c Sreset)" begin
    gd, ld, cl, h = _tdhand(_TD)
    P = LK
    io = IOBuffer()
    pout = P.set_standard_stream!(ld, P.SNO_USER_OUTPUT, io)
    orig, porig = ld.IO_streams[P.SNO_USER_INPUT + 1], ld.S__iob[P.SNO_USER_INPUT + 1]
    s, p = _tdstream("c\n", false), _tdstream("zz\n", false)      # user_input holds a key, Sinput typed-ahead text
    ld.IO_streams[P.SNO_USER_INPUT + 1], ld.S__iob[P.SNO_USER_INPUT + 1] = s, p
    @test P.Sputcode(Int('x'), pout) == Int('x') && pout.bufp != pout.buffer    # output not written yet
    ld.signal_is_sync = true
    n0 = length(gd.halt_exited)
    try
        _tdcap(() -> P.interruptHandler(ld, 2), ld, P.SNO_USER_ERROR)
    finally
        ld.IO_streams[P.SNO_USER_INPUT + 1], ld.S__iob[P.SNO_USER_INPUT + 1] = orig, porig
    end
    @test length(gd.halt_exited) == n0                         # the key c was read: no end of file
    @test p.bufp == p.limitp                                   # Sinput's text is dropped
    P.Sflush(pout)
    @test isempty(take!(io))                                   # and Soutput's
    P.Sclose(s)
    P.Sclose(p)
end
