% ORIGINAL: S13FIXD3: rows where the comparison with swipl 11.1.0 (goals over reading, writing, messages and the libraries) found our kernel different.
% `go` prints every row: that is how test_s13fixd3_swipl.out is made (af9e2e7e: swipl -q -f none -F none -g go,halt test_s13fixd3_swipl.pl).
:- discontiguous row/2.

% format/2: an integer past the tagged range (2^55) is a big integer (pl-gmp.h get_rational) and is printed exactly
big(X) :- member(X, [36028797018963967, 36028797018963968, 36028797018963969, -36028797018963968, -36028797018963969, 9223372036854775807, -9223372036854775808]).
row(f01, S) :- findall(A, ( big(X), format(atom(A), '~0f', [X]) ), S).
row(f02, S) :- findall(A, ( big(X), format(atom(A), '~20e', [X]) ), S).
row(f03, S) :- findall(A, ( big(X), format(atom(A), '~20g', [X]) ), S).
row(f04, S) :- findall(A, ( big(X), format(atom(A), '~h', [X]) ), S).
row(f05, S) :- findall(A, ( member(X, [36028797018963967+2, 2**70+1]), format(atom(A), '~0f', [X]) ), S).

answer_atom(Id, A) :- catch(( row(Id, S) -> true ; S = failed ), error(E, _), S = raised(E)), format(atom(A), '~q', [S]).
go :- forall(clause(row(Id, _), _), ( answer_atom(Id, A), format('~w ~w~n', [Id, A]) )).
