# ORIGINAL: AR1-D's gate — the arithmetic restraints max_rational_size and max_rational_size_action (pl-arith.c check_mpq 861-885, get_arith_flag 5076-5091, set_arith_flag 5183-5194; pl-error.c ERR_AR_TRIPWIRE 248-262; pl-fli.c PL_unify_uint64), pin 18168e62
# test/core_lang/test_arith_restraint_swipl.jl — a program of rows `tN(R)` consulted by the kernel, each row running one arithmetic goal under a
# limit and answering what it gave: `ok(Value)` or `tripwire(Which, Number, Msg)`.
# THE EXPECTED VALUES ARE FROM THE C CODE, NOT FROM A swipl RUN (no .out): `check_mpq` compares (limbs(num) + limbs(den)) * 8 with the limit, the
# action `float` makes the result a float, `error` raises error(resource_error(tripwire(max_rational_size, Number)), context(_, 'requires more
# than max_rational_size bytes')). The context's first argument (the predicate) is NOT checked: it is not verified against swipl.
# OWED to the dispatcher: the oracle probe of the pin's swipl for the rows t_e1, t_e3, t_e4 (the whole error term, its context included).
# UNTESTED on the kernel: written without a Julia process, the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RST = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_rs_sym(x) = lk_sym(_RST, Symbol(x))

_rs_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _rs_enc(t::_RST)::String
    k = kind(t)
    if k === SYM
        return is_nil(t) ? "nil" : "a" * _rs_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f" * LK.format_float(Float64(v), 3, 'e')
        return "?$(typeof(v))"
    elseif k === VAR
        return "V"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _rs_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_rs_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

# the expected lines, as the encoder writes them
_rs_a(s) = "a" * _rs_codes(s)
_rs_c(name, args...) = "c" * _rs_codes(name) * "/$(length(args))(" * join(args, ",") * ")"
_rs_f(x::Float64) = "f" * LK.format_float(x, 3, 'e')
_rs_ok(v::String) = _rs_c("ok", v)
const _RS_MSG = "requires more than max_rational_size bytes"
_rs_tw(n::String) = _rs_c("tripwire", _rs_a("max_rational_size"), n, _rs_a(_RS_MSG))

# `lim(Size, Action, X, Goal, R)`: the flags set, Goal run under catch, the flags back to their boot state, THEN the answer is built
# (building it must not meet the limit). The pre-computed `Y` is 1r3 (`1 rdiv 3` made with no limit). A tripwire is caught with its whole
# formal and the context's message; the context's predicate is not looked at.
const _RS_PROGRAM = raw"""
lim(S, A, X, G, R) :-
    set_prolog_flag(max_rational_size, S), set_prolog_flag(max_rational_size_action, A),
    catch(( call(G) -> R0 = ok(X) ; R0 = failed ),
          error(resource_error(tripwire(W, N)), context(_, M)), R0 = tripwire(W, N, M)),
    set_prolog_flag(max_rational_size, infinite), set_prolog_flag(max_rational_size_action, error),
    R = R0.
y(Y) :- Y is 1 rdiv 3.

t_f1(R) :- set_prolog_flag(max_rational_size, 100), current_prolog_flag(max_rational_size, X),
    set_prolog_flag(max_rational_size, infinite), R = X.
t_f2(R) :- set_prolog_flag(max_rational_size_action, float), current_prolog_flag(max_rational_size_action, X),
    set_prolog_flag(max_rational_size_action, error), R = X.
t_f3(R) :- set_prolog_flag(max_rational_size, 100), set_prolog_flag(max_rational_size, infinite),
    ( current_prolog_flag(max_rational_size, _) -> R = answers ; R = none ).
t_f4(R) :- current_prolog_flag(max_rational_size_action, R).
t_f5(R) :- set_prolog_flag(max_rational_size, 0), current_prolog_flag(max_rational_size, X),
    set_prolog_flag(max_rational_size, infinite), R = X.

t_e0(R) :- lim(infinite, error, X, X is 1 rdiv 3, R).
t_e1(R) :- lim(8, error, X, X is 1 rdiv 3, R).
t_e2(R) :- lim(16, error, X, X is 1 rdiv 3, R).
t_e3(R) :- lim(15, error, X, X is 1 rdiv 3, R).
t_e4(R) :- lim(16, error, X, X is 18446744073709551616 rdiv 3, R).
t_e5(R) :- lim(24, error, X, X is 18446744073709551616 rdiv 3, R).
t_e6(R) :- lim(0, error, X, X is 4 rdiv 2, R).
t_e7(R) :- lim(8, float, X, X is 1 rdiv 3, R).
t_e8(R) :- y(Y), lim(8, float, X, X is Y + Y, R).
t_e9(R) :- y(Y), lim(8, float, X, X is -Y, R).
t_e10(R) :- y(Y), lim(8, error, X, X is -Y, R).
t_e11(R) :- y(Y), lim(8, float, X, X is Y - 1, R).
t_e12(R) :- y(Y), lim(8, float, X, X is Y * Y, R).
t_e13(R) :- y(Y), lim(8, float, X, X is Y / Y, R).
t_e14(R) :- y(Y), lim(8, float, X, X is Y ^ 2, R).
t_e15(R) :- lim(8, float, X, X is rationalize(0.25), R).
t_e16(R) :- y(Y), lim(8, float, X, X is copysign(Y, -1), R).
t_e17(R) :- y(Y), lim(8, float, X, X is Y rdiv 3, R).
t_e18(R) :- y(Y), lim(16, error, X, X is Y rdiv 3, R).
"""

