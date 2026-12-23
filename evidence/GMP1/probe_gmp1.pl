% GMP1: swipl 10.1.20's answers for the program of test/core_lang/test_gmp_hooks.jl (same driver as test_misc4.jl).
enc(T) :- var(T), !, write('_').
enc(T) :- atomic(T), !, write(T).
enc(T) :- compound_name_arguments(T, N, As), write(N), write('('), encs(As), write(')').
encs([]) :- !.
encs([A]) :- !, enc(A).
encs([A|As]) :- enc(A), write(','), encs(As).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
:- dynamic here/1.
:- prolog_load_context(directory, D), assertz(here(D)).
:- initialization((here(D), atom_concat(D, '/probe_gmp1_prog.pl', F),
                   fz_run(F, [t_bigshift, t_bigpowtoo, t_bigpow, t_bigbig, t_biggrow, t_bigraise, t_bigmany]), halt)).
