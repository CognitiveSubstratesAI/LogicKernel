# ORIGINAL: the unit test of the pl-ressymbol.c ports of LEFT-ROWS7 (src/pl-ressymbol.jl): `_PL_atoms`, `blob_write_reserved_symbol`,
# `new_reserved_symbol`, `textToReservedSymbol` are not callable from Prolog, so the expected values are the C text's own (read at the
# pin 18168e62, src/pl-ressymbol.c): the special-atoms list, rc ? 1 : -1, one reserved symbol per name and not the text atom of the
# same name, 0 for a text that is not ISO Latin-1. swipl 10.1.20: `atom([])` is false, `atom('[]')` true, `[] == '[]'` false,
# `write([])` prints `[]` (the writer's `is_nil` branch, which blob_write_reserved_symbol calls).
# test/core_lang/test_ressymbol_rows.jl — _PL_atoms, blob_write_reserved_symbol, new_reserved_symbol, textToReservedSymbol. NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_rsgd() = LK.PL_global_data{_RS}()

function _rs_write(t, flags::Int)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    rc = LK.blob_write_reserved_symbol(s, t, flags)
    LK.Sclose(s)
    b = bufp[]
    return rc, (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
end

@testset "pl-ressymbol.c: _PL_atoms is the list of special atoms, ended by 0" begin
    a = LK._PL_atoms()
    @test length(a) == 7 && a[end] == 0
    @test a[1] == LK.ATOM_nil                                       # 0: []
    @test a[2] == LK.builtin_atom("dot")                            # 1: .(_|_) or '[|]'(_,_)
    @test a[3:6] == (
        LK.builtin_atom("dict"),
        LK.builtin_atom("trienode"),
        LK.builtin_atom("no_value"),
        LK.builtin_atom("term_t_free")
    )
    @test all(!=(0), a[1:6]) && length(unique(a)) == 7
    gd = _rsgd()
    for w in a[1:6]                                                 # the reserved ones: dot is a text atom
        w == a[2] && continue
        @test LK.atomValue(gd.atoms, w).type === LK.reserved_symbol
    end
    @test LK.atomValue(gd.atoms, a[2]).type !== LK.reserved_symbol
end

@testset "pl-ressymbol.c: new_reserved_symbol is one atom per name, not the text atom of that name" begin
    gd = _rsgd()
    bytes = Vector{UInt8}(codeunits("gvrs"))
    w = LK.new_reserved_symbol(gd.atoms, 4, bytes)
    @test w != 0
    @test LK.atomValue(gd.atoms, w).type === LK.reserved_symbol
    # the symbol's name is the `len` bytes given (lookupBlob stores them): length 4, the name `gvrs`
    @test LK.atomValue(gd.atoms, w).length == 4
    @test LK.atomValue(gd.atoms, w).name[1:4] == bytes
    @test LK.new_reserved_symbol(gd.atoms, 4, copy(bytes)) == w     # unique
    @test LK.new_reserved_symbol(gd.atoms, 3, bytes) != w           # the length counts
    @test LK.lookupAtom(gd.atoms, bytes, 4) != w                    # atom('[]') vs [] : two atoms
    # `[]` is a reserved symbol of the name "[]" (initReservedSymbols), so looking it up by name finds ATOM_nil itself, while the text atom '[]' is another atom
    @test LK.new_reserved_symbol(gd.atoms, 2, Vector{UInt8}(codeunits("[]"))) == LK.ATOM_nil
    @test LK.lookupAtom(gd.atoms, Vector{UInt8}(codeunits("[]")), 2) != LK.ATOM_nil   # swipl 10.1.20: [] == '[]' fails
end

@testset "pl-ressymbol.c: textToReservedSymbol takes Latin-1 text only" begin
    gd = _rsgd()
    t = LK.PL_chars_t(Vector{UInt8}(codeunits("gvrs")), 4, LK.ENC_ISO_LATIN_1, false)
    w = LK.textToReservedSymbol(gd.atoms, t)
    @test w != 0 &&
        w == LK.new_reserved_symbol(gd.atoms, 4, Vector{UInt8}(codeunits("gvrs")))
    @test LK.atomValue(gd.atoms, w).type === LK.reserved_symbol
    # UTF-8 text with only Latin-1 code points is canonicalised to ISO Latin-1 first (é = 0xE9)
    u = LK.PL_chars_t(Vector{UInt8}(codeunits("é")), 1, LK.ENC_UTF8, false)
    wu = LK.textToReservedSymbol(gd.atoms, u)
    @test wu != 0 && wu == LK.new_reserved_symbol(gd.atoms, 1, UInt8[0xe9])
    # a code point above 0xFF: the text stays wide, `text->encoding == ENC_ISO_LATIN_1` fails, 0 is returned
    wide = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32[0x100])), 1, LK.ENC_WCHAR, false
    )
    @test LK.textToReservedSymbol(gd.atoms, wide) == 0
    # a wide text whose code points all fit Latin-1 is demoted by PL_canonicalise_text and is accepted
    narrow = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32[0x67, 0x76])), 2, LK.ENC_WCHAR, false
    )
    @test LK.textToReservedSymbol(gd.atoms, narrow) ==
        LK.new_reserved_symbol(gd.atoms, 2, Vector{UInt8}(codeunits("gv")))
end

@testset "pl-ressymbol.c: blob_write_reserved_symbol answers 1 for a written symbol" begin
    nil = LK.mk_nil(_RS)
    @test _rs_write(nil, 0) == (1, "[]")                            # write([]) in swipl 10.1.20: []
    @test _rs_write(nil, LK.PL_WRT_QUOTED) == (1, "[]")             # writeq([]): []
    rs = LK.mk_reserved_symbol(_RS, :gvrs)
    @test _rs_write(rs, 0) == (1, "gvrs")                           # writeReservedSymbol, flags 0: the bytes
    @test _rs_write(rs, LK.PL_WRT_QUOTED) == (1, "C'gvrs'")        # quoted: C'name' (pl-write.c writeReservedSymbol)
end
