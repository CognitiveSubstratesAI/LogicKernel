# ORIGINAL: AR1-D's gate — the arithmetic restraints max_rational_size and max_rational_size_action (pl-arith.c check_mpq 861-885, get_arith_flag 5076-5091, set_arith_flag 5183-5194; pl-error.c ERR_AR_TRIPWIRE 248-262; pl-fli.c PL_unify_uint64), pin 18168e62
# test/core_lang/test_arith_restraint_swipl.jl — a program of rows `tN(R)` consulted by the kernel, each row running one arithmetic goal under a
# limit and answering what it gave: `ok(Value)` or `tripwire(Which, Number, Msg)`.
# THE EXPECTED VALUES ARE FROM A swipl RUN: every row (t_f*, t_e*, and the rows t_g*, t_u*, t_c*, t_o* added by AR1REM, and t_r* by AR1LEFT) was run in swipl 10.1.20
# (the pin's), the t_g/t_u/t_c/t_o rows twice with identical answers; there is no .out. `check_mpq` compares (limbs(num) + limbs(den)) * 8 with
# the limit, the action `float` makes the result a float, `error` raises error(resource_error(tripwire(max_rational_size, Number)),
# context(Pred, 'requires more than max_rational_size bytes')). The rows t_c1/t_c2 pin Pred for `X is E` called through call/1 (swipl:
# system:(is)/2); the rows t_o* pin it for A_ADD_FC under optimise (swipl: the clause's own predicate, unqualified, here a1/2).
# The other rows leave Pred unlooked-at. NOT a row: under (8, error) the reader (atom_number('1r3', X), term_to_atom/2, number_codes/2)
# succeeds with X = 1r3 and swipl leaves the tripwire pending (pl-read.c:3522 ignores the result); what a kernel does with such a
# pending exception is not pinned.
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
ny(Y) :- Y is -(1 rdiv 3).
z8(Z) :- Z is 1 rdiv 8.
z7(Z) :- Z is 2 rdiv 7.
t23(Z) :- Z is 2 rdiv 3.
h(Z) :- Z is 1 rdiv 2.
nh(Z) :- Z is -(1 rdiv 2).
limc(S, G, P) :-
    set_prolog_flag(max_rational_size, S),
    catch(call(G), error(resource_error(tripwire(_, _)), context(P0, _)), P = P0),
    set_prolog_flag(max_rational_size, infinite).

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

% AR1REM: the check_mpq sites of ar_divide, the rational powers, rationalize, ar_add_si/ar_u_minus/ar_copysign (swipl answers)
t_g1(R) :- y(Y), lim(8, error, X, X is Y / Y, R).
t_g2(R) :- y(Y), lim(8, error, X, X is Y ** -1, R).
t_g3(R) :- y(Y), lim(8, error, X, X is Y ^ -2, R).
t_g4(R) :- y(Y), lim(8, error, X, X is Y ^ 3, R).
t_g5(R) :- y(Y), lim(8, error, X, X is Y ** 1, R).
t_g6(R) :- y(Y), lim(8, float, X, X is Y ** -1, R).
t_g7(R) :- ny(N), lim(8, error, X, X is 8 ** N, R).
t_g8(R) :- y(Y), lim(8, error, X, X is 8 ^ Y, R).
t_g9(R) :- z8(Z), ny(N), lim(8, error, X, X is Z ^ N, R).
t_g10(R) :- z8(Z), y(Y), lim(8, error, X, X is Z ^ Y, R).
t_g11(R) :- z8(Z), t23(T), lim(8, error, X, X is Z ** T, R).
t_g12(R) :- nh(N), lim(8, error, X, X is 9 ^ N, R).
t_g13(R) :- h(H), t23(T), lim(8, error, X, ( A is 4 ** H, B is 27 ^ T, X = A-B ), R).
t_g14(R) :- lim(8, error, X, X is rationalize(0.5), R).
t_g15a(R) :- y(Y), z7(Z), lim(8, error, X, X is Y / Z, R).
t_g15b(R) :- y(Y), z7(Z), lim(8, error, X, X is Y * Z, R).
t_g15c(R) :- y(Y), lim(8, error, X, X is 1 + Y, R).
t_g15d(R) :- y(Y), lim(8, error, X, X is Y + 1, R).
t_g15e(R) :- y(Y), lim(8, error, X, X is Y - 1, R).
t_g15f(R) :- y(Y), lim(8, error, X, X is copysign(Y, -1), R).

