# ORIGINAL: LK-ONLY — the atom slots an engine reserves in batches of ATOM_RESERVE_BATCH, white box (S13RESATOM)
# (pl-atom.c `reserveAtom`:850-868, `releaseReservedAtoms`:870-882; pl-global.h `LD->atoms.reserved`; pl-thread.c `freePrologThread`:793;
# swipl-devel 18168e629eab).
# test/core_lang/test_s13resatom_wb.jl
# Static C functions over a C array: swipl cannot be asked, so every value is counted from the C and explained at its row.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-atom.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _RA_BATCH = LK.ATOM_RESERVE_BATCH

_ra_refs(atoms, i::Int) = @atomic LK.fetchAtomArray(atoms, i).references
_ra_highest(atoms) = @atomic atoms.highest
_ra_unused(r) = r.index[(r.next + 1):end]
"A reserved slot that holds no atom."
_ra_empty(atoms, i::Int)::Bool = _ra_refs(atoms, i) == LK.ATOM_RESERVED_REFERENCE
_ra_empties(atoms) = [i for i in 1:(_ra_highest(atoms) - 1) if _ra_empty(atoms, i)]

"The text atom `s` looked up by the engine `ld` (`nothing`: without an engine): its slot and whether it is new."
function _ra_lookup(atoms, s::String, ld)::Tuple{Int, Bool}
    b = Vector{UInt8}(codeunits(s))
    w, new = LK.lookupBlob(atoms, b, length(b), LK.text_atom, nothing, ld)
    return Int(LK.indexAtom(w)), new
end
function _ra_new(atoms, s::String, ld)::Int
    i, new = _ra_lookup(atoms, s, ld)
    @test new
    return i
end

"""
A database and two engines of it that hold no reserved slot; the table has no hole and room for `n` more slots in the block of `highest`,
so that a batch is the next `ATOM_RESERVE_BATCH` slots in order.
"""
function _ra_two(n::Int)
    gd = LK.PL_global_data{_RA}()
    ld1 = LK.PL_local_data{_RA}(gd)
    ld1.GD = gd
    LK.TLD_set_LD(ld1)
    info = LK.alloc_thread(gd)
    ld2 = info.thread_data::LK.PL_local_data{_RA}
    ld2.GD = gd
    info.status = LK.PL_THREAD_CREATED
    atoms = gd.atoms
    LK.releaseReservedAtoms(ld1)
    LK.releaseReservedAtoms(ld2)
    h = _ra_highest(atoms)
    stop = 2 << LK.MSB(h)                                   # the end of the block of `highest`
    if stop - h < n
        atoms.no_hole_before = h
        LK.reserveAtomSlots(atoms, stop - h)
    end
    atoms.no_hole_before = _ra_highest(atoms)
    @test (2 << LK.MSB(_ra_highest(atoms))) - _ra_highest(atoms) >= n
    return gd, ld1, info, ld2
end

@testset "R1 the first atom of an engine reserves 64 slots, the 65th another 64" begin
    gd, ld, _, _ = _ra_two(3 * _RA_BATCH)
    atoms = gd.atoms
    r = ld.atoms_reserved
    @test ld.atoms === atoms && r.next == length(r.index)
    h = _ra_highest(atoms)
    @test _ra_new(atoms, "lk_ra_1", ld) == h
    @test _ra_highest(atoms) == h + 64 && r.next == 1
    @test r.index == collect(h:(h + 63))
    @test all(i -> _ra_empty(atoms, i), (h + 1):(h + 63))
    @test LK.ATOM_IS_VALID(_ra_refs(atoms, h))
    @test _ra_lookup(atoms, "lk_ra_1", ld) == (h, false)    # an atom that exists takes no slot
    @test r.next == 1
    # the batch is handed out in order and `highest` stays
    @test [_ra_new(atoms, "lk_ra_$i", ld) for i in 2:64] == collect((h + 1):(h + 63))
    @test _ra_highest(atoms) == h + 64 && r.next == 64
    # the 65th
    @test _ra_new(atoms, "lk_ra_65", ld) == h + 64
    @test _ra_highest(atoms) == h + 128 && r.next == 1 && length(r.index) == 64
