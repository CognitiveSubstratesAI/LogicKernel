% S13LTX: get_ps_parameters/3 on the files test_s13ltx_swipl.jl writes in the working directory.
s13ltx(N, R) :-
    once(s13ltx_file(N, F)),
    ( get_ps_parameters(F, Type, Box) -> X = Type-Box ; X = failed ),
    format(atom(R), '~q', [X]).

s13ltx_file(nofile, 's13ltx_absent').
s13ltx_file(compound, f(x)).
s13ltx_file(N, N).

s13ltx_bound(R) :-
    ( get_ps_parameters(a, ps, _) -> R = yes ; R = no ).
