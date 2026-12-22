# ORIGINAL: LK-ONLY — TRACE1C: the tracer's action switch (pl-trace.c traceAction :724-885, process_trace_action :1514, traceInterception :1604, tracePort :482, target af9e2e7e) and the field `debugstatus.retryFrame` (pl-incl.h:3023). Expected values are hand-derived from the C: the functions are static (they write to `Sdout`, the stream `user_error`, and read the debugger's state), swipl's tracer cannot be asked for them (its prompt reads a terminal and nothing in Prolog reaches them with a chosen port and frame), so each testset names the lines it follows. `$set_debugger_write_options/1` is given a first clause here that writes its argument.
# allow-new-artifact: TRACE1C, the test of traceAction, process_trace_action, traceInterception and tracePort (pl-trace.c:482-598, 724-885, 1514-1685)
# test/core_lang/test_trace1c.jl — what TRACE1C added, checked on the code:
#   * the field `debugstatus_retryFrame`: 0 in a new engine, set by `r`, reset by `resetTracer`;
#   * `traceAction`: every key of the switch with its action, its echo, and the state it sets (skip level, FR_SKIPPED, spy flag, show context, the search);
#   * `process_trace_action`: the atoms and `retry(Frame)` of the user's interception;
#   * `traceInterception`: no predicate, or the boot session, is "use the built-in tracer" (-1);
#   * `tracePort`: the filters (suspended, not tracing, not visible, skipping) and the built-in tracer's goal line and leashed prompt.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# frames as test_lb7_backtrace.jl's `_lbhand`: z (off the stack) <- fr1 (thra9p/0, a clause, level 1) <- fr2 (thra9p/0, no clause, level 2)
function _tchand(::Type{T}) where {T}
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
function _tccap(f, ld, slot::Int)::String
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
function _tcdef!(gd, ld, m, name::Symbol, args::Vector{T}, body) where {T}
    head =
        isempty(args) ? LK.mk_sym(T, name) : LK.mk_expr(T, T[LK.mk_sym(T, name), args...])
    pr = LK.lookupProcedure(LK.mk_sym(T, name), length(args), m)
    cl = LK.compileClause(gd, ld, head, body, pr, m)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_START)
    return cl
end

# `name(X) :- write(X)`
function _tcwrite!(gd, ld, m, name::Symbol, ::Type{T}) where {T}
    v = LK.mk_var(T, LK.fresh_var_keys!(1))
    return _tcdef!(gd, ld, m, name, T[v], LK.mk_expr(T, T[LK.mk_sym(T, :write), v]))
end


# `traceAction(cmd)` at `port` of `fr`: (the action, what it wrote to user_error)
function _tcact(ld, cmd::String, port::Int, fr::Int; interactive::Bool=true, bfr::Int=0)
    act = Ref(-1)
    txt = _tccap(
        () -> act[] = LK.traceAction(ld, cmd, port, fr, bfr, interactive),
        ld,
        LK.SNO_USER_ERROR
    )
    return act[], txt
end

@testset "TRACE1C retryFrame (pl-incl.h:3023, pl-trace.c:1934)" begin
    gd, ld, cl, h = _tchand(_TC)
    @test ld.debugstatus_retryFrame == 0                     # a new engine: no frame to retry
    ld.debugstatus_retryFrame = h.fr1
    LK.resetTracer(ld)
    @test ld.debugstatus_retryFrame == 0                     # `debugstatus.retryFrame = 0`
end

