# ORIGINAL: a white-box row for BRK1-R2 (tools/mutants/BRK1.py): no swipl-devel counterpart.
# test/core_lang/test_brk1_retract_wb.jl: pl-proc.c:1704, `return clearBreakPointsClause(clause) >= 0`: 0 (no break-point) is success. The boot itself retracts
# clauses, so under the fault no database boots and the process ends before a row over a booted one fails: this file makes none (`setupProlog`).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "a clause without a break-point is retracted: true, a second time false (BRK1-R2)" begin
    gd = LK.setupProlog(_B1)
    ld = LK.PL_local_data{_B1}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    user = LK.MODULE_user(gd)
    head = LK.mk_expr(_B1, _B1[lk_sym(_B1, :brk1_fact), lk_sym(_B1, :a)])
    proc = LK.lookupProcedure(LK.child(head, 1), 1, user)
    def = proc.definition
    def.flags |= LK.P_DYNAMIC
    clause = LK.compileClause(gd, ld, head, nothing, proc, user)
    @test LK.assertDefinition!(gd, ld, def, clause, LK.CL_END) !== nothing
    @test def.impl_clauses.number_of_clauses == 1
    @test LK.clearBreakPointsClause(gd, ld, clause) == 0
    @test LK.retract_clause!(gd, ld, clause, LK.gen_t(0)) === true
    @test (clause.flags & LK.CL_ERASED) != 0 && def.impl_clauses.number_of_clauses == 0
    @test LK.retract_clause!(gd, ld, clause, LK.gen_t(0)) === false     # CL_ERASED already
end
