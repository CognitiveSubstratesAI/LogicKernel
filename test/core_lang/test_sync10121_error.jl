# ORIGINAL: the unit test of what pl-error.c and os/pl-files.c of swipl-devel V10.1.21 changed: `int_range_error`, `is_negative_integer`,
# `PL_representation_error_culprit`, `PL_syntax_error_term` and the error of a file name with a 0-code. The expected values are read
# from the C of 10.1.21: the swipl on PATH is 10.1.20, whose errors name no integer.
# test/core_lang/test_sync10121_error.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SE = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_ses(x) = lk_sym(_SE, Symbol(x))
_seg(v) = lk_gnd(_SE, v)
_sef(f, xs::_SE...) = mk_expr(_SE, _SE[_ses(f), xs...])

"A fresh engine and its first term reference holding `v`."
function _se_engine(v::_SE)
    ld = LK.PL_local_data{_SE}(LK.PL_global_data{_SE}())
    t = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, t + 1, v)
    return ld, t
end

"The formal of the pending `error(Formal, _)`, or `nothing`; the exception is cleared."
function _se_formal(ld)
    ld.exception_term == 0 && return nothing
    f = child(lk_answer(ld, ld.exception_term), 2)
    LK.PL_clear_exception(ld)
    return f
end

@testset "int_range_error (pl-error.c 10.1.21)" begin
    big64 = BigInt(2)^64
    for (v, type, unsigned, want) in (
        (
            Int64(1) << 40,
            "int",
            false,
            _sef("representation_error", _sef("int", _seg(Int64(1) << 40)))
        ),
        (
            -(Int64(1) << 40),
            "int",
            false,
            _sef("representation_error", _sef("int", _seg(-(Int64(1) << 40))))
        ),
        (
            -big64,
            "int64_t",
            false,
            _sef("representation_error", _sef("int64_t", _seg(-big64)))
        ),
        (big64, "size_t", true, _sef("representation_error", _sef("size_t", _seg(big64)))),
        (
            Int64(-1),
            "size_t",
            true,
            _sef("domain_error", _ses("not_less_than_zero"), _seg(Int64(-1)))
        ),
        (
            -big64,
            "uint",
            true,
            _sef("domain_error", _ses("not_less_than_zero"), _seg(-big64))
        )
    )
        ld, t = _se_engine(_seg(v))
        @test LK.is_negative_integer(ld, t) == (v < 0)
        @test ld.exception_term == 0
        @test !LK.int_range_error(ld, t, _ses(type), unsigned)
        @test lk_eq(_se_formal(ld), want)
    end
    # no integer is not negative, and draws no error
    for v in (_seg(-1.5), _ses("a"))
        ld, t = _se_engine(v)
        @test !LK.is_negative_integer(ld, t)
        @test ld.exception_term == 0
    end
end

@testset "PL_representation_error_culprit (pl-error.c 10.1.21)" begin
    ld, t = _se_engine(_ses("a"))
    @test !LK.PL_representation_error_culprit(ld, "foo", t)
    @test lk_eq(_se_formal(ld), _sef("representation_error", _sef("foo", _ses("a"))))
end

@testset "PL_syntax_error_term (pl-error.c 10.1.21)" begin
    ld, t = _se_engine(_sef("encoding", _ses("msg")))
    @test !LK.PL_syntax_error_term(ld, t, nothing)
    @test lk_eq(_se_formal(ld), _sef("syntax_error", _sef("encoding", _ses("msg"))))
    @test !LK.PL_syntax_error(ld, "cannot_read", nothing)
    @test lk_eq(_se_formal(ld), _sef("syntax_error", _ses("cannot_read")))
end

@testset "a file name with a 0-code (os/pl-files.c 10.1.21)" begin
    ld, t = _se_engine(_seg("x\0y"))
    @test LK.PL_get_file_name(ld, t, 0) === nothing
    @test lk_eq(
        _se_formal(ld),
        _sef("representation_error", _sef("nul_terminated_string", _seg("x\0y")))
    )
    @test LK.PL_get_file_name(ld, t, Int(LK.PL_FILE_NOERRORS)) === nothing
    @test ld.exception_term == 0
end
