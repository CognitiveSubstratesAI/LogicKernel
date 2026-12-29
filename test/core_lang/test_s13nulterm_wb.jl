# ORIGINAL: S13NULTERM: `nul_terminated_text` of pl-fli.c (10.1.21) and the getters that call it when the C's call has no `length` pointer
# allow-new-artifact: S13NULTERM2, a C function swipl cannot be asked for; the rows that swipl can answer are in the *_swipl tests
# test/core_lang/test_s13nulterm_wb.jl
#   * White-box: the expected values are written from pl-fli.c of V10.1.21 (`nul_terminated_text`, `PL_get_wchars`, `PL_get_nchars`,
#     `PL_get_list_nchars`); the depths are the string buffer entries the C holds at each return.
# UNVERIFIED: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _NT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot, a foreign frame open."
function _nt_engine()
    gd = LK.setupProlog(_NT)
    ld = LK.PL_local_data{_NT}(gd)
    LK.PL_open_foreign_frame(ld)
    return ld
end

"A new term reference holding the atom `x`."
function _nt_atom(ld, x::String)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, lk_sym(_NT, LK._sym_of_text(x)))
    return t
end

"A new term reference holding the string `x`."
function _nt_string(ld, x::String)
    t = LK.PL_new_term_ref(ld)
    LK.setSlotValue!(ld, t + 1, LK.mk_gnd(_NT, x))
    return t
end

"A new term reference holding the code list of the characters of `x`."
function _nt_codes(ld, x::String)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_variable(ld, t)
    flags = LK.PL_CODE_LIST | Int(LK.REP_UTF8)              # the length given: strlen() would stop at the 0
    @test LK.PL_unify_chars(ld, t, flags, ncodeunits(x), codeunits(x))
    return t
end

"""
What is pending, and clear it: `:none`, `:refused` for `error(representation_error(nul_terminated_string(Culprit)), _)` with
the term of `culprit` in it, else the name of the formal term.
"""
function _nt_pending(ld, culprit)::Symbol
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return :none
    f, what, arg = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    name, arity = LK.PL_get_name_arity(ld, f)
    r = Symbol(lk_name(name))
    if r === :representation_error && arity == 1 && LK._PL_get_arg(ld, 1, f, what)
        na = LK.PL_get_name_arity(ld, what)
        if na !== nothing && na[2] == 1 && String(lk_name(na[1])) == "nul_terminated_string"
            LK._PL_get_arg(ld, 1, what, arg)
            r = LK.PL_compare(ld, arg, culprit) == 0 ? :refused : :other_culprit
        end
    end
    LK.PL_clear_exception(ld)
    return r
end

"An `ENC_WCHAR` text of the code points `cs`."
_nt_wide(cs) = LK.PL_chars_t(
    Vector{UInt8}(reinterpret(UInt8, UInt32[cs...])), length(cs), LK.ENC_WCHAR, true
)
"An `ENC_ISO_LATIN_1` text of the codes `cs`."
_nt_narrow(cs) = LK.PL_chars_t(UInt8[cs...], length(cs), LK.ENC_ISO_LATIN_1, true)

const _NT_NO = UInt32(0)
const _NT_EX = UInt32(LK.CVT_EXCEPTION)

@testset "nul_terminated_text: narrow and wide, with and without CVT_EXCEPTION" begin
    ld = _nt_engine()
    c = _nt_atom(ld, "the culprit")
    for (text, nul) in (
        (_nt_narrow([]), false),
        (_nt_narrow([0x61, 0xff]), false),
        (_nt_narrow([0x00]), true),
        (_nt_narrow([0x00, 0x61]), true),
        (_nt_narrow([0x61, 0x00, 0x62]), true),
        (_nt_narrow([0x61, 0x00]), true),                   # the last one: memchr goes to text->length
        (_nt_wide([]), false),
        (_nt_wide([0x61, 0x4e00]), false),                  # 0 bytes, no 0 character
        (_nt_wide([0x10000]), false),
        (_nt_wide([0x00, 0x4e00]), true),
        (_nt_wide([0x4e00, 0x00, 0x61]), true),
        (_nt_wide([0x4e00, 0x00]), true)
    )
        row = (text.encoding, copy(text.text))
        @test (row, LK.nul_terminated_text(ld, c, text, _NT_NO)) == (row, !nul)
        @test (row, _nt_pending(ld, c)) == (row, :none)
        @test (row, LK.nul_terminated_text(ld, c, text, _NT_EX)) == (row, !nul)
        @test (row, _nt_pending(ld, c)) == (row, nul ? :refused : :none)
    end
end

