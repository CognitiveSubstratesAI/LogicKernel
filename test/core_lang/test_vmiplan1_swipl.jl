# ORIGINAL: VMIA2's gate (piece A of lk-channel evidence/VMIPLAN1/plan.md; promoted from evidence/VMIPLAN1/test_vmiplan1_swipl.jl.draft) — the
# `vmi_builtin=false` branches of pl-vmi.c at swipl-devel 18168e629eab against swipl 10.1.20: B_EQ_VV, B_EQ_VC, B_NEQ_VV, B_NEQ_VC and
# their helpers debug_eq_vv, debug_neq_vv, I_FAIL, I_TRUE, C_FASTCOND, A_ADD_FC (and B_ARG_CF's arg3_fast, whose rows are in
# test_arg_body_swipl.jl too); since VMIB1 (piece B) the type tests I_VAR, I_NONVAR, I_INTEGER .. I_CALLABLE and their helper debug_pred1. With the flag false each instruction CALLS the predicate (a frame, hence more inferences):
#   * A PROGRAM consulted by the kernel's loader and cases `t_<id>(R)` run IN ORDER in one database, on the harness of
#     test/core_lang/test_arg_body_swipl.jl: `inf_*` rows count the extra inferences with the flag false over the `true` baseline
#     (`vi_infr`), `g_*`/`o_*` pairs run one goal with the flag true and false (`vi_off`), the answer or the whole error term.
#   * Every answer line is swipl's, PINNED (swipl 10.1.20, this program and driver, 2026-12-11; VMIA2); with `swipl` on PATH the live
#     answers are compared with the pins too. Piece B's rows (VMIB1, the same swipl, two runs byte-identical, 2026-12-11) follow
#     piece A's.
#   * UNVERIFIED on the kernel: the gate decides (a mismatch is traced to its upstream cause, not re-pinned).
#   * `LD->slow_unify` (piece C) is a `@test_skip` row below.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the run loop's flag branches (src/pl-wam.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _VI = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_vis(x) = lk_sym(_VI, Symbol(x))

