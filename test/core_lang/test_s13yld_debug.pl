% S13YLD: the program of test_s13yld_debug.jl, the debugger's yield (pl-trace.c tracePort, pl-vmi.c debug_resume).
t_p(1).
t_p(2).
t_top(X) :- t_p(X), X > 1.
t_go(X) :- trace, t_top(X).
t_e :- throw(boo).
t_catch(X) :- catch(t_e, boo, X = 7).
t_go_e(X) :- trace, t_catch(X).
t_go_u(X) :- visible(+unify), trace, t_top(X).
t_go_x(_) :- trace, t_e.
% S13LOOPT: a second throw after a resumed yield at the exception port, with only the exception port visible: the two balls'
% unwindings run in one PL_next_solution, so the action of the first resume must be used up (the run loop's `bt_resume`).
t_e2 :- throw(bang).
t_two(X) :- catch(t_e, boo, true), X = 1, t_e2.
t_go_two(X) :- visible(-all), visible(+exception), trace, t_two(X).
% S13YLD-8: a redo port with a further clause behind it: the clause choice goes over the yield with the port.
t_q(1).
t_q(2).
t_q(3).
t_three(X) :- t_q(X), X > 2.
t_go_three(X) :- trace, t_three(X).
