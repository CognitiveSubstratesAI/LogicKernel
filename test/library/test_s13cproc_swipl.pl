% The rows of test_s13cproc_swipl.jl: library(process)'s predicates (packages/clib/process.c). ONE program on both
% sides. Every child is /bin/sh, /bin/cat or a small system program; no row prints a pid or the environment.
:- use_module(library(process)).

% G in a thread of its own: R is G and what it raised (S13DIVCLIB2)
:- dynamic res/1.
in_thread(G, R) :- thread_create(( catch(G, error(E, _), true), assertz(res(G-E)) ), Id), thread_join(Id, _), retract(res(R)).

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

% a start that fails in exec: the file passes the access check and names an interpreter that does not exist. The child
% prints the reason and ends with exit(1).
bad(F) :-
    tmp_file(bad, F), open(F, write, O), write(O, '#!/nonexistent_x\n'), close(O),
    process_create('/bin/chmod', ['755', F], []).
badly(Opts, W) :-
    bad(F),
    process_create(F, [], [stderr(pipe(E)), process(P)|Opts]),
    read_string(E, _, S), close(E), process_wait(P, W),
    string_concat(F, ": No such file or directory\n", S).
% run Goal with the user stream Alias on a file: what it wrote there
to(Alias, Goal, S) :-
    tmp_file(to, F), open(F, write, O),
    stream_property(Old, alias(Alias)),
    set_stream(O, alias(Alias)),
    call_cleanup(once(Goal), set_stream(Old, alias(Alias))),
    close(O),
    open(F, read, I), read_string(I, _, S), close(I).
