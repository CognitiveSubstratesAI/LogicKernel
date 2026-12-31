# ORIGINAL: S13STALE — white-box test of the holders of a blob's TERM outside the stacks: the current source file and those of the input contexts
# (`LD->read_source.file`, `input_context.term_file`). Upstream's hold an atom_t without a reference (pl-global.h:1091, os/pl-file.c:1842,
# 6119 at af9e2e7e) and read whatever has the slot later. Here the term would record its name on a slot that is free, and the next atom of that slot
# would be read under the old name: row 1708 of test/library/test_s13oddargs_2_swipl.jl answered a clause reference that way.
# The expected values are no answers of swipl: they are the rule "a slot has the name of the atom that is in it".
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the atom table and the engine's local data, on every term type: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _STT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _ST_BLOB = LK.PL_blob_t(LK.PL_BLOB_NOCOPY | LK.PL_BLOB_LOCAL, "st_blob")

_st_ld() = LK.PL_local_data{_STT}(LK.PL_global_data{_STT}())
_st_refs(ld, w) = @atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references
"A new blob local to `ld` without a reference: its word and its term. The engine's note of the last unregistered atom is taken away."
function _st_blob(ld, s::String)
    w = LK.newLocalBlob(
        ld.atoms, Vector{UInt8}(codeunits(s)), length(s), _ST_BLOB, nothing, ld
    )
    v = LK._blob_term!(ld.atoms, ld.atom_symbols, _STT, w)
    @atomic ld.atoms_unregistering = LK.word(0)
    return w, v
end

@testset "the current source file keeps its blob, until it is another" begin
    ld = _st_ld()
    w, v = _st_blob(ld, "a")
    ld.read_source.file = v
    @test LK.collectLocalAtoms(ld) == 0
    @test LK.ATOM_IS_VALID(_st_refs(ld, w))
    LK.unmarkAtoms(ld.atoms)
    LK.markAtomsOnStacks(ld)                            # the global collection
    @test LK.ATOM_IS_MARKED(_st_refs(ld, w)) || LK.ATOM_IS_LOCAL(_st_refs(ld, w))
    ld.read_source.file = LK.mk_sym(_STT, Symbol("/tmp/file.pl"))       # a text holds no word
    @test LK.collectLocalAtoms(ld) == 1
    @test !LK.ATOM_IS_VALID(_st_refs(ld, w))
end

@testset "an input context keeps the blob it saved" begin
    ld = _st_ld()
    w, v = _st_blob(ld, "b")
    push!(
        ld.input_context_stack, LK.input_context{_STT}(nothing, LK.mk_sym(_STT, :see), v, 1)
    )
    push!(
        ld.input_context_stack,
        LK.input_context{_STT}(nothing, LK.mk_sym(_STT, :see), nothing, 1)
    )
    @test LK.compareStandard(LK._context_file(ld, 1), v, true) == 0
    @test LK._context_file(ld, 2) === nothing
    @test LK._context_file(ld, 3) === nothing           # popped by its engine meanwhile
    @test LK.collectLocalAtoms(ld) == 0
    empty!(ld.input_context_stack)
    @test LK.collectLocalAtoms(ld) == 1
end

@testset "an old term writes no name on a slot that was given back" begin
    ld = _st_ld()
    w, v = _st_blob(ld, "c")
    i = LK.indexAtom(w)
    @test LK.atomSymbol(ld.atom_symbols, i) !== nothing
    @test LK.collectLocalAtoms(ld) == 1
    @test LK.atomSymbol(ld.atom_symbols, i) === nothing
    @test LK._atom_word!(ld.atoms, ld.atom_symbols, v, ld) == w         # the holder's word, as the C has it
    @test LK.atomSymbol(ld.atom_symbols, i) === nothing                 # and no name
    t = LK._local_atom_word!(ld, LK.mk_sym(_STT, :st_text))
    @test LK.indexAtom(t) == i                                          # the same slot
    @test LK.sym_text(LK._atom_value(ld, t)) == "st_text"
end

@testset "which slots are in use" begin
    ld = _st_ld()
    w, _ = _st_blob(ld, "d")
    a = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    @test LK._atom_in_use(a)
    valid = @atomic a.references
    @atomic a.references = LK.ATOM_PRE_DESTROY_REFERENCE                # its release hook runs: it may still be named
    @test LK._atom_in_use(a)
    for free in (LK.ATOM_RESERVED_REFERENCE, LK.ATOM_DESTROY_REFERENCE, UInt32(0))
        @atomic a.references = free
        @test !LK._atom_in_use(a)
    end
    @atomic a.references = valid
end