"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms by name, compounds `name(args)`."
function _vi_enc(t::_VI, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "[]" : sym_text(t)
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s\"" * String(v) * "\""
        v isa Integer && return "$v"
        v isa AbstractFloat && return "$v"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "[]" : sym_text(h)) * "(" *
           join([_vi_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: the driver of test_arg_body_swipl.jl (consult, then every answer of each t_<id>/1, `enc`oded)
const _VI_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write('[]').
enc(T, S, S) :- atom(T), !, write(T).
enc(T, S, S) :- string(T), !, write('s"'), write(T), write('"').
enc(T, S, S) :- integer(T), !, format("~w", [T]).
enc(T, S, S) :- float(T), !, format("~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    write(N), format("(", []), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function _vi_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _VI_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the program (evidence/VMIPLAN1/probe_vmi_builtin.pl's clauses): one clause per instruction; the `to_*` clauses are compiled with
# optimise=true (A_ADD_FC and B_ARG_CF are emitted only then). `vi_infr/2` counts the extra inferences of a goal with the flag false
# over the same count for `true`; `vi_off/1` runs a goal with the flag false; `vi_out/2` names the answer or the whole error term.
const _VI_PROGRAM = raw"""
t_eq_vv(X, Y) :- X == Y.
t_eq_vc(X) :- X == a.
t_neq_vv(X, Y) :- X \== Y.
t_neq_vc(X) :- X \== a.
t_var(X) :- var(X).
t_nonvar(X) :- nonvar(X).
t_true :- true.
t_fail :- ( fail ; true ).
t_cond(X) :- ( X == a -> true ; true ).
t_unify(X, Y) :- X = Y.
t_cut(X) :- ( X = 1, ! ; true ).
t_user :- t_true.
t_arith_err(X) :- _ is X + 1.
t_cmp_err(X) :- X < 1.
t_eq_cyc :- X = f(X), Y = f(Y), X == Y.
t_eqf(X) :- ( X == a -> R = yes ; R = no ), R == yes.
t_neqf(X, Y) :- X \== Y, !.
t_neqf(_, _) :- fail.
t_cutcall(X) :- t_eq_vv(X, a), !.
t_cutcall(_).
t_int(X) :- integer(X).
t_rational(X) :- rational(X).
t_float(X) :- float(X).
t_number(X) :- number(X).
t_atomic(X) :- atomic(X).
t_atom(X) :- atom(X).
t_string(X) :- string(X).
t_compound(X) :- compound(X).
t_callable(X) :- callable(X).
t_tcond(X, R) :- ( integer(X) -> R = i ; R = n ).
t_vcond(X, R) :- ( var(X) -> R = v ; R = n ).
t_fv(R) :- var(X), R = X.
t_attv(R) :- put_attr(X, vi, 1), ( var(X) -> R = yes ; R = no ).
vi_vals([_, a, 1, 2.5, "s", f(x), [], 144115188075855872, g(_)]).
:- set_prolog_flag(optimise, true).
to_isadd(X, Y) :- Z is X + 1, Y = Z.
to_isadd2(X, Y) :- Z is X + 2, Z > 0, Y = Z.
to_cmp(X, Y) :- X < Y.
to_arg(T, A) :- arg(1, T, X), A = X.
to_arg2(T, A) :- arg(2, T, X), arg(1, T, _), A = X.
to_addv(X, Y) :- Z is X + 1, Y = Z.
to_addf(X, Y) :- Z is X + 3, Y = Z.
:- set_prolog_flag(optimise, false).
vi_inf(G, D) :- statistics(inferences, I0), ( call(G) -> true ; true ), statistics(inferences, I1), D is I1-I0.
vi_infd(G, R) :-
    vi_inf(G, D1), set_prolog_flag(vmi_builtin, false), vi_inf(G, D2),
    set_prolog_flag(vmi_builtin, true), R is D2-D1.
vi_infr(G, R) :- vi_infd(true, B), vi_infd(G, D), R is D-B.
vi_off(G) :-
    set_prolog_flag(vmi_builtin, false),
    (   catch(G, E, (set_prolog_flag(vmi_builtin, true), throw(E)))
    ->  set_prolog_flag(vmi_builtin, true)
    ;   set_prolog_flag(vmi_builtin, true), fail
    ).
vi_out(G, R) :- catch(( call(G) -> R = true ; R = false ), E, R = ex(E)).
"""

# (id, goal), run IN ORDER. inf_vbNN: the draft's _VB rows of piece A (the count over the `true` baseline);
# g_vrNN / o_vrNN: the draft's _VR rows with the flag true / false; g_x* / o_x*: answers the flag-off calls must keep
# (the result of the called ==/2, \==/2, is/2, a cut after a called predicate). Piece B (VMIB1): inf_vb05-vb15 (each type test
# succeeding), inf_vf* (failing), inf_vt* (a type test as a fast condition: C_IFTHENELSE with the flag false); g_t*/o_t* each
# type test over `vi_vals/1`; g_x*/o_x* a type test as a condition, on a first variable, on an attributed variable; g_d*/o_d* depth.
const _VI_CASES = [
    ("inf_vb01", raw"vi_infr(t_eq_vv(a, a), R)"),
    ("inf_vb02", raw"vi_infr(t_eq_vc(a), R)"),
    ("inf_vb03", raw"vi_infr(t_neq_vv(a, b), R)"),
    ("inf_vb04", raw"vi_infr(t_neq_vc(b), R)"),
    ("inf_vb16", raw"vi_infr(t_true, R)"),
    ("inf_vb17", raw"vi_infr(t_fail, R)"),
    ("inf_vb18", raw"vi_infr(t_cond(a), R)"),
    ("inf_vb19", raw"vi_infr(t_cond(b), R)"),
    ("inf_vb20", raw"vi_infr(t_unify(a, a), R)"),
    ("inf_vb21", raw"vi_infr(t_cut(1), R)"),
    ("inf_vb22", raw"vi_infr(t_user, R)"),
    ("inf_vb23", raw"vi_infr(to_isadd(1, _), R)"),
    ("inf_vb24", raw"vi_infr(to_isadd2(1, _), R)"),
    ("inf_vb25", raw"vi_infr(to_cmp(1, 2), R)"),
    ("inf_vb26", raw"vi_infr(to_arg(f(1), _), R)"),
    ("inf_vb27", raw"vi_infr(to_arg2(f(1, 2), _), R)"),
    ("g_vr01", raw"vi_out(t_arith_err(a), R)"),
    ("o_vr01", raw"vi_off(vi_out(t_arith_err(a), R))"),
    ("g_vr02", raw"vi_out(t_cmp_err(a), R)"),
    ("o_vr02", raw"vi_off(vi_out(t_cmp_err(a), R))"),
    ("g_vr03", raw"vi_out(t_eq_cyc, R)"),
    ("o_vr03", raw"vi_off(vi_out(t_eq_cyc, R))"),
    ("g_vr04", raw"vi_out(t_nonvar(_), R)"),
    ("o_vr04", raw"vi_off(vi_out(t_nonvar(_), R))"),
    ("g_vr05", raw"vi_out(t_var(a), R)"),
    ("o_vr05", raw"vi_off(vi_out(t_var(a), R))"),
    ("g_vr06", raw"vi_out(t_neq_vv(a, a), R)"),
    ("o_vr06", raw"vi_off(vi_out(t_neq_vv(a, a), R))"),
    ("g_vr07", raw"vi_out(t_eq_vc(b), R)"),
    ("o_vr07", raw"vi_off(vi_out(t_eq_vc(b), R))"),
    ("g_vr08", raw"vi_out(to_isadd(a, _), R)"),
    ("o_vr08", raw"vi_off(vi_out(to_isadd(a, _), R))"),
    ("g_vr09", raw"vi_out(to_arg(a, _), R)"),
    ("o_vr09", raw"vi_off(vi_out(to_arg(a, _), R))"),
    ("g_vr10", raw"vi_out(t_unify(a, b), R)"),
    ("o_vr10", raw"vi_off(vi_out(t_unify(a, b), R))"),
    (
        "g_xeqvv",
        raw"findall(X-Y, (member(X-Y, [a-a, a-b, f(Z)-f(Z), f(_)-f(_)]), t_eq_vv(X, Y)), R)"
    ),
    (
        "o_xeqvv",
        raw"vi_off(findall(X-Y, (member(X-Y, [a-a, a-b, f(Z)-f(Z), f(_)-f(_)]), t_eq_vv(X, Y)), R))"
    ),
    ("g_xeqvc", raw"findall(X, (member(X, [a, b, f(a), _]), t_eq_vc(X)), R)"),
    ("o_xeqvc", raw"vi_off(findall(X, (member(X, [a, b, f(a), _]), t_eq_vc(X)), R))"),
    (
        "g_xneqvv",
        raw"findall(X-Y, (member(X-Y, [a-a, a-b, f(Z)-f(Z), f(_)-f(_)]), t_neq_vv(X, Y)), R)"
    ),
    (
        "o_xneqvv",
        raw"vi_off(findall(X-Y, (member(X-Y, [a-a, a-b, f(Z)-f(Z), f(_)-f(_)]), t_neq_vv(X, Y)), R))"
    ),
    ("g_xneqvc", raw"findall(X, (member(X, [a, b, f(a), _]), t_neq_vc(X)), R)"),
    ("o_xneqvc", raw"vi_off(findall(X, (member(X, [a, b, f(a), _]), t_neq_vc(X)), R))"),
    ("g_xcond", raw"findall(X-W, (member(X, [a, b]), t_cond(X), W = x), R)"),
    ("o_xcond", raw"vi_off(findall(X-W, (member(X, [a, b]), t_cond(X), W = x), R))"),
    ("g_xeqf", raw"findall(X, (member(X, [a, b]), t_eqf(X)), R)"),
    ("o_xeqf", raw"vi_off(findall(X, (member(X, [a, b]), t_eqf(X)), R))"),
    ("g_xneqf", raw"findall(X, (member(X, [a, b]), t_neqf(X, a)), R)"),
    ("o_xneqf", raw"vi_off(findall(X, (member(X, [a, b]), t_neqf(X, a)), R))"),
    ("g_xfail", raw"findall(x, t_fail, R)"),
    ("o_xfail", raw"vi_off(findall(x, t_fail, R))"),
    ("g_xcut", raw"findall(X, (member(X, [a, b]), t_cutcall(X)), R)"),
    ("o_xcut", raw"vi_off(findall(X, (member(X, [a, b]), t_cutcall(X)), R))"),
    (
        "g_xadd",
        raw"findall(Y, (member(X, [1, -5, 2.5, 144115188075855871]), to_addv(X, Y)), R)"
    ),
    (
        "o_xadd",
        raw"vi_off(findall(Y, (member(X, [1, -5, 2.5, 144115188075855871]), to_addv(X, Y)), R))"
    ),
    ("g_xaddf", raw"findall(Y, (to_addf(4, Y) ; to_addf(-3, Y)), R)"),
    ("o_xaddf", raw"vi_off(findall(Y, (to_addf(4, Y) ; to_addf(-3, Y)), R))"),
    ("g_xaddb", raw"findall(Y, (X = 2, to_addv(X, Y), Y == 3), R)"),
    ("o_xaddb", raw"vi_off(findall(Y, (X = 2, to_addv(X, Y), Y == 3), R))"),
    ("g_deqvv10", raw"call_with_depth_limit(t_eq_vv(a, a), 10, R)"),
    ("o_deqvv10", raw"vi_off(call_with_depth_limit(t_eq_vv(a, a), 10, R))"),
    ("g_deqvv1", raw"call_with_depth_limit(t_eq_vv(a, a), 1, R)"),
    ("o_deqvv1", raw"vi_off(call_with_depth_limit(t_eq_vv(a, a), 1, R))"),
    ("g_dneqvc10", raw"call_with_depth_limit(t_neq_vc(b), 10, R)"),
    ("o_dneqvc10", raw"vi_off(call_with_depth_limit(t_neq_vc(b), 10, R))"),
    ("g_dneqvc1", raw"call_with_depth_limit(t_neq_vc(b), 1, R)"),
    ("o_dneqvc1", raw"vi_off(call_with_depth_limit(t_neq_vc(b), 1, R))"),
    ("g_dfail10", raw"call_with_depth_limit(t_fail, 10, R)"),
    ("o_dfail10", raw"vi_off(call_with_depth_limit(t_fail, 10, R))"),
    ("g_dfail1", raw"call_with_depth_limit(t_fail, 1, R)"),
    ("o_dfail1", raw"vi_off(call_with_depth_limit(t_fail, 1, R))"),
    ("g_dtrue10", raw"call_with_depth_limit(t_cond(b), 10, R)"),
    ("o_dtrue10", raw"vi_off(call_with_depth_limit(t_cond(b), 10, R))"),
    ("g_dtrue1", raw"call_with_depth_limit(t_cond(b), 1, R)"),
    ("o_dtrue1", raw"vi_off(call_with_depth_limit(t_cond(b), 1, R))"),
    ("g_dadd10", raw"call_with_depth_limit(to_isadd(1, _), 10, R)"),
    ("o_dadd10", raw"vi_off(call_with_depth_limit(to_isadd(1, _), 10, R))"),
    ("g_dadd1", raw"call_with_depth_limit(to_isadd(1, _), 1, R)"),
    ("o_dadd1", raw"vi_off(call_with_depth_limit(to_isadd(1, _), 1, R))"),
    ("inf_vb05", raw"vi_infr(t_var(_), R)"),
    ("inf_vb06", raw"vi_infr(t_nonvar(a), R)"),
    ("inf_vb07", raw"vi_infr(t_int(1), R)"),
    ("inf_vb08", raw"vi_infr(t_rational(1), R)"),
    ("inf_vb09", raw"vi_infr(t_float(1.5), R)"),
    ("inf_vb10", raw"vi_infr(t_number(1), R)"),
    ("inf_vb11", raw"vi_infr(t_atomic(a), R)"),
    ("inf_vb12", raw"vi_infr(t_atom(a), R)"),
    ("inf_vb13", raw"vi_infr(t_string(\"s\"), R)"),
    ("inf_vb14", raw"vi_infr(t_compound(f(x)), R)"),
    ("inf_vb15", raw"vi_infr(t_callable(a), R)"),
    ("inf_vf05", raw"vi_infr(t_var(a), R)"),
    ("inf_vf06", raw"vi_infr(t_nonvar(_), R)"),
    ("inf_vf07", raw"vi_infr(t_int(a), R)"),
    ("inf_vf14", raw"vi_infr(t_compound(a), R)"),
    ("inf_vt01", raw"vi_infr(t_tcond(1, _), R)"),
    ("inf_vt02", raw"vi_infr(t_tcond(a, _), R)"),
    ("inf_vt03", raw"vi_infr(t_vcond(_, _), R)"),
    ("inf_vt04", raw"vi_infr(t_vcond(a, _), R)"),
    ("g_tvar", raw"findall(X, (vi_vals(L), member(X, L), t_var(X)), R)"),
    ("o_tvar", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_var(X)), R))"),
    ("g_tnonvar", raw"findall(X, (vi_vals(L), member(X, L), t_nonvar(X)), R)"),
    ("o_tnonvar", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_nonvar(X)), R))"),
    ("g_tint", raw"findall(X, (vi_vals(L), member(X, L), t_int(X)), R)"),
    ("o_tint", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_int(X)), R))"),
    ("g_trational", raw"findall(X, (vi_vals(L), member(X, L), t_rational(X)), R)"),
    ("o_trational", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_rational(X)), R))"),
    ("g_tfloat", raw"findall(X, (vi_vals(L), member(X, L), t_float(X)), R)"),
    ("o_tfloat", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_float(X)), R))"),
    ("g_tnumber", raw"findall(X, (vi_vals(L), member(X, L), t_number(X)), R)"),
    ("o_tnumber", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_number(X)), R))"),
    ("g_tatomic", raw"findall(X, (vi_vals(L), member(X, L), t_atomic(X)), R)"),
    ("o_tatomic", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_atomic(X)), R))"),
    ("g_tatom", raw"findall(X, (vi_vals(L), member(X, L), t_atom(X)), R)"),
    ("o_tatom", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_atom(X)), R))"),
    ("g_tstring", raw"findall(X, (vi_vals(L), member(X, L), t_string(X)), R)"),
    ("o_tstring", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_string(X)), R))"),
    ("g_tcompound", raw"findall(X, (vi_vals(L), member(X, L), t_compound(X)), R)"),
    ("o_tcompound", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_compound(X)), R))"),
    ("g_tcallable", raw"findall(X, (vi_vals(L), member(X, L), t_callable(X)), R)"),
    ("o_tcallable", raw"vi_off(findall(X, (vi_vals(L), member(X, L), t_callable(X)), R))"),
    ("g_xtcond", raw"findall(X-W, (member(X, [1, a, _]), t_tcond(X, W)), R)"),
    ("o_xtcond", raw"vi_off(findall(X-W, (member(X, [1, a, _]), t_tcond(X, W)), R))"),
    ("g_xvcond", raw"findall(W, (member(X, [_, a]), t_vcond(X, W)), R)"),
    ("o_xvcond", raw"vi_off(findall(W, (member(X, [_, a]), t_vcond(X, W)), R))"),
    ("g_xfv", raw"t_fv(R)"),
    ("o_xfv", raw"vi_off(t_fv(R))"),
    ("g_xattv", raw"t_attv(R)"),
    ("o_xattv", raw"vi_off(t_attv(R))"),
    ("g_dint10", raw"call_with_depth_limit(t_int(1), 10, R)"),
    ("o_dint10", raw"vi_off(call_with_depth_limit(t_int(1), 10, R))"),
    ("g_dint1", raw"call_with_depth_limit(t_int(1), 1, R)"),
    ("o_dint1", raw"vi_off(call_with_depth_limit(t_int(1), 1, R))"),
    ("g_dvar10", raw"call_with_depth_limit(t_var(_), 10, R)"),
    ("o_dvar10", raw"vi_off(call_with_depth_limit(t_var(_), 10, R))"),
    ("g_dvar1", raw"call_with_depth_limit(t_var(_), 1, R)"),
    ("o_dvar1", raw"vi_off(call_with_depth_limit(t_var(_), 1, R))"),
    ("g_dcall1", raw"call_with_depth_limit(t_callable(a), 1, R)"),
    ("o_dcall1", raw"vi_off(call_with_depth_limit(t_callable(a), 1, R))"),
    ("flag_on", raw"current_prolog_flag(vmi_builtin, R)")
]

