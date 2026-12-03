% THR-C2c oracle probe (swipl 10.1.20): p3 a thread blocked in thread_get_message at halt(3) catches unwind(halt(3));
% p5 a thread joining a blocked thread; both leave, exit code 3.
:- initialization(main, main).
main :-
    thread_create(catch(thread_get_message(_), E, ( format(user_error, "~q~n", [caught(E)]), nl, flush_output )), _, [alias(tc_b)]),
    thread_create(catch(thread_join(tc_b, _), E2, ( format(user_error, "~q~n", [joiner(E2)]), nl, flush_output )), _, [alias(tc_j)]),
    thread_property(tc_b, status(S0)), writeq(before(S0)), nl,
    sleep(0.3),
    halt(3).
