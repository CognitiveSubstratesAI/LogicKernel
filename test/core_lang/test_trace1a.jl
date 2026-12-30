# ORIGINAL: LK-ONLY — TRACE1A: the callees of the tracer's action switch (pl-trace.c exitFromDebugger :297, setPrintOptions :705, alternatives :1202, messageToString :1223, exceptionDetails :1246, listGoal :1268, saveGoal :1321, and the PL_TRACE_ACTION_* constants of pl-incl.h:2903-2911, target af9e2e7e). Expected values are hand-written from the C: these are static functions of the tracer that write to `Sdout` (the stream `user_error`) or call a Prolog predicate; swipl's tracer cannot be asked for them (its prompt reads a terminal and the functions are not reachable from Prolog), so each testset names the lines it follows. The Prolog predicates the callees call (`$set_debugger_write_options/1`, `$prolog_list_goal/1`, `$messages:message_to_string/2`) are given a first clause here that writes or answers what the row reads, so the rows do not depend on the text of boot/*.pl.
# allow-new-artifact: TRACE1A, the test of the callees of traceAction (pl-trace.c:297-310, 705-720, 1202-1350)
# test/core_lang/test_trace1a.jl — what TRACE1A added, checked on the code:
#   * `exitFromDebugger`: the process branch ("exit (status N)", `PL_halt`, -1) and the second thread's branch ("exit session", `thread_exit_requested`, the action that unwinds the query);
#   * `setPrintOptions`: the integer and the two atoms reach `$set_debugger_write_options/1`;
#   * `alternatives`: the choice points walked from the newest, CHP_DEBUG skipped, hidden frames only in system mode;
#   * `messageToString`, `exceptionDetails`, `listGoal`, `saveGoal`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# frames as test_lb7_backtrace.jl's `_lbhand`: z (off the stack) <- fr1 (thra9p/0, a clause, level 1) <- fr2 (thra9p/0, no clause, level 2)
function _trhand(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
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
    gd.bootsession = true                          # writeFrameGoal's goal-line branch
    return gd, ld, cl, (; z, fr1, fr2)
end

# what `f()` writes to the stream slot `slot` (SNO_USER_ERROR or SNO_CURRENT_OUTPUT), the slot restored afterwards
function _trcap(f, ld, slot::Int)::String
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

# a clause `name(args...) :- body` in module `m`, added FIRST (so a boot's own clause of the name, if any, is never reached)
function _trdef!(gd, ld, m, name::Symbol, args::Vector{T}, body) where {T}
    head =
        isempty(args) ? LK.mk_sym(T, name) : LK.mk_expr(T, T[LK.mk_sym(T, name), args...])
    pr = LK.lookupProcedure(LK.mk_sym(T, name), length(args), m)
    cl = LK.compileClause(gd, ld, head, body, pr, m)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_START)
    return cl
end

# `name(X) :- write(X)`
function _trwrite!(gd, ld, m, name::Symbol, ::Type{T}) where {T}
    v = LK.mk_var(T, LK.fresh_var_keys!(1))
    return _trdef!(gd, ld, m, name, T[v], LK.mk_expr(T, T[LK.mk_sym(T, :write), v]))
end

@testset "TRACE1A PL_TRACE_ACTION_* and EXIT_REQ_* (pl-incl.h:2903-2911, pl-thread.h:75-76)" begin
    @test [
        LK.PL_TRACE_ACTION_NONE, LK.PL_TRACE_ACTION_CONTINUE, LK.PL_TRACE_ACTION_RETRY,
        LK.PL_TRACE_ACTION_FAIL, LK.PL_TRACE_ACTION_IGNORE, LK.PL_TRACE_ACTION_AGAIN,
        LK.PL_TRACE_ACTION_ABORT, LK.PL_TRACE_ACTION_HALT, LK.PL_TRACE_ACTION_YIELD
    ] == collect(0:8)
    @test LK.EXIT_REQ_PROCESS == 1 && LK.EXIT_REQ_THREAD == 2
end

