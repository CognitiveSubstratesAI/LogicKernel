# ORIGINAL: S13T2A — the reference word of an atom (`atom.references`, src/pl-atom.jl) is changed by compare-and-swap, `ATOMIC_OR` and
# `ATOMIC_AND`, as pl-atom.c does it:
#   * two tasks that count on one atom end with the exact count, also while a third one marks and unmarks it;
#   * a slot two tasks try to claim goes to one of them;
#   * a bump of an atom that is no longer valid answers false; a word changed under `invalidateAtom` is not overwritten.
# WHITE BOX: no goal shows the word, so the expected values are read from pl-atom.c at the pin 18168e629eab: bump_atom_references (:306),
# claimAtomSlot (:784), markAtom (:1152), unmarkAtoms (:1174), invalidateAtom (:1224), register_atom (:1570), unregister_atom (:1674).
# The table is one database's own and holds no term: the file does not depend on the term type.
# With one thread in the default pool the race rows still run, but prove nothing (an @info says so).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel

const _T2A_VR = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE
const _T2A_N = 200_000

_t2a_table() = LK.do_init_atoms!(LK.atoms_t())

"A new text atom of `atoms`, with the one reference its lookup took."
function _t2a_new(atoms, s::String)
    w = LK.lookupAtom(atoms, Vector{UInt8}(codeunits(s)))
    return LK.atomValue(atoms, w)
end

"Run every function of `fs` in a task of its own; none starts before all are there. The answers, in order."
function _t2a_together(fs...)
    ready = Threads.Atomic{Int}(0)
    tasks = map(fs) do f
        Threads.@spawn begin
            Threads.atomic_add!(ready, 1)
            while ready[] < length(fs)
                yield()
            end
            f()
        end
    end
    return map(fetch, tasks)
end

_t2a_times(f::F) where {F} = () -> foreach(_ -> f(), 1:_T2A_N)

Threads.threadpoolsize(:default) < 2 &&
    @info "S13T2A race rows prove nothing here: one thread in the default pool"

@testset "two tasks count on one atom: register, unregister, bump" begin
    atoms = _t2a_table()
    a = _t2a_new(atoms, "lk_t2a_count")
    unregistered = @atomic atoms.unregistered
    @test (@atomic a.references) == _T2A_VR | UInt32(1)
    reg = _t2a_times(() -> LK.register_atom(atoms, a))
    unreg = _t2a_times(() -> LK.unregister_atom(atoms, a))
    bump = _t2a_times(() -> LK.bump_atom_references(atoms, a, @atomic a.references))
    _t2a_together(reg, reg)
    @test (@atomic a.references) == _T2A_VR | UInt32(1 + 2 * _T2A_N)
    _t2a_together(unreg, unreg)
    @test (@atomic a.references) == _T2A_VR | UInt32(1)
    _t2a_together(bump, bump)
    @test (@atomic a.references) == _T2A_VR | UInt32(1 + 2 * _T2A_N)
    @atomic atoms.gc_active = true                              # the other loop of unregister_atom
    _t2a_together(unreg, unreg)
    @test (@atomic a.references) == _T2A_VR | UInt32(1)
    @test (@atomic atoms.unregistered) == unregistered            # the count never was 0
    @test !LK.unregister_atom(atoms, a)                 # it becomes 0 while a collection runs: marked
    @test (@atomic a.references) == _T2A_VR | LK.ATOM_MARKED_REFERENCE
    @atomic atoms.gc_active = false
end

@testset "the collector marks and unmarks an atom two tasks count on" begin
    atoms = _t2a_table()
    a = _t2a_new(atoms, "lk_t2a_mark")
    left = Threads.Atomic{Int}(2)
    function count()
        foreach(_ -> LK.register_atom(atoms, a), 1:_T2A_N)
        return Threads.atomic_sub!(left, 1)
    end
    function collector()
        rounds = 0
        while true
            LK.markAtom(atoms, a.atom)
            LK.unmarkAtoms(atoms)
            rounds += 1
            left[] == 0 && return rounds
            yield()
        end
    end
    @test last(_t2a_together(count, count, collector)) > 0
    @test (@atomic a.references) == _T2A_VR | UInt32(1 + 2 * _T2A_N)