@testset "PL_get_nchars, PL_get_chars: the 0 code is refused where no length is asked for" begin
    ld = _nt_engine()
    for make in (_nt_atom, _nt_string, _nt_codes), rep in (_NT_NO, UInt32(LK.REP_UTF8))
        good, bad = make(ld, "ab"), make(ld, "a\0b")
        whole, two = UInt8[0x61, 0x00, 0x62], UInt8[0x61, 0x62]
        flags = UInt32(LK.CVT_ALL) | rep
        row = (make, rep)
        # with a length: the text as it is
        @test (row, LK.PL_get_nchars(ld, bad, flags | _NT_EX)) == (row, (3, whole))
        @test (row, LK.PL_get_nchars(ld, bad, flags | _NT_EX, true)) == (row, (3, whole))
        @test (row, _nt_pending(ld, bad)) == (row, :none)
        # without
        @test (row, LK.PL_get_nchars(ld, good, flags | _NT_EX, false)) == (row, (2, two))
        @test (row, LK.PL_get_chars(ld, good, flags | _NT_EX)) == (row, two)
        @test (row, _nt_pending(ld, good)) == (row, :none)
        @test (row, LK.PL_get_nchars(ld, bad, flags, false)) == (row, nothing)
        @test (row, LK.PL_get_chars(ld, bad, flags)) == (row, nothing)
        @test (row, _nt_pending(ld, bad)) == (row, :none)
        @test (row, LK.PL_get_nchars(ld, bad, flags | _NT_EX, false)) == (row, nothing)
        @test (row, _nt_pending(ld, bad)) == (row, :refused)
        @test (row, LK.PL_get_chars(ld, bad, flags | _NT_EX)) == (row, nothing)
        @test (row, _nt_pending(ld, bad)) == (row, :refused)
    end
    # the recoding comes first (PL_mb_text): a character above 0xff has no ISO Latin-1 text, 0 code or not
    wide = _nt_atom(ld, "\u4e00\0")
    @test LK.PL_get_chars(ld, wide, LK.CVT_ATOM | _NT_EX) === nothing
    @test _nt_pending(ld, wide) === :representation_error
    @test LK.PL_get_chars(ld, wide, LK.CVT_ATOM | LK.REP_UTF8 | _NT_EX) === nothing
    @test _nt_pending(ld, wide) === :refused
end

@testset "PL_get_wchars: the 0 code is refused where no length is asked for" begin
    ld = _nt_engine()
    flags = UInt32(LK.CVT_ALL)
    for make in (_nt_atom, _nt_string, _nt_codes), c in ('a', '\u4e00')
        good, bad = make(ld, "$(c)b"), make(ld, "$(c)\0b")
        row = (make, c)
        whole, two = UInt32[UInt32(c), 0x00, 0x62], UInt32[UInt32(c), 0x62]
        @test (row, LK.PL_get_wchars(ld, bad, flags | _NT_EX)) == (row, whole)
        @test (row, _nt_pending(ld, bad)) == (row, :none)
        @test (row, LK.PL_get_wchars(ld, good, flags | _NT_EX, false)) == (row, two)
        @test (row, _nt_pending(ld, good)) == (row, :none)
        @test (row, LK.PL_get_wchars(ld, bad, flags, false)) == (row, nothing)
        @test (row, _nt_pending(ld, bad)) == (row, :none)
        @test (row, LK.PL_get_wchars(ld, bad, flags | _NT_EX, false)) == (row, nothing)
        @test (row, _nt_pending(ld, bad)) == (row, :refused)
    end
end

@testset "PL_get_list_nchars, PL_get_list_chars: the 0 code, and the entry given back with it" begin
    ld = _nt_engine()
    good, bad = _nt_codes(ld, "ab"), _nt_codes(ld, "a\0b")
    stack = ld.fli.string_buffers
    base = stack.top
    ring = UInt32(LK.BUF_STACK)
    @test LK.PL_get_list_nchars(ld, bad, ring | _NT_EX) == UInt8[0x61, 0x00, 0x62]
    @test LK.PL_get_list_chars(ld, good, ring | _NT_EX) == UInt8[0x61, 0x62]
    @test _nt_pending(ld, bad) === :none
    @test stack.top == base + 2                             # both texts wait for the caller's mark
    @test LK.PL_get_list_nchars(ld, bad, ring, false) === nothing
    @test LK.PL_get_list_chars(ld, bad, ring) === nothing
    @test _nt_pending(ld, bad) === :none
    @test LK.PL_get_list_chars(ld, bad, ring | _NT_EX) === nothing
    @test _nt_pending(ld, bad) === :refused
    @test stack.top == base + 2                             # unfindBuffer(b, flags)
    # a discardable buffer is no entry
    @test LK.PL_get_list_chars(ld, bad, _NT_EX) === nothing
    @test _nt_pending(ld, bad) === :refused
    @test stack.top == base + 2
    LK.PL_STRINGS_RELEASE(ld, base)
end

@testset "the entries of a refused text: given back under BUF_MALLOC, else left to the caller's mark" begin
    ld = _nt_engine()
    bad = _nt_codes(ld, "a\0b")                             # PL_get_text takes one entry for a code list
    stack = ld.fli.string_buffers
    base = stack.top
    malloc = UInt32(LK.BUF_MALLOC)
    wchars(ld, t, fl) = LK.PL_get_wchars(ld, t, fl, false)
    # taken: the list's entry; PL_promote_text takes one more for the wide text
    for (getter, taken) in ((LK.PL_get_chars, 1), (wchars, 2))
        @test getter(ld, bad, LK.CVT_LIST | malloc) === nothing
        @test stack.top == base
        @test getter(ld, bad, LK.CVT_LIST | malloc | _NT_EX) === nothing
        @test _nt_pending(ld, bad) === :refused
        @test stack.top == base
        @test getter(ld, bad, LK.CVT_LIST) === nothing
        @test stack.top == base + taken
        LK.PL_STRINGS_RELEASE(ld, base)
    end
end
