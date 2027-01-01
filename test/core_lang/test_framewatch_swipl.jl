# ORIGINAL: a LIVE differential of the frame-finished event and `prolog_frame_attribute/3` of swipl-devel 10.1.20 (swipl master 18168e62,
# pl-vmi.c I_DEPART :2074, I_LCALL :2574, I_TCALL :2604, I_EXITQUERY :2373; pl-trace.c prolog_frame_attribute :2706) against swipl on PATH:
# `prolog_listen(frame_finished, Hook)` watches the frame of the predicate that is running (`prolog_frame_attribute(F, level, _)` sets
# FR_NOTIFY on it), and the hook runs at the moment the frame is left: after the last call (I_DEPART, I_TCALL), after a body that ends
# in a call (I_LCALL), at the exit of a query (I_EXITQUERY), at a fail, a cut, an exception and a cleanup.
# Rows fw01-fw03 (T1: I_LCALL, the hook reads, is blind, is absent), fw04-fw05 (T2: arguments of the frame, a `garbage_collect` in the
# hook), fw06 (T3: six arguments), fw07-fw08 (T4: I_TCALL, a recursion), fw09-fw11 (T5: the frame is gone when the hook runs and every
# read of it raises `type_error(frame_reference, _)` here, pinned as `unreadable`), fw12-fw13 (T6: a nondeterministic body, with last_call_optimisation off),
# fw14-fw16 (T8: cut, if-then-else), fw17 (T9: fail), fw18 (T10: an exception), fw19-fw21 (T11: a walk up to catch/3), fw22-fw25
# (T12: a walk up to setup_call_cleanup/3), fw26-fw31 (T13: the hook throws; only the program's own log is read, never the event
# the throw leaves), fw32-fw33 (T7: the top frame of a query run by a listener), fw34 (T16: a transparent predicate), fw35-fw36
# (T17: `hide_childs` on the parent), fw37-fw38 (T18: every key of prolog_frame_attribute/3 and bad frame references), fw39-fw40
# (T19: the `clause` key and instance/2: a user frame hands out a clause reference that instance/2 turns into `Head :- Body`; the frame of a
# meta-called control goal, swipl's `system:'<meta-call>'/1` goal clause, answers `noclause`: the `clause` key fails on that frame).
#   * A PROGRAM consulted by the kernel's loader and cases `t_<id>(R)` run in order in one database, each wrapped in
#     `catch(Goal, error(SsuE, _), R = raised(SsuE))`; the driver is test_event_swipl.jl's (`enc`oded answers). `fw_run(Mode, Goal, R)`
#     installs the hook, runs the goal, removes the hook and answers `Result-LoggedEvents`.
#   * Every answer line is swipl's, PINNED (swipl 10.1.20 on PATH, evidence/FRAMEWATCH-3/gen.py, two byte-identical runs, stderr empty);
#     with `swipl` on PATH the live answers are compared with the pins too.
#   * LEFT OUT, on purpose: the second event of a throwing hook (T13), the rows Q32 and Q33 of the design, T14 (a hook that leaves an
#     exception pending: swipl's `did not clear exception` message goes to stderr and is not an answer).
#   * UNVERIFIED on the kernel (nothing was compiled when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these built-ins ride the term layer through the FLI (unify, get, strip module)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_fws(x) = lk_sym(_FW, Symbol(x))

