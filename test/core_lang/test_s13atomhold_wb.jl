# ORIGINAL: white-box cases of three holders of an atom without a reference (src/pl-fli.jl, src/pl-inline.jl, src/pl-read.jl,
# S13ATOMHOLD); upstream has no unit test of them.
# test/core_lang/test_s13atomhold_wb.jl — S13ATOMHOLDT: PL_put_list_nchars makes each atom as its cell is written; a built-in
# atom leaves `LD->atoms.unregistering` alone; the stream blob of a read error's location is held in a term reference.
#   * no swipl predicate shows these states: expected values are written from pl-fli.c (PL_put_list_nchars), pl-atom.c (a
#     built-in atom is a constant) and pl-read.c:1138 (unify_location) at the pin;
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AHT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _ah_new()
    gd = LK.PL_global_data{_AHT}()
    ld = LK.PL_local_data{_AHT}(gd)
    ld.GD = gd
    return gd, ld
end

_ah_sym(s::String) = lk_sym(_AHT, Symbol(s))
_ah_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
_ah_valid(ld, w) = LK.ATOM_IS_VALID(@atomic _ah_rec(ld, w).references)

# The bytes handed to PL_put_list_nchars: each read records the global stack as it is at that moment.
struct _AHBytes <: AbstractVector{UInt8}
    bytes::Vector{UInt8}
    seen::Vector{Tuple{Int, Int, Vector{UInt64}}}       # (index read, gTop, the list's head cells)
    ld::LK.PL_local_data{_AHT}
    base::Int                                           # gTop before the call
end
Base.size(b::_AHBytes) = size(b.bytes)
function Base.getindex(b::_AHBytes, i::Int)
    heads = UInt64[
        b.ld.gTop >= b.base + 3k + 2 ? b.ld.gstack[b.base + 3k + 2] : UInt64(0) for
        k in 0:(length(b.bytes) - 1)
    ]
    push!(b.seen, (i, b.ld.gTop, heads))
    return b.bytes[i]
end

@testset "PL_put_list_nchars: each atom is made as its cell is written (pl-fli.c)" begin
    _, ld = _ah_new()
    t = LK.PL_new_term_ref(ld)
    base = ld.gTop
    bytes = UInt8[0xe1, 0xe2, 0xe3]
    b = _AHBytes(bytes, Tuple{Int, Int, Vector{UInt64}}[], ld, base)
    @test LK.PL_put_list_nchars(ld, t, 3, b)
    words = [LK._atom_word!(ld, LK.codeToAtom(_AHT, Int(c))) for c in bytes]
    @test ld.gTop == base + 9
    @test [s[1] for s in b.seen] == [1, 2, 3]
    # the cells are there before the first atom is made
    @test [s[2] for s in b.seen] == fill(base + 9, 3)
    # and when byte i is read, the atoms before it are in their cells, the others not yet made
    @test b.seen[1][3] == UInt64[0, 0, 0]
    @test b.seen[2][3] == UInt64[words[1], 0, 0]
    @test b.seen[3][3] == UInt64[words[1], words[2], 0]
    @test ld.gstack[[base + 2, base + 5, base + 8]] == words
end

@testset "_atom_word!: a built-in atom does not displace the announced atom (pl-inline.jl)" begin
    gd, ld = _ah_new()
    v = _ah_sym("text")
    b = LK._atom_word!(ld, v)                                   # in the engine's cache from here on
    @test LK.indexAtom(b) < ld.atoms.builtin
    loose = LK._atom_word!(ld, _ah_sym("s13ah_loose"))
    held = LK._atom_word!(ld, _ah_sym("s13ah_held"))
    @test (@atomic ld.atoms_unregistering) == held
    @test LK._atom_word!(ld, v) == b                            # a cache hit
    @test (@atomic ld.atoms_unregistering) == held
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test !_ah_valid(ld, loose)                                 # the collection did run
    @test _ah_valid(ld, held) && _ah_rec(ld, held).type.name == "text"
end

@testset "_atom_word!: the first atom after the built-in ones is still announced" begin
    _, ld = _ah_new()
    LK._atom_word!(ld, _ah_sym("s13ah_first"))                  # the index `builtin` is taken from here on
    c = LK.fetchAtomArray(ld.atoms, ld.atoms.builtin)
    @test c.type.name == "text"
    v = _ah_sym(String(UInt8[c.name[i] for i in 1:(c.length)]))
    @test LK._atom_word!(ld, v) == c.atom
    @atomic ld.atoms_unregistering = 0
    @test LK._atom_word!(ld, v) == c.atom                       # a cache hit
    @test (@atomic ld.atoms_unregistering) == c.atom
    @atomic ld.atoms_unregistering = 0
end

@testset "_stream_or_alias_term: the stream blob is held while further atoms are made (pl-read.c:1138)" begin
    gd, ld = _ah_new()
    s = LK.Sopen_string(Vector{UInt8}(codeunits("s13ah")), 5, "r")
    a = LK._stream_or_alias_term(ld, s)                         # no standard stream, no alias: its blob
    @test is_blob(a)
    w = LK.blob_handle(a)
    @test LK.ATOM_REF_COUNT(@atomic _ah_rec(ld, w).references) == 0
    loose = LK._atom_word!(ld, _ah_sym("s13ah_stream_loose"))
    LK._atom_word!(ld, _ah_sym("s13ah_stream_next"))            # takes the blob's place in atoms_unregistering
    @test (@atomic ld.atoms_unregistering) != w
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test !_ah_valid(ld, loose)
    @test _ah_valid(ld, w) && _ah_rec(ld, w).type.name == "stream"
end
