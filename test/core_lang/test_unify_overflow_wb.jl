# ORIGINAL: S13DIVPRIMS3: the overflow codes of pl-prims.c's unifier, `unify_ptrs`' retry and `skip_list`'s cycle test (swipl-devel 18168e629eab).
# allow-new-artifact: S13DIVPRIMS3, white-box rows no Prolog goal can ask: the code a unification answers when its cells do not fit
# test/core_lang/test_unify_overflow_wb.jl
#   Expected values: the C text (pl-prims.c unify_simple_ptrs, do_unify, unify_ptrs, skip_list, failed_unify_with_occurs_check); swipl has no
#   predicate that shows them. The lengths of cyclic lists are asked of swipl in test_s13divprims_swipl.jl (rows sk01 to sk04).
# UNVERIFIED: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-prims.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A fresh engine with a foreign frame open."
function _uo_engine()
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    LK.PL_open_foreign_frame(db.ld)
    return db.ld
end

"Fill the global stack so that `room` cells are left under its modelled size."
function _uo_room!(ld, room::Int)::Nothing
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - room)
    @assert LK._globalMax(ld) - ld.gTop == room
    return nothing
end

"A term reference to a fresh attributed variable, and the position of its cell."
function _uo_attvar(ld)::Tuple{Int, Int}
    t = LK.PL_new_term_ref(ld)
    x = LK._slot_new_var!(ld, t + 1)
    g0 = ld.gTop
    LK.put_new_attvar(
        ld, x, LK._atom_word!(ld, _rs("a")), (LK.DU_WORD, LK._atom_word!(ld, _rs("v")), 0)
    )
    return t, g0 + 2                                        # the link cell is g0 + 1, the attvar cell after it
end

"A term reference holding the atom `s`."
function _uo_atom(ld, s::String)::Int
    t = LK.PL_new_term_ref(ld)
    ld.slots[t + 1] = LK._atom_word!(ld, _rs(s))
    return t
end