_fw_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _fw_enc(t::_FW, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _fw_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _fw_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _fw_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_fw_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _FW_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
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

function _fw_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _FW_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end


# the program: `fw_run/3` and the hooks (`fw_hook/2`, mode `read`, `blind`, `gc`, `throw(Want)`, `top`) log into `fw_log/1`.
const _FW_PROGRAM = raw"""
:- dynamic fw_log/1, fw_mode/1, fw_trig/1.
m(X) :- assertz(fw_log(m(X))).
att(F, K, V) :- catch(( prolog_frame_attribute(F, K, V0) -> V = V0 ; V = failed ), E, fw_err(E, V)).
fw_err(error(type_error(frame_reference, _), _), unreadable) :- !.
fw_err(error(E, _), raised(E)) :- !.
fw_err(E, raised(E)).
att2(F, K, V) :- catch(( prolog_frame_attribute(F, K, V0) -> V = V0 ; V = failed ), error(E, _), V = raised(E)).
fw_cl(F, C) :- att(F, clause, C0),
    ( C0 == failed -> C = noclause ; C0 == unreadable -> C = unreadable ; C0 = raised(_) -> C = C0 ; C = clause ).
fw_a1(F, PI, A1) :- ( PI = _/0 -> A1 = arity0 ; PI = _:_/0 -> A1 = arity0 ; att(F, argument(1), A1) ).
fw_hook(F) :- fw_mode(M), !, fw_hook(M, F).
fw_hook(blind, _) :- assertz(fw_log(event)).
fw_hook(read, F) :- att(F, predicate_indicator, PI), fw_cl(F, C), fw_a1(F, PI, A1),
    assertz(fw_log(event(PI, C, A1))).
fw_hook(gc, F) :- garbage_collect, att(F, predicate_indicator, PI), assertz(fw_log(event(PI))).
fw_hook(throw(Want), F) :- att(F, predicate_indicator, PI),
    ( PI = Want, \+ fw_log(thrown) -> assertz(fw_log(thrown)), throw(boom) ; true ).
fw_hook(top, F) :- att(F, top, Top),
    ( Top == true -> assertz(fw_log(top_event)) ; att(F, predicate_indicator, PI), assertz(fw_log(event(PI))) ).
fw_run(Mode, Goal, X-Ls) :-
    retractall(fw_log(_)), retractall(fw_mode(_)), assertz(fw_mode(Mode)),
    ( Mode == none -> true ; prolog_listen(frame_finished, fw_hook) ),
    ( catch(Goal, E, true) -> ( var(E) -> X = true ; X = ex(E) ) ; X = false ),
    ( Mode == none -> true ; prolog_unlisten(frame_finished, fw_hook) ),
    findall(L, ( fw_log(L), L \== thrown ), Ls).
q :- m(in_q).
p1 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), m(before_call), q.
t1 :- p1, m(after_p1).
q2(A, B, C) :- m(args(A, B, C)).
p2 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), X = f([x, y, z], "s2"), q2(1, X, g(Z, Z)).
t2 :- p2, m(after_p2).
r3(A, B, C, D, E, G) :- m(in_r3(A, B, C, D, E, G)).
p3 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), m(before), r3(a, b, c, d, e, f).
t3 :- p3, m(after_p3).
p4(N) :- N > 0, !, prolog_current_frame(W), prolog_frame_attribute(W, level, _), m(iter(N)), N1 is N-1, p4(N1).
p4(_) :- m(base).
t4 :- p4(3), m(after_p4).
p5 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), m(body), true.
t5 :- p5, m(after_p5).
p5b :- prolog_current_frame(W), prolog_frame_attribute(W, level, _).
t5b :- p5b, m(after_p5b).
f5(x) :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), m(clause1), fail.
f5(_).
t5f :- f5(x), m(after_f5).
c(1).
c(2).
p6 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), c(X), m(got(X)), q.
t6 :- p6, m(sol), fail.
t6 :- m(done).
t6lco :- setup_call_cleanup(set_prolog_flag(last_call_optimisation, false), t1,
    set_prolog_flag(last_call_optimisation, true)).
p8(X) :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), c(X), true.
t8 :- p8(X), m(sol(X)), !, m(after_cut).
p8b :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), c(X), m(g(X)), !, m(post_own_cut), true.
t8b :- p8b, m(after).
t8c :- ( p8(X) -> m(then(X)) ; m(else) ), m(after).
p9 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), m(body), fail.
t9 :- ( p9 -> true ; m(else_branch) ).
p10 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), m(body), throw(oops).
t10 :- catch(p10, oops, m(recovered)), m(after).
up_to(F, PI) :- prolog_frame_attribute(F, predicate_indicator, P),
    ( P == PI -> true ; prolog_frame_attribute(F, parent, Pa), up_to(Pa, PI) ).
act(det) :- !.
act(fail) :- fail.
act(throw) :- throw(oops).
act(nondet) :- ( true ; m(second_branch) ).
g11(Act) :- prolog_current_frame(F), up_to(F, system:catch/3), m(walked), act(Act).
t11(det) :- catch(g11(det), oops, m(recovered)), m(after).
t11(fail) :- ( catch(g11(fail), oops, m(recovered)) -> true ; m(catch_failed) ).
t11(throw) :- catch(g11(throw), oops, m(recovered)), m(after).
g12(Act) :- prolog_current_frame(F), up_to(F, system:setup_call_cleanup/3), m(walked), act(Act).
t12(det) :- setup_call_cleanup(true, g12(det), m(cleanup)), m(after).
t12(fail) :- ( setup_call_cleanup(true, g12(fail), m(cleanup)) -> true ; m(failed) ).
t12(throw) :- catch(setup_call_cleanup(true, g12(throw), m(cleanup)), oops, m(recovered)), m(after).
t12(nondet_cut) :- setup_call_cleanup(true, g12(nondet), m(cleanup)), m(sol), !, m(after_cut).
walk(F) :- att(F, level, _), att(F, top, Top),
    ( Top == true -> m(top_found) ; prolog_frame_attribute(F, parent, P) -> walk(P) ; m(no_parent) ).
g7(det) :- prolog_current_frame(F), walk(F), m(g7_walked).
g7(nondet) :- prolog_current_frame(F), walk(F), c(X), m(g7_sol(X)).
h7(Kind, _Action, _Ref) :- g7(Kind), m(h7_body_end).
t7(Kind) :- prolog_listen(fw_trig/1, h7(Kind)),
    ( catch(assertz(fw_trig(a)), E, m(assert_caught(E))) -> m(assert_done) ; m(assert_failed) ),
    prolog_unlisten(fw_trig/1, h7(Kind)), retractall(fw_trig(_)).
:- module_transparent r16/0.
r16 :- context_module(M), m(ctx(M)).
p16 :- prolog_current_frame(W), prolog_frame_attribute(W, level, _), r16.
t16 :- p16, m(after).
y17(Tag) :- prolog_current_frame(F), att(F, hidden, H), att(F, parent, P),
    att(P, predicate_indicator, PI), att(P, hidden, PH), m(Tag-self(H)-parent(PI, PH)).
x17(Tag) :- y17(Tag), true.
x17c(Tag, _) :- y17(Tag), true.
s_lcall :- x17(via_i_lcall).
s_depart :- x17c(via_i_depart, f(a)).
s_call :- x17(via_i_call), true.
s_tcall(N) :- N > 0, !, N1 is N-1, s_tcall(N1).
s_tcall(_) :- y17(via_i_tcall), true.
r_tcall :- s_tcall(2), true.
hid(Flag) :- forall(member(H, [x17(_), x17c(_, _), s_tcall(_)]), '$set_predicate_attribute'(H, hide_childs, Flag)).
t17(Fl) :- hid(Fl), s_lcall, s_depart, s_call, r_tcall, hid(false).
% a watched frame whose last call goes to a predicate that carries hide_childs since the frame was entered
s_tw(N) :- N > 0, !, prolog_current_frame(F), att(F, level, _),
    '$set_predicate_attribute'(s_tw(_), hide_childs, true), N1 is N-1, s_tw(N1).
s_tw(_) :- y17(via_watched_tcall), true.
t41 :- '$set_predicate_attribute'(s_tw(_), hide_childs, false), s_tw(1),
    '$set_predicate_attribute'(s_tw(_), hide_childs, false).
keys18(F) :- forall(member(K, [has_alternatives, goal, predicate_indicator, top, hidden, skipped, context_module,
        argument(1), argument(2), argument(9), argument(0), argument(-1), argument(a), _, nokey, f(x, y), 1]),
    ( att2(F, K, V), m(K-V) )),
    forall(member(G, [k18(_, _), k18(arg_one, _), k18(other, _), nosuch(_)]), ( pg18(F, G, R), m(parent_goal-R) )).
pg18(F, G, R) :- catch(( prolog_frame_attribute(F, parent_goal, G) -> R = G ; R = failed ), error(E, _), R = raised(E)).
probe18(_, _) :- prolog_current_frame(Me), prolog_frame_attribute(Me, parent, F), keys18(F).
k18(A, B) :- c(_), probe18(A, B), true.
t18 :- k18(arg_one, g(x)), true.
t18bad :- forall(member(Fr, [foo, 0, -1, 1.5, "x", f(x), _, none]), ( att2(Fr, level, V), m(Fr-V) )).
ins(F, X) :- att(F, clause, R),
    ( R == failed -> X = noclause ; R == unreadable -> X = unreadable ; R = raised(_) -> X = R
    ; catch(instance(R, T), error(E, _), T = raised(E)) -> X = inst(T) ; X = inst_failed ).
i39 :- prolog_current_frame(F), ins(F, X), m(clause_of_self-X), m(done39).
t39 :- i39, m(after_i39).
gc40(F) :- att(F, predicate_indicator, PI), ins(F, X), att(F, goal, Gl),
    ( Gl == failed -> GC = Gl ; Gl = _:G1 -> functor(G1, N, A), GC = q(N/A) ; functor(Gl, N, A), GC = N/A ),
    m(PI-X-GC).
g40 :- G = (prolog_current_frame(F), gc40(F), true), call(G), m(done40).
t40 :- g40, m(after40).
% fw42 (FW-A8): a branch sets two variables and fails; until the next branch sets them again their slots hold the old values. The key
% `parent` makes them variables, as swipl does
fw_no(_, _) :- fail.
fw_yes(_, _).
fw_up(R) :- prolog_current_frame(F), prolog_frame_attribute(F, parent, P),
    findall(N-V, ( between(1, 9, N), prolog_frame_attribute(P, argument(N), V) ), R).
fw_stale(R) :- ( X = a, Y = b, fw_no(Y, X) ; fw_up(R0), X = c, Y = d, fw_yes(X, Y), R = R0 ).
"""

const _FW_CASES = [
    ("fw01", raw"fw_run(read, t1, R)"),
    ("fw02", raw"fw_run(blind, t1, R)"),
    ("fw03", raw"fw_run(none, t1, R)"),
    ("fw04", raw"fw_run(read, t2, R)"),
    ("fw05", raw"fw_run(gc, t2, R)"),
    ("fw06", raw"fw_run(read, t3, R)"),
    ("fw07", raw"fw_run(read, t4, R)"),
    ("fw08", raw"fw_run(blind, t4, R)"),
    ("fw09", raw"fw_run(read, t5, R)"),
    ("fw10", raw"fw_run(read, t5b, R)"),
    ("fw11", raw"fw_run(read, t5f, R)"),
    ("fw12", raw"fw_run(read, t6, R)"),
    ("fw13", raw"fw_run(read, t6lco, R)"),
    ("fw14", raw"fw_run(read, t8, R)"),
    ("fw15", raw"fw_run(read, t8b, R)"),
    ("fw16", raw"fw_run(read, t8c, R)"),
    ("fw17", raw"fw_run(read, t9, R)"),
    ("fw18", raw"fw_run(read, t10, R)"),
    ("fw19", raw"fw_run(read, t11(det), R)"),
    ("fw20", raw"fw_run(read, t11(fail), R)"),
    ("fw21", raw"fw_run(read, t11(throw), R)"),
    ("fw22", raw"fw_run(blind, t12(det), R)"),
    ("fw23", raw"fw_run(read, t12(fail), R)"),
    ("fw24", raw"fw_run(read, t12(throw), R)"),
    ("fw25", raw"fw_run(read, t12(nondet_cut), R)"),
    ("fw26", raw"fw_run(throw(q/0), t1, R)"),
    ("fw27", raw"fw_run(throw(p2/0), t2, R)"),
    ("fw28", raw"fw_run(throw(p4/1), t4, R)"),
    ("fw29", raw"fw_run(throw(unreadable), t5, R)"),
    ("fw30", raw"fw_run(throw(p8/1), t8, R)"),
    ("fw31", raw"fw_run(throw(p9/0), t9, R)"),
    ("fw32", raw"fw_run(top, t7(det), R)"),
    ("fw33", raw"fw_run(top, t7(nondet), R)"),
    ("fw34", raw"fw_run(read, t16, R)"),
    ("fw35", raw"fw_run(none, t17(false), R)"),
    ("fw36", raw"fw_run(none, t17(true), R)"),
    ("fw37", raw"fw_run(none, t18, R)"),
    ("fw38", raw"fw_run(none, t18bad, R)"),
    ("fw39", raw"fw_run(none, t39, R)"),
    ("fw40", raw"fw_run(none, t40, R)"),
    ("fw41", raw"fw_run(read, t41, R)"),
    ("fw42", raw"fw_stale(R)")
]

# the driver's whole output, one line per case after `ok`, from swipl 10.1.20 (evidence/FRAMEWATCH-3/gen.py)
const _FW_PINNED = [
    "ok",
    "t_fw01 c[116,95,102,119,48,49]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,101,102,111,114,101,95,99,97,108,108]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[113],i0),a[110,111,99,108,97,117,115,101],a[97,114,105,116,121,48]),c[91,124,93]/2(c[109]/1(a[105,110,95,113]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,49]),nil))))))",
    "t_fw02 c[116,95,102,119,48,50]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,101,102,111,114,101,95,99,97,108,108]),c[91,124,93]/2(a[101,118,101,110,116],c[91,124,93]/2(c[109]/1(a[105,110,95,113]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,49]),nil))))))",
    "t_fw03 c[116,95,102,119,48,51]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,101,102,111,114,101,95,99,97,108,108]),c[91,124,93]/2(c[109]/1(a[105,110,95,113]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,49]),nil)))))",
    "t_fw04 c[116,95,102,119,48,52]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[112,50],i0),a[99,108,97,117,115,101],a[97,114,105,116,121,48]),c[91,124,93]/2(c[109]/1(c[97,114,103,115]/3(i1,c[102]/2(c[91,124,93]/2(a[120],c[91,124,93]/2(a[121],c[91,124,93]/2(a[122],nil))),s[115,50]),c[103]/2(V0,V0))),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,50]),nil)))))",
    "t_fw05 c[116,95,102,119,48,53]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[101,118,101,110,116]/1(c[47]/2(a[112,50],i0)),c[91,124,93]/2(c[109]/1(c[97,114,103,115]/3(i1,c[102]/2(c[91,124,93]/2(a[120],c[91,124,93]/2(a[121],c[91,124,93]/2(a[122],nil))),s[115,50]),c[103]/2(V0,V0))),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,50]),nil)))))",
    "t_fw06 c[116,95,102,119,48,54]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,101,102,111,114,101]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[114,51],i6),a[110,111,99,108,97,117,115,101],a[97]),c[91,124,93]/2(c[109]/1(c[105,110,95,114,51]/6(a[97],a[98],a[99],a[100],a[101],a[102])),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,51]),nil))))))",
    "t_fw07 c[116,95,102,119,48,55]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[105,116,101,114]/1(i3)),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[112,52],i1),a[99,108,97,117,115,101],i2),c[91,124,93]/2(c[109]/1(c[105,116,101,114]/1(i2)),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[112,52],i1),a[99,108,97,117,115,101],i1),c[91,124,93]/2(c[109]/1(c[105,116,101,114]/1(i1)),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[112,52],i1),a[99,108,97,117,115,101],i0),c[91,124,93]/2(c[109]/1(a[98,97,115,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,52]),nil))))))))))",
    "t_fw08 c[116,95,102,119,48,56]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[105,116,101,114]/1(i3)),c[91,124,93]/2(a[101,118,101,110,116],c[91,124,93]/2(c[109]/1(c[105,116,101,114]/1(i2)),c[91,124,93]/2(a[101,118,101,110,116],c[91,124,93]/2(c[109]/1(c[105,116,101,114]/1(i1)),c[91,124,93]/2(a[101,118,101,110,116],c[91,124,93]/2(c[109]/1(a[98,97,115,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,52]),nil))))))))))",
    "t_fw09 c[116,95,102,119,48,57]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,111,100,121]),c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,53]),nil)))))",
    "t_fw10 c[116,95,102,119,49,48]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,53,98]),nil))))",
    "t_fw11 c[116,95,102,119,49,49]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[99,108,97,117,115,101,49]),c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,102,53]),nil)))))",
    "t_fw12 c[116,95,102,119,49,50]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[103,111,116]/1(i1)),c[91,124,93]/2(c[109]/1(a[105,110,95,113]),c[91,124,93]/2(c[109]/1(a[115,111,108]),c[91,124,93]/2(c[109]/1(c[103,111,116]/1(i2)),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[113],i0),a[110,111,99,108,97,117,115,101],a[97,114,105,116,121,48]),c[91,124,93]/2(c[109]/1(a[105,110,95,113]),c[91,124,93]/2(c[109]/1(a[115,111,108]),c[91,124,93]/2(c[109]/1(a[100,111,110,101]),nil))))))))))",
    "t_fw13 c[116,95,102,119,49,51]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,101,102,111,114,101,95,99,97,108,108]),c[91,124,93]/2(c[109]/1(a[105,110,95,113]),c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,112,49]),nil))))))",
    "t_fw14 c[116,95,102,119,49,52]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[115,111,108]/1(i1)),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[112,56],i1),a[99,108,97,117,115,101],i1),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,99,117,116]),nil)))))",
    "t_fw15 c[116,95,102,119,49,53]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[103]/1(i1)),c[91,124,93]/2(c[109]/1(a[112,111,115,116,95,111,119,110,95,99,117,116]),c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil))))))",
    "t_fw16 c[116,95,102,119,49,54]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[112,56],i1),a[99,108,97,117,115,101],i1),c[91,124,93]/2(c[109]/1(c[116,104,101,110]/1(i1)),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil)))))",
    "t_fw17 c[116,95,102,119,49,55]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,111,100,121]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[112,57],i0),a[110,111,99,108,97,117,115,101],a[97,114,105,116,121,48]),c[91,124,93]/2(c[109]/1(a[101,108,115,101,95,98,114,97,110,99,104]),nil)))))",
    "t_fw18 c[116,95,102,119,49,56]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[98,111,100,121]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[58]/2(a[115,121,115,116,101,109],c[47]/2(a[116,104,114,111,119],i1)),a[110,111,99,108,97,117,115,101],a[111,111,112,115]),c[91,124,93]/2(c[109]/1(a[114,101,99,111,118,101,114,101,100]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil))))))",
    "t_fw19 c[116,95,102,119,49,57]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[119,97,108,107,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[97,99,116],i1),a[110,111,99,108,97,117,115,101],a[100,101,116]),c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil))))))",
    "t_fw20 c[116,95,102,119,50,48]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[119,97,108,107,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[97,99,116],i1),a[110,111,99,108,97,117,115,101],a[102,97,105,108]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[58]/2(a[115,121,115,116,101,109],c[47]/2(a[99,97,116,99,104],i3)),a[110,111,99,108,97,117,115,101],c[58]/2(a[117,115,101,114],c[103,49,49]/1(a[102,97,105,108]))),c[91,124,93]/2(c[109]/1(a[99,97,116,99,104,95,102,97,105,108,101,100]),nil))))))",
    "t_fw21 c[116,95,102,119,50,49]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[119,97,108,107,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[97,99,116],i1),a[110,111,99,108,97,117,115,101],a[116,104,114,111,119]),c[91,124,93]/2(c[109]/1(a[114,101,99,111,118,101,114,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil)))))))",
    "t_fw22 c[116,95,102,119,50,50]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[119,97,108,107,101,100]),c[91,124,93]/2(a[101,118,101,110,116],c[91,124,93]/2(c[109]/1(a[99,108,101,97,110,117,112]),c[91,124,93]/2(a[101,118,101,110,116],c[91,124,93]/2(a[101,118,101,110,116],c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil))))))))",
    "t_fw23 c[116,95,102,119,50,51]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[119,97,108,107,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[97,99,116],i1),a[110,111,99,108,97,117,115,101],a[102,97,105,108]),c[91,124,93]/2(c[109]/1(a[99,108,101,97,110,117,112]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[58]/2(a[115,121,115,116,101,109],c[47]/2(a[115,101,116,117,112,95,99,97,108,108,95,99,108,101,97,110,117,112],i3)),a[110,111,99,108,97,117,115,101],c[58]/2(a[117,115,101,114],a[116,114,117,101])),c[91,124,93]/2(c[109]/1(a[102,97,105,108,101,100]),nil)))))))",
    "t_fw24 c[116,95,102,119,50,52]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[119,97,108,107,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[97,99,116],i1),a[110,111,99,108,97,117,115,101],a[116,104,114,111,119]),c[91,124,93]/2(c[109]/1(a[99,108,101,97,110,117,112]),c[91,124,93]/2(c[109]/1(a[114,101,99,111,118,101,114,101,100]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil)))))))",
    "t_fw25 c[116,95,102,119,50,53]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[119,97,108,107,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[97,99,116],i1),a[110,111,99,108,97,117,115,101],a[110,111,110,100,101,116]),c[91,124,93]/2(c[109]/1(a[115,111,108]),c[91,124,93]/2(c[109]/1(a[99,108,101,97,110,117,112]),c[91,124,93]/2(c[101,118,101,110,116]/3(c[58]/2(a[115,121,115,116,101,109],c[47]/2(a[115,101,116,117,112,95,99,97,108,108,95,99,108,101,97,110,117,112],i3)),a[99,108,97,117,115,101],c[58]/2(a[117,115,101,114],a[116,114,117,101])),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,99,117,116]),nil))))))))",
    "t_fw26 c[116,95,102,119,50,54]/1(c[45]/2(c[101,120]/1(a[98,111,111,109]),c[91,124,93]/2(c[109]/1(a[98,101,102,111,114,101,95,99,97,108,108]),nil)))",
    "t_fw27 c[116,95,102,119,50,55]/1(c[45]/2(c[101,120]/1(a[98,111,111,109]),nil))",
    "t_fw28 c[116,95,102,119,50,56]/1(c[45]/2(c[101,120]/1(a[98,111,111,109]),c[91,124,93]/2(c[109]/1(c[105,116,101,114]/1(i3)),nil)))",
    "t_fw29 c[116,95,102,119,50,57]/1(c[45]/2(c[101,120]/1(a[98,111,111,109]),c[91,124,93]/2(c[109]/1(a[98,111,100,121]),nil)))",
    "t_fw30 c[116,95,102,119,51,48]/1(c[45]/2(c[101,120]/1(a[98,111,111,109]),c[91,124,93]/2(c[109]/1(c[115,111,108]/1(i1)),nil)))",
    "t_fw31 c[116,95,102,119,51,49]/1(c[45]/2(c[101,120]/1(a[98,111,111,109]),c[91,124,93]/2(c[109]/1(a[98,111,100,121]),nil)))",
    "t_fw32 c[116,95,102,119,51,50]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[116,111,112,95,102,111,117,110,100]),c[91,124,93]/2(c[101,118,101,110,116]/1(c[47]/2(a[109],i1)),c[91,124,93]/2(c[109]/1(a[103,55,95,119,97,108,107,101,100]),c[91,124,93]/2(c[101,118,101,110,116]/1(c[47]/2(a[109],i1)),c[91,124,93]/2(c[109]/1(a[104,55,95,98,111,100,121,95,101,110,100]),c[91,124,93]/2(c[101,118,101,110,116]/1(a[117,110,114,101,97,100,97,98,108,101]),c[91,124,93]/2(a[116,111,112,95,101,118,101,110,116],c[91,124,93]/2(c[109]/1(a[97,115,115,101,114,116,95,100,111,110,101]),nil))))))))))",
    "t_fw33 c[116,95,102,119,51,51]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(a[116,111,112,95,102,111,117,110,100]),c[91,124,93]/2(c[109]/1(c[103,55,95,115,111,108]/1(i1)),c[91,124,93]/2(c[109]/1(a[104,55,95,98,111,100,121,95,101,110,100]),c[91,124,93]/2(c[101,118,101,110,116]/1(c[47]/2(a[103,55],i1)),c[91,124,93]/2(c[101,118,101,110,116]/1(c[47]/2(a[104,55],i3)),c[91,124,93]/2(c[101,118,101,110,116]/1(c[58]/2(a[115,121,115,116,101,109],c[47]/2(a[99,97,108,108],i3))),c[91,124,93]/2(c[109]/1(a[97,115,115,101,114,116,95,100,111,110,101]),nil)))))))))",
    "t_fw34 c[116,95,102,119,51,52]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[114,49,54],i0),a[110,111,99,108,97,117,115,101],a[97,114,105,116,121,48]),c[91,124,93]/2(c[109]/1(c[99,116,120]/1(a[117,115,101,114])),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114]),nil)))))",
    "t_fw35 c[116,95,102,119,51,53]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,108,99,97,108,108],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[120,49,55],i1),a[102,97,108,115,101]))),c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,100,101,112,97,114,116],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[120,49,55,99],i2),a[102,97,108,115,101]))),c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,99,97,108,108],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[120,49,55],i1),a[102,97,108,115,101]))),c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,116,99,97,108,108],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[115,95,116,99,97,108,108],i1),a[102,97,108,115,101]))),nil))))))",
    "t_fw36 c[116,95,102,119,51,54]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,108,99,97,108,108],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[120,49,55],i1),a[116,114,117,101]))),c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,100,101,112,97,114,116],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[120,49,55,99],i2),a[116,114,117,101]))),c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,99,97,108,108],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[120,49,55],i1),a[102,97,108,115,101]))),c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,105,95,116,99,97,108,108],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[115,95,116,99,97,108,108],i1),a[116,114,117,101]))),nil))))))",
    "t_fw37 c[116,95,102,119,51,55]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[45]/2(a[104,97,115,95,97,108,116,101,114,110,97,116,105,118,101,115],a[102,97,108,115,101])),c[91,124,93]/2(c[109]/1(c[45]/2(a[103,111,97,108],c[107,49,56]/2(a[97,114,103,95,111,110,101],c[103]/1(a[120])))),c[91,124,93]/2(c[109]/1(c[45]/2(a[112,114,101,100,105,99,97,116,101,95,105,110,100,105,99,97,116,111,114],c[47]/2(a[107,49,56],i2))),c[91,124,93]/2(c[109]/1(c[45]/2(a[116,111,112],a[102,97,108,115,101])),c[91,124,93]/2(c[109]/1(c[45]/2(a[104,105,100,100,101,110],a[102,97,108,115,101])),c[91,124,93]/2(c[109]/1(c[45]/2(a[115,107,105,112,112,101,100],a[102,97,108,115,101])),c[91,124,93]/2(c[109]/1(c[45]/2(a[99,111,110,116,101,120,116,95,109,111,100,117,108,101],a[117,115,101,114])),c[91,124,93]/2(c[109]/1(c[45]/2(c[97,114,103,117,109,101,110,116]/1(i1),a[97,114,103,95,111,110,101])),c[91,124,93]/2(c[109]/1(c[45]/2(c[97,114,103,117,109,101,110,116]/1(i2),c[103]/1(a[120]))),c[91,124,93]/2(c[109]/1(c[45]/2(c[97,114,103,117,109,101,110,116]/1(i9),a[102,97,105,108,101,100])),c[91,124,93]/2(c[109]/1(c[45]/2(c[97,114,103,117,109,101,110,116]/1(i0),c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[110,97,116,117,114,97,108],i0)))),c[91,124,93]/2(c[109]/1(c[45]/2(c[97,114,103,117,109,101,110,116]/1(i-1),c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[110,111,116,95,108,101,115,115,95,116,104,97,110,95,122,101,114,111],i-1)))),c[91,124,93]/2(c[109]/1(c[45]/2(c[97,114,103,117,109,101,110,116]/1(a[97]),c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],a[97])))),c[91,124,93]/2(c[109]/1(c[45]/2(V0,c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))),c[91,124,93]/2(c[109]/1(c[45]/2(a[110,111,107,101,121],c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,97,116,116,114,105,98,117,116,101],a[110,111,107,101,121])))),c[91,124,93]/2(c[109]/1(c[45]/2(c[102]/2(a[120],a[121]),c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,97,116,116,114,105,98,117,116,101],c[102]/2(a[120],a[121]))))),c[91,124,93]/2(c[109]/1(c[45]/2(i1,c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[99,97,108,108,97,98,108,101],i1)))),c[91,124,93]/2(c[109]/1(c[45]/2(a[112,97,114,101,110,116,95,103,111,97,108],c[107,49,56]/2(a[97,114,103,95,111,110,101],c[103]/1(a[120])))),c[91,124,93]/2(c[109]/1(c[45]/2(a[112,97,114,101,110,116,95,103,111,97,108],c[107,49,56]/2(a[97,114,103,95,111,110,101],c[103]/1(a[120])))),c[91,124,93]/2(c[109]/1(c[45]/2(a[112,97,114,101,110,116,95,103,111,97,108],a[102,97,105,108,101,100])),c[91,124,93]/2(c[109]/1(c[45]/2(a[112,97,114,101,110,116,95,103,111,97,108],a[102,97,105,108,101,100])),nil)))))))))))))))))))))))",
    "t_fw38 c[116,95,102,119,51,56]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[45]/2(a[102,111,111],c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,114,101,102,101,114,101,110,99,101],a[102,111,111])))),c[91,124,93]/2(c[109]/1(c[45]/2(i0,c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,114,101,102,101,114,101,110,99,101],i0)))),c[91,124,93]/2(c[109]/1(c[45]/2(i-1,c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,114,101,102,101,114,101,110,99,101],i-1)))),c[91,124,93]/2(c[109]/1(c[45]/2(f1.5,c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,114,101,102,101,114,101,110,99,101],f1.5)))),c[91,124,93]/2(c[109]/1(c[45]/2(s[120],c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,114,101,102,101,114,101,110,99,101],s[120])))),c[91,124,93]/2(c[109]/1(c[45]/2(c[102]/1(a[120]),c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,114,97,109,101,95,114,101,102,101,114,101,110,99,101],c[102]/1(a[120]))))),c[91,124,93]/2(c[109]/1(c[45]/2(V0,c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))),c[91,124,93]/2(c[109]/1(c[45]/2(a[110,111,110,101],a[102,97,105,108,101,100])),nil))))))))))",
    "t_fw39 c[116,95,102,119,51,57]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[45]/2(a[99,108,97,117,115,101,95,111,102,95,115,101,108,102],c[105,110,115,116]/1(c[58,45]/2(a[105,51,57],c[44]/2(c[112,114,111,108,111,103,95,99,117,114,114,101,110,116,95,102,114,97,109,101]/1(V0),c[44]/2(c[105,110,115]/2(V0,V1),c[44]/2(c[109]/1(c[45]/2(a[99,108,97,117,115,101,95,111,102,95,115,101,108,102],V1)),c[109]/1(a[100,111,110,101,51,57])))))))),c[91,124,93]/2(c[109]/1(a[100,111,110,101,51,57]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,95,105,51,57]),nil)))))",
    "t_fw40 c[116,95,102,119,52,48]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(c[58]/2(a[115,121,115,116,101,109],c[47]/2(a[60,109,101,116,97,45,99,97,108,108,62],i1)),a[110,111,99,108,97,117,115,101]),c[47]/2(a[60,109,101,116,97,45,99,97,108,108,62],i1))),c[91,124,93]/2(c[109]/1(a[100,111,110,101,52,48]),c[91,124,93]/2(c[109]/1(a[97,102,116,101,114,52,48]),nil)))))",
    "t_fw41 c[116,95,102,119,52,49]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[115,95,116,119],i1),a[99,108,97,117,115,101],i0),c[91,124,93]/2(c[101,118,101,110,116]/3(c[47]/2(a[121,49,55],i1),a[99,108,97,117,115,101],a[118,105,97,95,119,97,116,99,104,101,100,95,116,99,97,108,108]),c[91,124,93]/2(c[109]/1(c[45]/2(c[45]/2(a[118,105,97,95,119,97,116,99,104,101,100,95,116,99,97,108,108],c[115,101,108,102]/1(a[102,97,108,115,101])),c[112,97,114,101,110,116]/2(c[47]/2(a[115,95,116,119],i1),a[116,114,117,101]))),c[91,124,93]/2(c[101,118,101,110,116]/3(a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101],a[117,110,114,101,97,100,97,98,108,101]),nil))))))",     # swipl 11.1.0 (af9e2e7e), which answers the other lines the same
    "t_fw42 c[116,95,102,119,52,50]/1(c[91,124,93]/2(c[45]/2(i1,V0),c[91,124,93]/2(c[45]/2(i2,V1),c[91,124,93]/2(c[45]/2(i3,V2),c[91,124,93]/2(c[45]/2(i4,V3),nil)))))"
]


function _fw_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _FW_CASES]
    text =
        _FW_PROGRAM * join([
            "t_$(id)(R) :- catch(($g), error(SsuE, _), R = raised(SsuE)).\n" for
            (id, g) in _FW_CASES
        ])
    f = joinpath(mktempdir(), "framewatch.pl")
    write(f, text)
    return f, names
