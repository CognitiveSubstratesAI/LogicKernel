# ORIGINAL: white-box rows of `PL_mb_text` without an `ld` argument and of `PL_get_text`'s `CVT_VARIABLE` (pl-text.c)
# S13MBTEXT: upstream has one `PL_mb_text`, raising with `PL_error(NULL, ...)` in the calling thread's engine; ours raises in the
# calling task's engine. swipl has no predicate that recodes a text or asks for a variable's name by flag, and a variable's
# `_<number>` is its address, so the expected values are written from the C at the pin.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

function _mt_engine(n::Int)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    return ld, LK.PL_new_term_refs(ld, n)
end

_mt_wide(codes...) = Vector{UInt8}(reinterpret(UInt8, UInt32[codes...]))

# `f()` with the calling task attached to `ld` (or to none)
function _mt_with_engine(f, ld)
    old = LK.GLOBAL_LD()
    try
        LK.TLD_set_LD(ld)
        return f()
    finally
        LK.TLD_set_LD(old)
    end
end

@testset "PL_mb_text raises in the calling task's engine (pl-text.c PL_mb_text, PL_demote_text)" begin
    ld, t = _mt_engine(2)
    big = LK.PL_chars_t(_mt_wide(0x3b1), 1, LK.ENC_WCHAR, true)
    _mt_with_engine(ld) do
        @test LK.PL_mb_text(big, UInt32(0)) === false       # no CVT_EXCEPTION: no error
        @test ld.exception_term == 0
        @test LK.PL_mb_text(big, UInt32(LK.CVT_EXCEPTION)) === false
    end
    @test big.encoding === LK.ENC_WCHAR
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    @test LK.PL_get_arg(ld, 1, ex, t)
    @test lk_eq(
        lk_answer(ld, t), mk_expr(_R, _R[_rs(:representation_error), _rs(:encoding)])
    )
end

@testset "PL_mb_text with no engine attached answers false (pl-text.c PL_mb_text)" begin
    ld, _ = _mt_engine(1)
    big = LK.PL_chars_t(_mt_wide(0x3b1), 1, LK.ENC_WCHAR, true)
    ok = LK.PL_chars_t(_mt_wide(0x61), 1, LK.ENC_WCHAR, true)
    _mt_with_engine(nothing) do
        @test LK.PL_mb_text(big, UInt32(LK.CVT_EXCEPTION)) === false
        @test LK.PL_mb_text(ok, UInt32(LK.CVT_EXCEPTION)) === true
    end
    @test ok.text == UInt8[0x61] && ok.encoding === LK.ENC_ISO_LATIN_1
    latin = LK.PL_chars_t(UInt8[0xe9], 1, LK.ENC_ISO_LATIN_1, true)
    @test LK.PL_mb_text(latin, UInt32(LK.REP_UTF8)) === true
    @test latin.text == UInt8[0xc3, 0xa9] && latin.encoding === LK.ENC_UTF8
    @test ld.exception_term == 0
end

@testset "PL_get_text CVT_VARIABLE: the name of an unbound variable (pl-text.c PL_get_text, varName)" begin
    ld, t = _mt_engine(2)
    txt = LK.PL_get_text(ld, t, UInt32(LK.CVT_VARIABLE))
    name = LK.varName(ld, t)
    @test startswith(name, "_")
    @test txt.text == Vector{UInt8}(name)
    @test txt.length == ncodeunits(name)
    @test txt.encoding === LK.ENC_ISO_LATIN_1 && txt.canonical
    @test LK.PL_get_text(ld, t, UInt32(LK.CVT_ATOM)) === nothing
    # CVT_LIST comes first, as upstream: a variable is a partial list, not a name
    @test LK.PL_get_text(ld, t, UInt32(LK.CVT_VARIABLE | LK.CVT_LIST)) === nothing
    LK.PL_put_integer(ld, t + 1, 1)
    @test LK.PL_get_text(ld, t + 1, UInt32(LK.CVT_VARIABLE)) === nothing
end
