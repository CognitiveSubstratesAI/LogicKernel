# ORIGINAL: pl-prims.c `$term_id`/2, `var_number`/2 and `'$unbind_template'`/1 (the class-A rows of the frozen port queue,
# audit D-1304 (2)c) against a LIVE swipl; upstream's own tests of these run when plunit runs (R2), so this file shadows no upstream path.
# test/core_lang/test_term_id_var_number_swipl.jl — on every term type:
#   * a differential against swipl: `var_number/2` on '$VAR'(N) with N an atom, `[]`, a positive and a negative integer, a float, a
#     string, a variable, a compound, other functors and arities, a bound second argument, a dereferenced argument and the
#     result of numbervars/3; `'$unbind_template'/1` on an atom, `[]`, an integer, a string, a variable, a compound of atoms, a
#     compound of references (the foreach/2 use: `Templ =.. [v|Vars]`, bind, unbind, bind again) and `v()`; `'$term_id'/2` on a
#     compound met twice, an alias, two compounds built alike, an argument against its parent, a bound second argument, and
#     on an atom, an integer, a string and a variable (type_error(compound, _), instantiation_error).
#   * `'$term_id'/2`'s VALUE is a position (`(Word)f-gBase`): swipl's and the kernel's differ, so the rows compare what the
#     id says (equal for one compound, different for two, a non-negative integer), never the number.
#   * the kernel's side alone (also where swipl is absent: Pkg.test): the answers of swipl 10.1.20, probed 2026-12-07 (the
#     pin is 18168e62; both read these three functions the same way). The rows with a string error ball are in the differential only.
#   * on a term type with big integers: `var_number('$VAR'(2**70), N)`.
#   * UNRUN: written without a Julia run (edit-only lane); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _TV_PROG = """
st(G, R) :- ( G -> R = true ; R = false ).
vn_atom(R) :- var_number('\$VAR'(foo), R).
vn_int(R) :- var_number('\$VAR'(3), R).
vn_neg(R) :- var_number('\$VAR'(-1), R).
vn_nil(R) :- var_number('\$VAR'([]), R).
vn_float(R) :- X is 1.5, st(var_number('\$VAR'(X), _), R).
vn_string(R) :- st(var_number('\$VAR'("a"), _), R).
vn_var(R) :- st(var_number('\$VAR'(_), _), R).
vn_compound(R) :- st(var_number('\$VAR'(f(x)), _), R).
vn_other_functor(R) :- st(var_number(foo(1), _), R).
vn_arity2(R) :- st(var_number('\$VAR'(1, 2), _), R).
vn_atomic(R) :- st(var_number(foo, _), R).
vn_unbound(R) :- st(var_number(_, _), R).
vn_bound_ok(R) :- st(var_number('\$VAR'(1), 1), R).
vn_bound_no(R) :- st(var_number('\$VAR'(1), 2), R).
vn_int_atom_no(R) :- st(var_number('\$VAR'(1), '1'), R).
vn_deref(R) :- X = '\$VAR'(Y), Y = 7, var_number(X, R).
vn_numbervars(R) :- T = f(A, B), numbervars(T, 0, _), T = f(X, Y), var_number(X, R0), var_number(Y, R1), R = [R0, R1].
ub_atom(R) :- st('\$unbind_template'(foo), R).
ub_nil(R) :- st('\$unbind_template'([]), R).
ub_int(R) :- catch('\$unbind_template'(1), error(F, _), R = F).
ub_var(R) :- catch('\$unbind_template'(_), error(F, _), R = F).
ub_arg_atom(R) :- catch('\$unbind_template'(v(a)), error(F, _), R = F).
ub_string(R) :- catch('\$unbind_template'("s"), error(F, _), R = F).
ub_roundtrip(R) :-
    T = f(X, Y), term_variables(T, Vs), Templ =.. [v|Vs],
    Templ = v(1, 2), T == f(1, 2),
    '\$unbind_template'(Templ),
    ( var(X), var(Y) -> R0 = unbound ; R0 = still_bound ),
    Templ = v(a, b),
    ( T == f(a, b) -> R = [R0, rebound] ; R = [R0, not_rebound] ).
