# ORIGINAL: the unit test of the pl-error.c ports of LEFT-ROWS7 (src/pl-error.jl): `PL_get_char_ex`, `pl_get_uint64`,
# `PL_get_uint64_ex`, `PL_get_arg_ex`, `PL_get_module_ex`, `PL_representation_error`, `PL_existence_error`,
# `PL_permission_error`, `evaluation_error`. Expected values from swipl 10.1.20 where a built-in raises the same error
# (char_type/2 for PL_get_char_ex, '$set_source_module'/1 for PL_get_module_ex, `X is 1/0` for evaluation_error); the rest
# are the C text's own (pl-error.c at the pin 18168e62), named in the comment of the testset.
# test/core_lang/test_error_rows.jl — NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ER = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_ers(x) = lk_sym(_ER, Symbol(x))
_erg(v) = lk_gnd(_ER, v)
_erf(f, xs::_ER...) = mk_expr(_ER, _ER[_ers(f), xs...])

"A fresh engine and one term reference holding `v`: `(ld, t)`."
function _er_engine(vs::_ER...)
    ld = LK.PL_local_data{_ER}(LK.PL_global_data{_ER}())
    t = LK.PL_new_term_refs(ld, length(vs))
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v)       # term reference t+i-1 is slot t+i
    end
    return ld, t
end

"The formal of the pending `error(Formal, _)` of `ld`, or `nothing`."
function _er_formal(ld)
    ld.exception_term == 0 && return nothing
    return child(lk_answer(ld, ld.exception_term), 2)
end

# swipl 10.1.20: char_type(foo,alpha): error(type_error(character,foo),_), char_type(1.5,alpha): type_error(character,1.5),
# char_type(-5,alpha): type_error(character_code,-5) (the raise inside PL_get_char stays: PL_error does not overrule it).
@testset "pl-error.c PL_get_char_ex" begin
    ld, t = _er_engine(
        _ers("a"),
        _erg(Int64(98)),
        _ers("foo"),
        _erg(1.5),
        _erg(Int64(-5)),
        _ers("end_of_file")
    )
    @test LK.PL_get_char_ex(ld, t, false) == 97
    @test LK.PL_get_char_ex(ld, t + 1, false) == 98
    @test LK.PL_get_char_ex(ld, t + 5, true) == -1                  # eof: end_of_file is -1
    @test ld.exception_term == 0
    @test LK.PL_get_char_ex(ld, t + 2, false) === nothing
    @test lk_eq(_er_formal(ld), _erf("type_error", _ers("character"), _ers("foo")))
    ld, t = _er_engine(_erg(1.5))
    @test LK.PL_get_char_ex(ld, t, false) === nothing
    @test lk_eq(_er_formal(ld), _erf("type_error", _ers("character"), _erg(1.5)))
    ld, t = _er_engine(_erg(Int64(-5)))
    @test LK.PL_get_char_ex(ld, t, false) === nothing
    @test lk_eq(_er_formal(ld), _erf("type_error", _ers("character_code"), _erg(Int64(-5))))
end

# pl-error.c pl_get_uint64 at the pin: a non-negative tagged int or int64 is the value; a negative one is
# domain_error(not_less_than_zero, T) (silent with ex = false); a bigint in 0..2^64-1 is the value, a negative bigint the
# domain error, one past 2^64-1 representation_error(uint64_t(T)); anything else type_error(integer, T).
@testset "pl-error.c pl_get_uint64 / PL_get_uint64_ex" begin
    big = BigInt(2)^64
    ld, t = _er_engine(
        _erg(Int64(42)), _erg(typemax(Int64)), _erg(big - 1), _erg(Int64(-1)), _erg(-big),
        _erg(big),
        _erg(1.5), _ers("a"), _erg(Int64(0))
    )
    @test LK.PL_get_uint64_ex(ld, t) == UInt64(42)
    @test LK.PL_get_uint64_ex(ld, t + 1) == UInt64(typemax(Int64))
    @test LK.PL_get_uint64_ex(ld, t + 2) == typemax(UInt64)
    @test LK.PL_get_uint64_ex(ld, t + 8) == UInt64(0)
    @test ld.exception_term == 0
    for (i, want) in (
        (3, _erf("domain_error", _ers("not_less_than_zero"), _erg(Int64(-1)))),
        (4, _erf("domain_error", _ers("not_less_than_zero"), _erg(-big))),
        (5, _erf("representation_error", _erf("uint64_t", _erg(big)))),   # 10.1.21
        (6, _erf("type_error", _ers("integer"), _erg(1.5))),
        (7, _erf("type_error", _ers("integer"), _ers("a")))
    )
        ld, t = _er_engine(
            _erg(Int64(42)), _erg(typemax(Int64)), _erg(big - 1), _erg(Int64(-1)),
            _erg(-big), _erg(big),
            _erg(1.5), _ers("a"), _erg(Int64(0))
        )
        @test LK.pl_get_uint64(ld, t + i, false) === nothing        # ex = false: false, no error
        @test ld.exception_term == 0
        @test LK.PL_get_uint64_ex(ld, t + i) === nothing
        @test lk_eq(_er_formal(ld), want)
    end
