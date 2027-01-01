% The rows of test_s13sigos_swipl.jl: real signals to the own process (pl-setup.c's OS handlers). ONE program on both sides;
% go/0 prints the rows, each `NAME ANSWER`. Run in a process of its own only.
:- use_module(library(unix)).
:- dynamic got/1, done/0.

self(Sig) :- current_prolog_flag(pid, Pid), kill(Pid, Sig).
note(Sig) :- assertz(got(Sig)).
gots(L) :- findall(S, retract(got(S)), L).

% upstream's own case, tests/core_lang/test_signals.pl test(sync)
term(_Sig) :- length(L, 100000), is_list(L), assertz(done).
sync :- self(term), thread_wait(done, [timeout(1)]).

% a busy engine: the signal comes from another process, no wait on this side
% `late`: the handler did not run while the engine computed (what runs after the loop would hide that)
spin(T, R) :- ( got(_) -> R = seen ; get_time(N), N > T -> R = late ; spin(T, R) ).
later(Sig) :-
    current_prolog_flag(pid, Pid),
    format(atom(C), '(sleep 1; kill -~w ~w) >/dev/null 2>&1 &', [Sig, Pid]),
    shell(C).

t(t01, A) :- on_signal(term, O, O), functor(O, N, Ar), A = N/Ar.
t(t02, A) :- setup_call_cleanup(on_signal(term, O, term), (sync -> A = yes ; A = no), on_signal(term, _, O)).
t(t03, A) :- on_signal(term, _, throw), catch((self(term), true, A = none), E, true), ( var(E) -> true ; E = error(F, _), A = F ).
t(t04, A) :- on_signal(usr1, _, note), self(usr1), true, gots(A).
t(t05, A) :- on_signal(usr1, _, ignore), self(usr1), true, gots(A).
t(t06, A) :- on_signal(int, _, note), self(int), true, gots(A).
t(t07, A) :- on_signal(hup, _, note), self(hup), self(hup), true, gots(A0), sort(A0, A).
t(t08, A) :- on_signal(usr1, _, note), later('USR1'), get_time(T0), T is T0 + 20, spin(T, R), gots(L), A = R-L.
t(t09, A) :- on_signal(term, _, note), later('TERM'), sleep(2), true, gots(A).
t(t10, A) :- on_signal(usr1, _, default), on_signal(usr1, A, A).
% `debug` gives SIGINT the handler PL_interrupt; a predicate set after that takes the signal (SO-10)
t(t11, A) :- on_signal(int, _, debug), on_signal(int, _, note), self(int), true, gots(A).
% t08 without the collector's thread: an engine alone gives its Julia thread to no other task, so only its own turn of the event loop
% shows it the signal (SO-3)
t(t12, A) :- set_prolog_gc_thread(false), retractall(got(_)), on_signal(usr1, _, note), later('USR1'), get_time(T0), T is T0 + 20, spin(T, R), gots(L), A = R-L.

go :- forall(clause(t(N, _), _), ( catch(t(N, A), E, A = ex(E)) -> format("~w ~q~n", [N, A]) ; format("~w no~n", [N]) )).

% the default action of `term`: the process ends by the signal
die :- format("before~n"), flush_output, self(term), sleep(5), format("after~n").