@testset "TRACE1A exitFromDebugger (pl-trace.c:297-310)" begin
    gd, ld, cl, h = _trhand(_TR)
    gd.halt_exit = false
    ld.environment_frame = 0                                 # the hand's frames have no query, which PL_cleanup's resetProfiler looks for
    @test ld.thread_exit_requested == 0                      # a new engine: not requested
    # the main thread: "<msg>exit (status N)", PL_halt(N), -1
    n0 = length(gd.halt_exited)
    r = Ref(0)
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        r[] = LK.exitFromDebugger(ld, "Debugger: ", 4)
    end
    @test r[] == -1
    @test txt == "Debugger: exit (status 4)\n"
    @test length(gd.halt_exited) == n0 + 1 && (gd.halt_exited[end] & 0xffff) == 4
    @test ld.thread_exit_requested == 0
    # a second thread, first request: "exit session", the request recorded, the unwinding action, no halt
    tid = ld.thread_info.pl_tid
    ld.thread_info.pl_tid = 2
    try
        n1 = length(gd.halt_exited)
        txt = _trcap(ld, LK.SNO_USER_ERROR) do
            r[] = LK.exitFromDebugger(ld, "EOF: ", 4)
        end
        @test r[] == LK.PL_TRACE_ACTION_ABORT
        @test txt == "EOF: exit session\n"
        @test ld.thread_exit_requested == LK.EXIT_REQ_THREAD
        @test length(gd.halt_exited) == n1
        # the request is already made: the process branch. The main thread's record is this engine's own: it does not run, so it takes no
        # signal, and PL_halt halts from here after halt_grace_time (pl-fli.c PL_halt)
        st, ld.thread_info.status = ld.thread_info.status, LK.PL_THREAD_RESERVED
        try
            txt = _trcap(ld, LK.SNO_USER_ERROR) do
                r[] = LK.exitFromDebugger(ld, "EOF: ", 4)
            end
        finally
            ld.thread_info.status = st
        end
        @test r[] == -1
        @test txt == "EOF: exit (status 4)\n"
        @test length(gd.halt_exited) == n1 + 1
    finally
        ld.thread_info.pl_tid = tid
        ld.thread_exit_requested = 0
    end
end

@testset "TRACE1A setPrintOptions (pl-trace.c:705-720)" begin
    gd, ld, cl, h = _trhand(_TR)
    _trwrite!(gd, ld, LK.MODULE_system(gd), Symbol("\$set_debugger_write_options"), _TR)
    out(t) = _trcap(() -> LK.setPrintOptions(ld, t), ld, LK.SNO_CURRENT_OUTPUT)
    nf0 = ld.nfliframes
    @test out(10) == "10"                                    # consInt(num_arg)
    @test out(3) == "3"
    @test out(:write) == "write"                             # ATOM_write
    @test out(:print) == "print"                             # ATOM_print
    @test ld.nfliframes == nf0                               # the foreign frame was discarded, not left open
end

@testset "TRACE1A alternatives (pl-trace.c:1202-1215)" begin
    gd, ld, cl, h = _trhand(_TR)
    c1 = LK.newChoice(ld, LK.CHP_CLAUSE, h.fr1)
    cd = LK.newChoice(ld, LK.CHP_DEBUG, h.fr1)
    c2 = LK.newChoice(ld, LK.CHP_CLAUSE, h.fr2)
    alt(ch) = _trcap(() -> LK.alternatives(ld, ch), ld, LK.SNO_USER_ERROR)
    # from the newest outwards, one line each, the CHP_DEBUG one skipped
    @test alt(c2) == "  (2) thra9p\n  (1) thra9p\n"
    @test alt(cd) == "  (1) thra9p\n"                          # the walk starts where it is told
    @test alt(c1) == "  (1) thra9p\n"
    @test alt(0) == ""
    # a CHP_DEBUG choice point alone writes nothing
    ld.choices[cd].parent = 0
    @test alt(cd) == ""
    ld.choices[cd].parent = c1
    # a frame the tracer hides is shown only in system mode (isDebugFrame || SYSTEM_MODE)
    def = ld.frames[h.fr2].predicate
    def.flags &= ~LK.TRACE_ME
    @test alt(c2) == ""
    ld.prolog_flag_access_level = LK.ACCESS_LEVEL_SYSTEM
    @test alt(c2) == "  (2) thra9p\n  (1) thra9p\n"
    ld.prolog_flag_access_level = LK.ACCESS_LEVEL_USER
    def.flags |= LK.TRACE_ME
end

