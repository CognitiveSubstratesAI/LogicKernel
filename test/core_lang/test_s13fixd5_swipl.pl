% S13FIXD5: answers of small programs with threads, engines and full stacks that differed from swipl 11.1.0's (the comparison S13DIFF5).
% Each row answers a term, printed on one line by print/1 with quotes. The rows run in order.

:- discontiguous row/2.

% ---- a01 to a03: strings fill the global stack: the error has its room, also the second time (pl-alloc.c outOfStack)
small(G) :-
    current_prolog_flag(stack_limit, L0),
    setup_call_cleanup(set_prolog_flag(stack_limit, 1000000), G, set_prolog_flag(stack_limit, L0)).

strings(L) :- strings2(L), is_list(L).
strings2([H|T]) :- format(string(H), '~txx~1000000|', []), strings2(T).

cells(X) :- cells(s(X)).

ball(G, B) :- catch(( G, B = none ), E, ( E = error(B, C), ( is_dict(C) -> true ; B = no_dict(C) ) )).

row(a01, [B1, B2]) :- small(( ball(strings(_), B1), ball(strings(_), B2) )).
row(a02, [B1, B2]) :- small(( ball(strings(_), B1), ball(cells(_), B2) )).
row(a03, B) :-
    thread_create(( small(ball(strings(_), B0)), thread_exit(B0) ), T, []), thread_join(T, B).

% ---- how a row is answered
answer(Id, S) :-
    ( catch(row(Id, T), E, T = raised(E)) -> true ; T = failed ),
    format(string(S), "~W", [T, [quoted(true), numbervars(true)]]).

answer_atom(I, A) :- answer(I, S), atom_string(A, S).

go :- forall(clause(row(I, _), _), ( answer(I, S), format("~w ~w~n", [I, S]) )).
