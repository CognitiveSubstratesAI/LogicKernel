% S13YLD: engine_yield/1 (pl-vmi.c I_YIELD and the resume of pl-wam.c PL_next_solution). Loaded by test_s13yld_swipl.jl and by
% swipl: run(File) writes the log to File. The log: row(Id), then one line per result of engine_next/2 or engine_post/3:
% the(Term), no, or raised(Ball) with the context of error/2 left out and the handle of a gone engine left out.

% library(lists)'s two, defined here: the kernel's database of this test has no library to autoload from.
member(X, [Y|Ys]) :- member_(Ys, X, Y).

member_(_, X, X).
member_([Y|Ys], X, _) :- member_(Ys, X, Y).

numlist(H, H, [H]) :- !.
numlist(L, H, [L|T]) :- L < H, L1 is L+1, numlist(L1, H, T).

n(E, R) :-
    (   catch(engine_next(E, X), B, true)
    ->  answer(B, X, R)
    ;   R = no
    ).

p(E, T, R) :-
    (   catch(engine_post(E, T, X), B, true)
    ->  answer(B, X, R)
    ;   R = no
    ).

answer(B, X, R) :- var(B), !, R = the(X).
answer(error(F0, _), _, raised(F)) :- !, formal(F0, F).
answer(B, _, raised(B)).

formal(existence_error(engine, _), existence_error(engine)) :- !.
formal(F, F).

nexts(0, _, []) :- !.
nexts(N, E, [R|Rs]) :-
    n(E, R),
    M is N-1,
    nexts(M, E, Rs).

% the first N results of engine_next/2 of a new engine
drive(N, T, G, L) :-
    engine_create(T, G, E),
    nexts(N, E, L).

acc(Sum0, S) :-
    engine_yield(Sum0),
    engine_fetch(X),
    (   X == stop
    ->  S = Sum0
    ;   Sum is Sum0+X,
        acc(Sum, S)
    ).

row(1, L) :-
    drive(4, R, (engine_yield(a), engine_yield(b), R = c), L).
row(2, L) :-
    drive(7, X, (member(X, [1,2,3]), engine_yield(y(X))), L).
row(3, L) :-
    drive(3, T, (T0 = f(X,Y,X,Z), engine_yield(T0), X = 1, engine_yield(T0-Y-Z), T = done(X)), L).
row(4, [R0, R1, R2, R3, R4]) :-
    engine_create(S, acc(0, S), E),
    n(E, R0),
    p(E, 5, R1),
    p(E, 7, R2),
    p(E, stop, R3),
    n(E, R4).
row(5, L) :-
    drive(2, R, catch((engine_yield(a), throw(oops)), oops, R = caught), L).
row(6, L) :-
    drive(3, R, (engine_yield(a), R = b, throw(oops)), L).
row(7, L) :-
    drive(4, Xs, findall(X, (member(X, [1,2]), engine_yield(in(X))), Xs), L).
row(8, L) :-
    flag(s13yld_cleanup, _, 0),
    drive(3, X-C,
          (   setup_call_cleanup(true, (engine_yield(s), X = done), flag(s13yld_cleanup, N, N+1)),
              flag(s13yld_cleanup, C, C)
          ),
          L).
row(9, L) :-
    drive(3, x, (engine_yield(a), fail), L).
row(10, L) :-
    drive(4, Len,
          (   numlist(1, 50, L0), engine_yield(L0), garbage_collect, engine_yield(L0), length(L0, Len) ),
          L).
row(11, L) :-
    drive(2, x, engine_yield(t("abc", 1.5, 123456789012345678901234567890, -2.0e300)), L).
row(12, L) :-
    drive(1, x, '$engines':'$engine_yield'(t, foo), L).
row(13, [R]) :-
    catch(engine_yield(a), error(F, _), true),
    R = raised(F).
row(14, [R0, R1]) :-
    engine_create(x, (engine_yield(a), engine_yield(b)), E),
    n(E, R0),
    engine_destroy(E),
    n(E, R1).
row(15, L) :-
    drive(3, R,
          (   engine_yield(a), catch(engine_fetch(X), error(F, _), true), F =.. [Name|_], R = got(X, Name) ),
          L).

log_row(S, Id) :-
    format(S, "row(~w)~n", [Id]),
    (   catch(row(Id, L), B, true)
    ->  (   var(B) -> log_lines(S, L) ; format(S, "row_raised~n", []) )
    ;   format(S, "row_failed~n", [])
    ).

log_lines(_, []).
log_lines(S, [R|Rs]) :-
    \+ \+ ( numbervars(R, 0, _), format(S, "~q~n", [R]) ),
    log_lines(S, Rs).

log_rows(_, []).
log_rows(S, [I|Is]) :-
    log_row(S, I),
    log_rows(S, Is).

run(File) :-
    open(File, write, S),
    log_rows(S, [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15]),
    close(S).
