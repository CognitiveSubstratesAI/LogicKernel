# ORIGINAL: WAM1's gate: the leaf helpers of pl-wam.c's break hook (src/pl-wam.jl), swipl-devel 18168e629eab.
# test/core_lang/test_wam1_swipl.jl — grow_trail_ptr (pl-wam.c:1528). The rows this lane wrote for its own protect_var, unify_gl and
#   put_call_goal were deleted when the stack carried WAMGAP1's versions of those three (0-based positions, a different signature):
#   test/core_lang/test_wamgap1_swipl.jl tests them.
#   * EXPECTED VALUES: none of the four is reachable from a predicate (they run only inside callBreakHook, which `prolog:break_hook/7`
#     reaches under the debugger's break points; swipl 10.1.20 cannot be asked about them alone), so every value is HAND-WRITTEN from the C
#     at the pin: what the C stores where (unify_gl: `setVar(*g); *l = makeRefG(g)` for an unbound variable, `*g = *l` for a constant),
#     the order of put_call_goal's arguments (`*gp++ = fd->functor; unify_gl(gp++, ap++, false)`), protect_var's one new term
#     reference, grow_trail_ptr's push after `ensureGlobalSpace(0, ALLOW_GC)`. Each row's value is written in the row, not read back
#     from the function under test; a model is plain Julia arithmetic (positions, counts), never the kernel's own helper.
#   * DIVERGES (see src/pl-wam.jl): no variable lives in a frame slot, so "the local variable is bound to `g`" is the slot's global cell
#     `q` bound to a reference to `g` (trailed below `mark_bar`); the rows read `ld.gstack[q]` and the trail for it.
#   * The rows are white-box on `ld` (the kernel has no other view of a slot or the trail); a deliberate wrong value MUST fail a row
#     (the mutants of tools/mutants/WAM1.py name the rows they expect to fail).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"A database with the facts `facts` (heads) and its engine; `(db, ld)`."
function _w1_db(facts::_R...)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    for f in facts
        _radd!(db, f)
    end
    return db, db.ld
end

"A fresh unbound global cell at position `q` (its word 0)."
function _w1_cell!(ld)
    q = LK.allocGlobalCells!(ld, 1)
    ld.gstack[q] = LK.word(0)
    return q
end

@testset "grow_trail_ptr: one trail entry for the cell, in order; a refused limit pushes nothing" begin
    db, ld = _w1_db()
    c1 = _w1_cell!(ld)
    c2 = _w1_cell!(ld)
    fid = LK.PL_open_foreign_frame(ld)
    n0 = length(ld.trail)
    @test LK.grow_trail_ptr(ld, c1) === true
    @test length(ld.trail) == n0 + 1                            # exactly one entry
    @test LK._trail_pos(ld.trail[n0 + 1]) == c1                 # the cell's position
    @test !LK.isTrailVal(ld.trail[n0 + 1])                      # an address entry, not an assignment's value entry
    @test LK.grow_trail_ptr(ld, c2) === true
    @test length(ld.trail) == n0 + 2
    @test LK._trail_pos(ld.trail[n0 + 1]) == c1                 # the earlier entry is left alone
    @test LK._trail_pos(ld.trail[n0 + 2]) == c2                 # and the new one is on top
    # the limit AT the use (not below it): zero cells asked for still fit, so the call goes through
    c4 = _w1_cell!(ld)
    lim1 = ld.stacks_limit
    ld.stacks_limit = LK._stacks_in_use(ld, 0)
    @test LK.grow_trail_ptr(ld, c4) === true
    @test length(ld.trail) == n0 + 3
    @test LK._trail_pos(ld.trail[n0 + 3]) == c4
    ld.stacks_limit = lim1
    # the limit refuses: `ensureGlobalSpace(0)` raises the overflow, nothing is trailed (the third cell is not on the trail)
    c3 = _w1_cell!(ld)
    # room is the MODELLED size (`_globalMax`, the pin's hasGlobalSpace): a limit of 0 alone refuses only a growth, so the
    # model is put below `gTop` as well
    lim0, size0 = ld.stacks_limit, ld.global_size
    ld.stacks_limit = 0
    ld.global_size = ld.gTop - LK.STACK_NALLOC_SLACK
    @test LK.grow_trail_ptr(ld, c3) === false
    @test length(ld.trail) == n0 + 3
    @test ld.exception_term != 0                                # the pending resource error
    ld.stacks_limit, ld.global_size = lim0, size0
    LK.PL_clear_exception(ld)
end