% AR1REM: GUARDS. swipl raises NO tripwire for these under limit 8 (they never reach check_mpq, or the result is no rational)
t_u1(R) :- ny(N), lim(8, error, X, X is abs(N), R).
t_u2(R) :- y(Y), lim(8, error, X, X is abs(Y), R).
t_u3(R) :- y(Y), lim(8, error, X, X is sign(Y), R).
t_u4(R) :- y(Y), lim(8, error, X, X is min(Y, 1), R).
t_u5(R) :- y(Y), lim(8, error, X, X is max(Y, 0), R).
t_u6(R) :- y(Y), lim(8, error, X, X is minr(Y, 1), R).
t_u7(R) :- y(Y), lim(8, error, X, X is maxr(Y, 0), R).
t_u8(R) :- y(Y), lim(8, error, X, X is copysign(Y, 1), R).
t_u9(R) :- y(Y), lim(8, error, X, X is float(Y), R).
t_u10(R) :- y(Y), lim(8, error, X, X is integer(Y), R).
t_u11(R) :- ny(N), lim(8, error, X, X is truncate(N), R).
t_u12(R) :- y(Y), lim(8, error, X, X is floor(Y), R).
t_u13(R) :- y(Y), lim(8, error, X, X is ceiling(Y), R).
t_u14(R) :- y(Y), lim(8, error, X, X is round(Y), R).
t_u15(R) :- y(Y), lim(8, error, X, X is rational(Y), R).
t_u16(R) :- y(Y), lim(8, error, X, X is numerator(Y), R).
t_u17(R) :- y(Y), lim(8, error, X, X is denominator(Y), R).
t_u18(R) :- y(Y), lim(8, error, X, X is cmpr(Y, 1), R).
t_u19(R) :- lim(8, error, X, X is rational(0.3333333333333333), R).
t_u20(R) :- lim(8, error, X, X is rational(0.5), R).
t_u21(R) :- y(Y), lim(8, error, X, X is Y ** 0, R).
t_u22(R) :- y(Y), lim(8, error, X, X is Y ** 0.5, R).
t_u23(R) :- y(Y), lim(8, error, X, X is Y ^ 2.0, R).
t_u24(R) :- lim(8, error, X, X is 2 ** -3, R).
t_u25(R) :- lim(8, error, X, X is 2 ^ -3, R).

% AR1REM: the context predicate of the tripwire, through call/1 of `X is E`
t_c1(R) :- y(Y), limc(8, _ is Y + Y, R).
t_c2(R) :- limc(8, _ is 1 rdiv 3, R).