t(t46, L) :- r(badly([], W), W, L).
t(t47, L) :- r(( process_set_method(vfork), badly([cwd('/')], W), process_set_method(spawn) ), W, L).
t(t48, L) :- r(( bad(F), catch(process_create(F, [], [stderr(null)]), error(process_error(F, W), _), true) ), W, L).
t(t49, L) :- r(( bad(F), process_create(F, [], [stderr(null), detached(true)]) ), ok, L).
% a standard stream of type `std` is the user stream of that name
t(t50, L) :- r(to(user_output, process_create('/bin/echo', [hi], []), S), S, L).
t(t51, L) :- r(to(user_error, process_create('/bin/sh', ['-c', 'echo hi >&2'], [cwd('/')]), S), S, L).
% priority(N) is read and has no effect
t(t52, L) :- r(( out('/usr/bin/nice', [], [], S0), out('/usr/bin/nice', [], [priority(5)], S), S == S0 ), ok, L).
% the last pipe is closed by another thread than the one that made the process: that thread gets the error (S13DIVCLIB2)
t(t53, L) :- r(( process_create('/bin/sh', ['-c', 'exit 3'], [stdout(pipe(O))]), in_thread(close(O), _-E) ), E, L).
% (it reads to the end first: in swipl the child asks for SIGTERM at the end of the thread that made it)
t(t54, L) :- r(( in_thread(( process_create('/bin/sh', ['-c', 'exit 4'], [stdout(pipe(O0))]), read_string(O0, _, _) ), ( _, read_string(O, _, _) )-_), catch(close(O), error(E, _), true) ), E, L).
% the control function of a process pipe is that of a file
t(t55, L) :- r(( process_create('/bin/cat', [], [stdin(pipe(I)), stdout(pipe(O))]), set_stream(I, encoding(utf8)), set_stream(O, encoding(utf8)), put_char(I, '\u20AC'), flush_output(I), get_char(O, C), stream_property(I, encoding(X)), ( stream_property(I, file_no(N)), N > 2 -> F = yes ; F = no ), close(I), close(O) ), C-X-F, L).
% the foreign predicates themselves, below library(process)'s checks (S13DIVCLIB4)
e(G, F) :- catch(( G, F0 = yes ), error(F0, _), true), !, nz(F0, F).
e(_, no).
% the length of a text with a zero code, not the text: the .out stays a text file
nz(representation_error(R), F) :- compound(R), R = nul_terminated_string(A), !, atom_length(A, N), F = nul_terminated_string-N.
nz(F, F).
es(Gs, Fs) :- findall(F, ( member(G, Gs), e(process:G, F) ), Fs).
pe(Os, Fs) :- findall(process_create(foo, O), member(O, Os), Gs), es(Gs, Fs).
po(Opts, S) :- process:process_create('/bin/sh'('-c', 'echo "$A-$B-${HOME:+h}"'), [stdout(pipe(O))|Opts]), read_string(O, _, S), close(O).
t(t56, L) :- r(pe([[env([a])], [env([a=b]), environment([c=d])], [env([a=f(x)])], [env(['a\000\b'=x])], [env([a='\000\'])], [env([a=b|c])], [env(_)], [env([_=b])], [env([]), environment([a|b])]], Fs), Fs, L).
t(t57, L) :- r(findall(S, ( member(O, [[env(['A'=1, 'B'="x=y"])], [environment(['A'=1, 'B'=2.5])], [environment([])], [env([]), environment(['A'=1])], [env([]), environment([])], [env(['A'=1, 'A'=2])]]), po(O, S) ), Ss), Ss, L).
t(t58, L) :- r(pe([[stdin(pipe(_, [a]))], [stdin(pipe(_, [type(1)]))], [stdin(pipe(_, [encoding(a)]))], [stdin(pipe(_, [encoding(_)]))], [stdin(pipe(_, a))], [stdin(_)], [stdin(stream(_))], [stdin(stream(a))]], Fs), Fs, L).
t(t59, L) :- r(es([process_create(1, []), process_create(_, []), process_create("foo", []), process_create(foo(f(x)), []), process_create(foo(_), [])], Fs), Fs, L).
t(t60, L) :- r(pe([[priority(20)], [priority(-21)], [priority(a)], [priority(99999999999)], [cwd(1)], [cwd(_)], [detached(7)], [bar(x)], [_], foo], Fs), Fs, L).
% a text with a zero code is no C string (10.1.21; before, it ended there); since 11.1.0 it is the kernel's error
t(t61, L) :- r(es([process_create('/bin/pwd', [cwd('/usr\000\x')]), process_create('/bin/echo\000\x'(a), []), process_create('/bin/echo'('a\000\b', c), []), process_create('/bin/echo'(a, "b\000\"), [])], Fs), Fs, L).
t(t62, L) :- r(es([process_wait(999999, _, [timeout(0)]), process_wait(999999, _, [timeout(infinite)]), process_wait(999999, _, [timeout(_)]), process_wait(999999, _, [release(a)]), process_wait(999999, _, [release(true), timeout(0.0)]), process_wait(999999, _, [foo(true)]), process_wait(999999, _, foo), process_wait(99999999999, _, [])], Fs), Fs, L).
t(t63, L) :- r(es([process_kill(3.0, term), process_kill(99999999999, term), process_kill(-3, term), process_kill(_, term), process_kill(999999, _), process_kill(999999, 99), process_group_kill(999999, 99), process_group_kill(-1, term), process_set_method(_), process_set_method("fork")], Fs), Fs, L).
% process.c of 10.1.21. A pid of 0 is a process group (NOT for 10.1.20: process_kill(0, term) ends the caller)
t(t64, L) :- r(es([process_kill(0, term), process_group_kill(0, term), process_wait(0, _, []), process_wait(-1, _, [timeout(0)])], Fs), Fs, L).
% a detached child that is waited for is started by posix_spawn(), which tells that there is no such program; with a
% directory it is a child of fork()
t(t65, L) :- r(( bad(F), catch(process_create(F, [], [stderr(null), detached(true), process(_)]), error(E, _), true), E =.. [N|As], length(As, Len) ), N/Len, L).
t(t66, L) :- r(( bad(F), process_create(F, [], [stderr(null), detached(true), cwd('/usr'), process(P)]), process_wait(P, W) ), W, L).
t(t67, L) :- r(( bad(F), process_set_method(fork), call_cleanup(process_create(F, [], [stderr(null), detached(true), process(P)]), process_set_method(spawn)), process_wait(P, W) ), W, L).
% two streams of the child are one user stream
t(t68, L) :- r(( pipe(R, W), process_create('/bin/sh', ['-c', 'echo a; echo b >&2'], [stdout(stream(W)), stderr(stream(W))]), close(W), read_string(R, _, S), close(R) ), S, L).
% the child of a process pipe is waited for by another call: closing its last pipe is an error
% wait/2 takes any child of the process: those that an earlier test file of the same process left are collected first (swipl has none)
t(t69, L) :- none_left, r(( process_create('/bin/true', [], [stdout(pipe(O))]), read_string(O, _, _), wait(P, _), integer(P), catch(close(O), error(E, context(_, M)), true) ), E-M, L).
none_left :- catch(wait(_, _), _, fail), !, none_left.
none_left.