end

"A fresh kernel with the file consulted: `(gd, ld, first line of the driver's output)`."
function _fw_load(path::String)
    gd = LK.PL_global_data{_FW}()
    ld = LK.PL_local_data{_FW}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _fw_enc(ball::_FW))
end

"The driver's line for `pred/1` (every answer, at most 50), the functor written as `asname`."
function _fw_ask(gd, ld, pred::String, asname::String=pred)::String
    proc = LK.isCurrentProcedure(sym_key(_fws(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$asname undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_FW, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols, _fw_enc(mk_expr(_FW, _FW[_fws(asname), lk_answers(ld, (a:a)...)...]))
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
    return asname * join(" " .* sols)
end

"The kernel's lines for `names` after consulting `path`."
function _fw_kernel(path::String, names::Vector{String})
    gd, ld, st = _fw_load(path)
    out = [st]
    for name in names
        push!(out, _fw_ask(gd, ld, name))
    end
    return out, gd, ld
end

# ONE extractor for both sides of the guard: the frame-finished events a line carries (`event/3`, `event/1` and the blind `event`
# atom, each as the driver writes it: the atom's codes).
_fw_nevents(line::AbstractString) = count(r"[ac]\[101,118,101,110,116\]", line)
_fw_row(lines, id) = only(filter(l -> startswith(l, "t_$id "), lines))

@testset "frame-finished events and prolog_frame_attribute/3 as swipl's (fw01-fw42)" begin
    f, names = _fw_file()
    kl, _, _ = _fw_kernel(f, names)
    @test length(kl) == length(_FW_PINNED)
    for (k, p) in zip(kl, _FW_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # the guard's two sides, through the one extractor: events on the kernel's side AND on the pinned side
    @test sum(_fw_nevents, kl) > 0
    @test sum(_fw_nevents, kl) == sum(_fw_nevents, _FW_PINNED)
end

@testset "the frame-watch rows are not vacuous" begin
    @test _FW_PINNED[1] == "ok"
    @test length(_FW_PINNED) == length(_FW_CASES) + 1
    @test [id for (id, _) in _FW_CASES] ==
        ["fw" * lpad(i, 2, '0') for i in 1:length(_FW_CASES)]
    ev(id) = _fw_nevents(_fw_row(_FW_PINNED, id))
    @test ev("fw01") == 1 && ev("fw02") == 1 && ev("fw03") == 0                # read, blind, no listener
    @test ev("fw04") == 1 && ev("fw05") == 1 && ev("fw07") == 3 && ev("fw08") == 3   # arguments, gc in the hook, three iterations
    @test all(
        id -> ev(id) >= 1, ("fw06", "fw09", "fw12", "fw14", "fw16", "fw17", "fw18", "fw34")
    )
    @test ev("fw19") == 2 && ev("fw20") == 2 && ev("fw23") == 2 && ev("fw25") == 2   # act/1 and catch/3 or setup_call_cleanup/3
    @test ev("fw22") == 3                                                      # blind: the walked frames
    @test count(id -> ev(id) > 0, [id for (id, _) in _FW_CASES]) >= 25
    # T5: the frame is gone when the hook runs; every read of it is unreadable
    unreadable = "a[117,110,114,101,97,100,97,98,108,101]"
    for id in ("fw09", "fw10", "fw11")
        @test count(unreadable, _fw_row(_FW_PINNED, id)) == 3
    end
    # T13: a throwing hook: the goal raises `boom`, no event is logged by the program's own log, and we pin no second event
    for id in ("fw26", "fw27", "fw28", "fw29", "fw30", "fw31")
        l = _fw_row(_FW_PINNED, id)
        @test occursin("c[101,120]/1(a[98,111,111,109])", l) && ev(id) == 0
    end
    # T17: hide_childs on and off differ; T18: bad keys and bad frames raise
    @test _fw_row(_FW_PINNED, "fw35") != _fw_row(_FW_PINNED, "fw36")
    @test count("c[114,97,105,115,101,100]/1", _fw_row(_FW_PINNED, "fw37")) >= 5
    @test count("c[114,97,105,115,101,100]/1", _fw_row(_FW_PINNED, "fw38")) >= 5
    # T19: fw39 reads the clause reference of its own frame and instance/2 answers `inst(Head :- Body)`; fw40 pins `noclause` for the goal-clause frame
    @test occursin(
        "c[105,110,115,116]/1(c[58,45]/2(a[105,51,57]", _fw_row(_FW_PINNED, "fw39")
    )
    @test occursin("a[110,111,99,108,97,117,115,101]", _fw_row(_FW_PINNED, "fw40")) &&
        !occursin("c[105,110,115,116]/1", _fw_row(_FW_PINNED, "fw40"))
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_FW_PINNED) == length(_FW_CASES) + 1
    if swipl === nothing
        @info "FRAMEWATCH LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _fw_file()
        @test _fw_swipl_lines(f, names) == _FW_PINNED
    end
end

# S13R1110R: five faults of a last call that no row above saw (battery of FRAMEWATCH: FW-D3, D5, D6, L4, T4). Our lines do what
# pl-vmi.c does; what was not looked at is the state the line writes, so D5, D6, L4 and T4 read the kernel's records (white box).
# FW-D3 (pl-vmi.c I_DEPART, `lTop = (LocalFrame)ARGP`): the exit hook of the watched frame runs a recursion, whose frames lie
# where the arguments of the last call stand when lTop is not raised over them. swipl 11.1.0 answers `ok` to gd3(R).
const _FW_GAP_N = 120
const _FW_GAP_PROGRAM = """
gh(_, X) :- (X = 1 ; X = 2).
gl(X) :- (X = 1 ; X = 2).
gd6(X) :- gh(f(a), X).
gl4(X) :- gl(X).
gt4(N, X) :- N > 0, !, M is N-1, gt4(M, X).
gt4(_, X) :- (X = 1 ; X = 2).
gd5(X) :- prolog_current_frame(F), prolog_frame_attribute(F, level, _), g5(f(a), X).
g5(_, X) :- garbage_collect, X = 1.
gw_hook(_) :- gw_deep(60).
gw_deep(0) :- !.
gw_deep(N) :- M is N-1, gw_deep(M), true.
gd3(R) :- prolog_listen(frame_finished, gw_hook), gp3(R), prolog_unlisten(frame_finished, gw_hook).
gp3(R) :- prolog_current_frame(F), prolog_frame_attribute(F, level, _), gwide(f(a), $(join(1:_FW_GAP_N, ", ")), R).
gwide(A, $(join(("V$i" for i in 1:_FW_GAP_N), ", ")), R) :-
    ( A == f(a), [$(join(("V$i" for i in 1:_FW_GAP_N), ", "))] == [$(join(1:_FW_GAP_N, ", "))] -> R = ok ; R = bad ).
"""

"Call `goal(…, X)`, the integers `ints` before the variable, to its first answer; `check(ld, qid)` reads the open query."
function _fw_gap_first(check, gd, ld, goal::String, ints::Int...)
    n = length(ints) + 1
    proc = LK.isCurrentProcedure(sym_key(_fws(goal)), n, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, n)
    for (i, v) in enumerate(ints)
        LK.PL_put_integer_api(ld, a + i - 1, v)
    end
    LK.putSlotValue!(ld, a + n, mk_var(_FW, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    check(ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return nothing
end

function _fw_gap_load(hidden::Bool)
    text = _FW_GAP_PROGRAM
    if hidden
        for head in ("gh(_,_)", "gl(_)", "gt4(_,_)")
            text *= ":- '\$set_predicate_attribute'($head, hide_childs, true).\n"
        end
    end
    f = joinpath(mktempdir(), "framewatch_gap.pl")
    write(f, text)
    gd, ld, st = _fw_load(f)
    @test st == "ok"
    return gd, ld
end

@testset "a last call: FR_HIDE_CHILDS by I_DEPART, I_LCALL, I_TCALL (pl-vmi.c:2135-2136, 2635-2636, 2649-2650 at af9e2e7e)" begin
    for hidden in (true, false)
        gd, ld = _fw_gap_load(hidden)
        for (goal, ints, name, arity) in
            (("gd6", (), "gh", 2), ("gl4", (), "gl", 1), ("gt4", (2,), "gt4", 2))
            def =
                LK.isCurrentProcedure(
                    sym_key(_fws(name)), arity, LK.MODULE_user(gd)
                ).definition
            _fw_gap_first(gd, ld, goal, ints...) do ld, qid
                frames = [
                    ld.frames[i] for i in eachindex(ld.frames) if
                    isassigned(ld.frames, i) && ld.frames[i].predicate === def
                ]
                @test !isempty(frames)
                # gt4 keeps one frame for its recursion, so every frame of the predicate is a reused one
                @test all(fr -> ((fr.flags & LK.FR_HIDE_CHILDS) != 0) == hidden, frames)
            end
        end
    end
end

@testset "a last call of a watched frame leaves the query's next_environment at 0 (pl-vmi.c:2120 at af9e2e7e)" begin
    gd, ld = _fw_gap_load(false)
    _fw_gap_first(gd, ld, "gd5") do ld, qid
        @test ld.queries[LK.QueryFromQid(ld, qid)].next_environment == 0
    end
end

@testset "a last call of a watched frame keeps its arguments under the exit hook's frames (pl-vmi.c:2115 at af9e2e7e)" begin
    gd, ld = _fw_gap_load(false)
    @test _fw_ask(gd, ld, "gd3") ==
        "gd3 $(_fw_enc(mk_expr(_FW, _FW[_fws("gd3"), _fws("ok")])))"
end

# S13OWED8, FW-H4 (white-box; pl-vmi.c tcall_watched at af9e2e7e: `if ( ison(DEF, HIDE_CHILDS) ) setLocal(FR, FR_HIDE_CHILDS)`). No Prolog
# predicate reads the flag there, so the row reads it on the frame, which the choice point of fwh_two keeps: the clause `fwh(1, F)` marks its own frame
# watched (prolog_frame_attribute/3), turns hide_childs on for fwh/2 and makes its last call (I_TCALL); `fwh(0, F)` runs in the same frame and names it.
# The call of fwh_two is followed by `true`: as a last call it would reuse the frame for fwh_two, whose flags the row would then read.
@testset "tcall_watched sets FR_HIDE_CHILDS for a hide_childs predicate (S13OWED8 FW-H4)" begin
    f = joinpath(mktempdir(), "fwh.pl")
    write(
        f,
        raw"""
        fwh(1, F) :- prolog_current_frame(F0), prolog_frame_attribute(F0, level, _),
            '$set_predicate_attribute'(fwh(_, _), hide_childs, true), fwh(0, F).
        fwh(0, F) :- prolog_current_frame(F), fwh_two, true.
        fwh_two.
        fwh_two.
        fwh_run(F) :- '$set_predicate_attribute'(fwh(_, _), hide_childs, false), fwh(1, F).
        """
    )
    gd, ld, st = _fw_load(f)
    @test st == "ok"
    proc = LK.isCurrentProcedure(sym_key(_fws("fwh_run")), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, a)
    @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_TRUE
    ok, fr = LK.PL_get_frame(ld, a)
    @test ok && fr > 0
    @test (ld.frames[fr].flags & LK.FR_HIDE_CHILDS) != 0
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
end

# The answer is swipl 11.1.0's: the three slots are variables. `fwa_junk` leaves a(1)..f(6) where `fwa_p`'s frame stands.
const _FWA_PROGRAM = """
fwa_use(_, _, _, _, _, _).
fwa_junk :- fwa_j(a(1), b(2), c(3), d(4), e(5), f(6)).
fwa_j(A, B, C, D, E, F) :- fwa_use(A, B, C, D, E, F).
fwa_child(R) :-
    prolog_current_frame(F), prolog_frame_attribute(F, parent, P),
    findall(V, ( member(N, [2, 3, 4]), prolog_frame_attribute(P, argument(N), W),
                 ( var(W) -> V = var ; V = W ) ), R).
fwa_p(R) :- fwa_child(R), A = 1, B = 2, C = 3, fwa_use(R, A, B, C, x, y).
fwa_t(R) :- fwa_junk, fwa_p(R).
"""

@testset "prolog_frame_attribute/3 parent clears the parent frame's uninitialised variables (pl-trace.c clear_frame_vars)" begin
    f = joinpath(mktempdir(), "framewatch_parent.pl")
    write(f, _FWA_PROGRAM)
    gd, ld, st = _fw_load(f)
    @test st == "ok"
    var = mk_sym(_FW, :var)
    want = mk_expr(
        _FW,
        _FW[
            _fws("t"),
            mk_expr(
                _FW,
                _FW[
                    _fws("[|]"),
                    var,
                    mk_expr(
                        _FW,
                        _FW[
                            _fws("[|]"),
                            var,
                            mk_expr(_FW, _FW[_fws("[|]"), var, mk_nil(_FW)])
                        ]
                    )
                ]
            )
        ]
    )
    @test _fw_ask(gd, ld, "fwa_t", "t") == "t " * _fw_enc(want)
end