"A term reference holding `f(w1, w2)`, and the position of its functor cell."
function _uo_pair(ld, w1, w2)::Tuple{Int, Int}
    q = LK.allocGlobalCells!(ld, 3)
    ld.gstack[q] = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rs("f")), 2)
    ld.gstack[q + 1] = w1
    ld.gstack[q + 2] = w2
    t = LK.PL_new_term_ref(ld)
    ld.slots[t + 1] = LK.consPtr(q, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    return t, q
end

_uo_alerted(ld) = ((@atomic :monotonic ld.alerted) & LK.ALERT_WAKEUP) != 0

@testset "an attributed variable's binding needs 7 cells: GLOBAL_OVERFLOW, nothing bound" begin
    for swap in (false, true)
        ld = _uo_engine()
        v, av = _uo_attvar(ld)
        c = _uo_atom(ld, "c")
        l1, l2 = swap ? (-(c + 1), -(v + 1)) : (-(v + 1), -(c + 1))
        _uo_room!(ld, LK.BIND_GLOBAL_SPACE - 1)
        @test !LK.hasGlobalSpace(ld, 0)
        @test LK.do_unify_cells(ld, l1, l2) == LK.GLOBAL_OVERFLOW
        @test LK.isAttVar(ld.gstack[av])
        @test !_uo_alerted(ld)
        @test ld.exception_term == 0

        size0 = LK._sizeStackP(ld, :global)
        @test LK.unify_ptrs_cells(ld, l1, l2)               # makes room, unifies again
        @test LK._sizeStackP(ld, :global) > size0
        @test ld.gstack[av] == LK._atom_word!(ld, _rs("c"))
        @test _uo_alerted(ld)
        @test ld.exception_term == 0
    end
    # exactly 7 cells are enough
    ld = _uo_engine()
    v, av = _uo_attvar(ld)
    c = _uo_atom(ld, "c")
    _uo_room!(ld, LK.BIND_GLOBAL_SPACE)
    @test LK.do_unify_cells(ld, -(v + 1), -(c + 1)) == LK.BOOLEX_TRUE
    @test ld.gstack[av] == LK._atom_word!(ld, _rs("c"))
end

# pl-incl.h:2660-2670: hasGlobalSpace(n) is hasStackSpace(n, 0), which keeps BIND_TRAIL_SPACE entries free; overflowCode(n) names the trail
@testset "an attributed variable's binding needs 6 trail entries: TRAIL_OVERFLOW, nothing bound" begin
    for swap in (false, true)
        ld = _uo_engine()
        v, av = _uo_attvar(ld)
        c = _uo_atom(ld, "c")
        l1, l2 = swap ? (-(c + 1), -(v + 1)) : (-(v + 1), -(c + 1))
        ld.trail_spare += LK._trailMax(ld) - length(ld.trail) - (LK.BIND_TRAIL_SPACE - 1)
        @test !LK.hasGlobalSpace(ld, 0)
        @test LK.overflowCode(ld, 0) == LK.TRAIL_OVERFLOW
        @test LK.do_unify_cells(ld, l1, l2) == LK.TRAIL_OVERFLOW
        @test LK.isAttVar(ld.gstack[av])
        @test !_uo_alerted(ld)
        ld.trail_spare -= 1                                 # exactly 6 entries are enough
        @test LK.hasGlobalSpace(ld, 0)
        @test LK.do_unify_cells(ld, l1, l2) == LK.BOOLEX_TRUE
        @test ld.gstack[av] == LK._atom_word!(ld, _rs("c"))
    end
end

@testset "two local variables: GLOBAL_OVERFLOW when gTop+1 >= gMax" begin
    for (room, rc) in ((1, LK.GLOBAL_OVERFLOW), (2, LK.BOOLEX_TRUE))
        ld = _uo_engine()
        a, b = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        ld.slots[a + 1] = LK.word(0)
        ld.slots[b + 1] = LK.word(0)
        _uo_room!(ld, room)
        @test LK.do_unify_cells(ld, -(a + 1), -(b + 1)) == rc
        @test LK.isVar(ld.slots[a + 1]) == (rc != LK.BOOLEX_TRUE)
    end
end

@testset "inside a compound: the code leaves do_unify, the cycle links are taken back" begin
    ld = _uo_engine()
    v, av = _uo_attvar(ld)
    ac, ad = LK._atom_word!(ld, _rs("c")), LK._atom_word!(ld, _rs("d"))
    t1, q1 = _uo_pair(ld, LK.makeRefG(av), ad)
    t2, q2 = _uo_pair(ld, ac, ad)
    f = ld.gstack[q1]
    _uo_room!(ld, 0)
    @test LK.do_unify_cells(ld, -(t1 + 1), -(t2 + 1)) == LK.GLOBAL_OVERFLOW
    @test isempty(ld.cycle_cells)
    @test ld.gstack[q1] == f && ld.gstack[q2] == f
    # global positions ride the temporary handles over the retry
    top = ld.tmp_top
    @test LK.unify_ptrs_cells(ld, av, q2 + 1)
    @test ld.tmp_top == top
    @test LK.unify_ptrs_cells(ld, -(t1 + 1), -(t2 + 1))
    @test ld.gstack[av] == ac
end

@testset "unify_ptrs with flags 0, or at the limit, raises the overflow and fails" begin
    for limited in (false, true)
        ld = _uo_engine()
        v, av = _uo_attvar(ld)
        c = _uo_atom(ld, "c")
        _uo_room!(ld, 0)
        limited && (ld.stacks_limit = 1)
        @test !LK.unify_ptrs_cells(ld, -(v + 1), -(c + 1), limited ? LK.ALLOW_SHIFT : 0)
        @test ld.exception_term != 0
        @test LK.isAttVar(ld.gstack[av])
        LK.PL_clear_exception(ld)
    end
end

@testset "the occurs check's error is raised with the collector blocked, and unblocks it" begin
    ld = _uo_engine()
    x = LK.PL_new_term_ref(ld)
    p = LK._slot_new_var!(ld, x + 1)
    t, _ = _uo_pair(ld, LK.makeRefG(p), LK._atom_word!(ld, _rs("d")))
    b0, s0 = ld.gc.status.blocked, ld.shift_status.blocked
    @test LK.unify_with_occurs_check_cells(ld, -(x + 1), -(t + 1), LK.OCCURS_CHECK_ERROR) ==
        LK.BOOLEX_FALSE
    @test ld.exception_term != 0
    @test (ld.gc.status.blocked, ld.shift_status.blocked) == (b0, s0)
    LK.PL_clear_exception(ld)
end

@testset "skip_list ends where two cells hold the same list" begin
    ld = _uo_engine()
    q = LK.allocGlobalCells!(ld, 3)                         # L = [a|L], the word of L in the slot and in the tail
    w = LK.consPtr(q, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    ld.gstack[q] = ld.functor_dot2
    ld.gstack[q + 1] = LK._atom_word!(ld, _rs("a"))
    ld.gstack[q + 2] = w
    t = LK.PL_new_term_ref(ld)
    ld.slots[t + 1] = w
    @test LK.skip_list_cells(ld, -(t + 1)) == (1, LK.DU_WORD, w, q + 2)
end

"A new term reference holding `f(X1, ..., X40)`, then two free ones, with local room for three references more and no growth."
function _uo_full_local(ld)::Int
    q = LK.allocGlobalCells!(ld, 41)
    ld.gstack[q] = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rs("f")), 40)
    t = LK.PL_new_term_refs(ld, 3)
    ld.slots[t + 1] = LK.consPtr(q, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    ld.lMax = ld.lTop + 3
    ld.stacks_limit = 1
    return t
end

@testset "a variable walk whose references do not fit the local stack raises, fails and leaves no mark (S13DIVPRIMS4)" begin
    ctx = LK.control_t{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    for walk in (
        (ld, t) -> LK.free_variables_loop_cells(ld, -(t + 1), t + 2)[1] == LK.TV_EXCEPTION,
        (ld, t) ->
            LK.term_variables_to_termv_cells(ld, t, typemax(Int), 0)[1] == LK.TV_EXCEPTION,
        (ld, t) -> LK.pl_free_variable_set3_va(ld, t, 3, ctx) == LK.FFALSE
    )
        ld = _uo_engine()
        t = _uo_full_local(ld)
        @test walk(ld, t)
        @test ld.exception_term != 0
        LK.unvisit_marked_cells(ld)                         # what the caller of the first walk does
        @test isempty(ld.cycle_vstack) && !any(ld.tv_seen)
        LK.PL_clear_exception(ld)
    end
end
