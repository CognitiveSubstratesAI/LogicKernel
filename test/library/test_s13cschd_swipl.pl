% The rows of test_s13cschd_swipl.jl: library(sched) (packages/clib/sched.c) and what library(desktop) does with no
% display and no network. ONE program on both sides. setpriority/3 only sets the priority the process has already.
:- use_module(library(sched)).
:- use_module(library(desktop)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% getpriority/3
t(t01, L) :- r(( getpriority(process, 0, P), integer(P) ), ok, L).
t(t02, L) :- r(( getpriority(pgrp, 0, P), integer(P) ), ok, L).
t(t03, L) :- r(( getpriority(user, 0, P), integer(P) ), ok, L).
t(t04, L) :- r(getpriority(process, 0, 999), x, L).
t(t05, L) :- r(getpriority(nobody, 0, _), x, L).
t(t06, L) :- r(getpriority(_, 0, _), x, L).
t(t07, L) :- r(getpriority(1, 0, _), x, L).
t(t08, L) :- r(getpriority(process, abc, _), x, L).
t(t09, L) :- r(getpriority(process, 100000000000, _), x, L).
t(t10, L) :- r(getpriority(process, 2147483647, _), x, L).
t(t11, L) :- r(getpriority(pgrp, 2147483647, _), x, L).
t(t12, L) :- r(getpriority(user, 2147483646, _), x, L).
% setpriority/3
t(t13, L) :- r(( getpriority(process, 0, P), setpriority(process, 0, P), getpriority(process, 0, P) ), ok, L).
t(t14, L) :- r(setpriority(nobody, 0, 0), x, L).
t(t15, L) :- r(setpriority(process, abc, 0), x, L).
t(t16, L) :- r(setpriority(process, 0, abc), x, L).
t(t17, L) :- r(setpriority(process, 2147483647, 5), x, L).
% pid 1 belongs to root: refused to any other user
t(t18, L) :- r(setpriority(process, 1, 0), x, L).
% library(desktop): errors before any opener runs, then openers that need no display
t(t19, L) :- r(desktop_open('no/such/lk_file.txt'), x, L).
t(t20, L) :- r(desktop_open('no/such/lk_*.txt', []), x, L).
t(t21, L) :- r(desktop_open('.', [opener('no-such-opener-4711')]), x, L).
t(t22, L) :- r(desktop_open('.', [opener(true), wait(true)]), ok, L).
t(t23, L) :- r(desktop_open('https://www.swi-prolog.org', [opener(true-[]), wait(true)]), ok, L).
t(t24, L) :- r(desktop_open(_), x, L).
t(t25, L) :- r(desktop_open(f(x)), x, L).
% the path of the program is the machine's: only the status is printed
t(t26, L) :- r(catch(desktop_open('.', [opener(false), wait(true)]), error(process_error(_, S), _), true), S, L).
