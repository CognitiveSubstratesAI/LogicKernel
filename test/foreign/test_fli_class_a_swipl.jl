# ORIGINAL: PORT-Q5's gate — the PL_cvt_* converters and PL_same_compound of pl-fli.c (src/pl-fli.jl) on term references; upstream has no such test.
# test/foreign/test_fli_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# The PL_cvt_* functions are C-interface contracts that no Prolog goal reaches directly, so swipl 10.1.20
# cannot be asked for their answers: the expected values are written from pl-fli.c:1233-1420 and
# pl-error.c at the pin (each converter is a thin call of a `*_ex` reader or a unifier; the error
# terms are the readers'), and the type of each value is the C type's: `int` is 32 bits, `size_t` is
# unsigned, `float` is a narrowed double. The error a failed converter leaves pending is read as its
# formal term (`type_error(integer, a)`, `representation_error(int)`, `domain_error(not_less_than_zero, -1)`,
# `instantiation_error`).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-fli.jl, src/pl-error.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(ld, t)` — the value `i` is term reference `t + i - 1`."
function _q5_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return ld, t
end

# the values, in term-reference order
const _Q5_VALS = _R[
    _rg(Int64(42)),            # 0
    _rg(Int64(1) << 40),       # 1: past `int`, inside `long`
    _rs("a"),                  # 2
    _rs("true"),               # 3
    _rg(2.5),                  # 4
    _rf("f", _rs("x")),        # 5
    _rv(7),                    # 6: an unbound variable
    _rg(Int64(-1)),            # 7
    _rg(Int64(1) << 33),       # 8: past `unsigned int`
    _rs("on"),                 # 9
    _rg(Int64(7)),             # 10
    _rg(1.0e300),              # 11: past `float`
    _rf("f", _rs("x"))         # 12: equal to value 5, a compound of its own
]

"The pending exception's formal term (the first argument of `error/2`), cleared; `nothing` when none is pending."
function _q5_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return child(ball, 2)
end

"Whether `f` is `name(args...)` — the functor name and the children after the head, by name or value."
function _q5_is(f, name::Symbol, args...)
    f === nothing && return false
    lk_name(child(f, 1)) == name || return false
    for (i, a) in enumerate(args)
        c = child(f, i + 1)
        if a isa Symbol
            lk_name(c) == a || return false
        else
            lk_value(c) == a || return false
        end
    end
    return true
end

@testset "PL_cvt_i_*: the value a reference holds, or the reader's error" begin
    ld, t = _q5_engine(_Q5_VALS)

    # PL_cvt_i_bool = PL_get_bool_ex: true/on/false/off/1/0, else type_error(bool, T)
    @test LK.PL_cvt_i_bool(ld, t + 3) === true
    @test LK.PL_cvt_i_bool(ld, t + 9) === true
    @test ld.exception_term == 0
    @test LK.PL_cvt_i_bool(ld, t) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :bool, 42)

    # PL_cvt_i_int and PL_cvt_i_int32 = PL_get_integer_ex: the C int; out of range is a representation error
    for cvt in (LK.PL_cvt_i_int, LK.PL_cvt_i_int32)
        @test cvt(ld, t) == 42
        @test cvt(ld, t + 7) == -1
        @test cvt(ld, t + 1) === nothing
        @test _q5_is(_q5_formal(ld), :representation_error, :int)
        @test cvt(ld, t + 2) === nothing
        @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)
        @test cvt(ld, t + 4) === nothing
        @test _q5_is(_q5_formal(ld), :type_error, :integer, 2.5)
    end

    # PL_cvt_i_long = PL_get_long_ex: 64 bits here
    @test LK.PL_cvt_i_long(ld, t + 1) == Int64(1) << 40
    @test LK.PL_cvt_i_long(ld, t + 7) == -1
    @test LK.PL_cvt_i_long(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)

    # PL_cvt_i_uint32 = PL_cvt_i_uint: 0..UINT_MAX; a negative or too large integer is a representation error
    @test LK.PL_cvt_i_uint32(ld, t) == 42
    @test LK.PL_cvt_i_uint32(ld, t + 7) === nothing
    @test _q5_is(_q5_formal(ld), :representation_error, :uint)
    @test LK.PL_cvt_i_uint32(ld, t + 8) === nothing
    @test _q5_is(_q5_formal(ld), :representation_error, :uint)
    @test LK.PL_cvt_i_uint32(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)

    # PL_cvt_i_size_t = PL_get_size_ex: an unsigned 64-bit; negative is a domain error, an unbound reference
    # an instantiation error (PL_error's rule for an unbound culprit)
    @test LK.PL_cvt_i_size_t(ld, t) === UInt64(42)
    @test LK.PL_cvt_i_size_t(ld, t + 1) === UInt64(1) << 40
    @test LK.PL_cvt_i_size_t(ld, t + 7) === nothing
    @test _q5_is(_q5_formal(ld), :domain_error, :not_less_than_zero, -1)
    @test LK.PL_cvt_i_size_t(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)
    @test LK.PL_cvt_i_size_t(ld, t + 6) === nothing
    f = _q5_formal(ld)
    @test f !== nothing && lk_name(f) == :instantiation_error

    # PL_cvt_i_float = PL_get_float_ex: a float, an integer promoted; anything else type_error(float, T)
    @test LK.PL_cvt_i_float(ld, t + 4) === 2.5
    @test LK.PL_cvt_i_float(ld, t + 10) === 7.0
    @test LK.PL_cvt_i_float(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :float, :a)

    # PL_cvt_i_single: the double read, narrowed as C's `(float)f` does (past FLT_MAX: infinite)
    @test LK.PL_cvt_i_single(ld, t + 4) === Float32(2.5)
    @test LK.PL_cvt_i_single(ld, t + 10) === Float32(7)
    @test LK.PL_cvt_i_single(ld, t + 11) === Inf32
    @test LK.PL_cvt_i_single(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :float, :a)

    # PL_cvt_i_atom = PL_get_atom_ex
    a = LK.PL_cvt_i_atom(ld, t + 2)
    @test a !== nothing && lk_name(a) == :a
    @test LK.PL_cvt_i_atom(ld, t) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :atom, 42)

    # PL_cvt_i_address = PL_get_pointer_ex: any int64 is a pointer here (as the pin's 64-bit code); else type_error(address, T)
    @test LK.PL_cvt_i_address(ld, t) == 42
    @test LK.PL_cvt_i_address(ld, t + 1) == Int64(1) << 40
    @test LK.PL_cvt_i_address(ld, t + 7) == -1
    @test LK.PL_cvt_i_address(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :address, :a)
    @test ld.exception_term == 0
