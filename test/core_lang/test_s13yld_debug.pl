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
