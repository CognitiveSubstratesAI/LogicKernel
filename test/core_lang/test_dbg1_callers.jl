# ORIGINAL: LK-ONLY — DBG1: the callers of the backtrace printing LB7 ported (pl-error.c printMessagev :1112, pl-cont.c put_environment :216, pl-init.c printCrashContext :2151-2230, target af9e2e7e). Expected values are hand-written from the C (the callers write to Serror, which the kernel collects on `ld.messages`: each testset names the lines it follows). The tracer action `g` (pl-trace.c:847-848) and the interrupt handler's `g` (:2076) have no row: neither `traceAction` nor the interrupt handler exists in the kernel (handoff evidence/DBG1/handoff.md).
# allow-new-artifact: DBG1, the test of the callers of PL_backtrace (pl-error.c:1112, pl-cont.c:216, pl-init.c:2151-2230)
# test/core_lang/test_dbg1_callers.jl — what DBG1 added, checked on the code:
#   * `printMessagev`'s recursive-call branch collects the 5-frame backtrace (flag PL_BT_SAFE) after the message term, and only in that branch;
#   * `put_environment`'s shift_check line names the clause number and is followed by the 10-frame backtrace; flag off: no line;
#   * `printCrashContext`: the lines in upstream's order, the collection branch, the `running` guard, the SWIPL_DEBUG_GC_STACK lines.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-error.jl, src/pl-cont.jl, src/pl-init.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _D = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# frames as test_lb7_backtrace.jl's `_lbhand`: z (off the stack) <- fr1 (thra9p/0, a clause) <- fr2 (thra9p/0, no clause) <- frF (between/3, foreign)
# `query=true`: z is the environment frame of an open `true/0` query, so the walk ends at a query's top frame. Printing goals
# needs it: `existingFrame` (pl-wam.c) accepts a frame only when its parent chain reaches such a frame, each frame on the way
# passing `isFrame`, and `prolog_frame_attribute/3` goes through it.
function _dbhand(::Type{T}, gd=LK.PL_global_data{T}(); query::Bool=false) where {T}
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    user = LK.MODULE_user(gd)
    head = LK.mk_sym(T, :thra9p)
    proc = LK.lookupProcedure(head, 0, user)
    # a rule of two goals: its code holds the address a frame suspended in the first goal has (a fact's one instruction holds none)
    body = mk_expr(
        T, T[LK.mk_sym(T, Symbol(",")), LK.mk_sym(T, :dbg1g1), LK.mk_sym(T, :dbg1g2)]
    )
    cl = LK.compileClause(gd, ld, head, body, proc, user)
    cref = LK.ClauseRef{T}(nothing, LK.word(0), cl, nothing)
    if query
        ptrue = LK.isCurrentProcedure(
            LK.sym_key(LK.mk_sym(T, Symbol("true"))), 0, LK.MODULE_system(gd)
        )
        LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, ptrue, 0)
        z = ld.environment_frame
    else
        z = LK.pushFrame!(ld, ld.lTop)
        ld.frames[z].predicate = cl.predicate
        ld.frames[z].parent = 0
        ld.frames[z].level = UInt32(0)
        ld.lTop = LK.argFrameP(ld.frames[z].base, 0)
    end
    push(pred, clause, parent, level, nargs) =
        _dbframe!(ld, pred, clause, parent, level, nargs)
    fr1 = push(cl.predicate, cref, z, 1, Int(cl.variables))
    fr2 = push(cl.predicate, nothing, fr1, 2, 0)
    fdef =
        LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(T, :between)), 3, LK.MODULE_system(gd)).definition
    frF = push(fdef, nothing, fr2, 3, 3)
    query || (ld.frames[z].base = 1 << 60)     # off the stack: `PL_step_context` stops there
    LK.PL_open_foreign_frame(ld)
    # the instruction after the call of the first goal: a goal printed with the frames may collect, and the collector reads the code of
    # `fr1`'s clause from this address to its end
    ret = LK.Code(cl, 1)
    while LK.decode(ret) != LK.I_CALL
        ret = LK.stepPC(ret)
    end
    ret = LK.stepPC(ret)
    ld.frames[frF].programPointer = ret
    ld.frames[fr2].programPointer = ret
    ld.environment_frame = frF
    return gd, ld, cl, fdef, (; z, fr1, fr2, frF)