# swipl 10.1.20's answers to the program and cases above (the driver's lines; generated 2026-12-11, VMIA2)
const _VI_PINNED = [
    raw"ok",
    raw"t_inf_vb01 t_inf_vb01(1)",
    raw"t_inf_vb02 t_inf_vb02(1)",
    raw"t_inf_vb03 t_inf_vb03(1)",
    raw"t_inf_vb04 t_inf_vb04(1)",
    raw"t_inf_vb16 t_inf_vb16(0)",
    raw"t_inf_vb17 t_inf_vb17(3)",
    raw"t_inf_vb18 t_inf_vb18(2)",
    raw"t_inf_vb19 t_inf_vb19(3)",
    raw"t_inf_vb20 t_inf_vb20(0)",
    raw"t_inf_vb21 t_inf_vb21(0)",
    raw"t_inf_vb22 t_inf_vb22(0)",
    raw"t_inf_vb23 t_inf_vb23(1)",
    raw"t_inf_vb24 t_inf_vb24(1)",
    raw"t_inf_vb25 t_inf_vb25(0)",
    raw"t_inf_vb26 t_inf_vb26(1)",
    raw"t_inf_vb27 t_inf_vb27(1)",
    raw"t_g_vr01 t_g_vr01(ex(error(type_error(evaluable,/(a,0)),context(:(system,/(is,2)),V0))))",
    raw"t_o_vr01 t_o_vr01(ex(error(type_error(evaluable,/(a,0)),context(:(system,/(is,2)),V0))))",
    raw"t_g_vr02 t_g_vr02(ex(error(type_error(evaluable,/(a,0)),context(:(system,/(<,2)),V0))))",
    raw"t_o_vr02 t_o_vr02(ex(error(type_error(evaluable,/(a,0)),context(:(system,/(<,2)),V0))))",
    raw"t_g_vr03 t_g_vr03(true)",
    raw"t_o_vr03 t_o_vr03(true)",
    raw"t_g_vr04 t_g_vr04(false)",
    raw"t_o_vr04 t_o_vr04(false)",
    raw"t_g_vr05 t_g_vr05(false)",
    raw"t_o_vr05 t_o_vr05(false)",
    raw"t_g_vr06 t_g_vr06(false)",
    raw"t_o_vr06 t_o_vr06(false)",
    raw"t_g_vr07 t_g_vr07(false)",
    raw"t_o_vr07 t_o_vr07(false)",
    raw"t_g_vr08 t_g_vr08(ex(error(type_error(evaluable,/(a,0)),context(/(to_isadd,2),V0))))",
    raw"t_o_vr08 t_o_vr08(ex(error(type_error(evaluable,/(a,0)),context(:(system,/(is,2)),V0))))",
    raw"t_g_vr09 t_g_vr09(ex(error(type_error(compound,a),context(/(arg,3),V0))))",
    raw"t_o_vr09 t_o_vr09(ex(error(type_error(compound,a),context(/(arg,3),V0))))",
    raw"t_g_vr10 t_g_vr10(false)",
    raw"t_o_vr10 t_o_vr10(false)",
    raw"t_g_xeqvv t_g_xeqvv([|](-(a,a),[|](-(f(V0),f(V0)),[])))",
    raw"t_o_xeqvv t_o_xeqvv([|](-(a,a),[|](-(f(V0),f(V0)),[])))",
    raw"t_g_xeqvc t_g_xeqvc([|](a,[]))",
    raw"t_o_xeqvc t_o_xeqvc([|](a,[]))",
    raw"t_g_xneqvv t_g_xneqvv([|](-(a,b),[|](-(f(V0),f(V1)),[])))",
    raw"t_o_xneqvv t_o_xneqvv([|](-(a,b),[|](-(f(V0),f(V1)),[])))",
    raw"t_g_xneqvc t_g_xneqvc([|](b,[|](f(a),[|](V0,[]))))",
    raw"t_o_xneqvc t_o_xneqvc([|](b,[|](f(a),[|](V0,[]))))",
    raw"t_g_xcond t_g_xcond([|](-(a,x),[|](-(b,x),[])))",
    raw"t_o_xcond t_o_xcond([|](-(a,x),[|](-(b,x),[])))",
    raw"t_g_xeqf t_g_xeqf([|](a,[]))",
    raw"t_o_xeqf t_o_xeqf([|](a,[]))",
    raw"t_g_xneqf t_g_xneqf([|](b,[]))",
    raw"t_o_xneqf t_o_xneqf([|](b,[]))",
    raw"t_g_xfail t_g_xfail([|](x,[]))",
    raw"t_o_xfail t_o_xfail([|](x,[]))",
    raw"t_g_xcut t_g_xcut([|](a,[|](b,[])))",
    raw"t_o_xcut t_o_xcut([|](a,[|](b,[])))",
    raw"t_g_xadd t_g_xadd([|](2,[|](-4,[|](3.5,[|](144115188075855872,[])))))",
    raw"t_o_xadd t_o_xadd([|](2,[|](-4,[|](3.5,[|](144115188075855872,[])))))",
    raw"t_g_xaddf t_g_xaddf([|](7,[|](0,[])))",
    raw"t_o_xaddf t_o_xaddf([|](7,[|](0,[])))",
    raw"t_g_xaddb t_g_xaddb([|](3,[]))",
    raw"t_o_xaddb t_o_xaddb([|](3,[]))",
    raw"t_g_deqvv10 t_g_deqvv10(1)",
    raw"t_o_deqvv10 t_o_deqvv10(2)",
    raw"t_g_deqvv1 t_g_deqvv1(1)",
    raw"t_o_deqvv1 t_o_deqvv1(depth_limit_exceeded)",
    raw"t_g_dneqvc10 t_g_dneqvc10(1)",
    raw"t_o_dneqvc10 t_o_dneqvc10(2)",
    raw"t_g_dneqvc1 t_g_dneqvc1(1)",
    raw"t_o_dneqvc1 t_o_dneqvc1(depth_limit_exceeded)",
    raw"t_g_dfail10 t_g_dfail10(1)",
    raw"t_o_dfail10 t_o_dfail10(2)",
    raw"t_g_dfail1 t_g_dfail1(1)",
    raw"t_o_dfail1 t_o_dfail1(depth_limit_exceeded)",
    raw"t_g_dtrue10 t_g_dtrue10(1)",
    raw"t_o_dtrue10 t_o_dtrue10(2)",
    raw"t_g_dtrue1 t_g_dtrue1(1)",
    raw"t_o_dtrue1 t_o_dtrue1(depth_limit_exceeded)",
    raw"t_g_dadd10 t_g_dadd10(1)",
    raw"t_o_dadd10 t_o_dadd10(2)",
    raw"t_g_dadd1 t_g_dadd1(1)",
    raw"t_o_dadd1 t_o_dadd1(depth_limit_exceeded)",
    raw"t_inf_vb05 t_inf_vb05(1)",
    raw"t_inf_vb06 t_inf_vb06(1)",
    raw"t_inf_vb07 t_inf_vb07(1)",
    raw"t_inf_vb08 t_inf_vb08(1)",
    raw"t_inf_vb09 t_inf_vb09(1)",
    raw"t_inf_vb10 t_inf_vb10(1)",
    raw"t_inf_vb11 t_inf_vb11(1)",
    raw"t_inf_vb12 t_inf_vb12(1)",
    raw"t_inf_vb13 t_inf_vb13(1)",
    raw"t_inf_vb14 t_inf_vb14(1)",
    raw"t_inf_vb15 t_inf_vb15(1)",
    raw"t_inf_vf05 t_inf_vf05(1)",
    raw"t_inf_vf06 t_inf_vf06(1)",
    raw"t_inf_vf07 t_inf_vf07(1)",
    raw"t_inf_vf14 t_inf_vf14(1)",
    raw"t_inf_vt01 t_inf_vt01(1)",
    raw"t_inf_vt02 t_inf_vt02(2)",
    raw"t_inf_vt03 t_inf_vt03(1)",
    raw"t_inf_vt04 t_inf_vt04(2)",
    raw"t_g_tvar t_g_tvar([|](V0,[]))",
    raw"t_o_tvar t_o_tvar([|](V0,[]))",
    raw"t_g_tnonvar t_g_tnonvar([|](a,[|](1,[|](2.5,[|](s\"s\",[|](f(x),[|]([],[|](144115188075855872,[|](g(V0),[])))))))))",
    raw"t_o_tnonvar t_o_tnonvar([|](a,[|](1,[|](2.5,[|](s\"s\",[|](f(x),[|]([],[|](144115188075855872,[|](g(V0),[])))))))))",
    raw"t_g_tint t_g_tint([|](1,[|](144115188075855872,[])))",
    raw"t_o_tint t_o_tint([|](1,[|](144115188075855872,[])))",
    raw"t_g_trational t_g_trational([|](1,[|](144115188075855872,[])))",
    raw"t_o_trational t_o_trational([|](1,[|](144115188075855872,[])))",
    raw"t_g_tfloat t_g_tfloat([|](2.5,[]))",
    raw"t_o_tfloat t_o_tfloat([|](2.5,[]))",
    raw"t_g_tnumber t_g_tnumber([|](1,[|](2.5,[|](144115188075855872,[]))))",
    raw"t_o_tnumber t_o_tnumber([|](1,[|](2.5,[|](144115188075855872,[]))))",
    raw"t_g_tatomic t_g_tatomic([|](a,[|](1,[|](2.5,[|](s\"s\",[|]([],[|](144115188075855872,[])))))))",
    raw"t_o_tatomic t_o_tatomic([|](a,[|](1,[|](2.5,[|](s\"s\",[|]([],[|](144115188075855872,[])))))))",
    raw"t_g_tatom t_g_tatom([|](a,[]))",
    raw"t_o_tatom t_o_tatom([|](a,[]))",
    raw"t_g_tstring t_g_tstring([|](s\"s\",[]))",
    raw"t_o_tstring t_o_tstring([|](s\"s\",[]))",
    raw"t_g_tcompound t_g_tcompound([|](f(x),[|](g(V0),[])))",
    raw"t_o_tcompound t_o_tcompound([|](f(x),[|](g(V0),[])))",
    raw"t_g_tcallable t_g_tcallable([|](a,[|](f(x),[|](g(V0),[]))))",
    raw"t_o_tcallable t_o_tcallable([|](a,[|](f(x),[|](g(V0),[]))))",
    raw"t_g_xtcond t_g_xtcond([|](-(1,i),[|](-(a,n),[|](-(V0,n),[]))))",
    raw"t_o_xtcond t_o_xtcond([|](-(1,i),[|](-(a,n),[|](-(V0,n),[]))))",
    raw"t_g_xvcond t_g_xvcond([|](v,[|](n,[])))",
    raw"t_o_xvcond t_o_xvcond([|](v,[|](n,[])))",
    raw"t_g_xfv t_g_xfv(V0)",
    raw"t_o_xfv t_o_xfv(V0)",
    raw"t_g_xattv t_g_xattv(yes)",
    raw"t_o_xattv t_o_xattv(yes)",
    raw"t_g_dint10 t_g_dint10(1)",
    raw"t_o_dint10 t_o_dint10(2)",
    raw"t_g_dint1 t_g_dint1(1)",
    raw"t_o_dint1 t_o_dint1(depth_limit_exceeded)",
    raw"t_g_dvar10 t_g_dvar10(1)",
    raw"t_o_dvar10 t_o_dvar10(2)",
    raw"t_g_dvar1 t_g_dvar1(1)",
    raw"t_o_dvar1 t_o_dvar1(depth_limit_exceeded)",
    raw"t_g_dcall1 t_g_dcall1(1)",
    raw"t_o_dcall1 t_o_dcall1(depth_limit_exceeded)",
    raw"t_flag_on t_flag_on(true)"
]

