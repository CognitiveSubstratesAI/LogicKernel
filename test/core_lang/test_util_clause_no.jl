# ORIGINAL: CLAPROC2 white-box rows (audit D-1333 (b)) — pl-util.c `clauseNo` (:262 at the pin 18168e62) and `isUserSystemPredicate`
# (:295). LK-only: neither is a Prolog-visible predicate (`clauseNo` feeds the tracer's and the debugger's messages, `isUserSystemPredicate`
# `predicateName`), so swipl cannot be asked; the expected values are HAND-WRITTEN from the C:
#     clauseNo: i = 1; for each clause in the predicate's list { if visibleClause(c, gen) { if c == cl return i; } i++; }  return -1;
#               (gen 0 = the current generation; NOTE `i++` runs for EVERY listed clause: an erased clause still in the list takes its number)
#     isUserSystemPredicate: P_LOCKED && GD->halt.cleaning != CLN_DATA && isCurrentProcedure(functor, MODULE_user)
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# test/core_lang/test_util_clause_no.jl — on every term type:
#   * clauseNo: the three clauses of a dynamic predicate are 1, 2, 3 at the current generation (gen 0) and at that generation given;
#   * a generation before the clause was created: -1; a clause compiled but not in the list: -1;
#   * a retracted clause still in the list: -1 at the current generation, its own number at the generation before, and the clauses after it
#     KEEP their numbers (the `i++` runs for the erased one too);
#   * isUserSystemPredicate: a locked system predicate is false before `autoImport` makes it visible in `user`, true after; false while
#     `halt_cleaning == CLN_DATA`; an unlocked user predicate is false.
# Mutation-tested by tools/mutants/CLAPROC2U.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A booted database whose dynamic `cn/1` has the facts `cn(1)`, `cn(2)`, `cn(3)`; `(db, [c1, c2, c3], generation before the first)`."
function _cn_db()
    db = _RDB()
    LK.setDynamicDefinition!(_rproc(db, _rf("cn", _rg(0))).definition, true)
    g_before = LK.global_generation(db.gd)
    cls = [_radd!(db, _rf("cn", _rg(i))) for i in 1:3]
    return db, cls, g_before
end

@testset "clauseNo (pl-util.c:262)" begin
    db, (c1, c2, c3), g_before = _cn_db()
    gd, ld = db.gd, db.ld
    g_now = LK.global_generation(gd)
    @test c1.generation_created > g_before      # non-vacuity: the clauses were created after `g_before`
    @test c3.generation_created <= g_now

    @testset "the list order, generation 0 and the current one given" begin
        @test LK.clauseNo(ld, c1, LK.gen_t(0)) == 1
        @test LK.clauseNo(ld, c2, LK.gen_t(0)) == 2
        @test LK.clauseNo(ld, c3, LK.gen_t(0)) == 3
        @test LK.clauseNo(ld, c2, g_now) == 2
        @test LK.clauseNo(ld, c3, g_now) == 3
    end

    @testset "not visible, or not in the list: -1" begin
        @test LK.clauseNo(ld, c1, g_before) == -1
        @test LK.clauseNo(ld, c3, g_before) == -1
        pr = _rproc(db, _rf("cn", _rg(0)))
        loose = LK.compileClause(gd, ld, _rf("cn", _rg(9)), nothing, pr, db.user)
        @test LK.clauseNo(ld, loose, LK.gen_t(0)) == -1
    end

    @testset "a retracted clause keeps its number in the list" begin
        @test LK.retract_clause!(gd, nothing, c2, LK.gen_t(0))
        g_after = LK.global_generation(gd)
        @test g_after > g_now
        @test LK.clauseNo(ld, c2, LK.gen_t(0)) == -1       # erased at the current generation
        @test LK.clauseNo(ld, c2, g_after) == -1
        @test LK.clauseNo(ld, c2, g_now) == 2              # still visible at the generation before the retract
        @test LK.clauseNo(ld, c1, LK.gen_t(0)) == 1
        @test LK.clauseNo(ld, c3, LK.gen_t(0)) == 3        # `i++` ran for the erased clause: not 2
        @test LK.clauseNo(ld, c3, g_now) == 3
    end
end

@testset "isUserSystemPredicate (pl-util.c:295)" begin
    db = _RDB()
    gd = db.gd
    sysdef = LK.lookupProcedure(_rs(:rational), 1, LK.MODULE_system(gd)).definition
    @test (sysdef.flags & LK.P_LOCKED) != 0
    @test !LK.isUserSystemPredicate(gd, sysdef)             # locked, but `user` has no procedure rational/1 yet
    @test LK.autoImport(gd, _rs(:rational), 1, db.user) === sysdef
    @test LK.isUserSystemPredicate(gd, sysdef)
    gd.halt_cleaning = LK.CLN_DATA
    @test !LK.isUserSystemPredicate(gd, sysdef)             # the final data cleanup
    gd.halt_cleaning = LK.CLN_ATEXIT
    @test LK.isUserSystemPredicate(gd, sysdef)              # only CLN_DATA turns it off
    gd.halt_cleaning = LK.CLN_NORMAL
    udef = LK.lookupProcedure(_rs(:cn_user_pred), 0, db.user).definition
    @test (udef.flags & LK.P_LOCKED) == 0
    @test !LK.isUserSystemPredicate(gd, udef)
end