end

# one hand-made frame at `lTop`: the flags of its parent (the magic `isFrame` reads, when the parent is a real frame) and
# `nargs` argument cells holding an atom
function _dbframe!(ld::LK.PL_local_data{T}, pred, clause, parent, level, nargs) where {T}
    fr = LK.pushFrame!(ld, ld.lTop)
    f = ld.frames[fr]
    LK.setNextFrameFlags(f, ld.frames[parent])
    f.predicate = pred
    f.clause = clause
    f.parent = parent
    f.level = UInt32(level)
    arg = LK._atom_word!(ld, LK.mk_sym(T, :dbg1arg))
    for i in 0:(nargs - 1)
        ld.slots[LK.argFrameP(f.base, i) + 1] = arg
    end
    ld.lTop = LK.argFrameP(f.base, nargs)
    return fr
end

# the texts collected on `ld.messages` after the first `n0`
_dbtexts(ld, n0) = String[LK.sym_text(m[2]) for m in ld.messages[(n0 + 1):end]]

@testset "DBG1 printMessagev collects PL_backtrace(5, 1) in the recursive-call branch (pl-error.c:1105-1113)" begin
    # an UNBOOTED database (`setupProlog`): a booted copy (`PL_global_data{T}()`) defines print_message/2, so printMessage would
    # not take the fallback branch these rows follow (pl-error.c:1105-1113)
    gd, ld, cl, fdef, h = _dbhand(_D, LK.setupProlog(_D))
    expected = LK.PL_backtrace_string(ld, 5, LK.PL_BT_SAFE)
    @test expected !== nothing && !isempty(expected)        # both sides non-empty
    # depth 5 over three frames on the stack: the walk ends at z, which lies above `lTop`. `PL_step_context` returns false
    # without moving (pl-trace.c:1698-1699) and the loop `while(depth > 0 && ctx.fr)` of `_PL_backtrace` ignores that, so
    # z's line, the invalid reference, takes the two remaining places
    @test count(==('\n'), expected) == 5
    @test endswith(expected, "  <invalid frame reference $(h.z)>\n"^2)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, LK.mk_sym(_D, :dbg1msg))
    # a bare database has no print_message/2: the else branch, in_print_message 1 <= OK_RECURSIVE * 2
    n0 = length(ld.messages)
    @test LK.printMessage(ld, :error, t)
    tx = _dbtexts(ld, n0)
    @test length(tx) == 4                                   # the text, the term, the newline, the backtrace
    @test tx[1] == "print_message/2: recursive call: "
    @test tx[3] == "\n"
    @test tx[4] == expected
    @test ld.in_print_message == 0
    # in_print_message 21 > OK_RECURSIVE * 2: the other branch, no backtrace
    ld.in_print_message = 2 * LK.OK_RECURSIVE
    n1 = length(ld.messages)
    LK.printMessage(ld, :error, t)
    @test _dbtexts(ld, n1) == ["printMessage(): recursive call\n"]
    ld.in_print_message = 0
    # the depth is 5: more frames than 5 give five lines
    ld.environment_frame = h.frF
    for lvl in 1:4                                          # four more frames of between/3 above frF
        fr = LK.pushFrame!(ld, ld.lTop)
        ld.frames[fr].predicate = fdef
        ld.frames[fr].parent = ld.environment_frame
        ld.frames[fr].level = UInt32(3 + lvl)
        ld.lTop = LK.argFrameP(ld.frames[fr].base, 3)
        ld.environment_frame = fr
    end
    five = LK.PL_backtrace_string(ld, 5, LK.PL_BT_SAFE)
    @test count(==('\n'), five) == 5
    n2 = length(ld.messages)
    LK.printMessage(ld, :error, t)
    @test _dbtexts(ld, n2)[4] == five
