# ORIGINAL: S13GCD - what an atom collection beside running threads asks of a reader: `lookupBlob` (src/pl-atom.jl) walks the chain it
# reads after its bucket is published, and the word cache of an engine (`_atom_word!`, src/pl-inline.jl) publishes a blob on a miss as on a hit.
# WHITE BOX: no goal can stop a lookup between two loads, so the expected values are read from the pin 18168e629eab: pl-atom.c lookupBlob
# (`head = table[v]; acquire_atom_bucket(table+v); ... for(a = table[v]; a; a = a->next)`); pl-fli.c PL_put_blob (`lookupBlob`, then
# `PL_unregister_atom`, which sets `LD->atoms.unregistering`, or marks the atom while a collection runs); pl-inline.h pushVolatileAtom.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL - the atom table and the word cache of an engine: src/pl-atom.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GCDT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_gcd_bytes(s::String) = Vector{UInt8}(codeunits(s))
_gcd_refs(atoms, w::UInt64) = @atomic LK.fetchAtomArray(atoms, LK.indexAtom(w)).references

mutable struct _GcdInfo
    @atomic access_atom_table::UInt64
    @atomic access_atom_bucket::UInt64
end

"A reader whose first publication of a bucket is preceded by `run()`: what another thread did between the two loads of the head."
mutable struct _GcdReader{F}
    const thread_info::_GcdInfo
    const run::F
    published::Int
end
function LK.acquire_atom_bucket(ld::_GcdReader, t::LK.atom_table, v::Integer)::Nothing
    ld.published += 1
    ld.published == 1 && ld.run()
    @atomic ld.thread_info.access_atom_bucket = LK._bucket_word(t, v)
    return nothing
end

@testset "S13GCD: the chain is read after the bucket is published" begin
    atoms = LK.PL_global_data{_GCDT}().atoms
    s = _gcd_bytes("s13gcd another thread makes this atom")
    made = Ref((UInt64(0), false))
    reader = _GcdReader(
        _GcdInfo(0, 0),
        () -> (made[] = LK.lookupBlob(atoms, s, length(s), LK.text_atom)),
        0
    )
    w, new = LK.lookupBlob(atoms, s, length(s), LK.text_atom, nothing, reader)
    @test last(made[]) && !new                          # the other thread made it, this one found it
    @test w == first(made[])
    @test reader.published == 1                         # in the first walk: the chain from before the publication lacks it
    @test LK.ATOM_REF_COUNT(_gcd_refs(atoms, w)) == 2
    @test (@atomic reader.thread_info.access_atom_table) == 0
    @test (@atomic reader.thread_info.access_atom_bucket) == 0
end

@testset "S13GCD: a blob is published when the word cache misses" begin
    gd = LK.PL_global_data{_GCDT}()
    ld = LK.PL_local_data{_GCDT}(gd)
    ld.GD = gd
    atoms = ld.atoms
    type = LK.PL_blob_t(UInt32(0), "lk_s13gcd_blob")
    w, new = LK.lookupBlob(atoms, UInt8[1, 2, 3], 3, type)
    @test new
    v = LK._blob_term!(atoms, ld.atom_symbols, _GCDT, w)
    LK.PL_unregister_atom(atoms, w)                     # no reference: only the publication can hold it
    before = _gcd_refs(atoms, w)
    @test LK.ATOM_REF_COUNT(before) == 0

    LK._forget_atom_words!(ld)                          # a miss, no collection
    @atomic ld.atoms_unregistering = 0
    @test LK._atom_word!(ld, v) == w
    @test (@atomic ld.atoms_unregistering) == w
    @test _gcd_refs(atoms, w) == before                 # no reference taken, no mark

    @atomic ld.atoms_unregistering = 0                  # a hit
    @test LK._atom_word!(ld, v) == w
    @test (@atomic ld.atoms_unregistering) == w

    LK._forget_atom_words!(ld)                          # a miss while a collection runs: marked at once
    @atomic atoms.gc_active = true
    try
        @test LK._atom_word!(ld, v) == w
        @test LK.ATOM_IS_MARKED(_gcd_refs(atoms, w))
    finally
        @atomic atoms.gc_active = false
    end
    @test LK.ATOM_REF_COUNT(_gcd_refs(atoms, w)) == 0
end