@testset "TRACE1C traceAction: keys and their echo (pl-trace.c:775-863)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    a, t = _tcact(ld, "c", P.CALL_PORT, h.fr1)
    @test (a, t) == (P.PL_TRACE_ACTION_CONTINUE, "creep\n")
    ld.frames[h.fr1].flags |= P.FR_SKIPPED
    _tcact(ld, "c", P.EXIT_PORT, h.fr1)
    @test ld.frames[h.fr1].flags & P.FR_SKIPPED != 0         # `if ( !(port & EXIT_PORT) ) clear(frame, FR_SKIPPED)`
    _tcact(ld, "c", P.CALL_PORT, h.fr1)
    @test ld.frames[h.fr1].flags & P.FR_SKIPPED == 0
    @test _tcact(ld, "", P.CALL_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_CONTINUE   # EOS creeps
    for (k, act, echo) in (
        ("f", P.PL_TRACE_ACTION_FAIL, "fail\n"), ("a", P.PL_TRACE_ACTION_ABORT, "abort\n"),
        ("h", P.PL_TRACE_ACTION_AGAIN, nothing), ("?", P.PL_TRACE_ACTION_AGAIN, nothing),
        ("z", P.PL_TRACE_ACTION_AGAIN, "Unknown option (h for help)\n"),
        ("D", P.PL_TRACE_ACTION_AGAIN, "Unknown option (h for help)\n")   # `D` is `#ifdef O_DEBUG`: off
    )
        a, t = _tcact(ld, k, P.CALL_PORT, h.fr1)
        @test a == act
        echo === nothing ? (@test !isempty(t)) : (@test t == echo)
    end
    @test _tcact(ld, "i", P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_IGNORE, "ignore\n")
    @test _tcact(ld, "i", P.REDO_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_IGNORE
    @test _tcact(ld, "i", P.FAIL_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_IGNORE
    @test _tcact(ld, "i", P.EXIT_PORT, h.fr1) ==
        (P.PL_TRACE_ACTION_CONTINUE, "Can't ignore goal at this port\n")
    # a one-key command is echoed; a command with a count writes a newline instead (`cmd[1] != EOS`)
    @test _tcact(ld, "2f", P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_FAIL, "\n")
    # not interactive: the echo is dropped
    @test _tcact(ld, "f", P.CALL_PORT, h.fr1; interactive=false) ==
        (P.PL_TRACE_ACTION_FAIL, "")
end

@testset "TRACE1C traceAction: skip, up, retry (pl-trace.c:809-841)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    @test _tcact(ld, "s", P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_CONTINUE, "skip\n")
    @test ld.debugstatus_skiplevel == 1 && ld.frames[h.fr1].flags & P.FR_SKIPPED != 0
    ld.frames[h.fr1].flags &= ~P.FR_SKIPPED
    ld.debugstatus_skiplevel = P.SKIP_VERY_DEEP
    @test _tcact(ld, "s", P.EXIT_PORT, h.fr1) == (P.PL_TRACE_ACTION_CONTINUE, "creep\n")
    @test ld.debugstatus_skiplevel == P.SKIP_VERY_DEEP &&
        ld.frames[h.fr1].flags & P.FR_SKIPPED == 0
    @test _tcact(ld, "u", P.EXIT_PORT, h.fr2) == (P.PL_TRACE_ACTION_CONTINUE, "up\n")
    @test ld.debugstatus_skiplevel == 1                      # levelFrame(frame) - 1
    # r: the frame itself at a port that can retry; the frame at a level with a count
    @test _tcact(ld, "r", P.CALL_PORT, h.fr2) ==
        (P.PL_TRACE_ACTION_CONTINUE, "Can't retry at this port\n")
    @test ld.debugstatus_retryFrame == 0
    @test _tcact(ld, "r", P.EXIT_PORT, h.fr2) ==
        (P.PL_TRACE_ACTION_RETRY, "retry\nretry thra9p/0 at level 2\n")
    @test ld.debugstatus_retryFrame == h.fr2
    a, t = _tcact(ld, "1r", P.CALL_PORT, h.fr2)             # a count makes it retry at any port
    @test a == P.PL_TRACE_ACTION_RETRY && t == "retry\nretry thra9p/0 at level 1\n"
    @test ld.debugstatus_retryFrame == h.fr1
    ld.debugstatus_retryFrame = 0
    @test _tcact(ld, "5r", P.CALL_PORT, h.fr2) ==
        (P.PL_TRACE_ACTION_CONTINUE, "No frame at level 5")
    @test ld.debugstatus_retryFrame == 0
end

@testset "TRACE1C traceAction: print options, trace and debug modes, spy, context (pl-trace.c:842-884)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    _tcwrite!(gd, ld, P.MODULE_system(gd), Symbol("\$set_debugger_write_options"), _TC)
    wr(k) = (
        r=Ref("");
        e=_tccap(
            () -> r[] = _tcact(ld, k, P.CALL_PORT, h.fr1)[2], ld, P.SNO_CURRENT_OUTPUT
        );
        (e, r[])
    )
    @test wr("d") == ("10", "depth\n")                       # def_arg: 10
    @test wr("7d") == ("7", "\n")                            # num_arg
    @test wr("w") == ("write", "write\n")
    @test wr("p") == ("print", "print\n")
    ld.debugstatus_tracing = true
    ld.debugstatus_debugging = true
    @test _tcact(ld, "l", P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_CONTINUE, "leap\n")
    @test !ld.debugstatus_tracing && ld.debugstatus_debugging
    @test _tcact(ld, "n", P.CALL_PORT, h.fr1)[2] == "no debug\n"
    @test !ld.debugstatus_debugging
    def = ld.frames[h.fr1].predicate
    @test _tcact(ld, "+", P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_AGAIN, "spy\n")
    @test def.flags & P.SPY_ME != 0
    @test _tcact(ld, "-", P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_AGAIN, "no spy\n")
    @test def.flags & P.SPY_ME == 0
    @test _tcact(ld, "C", P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_AGAIN, "Show context\n")
    @test ld.debugstatus_showContext
    @test _tcact(ld, "C", P.CALL_PORT, h.fr1) ==
        (P.PL_TRACE_ACTION_AGAIN, "No show context\n")
    @test !ld.debugstatus_showContext
    @test _tcact(ld, "m", P.CALL_PORT, h.fr1) ==
        (P.PL_TRACE_ACTION_AGAIN, "Exception details\nNo exception\n")
    @test _tcact(ld, "A", P.CALL_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_AGAIN
end

@testset "TRACE1C traceAction: goals g (pl-trace.c:847-849, DBG1 left row)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    lines(k) = count(==('\n'), _tcact(ld, k, P.CALL_PORT, h.fr2)[2])
    @test _tcact(ld, "g", P.CALL_PORT, h.fr2)[1] == P.PL_TRACE_ACTION_AGAIN
    l5 = lines("5g")
    @test lines("g") == l5                                   # def_arg ? 5 : num_arg
    @test lines("1g") == 2 && lines("2g") == 3 && l5 >= 3   # the echo's newline plus one line per frame
    @test lines("2g") - lines("1g") == 1
end

@testset "TRACE1C traceAction: the search / and . (pl-trace.c:752-773)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    @test _tcact(ld, ".", P.CALL_PORT, h.fr1) ==
        (P.PL_TRACE_ACTION_AGAIN, "No previous search\n")
    a, t = _tcact(ld, "/c _", P.CALL_PORT, h.fr1)
    @test a == P.PL_TRACE_ACTION_CONTINUE && t == "\n"
    @test ld.trace_find.port == P.CALL_PORT && ld.trace_find.searching
    @test ld.trace_find.type == P.TRACE_FIND_ANY
    ld.trace_find.searching = false
    ld.frames[h.fr1].flags |= P.FR_SKIPPED
    @test _tcact(ld, ".", P.CALL_PORT, h.fr1) ==
        (P.PL_TRACE_ACTION_CONTINUE, "repeat search\n")
    @test ld.trace_find.searching && ld.frames[h.fr1].flags & P.FR_SKIPPED == 0
    @test _tcact(ld, "/x", P.CALL_PORT, h.fr1) ==
        (P.PL_TRACE_ACTION_AGAIN, "\n[Illegal port specification]\n")
end

@testset "TRACE1C process_trace_action (pl-trace.c:1514-1602)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    function pta(name::Symbol, port::Int, fr::Int)
        nd = Ref(false)
        t = P.PL_new_term_ref(ld)
        P.PL_put_atom(ld, t, P.mk_sym(_TC, name))
        return P.process_trace_action(ld, fr, port, t, nd), nd[]
    end
    @test pta(:creep, P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_CONTINUE, false) &&
        ld.debugstatus_tracing
    ld.debugstatus_tracing = false
    @test pta(:continue, P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_CONTINUE, false) &&
        ld.debugstatus_tracing
    @test pta(:nodebug, P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_CONTINUE, true)
    ld.debugstatus_tracing = true
    @test pta(:leap, P.CALL_PORT, h.fr1) == (P.PL_TRACE_ACTION_CONTINUE, false) &&
        !ld.debugstatus_tracing
    @test pta(:fail, P.CALL_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_FAIL
    @test pta(:ignore, P.CALL_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_IGNORE
    @test pta(:halt, P.CALL_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_HALT
    @test pta(:skip, P.CALL_PORT, h.fr2)[1] == P.PL_TRACE_ACTION_CONTINUE
    @test ld.debugstatus_skiplevel == 2 && ld.frames[h.fr2].flags & P.FR_SKIPPED != 0
    ld.frames[h.fr2].flags &= ~P.FR_SKIPPED
    ld.debugstatus_skiplevel = P.SKIP_VERY_DEEP
    pta(:skip, P.EXIT_PORT, h.fr2)
    @test ld.debugstatus_skiplevel == P.SKIP_VERY_DEEP &&
        ld.frames[h.fr2].flags & P.FR_SKIPPED == 0
    pta(:up, P.CALL_PORT, h.fr2)
    @test ld.debugstatus_skiplevel == 1 && ld.frames[h.fr1].flags & P.FR_SKIPPED != 0   # the parent is skipped
    @test pta(:retry, P.CALL_PORT, h.fr2)[1] == P.PL_TRACE_ACTION_RETRY &&
        ld.debugstatus_retryFrame == h.fr2
    @test pta(:bogus, P.CALL_PORT, h.fr1)[1] == P.PL_TRACE_ACTION_CONTINUE   # "Unknown trace action"
    # retry(none): a bad frame warns and retries the frame itself
    ld.debugstatus_retryFrame = 0
    t = P.PL_new_term_ref(ld)
    @test P.PL_chars_to_term(ld, Vector{UInt8}(codeunits("retry(none)")), t)
    @test P.process_trace_action(ld, h.fr1, P.CALL_PORT, t, Ref(false)) ==
        P.PL_TRACE_ACTION_RETRY
    @test ld.debugstatus_retryFrame == h.fr1
    # skip(none): the same warning, then the frame itself is skipped
    ld.debugstatus_skiplevel = P.SKIP_VERY_DEEP
    ld.frames[h.fr1].flags &= ~P.FR_SKIPPED
    @test P.PL_chars_to_term(ld, Vector{UInt8}(codeunits("skip(none)")), t)
    @test P.process_trace_action(ld, h.fr1, P.CALL_PORT, t, Ref(false)) ==
        P.PL_TRACE_ACTION_CONTINUE
    @test ld.debugstatus_skiplevel == 1 && ld.frames[h.fr1].flags & P.FR_SKIPPED != 0
    ld.frames[h.fr1].flags &= ~P.FR_SKIPPED
end

@testset "TRACE1C traceInterception (pl-trace.c:1604-1685)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    @test P.traceInterception(ld, h.fr1, 0, P.CALL_PORT, nothing) == -1     # no prolog_trace_interception/4
    _tcdef!(gd, ld, P.MODULE_user(gd), :prolog_trace_interception,
        _TC[P.mk_sym(_TC, :a), P.mk_sym(_TC, :a), P.mk_sym(_TC, :a), P.mk_sym(_TC, :fail)],
        nothing)                                                            # a fact: the body argument is a term or nothing
    @test gd.bootsession
    @test P.traceInterception(ld, h.fr1, 0, P.CALL_PORT, nothing) == -1     # defined, but the boot session: built-in tracer
end

@testset "TRACE1C tracePort (pl-trace.c:482-598)" begin
    gd, ld, cl, h = _tchand(_TC)
    P = LK
    port(p) = (
        r=Ref(-1);
        t=_tccap(() -> r[] = P.tracePort(ld, h.fr1, 0, p, nothing), ld, P.SNO_USER_ERROR);
        (r[], t)
    )
    ld.debugstatus_visible = P.PORT_MASK
    ld.debugstatus_leashing = 0
    @test port(P.CALL_PORT) == (P.PL_TRACE_ACTION_CONTINUE, "")             # not tracing, no spy point
    ld.debugstatus_tracing = true
    ld.debugstatus_suspendTrace = 1
    @test port(P.CALL_PORT) == (P.PL_TRACE_ACTION_CONTINUE, "")             # suspended
    ld.debugstatus_suspendTrace = 0
    ld.debugstatus_skiplevel = 0
    @test port(P.CALL_PORT) == (P.PL_TRACE_ACTION_CONTINUE, "")             # skiplevel < level
    ld.debugstatus_skiplevel = P.SKIP_VERY_DEEP
    ld.debugstatus_visible = P.EXIT_PORT
    @test port(P.CALL_PORT) == (P.PL_TRACE_ACTION_CONTINUE, "")             # port not visible
    ld.debugstatus_visible = P.PORT_MASK
    a, t = port(P.CALL_PORT)                                                 # the built-in tracer, not leashed: goal line, newline
    @test a == P.PL_TRACE_ACTION_CONTINUE && occursin("(1) thra9p", t) && endswith(t, "\n")
    # leashed: the command comes from user_input
    ld.debugstatus_leashing = P.CALL_PORT
    for (inp, act) in (("f\n", P.PL_TRACE_ACTION_FAIL), ("i\n", P.PL_TRACE_ACTION_IGNORE))
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(codeunits(inp)))
        s = P.Sopenmem(bufp, Ref(length(inp)), "r")
        orig = ld.IO_streams[P.SNO_USER_INPUT + 1]
        ld.IO_streams[P.SNO_USER_INPUT + 1] = s
        a, t = try
            port(P.CALL_PORT)
        finally
            ld.IO_streams[P.SNO_USER_INPUT + 1] = orig
        end
        @test a == act
        @test occursin(" ? ", t)
        @test ld.debugstatus_tracing && ld.debugstatus_skiplevel == P.SKIP_VERY_DEEP
    end
end
