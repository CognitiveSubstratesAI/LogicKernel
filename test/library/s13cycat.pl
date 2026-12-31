% The rows of test_s13cycat_swipl.jl; the expected lines there are swipl 11.1.0's (~/.local/swipl-full-af9e2e7e).
c(T, A) :- ( acyclic_term(T) -> A = acyclic ; A = cyclic ).
mk(X) :- X = f(X).
at(G, M) :- @(G, M).
q(1, A) :- mk(X), catch(@(true, X), error(F, _), true), c(F, A).
q(2, A) :- mk(X), catch(at(true, X), error(F, _), true), c(F, A).
q(3, A-B) :- mk(X), X = f(Y), catch(@(true, Y), error(F, _), true), c(F, A), c(X, B).
q(4, F) :- ( current_prolog_flag(toplevel_thread, F) -> true ; F = none ).
q(5, F) :- thread_create(true, Id, []), thread_join(Id), current_prolog_flag(toplevel_thread, F).
% the module argument is handed out whole: a compound, cut at no level, in `:`, `@` and inside a control construct
q(6, F) :- M = f(g(a), "s", 1.5), r(@(true, M), F).
q(7, F) :- M = f(g(a)), r((M:true, true), F).
q(8, F) :- M = f(g(a)), r((true, @(true, M)), F).
q(9, F) :- M = a(), r(@(true, M), F).
q(10, F) :- put_attr(V, s13, x), catch(@(true, V), error(E, _), true), ( E = type_error(module, C), attvar(C) -> F = attvar ; F = E ).
q(11, A) :- mk(X), r((true, X:true), C), c(C, A).
r(G, C) :- catch(G, error(type_error(module, C), _), true).
p(N, L) :- q(N, T), format(atom(L), "~q", [T]).