% AR1LEFT: the reader's `ar_rdiv_mpz` (pl-read.c str_number, the `1r3` syntax) under the action float: the number READS as a float. With
% the limit at or above the size, or unlimited, it reads as the rational; an integer quotient and a failed read are no rational.
t_r1(R) :- lim(8, float, X, atom_number('1r3', X), R).
t_r2(R) :- lim(8, float, X, term_to_atom(X, '1r3'), R).
t_r3(R) :- lim(8, float, X, number_codes(X, "1r3"), R).
t_r4(R) :- lim(8, float, X, atom_to_term('1r3', X, _), R).
t_r5(R) :- lim(8, float, X, read_term_from_atom('1r3', X, []), R).
t_r6(R) :- lim(infinite, float, X, atom_number('1r3', X), R).
t_r7(R) :- lim(16, float, X, atom_number('1r3', X), R).
t_r8(R) :- lim(8, float, X, atom_number('2r6', X), R).
t_r9(R) :- lim(8, float, X, atom_number('4r2', X), R).
t_r10(R) :- lim(8, float, X, atom_number('-1r3', X), R).
t_r11(R) :- lim(8, float, X, atom_number('1/3', X), R).
t_r12(R) :- lim(8, float, X, term_to_atom(X, '1r3+1r3'), R).
t_r13(R) :- lim(8, float, X, atom_number('1r0', X), R).
t_r14(R) :- lim(24, float, X, atom_number('18446744073709551616r3', X), R).
t_r15(R) :- lim(16, float, X, atom_number('18446744073709551616r3', X), R).
t_r16(R) :- lim(8, float, X, atom_number('3r1', X), R).
t_r17(R) :- lim(8, float, X, atom_number('0r5', X), R).
t_r18(R) :- lim(8, float, X, atom_number('12r8', X), R).
"""

# AR1REM: the same goals as A_ADD_FC under `optimise` (`X is Y + 1, V = X`: the first variable of the result is a firstvar, so the clause
# compiles to a_add_fc(2, 0, Const)); a SECOND program, consulted into its own gd/ld. Each clause of a1..a5 is `aN(Y, V) :- X is <expr>, V = X.`
# Rows t_oNe/t_oNf/t_oNi run it under (8, error), (8, float), (infinite, error). The error's context is the CLAUSE's predicate (swipl: a1/2).
const _RS_PROGRAM_O = raw"""
:- set_prolog_flag(optimise, true).
lim(S, A, X, G, R) :-
    set_prolog_flag(max_rational_size, S), set_prolog_flag(max_rational_size_action, A),
    catch(( call(G) -> R0 = ok(X) ; R0 = failed ),
          error(resource_error(tripwire(W, N)), context(P, M)), R0 = tripwire(W, N, P, M)),
    set_prolog_flag(max_rational_size, infinite), set_prolog_flag(max_rational_size_action, error),
    R = R0.
y(Y) :- Y is 1 rdiv 3.
a1(Y, V) :- X is Y + 1, V = X.
a2(Y, V) :- X is Y - 1, V = X.
a3(Y, V) :- X is 1 + Y, V = X.
a4(Y, V) :- X is Y + (-3), V = X.
a5(Y, V) :- X is Y - 5, V = X.