end

# pl-error.c PL_get_arg_ex: PL_get_arg(n, term, arg) (a compound and 0 < n <= arity) else domain_error(natural, n).
@testset "pl-error.c PL_get_arg_ex" begin
    ld, t = _er_engine(_erf("f", _ers("a"), _ers("b")), _ers("x"))
    arg = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg_ex(ld, 2, t, arg)
    @test lk_eq(lk_answer(ld, arg), _ers("b"))
    @test LK.PL_get_arg_ex(ld, 1, t, arg)
    @test lk_eq(lk_answer(ld, arg), _ers("a"))
    @test ld.exception_term == 0
    for (n, off) in ((0, 0), (3, 0), (1, 1))                        # out of range, past the arity, not a compound
        ld, t = _er_engine(_erf("f", _ers("a"), _ers("b")), _ers("x"))
        arg = LK.PL_new_term_ref(ld)
        @test !LK.PL_get_arg_ex(ld, n, t + off, arg)
        @test lk_eq(_er_formal(ld), _erf("domain_error", _ers("natural"), _erg(Int64(n))))
    end
end

# swipl 10.1.20: '$set_source_module'(1.5): error(type_error(atom,1.5),_). PL_get_module = PL_get_atom + lookupModule.
@testset "pl-error.c PL_get_module_ex" begin
    ld, t = _er_engine(_ers("user"), _ers("lr7mod"), _erg(1.5))
    gd = LK._query_gd(ld)
    @test LK.PL_get_module_ex(ld, t) == LK.MODULE_user(gd)
    m = LK.PL_get_module_ex(ld, t + 1)                              # created when there is none
    @test m !== nothing && m === LK.PL_get_module_ex(ld, t + 1)
    @test ld.exception_term == 0
    @test LK.PL_get_module_ex(ld, t + 2) === nothing
    @test lk_eq(_er_formal(ld), _erf("type_error", _ers("atom"), _erg(1.5)))
end

# pl-error.c: PL_representation_error(R) = error(representation_error(R), _), PL_existence_error(Type, Actual) =
# error(existence_error(Type, Actual), _), PL_permission_error(Op, Type, Obj) = error(permission_error(Op, Type, Obj), _).
@testset "pl-error.c PL_representation_error / PL_existence_error / PL_permission_error" begin
    ld, t = _er_engine(_ers("thing"))
    @test !LK.PL_representation_error(ld, "uint64_t")
    @test lk_eq(_er_formal(ld), _erf("representation_error", _ers("uint64_t")))
    ld, t = _er_engine(_ers("thing"))
    @test !LK.PL_existence_error(ld, "blob_type", t)
    @test lk_eq(_er_formal(ld), _erf("existence_error", _ers("blob_type"), _ers("thing")))
    ld, t = _er_engine(_ers("thing"))
    @test !LK.PL_permission_error(ld, "modify", "static_procedure", t)
    @test lk_eq(
        _er_formal(ld),
        _erf("permission_error", _ers("modify"), _ers("static_procedure"), _ers("thing"))
    )
end

# swipl 10.1.20: catch(X is 1/0, error(E,_), true): E = evaluation_error(zero_divisor).
@testset "pl-error.c evaluation_error" begin
    ld, t = _er_engine(_ers("x"))
    formal = LK.PL_new_term_ref(ld)
    @test LK.evaluation_error(ld, formal, LK.mk_sym(_ER, :zero_divisor))
    @test lk_eq(lk_answer(ld, formal), _erf("evaluation_error", _ers("zero_divisor")))
    # and through PL_error(ERR_AR_UNDEF), whose branch now calls it
    ld, t = _er_engine(_ers("x"))
    @test !LK.PL_error(ld, LK.ERR_AR_UNDEF)
    @test lk_eq(_er_formal(ld), _erf("evaluation_error", _ers("undefined")))
    # the other three codes of that branch (pl-error.c: ERR_AR_OVERFLOW -> float_overflow, ERR_AR_UNDERFLOW -> float_underflow,
    # ERR_AR_RAT_OVERFLOW -> rational_overflow)
    for (id, which) in (
        (LK.ERR_AR_OVERFLOW, "float_overflow"), (LK.ERR_AR_UNDERFLOW, "float_underflow"),
        (LK.ERR_AR_RAT_OVERFLOW, "rational_overflow")
    )
        ld, t = _er_engine(_ers("x"))
        @test !LK.PL_error(ld, id)
        @test lk_eq(_er_formal(ld), _erf("evaluation_error", _ers(which)))
    end
end

# printMessage / printMessagev: a method of each, the wrapper a separate function (the callers' behaviour is covered by
# test_top1b_swipl.jl's pl_break1 messages, which go through printMessage).
@testset "pl-error.c printMessage wraps printMessagev" begin
    sig = Tuple{LK.PL_local_data{_ER}, Symbol, Int}
    @test hasmethod(LK.printMessage, sig) && hasmethod(LK.printMessagev, sig)
    @test LK.printMessage !== LK.printMessagev
end