end

const _DB_SC_PROGRAM = raw"""
dbg1_mem(a).
dbg1_mem(b).
dbg1_mem(c).
dbg1_fc_ite(X) :- ( shift_for_copy(f), dbg1_mem(Y), Y == b -> X = Y ; X = none ).
dbg1_on(X) :- set_prolog_flag(shift_check, true), once(reset(dbg1_fc_ite(X), _, _)).
dbg1_off(X) :- set_prolog_flag(shift_check, false), once(reset(dbg1_fc_ite(X), _, _)).
dbg1_nop.
dbg1_a(0, X) :- !, dbg1_fc_ite(X).
dbg1_a(N, X) :- N1 is N-1, dbg1_b(N1, X), dbg1_nop.
dbg1_b(0, X) :- !, dbg1_fc_ite(X).
dbg1_b(N, X) :- N1 is N-1, dbg1_a(N1, X), dbg1_nop.
dbg1_deep(X) :- set_prolog_flag(shift_check, true), once(reset(dbg1_a(13, X), _, _)).
"""

# run one goal `name/1` to its first answer on a fresh kernel; the engine is returned for its `messages`
function _db_run(names::Vector{String})
    gd = LK.PL_global_data{_D}()
    ld = LK.PL_local_data{_D}(gd)
    f = joinpath(mktempdir(), "dbg1sc.pl")
    write(f, _DB_SC_PROGRAM)
    st, ball = LK.load_file!(gd, ld, f)
    @test st === :ok
    out = Tuple{String, Int, Int}[]                        # name, messages before, after
    for name in names
        proc = LK.isCurrentProcedure(
            LK.sym_key(LK.mk_sym(_D, Symbol(name))), 1, LK.MODULE_user(gd)
        )
        @test proc !== nothing
        n0 = length(ld.messages)
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, LK.mk_var(_D, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, (name, n0, length(ld.messages)))
    end
    return ld, out
end

@testset "DBG1 put_environment: shift_check names the clause and prints the stack (pl-cont.c:210-218)" begin
    ld, runs = _db_run(["dbg1_on", "dbg1_off", "dbg1_deep"])
    on = _dbtexts(ld, runs[1][2])[1:(runs[1][3] - runs[1][2])]
    i = findfirst(x -> startswith(x, "Shift: "), on)
    @test i !== nothing
    if i !== nothing
        # `Sdprintf("Shift: clause %d of %s: active choice-point in slot %d.  Stack:\n", clauseNo(cl, 0), predicateName(..), i)`
        @test occursin(
            r"^Shift: clause 1 of dbg1_fc_ite/1: active choice-point in slot \d+\.  Stack:\n$",
            on[i]
        )
        # `PL_backtrace(10,1)` follows the line: PL_BT_SAFE frames, `  [level] name/arity ...`
        @test i < length(on)
        @test startswith(on[i + 1], "  [")
        @test occursin("dbg1_fc_ite/1", on[i + 1])
        @test endswith(on[i + 1], "\n")
    end
    # fourteen frames of alternating predicates (no run of one predicate): `PL_backtrace(10,1)` writes ten lines, not nine or eleven
    dp = _dbtexts(ld, runs[3][2])[1:(runs[3][3] - runs[3][2])]
    k = findfirst(x -> startswith(x, "Shift: "), dp)
    @test k !== nothing
    if k !== nothing && k < length(dp)
        @test count(==('\n'), dp[k + 1]) == 10
        @test occursin("dbg1_b/2", dp[k + 1]) && occursin("dbg1_a/2", dp[k + 1])
    end
    # the flag off: no line
    off = _dbtexts(ld, runs[2][2])[1:(runs[2][3] - runs[2][2])]
    @test !any(x -> startswith(x, "Shift: "), off)
end