t_o1e(R) :- y(Y), lim(8, error, V, a1(Y, V), R).
t_o1f(R) :- y(Y), lim(8, float, V, a1(Y, V), R).
t_o1i(R) :- y(Y), lim(infinite, error, V, a1(Y, V), R).
t_o2e(R) :- y(Y), lim(8, error, V, a2(Y, V), R).
t_o2f(R) :- y(Y), lim(8, float, V, a2(Y, V), R).
t_o2i(R) :- y(Y), lim(infinite, error, V, a2(Y, V), R).
t_o3e(R) :- y(Y), lim(8, error, V, a3(Y, V), R).
t_o3f(R) :- y(Y), lim(8, float, V, a3(Y, V), R).
t_o3i(R) :- y(Y), lim(infinite, error, V, a3(Y, V), R).
t_o4e(R) :- y(Y), lim(8, error, V, a4(Y, V), R).
t_o4f(R) :- y(Y), lim(8, float, V, a4(Y, V), R).
t_o4i(R) :- y(Y), lim(infinite, error, V, a4(Y, V), R).
t_o5e(R) :- y(Y), lim(8, error, V, a5(Y, V), R).
t_o5f(R) :- y(Y), lim(8, float, V, a5(Y, V), R).
t_o5i(R) :- y(Y), lim(infinite, error, V, a5(Y, V), R).
"""

# the rows' names, in the order of the program
_rs_names(prog::String=_RS_PROGRAM) =
    unique([String(m[1]) for m in eachmatch(r"^(t_\w+)\(R\) :-"m, prog)])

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
    "t_e4" => [_rs_tw("q18446744073709551616r3")],
    "t_e5" => [_rs_ok("q18446744073709551616r3")],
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
    "t_e18" => [_rs_ok("q1r9")],
    # AR1REM (every value below: swipl 10.1.20; a tripwire's Number is the result: an mpq of denominator 1 is the integer, pl-gmp.c put_number)
    "t_g1" => [_rs_tw("i1")],                                      # ar_divide, V_MPQ: 1r3 / 1r3 = 1 (pin 3405)
    "t_g2" => [_rs_tw("i3")], "t_g3" => [_rs_tw("i9")],            # the rational ^ integer: 1r3 ** -1, 1r3 ^ -2 (pin 2579)
    "t_g4" => [_rs_tw("q1r27")], "t_g5" => [_rs_tw("q1r3")],       # 1r3 ^ 3, 1r3 ** 1
    "t_g6" => [_rs_ok(_rs_f(3.0))],                                # the action float: 1r3 ** -1 is the float 3.0
    "t_g7" => [_rs_tw("q1r2")],                                    # 8 ** -1r3: integer ^ rational root, exp_sign -1 (pin 2640)
    "t_g8" => [_rs_ok("i2")],                                      # 8 ^ 1r3: the root is an integer, nothing is checked
    "t_g9" => [_rs_tw("i2")], "t_g10" => [_rs_tw("q1r2")],         # 1r8 ^ -1r3, 1r8 ^ 1r3: rational ^ rational root (pin 2683)
    "t_g11" => [_rs_tw("q1r4")],                                   # 1r8 ** 2r3
    "t_g12" => [_rs_tw("q1r3")],                                   # 9 ^ -1r2 (pin 2640)
    "t_g13" => [_rs_ok(_rs_c("-", "i2", "i9"))],                   # 4 ** 1r2 = 2, 27 ^ 2r3 = 9: integers, no check
    "t_g14" => [_rs_tw("q1r2")],                                   # ar_rationalize of 0.5 (pin 3289)
    "t_g15a" => [_rs_tw("q7r6")], "t_g15b" => [_rs_tw("q2r21")],   # 1r3 / 2r7, 1r3 * 2r7
    "t_g15c" => [_rs_tw("q4r3")], "t_g15d" => [_rs_tw("q4r3")],    # 1 + 1r3, 1r3 + 1
    "t_g15e" => [_rs_tw("q-2r3")], "t_g15f" => [_rs_tw("q-1r3")],  # 1r3 - 1, copysign(1r3, -1)
    # the guards: swipl raises nothing under limit 8
    "t_u1" => [_rs_ok("q1r3")], "t_u2" => [_rs_ok("q1r3")], "t_u3" => [_rs_ok("i1")],
    "t_u4" => [_rs_ok("q1r3")], "t_u5" => [_rs_ok("q1r3")], "t_u6" => [_rs_ok("q1r3")],
    "t_u7" => [_rs_ok("q1r3")],
    "t_u8" => [_rs_ok("q1r3")], "t_u9" => [_rs_ok(_rs_f(_RS_THIRD))],
    "t_u10" => [_rs_ok("i0")], "t_u11" => [_rs_ok("i0")], "t_u12" => [_rs_ok("i0")],
    "t_u13" => [_rs_ok("i1")],
    "t_u14" => [_rs_ok("i0")], "t_u15" => [_rs_ok("q1r3")], "t_u16" => [_rs_ok("i1")],
    "t_u17" => [_rs_ok("i3")],
    "t_u18" => [_rs_ok("i-1")],
    "t_u19" => [_rs_ok("q6004799503160661r18014398509481984")],    # ar_rational has no check
    "t_u20" => [_rs_ok("q1r2")], "t_u21" => [_rs_ok("i1")],
    "t_u22" => [_rs_ok(_rs_f(0.5773502691896257))], "t_u23" => [_rs_ok(_rs_f(1 / 9))],
    "t_u24" => [_rs_ok(_rs_f(0.125))], "t_u25" => [_rs_ok(_rs_f(0.125))],
    # the context predicate of a tripwire raised by `is/2` called through call/1: system:(is)/2
    "t_c1" => [_rs_c(":", _rs_a("system"), _rs_c("/", _rs_a("is"), "i2"))],
    "t_c2" => [_rs_c(":", _rs_a("system"), _rs_c("/", _rs_a("is"), "i2"))],
    # AR1LEFT (swipl 10.1.20, two identical runs): the reader under (8, float) reads 1r3 as the float; the five readers share str_number
    "t_r1" => [_rs_ok(_rs_f(_RS_THIRD))], "t_r2" => [_rs_ok(_rs_f(_RS_THIRD))],
    "t_r3" => [_rs_ok(_rs_f(_RS_THIRD))], "t_r4" => [_rs_ok(_rs_f(_RS_THIRD))],
    "t_r5" => [_rs_ok(_rs_f(_RS_THIRD))],
    "t_r6" => [_rs_ok("q1r3")], "t_r7" => [_rs_ok("q1r3")],        # unlimited / limit 16: the rational (two limbs = 16 bytes passes)
    "t_r8" => [_rs_ok(_rs_f(_RS_THIRD))],                          # 2r6 canonicalises to 1r3 first
    "t_r9" => [_rs_ok("i2")],                                      # 4r2: the divisible branch, an integer
    "t_r10" => [_rs_ok(_rs_f(-_RS_THIRD))],
    "t_r11" => [_rs_a("failed")],                                  # 1/3 is no number syntax (atom_number fails)
    "t_r12" => [_rs_ok(_rs_c("+", _rs_f(_RS_THIRD), _rs_f(_RS_THIRD)))],
    "t_r13" => [_rs_a("failed")],                                  # the denominator 0 is a syntax error: atom_number fails
    "t_r14" => [_rs_ok("q18446744073709551616r3")],                # 3 limbs = 24 bytes passes a limit of 24
    "t_r15" => [_rs_ok(_rs_f(18446744073709551616 / 3))],         # ... and not a limit of 16
    "t_r16" => [_rs_ok("i3")], "t_r17" => [_rs_ok("i0")],
    "t_r18" => [_rs_ok(_rs_f(1.5))]                                # 12r8 = 3r2, two limbs: a float
)

# the optimise program's rows (swipl 10.1.20): the tripwire has FOUR arguments here (W, N, the context's predicate, M)
_rs_tw4(n::String, pred::String) =
    _rs_c(
        "tripwire",
        _rs_a("max_rational_size"),
        n,
        _rs_c("/", _rs_a(pred), "i2"),
        _rs_a(_RS_MSG)
    )
const _RS_EXPECTED_O = Dict{String, Vector{String}}(
    "t_o1e" => [_rs_tw4("q4r3", "a1")], "t_o1f" => [_rs_ok(_rs_f(1.3333333333333333))],
    "t_o1i" => [_rs_ok("q4r3")],
    "t_o2e" => [_rs_tw4("q-2r3", "a2")], "t_o2f" => [_rs_ok(_rs_f(-0.6666666666666666))],
    "t_o2i" => [_rs_ok("q-2r3")],
    "t_o3e" => [_rs_tw4("q4r3", "a3")], "t_o3f" => [_rs_ok(_rs_f(1.3333333333333333))],
    "t_o3i" => [_rs_ok("q4r3")],
    "t_o4e" => [_rs_tw4("q-8r3", "a4")], "t_o4f" => [_rs_ok(_rs_f(-2.6666666666666665))],
    "t_o4i" => [_rs_ok("q-8r3")],
    "t_o5e" => [_rs_tw4("q-14r3", "a5")], "t_o5f" => [_rs_ok(_rs_f(-4.666666666666667))],
    "t_o5i" => [_rs_ok("q-14r3")]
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

@testset "AR1-D: A_ADD_FC under optimise (ar_add_si) — the second program, its own gd/ld" begin
    gd = LK.PL_global_data{_RST}()
    ld = LK.PL_local_data{_RST}(gd)
    path = joinpath(mktempdir(), "restraint_opt.pl")
    write(path, _RS_PROGRAM_O)
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    names = _rs_names(_RS_PROGRAM_O)
    @test length(names) == length(_RS_EXPECTED_O)
    for name in names
        @test _rs_row(gd, ld, name) == _RS_EXPECTED_O[name]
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
