% The rows of test_s13ctime_swipl.jl: library(time) (packages/clib/time.c, time.pl). ONE program on both.
:- use_module(library(time)).
t(k01, R) :- catch(call_with_time_limit(5, X = ok), E, true), R = X-E.
t(k02, R) :- catch(call_with_time_limit(0.05, loop), E, true), R = E.
t(k03, R) :- catch(call_with_time_limit(0, true), E, true), R = E.
t(k04, R) :- catch(call_with_time_limit(0.05, loop, here), E, true), R = E.
t(k05, R) :- ( call_with_time_limit(5, member(X,[a,b])), X == b -> R = X ; R = no ).
t(k06, R) :- alarm(5, true, Id, [install(false)]), findall(S-G, current_alarm(_,G,Id,S), L), remove_alarm(Id), R = L.
t(k07, R) :- alarm(5, writeln(x), Id), findall(S-G, current_alarm(_,G,Id,S), L), remove_alarm(Id), R = L.
t(k08, R) :- alarm(5, true, Id), remove_alarm(Id), catch(install_alarm(Id), error(existence_error(Ty,_), context(_,M)), true), R = Ty-M.
t(k09, R) :- alarm(5, true, Id), catch(install_alarm(Id), error(permission_error(A,Ty,_), context(_,M)), true), remove_alarm(Id), R = A-Ty-M.
t(k10, R) :- catch(remove_alarm(foo), error(E, context(P,_)), true), R = E-P.
t(k11, R) :- catch(alarm(a, true, _), error(E, _), true), R = E.
t(k12, R) :- catch(alarm(1, true, x), error(E, _), true), R = E.
t(k13, R) :- alarm(5, true, Id), uninstall_alarm(Id), findall(S, current_alarm(_,_,Id,S), L1), install_alarm(Id), findall(S, current_alarm(_,_,Id,S), L2), remove_alarm(Id), findall(S, current_alarm(_,_,Id,S), L3), R = L1-L2-L3.
t(k14, R) :- alarm(9, b, B), alarm(7, a, A), findall(G, current_alarm(_,G,_,_), L), remove_alarm(A), remove_alarm(B), R = L.
t(k15, R) :- nb_setval(s13, 0), alarm(0.05, nb_setval(s13, 1), Id, [remove(true)]), spin, nb_getval(s13, V), findall(S, current_alarm(_,_,Id,S), L), R = V-L.
t(k16, R) :- alarm(0.05, true, Id), sleep_spin, findall(S, current_alarm(_,_,Id,S), L), remove_alarm(Id), R = L.
t(k17, R) :- alarm(5, true, Id), remove_alarm(Id), catch(uninstall_alarm(Id), error(existence_error(Ty,_), context(_,M)), true), R = Ty-M.
t(k18, R) :- get_time(T0), catch((call_with_time_limit(0.3, sleep(5)), E = none), E, true), get_time(T1), ( T1 - T0 < 2.0 -> Q = fast ; Q = slow ), R = E-Q.
t(k19, R) :- nb_setval(s13, 0), alarm(0.1, nb_setval(s13, 2), Id, [remove(true)]), get_time(T0), sleep(0.5), get_time(T1), nb_getval(s13, V), ( T1 - T0 >= 0.45 -> Q = full ; Q = short ), \+ current_alarm(_,_,Id,_), R = V-Q.
% two alarms at one instant: one handler call works off both. A signal pending at the second goal's call port makes it
% leave on the first goal's exception before it runs (pl-vmi.c depart_alerted, pl-setup.c handleSignals): 0-first, which
% swipl 11.1.0 answers too. So 0-first is tried again, at most 10 times; any other answer is the row's answer.
t(k20, R) :- k20(10, R).
k20(N, R) :- k20_once(R0), ( R0 == 0-first, N > 1 -> N1 is N-1, k20(N1, R) ; R = R0 ).
k20_once(R) :- nb_setval(s13, 0), catch((get_time(Now), T is Now+0.1, alarm_at(T, throw(first), _, [remove(true)]), alarm_at(T, nb_setval(s13, 3), _, [remove(true)]), sleep_spin, E = none), E, true), nb_getval(s13, V), R = V-E.
t(h01, R) :- alarm(100, true, Id), R = Id.
% time_debug/1 takes an integer and fails for anything else (S13DIVCLIB2)
t(k21, R) :- findall(X, ( member(A, [a, _, 1.5, 0]), ( catch(time:time_debug(A), E, true) -> X = yes(E) ; X = no ) ), R).
% alarm times (time.c of 10.1.21): no NaN; a time before 1970 is 0; an installed alarm keeps its time
t(k22, R) :- findall(E, ( member(G, [alarm(X,true,_), alarm_at(X,true,_), alarm(X,true,_,[install(false)]), install_alarm(I,X)]), X is nan, ( G = install_alarm(_,_) -> alarm(100,true,I,[install(false)]) ; true ), catch((G, E = none), error(E, _), true) ), R).
t(k23, R) :- findall(A, ( member(X, [-5, -5.5, -1.0e300, 0.25, 1.0e15, 4.0e18]), alarm_at(X, true, Id), current_alarm(A, _, Id, _), remove_alarm(Id) ), R).
t(k24, R) :- alarm(100, true, Id), current_alarm(A, _, Id, _), catch(install_alarm(Id, 200), error(permission_error(P,Ty,_), context(_,M)), true), current_alarm(B, _, Id, _), remove_alarm(Id), ( A =:= B -> S = same ; S = moved ), R = P-Ty-M-S.
t(k25, R) :- alarm(100, true, Id), uninstall_alarm(Id), install_alarm(Id, 200), get_time(N), current_alarm(B, _, Id, _), remove_alarm(Id), ( abs(B-N-200) < 5 -> R = later ; R = B-N ).
t(k26, R) :- findall(A, ( member(X, [-1.0e300, -1.0e15]), alarm(X, true, Id), current_alarm(A0, _, Id, _), remove_alarm(Id), A is floor(A0) ), R).
t(k27, R) :- alarm(1.0e18, true, Id), current_alarm(A, _, Id, _), remove_alarm(Id), ( A >= 1.0e18, A < 1.1e18 -> R = far ; R = A ).
% its lines. Asked of the kernel only: swipl writes them on the descriptor 2, not on `user_error`.
t(d01, R) :-
    tmp_file(s13dbg, F), open(F, write, Err), stream_property(Old, alias(user_error)),
    set_stream(Err, alias(user_error)),
    call_cleanup(( time:time_debug(1), alarm_at(4000000000.25, true, I, []), remove_alarm(I), time:time_debug(0) ),
                 set_stream(Old, alias(user_error))),
    flush_output(Err), read_file_to_string(F, S, []), split_string(S, "\n", "", Ls),
    findall(A, ( member(L, Ls), sub_string(L, 0, _, _, "insertEvent("), atom_string(A, L) ), R).
loop :- loop.
spin :- nb_getval(s13, 1) -> true ; spin.
sleep_spin :- get_time(T0), sp(T0).
sp(T0) :- get_time(T), ( T - T0 > 0.3 -> true ; sp(T0) ).
% the latest time. Asked of the kernel only (see the .jl).
t(l01, R) :- X is inf, alarm_at(X, true, Id), current_alarm(A, _, Id, S), remove_alarm(Id), R = A-S.
t(l02, R) :- X is inf, alarm(X, true, Id), current_alarm(A, _, Id, S), remove_alarm(Id), R = A-S.
% one row: its printed answer
row(Name, Line) :- ( t(Name, R) -> numbervars(R, 0, _), format(atom(Line), "~q", [R]) ; Line = failed ).