@testset "TRACE1A messageToString and exceptionDetails (pl-trace.c:1223-1262)" begin
    gd, ld, cl, h = _trhand(_TR)
    m = LK.lookupModule(gd, LK.mk_sym(_TR, Symbol("\$messages")))
    s(x) = LK.mk_sym(_TR, Symbol(x))
    _trdef!(gd, ld, m, :message_to_string, _TR[s("tr1a_msg"), s("tr1a_text")], nothing)
    _trdef!(gd, ld, m, :message_to_string, _TR[s("Tr1a Q"), s("tr1a_q")], nothing)
    _trdef!(gd, ld, m, :message_to_string, _TR[s("tr1a_wide"), s("λ x")], nothing)
    _trdef!(gd, ld, m, :message_to_string, _TR[s("tr1a_latin1"), s("é x")], nothing)
    msg(x) = (t=LK.PL_new_term_ref(ld); LK.PL_put_atom(ld, t, s(x)); t)
    t1, t2 = msg("tr1a_msg"), msg("tr1a_wide")
    nf1 = ld.nfliframes
    @test LK.messageToString(ld, t1) == "tr1a_text"
    # swipl 11.1.0, tracer command `m` at the exception port: a message with `é` is printed, one with `α` is "(null)"
    @test LK.messageToString(ld, t2) === nothing
    @test LK.messageToString(ld, msg("tr1a_latin1")) == "é x"
    nul = LK.mk_sym(_TR, LK._sym_of_text("a\0b"))
    _trdef!(gd, ld, m, :message_to_string, _TR[s("tr1a_nul"), nul], nothing)
    @test LK.messageToString(ld, msg("tr1a_nul")) === nothing    # 10.1.21: a text with a 0 code is none, silently
    @test LK.PL_exception(ld, 0) == 0
    @test ld.nfliframes == nf1                               # the foreign frame was discarded
    # exceptionDetails: user_output flushed, the pending term written quoted, then the message
    LK.PL_put_atom(ld, ld.exception_pending, s("tr1a_msg"))
    rc = Ref(false)
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        rc[] = LK.exceptionDetails(ld)
    end
    @test rc[]
    @test txt == "\tException term: tr1a_msg\n\t       Message: tr1a_text\n"
    LK.PL_put_atom(ld, ld.exception_pending, s("Tr1a Q"))
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        rc[] = LK.exceptionDetails(ld)
    end
    @test txt == "\tException term: 'Tr1a Q'\n\t       Message: tr1a_q\n"   # PL_WRT_QUOTED
    LK.PL_put_atom(ld, ld.exception_pending, s("tr1a_wide"))
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        rc[] = LK.exceptionDetails(ld)
    end
    @test txt == "\tException term: tr1a_wide\n\t       Message: (null)\n"
end

@testset "TRACE1A listGoal (pl-trace.c:1268-1292)" begin
    gd, ld, cl, h = _trhand(_TR)
    _trwrite!(gd, ld, LK.MODULE_system(gd), Symbol("\$prolog_list_goal"), _TR)
    orig = ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1]
    rc = Ref(false)
    # Scurout is Sdout (user_error) for the call: the predicate's `write/1` lands there
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        rc[] = LK.listGoal(ld, h.fr2)
    end
    @test rc[]
    @test txt == "thra9p"
    @test ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] === orig  # restored
    # nothing reached the old current output
    cur = _trcap(ld, LK.SNO_CURRENT_OUTPUT) do
        LK.listGoal(ld, h.fr1)
    end
    @test cur == ""
end

@testset "TRACE1A saveGoal (pl-trace.c:1321-1350)" begin
    gd, ld, cl, h = _trhand(_TR)
    key = LK._atom_word!(ld, LK.mk_sym(_TR, :saved_goals))
    function nrecords()
        l = LK.lookupRecordList(gd, key)
        n = 0
        r = l.firstRecord
        while r !== nothing
            n += 1
            r = r.next
        end
        return n
    end
    n0 = nrecords()
    ok = Ref(false)
    # interactive, level 0: the frame itself; the message on user_error
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        ok[] = LK.saveGoal(ld, h.fr2, 0, true)
    end
    @test ok[]
    @test txt == "\nRecorded goal to key `saved_goals`\n"
    @test nrecords() == n0 + 1
    # not interactive: silent, still recorded
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        ok[] = LK.saveGoal(ld, h.fr1, 0, false)
    end
    @test ok[] && txt == ""
    @test nrecords() == n0 + 2
    # a level: the frame at that recursion level on the stack walk (level 1 is fr1)
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        ok[] = LK.saveGoal(ld, h.fr2, 1, false)
    end
    @test ok[] && txt == ""
    @test nrecords() == n0 + 3
    # no frame at that level: false at once, the message of frameAtLevel and nothing recorded
    txt = _trcap(ld, LK.SNO_USER_ERROR) do
        ok[] = LK.saveGoal(ld, h.fr2, 9, true)
    end
    @test !ok[]
    @test txt == "No frame at level 9"
    @test nrecords() == n0 + 3
end
