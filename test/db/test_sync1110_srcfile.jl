# ORIGINAL: white-box rows of S13TGTF: the changes of pl-srcfile.c from V10.1.21 to af9e2e7e (11.1.0). No Prolog goal shows the reference
# count of a source file; every expected value is read from the C function named in the testset (`git show af9e2e7e:src/pl-srcfile.c`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SYG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_syga(x::String) = lk_sym(_SYG, Symbol(x))

"A database without a boot, its engine with a foreign frame open."
function _syg_engine()
    gd = LK.setupProlog(_SYG)
    ld = LK.PL_local_data{_SYG}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_refs(sf) = @atomic sf.references

@testset "syg1: acquireIndexSourceFile counts a reference, or answers nothing" begin
    gd, ld = _syg_engine()
    sf = LK.lookupSourceFile(gd, _syga("/no/such/syg1"), true)      # one reference
    @test _refs(sf) == 1
    @test LK.acquireIndexSourceFile(gd, sf.index) === sf && _refs(sf) == 2
    @test LK.acquireIndexSourceFile(gd, 0) === nothing
    @test LK.acquireIndexSourceFile(gd, LK.highSourceFileIndex(gd)) === nothing
    @test LK.releaseSourceFile(gd, ld, sf) && _refs(sf) == 1        # not the last: only the count
    @test sf.magic == LK.SF_MAGIC
    LK.addModuleSourceFile(sf, LK.MODULE_user(gd))                  # keeps the file at its last release
    @test LK.releaseSourceFile(gd, ld, sf) && _refs(sf) == 0 && sf.magic == LK.SF_MAGIC
end

@testset "syg2: a release without a reference repairs the count" begin
    gd, ld = _syg_engine()
    sf = LK.lookupSourceFile(gd, _syga("/no/such/syg2"), true)
    LK.addModuleSourceFile(sf, LK.MODULE_user(gd))
    LK.releaseSourceFile(gd, ld, sf)
    @test _refs(sf) == 0
    @test (@test_logs (:warn, r"Oops: 0 references for source file /no/such/syg2") LK.releaseSourceFile(
        gd, nothing, sf
    ))
    @test _refs(sf) == 0x4000000 - 1                                # sf->references = 0x4000000, then one off
end

@testset "syg3: references are dropped by several tasks at once" begin
    gd, ld = _syg_engine()
    sf = LK.lookupSourceFile(gd, _syga("/no/such/syg3"), true)
    LK.addModuleSourceFile(sf, LK.MODULE_user(gd))
    foreach(_ -> LK.acquireSourceFile(sf), 1:4000)
    @sync for _ in 1:4
        Threads.@spawn foreach(_ -> LK.releaseSourceFile(gd, nothing, sf), 1:1000)
    end
    @test _refs(sf) == 1
end

@testset "syg4: unlinkSourceFileModule drops a procedure of another module without a clause of the file" begin
    gd, ld = _syg_engine()
    sf = LK.lookupSourceFile(gd, _syga("/no/such/syg4"), true)
    m = LK.lookupModule(gd, _syga("syg_m"))
    other = LK.lookupModule(gd, _syga("syg_o"))
    user = LK.MODULE_user(gd)
    mine = LK.lookupProcedure(_syga("syg_mine"), 0, m)
    empty = LK.lookupProcedure(_syga("syg_empty"), 0, user)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _syga("syg_kept"))
    cl = LK.assert_term!(gd, ld, t, LK.CL_END)
    @test cl !== nothing
    kept = LK.lookupProcedure(_syga("syg_kept"), 0, user)
    @test !LK.hasClausesFromSourceFile(kept.definition, sf)
    cl.owner_no = sf.index
    @test LK.hasClausesFromSourceFile(kept.definition, sf)
    append!(sf.procedures, [mine, empty, kept])
    LK.addModuleSourceFile(sf, m)
    LK.addModuleSourceFile(sf, other)
    refs = @atomic m.source_refs
    LK.unlinkSourceFileModule(gd, ld, sf, m)                        # sf->modules still holds `other`
    @test sf.modules == [other] && (@atomic m.source_refs) == refs - 1
    @test sf.procedures == [empty, kept]
    LK.unlinkSourceFileModule(gd, ld, sf, other)                    # the last module
    @test isempty(sf.modules) && sf.procedures == [kept]
    cl.flags |= LK.CL_ERASED
    @test !LK.hasClausesFromSourceFile(kept.definition, sf)
end

@testset "syg5: a destroyed file gives the reference to its name back" begin
    gd, ld = _syg_engine()
    # system:'$clear_source_admin'(_), which boot/init.pl defines and the last release calls
    av = LK.PL_new_term_refs(ld, 3)
    fd(name, arity) =
        LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _syga(name)), arity)
    LK.PL_put_atom(ld, av, _syga("system"))
    @test LK.PL_put_functor(ld, av + 1, fd("\$clear_source_admin", 1))
    @test LK.PL_cons_functor(ld, av + 2, fd(":", 2), av, av + 1) !== false
    @test LK.assert_term!(gd, ld, av + 2, LK.CL_END) !== nothing
    name = _syga("/no/such/syg5")
    w = LK._registered_atom_word!(gd.atoms, gd.atom_symbols, name, ld)     # the test's own reference
    count() =
        (@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references) &
        ~LK.ATOM_MARKED_REFERENCE
    n = count()
    sf = LK.lookupSourceFile(gd, name, true)
    @test count() == n + 1                                          # PL_register_atom(file->name)
    @test LK.releaseSourceFile(gd, ld, sf)
    @test sf.magic == 0 && LK.lookupSourceFile(gd, name, false) === nothing
    @test count() == n                                              # PL_unregister_atom(name)
end
