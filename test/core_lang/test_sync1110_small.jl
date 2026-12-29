# ORIGINAL: white-box rows of S13TGTF: the small changes of pl-transaction.c, pl-dwim.c and pl-prof.c from V10.1.21 to af9e2e7e (11.1.0), on an
# unbooted database. No Prolog goal shows them; every expected value is read from the C function named in the testset
# (`git show af9e2e7e:src/<file>`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SYS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_sysa(x::String) = lk_sym(_SYS, Symbol(x))

"A database without a boot, its engine with a foreign frame open."
function _sys_engine()
    gd = LK.setupProlog(_SYS)
    ld = LK.PL_local_data{_SYS}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

@testset "sys1: the start generation of a transaction is the global one (pl-transaction.c setTransactionStart)" begin
    gd, ld = _sys_engine()
    for g in (7, 12)
        @atomic gd._generation = LK.gen_t(g)
        ld.transaction.gen_start = LK.gen_t(0)
        @test LK.setTransactionStart(gd, ld) === nothing
        @test ld.transaction.gen_start == LK.gen_t(g)
    end
end

@testset "sys2: '\$dwim_predicate'/2 skips a procedure module GC may collect and drops its reference (pl-dwim.c pl_dwim_predicate)" begin
    gd, ld = _sys_engine()
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _sysa("syspredicate"))
    @test LK.assert_term!(gd, ld, t, LK.CL_END) !== nothing
    proc = LK.lookupProcedure(_sysa("syspredicate"), 0, LK.MODULE_user(gd))
    LK.PL_put_atom(ld, t, _sysa("syspredicat"))                 # one letter less
    ctx = LK.control_t{_SYS}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    refs = @atomic proc.references

    d = LK.PL_new_term_ref(ld)
    @test LK.pl_dwim_predicate(ld, t, d, ctx) != LK.FFALSE
    @test sym_key(LK.PL_get_atom(ld, d)) == sym_key(_sysa("syspredicate"))
    @test (@atomic proc.references) == refs

    @atomic proc.flags |= LK.PROC_VOLATILE
    d = LK.PL_new_term_ref(ld)
    @test LK.pl_dwim_predicate(ld, t, d, ctx) == LK.FFALSE
    @test LK.PL_is_variable(ld, d) && (@atomic proc.references) == refs
end

# SYNC 11.0.4: 79a3eb92a: `disabled` counts the threads with profile data (before: a flag that stayed)
@testset "sys3: profiling disables procedure GC while there is profile data (pl-prof.c activateProfiler, freeProfileData)" begin
    gd, ld = _sys_engine()
    sync = gd.modules.gc_sync
    @test LK.activateProfiler(ld, LK.PROF_INACTIVE) &&
        (@atomic sync.procedures_disabled) == 0
    try
        @test LK.activateProfiler(ld, LK.PROF_CPU)
        @test (@atomic sync.procedures_disabled) == 1 && ld.profile.gc_disabled
        # a second start is refused and counts nothing, on this thread and on another
        @test !LK.activateProfiler(ld, LK.PROF_CPU)
        LK.PL_clear_exception(ld)
        @test (@atomic sync.procedures_disabled) == 1 && ld.profile.gc_disabled
        ld2 = LK.PL_local_data{_SYS}(gd)
        LK.PL_open_foreign_frame(ld2)
        @test !LK.activateProfiler(ld2, LK.PROF_CPU)
        LK.PL_clear_exception(ld2)
        @test (@atomic sync.procedures_disabled) == 1 && !ld2.profile.gc_disabled
    finally
        LK.activateProfiler(ld, LK.PROF_INACTIVE)
    end
    @test (@atomic sync.procedures_disabled) == 1           # the data is still there
    LK.freeProfileData(ld)
    @test (@atomic sync.procedures_disabled) == 0 && !ld.profile.gc_disabled
    LK.freeProfileData(ld)
    @test (@atomic sync.procedures_disabled) == 0
end
