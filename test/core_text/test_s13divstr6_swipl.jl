# ORIGINAL: a differential of attributed variables as text arguments and white-box sets of pl-text.c — test/core_text/test_s13divstr6_swipl.jl —
# (os/pl-text.c PL_get_text: canBind under CVT_VARNOFAIL, case_write's encodings; textToAtom, unify_text: text_error) with swipl. The rows
# are test_s13divstr6_swipl.pl, run by its all/1; the .out holds swipl 11.1.0's lines (af9e2e7e).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _D6_PL = joinpath(@__DIR__, "test_s13divstr6_swipl.pl")
const _D6_OUT = joinpath(@__DIR__, "test_s13divstr6_swipl.out")

# the text of the atom that `name/1` of the program answers
function _d6_call(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::Symbol
)::String where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, name)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = LK.PL_next_solution(gd, ld, qid)
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
        return sym_text(only(lk_answers(ld, (a:a)...)))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "S13DIVSTR6: an attributed variable as a text argument (PL_get_text canBind)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, _D6_PL)
    @test st === :ok
    want = split(chomp(read(_D6_OUT, String)), '\n')
    got = split(chomp(_d6_call(gd, ld, :all)), '\n')
    @test length(want) == 13
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end

# (encoding, length, bytes, canonical) of the text the atom `a` is written as
function _d6_text(ld::LK.PL_local_data{T}, a::Symbol, flags::UInt32) where {T}
    t = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, t + 1, lk_sym(T, a), LK.PutVarMap())
    r = LK.PL_get_text(ld, t, flags)
    r === nothing && return nothing
    return (r.encoding, r.length, r.text, r.canonical)
end

# LK-ONLY: no Prolog goal reaches the CVT_WRITE conversions; the values are pl-text.c:360-423's
@testset "S13DIVSTR6: case_write tries ISO Latin-1, then ENC_WCHAR; REP_UTF8 is UTF-8 (pl-text.c PL_get_text)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    w = UInt32(LK.CVT_WRITE)
    u = w | UInt32(LK.REP_UTF8)
    @test _d6_text(ld, Symbol("é"), w) == (LK.ENC_ISO_LATIN_1, 1, UInt8[0xe9], true)
    @test _d6_text(ld, Symbol("ł"), w) == (LK.ENC_WCHAR, 1, UInt8[0x42, 0x01, 0, 0], true)
    @test LK.PL_exception(ld, 0) == 0                       # PL_clear_exception() after the first encoding
    @test _d6_text(ld, Symbol("éł"), u) ==
        (LK.ENC_UTF8, 2, UInt8[0xc3, 0xa9, 0xc5, 0x82], false)
    LK.PL_close_foreign_frame(ld, fid)
end

# LK-ONLY: a text with a code point past 0x10ffff comes from C callers only
@testset "S13DIVSTR6: textToAtom raises text_error (pl-text.c textToAtom, unify_text; pl-fli.c PL_new_atom_wchars)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    bad() = LK.PL_chars_t(UInt8[0x00, 0x00, 0x11, 0x00], 1, LK.ENC_WCHAR, false)
    # the formal of the pending error, cleared; "" for none
    function pending()::String
        ex = LK.PL_exception(ld, 0)
        ex == 0 && return ""
        f = child(lk_answer(ld, ex), 2)
        LK.PL_clear_exception(ld)
        return sym_text(child(f, 1)) * "/" * sym_text(child(f, 2))
    end
    @test LK.textToAtom(ld.atoms, bad(), ld) == 0 &&
        pending() == "representation_error/code_point"
    @test LK.textToAtom(ld.atoms, bad()) == 0 && pending() == ""          # no engine: nothing to raise in
    @test LK.PL_new_atom_wchars(ld, 1, UInt32[0x110000]) === nothing
    @test pending() == "representation_error/code_point"
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_unify_text(ld, t, 0, bad(), LK.PL_ATOM)
    @test pending() == "representation_error/code_point"
    LK.PL_close_foreign_frame(ld, fid)
end
