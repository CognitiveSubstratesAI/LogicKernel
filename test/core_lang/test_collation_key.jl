# ORIGINAL: the rows of `collation_key/2` (pl-prims.c:4734-4784 at swipl-devel 18168e629eab) under a locale whose collation table has
# weights that are no code point. test/core_lang/test_collation_key.jl. NOT RUN when written (edit-only lane, nothing compiled).
# Expected values from swipl (2026-12-22, `setlocale(collate, _, 'en_US.UTF-8')`): `collation_key(abc, K)` has the codes
# [353,366,377,1,29,29,29,1,2,2,2,1,1,24733,1,24825,1,24861]; for 2048 characters of U+0001..U+2FFFF, the first U+7602, it raises
# `representation_error(code_point)`. The weights are the C library's, so the rows take the character and the key from `wcsxfrm`
# itself. The kernel-only rows under the "C" locale are in test_prims_c_swipl.jl.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the key is made of the atom's text; every type in CI and at milestones.
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

const _CK_LC_COLLATE = Cint(3)                  # glibc's <locale.h>

_ck_setlocale(name) = ccall(:setlocale, Cstring, (Cint, Cstring), _CK_LC_COLLATE, name)

# the weights `wcsxfrm` gives the one-character text `c`
function _ck_weights(c::Int)::Vector{Int}
    s = Cwchar_t[Cwchar_t(c), Cwchar_t(0)]
    o = Vector{Cwchar_t}(undef, 256)
    n = ccall(:wcsxfrm, Csize_t, (Ptr{Cwchar_t}, Ptr{Cwchar_t}, Csize_t), o, s, 256)
    return Int[Int(o[i]) for i in 1:Int(n)]
end

function _ck_call(db, goal)::Bool
    g = LK.PL_new_term_ref(db.ld)
    LK.putSlotValue!(db.ld, g + 1, goal)
    ok = LK.callProlog(db.gd, db.ld, db.user.index, g, LK.PL_Q_PASS_EXCEPTION)
    LK.PL_exception(db.ld, 0) != 0 && LK.PL_clear_exception(db.ld)
    return ok
end

@testset "collation_key/2: the key of a locale, and a weight that is no code point" begin
    old = unsafe_string(_ck_setlocale(C_NULL))
    try
        db = _RDB()                             # it sets the locale of the environment (initLocale): the row's own comes after it
        @test _ck_setlocale("en_US.UTF-8") != C_NULL
        db.ld.GD = db.gd
        LK.PL_open_foreign_frame(db.ld)
        s = Cwchar_t[Cwchar_t('a'), Cwchar_t('b'), Cwchar_t('c'), Cwchar_t(0)]
        o = Vector{Cwchar_t}(undef, 256)
        n = ccall(:wcsxfrm, Csize_t, (Ptr{Cwchar_t}, Ptr{Cwchar_t}, Csize_t), o, s, 256)
        key = String(Char.(o[1:Int(n)]))
        @test !isempty(key) && key != "abc"
        @test _ck_call(db, _rf("collation_key", _rs("abc"), _rg(key)))
        bad = findfirst(
            c -> !LK.IS_UTF16_SURROGATE(c) && !all(LK.VALID_CODE_POINT, _ck_weights(c)),
            1:0x2ffff
        )
        @test bad !== nothing
        goal = _rf(
            "catch",
            _rf(",", _rf("collation_key", _rs(string(Char(bad))), _rv(1)), _rs("fail")),
            _rf("error", _rf("representation_error", _rs("code_point")), _rv(2)),
            _rs("true")
        )
        @test _ck_call(db, goal)
    finally
        _ck_setlocale(old)
    end
end