end

@testset "a free slot goes to one of two claims" begin
    atoms = _t2a_table()
    first_free = @atomic atoms.highest
    slots = first_free:((2 << LK.MSB(first_free)) - 1)              # the rest of the block in use
    @test length(slots) > 1
    claim() = count(i -> LK.claimAtomSlot(atoms, i), slots)
    refs_of(i) = @atomic LK.fetchAtomArray(atoms, i).references
    rounds = 0
    exact = 0
    for _ in 1:200
        won = _t2a_together(claim, claim)
        rounds += 1
        reserved = all(i -> refs_of(i) == LK.ATOM_RESERVED_REFERENCE, slots)
        exact += reserved && sum(won) == length(slots)
        for i in slots
            @atomic LK.fetchAtomArray(atoms, i).references = UInt32(0)
        end
    end
    @test exact == rounds
    @test LK.claimAtomSlot(atoms, first_free)
    @test !LK.claimAtomSlot(atoms, first_free)                      # not free any more
    @atomic LK.fetchAtomArray(atoms, first_free).references = UInt32(0)
end

@testset "a bump of an atom that is no longer valid answers false" begin
    atoms = _t2a_table()
    a = _t2a_new(atoms, "lk_t2a_bump")
    seen = @atomic a.references                                     # what the caller read
    unregistered = @atomic atoms.unregistered
    for word in (
        LK.ATOM_PRE_DESTROY_REFERENCE, LK.ATOM_DESTROY_REFERENCE, UInt32(0),
        LK.ATOM_RESERVED_REFERENCE
    )
        @atomic a.references = word
        @test !LK.bump_atom_references(atoms, a, seen)
        @test (@atomic a.references) == word                        # left alone
    end
    @test (@atomic atoms.unregistered) == unregistered
    @atomic a.references = seen + UInt32(4)                         # stale, but valid: the word of now counts
    @test LK.bump_atom_references(atoms, a, seen)
    @test (@atomic a.references) == seen + UInt32(5)
end

@testset "invalidateAtom: a word that has changed is not overwritten" begin
    atoms = _t2a_table()
    a = _t2a_new(atoms, "lk_t2a_inv")
    invalid = LK.atom[]
    LK.unregister_atom(atoms, a)
    ref = @atomic a.references
    @test ref == _T2A_VR
    LK.register_atom(atoms, a)                                      # between the sweep's read and its swap
    @test !LK.invalidateAtom(atoms, a, ref, invalid, nothing, nothing)
    @test (@atomic a.references) == _T2A_VR | UInt32(1) && isempty(invalid)
    LK.unregister_atom(atoms, a)
    # a hook that refuses: the word is put back only when it still is the pre-destroy word
    asked = UInt32[]
    refuse(_) = (push!(asked, @atomic a.references); false)
    @test !LK.invalidateAtom(atoms, a, ref, invalid, refuse, nothing)
    @test !LK.invalidateAtom(atoms, a, ref, invalid, nothing, refuse)
    @test asked == [LK.ATOM_PRE_DESTROY_REFERENCE, LK.ATOM_PRE_DESTROY_REFERENCE]
    @test (@atomic a.references) == ref && isempty(invalid)
    changed = LK.ATOM_PRE_DESTROY_REFERENCE | UInt32(1)
    change(_) = (LK.register_atom(atoms, a); false)
    for (release, gc_hook) in ((change, nothing), (nothing, change))
        @atomic a.references = ref
        @test !LK.invalidateAtom(atoms, a, ref, invalid, release, gc_hook)
        @test (@atomic a.references) == changed
    end
    @atomic a.references = ref
    @test LK.invalidateAtom(atoms, a, ref, invalid, nothing, nothing)
    @test (@atomic a.references) == LK.ATOM_DESTROY_REFERENCE && invalid == [a]
end
