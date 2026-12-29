% ORIGINAL: one small call of each program of vendor/swipl-bench, printed (S13FOLD2). test_s13fold2_bench_swipl.out is swipl 11.1.0's output:
%   swipl -q -f none -F none -g go -t halt test_s13fold2_bench_swipl.pl -- vendor/swipl-bench
% The programs are loaded as run.pl loads them, each in a module of its name.

:- use_module(library(lists)).

go :-
    current_prolog_flag(argv, [Dir|_]),
    forall(answer(Program, Var, Goal), show(Dir, Program, Var, Goal)).

show(Dir, Program, Var, Goal) :-
    atomic_list_concat([Dir, /, programs, /, Program], File),
    style_check(-singleton),
    load_files(Program:File, []),
    findall(Var, Program:Goal, Answers),
    ( Program:top -> Top = true ; Top = false ),
    format("~w: ~q top ~w~n", [Program, Answers, Top]).

answer(derive,       R, d((x+1)*(^(x,2)+2), x, R)).
answer(det,          S, slist([1,2,3], 0, S)).
answer(divide10,     R, d((x/x)/x, x, R)).
answer(eval,         V, ( add(10, E), V is E )).
answer(fib,          F, fib(100, F)).
answer(log10,        R, d(log(log(x)), x, R)).
answer(moded_path,   T, ( path(a, e, T), ok_path(T) )).
answer(nreverse,     L, nreverse([1,2,3,4,5], L)).
answer(ops8,         R, d((x+1)*(^(x,3)+3), x, R)).
answer(qsort,        L, qsort([27,74,17,33,94,18,46], L, [])).
answer(queens_clpfd, L, once(n_queens(8, L))).
answer(query,        Q, query(Q)).
answer(serialise,    L, ( atom_codes('ABLE WAS I ERE', Cs), serialise(Cs, L) )).
answer(sieve,        P, ( clean, primes(50), prime(P) )).
answer(times10,      R, d((x*x)*x, x, R)).
