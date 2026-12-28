# ORIGINAL: the unit test of the functor collector of swipl-devel V10.1.21 (pl-funct.c, pl-funct.h and its callers in pl-gc.c, pl-rec.c, pl-comp.c,
# pl-proc.c, pl-flag.c, pl-fli.c). The expected values are read from the C of 10.1.21: the swipl on PATH is 10.1.20, which collects no functor.
# test/core_lang/test_sync10121_functor.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the functor table and the engine's local data, on every term type: src/pl-funct.jl, src/pl-proc.jl, src/pl-rec.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FCT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _fc_engine()
    gd = LK.PL_global_data{_FCT}()
    ld = LK.PL_local_data{_FCT}(gd)
    _fc_forget(ld)
    LK.collectFunctors(gd, ld)                              # what the start-up left; the rows count from here
    return gd, ld
end
"Forget the functor the engine looked up last, which the collector keeps."
_fc_forget(ld) = (@atomic ld.volatile_functor = UInt64(0); nothing)
_fc_atom(ld, s::String) = LK._atom_word!(ld, lk_sym(_FCT, Symbol(s)))
_fc_def(ld, f) = LK.valueFunctor(ld.functors, f)
_fc_ref(ld, f) = @atomic _fc_def(ld, f).references
_fc_count(ld, f) = Int(LK.FUNCTOR_REF_COUNT(_fc_ref(ld, f)))
_fc_has(ld, f, bit) = _fc_ref(ld, f) & bit != 0
_fc_atom_refs(ld, a) =
    (@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(a)).references) &
    ~LK.ATOM_MARKED_REFERENCE
"A functor that nothing protects."
function _fc_new(ld, s::String, arity::Int)
    f = LK.lookupVolatileFunctor(ld, _fc_atom(ld, s), arity)
    _fc_forget(ld)
    return f
end

"Whether the definition `d` is in a chain of the functor table; the walk is bounded, so a cyclic chain answers true."
function _fc_chained(functors, d)::Bool
    for head in functors.table.table
        p = head
        steps = 0
        while p !== nothing
            (p === d || (steps += 1) > 100_000) && return true
            p = p.next
        end
    end
    return false
end

@testset "fc01 lookupFunctorDef makes the functor permanent, new or found" begin
    gd, ld = _fc_engine()
    a = _fc_atom(ld, "fc01")
    f = LK.lookupFunctorDef(ld.functors, a, 2)
    @test _fc_has(ld, f, LK.FUNCTOR_PERMANENT_REF)
    g = _fc_new(ld, "fc01", 3)
    @test _fc_ref(ld, g) == 0
    @test LK.lookupFunctorDef(ld.functors, a, 3) == g
    @test _fc_has(ld, g, LK.FUNCTOR_PERMANENT_REF)
    @test LK.collectFunctors(gd, ld) == 0
    @test LK.isCurrentFunctor(ld.functors, a, 2) == f
    @test LK.isCurrentFunctor(ld.functors, a, 3) == g
    LK.acquireFunctor(ld.functors, f)                       # no count on a permanent one
    LK.releaseFunctor(ld.functors, f)
    LK.releaseFunctor(ld.functors, f)
    @test _fc_ref(ld, f) == LK.FUNCTOR_PERMANENT_REF
    comma = LK.builtin_functor("comma", 2)
    @test _fc_has(ld, comma, LK.FUNCTOR_PERMANENT_REF)
    @test LK.indexFunctor(comma) < ld.functors.builtin
end

@testset "fc02 a volatile functor is kept while it is the engine's last, then collected; its name loses a reference" begin
    gd, ld = _fc_engine()
    a = _fc_atom(ld, "fc02")
    n = _fc_atom_refs(ld, a)
    live = ld.functors.statistics_functors
    f = LK.lookupVolatileFunctor(ld, a, 3)
    @test (@atomic ld.volatile_functor) == f
    @test _fc_atom_refs(ld, a) == n + 1
    @test ld.functors.statistics_functors == live + 1
    @test LK.collectFunctors(gd, ld) == 0
    @test _fc_ref(ld, f) == 0                               # FUNCTOR_DESTROY_REF is taken back
    @test LK.isCurrentFunctor(ld.functors, a, 3) == f
    _fc_forget(ld)
    done = LK.collectedFunctors(ld.functors)
    @test LK.collectFunctors(gd, ld) == 1
    @test LK.collectedFunctors(ld.functors) == done + 1
    @test LK.isCurrentFunctor(ld.functors, a, 3) == 0
    @test _fc_atom_refs(ld, a) == n
    @test ld.functors.statistics_functors == live
    @test _fc_def(ld, f).name == LK.ATOM_garbage_collected
    @test !LK.FUNCTOR_IS_VALID(_fc_def(ld, f).flags)
    # out of its chain: fc03 uses the definition again, which would close the chain to a ring
    @test !_fc_chained(ld.functors, _fc_def(ld, f))
