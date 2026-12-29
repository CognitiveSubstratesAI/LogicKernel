% S13FIXD2: answers of small programs of the core language that differed from swipl 11.1.0's (the comparison S13DIFF2).
% Each row answers a term, printed on one line by print/1 with quotes. The rows run in order.

% ---- a01, a02: the key of an integer beyond 64 bits holds its sign: no choice point is left (pl-gmp.c bignum_index)
big(9223372036854775807, 0).
big(-1152921504606846977, 1).
big(-9223372036854775808, 2).
big(9223372036854775808, 3).
big(-9223372036854775809, 4).
big(18446744073709551615, 5).
big(-1, 6).
big(-18446744073709551611, 7).
big(5, 8).
big(18446744073709551621, 9).
big(-36893488147419103227, 10).
% a negative integer a float holds exactly, and the integer of 64 bits with that float's bits
big(-18446744073709551616, 11).
big(-4327959241903046656, 12).

big2(_, 9223372036854775807, 0).
big2(_, -9223372036854775808, 1).
big2(_, 1152921504606846976, 2).
big2(_, 9223372036854775808, 3).

det(G, D) :- call_cleanup(G, E = true), ( E == true -> D = det ; D = nondet ).

:- discontiguous row/2.
row(a01, L) :-
    findall(K, big(K, _), Ks),
    findall(I-D, ( member(K, Ks), once(det(big(K, I), D)) ), L).
row(a02, L) :-
    findall(I-D, ( member(K, [9223372036854775807, -9223372036854775808, 9223372036854775808]), once(det(big2(_, K, I), D)) ), L).

% ---- b01: a rational the reader makes a float is rounded as float_rounding says (pl-arith.c check_mpq in the hardware's mode)
row(b01, L) :-
    findall(M-Vs, ( member(M, [to_nearest, to_positive, to_negative, to_zero]), rounded(M, ["2r3", "-2r3", "1r3", "5r7", "100000000000000000000000r3"], Vs) ), L).

rounded(M, Texts, Vs) :-
    current_prolog_flag(float_rounding, M0),
    setup_call_cleanup(
        ( set_prolog_flag(max_rational_size_action, float), set_prolog_flag(max_rational_size, 10), set_prolog_flag(float_rounding, M) ),
        findall(V, ( member(T, Texts), term_string(V, T) ), Vs),
        ( set_prolog_flag(float_rounding, M0), set_prolog_flag(max_rational_size, infinite), set_prolog_flag(max_rational_size_action, error) )).

% ---- c01 to c03: the frame of a resumed continuation lies behind its clause reference (pl-cont.c push_continuation)
above(D) :- prolog_current_frame(F), prolog_frame_attribute(F, parent, P), prolog_frame_attribute(P, parent, Q), D is P-Q.
one(D) :- shift(a), above(D), true.
two(D, E) :- one(D), above(E), true.

row(c01, D) :- reset(one(D), a, K), call(K).
row(c02, D-E) :- reset(two(D, E), a, K), call(K).
row(c03, C) :-                                     % a choice point above it
    reset(chp(F, C1), a, K), call(K), C is C1-F.
chp(F, C) :- shift(a), prolog_current_frame(F0), prolog_frame_attribute(F0, parent, F), member(_, [1,2]), prolog_current_choice(C), true.

% ---- d01: the context of an undefined procedure that was abolished
row(d01, L) :- abolish_rows(L).

abolish_rows([C1, C2]) :-
    file("fixd2ma.pl", ":- module(fixd2ma, [p/1]).\np(ma1). p(ma2).\n"), use_module(fixd2ma),
    abolish(fixd2ma:p/1),
    where(( fixd2n1:import(fixd2ma:p/1), fixd2n1:p(_) ), C1),
    garbage_collect_clauses,
    where(( fixd2n2:import(fixd2ma:p/1), fixd2n2:p(_) ), C2).

where(G, C) :- catch(call_cleanup(G, true), error(_, context(C, _)), true).

file(F, Text) :- setup_call_cleanup(open(F, write, S), write(S, Text), close(S)).

% ---- e01 to e03: a predicate that is running while its file is loaded again
v1(":- module(fixd2rf, [c/1, a/1]).\na(2).\na(1).\na(X) :- b(X).\nb(X) :- X = 1.\nc(0).\nd(2).\n").
v2(":- module(fixd2rf, [b/1, d/1, c/1]).\na(9).\na(X) :- b(X).\nb(9).\nc(1).\nd(3).\n").
v3(":- module(fixd2rf, [b/1, d/1, c/1]).\na(X) :- b(X).\nb(9).\nb(8).\nc(1).\nd(3).\n").

again(V, L) :-
    v1(T1), file("fixd2rf.pl", T1), load_files(fixd2rf, []),
    call(V, T2),
    findall(X, ( fixd2rf:a(X), file("fixd2rf.pl", T2), load_files(fixd2rf, []) ), L).

row(e01, L) :- again(v2, L).
row(e02, L) :- again(v3, L).
row(e03, L) :- again(v1, L).

% ---- how a row is answered
answer(Id, S) :-
    ( catch(row(Id, T), E, T = raised(E)) -> true ; T = failed ),
    format(string(S), "~W", [T, [quoted(true), numbervars(true)]]).

answer_atom(I, A) :- answer(I, S), atom_string(A, S).

go :- forall(clause(row(I, _), _), ( answer(I, S), format("~w ~w~n", [I, S]) )).
