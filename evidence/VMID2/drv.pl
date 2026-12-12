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
vp_case(G-none) :- !, ( catch(G, _, fail) -> S = true ; S = false ), vp_line(G, none, S).
vp_case(G-P) :- ( catch('$profile'(G, cputime, P, 1000.0), _, fail) -> S = true ; S = false ), vp_line(G, P, S).
vp_line(G, P, S) :- vp_report(Rs), format("~w ~w ~w ", [G, P, S]), enc(Rs), nl.
vp_run(File, Cases) :-
    catch(( consult(File), St = ok ), E, St = exc(E)),
    ( St == ok -> writeln(ok) ; St = exc(B), write('exc '), enc(B), nl ),
    forall(member(C, Cases), vp_case(C)).
