% The rows of test_s13cunix_swipl.jl: library(unix)'s foreign predicates (packages/clib/unix.c). ONE program on both
% sides. No row forks, execs a program that exists, signals a process that can exist, or prints the environment.
:- use_module(library(unix)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

sh(C, P) :- process_create('/bin/sh', ['-c', C], [process(P)]).

% sysconf/1
t(t01, L) :- r(( sysconf(pagesize(N)), integer(N) ), N, L).
t(t02, L) :- r(( sysconf(clk_tck(N)), integer(N) ), N, L).
t(t03, L) :- r(( sysconf(nprocessors_onln(N)), N >= 1 ), ok, L).
t(t04, L) :- r(sysconf(no_such_name(_)), x, L).
t(t05, L) :- r(sysconf(pagesize), x, L).
t(t06, L) :- r(sysconf(1), x, L).
t(t07, L) :- r(sysconf(_), x, L).
t(t08, L) :- r(sysconf(pagesize(abc)), x, L).
% environ/1: only the variable this row sets is looked at
t(t09, L) :- r(( setenv('LK_S13CUNIX', 'v=1'), environ(E), memberchk('LK_S13CUNIX'=V, E) ), V, L).
t(t10, L) :- r(( setenv('LK_S13CUNIX', ''), environ(E), memberchk('LK_S13CUNIX'=V, E) ), V, L).
% prctl/1
t(t11, L) :- r(( prctl(set_dumpable(true)), prctl(get_dumpable(B)) ), B, L).
t(t12, L) :- r(prctl(no_such_option), x, L).
t(t13, L) :- r(prctl(1), x, L).
t(t14, L) :- r(prctl(set_dumpable(abc)), x, L).
t(t15, L) :- r(prctl(f(a, b, c, d, e)), x, L).
% exec/1: only calls that fail
t(t16, L) :- r(exec(1), x, L).
t(t17, L) :- r(exec(_), x, L).
t(t18, L) :- r(exec('/no_such_lk_program'(a, 1, "s")), x, L).
t(t19, L) :- r(exec(true(f(x))), x, L).
t(t20, L) :- r(exec(true(a, _)), x, L).
% kill/2
t(t21, L) :- r(kill(abc, term), x, L).
t(t22, L) :- r(kill(_, term), x, L).
t(t23, L) :- r(kill(2147483647, term), x, L).
t(t24, L) :- r(kill(2147483647, 99), x, L).
t(t25, L) :- r(kill(2147483647, no_such_signal), x, L).
% wait/2: pid 1 is never our child
t(t26, L) :- r(wait(-5, _), x, L).
t(t27, L) :- r(wait(abc, _), x, L).
t(t28, L) :- r(wait(1, _), x, L).
% pipe/2
t(t29, L) :- r(( pipe(R, W), format(W, "hello(world).~n", []), close(W), read(R, T), close(R) ), T, L).
t(t30, L) :- r(( pipe(R, W), close(W), read(R, T), close(R) ), T, L).
% dup/2, detach_IO/1: only calls that fail before they touch a descriptor
t(t31, L) :- r(dup(999999, 999998), x, L).
t(t32, L) :- r(dup(no_such_stream, 999998), x, L).
t(t33, L) :- r(detach_IO(no_such_stream), x, L).
% wait/2 of a child (S13DIVCLIB2)
t(t34, L) :- r(( sh('exit 3', P), wait(P, S) ), S, L).
t(t35, L) :- r(( sh('kill -9 $$', P), wait(P, S) ), S, L).
t(t36, L) :- r(( sh('exit 0', P), wait(P, S), catch(wait(P, _), error(E, _), true) ), S-E, L).
