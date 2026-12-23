:- dynamic ca/1, cu/1, cf/1, cr/1, bk_log/1.
cb(_).
cc.
ca(X) :- cb(X), cc.
cu(X) :- X = f(Y), cb(Y).
cf(a).
bk_cb(Act, _Ref, Off) :- assertz(bk_log(Act-Off)).
bk_get(L) :- findall(X, bk_log(X), L).
bk_cur(Ref, Os) :- findall(O, '$current_break'(Ref, O), L), msort(L, Os).
bk_all(N) :- findall(x, '$current_break'(_, _), L), length(L, N).
bk_one(H, Ref) :- clause(H, _, Ref).
bk_err(Ref, existence_error(T, break(R0, O)), existence_error(T, break(S, O))) :- !, bk_same(Ref, R0, S).
bk_err(Ref, permission_error(A, T, break(R0, O)), permission_error(A, T, break(S, O))) :- !, bk_same(Ref, R0, S).
bk_err(_, E, E).
bk_same(Ref, R0, S) :- ( Ref == R0 -> S = same ; S = other ).
bk_try(Ref, G, R) :-
    catch(( G -> R = true ; R = false ), error(E, _), ( bk_err(Ref, E, N), R = raised(N) )).
bk_clear :-
    prolog_unlisten(break, bk_cb),
    findall(R-O, '$current_break'(R, O), L),
    forall(member(R-O, L), catch('$break_at'(R, O, false), _, true)),
    retractall(bk_log(_)),
    retractall(cr(_)).
t_b07(R) :- catch((bk_clear, bk_one(ca(_), Ref), bk_try(Ref, '$break_at'(Ref, -1, true), R1), bk_try(Ref, '$break_at'(Ref, foo, true), R2), bk_try(Ref, '$break_at'(Ref, _, true), R3), bk_try(Ref, '$break_at'(Ref, 0, maybe), R4), bk_try(Ref, '$break_at'(Ref, 0, _), R5), bk_try(Ref, '$break_at'(Ref, foo, maybe), R6), R = [R1, R2, R3, R4, R5, R6]), error(SsuE, _), R = raised(SsuE)).
