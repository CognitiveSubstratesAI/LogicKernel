:- dynamic b1/1.
b1(_) :- true.
b2(X) :- foo(X), bar.
b3(X, Y) :- X = f(Y), Y == 1, !.
b4(X) :- X > 1, Y is X + 1, call(Y).
b5(a).
foo(_). bar.
pcs(G, L) :- clause(G, _, Ref), findall(S-E, '$break_pc'(Ref, S, E), L).
t(G) :- ( pcs(G, L) -> writeq(G-L) ; writeq(G-failed) ), nl.
:- t(b1(_)), t(b2(_)), t(b3(_,_)), t(b4(_)), t(b5(_)),
   clause(b2(_), _, R),
   '$break_pc'(R, S0, E0), writeq(first(S0,E0)), nl,
   catch('$break_pc'(notref, _, _), error(Er,_), (writeq(Er), nl)),
   ( '$break_pc'(R, 0, E1) -> writeq(e1(E1)) ; writeq(none0) ), nl,
   ( '$break_pc'(R, 99, _) -> writeq(yes99) ; writeq(no99) ), nl.
:- halt.