end

@testset "R2 two engines never hold the same slot; an atom made without an engine takes one slot" begin
    gd, ld1, _, ld2 = _ra_two(4 * _RA_BATCH)
    atoms = gd.atoms
    h = _ra_highest(atoms)
    got = [(_ra_new(atoms, "lk_rb_$i", ld1), _ra_new(atoms, "lk_rc_$i", ld2)) for i in 1:3]
    @test got == [(h, h + 64), (h + 1, h + 65), (h + 2, h + 66)]
    @test isempty(intersect(ld1.atoms_reserved.index, ld2.atoms_reserved.index))
    @test _ra_new(atoms, "lk_rd_1", nothing) == h + 128
    @test _ra_highest(atoms) == h + 129
    @test _ra_new(atoms, "lk_rb_4", ld1) == h + 3           # the batches are untouched
end

@testset "R3 a rehash passes over the reserved slots" begin
    gd, ld, _, _ = _ra_two(2 * _RA_BATCH)
    atoms = gd.atoms
    i1 = _ra_new(atoms, "lk_re_1", ld)
    LK._rehash_atoms_locked(atoms, ld)
    slots = _ra_unused(ld.atoms_reserved)
    @test length(slots) == 63 && all(i -> _ra_empty(atoms, i), slots)
    @test _ra_lookup(atoms, "lk_re_1", ld) == (i1, false)
end

@testset "R4 releaseReservedAtoms frees exactly the unused slots of its engine" begin
    gd, ld1, _, ld2 = _ra_two(3 * _RA_BATCH)
    atoms = gd.atoms
    h = _ra_highest(atoms)
    for i in 1:3
        _ra_new(atoms, "lk_rf_$i", ld1)
    end
    _ra_new(atoms, "lk_rg_1", ld2)
    atoms.no_hole_before = _ra_highest(atoms)
    @test LK.releaseReservedAtoms(ld1) === nothing
    @test all(i -> _ra_refs(atoms, i) == 0, (h + 3):(h + 63))
    @test all(i -> LK.ATOM_IS_VALID(_ra_refs(atoms, i)), h:(h + 2))
    @test all(i -> _ra_empty(atoms, i), (h + 65):(h + 127))     # the other engine's
    @test atoms.no_hole_before == h + 3
    # a second release does nothing
    atoms.no_hole_before = h + 50
    LK.releaseReservedAtoms(ld1)
    @test atoms.no_hole_before == h + 50
    # the freed slots are the next batch of the other engine, once its own is used up
    atoms.no_hole_before = h + 3
    for i in 2:64
        _ra_new(atoms, "lk_rg_$i", ld2)
    end
    @test _ra_new(atoms, "lk_rg_65", ld2) == h + 3
    @test ld2.atoms_reserved.index == collect((h + 3):(h + 63))     # 61 holes: the array is not extended
    @test _ra_highest(atoms) == h + 128
end

@testset "R5 a thread that ended leaves no slot reserved" begin
    gd, ld, info, e = _ra_two(3 * _RA_BATCH)
    atoms = gd.atoms
    before = _ra_empties(atoms)                             # what the boot and `_ra_two` left
    try
        @test LK.initialise_thread(info)
    finally
        LK.TLD_set_LD(ld)
    end
    i1 = _ra_new(atoms, "lk_rh_1", e)
    slots = _ra_unused(e.atoms_reserved)
    @test !isempty(slots) && all(i -> _ra_empty(atoms, i), slots)
    LK.freePrologThread!(gd, e)
    @test LK.ATOM_IS_VALID(_ra_refs(atoms, i1))
    @test isempty(_ra_unused(e.atoms_reserved))
    # a slot that is reserved and holds no atom was so before, or belongs to the main engine
    @test issubset(_ra_empties(atoms), union(before, _ra_unused(ld.atoms_reserved)))
end
