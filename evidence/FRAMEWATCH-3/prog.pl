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
