% ARITHGAP2 probe: the evaluable functors of swipl 10.1.20 (the pin), "count N" then one "<name codes> <arity>" line per
% functor, sorted. The name is its code list so no quoting question arises.
% Run: swipl -q -g main -t halt probe_curfn.pl > probe_curfn.out
main :-
    findall(N-A, ( current_arithmetic_function(F), functor(F, N, A) ), L0),
    msort(L0, L),
    length(L, Len),
    format("count ~d~n", [Len]),
    forall(member(N-A, L), ( atom_codes(N, Cs), format("~w ~d~n", [Cs, A]) )).
