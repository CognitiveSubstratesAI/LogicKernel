# ORIGINAL: a white-box row for EVID1-G2 (tools/mutants/EVID1.py): no swipl-devel counterpart.
# test/db/test_evid1_gc_wb.jl: no row of test_evid1.pl erases a clause in the clause list of a list index while an enumeration can see it. No program is
# loaded: the changed function lies under the run loop.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

# pl-index.c gcClauseList: `if ( ison(cl, CL_ERASED) ) { if ( ddi_is_garbage(ddi, start, tr_starts, cl) )`: of two erased clauses in the clause list of a
# list index the one no access can see is unlinked, the one an enumeration at generation 15 still sees stays and is counted.
@testset "gcClauseList! keeps an erased clause a running enumeration can see (EVID1-G2)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    user = LK.MODULE_user(gd)
    f = mk_expr(_TL, _TL[_tls(:evid1_g2), _tls(:a)])
    proc = LK.lookupProcedure(child(f, 1), 1, user)
    def = proc.definition
    def.flags |= LK.P_DYNAMIC
    cs = [LK.compileClause(gd, ld, f, nothing, proc, user) for _ in 1:3]
    cl = LK.ClauseList{_TL}()
    for (c, erased) in zip(cs, (LK.gen_t(12), LK.gen_t(20), nothing))
        c.generation_created = 5
        if erased === nothing
            cl.number_of_clauses += 1
        else
            c.flags |= LK.CL_ERASED
            c.generation_erased = erased
            cl.erased_clauses += 1
        end
        cr = LK.ClauseRef{_TL}(nothing, UInt64(0), c, nothing)
        cl.first_clause === nothing ? (cl.first_clause = cr) : (cl.last_clause.next = cr)
        cl.last_clause = cr
    end
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    LK.ddi_add_access_gen!(ddi, LK.gen_t(15))
    @test LK.gcClauseList!(cl, ddi, LK.gen_t(100)) === nothing
    @test cl.first_clause.clause === cs[2]
    @test cl.first_clause.next.clause === cs[3] === cl.last_clause.clause
    @test cl.erased_clauses == 1
end