end

@testset "fc03 a collected definition is used again, with its index" begin
    gd, ld = _fc_engine()
    f = _fc_new(ld, "fc03", 3)
    @test LK.collectFunctors(gd, ld) == 1
    high = ld.functors.highest
    @test ld.functors.free === _fc_def(ld, f)               # the last one collected is the first one used again
    next = _fc_def(ld, f).next_free                         # what the start-up left on the list, if anything
    b = _fc_atom(ld, "fc03_b")
    g = LK.lookupVolatileFunctor(ld, b, 2)
    @test LK.indexFunctor(g) == LK.indexFunctor(f) && g != f
    @test ld.functors.highest == high
    @test ld.functors.free === next                         # GD->functors.free = f->next_free
    @test LK.nameFunctor(ld.functors, g) == b && LK.arityFunctor(ld.functors, g) == 2
    @test LK.isCurrentFunctor(ld.functors, b, 2) == g
    @test _fc_ref(ld, g) == 0
    @test LK.isCurrentFunctor(ld.functors, _fc_atom(ld, "fc03"), 3) == 0
end

@testset "fc04 counted references: lookupFunctorRef, acquireFunctor, releaseFunctor, saturation" begin
    gd, ld = _fc_engine()
    a = _fc_atom(ld, "fc04")
    f = LK.lookupFunctorRef(ld.functors, a, 1)
    @test _fc_ref(ld, f) == 1
    @test LK.lookupFunctorRef(ld.functors, a, 1) == f
    LK.acquireFunctor(ld.functors, f)
    @test _fc_count(ld, f) == 3
    LK.releaseFunctor(ld.functors, f)
    LK.releaseFunctor(ld.functors, f)
    @test LK.collectFunctors(gd, ld) == 0 && _fc_ref(ld, f) == 1
    LK.releaseFunctor(ld.functors, f)
    @test LK.collectFunctors(gd, ld) == 1
    for (arity, up) in (
        (2, (t, w) -> LK.acquireFunctor(t, w)), (3, (t, w) -> LK.lookupFunctorRef(t, a, 3))
    )
        g = _fc_new(ld, "fc04", arity)
        @atomic _fc_def(ld, g).references = LK.FUNCTOR_REF_SATURATED - UInt32(2)
        up(ld.functors, g)
        @test !_fc_has(ld, g, LK.FUNCTOR_PERMANENT_REF)
        up(ld.functors, g)
        @test _fc_has(ld, g, LK.FUNCTOR_PERMANENT_REF)
    end
end

@testset "fc05 markFunctor: one collection long; garbage and built-in functors are left alone" begin
    gd, ld = _fc_engine()
    f = _fc_new(ld, "fc05", 2)
    LK.markFunctor(ld.functors, f | LK.MARK_MASK)           # visited by a term walker
    @test _fc_ref(ld, f) == LK.FUNCTOR_MARKED_REF
    @test LK.collectFunctors(gd, ld) == 0
    @test _fc_ref(ld, f) == 0
    top = LK.MK_FUNCTOR(UInt64(ld.functors.highest + 5), UInt64(2))
    @test LK.markFunctor(ld.functors, top) === nothing
    other = LK.MK_FUNCTOR(UInt64(LK.indexFunctor(f)), UInt64(1))   # the index of f, another arity
    LK.markFunctor(ld.functors, other)
    @test _fc_ref(ld, f) == 0
    LK.markFunctor(ld.functors, LK.FUNCTOR_dot2)
    @test !_fc_has(ld, LK.FUNCTOR_dot2, LK.FUNCTOR_MARKED_REF)
    @test LK.collectFunctors(gd, ld) == 1
end

@testset "fc06 nothing is collected while an engine hides functors" begin
    gd, ld = _fc_engine()
    f = _fc_new(ld, "fc06", 2)
    LK.startHideFunctors(ld)
    @test LK.collectFunctors(gd, ld) == 0
    @test _fc_ref(ld, f) == 0
    LK.endHideFunctors(ld)
    @test LK.collectFunctors(gd, ld) == 1
end

@testset "fc07 a functor made or restored during a collection is marked" begin
    gd, ld = _fc_engine()
    f = _fc_new(ld, "fc07", 2)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_compound(ld, t, f)
    p = LK.valPtr(ld.slots[t + 1])
    @atomic ld.atoms.gc_active = true
    try
        LK.restoreHiddenFunctor(ld, p, f)
        @test _fc_has(ld, f, LK.FUNCTOR_MARKED_REF) && ld.gstack[p] == f
        @atomic _fc_def(ld, f).references = UInt32(0)
        LK.pushVolatileFunctor(ld, f)
        @test _fc_has(ld, f, LK.FUNCTOR_MARKED_REF)
        @test _fc_has(
            ld, LK.lookupVolatileFunctor(ld, _fc_atom(ld, "fc07"), 3), LK.FUNCTOR_MARKED_REF
        )
    finally
        @atomic ld.atoms.gc_active = false
    end
