% The rows of test_s13cproc_swipl.jl: library(process)'s predicates (packages/clib/process.c). ONE program on both
% sides. Every child is /bin/sh, /bin/cat or a small system program; no row prints a pid or the environment.
:- use_module(library(process)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% run Exe and collect what it writes on stdout
out(Exe, Args, Opts, S) :-
    process_create(Exe, Args, [stdout(pipe(O))|Opts]),
    read_string(O, _, S), close(O).
sh(Script, S) :- out('/bin/sh', ['-c', Script], [], S).
waited(Exe, Args, Opts, St) :-
    process_create(Exe, Args, [process(P)|Opts]), process_wait(P, St).

t(t01, L) :- r(process_create('/bin/true', [], []), ok, L).
t(t02, L) :- r(process_create('/bin/false', [], []), x, L).
t(t03, L) :- r(process_create('/bin/sh', ['-c', 'kill -9 $$'], []), x, L).
t(t04, L) :- r(waited('/bin/sh', ['-c', 'exit 3'], [], S), S, L).
t(t05, L) :- r(out('/bin/echo', [a, 1, 2.5, "s t"], [], S), S, L).
t(t06, L) :- r(out('/bin/pwd', [], [cwd('/usr')], S), S, L).
t(t07, L) :- r(process_create('/bin/true', [], [cwd('/nonexistent_x')]), x, L).
t(t08, L) :- r(out('/usr/bin/env', [], [env(['A'=1, 'B'=x])], S), S, L).
t(t09, L) :- r(out('/bin/sh', ['-c', 'echo $A-${HOME:+set}'], [environment(['A'=1])], S), S, L).
t(t10, L) :- r(process_create('/bin/true', [], [env(['A'=1]), environment(['B'=2])]), x, L).
t(t11, L) :- r(process_create('/bin/true', [], [priority(30)]), x, L).
t(t12, L) :- r(process_create('/bin/true', [], [foo(1)]), x, L).
t(t13, L) :- r(process_create('/bin/true', [], [stdin(foo)]), x, L).
t(t14, L) :- r(process_create('/bin/true', [], [stdin(f(x))]), x, L).
t(t15, L) :- r(process_create('/bin/true', [], [stdout(pipe(a))]), x, L).
t(t16, L) :- r(process_create('/bin/true', [], [stdout(pipe(_, [foo(1)]))]), x, L).
t(t17, L) :- r(process_create('/bin/true', [], [stdout(pipe(_, [type(x)]))]), x, L).
t(t18, L) :- r(process_create('/bin/true', [f(x)], []), x, L).
t(t19, L) :- r(process_create('/etc/hostname', [], []), x, L).
t(t20, L) :- r(sh('grep ^SigBlk /proc/self/status | tr -d "\\t0"', S), S, L).
t(t21, L) :- r(( process_create('/bin/sh', ['-c', 'echo out; echo err >&2'], [stdout(pipe(O)), stderr(pipe(O))]), read_string(O, _, S), close(O) ), S, L).
t(t22, L) :- r(( process_create('/bin/sh', ['-c', 'echo err >&2'], [stderr(pipe(E)), process(P)]), read_string(E, _, S), close(E), process_wait(P, W) ), S-W, L).
t(t23, L) :- r(( process_create('/bin/false', [], [stdout(pipe(O))]), read_string(O, _, _), close(O) ), x, L).
t(t24, L) :- r(( process_create('/bin/cat', [], [stdin(pipe(I)), stdout(pipe(O)), process(P)]), format(I, "hi~n", []), close(I), read_string(O, _, S), close(O), process_wait(P, W) ), S-W, L).
t(t25, L) :- r(( process_create('/bin/cat', [], [stdin(pipe(I)), stdout(pipe(O))]), format(I, "two~n", []), close(I), read_string(O, _, S), close(O) ), S, L).
t(t26, L) :- r(( process_create('/bin/echo', ['h\x2603\'], [stdout(pipe(O, [encoding(utf8)]))]), read_string(O, _, S), close(O) ), S, L).
t(t27, L) :- r(( open('/dev/null', read, H), out('/bin/cat', [], [stdin(stream(H))], S), close(H) ), S, L).
t(t28, L) :- r(process_create('/bin/true', [], [stdin(null), stdout(null), stderr(std)]), ok, L).
t(t29, L) :- r(( process_create('/bin/sleep', ['10'], [process(P)]), process_wait(P, S1, [timeout(0)]), process_kill(P), process_wait(P, S2, [release(true)]) ), S1-S2, L).
t(t30, L) :- r(( process_create('/bin/sleep', ['10'], [process(P)]), process_kill(P, kill), process_wait(P, S) ), S, L).
t(t31, L) :- r(( process_create('/bin/sh', ['-c', 'read a b c d e f rest < /proc/$$/stat; echo $((e==$$)) $((f==$$))'], [detached(true), stdout(pipe(O)), process(P)]), read_string(O, _, S), close(O), process_wait(P, _) ), S, L).
% t32: the child says `ok` once it runs in its own group, so the group exists when the signal is sent
t(t32, L) :- r(( process_create('/bin/sh', ['-c', 'echo ok; exec sleep 5'], [detached(true), stdout(pipe(O)), process(P)]), get_char(O, A), get_char(O, B), process_group_kill(P, term), process_wait(P, W), close(O) ), A-B-W, L).
t(t33, L) :- r(process_create('/bin/true', [], [detached(true)]), ok, L).
t(t34, L) :- r(process_wait(999999, _), x, L).
t(t35, L) :- r(process_wait(-1, _), x, L).
t(t36, L) :- r(process_wait(a, _), x, L).
t(t37, L) :- r(process_wait(1, _, [release(false)]), x, L).
t(t38, L) :- r(process_wait(1, _, [timeout(a)]), x, L).
t(t39, L) :- r(process_kill(999999), x, L).
t(t40, L) :- r(process_kill(999999, foo), x, L).
t(t41, L) :- r(process_kill(1, term), x, L).
t(t42, L) :- r(process_group_kill(999999, term), x, L).
t(t43, L) :- r(process_set_method(x), x, L).
t(t44, L) :- r(( process_set_method(fork), process_create('/bin/true', [], []), process_set_method(spawn) ), ok, L).
% t45: is_process/1 is `integer(P), P > 0` (process.pl), so 999999 passes it as well: the answer is `no`
t(t45, L) :- r(( process_id(Me), is_process(Me), \+ is_process(999999) ), ok, L).

% a program the kernel loads for the rows whose answer differs (test_s13cproc_swipl.jl): Exe is made by the test
u(Exe, L) :- process_set_method(fork), r(( process_create(Exe, [], [process(P)]), process_wait(P, W) ), W, L),
    process_set_method(spawn).
