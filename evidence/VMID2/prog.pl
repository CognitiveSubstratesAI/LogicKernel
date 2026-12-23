:- set_prolog_flag(determinism_error, silent).
:- det(p_dd/1).
p_b(1).
p_b(2).
p_b(3).
p_c(2).
p_c(3).
p_d(3).
p_a(X) :- p_b(X), p_c(X).
p_det(X) :- p_c(X).
p_dd(X) :- p_b(X).
p_cnt([], z).
p_cnt([_|T], s(N)) :- p_cnt(T, N).
p_imp_user(X) :- p_imp(X).
p_imp2_user(X) :- p_imp2(X).
pm:p_imp(1).
pm:p_imp2(1).
:- delete_import_module(pm, user), add_import_module(user, pm, end).
p_m1 :- p_a(_), fail.
p_m1.
p_m2 :- p_det(2), p_det(3).
p_m3 :- p_cnt([a, b, c, d], _).
p_m4 :- G = (p_b(X), p_c(X)), call(G), p_d(X).
p_m5 :- p_imp_user(_).
p_m6 :- p_dd(X), p_d(X).
p_m7 :- setup_call_cleanup(true, p_det(2), true), p_det(3).
p_m8 :- with_output_to(string(_), p_det(2)), p_det(3).
p_after :- p_imp2_user(_).
vp_pis([p_m1/0, p_m2/0, p_m3/0, p_m4/0, p_m5/0, p_m6/0, p_m7/0, p_m8/0, p_a/1, p_b/1, p_c/1, p_d/1, p_det/1, p_dd/1,
        p_cnt/2, p_imp_user/1, p_imp/1, p_imp2_user/1, p_imp2/1]).
vp_keep(W) :- atom(W), !.
vp_keep(_:N/_) :- atom(N), ( sub_atom(N, 0, _, _, p_) ; N == '$c_call_prolog' ), !.
vp_rel(L, Rs) :- findall(r(W, C, Rd, E), ( member(node(W, _, _, _, C, Rd, E), L), vp_keep(W) ), Rs).
vp_row(PI, R) :-
    (   '$prof_procedure_data'(PI, _, _, C, Rd, E, Ls, Es)
    ->  vp_rel(Ls, Callers), vp_rel(Es, Callees), R = d(C, Rd, E, Callers, Callees)
    ;   R = none
    ).
vp_report(Rs) :- vp_pis(Ps), findall(R, ( member(PI, Ps), vp_row(PI, R) ), Rs).