end

@testset "fc08 the global collection marks the functors of the stacks, a local sweep does not" begin
    gd, ld = _fc_engine()
    f = _fc_new(ld, "fc08", 2)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_compound(ld, t, f)
    LK.markAtomsOnStacks(ld, _ -> nothing)
    @test _fc_ref(ld, f) == 0
    g = _fc_new(ld, "fc08_g", 2)
    @atomic ld.volatile_functor = g
    LK.markAtomsOnStacks(ld)
    @test _fc_ref(ld, f) == LK.FUNCTOR_MARKED_REF && _fc_ref(ld, g) == LK.FUNCTOR_MARKED_REF
    _fc_forget(ld)
    @test LK.collectFunctors(gd, ld) == 0
    @test LK.pl_garbage_collect_atoms(gd, ld)
    @test LK.isCurrentFunctor(ld.functors, _fc_atom(ld, "fc08"), 2) == f
    @test LK.isCurrentFunctor(ld.functors, _fc_atom(ld, "fc08_g"), 2) == 0
end

@testset "fc09 a record holds a reference on its functors; one without references marks them" begin
    gd, ld = _fc_engine()
    f = _fc_new(ld, "fc09", 2)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_compound(ld, t, f)
    r = LK.compileTermToHeap(ld, t, UInt32(0))
    @test _fc_ref(ld, f) == 1
    @test (@atomic ld.functor_hide) & 1 == 0 && ld.gstack[LK.valPtr(ld.slots[t + 1])] == f
    LK._register_record_atoms!(ld, r)
    @test _fc_ref(ld, f) == 2
    @test LK.freeRecord(ld, r) && _fc_ref(ld, f) == 1
    @test LK.freeRecord(gd, r) && _fc_ref(ld, f) == 0
    n = LK.compileTermToHeap(ld, t, LK.R_NOLOCK)
    @test _fc_ref(ld, f) == 0
    LK.markAtomsRecord(ld, n, _ -> nothing)
    @test _fc_ref(ld, f) == 0
    LK.markAtomsRecord(ld, n)
    @test _fc_ref(ld, f) == LK.FUNCTOR_MARKED_REF
end

@testset "fc10 a key of a flag and of a record list makes its functor permanent" begin
    gd, ld = _fc_engine()
    f, g, h = _fc_new(ld, "fc10", 1), _fc_new(ld, "fc10", 2), _fc_new(ld, "fc10", 3)
    LK.lookupFlagEntry(gd, f)
    LK.lookupRecordList(gd, g)
    @test _fc_has(ld, f, LK.FUNCTOR_PERMANENT_REF) &&
        _fc_has(ld, g, LK.FUNCTOR_PERMANENT_REF)
    @test !_fc_has(ld, h, LK.FUNCTOR_PERMANENT_REF)
end

@testset "fc11 PL_new_functor, PL_register_functor, PL_unregister_functor" begin
    gd, ld = _fc_engine()
    f = LK.PL_new_functor(ld, lk_sym(_FCT, :fc11), 2)
    @test _fc_ref(ld, f) == 1
    LK.PL_register_functor(ld, f)
    @test _fc_ref(ld, f) == 2
    LK.PL_unregister_functor(ld, f)
    LK.PL_unregister_functor(ld, f)
    @test _fc_ref(ld, f) == 0
    @test LK.PL_register_functor(ld, UInt64(0)) === nothing   # no functor word
    LK.PL_register_functor(ld, LK.MK_FUNCTOR(UInt64(LK.indexFunctor(f)), UInt64(1)))
    @test _fc_ref(ld, f) == 0
end

@testset "fc12 a clause names its functors to forAtomsAndFunctorsInClause and gives their references back" begin
    gd, ld = _fc_engine()
    file = joinpath(mktempdir(), "fc12.pl")
    write(file, ":- dynamic fc12_p/1.\n:- assertz(fc12_p(fc12_f(X,X))).\n")
    LK.load_file!(gd, ld, file)
    def =
        LK.isCurrentProcedure(LK.sym_key(lk_sym(_FCT, :fc12_p)), 1, LK.MODULE_user(gd)).definition
    cl = def.impl_clauses.first_clause.clause
    f = LK.isCurrentFunctor(ld.functors, _fc_atom(ld, "fc12_f"), 2)
    @test f != 0
    # the term layer may have made the functor permanent on its way in; else the clause holds the one reference
    @test _fc_has(ld, f, LK.FUNCTOR_PERMANENT_REF) || _fc_count(ld, f) == 1
    seen = UInt64[]
    @test LK.forAtomsAndFunctorsInClause(_ -> true, gd, cl, w -> push!(seen, w), ld)
    @test count(==(f), seen) == 1
    @atomic _fc_def(ld, f).references = UInt32(5)
    LK.freeClause!(gd, cl, ld)
    @test _fc_ref(ld, f) == 4
end