"The program and cases as one file; the case predicates' names."
function _vi_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _VI_CASES]
    text =
        _VI_PROGRAM * join([
            "t_$(id)(R) :- catch(($g), error(SsuE, _), R = raised(SsuE)).\n" for
            (id, g) in _VI_CASES
        ])
    f = joinpath(mktempdir(), "vmiplan1.pl")
    write(f, text)
    return f, names
end

"The kernel's lines for `names` after consulting `path`, as the driver writes swipl's."
function _vi_kernel(path::String, names::Vector{String})
    gd = LK.PL_global_data{_VI}()
    ld = LK.PL_local_data{_VI}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _vi_enc(ball::_VI)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_vis(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_VI, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    _vi_enc(mk_expr(_VI, _VI[_vis(name), lk_answers(ld, (a:a)...)...]))
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

"The pinned answer of case `id` (the text after the name)."
function _vi_pin(id::String)::String
    l = only(filter(l -> startswith(l, "t_$(id) "), _VI_PINNED))
    return split(l, ' '; limit=2)[2]
end

@testset "vmi_builtin=false: the calling branches as swipl's (B_EQ_*, B_NEQ_*, I_FAIL, I_TRUE, C_FASTCOND, A_ADD_FC; VMIA2; the type tests, VMIB1)" begin
    f, names = _vi_file()
    kl = _vi_kernel(f, names)
    @test length(kl) == length(_VI_PINNED)
    for (k, p) in zip(kl, _VI_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # not vacuous: the inference rows hold positive counts AND zero controls, so the comparison can pass and can fail
    infs = [
        parse(Int, match(r"\((-?\d+)\)$", _vi_pin(id))[1]) for
        (id, _) in _VI_CASES if startswith(id, "inf_")
    ]
    @test length(infs) == 35 && count(>(0), infs) >= 29 && count(==(0), infs) >= 4
    # the g_* and o_* rows of one goal give ONE answer, but for vr08 (the error context: A_ADD_FC names the clause's predicate,
    # the called is/2 names system:(is)/2) and the g_d* depth rows (the called predicate's frame is one level deeper: the
    # level `setNextFrameFlags` gives it)
    ndiff = 0
    ndepth = 0
    for (id, _) in _VI_CASES
        startswith(id, "g_") || continue
        gpin = replace(_vi_pin(id), "t_g_" => "t_")
        same = gpin == replace(_vi_pin("o_" * id[3:end]), "t_o_" => "t_")
        if startswith(id, "g_d")
            @test !same
            ndepth += 1
        else
            id == "g_vr08" ? (@test !same) : (@test same)
            ndiff += !same
        end
    end
    @test ndiff == 1 && ndepth == 15
end

# ---- piece B (VMIB1: the type tests I_VAR .. I_CALLABLE call their predicate with the flag false, `debug_pred1`): the shape of its
# pinned rows (the kernel's lines are compared above); piece C (`LD->slow_unify` refreshed by debug/0) stays a skip row.
@testset "vmi_builtin=false: the type tests (piece B, VMIB1) and slow_unify (piece C)" begin
    _n(id) = parse(Int, match(r"\((-?\d+)\)$", _vi_pin(id))[1])
    # each of the eleven type tests is ONE more inference with the flag false (a called predicate), failing or not
    tb = ["inf_vb$(lpad(i, 2, '0'))" for i in 5:15]
    @test length(tb) == 11 && all(id -> _n(id) == 1, tb)
    @test all(id -> _n(id) == 1, ["inf_vf05", "inf_vf06", "inf_vf07", "inf_vf14"])
    # a type test as the condition of `->`: C_FASTCOND becomes C_IFTHENELSE; one inference when it holds, two when it fails
    @test (_n("inf_vt01"), _n("inf_vt02"), _n("inf_vt03"), _n("inf_vt04")) == (1, 2, 1, 2)
    # the answers of each type test over `vi_vals/1` are one list with the flag on and off, and no list is empty
    ts = [id[3:end] for (id, _) in _VI_CASES if startswith(id, "g_t")]
    @test length(ts) == 11
    for t in ts
        g = replace(_vi_pin("g_" * t), "t_g_" => "t_")
        @test g == replace(_vi_pin("o_" * t), "t_o_" => "t_")
        @test occursin("[|](", g)
    end
    @test_skip "VMIPLAN1-C: rows su01-su04 (debug/0 turns a body `=` into a call of =/2), when `_slow_unify` is the cached field"
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned table is the driver's whole output (the inert-testset guard: an assertion either way)
    @test length(_VI_PINNED) == length(_VI_CASES) + 1
    if swipl === nothing
        @info "VMIPLAN1 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _vi_file()
        @test _vi_swipl_lines(f, names) == _VI_PINNED
    end
end
