# ORIGINAL: white-box rows of the pl-text.c functions LEFTROWS20 ported (PL_unify_text_units, PL_text_unit_offset, PL_promote_text,
# PL_demote_text, textToString, PL_free_text, PL_save_text, PL_from_stack_text) — no swipl-devel counterpart: swipl cannot be asked for a
# C call (the text layer is internal), so the rows call the Julia function directly.
# The rows of PL_promote_text, PL_demote_text and textToString are dropped from this file: those three names are TEXTGAP1's (S12 stack, one definition per C name).
# test/core_lang/test_leftrows20.jl — the expected values are written from src/os/pl-text.c at the pin 18168e62 (a comment per row names the
# line's logic), never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS20.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — unifying a term with a text rides the term layer: src/os/pl-text.jl, src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L20 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: the local data."
function _l20_engine()
    gd = LK.PL_global_data{_L20}()
    return LK.PL_local_data{_L20}(gd)
end

"An ISO Latin-1 text of the code points of `s` (all below 0x100)."
_l20_lat(s::AbstractString; canonical::Bool=true) =
    LK.PL_chars_t(UInt8[UInt8(c) for c in s], length(s), LK.ENC_ISO_LATIN_1, canonical)

"An `ENC_WCHAR` text of the code points `cps`: native 4-byte units."
_l20_wide(cps::Vector{<:Integer}; canonical::Bool=false) =
    LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32.(cps))), length(cps), LK.ENC_WCHAR,
        canonical
    )

"The code points of the wide `t`."
_l20_cps(t) = [LK._wchar_at(t, i) for i in 0:(t.length - 1)]

"The text term `t` holds (an atom, a string or a list), as a `String`; `nothing` if none."
function _l20_back(ld, t::Int)
    txt = LK.PL_get_text(ld, t, LK.CVT_ATOM | LK.CVT_STRING | LK.CVT_LIST)
    return txt === nothing ? nothing : LK._text_string(txt)
end

@testset "PL_text_unit_offset (pl-text.c:839): the unit offset of a code point, -1 beyond the end" begin
    lat = _l20_lat("abc")
    @test LK.PL_text_unit_offset(lat, 0) == 0
    @test LK.PL_text_unit_offset(lat, 1) == 1
    @test LK.PL_text_unit_offset(lat, 3) == 3           # "index may be the length of the text"
    @test LK.PL_text_unit_offset(lat, 4) == -1          # if ( !p ) return (size_t)-1
    wide = _l20_wide([0x61, 0x100, 0x62]; canonical=true)
    @test LK.PL_text_unit_offset(wide, 2) == 2          # a unit is a code point, not a byte
    @test LK.PL_text_unit_offset(wide, 3) == 3
    @test LK.PL_text_unit_offset(wide, 4) == -1
    @test LK.PL_text_unit_offset(_l20_lat(""), 0) == 0
    @test LK.PL_text_unit_offset(_l20_lat(""), 1) == -1
end



@testset "PL_unify_text_units (pl-text.c:819): a range of units of a canonical text, as atom, string or list" begin
    ld = _l20_engine()
    lat = _l20_lat("hello")

    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text_units(ld, t, lat, 1, 3, LK.PL_ATOM)
    a = LK.PL_get_atom(ld, t)
    @test a !== nothing && LK.sym_text(a) == "ell"      # units 1..3

    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text_units(ld, t, lat, 0, 5, LK.PL_STRING)      # offset+len == length is in range
    @test LK.PL_is_string(ld, t) && _l20_back(ld, t) == "hello"

    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text_units(ld, t, lat, 2, 2, LK.PL_CODE_LIST)
    @test LK.PL_is_string(ld, t) == false
    @test _l20_back(ld, t) == "ll"                       # [108,108]

    # one unit as an atom: the one-character atom (codeToAtom)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text_units(ld, t, lat, 4, 1, LK.PL_ATOM)
    @test LK.sym_text(LK.PL_get_atom(ld, t)) == "o"

    # an empty range at the end: the empty atom
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text_units(ld, t, lat, 5, 0, LK.PL_ATOM)
    @test LK.sym_text(LK.PL_get_atom(ld, t)) == ""

    # out of range: offset+len > length is false and binds nothing
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_unify_text_units(ld, t, lat, 3, 3, LK.PL_ATOM)
    @test !LK.PL_unify_text_units(ld, t, lat, 6, 0, LK.PL_ATOM)
    @test !LK.PL_unify_text_units(ld, t, lat, -1, 2, LK.PL_ATOM)       # a negative size_t would fail the test too
    @test LK.PL_is_variable(ld, t)

    # a wide canonical text: units are code points
    wide = _l20_wide([0x61, 0x100, 0x62]; canonical=true)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text_units(ld, t, wide, 1, 1, LK.PL_ATOM)
    @test LK.sym_text(LK.PL_get_atom(ld, t)) == "Ā"
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text_units(ld, t, wide, 1, 2, LK.PL_ATOM)
    @test LK.sym_text(LK.PL_get_atom(ld, t)) == "Āb"
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_unify_text_units(ld, t, wide, 2, 2, LK.PL_ATOM)
end


@testset "PL_free_text, PL_save_text, PL_from_stack_text on a text of the program area: nothing to do (pl-text.c:88, 129, 1537)" begin
    ld = _l20_engine()
    t = _l20_lat("abc")
    bytes = t.text
    @test LK.PL_free_text(t) === nothing
    @test t.text === bytes && t.length == 3 && t.encoding === LK.ENC_ISO_LATIN_1 &&
        t.canonical == true
    for flags in (0, 1, 7, 0x20)
        @test LK.PL_save_text(ld, t, Int(flags)) === true
        @test LK.PL_from_stack_text(ld, t, Int(flags)) === true
    end
    @test t.text === bytes && t.length == 3 && t.encoding === LK.ENC_ISO_LATIN_1 &&
        t.canonical == true
    w = _l20_wide([0x100, 0x101])
    wb = w.text
    @test LK.PL_save_text(ld, w, 0) === true && LK.PL_from_stack_text(ld, w, 0) === true
    @test w.text === wb && w.encoding === LK.ENC_WCHAR && w.canonical == false
end
