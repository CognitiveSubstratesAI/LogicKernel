# ORIGINAL: a differential of byte recoding and text lists and white-box sets of pl-text.c — test/core_text/test_s13divstr7_swipl.jl —
# (os/pl-text.c unify_text, PL_canonicalise_text, PL_text_recode, Sopen_text; pl-codelist.h) with swipl. The rows are
# test_s13divstr7_swipl.pl, run by its all/1; the .out holds swipl 11.1.0's lines (af9e2e7e; u8_high: a
# sequence past 0x10ffff is not decoded since e23f9ceb3).
# NOT RUN: written edit-only
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _D7_PL = joinpath(@__DIR__, "test_s13divstr7_swipl.pl")
const _D7_OUT = joinpath(@__DIR__, "test_s13divstr7_swipl.out")

# the text of the atom that `name/1` of the program answers
function _d7_call(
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

@testset "S13DIVSTR7: string_bytes/3 and the lists of a text (pl-text.c)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, _D7_PL)
    @test st === :ok
    want = split(chomp(read(_D7_OUT, String)), '\n')
    got = split(chomp(_d7_call(gd, ld, :all)), '\n')
    @test length(want) == 41
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
    # peek_string/3 on a UTF-16 stream that holds the characters asked for: swipl has no answer (pl-file.jl, DIVERGES)
    @test _d7_call(gd, ld, :own) ==
        "[own_u16-[65,322],own_u16_latin-[65],own_u16_pair-representation_error(code_point)]"
end

# the formal of the pending error, cleared; "" for none
function _d7_pending(ld::LK.PL_local_data)::String
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return ""
    f = child(lk_answer(ld, ex), 2)
    LK.PL_clear_exception(ld)
    return sym_text(child(f, 1)) * "/" * sym_text(child(f, 2))
end

_d7_wide() = LK.PL_chars_t(UInt8[0x61, 0, 0, 0, 0x42, 0x01, 0, 0], 2, LK.ENC_WCHAR, true)
_d7_latin() = LK.PL_chars_t(UInt8[0x61, 0x62, 0x63], 2, LK.ENC_ISO_LATIN_1, true)
_d7_pair() = LK.PL_chars_t(UInt8[0x3d, 0xd8, 0x00, 0xde], 4, LK.ENC_UTF16LE, false)

# LK-ONLY: the tail reference and the term references given back are seen by C callers only
@testset "S13DIVSTR7: unify_text builds a list with INIT_SEQ_STRING .. CLOSE_SEQ_STRING (pl-codelist.h)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    for type in (LK.PL_CODE_LIST, LK.PL_CHAR_LIST)
        t = LK.PL_new_term_ref(ld)
        tail = LK.PL_new_term_ref(ld)
        top = ld.gTop
        @test LK.PL_unify_text(ld, t, tail, _d7_wide(), type)
        @test ld.gTop >= top + 6                            # INIT_SEQ_STRING(2): three words a cell
        @test LK.PL_skip_list(ld, t) == (LK.PL_PARTIAL_LIST, 2)
        @test LK.PL_new_term_ref(ld) == tail + 1            # PL_reset_term_refs(l)
        @test LK.PL_unify_nil(ld, tail)                     # the tail is the list's own
        @test LK.PL_skip_list(ld, t) == (LK.PL_LIST, 2)

        t = LK.PL_new_term_ref(ld)                          # an empty text: the tail is the term
        tail = LK.PL_new_term_ref(ld)
        none = LK.PL_chars_t(UInt8[], 0, LK.ENC_ISO_LATIN_1, true)
        @test LK.PL_unify_text(ld, t, tail, none, type)
        @test LK.PL_unify_nil(ld, tail) && LK.PL_skip_list(ld, t) == (LK.PL_LIST, 0)

        t = LK.PL_new_term_ref(ld)                          # `length` bytes, not the vector
        @test LK.PL_unify_text(ld, t, 0, _d7_latin(), type)
        @test LK.PL_skip_list(ld, t) == (LK.PL_LIST, 2)
        @test_throws ErrorException LK.PL_unify_text(ld, t, 0, _d7_pair(), type)    # default: assert(0)
    end
    LK.PL_close_foreign_frame(ld, fid)
end

# LK-ONLY: the state of the text between the two calls; the predicate's answer is row u16le_pair
@testset "S13DIVSTR7: a decoded UTF-16 text is not canonical yet (pl-text.c PL_canonicalise_text, unify_text)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    x = _d7_pair()
    @test LK.PL_canonicalise_text(x) == 1
    @test (x.encoding, x.length, x.canonical) == (LK.ENC_WCHAR, 2, false)
    @test LK.PL_canonicalise_text(x) == LK.ERR_TEXT_INVALID_CODE_POINT
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_unify_text(ld, t, 0, _d7_pair(), LK.PL_STRING)
    @test _d7_pending(ld) == "representation_error/code_point"
    LK.PL_close_foreign_frame(ld, fid)
end

# LK-ONLY: the modes and the sizes are those of C callers
@testset "S13DIVSTR7: Sopen_text sets errno and reads the text's units (pl-text.c Sopen_text)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    Base.Libc.errno(0)
    s = LK.Sopen_text(ld, _d7_wide(), "w")
    e = Base.Libc.errno()
    @test s === nothing
    @test e == Base.Libc.EINVAL
    for (text, want) in ((_d7_latin(), [0x61, 0x62, -1]), (_d7_wide(), [0x61, 0x142, -1]))
        r = LK.Sopen_text(ld, text, "r")
        @test r !== nothing
        @test r.encoding === text.encoding
        @test [LK.Sgetcode(r) for _ in 1:3] == want
    end
end
