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
t(k20, R) :- nb_setval(s13, 0), get_time(N), T is N+0.1, alarm_at(T, throw(first), _, [remove(true)]), alarm_at(T, nb_setval(s13, 3), _, [remove(true)]), catch((sleep_spin, E = none), E, true), nb_getval(s13, V), R = V-E.
t(h01, R) :- alarm(100, true, Id), R = Id.
% time_debug/1 takes an integer and fails for anything else (S13DIVCLIB2)
t(k21, R) :- findall(X, ( member(A, [a, _, 1.5, 0]), ( catch(time:time_debug(A), E, true) -> X = yes(E) ; X = no ) ), R).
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
% one row: its printed answer
row(Name, Line) :- ( t(Name, R) -> numbervars(R, 0, _), format(atom(Line), "~q", [R]) ; Line = failed ).