"The text `printCrashContext(gd, ld, \"TESTSIG\")` writes to `user_error` (a memory stream for the call)."
function _dbg1_report(gd, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        LK.printCrashContext(gd, ld, "TESTSIG")
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    b = bufp[]
    return (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
end

@testset "DBG1 printCrashContext (pl-init.c:2151-2230)" begin
    gd, ld, cl, fdef, h = _dbhand(_D; query=true)      # the with-arguments section prints goals
    ld.statistics.inferences = 1234
    # twelve more frames above frF, alternating two predicates (no run of one predicate), so the depth 10 of the report is reached
    for lvl in 1:12
        ld.environment_frame = _dbframe!(
            ld, isodd(lvl) ? cl.predicate : fdef, nothing, ld.environment_frame, 3 + lvl,
            isodd(lvl) ? 0 : 3
        )
    end
    LK.PL_open_foreign_frame(ld)        # the term references `writeFrameGoal` makes lie above the last frame
    safe = LK.PL_backtrace_string(ld, 10, LK.PL_BT_SAFE)
    full = LK.PL_backtrace_string(ld, 10, 0)
    @test !isempty(safe) && !isempty(full)
    @test count(==('\n'), safe) == 10                        # depth 10 of 15 frames
    @test full != safe                                      # both sections differ: the with-arguments one is not the safe text
    n0 = length(ld.messages)
    # the report prints the counter before it writes any stack; writing a stack can run goals, which count (the two calls above did)
    ld.statistics.inferences = 1234
    out = _dbg1_report(gd, ld)
    @test !gd.printCrashContext_running
    @test occursin(
        r"^Time: \w{3} \w{3} [ \d]\d \d\d:\d\d:\d\d \d{4}\nInferences: 1234\nThread: \d+ \(.*\)\n",
        out
    )
    without = "\n\nPROLOG STACK (without arguments):\n"
    with = "\n\nPROLOG STACK (with arguments; may crash if data is corrupted):\n"
    @test endswith(out, without * safe * with * full)
    @test _dbtexts(ld, n0) ==
        ["os/pl-cstack.c:949 C-stack dumps are not supported on this platform\n"]
    # a collection running: its line, the stack is safe, and the section with arguments is left out
    # printCrashContext restores the mask of the collection's start: here the mask of this process
    LK._c_sigprocmask(LK.SIG_BLOCK, nothing, ld.gc.saved_sigmask)
    ld.gc.status.active = true
    ld.gc.stats.totals.collections = 7
    ld.statistics.inferences = 1234
    out = _dbg1_report(gd, ld)
    @test occursin("Inferences: 1234\nRunning GC: 7-th garbage collection]\nThread: ", out)
    @test endswith(out, without * safe)
    @test !occursin("with arguments", out)
    ld.gc.status.active = false
    # SWIPL_DEBUG_GC_STACK: the SHIFT and GC lines, each with its saved C backtrace
    ld.shift_status.inferences = 55
    ld.gc.inferences = 66
    n2 = length(ld.messages)
    out = withenv(() -> _dbg1_report(gd, ld), "SWIPL_DEBUG_GC_STACK" => "1")
    # print_backtrace_named is an Sdprintf of the fallback (pl-cstack.c:946-950): its line stands in the report after each of the two
    nostack = "os/pl-cstack.c:949 C-stack dumps are not supported on this platform\n"
    @test occursin(
        "Last stack shift at 55 inferences\n" * nostack *
        "Last garbage collect at 66 inferences\n" * nostack * without,
        out
    )
    @test length(ld.messages) == n2 + 3
    # not set: neither line (the same counters)
    out = withenv(() -> _dbg1_report(gd, ld), "SWIPL_DEBUG_GC_STACK" => nothing)
    @test !occursin("Last ", out)
    # the counters zero: no line even with the variable
    ld.shift_status.inferences = 0
    ld.gc.inferences = 0
    out = withenv(() -> _dbg1_report(gd, ld), "SWIPL_DEBUG_GC_STACK" => "1")
    @test !occursin("Last ", out)
    # the running guard: one line, and the flag is left as it was
    gd.printCrashContext_running = true
    @test _dbg1_report(gd, ld) == "Recursive crash; omitting crash report\n"
    @test gd.printCrashContext_running
    gd.printCrashContext_running = false
end
