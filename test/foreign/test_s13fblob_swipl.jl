# ORIGINAL: white-box rows of the blob and multi-byte text entry points of pl-fli.c and pl-text.c
# S13FBLOB: `PL_new_blob`/`PL_put_blob`/`PL_unify_blob` of the `ucs_text` and `reserved_symbol` types (pl-fli.c
# `PL_new_blob` is `lookupBlob(blob, len, type, &new)`) and `PL_mb_text` without an engine (pl-text.c). swipl has no
# predicate that makes a blob of a given type or recodes a text, so the expected values are written from the C at the pin.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

function _sb_engine(n::Int)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    return ld, LK.PL_new_term_refs(ld, n)
end

_sb_wide(codes...) = Vector{UInt8}(reinterpret(UInt8, UInt32[codes...]))

@testset "PL_new_blob of ucs_atom: the atom of the wide text (pl-fli.c PL_new_blob, lookupUCSAtom)" begin
    ld, t = _sb_engine(3)
    bytes = _sb_wide(0x3b1, 0x62)
    @test LK.PL_put_blob(ld, t, bytes, 8, LK.ucs_atom) === true
    @test LK.PL_put_blob(ld, t + 1, bytes, 8, LK.ucs_atom) === false
    a = LK.PL_get_atom(ld, t)
    @test lk_eq(a, _rs("\u03b1b"))
    @test !LK.is_blob(a) && !LK.is_reserved_symbol(a)
    @test LK._atom_word!(ld, a) == LK.lookupUCSAtom(ld.atoms, UInt32[0x3b1, 0x62])
    @test lk_eq(LK.PL_new_blob(ld, bytes, 8, LK.ucs_atom), a)
    @test LK.PL_unify_blob(ld, t + 2, bytes, 8, LK.ucs_atom)
    @test lk_eq(LK.PL_get_atom(ld, t + 2), a)
    # `len` cuts the payload
    @test lk_eq(LK.PL_new_blob(ld, _sb_wide(0x3b1, 0x62, 0x63), 8, LK.ucs_atom), a)
end

@testset "PL_new_blob of ucs_atom: a payload whose atom is not the text's is refused" begin
    ld, _ = _sb_engine(1)
    new(b, n) = LK.PL_new_blob(ld, b, n, LK.ucs_atom)
    @test_throws LK.NotPortedError new(_sb_wide(0x61, 0x62), 8)        # all Latin-1
    @test_throws LK.NotPortedError new(_sb_wide(0xff), 4)
    @test_throws LK.NotPortedError new(UInt8[], 0)
    @test_throws LK.NotPortedError new(_sb_wide(0x3b1, 0x62), 6)       # not whole wchar_t's
    @test_throws LK.NotPortedError new(_sb_wide(0xd800), 4)            # a surrogate
    @test_throws LK.NotPortedError new(_sb_wide(0x110000), 4)
    @test lk_eq(new(_sb_wide(0x100), 4), _rs("\u100"))
    @test_throws LK.NotPortedError LK.PL_new_blob(
        ld, UInt8[0x61], 1, LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_TEXT, "sb_text")
    )
end

@testset "PL_new_blob of reserved_symbol: the reserved symbol of the name (pl-ressymbol.c)" begin
    ld, t = _sb_engine(3)
    r = LK.PL_new_blob(ld, Vector{UInt8}("[]"), 2, LK.reserved_symbol)
    @test LK.is_reserved_symbol(r)
    @test lk_eq(r, LK.mk_reserved_symbol(_R, Symbol("[]")))
    @test !lk_eq(r, _rs("[]"))
    name = Vector{UInt8}("sb_reserved_tail")
    @test LK.PL_put_blob(ld, t, name, 11, LK.reserved_symbol) === true
    @test LK.PL_put_blob(ld, t + 1, name, 11, LK.reserved_symbol) === false
    a = LK.PL_get_atom(ld, t)
    @test LK.is_reserved_symbol(a) && LK.sym_text(a) == "sb_reserved"
    @test LK.PL_unify_blob(ld, t + 2, name, 11, LK.reserved_symbol)
    @test lk_eq(LK.PL_get_atom(ld, t + 2), a)
    @test LK._atom_word!(ld.atoms, ld.atom_symbols, a) ==
        LK.new_reserved_symbol(ld.atoms, 11, name)
    @test_throws LK.NotPortedError LK.PL_new_blob(ld, UInt8[0xe9], 1, LK.reserved_symbol)
end

@testset "PL_mb_text without an engine, the ISO Latin-1 target (pl-text.c PL_mb_text, PL_demote_text)" begin
    none = UInt32(0)
    iso = LK.PL_chars_t(UInt8[0x61, 0xe9], 2, LK.ENC_ISO_LATIN_1, true)
    @test LK.PL_mb_text(iso, none)
    @test iso.text == UInt8[0x61, 0xe9]
    w = LK.PL_chars_t(_sb_wide(0x61, 0xe9), 2, LK.ENC_WCHAR, true)
    @test LK.PL_mb_text(w, none)
    @test w.encoding === LK.ENC_ISO_LATIN_1 && w.text == UInt8[0x61, 0xe9]
    u = LK.PL_chars_t(Vector{UInt8}("a\ue9"), 3, LK.ENC_UTF8, false)
    @test LK.PL_mb_text(u, none)
    @test u.encoding === LK.ENC_ISO_LATIN_1 && u.text == UInt8[0x61, 0xe9] && u.length == 2
    big = LK.PL_chars_t(_sb_wide(0x3b1), 1, LK.ENC_WCHAR, true)
    @test !LK.PL_mb_text(big, none)
    @test big.encoding === LK.ENC_WCHAR
    @test_throws LK.NotPortedError LK.PL_mb_text(big, UInt32(LK.CVT_EXCEPTION))
    ok = LK.PL_chars_t(_sb_wide(0x61), 1, LK.ENC_WCHAR, true)
    @test LK.PL_mb_text(ok, UInt32(LK.CVT_EXCEPTION))
end