# the rows' names, in the order of the program
_rs_names() = unique([String(m[1]) for m in eachmatch(r"^(t_\w+)\(R\) :-"m, _RS_PROGRAM)])

# the answer of the row `name`/1 (each row is deterministic): `enc` of R
function _rs_row(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_rs_sym(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return String["$name undefined"]
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_RST, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        n = 0
        while (n += 1) <= 5
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(sols, _rs_enc(lk_answers(ld, (a:a)...)[1]))
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return sols
end

const _RS_TWO_THIRDS = 2 / 3
const _RS_THIRD = 1 / 3
const _RS_EXPECTED = Dict{String, Vector{String}}(
    # the flags (get_arith_flag: PL_unify_uint64 for a size, the atom for the action)
    "t_f1" => ["i100"], "t_f2" => [_rs_a("float")], "t_f3" => [_rs_a("none")],
    "t_f4" => [_rs_a("error")], "t_f5" => ["i0"],
    # unlimited: nothing is checked
    "t_e0" => [_rs_ok("q1r3")],
    # 1r3 is two limbs (16 bytes): 8 and 15 raise, 16 passes (the comparison is `>`)
    "t_e1" => [_rs_tw("q1r3")], "t_e2" => [_rs_ok("q1r3")], "t_e3" => [_rs_tw("q1r3")],
    # 2^64 is two limbs: 3 limbs = 24 bytes
    "t_e4" => [_rs_tw("q18446744073709551616r3")], "t_e5" => [_rs_ok("q18446744073709551616r3")],
    # an integer result (the divisible branch of ar_rdiv_mpz) is no rational: nothing is checked
    "t_e6" => [_rs_ok("i2")],
    # the action float: the result is the float
    "t_e7" => [_rs_ok(_rs_f(_RS_THIRD))],
    "t_e8" => [_rs_ok(_rs_f(_RS_TWO_THIRDS))],                     # pl_ar_add
    "t_e9" => [_rs_ok(_rs_f(-_RS_THIRD))],                         # ar_u_minus
    "t_e10" => [_rs_tw("q-1r3")],                                  # ar_u_minus, action error: the Number is the result, negative
    "t_e11" => [_rs_ok(_rs_f(-_RS_TWO_THIRDS))],                   # ar_minus
    "t_e12" => [_rs_ok(_rs_f(1 / 9))],                             # ar_mul
    "t_e13" => [_rs_ok(_rs_f(1.0))],                               # ar_divide, V_MPQ: 1r1 is two limbs
    "t_e14" => [_rs_ok(_rs_f(1 / 9))],                             # the rational power
    "t_e15" => [_rs_ok(_rs_f(0.25))],                              # ar_rationalize
    "t_e16" => [_rs_ok(_rs_f(-_RS_THIRD))],                        # ar_copysign -> ar_u_minus
    "t_e17" => [_rs_ok(_rs_f(1 / 9))],                             # ar_rdiv (the rational arm): 1r3 rdiv 3
    "t_e18" => [_rs_ok("q1r9")]
)

@testset "AR1-D: max_rational_size and its action" begin
    gd = LK.PL_global_data{_RST}()
    ld = LK.PL_local_data{_RST}(gd)
    path = joinpath(mktempdir(), "restraint.pl")
    write(path, _RS_PROGRAM)
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    names = _rs_names()
    @test length(names) == length(_RS_EXPECTED)                     # every row has its expectation, and conversely
    for name in names
        @test _rs_row(gd, ld, name) == _RS_EXPECTED[name]
    end
end

@testset "AR1-D: the state, check_mpq and PL_unify_uint64 white box" begin
    gd = LK.PL_global_data{_RST}()
    ld = LK.PL_local_data{_RST}(gd)
    @test ld.arith_max_rational_size == typemax(UInt64)
    @test sym_text(ld.arith_max_rational_size_action) == "error"
    @test ld.gmp_max_integer_size == typemax(UInt64)
    # check_mpq: unlimited -> true, nothing touched
    r = LK.number()
    r.type = LK.V_MPQ
    r.mpq = big(1) // big(3)
    @test LK.check_mpq(ld, r)
    @test r.type === LK.V_MPQ
    # limited with `float`: the number becomes a float, the answer is true
    ld.arith_max_rational_size = UInt64(8)
    ld.arith_max_rational_size_action = lk_sym(_RST, :float)
    @test LK.check_mpq(ld, r)
    @test r.type === LK.V_FLOAT
    @test r.f == 1 / 3
    # limited with `error`: false, an exception is pending
    ld.arith_max_rational_size_action = lk_sym(_RST, :error)
    r2 = LK.number()
    r2.type = LK.V_MPQ
    r2.mpq = big(1) // big(3)
    @test !LK.check_mpq(ld, r2)
    @test ld.exception_term != 0
    # a limit of exactly the size passes, one below does not
    ld2 = LK.PL_local_data{_RST}(gd)
    ld2.arith_max_rational_size = UInt64(16)
    r3 = LK.number()
    r3.type = LK.V_MPQ
    r3.mpq = big(-1) // big(3)                                      # a negative numerator counts by its size
    @test LK.check_mpq(ld2, r3)
    @test r3.type === LK.V_MPQ
    ld2.arith_max_rational_size = UInt64(15)
    ld2.arith_max_rational_size_action = lk_sym(_RST, :float)
    @test LK.check_mpq(ld2, r3)
    @test r3.type === LK.V_FLOAT
    @test r3.f == -1 / 3

    # PL_unify_uint64: an int64 value, a value above INT64_MAX (a big integer), a mismatch, a non-integer
    ld3 = LK.PL_local_data{_RST}(gd)
    t = LK.PL_new_term_ref(ld3)
    @test LK.PL_unify_uint64(ld3, t, UInt64(42))
    @test lk_value(lk_answers(ld3, (t:t)...)[1]) == 42
    t2 = LK.PL_new_term_ref(ld3)
    big_ = UInt64(2)^63
    @test LK.PL_unify_uint64(ld3, t2, big_)
    @test lk_value(lk_answers(ld3, (t2:t2)...)[1]) == BigInt(big_)
    @test LK.PL_unify_uint64(ld3, t2, big_)                          # the same value again: compares equal
    @test !LK.PL_unify_uint64(ld3, t2, big_ + UInt64(1))
    t3 = LK.PL_new_term_ref(ld3)
    LK.PL_put_atom(ld3, t3, lk_sym(_RST, :foo))
    @test !LK.PL_unify_uint64(ld3, t3, big_)
end
