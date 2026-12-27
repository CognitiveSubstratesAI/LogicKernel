% S13PSP: a module's program space (module_property program_size, set_module program_space(N)).
% Each row t_Id(R) answers an atom. Byte counts are compared by relations only: the sizes of the
% structs and of the compiled code are the system's own. The rows run in order.
size(M, S) :- '$module_property'(M, program_size(S)).

sign_of(D, plus) :- D > 0.
sign_of(0, zero).
sign_of(D, minus) :- D < 0.

fill(M, N0, N, E, C) :-
    catch(( assertz(M:full(N0)), N1 is N0+1, Full = no ), error(E, C), Full = yes),
    ( Full == yes -> N = N0 ; N0 > 1000 -> N = N0, E = never, C = none ; fill(M, N1, N, E, C) ).

atom_of(T, A) :- term_to_atom(T, A).

% a new module takes nothing and has no limit
t_a01(R) :-
    set_module(sp_a:program_space(0)), size(sp_a, S),
    ( '$module_property'(sp_a, program_space(_)) -> L = limit ; L = none ),
    atom_of(S-L, R).
% a predicate takes space, the same for any arity
t_a02(R) :-
    size(sp_a, S0), dynamic(sp_a:p/1), size(sp_a, S1), dynamic(sp_a:q/3), size(sp_a, S2),
    D1 is S1-S0, D2 is S2-S1, sign_of(D1, G), Same is D2-D1,
    atom_of(G-Same, R).
% each equal clause takes the same; retract gives it back
t_a03(R) :-
    size(sp_a, S0), assertz(sp_a:p(1)), size(sp_a, S1), assertz(sp_a:p(2)), size(sp_a, S2),
    retract(sp_a:p(1)), size(sp_a, S3), retractall(sp_a:p(_)), size(sp_a, S4),
    D1 is S1-S0, sign_of(D1, G), Same is (S2-S1)-D1, Back is (S2-S3)-D1, All is S4-S0,
    atom_of(G-Same-Back-All, R).
% abolish gives back the clauses of a dynamic predicate
t_a04(R) :-
    size(sp_a, S0), assertz(sp_a:q(a, b, c)), assertz(sp_a:q(d, e, f)), abolish(sp_a:q/3),
    size(sp_a, S1), D is S1-S0, sign_of(D, G), atom_of(G, R).
% the thread's own definition of a thread-local predicate takes space too
t_a05(R) :-
    thread_local(sp_t:x/1), dynamic(sp_t:y/1),
    size(sp_t, S0), assertz(sp_t:y(1)), size(sp_t, S1), assertz(sp_t:x(1)), size(sp_t, S2),
    retract(sp_t:x(1)), size(sp_t, S3),
    More is (S2-S1)-(S1-S0), sign_of(More, G), Back is (S2-S3)-(S1-S0),
    atom_of(G-Back, R).
% an import replaces an undefined predicate, whose definition is given back; abolishing the link
% makes a new one
t_a06(R) :-
    assertz(sp_src:foo), sp_src:export(sp_src:foo/0), assertz(sp_i:(c :- foo)),
    size(sp_i, S0), '@'(import(sp_src:foo/0), sp_i), size(sp_i, S1),
    abolish(sp_i:foo/0), size(sp_i, S2),
    D1 is S1-S0, D2 is S2-S1, sign_of(D1, G1), Sum is D1+D2, atom_of(G1-Sum, R).
% a limit below the use is refused
t_a07(R) :-
    catch(( set_module(sp_a:program_space(1)), T = stored ), error(E, context(_, Msg)),
          T = E-Msg),
    ( '$module_property'(sp_a, program_space(_)) -> L = limit ; L = none ),
    atom_of(T-L, R).
% a full module: the resource error; nothing is added; the limit is answered
t_a08(R) :-
    set_module(sp_f:program_space(0)), size(sp_f, S0), Limit is S0+2000, set_module(sp_f:program_space(Limit)),
    '$module_property'(sp_f, program_space(L)), fill(sp_f, 0, N, E, _), size(sp_f, S1),
    catch(( assertz(sp_f:full(x)), Again = added ), error(Again, _), true), size(sp_f, S2),
    ( N > 2 -> Some = some ; Some = few ), Same is L-Limit, Kept is S2-S1,
    ( S1 =< Limit -> Within = within ; Within = over ),
    atom_of(E-Again-Some-Same-Kept-Within, R).
% room made by retract is used again
t_a09(R) :-
    size(sp_f, S0), retract(sp_f:full(0)), size(sp_f, S1), assertz(sp_f:full(0)), size(sp_f, S2),
    D is S0-S1, sign_of(D, G), Same is S2-S0, atom_of(G-Same, R).
% the procedure itself is not refused, its first clause is
t_a10(R) :-
    size(sp_f, S0), set_module(sp_f:program_space(S0)),
    catch(( assertz(sp_f:other(1)), T = added ), error(T, _), true), size(sp_f, S1),
    D is S1-S0, sign_of(D, G),
    ( predicate_property(sp_f:other(_), number_of_clauses(K)) -> true ; K = none ),
    atom_of(T-G-K, R).
% the limit 0 removes it
t_a11(R) :-
    set_module(sp_f:program_space(0)),
    ( '$module_property'(sp_f, program_space(_)) -> L = limit ; L = none ),
    assertz(sp_f:full(more)), atom_of(L, R).

row(a01). row(a02). row(a03). row(a04). row(a05). row(a06). row(a07). row(a08). row(a09). row(a10). row(a11).

go :-
    forall(row(I),
           ( atom_concat(t_, I, N), G =.. [N, R],
             ( catch(G, Ex, true) -> ( nonvar(Ex) -> R = raised(Ex) ; true ) ; R = failed ),
             format("t_~w ~w~n", [I, R]) )).