end

@testset "PL_cvt_o_*: unify the reference with a C value" begin
    ld, t = _q5_engine(_Q5_VALS)

    # PL_cvt_o_int64 = unify_int64_ex(p, c, true): a variable gets it, an equal integer succeeds, a different
    # integer fails without an error, a non-integer raises type_error(integer, T)
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_int64(ld, 5, v)
    @test LK.PL_get_integer(ld, v) == 5
    @test LK.PL_cvt_o_int64(ld, 5, v)
    @test !LK.PL_cvt_o_int64(ld, 6, v) && ld.exception_term == 0
    @test LK.PL_cvt_o_int64(ld, Int64(1) << 40, t + 1)
    @test !LK.PL_cvt_o_int64(ld, 5, t + 2)
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)

    # PL_cvt_o_float = PL_unify_float
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_float(ld, 2.5, v)
    @test LK.PL_get_float(ld, v) === 2.5
    @test LK.PL_cvt_o_float(ld, 2.5, v)
    @test !LK.PL_cvt_o_float(ld, 3.5, v)
    @test !LK.PL_cvt_o_float(ld, 2.5, t + 2) && ld.exception_term == 0

    # PL_cvt_o_single: the C float widened to a double, so 0.1f0 is not 0.1
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_single(ld, Float32(1.5), v)
    @test LK.PL_get_float(ld, v) === 1.5
    w = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_single(ld, 0.1f0, w)
    @test LK.PL_get_float(ld, w) === Float64(0.1f0)
    @test LK.PL_get_float(ld, w) != 0.1

    # PL_cvt_o_atom = PL_unify_atom
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_atom(ld, _rs("q"), v)
    a = LK.PL_get_atom(ld, v)
    @test a !== nothing && lk_name(a) == :q
    @test LK.PL_cvt_o_atom(ld, _rs("q"), v)
    @test !LK.PL_cvt_o_atom(ld, _rs("r"), v)
    @test LK.PL_cvt_o_atom(ld, _rs("a"), t + 2)
    @test !LK.PL_cvt_o_atom(ld, _rs("b"), t + 2)
end

@testset "PL_same_compound: the very same compound, not an equal one" begin
    ld, t = _q5_engine(_Q5_VALS)
    copy = LK.PL_copy_term_ref(ld, t + 5)
    @test LK.PL_same_compound(ld, t + 5, t + 5)
    @test LK.PL_same_compound(ld, t + 5, copy)            # a second reference to the one compound
    @test LK.PL_same_compound(ld, copy, t + 5)
    # value 12 prints as f(x) too: a compound of its own, equal and not the same (`w1 == w2` is the word)
    @test !LK.PL_same_compound(ld, t + 5, t + 12)
    @test !LK.PL_same_compound(ld, t + 12, t + 5)
    # `isTerm(w1)`: an atom, an integer, a float and an unbound variable are never "the same compound"
    for i in (0, 2, 4, 6)
        @test !LK.PL_same_compound(ld, t + i, t + i)
    end
    @test !LK.PL_same_compound(ld, t + 5, t + 2)
    @test !LK.PL_same_compound(ld, t + 2, t + 5)
end
