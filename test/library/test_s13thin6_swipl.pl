% ORIGINAL (S13THIN6): rows for the error context of $suspend/3; every answer is compared with swipl 11.1.0.
% test_s13thin6_swipl.out: ~/.local/swipl-pin2-af9e2e7e/bin/swipl -q -f none -F none -g go,halt test_s13thin6_swipl.pl

% pl-attvar.c $suspend/3: PL_error(NULL, 0, ...), so the context is the running predicate with its module
sus_context(A) :- catch('$suspend'(a, when, true), error(_, context(P, _)), true), term_to_atom(P, A).
sus_message(A) :- catch('$suspend'(a, when, true), error(_, context(_, M)), true), term_to_atom(M, A).
sus_formal(A) :- catch('$suspend'(f(x), when, m:true), error(E, _), true), term_to_atom(E, A).
% put_attr/3 names itself in the C, so its context has no module
put_context(A) :- catch(put_attr(a, b, c), error(_, context(P, _)), true), term_to_atom(P, A).

row(sus_context). row(sus_message). row(sus_formal). row(put_context).
go :- forall(row(N), ( G =.. [N, A], ( catch(G, _, A = exception) -> true ; A = failed ), format("~w ~w~n", [N, A]) )).
