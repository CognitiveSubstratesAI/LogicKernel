# ORIGINAL: LK-ONLY — `debugmode` on another thread's engine, with threads that run (audit D-1665 item 2), and its flag DBG_ALL (S13DIVGC; pl-trace.c
# `debugmode`, `enlargeMinFreeStacks`; pl-thread.c `set_thread`; swipl-devel 18168e629eab).
# test/core_lang/test_s13divgc_thr_swipl.jl
# The first testset runs one goal here and in swipl: which engine's stacks shift, and when. The second reads the query records, which no goal can name:
# its values are read off the C.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl, src/pl-thread.jl, src/pl-gcdriver.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A booted database whose engine is the calling task's, as the main thread, with an open foreign frame."
function _dt_new()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# The owner waits while main sets its debug mode, then counts its shifts before and after a collection; `third` collects without a debug mode.
# main's own global stack is made tight first: `shiftTightStacks(void)` is the calling thread's.
_dt_shifts(k) = "statistics(local_shifts,L$k), statistics(global_shifts,G$k), statistics(trail_shifts,T$k)"
_dt_diff(d, a, b) = "DL$d is L$b-L$a, DG$d is G$b-G$a, DT$d is T$b-T$a"
const _DT_GOAL = """
    thread_self(Me),
    thread_create(( $(_dt_shifts(0)), thread_send_message(Me, ready), thread_get_message(go), $(_dt_shifts(1)), garbage_collect, $(_dt_shifts(2)),
        $(_dt_diff(1, 0, 1)), $(_dt_diff(2, 1, 2)), thread_self(O), thread_property(O, debug_mode(OM)),
        thread_send_message(Me, owner(d(DL1,DG1,DT1), d(DL2,DG2,DT2), OM)) ), Owner),
    thread_create(( $(_dt_shifts(3)), thread_get_message(go), garbage_collect, $(_dt_shifts(4)), $(_dt_diff(3, 3, 4)),
        thread_self(H), thread_property(H, debug_mode(HM)), thread_send_message(Me, third(d(DL3,DG3,DT3), HM)) ), Third),
    thread_get_message(ready),
    statistics(global, Size), '\$set_prolog_stack'(global, min_free, _, Size),
    statistics(global_shifts, G5), set_thread(Owner, debug_mode(true)), statistics(global_shifts, G6), DG5 is G6-G5,
    thread_send_message(Owner, go), thread_send_message(Third, go),
    thread_get_message(owner(X1,X2,XM)), thread_get_message(third(Y,YM)), thread_join(Owner), thread_join(Third),
    current_prolog_flag(debug, MM),
    format(atom(R), "~w", [r(owner(X1,X2,XM),third(Y,YM),main(DG5,MM))])"""


@testset "set_thread(Id, debug_mode(true)): the caller's stacks shift at once, the owner's at its next check, no third's (pl-thread.c:3083)" begin
    # swipl 10.1.20's line
    expected = "r(owner(d(0,0,0),d(1,1,1),true),third(d(0,0,0),false),main(1,false))"
    _R_SWIPL &&
        @test _rswipl([], []; main_text="main :- $(_DT_GOAL), write(R), nl.") == [expected]
    gd, ld = _dt_new()
    try
        t = LK.PL_new_term_refs(ld, 3)                          # Goal-R
        LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits("($(_DT_GOAL))-R")), t) ||
            error("the goal is not read")
        LK._PL_get_arg(ld, 1, t, t + 1)
        LK._PL_get_arg(ld, 2, t, t + 2)
        @test LK.callProlog(gd, ld, LK.MODULE_user(gd).index, t + 1, LK.PL_Q_PASS_EXCEPTION)
        @test LK.PL_exception(ld, 0) == 0
        @test LK.sym_text(lk_answer(ld, t + 2)) == expected
    finally
        LK.TLD_set_LD(nothing)
    end
end

@testset "DBG_ALL reaches every open query; without it the mode ends with the query (pl-trace.c:2244-2249)" begin
    gd, ld = _dt_new()
    try
        caller = LK.PL_local_data{_R}(gd)                       # another engine calls: no message is sent, so no goal runs inside the queries
        always = LK.lookupProcedure(LK.mk_sym(_R, Symbol("true")), 0, LK.MODULE_system(gd))
        for flags in (LK.DBG_ALL, UInt32(0))
            ld.debugstatus_debugging = false
            outer = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NODEBUG, always, 0)
            q1 = ld.query
            fid = LK.PL_open_foreign_frame(ld)
            inner = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NODEBUG, always, 0)
            q2 = ld.query
            @test q1 != q2 && ld.queries[q2].parent == q1
            @test !ld.queries[q1].debugSave && !ld.queries[q2].debugSave
            @test LK.debugmode(ld, true, nothing, flags, caller)
            on = flags == LK.DBG_ALL
            @test ld.debugstatus_debugging && ld.queries[q2].debugSave == on &&
                ld.queries[q1].debugSave == on
            LK.PL_cut_query(ld, inner)
            LK.PL_close_foreign_frame(ld, fid)
            LK.PL_cut_query(ld, outer)
            @test ld.query != q1 && ld.debugstatus_debugging == on
        end
    finally
        LK.TLD_set_LD(nothing)
    end
end
