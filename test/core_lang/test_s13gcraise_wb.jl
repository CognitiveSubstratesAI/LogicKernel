# ORIGINAL: S13GCRAISE — a `release` or GC hook that raises, during the atom collection (src/pl-atom.jl, `_ask_agc_hook`):
#   * the atom asked about is kept, valid, with the references word it had, and is asked again by the next collection;
#   * the atoms the sweep had invalidated before or after it are forgotten by their holders and their slots are free;
#   * the collection is finished: counters, flags and L_REHASH_ATOMS.
# WHITE BOX: a C hook cannot raise, so there is nothing to ask swipl; the expected values are the hook's "no" of pl-atom.c invalidateAtom
# (:1231-1243 at the pin 18168e629eab).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — a raising hook during the atom collection: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GCRT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Three atoms of a fresh table that nothing holds, in the order the sweep meets them."
function _gcr_three()
    atoms = LK.do_init_atoms!(LK.atoms_t())
    three = map(1:3) do i
        name = Vector{UInt8}(codeunits("lk_gcraise_$i"))
        a = LK.atomValue(atoms, LK.lookupAtom(atoms, name))
        LK.unregister_atom(atoms, a)
        a
    end
    return atoms, three
end

_gcr_free(a) = LK.ATOM_IS_FREE(@atomic a.references)

@testset "collectAtoms: a hook that raises keeps its atom, the two others are freed" begin
    for as_release in (true, false), k in 1:3
        atoms, three = _gcr_three()
        ref = @atomic three[k].references
        w = map(a -> a.atom, three)
        raising = Ref(true)
        hook = x -> (raising[] && x == w[k] && error("lk_gcraise: the hook fails"); x in w)
        release = as_release ? hook : nothing
        gc_hook = as_release ? nothing : hook
        told = LK.atom[]
        clear = freed -> append!(told, freed)
        invalid = LK.atom[]
        others = [three[i] for i in 1:3 if i != k]

        @test LK.collectAtoms(atoms, invalid, release, gc_hook, clear) == 2
        @test (@atomic three[k].references) == ref
        @test all(_gcr_free, others)
        @test length(told) == 2 && all(a -> a in told, others)
        @test isempty(invalid)
        @test !(@atomic atoms.rehashing)

        raising[] = false                                   # the next collection asks again
        @test LK.collectAtoms(atoms, invalid, release, gc_hook, clear) == 1
        @test all(_gcr_free, three)
    end
end

const _GCR_RAISE = Ref{UInt64}(0)
function _gcr_hook(w::UInt64)::Cint
    w == _GCR_RAISE[] && error("lk_gcraise: the hook fails")
    return Cint(1)
end

"Whether the atom of the word `w` is still the one named `name`."
function _gcr_alive(ld, w::UInt64, name::String)::Bool
    a = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    LK.ATOM_IS_VALID(@atomic a.references) || return false
    return String(a.name[1:(a.length)]) == name             # without the padding of lookupBlob
end

@testset "pl_garbage_collect_atoms: a hook that raises on the first of three atoms" begin
    gd = LK.PL_global_data{_GCRT}()
    ld = LK.PL_local_data{_GCRT}(gd)
    ld.GD = gd
    atoms = gd.atoms
    names = ["lk_gcraise_a", "lk_gcraise_b", "lk_gcraise_c"]
    w = map(n -> LK._atom_word!(ld, lk_sym(_GCRT, Symbol(n))), names)
    @test issorted(map(LK.indexAtom, w))
    @atomic ld.atoms_unregistering = 0                  # the engine protects the atom it looked up last
    _GCR_RAISE[] = w[1]
    LK.PL_agc_hook(atoms, @cfunction(_gcr_hook, Cint, (UInt64,)))
    generation = @atomic atoms.freed_generation

    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test _gcr_alive(ld, w[1], names[1])
    @test !_gcr_alive(ld, w[2], names[2]) && !_gcr_alive(ld, w[3], names[3])
    @test atoms.gc == 1 && atoms.collected >= 2
    @test (@atomic atoms.freed_generation) == generation + 1          # the word caches are told
    @test !(@atomic atoms.gc_active) && !ld.atoms_gc_active && !(@atomic atoms.rehashing)
    @test !LK.holdsLock(gd, LK.L_REHASH_ATOMS)
    @test ld.exception_term == 0

    _GCR_RAISE[] = 0
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test !_gcr_alive(ld, w[1], names[1])
    @test atoms.gc == 2
end