ub_zero_arity(R) :- compound_name_arguments(T, v, []), st('\$unbind_template'(T), R).
ti_same(R) :- X = f(a), '\$term_id'(X, A), '\$term_id'(X, B), st(A == B, R).
ti_alias(R) :- X = f(a), Y = X, '\$term_id'(X, A), '\$term_id'(Y, B), st(A == B, R).
ti_diff(R) :- '\$term_id'(f(a), A), '\$term_id'(f(a), B), st(A \\== B, R).
ti_integer(R) :- '\$term_id'(f(a), A), st(integer(A), R).
ti_nonneg(R) :- '\$term_id'(f(a), A), st(A >= 0, R).
ti_bound_ok(R) :- X = f(a), '\$term_id'(X, A), st('\$term_id'(X, A), R).
ti_bound_no(R) :- X = f(a), '\$term_id'(X, A), B is A + 1, st('\$term_id'(X, B), R).
ti_arg(R) :- X = f(g(a)), arg(1, X, G), '\$term_id'(G, A), '\$term_id'(X, B), st(A \\== B, R).
ti_atom(R) :- catch('\$term_id'(a, _), error(F, _), R = F).
ti_int(R) :- catch('\$term_id'(1, _), error(F, _), R = F).
ti_var(R) :- catch('\$term_id'(_, _), error(F, _), R = F).
ti_string(R) :- catch('\$term_id'("s", _), error(F, _), R = F).
ti_nonint_out(R) :- st('\$term_id'(f(a), foo), R).
"""

const _TV_GOALS = (
    "vn_atom", "vn_int", "vn_neg", "vn_nil", "vn_float", "vn_string",
    "vn_var", "vn_compound", "vn_other_functor", "vn_arity2", "vn_atomic", "vn_unbound",
    "vn_bound_ok", "vn_bound_no", "vn_int_atom_no", "vn_deref", "vn_numbervars", "ub_atom",
    "ub_nil", "ub_int", "ub_var", "ub_arg_atom", "ub_string", "ub_roundtrip",
    "ub_zero_arity", "ti_same", "ti_alias", "ti_diff", "ti_integer", "ti_nonneg",
    "ti_bound_ok", "ti_bound_no", "ti_arg", "ti_atom", "ti_int", "ti_var",
    "ti_string", "ti_nonint_out"
)

# swipl 10.1.20's answers, probed 2026-12-07 (write_canonical of the result; `exception` rows: the formal of `error(F, _)`)
const _TV_PINS = (
    ("vn_atom", "foo"),
    ("vn_int", "3"),
    ("vn_neg", "-1"),
    ("vn_nil", "[]"),
    ("vn_float", "false"),
    ("vn_string", "false"),
    ("vn_var", "false"),
    ("vn_compound", "false"),
    ("vn_other_functor", "false"),
    ("vn_arity2", "false"),
    ("vn_atomic", "false"),
    ("vn_unbound", "false"),
    ("vn_bound_ok", "true"),
    ("vn_bound_no", "false"),
    ("vn_int_atom_no", "false"),
    ("vn_deref", "7"),
    ("vn_numbervars", "[0,1]"),
    ("ub_atom", "true"),
    ("ub_nil", "true"),
    ("ub_int", "type_error(template,1)"),
    ("ub_var", "instantiation_error"),
    ("ub_arg_atom", "type_error(template,v(a))"),
    ("ub_roundtrip", "[unbound,rebound]"),
    ("ub_zero_arity", "true"),
    ("ti_same", "true"),
    ("ti_alias", "true"),
    ("ti_diff", "true"),
    ("ti_integer", "true"),
    ("ti_nonneg", "true"),
    ("ti_bound_ok", "true"),
    ("ti_bound_no", "false"),
    ("ti_arg", "true"),
    ("ti_atom", "type_error(compound,a)"),
    ("ti_int", "type_error(compound,1)"),
    ("ti_var", "instantiation_error"),
    ("ti_nonint_out", "false")
)

"A database holding `_TV_PROG` ."
function _tv_db()::_RDB
    db = _RDB()
    f = joinpath(mktempdir(), "tv.pl")
    write(f, _TV_PROG)
    st, _ = LK.load_file!(db.gd, db.ld, f)
    @assert st === :ok "test_term_id_var_number_swipl: the program did not load: $st"
    return db
end

@testset "\$term_id/2, var_number/2, '\$unbind_template'/1, as swipl" begin
    goals = _R[_rf(n, _rv(60)) for n in _TV_GOALS]
    ours = _rlines(_tv_db(), goals)
    @test count(==("end"), ours) == length(goals)
    @test !any(l -> startswith(l, "exception("), ours)
    # the kernel's side alone (also where swipl is absent: Pkg.test)
    for (g, r) in _TV_PINS
        @test "$g($r) det" in ours
    end
    if _R_SWIPL
        theirs = _rswipl(Tuple{_R, Union{Nothing, _R}}[], goals; extra=_TV_PROG)
        @test ours == theirs
        ours == theirs ||
            @info "term_id / var_number / unbind_template differential" ours theirs
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

# var_number/2 on a big integer: the term type of the file has none (the same split as test_same_term_swipl.jl)
const _TVB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _TV_BIG_PROG = """
st(G, R) :- ( G -> R = true ; R = false ).
vn_big(R) :- X is 2**70, var_number('\$VAR'(X), R).
vn_big_eq(R) :- X is 2**70, Y is 2**70, st(var_number('\$VAR'(X), Y), R).
vn_big_ne(R) :- X is 2**70, Y is 2**70 + 1, st(var_number('\$VAR'(X), Y), R).
"""

@testset "var_number/2 on a big integer, as swipl" begin
    gd = LK.PL_global_data{_TVB}()
    ld = LK.PL_local_data{_TVB}(gd)
    f = joinpath(mktempdir(), "tvb.pl")
    write(f, _TV_BIG_PROG)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    ans(g) = LK.query_answers(
        ld, mk_expr(_TVB, _TVB[lk_sym(_TVB, Symbol(g)), mk_var(_TVB, UInt64(1))])
    )
    a = ans("vn_big")
    @test length(a) == 1 && lk_value(child(a[1], 2)) == big(2)^70   # swipl: 1180591620717411303424, probed 2026-12-07
    a = ans("vn_big_eq")
    @test length(a) == 1 && sym_text(child(a[1], 2)) == "true"
    a = ans("vn_big_ne")
    @test length(a) == 1 && sym_text(child(a[1], 2)) == "false"
    if _R_SWIPL
        @test _rswipl(
            Tuple{_R, Union{Nothing, _R}}[],
            _R[_rf("vn_big", _rv(1)), _rf("vn_big_eq", _rv(1)), _rf("vn_big_ne", _rv(1))];
            extra=_TV_BIG_PROG
        ) == [
            "vn_big(1180591620717411303424) det", "end", "vn_big_eq(true) det", "end",
            "vn_big_ne(false) det", "end"
        ]
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end
