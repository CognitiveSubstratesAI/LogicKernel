% ORIGINAL: the rows of test_s13oddprog_*_swipl.jl: each generated program run and its compiled clauses read, one line each.
% The same file runs on both systems. The expected lines of chunk k come from swipl 11.1.0:
%   swipl -f none -F none -q s13oddprog_rows.pl s13oddprog_k.pl -g sodp_all -t halt > test_s13oddprog_k_swipl.out
% Row "N run KIND answers": at most 50 answers in order, each with d (no choice point left) or n, or err(Error).
% Row "N code clauses": per clause of the program's predicates: clause/2, clause_property size, portray_clause, the
% instruction names of '$fetch_vm'/4 (what library(vm)'s vm_list walks).
:- set_prolog_flag(optimise, false).
:- use_module(library(solution_sequences)).

sodp_all :-
    forall(sodp_prog(N, _, _, _, _),
           ( sodp_line(code, N, L1), write(L1), nl,
             sodp_line(run, N, L2), write(L2), nl )).

sodp_line(What, N, Line) :-
    (   catch(sodp_row(What, N, Line0), E, true)
    ->  (   var(E) -> Line = Line0
        ;   sodp_text(E, T), format(string(Line), "~d ~w raised ~w", [N, What, T])
        )
    ;   format(string(Line), "~d ~w failed", [N, What])
    ).

sodp_row(run, N, Line) :-
    sodp_prog(N, Kind, Vars, Goal, _),
    findall(X, limit(50, sodp_sol(Goal, Vars, X)), L),
    sodp_text(L, T),
    format(string(Line), "~d run ~w ~w", [N, Kind, T]).
sodp_row(code, N, Line) :-
    sodp_prog(N, _, _, _, Preds),
    findall(I, sodp_clause(Preds, I), L),
    sodp_text(L, T),
    format(string(Line), "~d code ~w", [N, T]).

sodp_sol(Goal, Vars, X) :-
    catch(sodp_det(Goal, Vars, X), E, X = err(E)).

sodp_det(Goal, Vars, Vars-D) :-
    call_cleanup(Goal, Exit = yes),
    (   Exit == yes -> D = d ; D = n ).

sodp_clause(Preds, c(Name/Arity, I, Clause, Size, Listing, Names)) :-
    member(Name/Arity, Preds),
    functor(Head, Name, Arity),
    \+ predicate_property(Head, tabled),
    nth_clause(Head, I, Ref),
    (   clause(Head, Body, Ref) -> Clause = (Head :- Body) ; Clause = none ),
    with_output_to(string(Listing), portray_clause(Clause)),
    sodp_vm(Ref, 0, Names),
    sodp_size(Ref, Names, Size).

% No size where an instruction holds its datum in the code: the kernel's operand is an index into the clause's literal
% table, so the number of code words differs (src/pl-proc.jl, DIVERGES of '$get_clause_attribute'/3).
sodp_size(Ref, Names, Size) :-
    (   member(N, Names),
        member(Suffix, ['_mpz', '_mpq', '_float', '_double', '_string', '_int64']),
        sub_atom(N, _, _, 0, Suffix)
    ->  Size = inline
    ;   clause_property(Ref, size(Size)) -> true
    ;   Size = none
    ).

sodp_vm(Ref, PC, [Name|T]) :-
    '$fetch_vm'(Ref, PC, Next, Instr),
    !,
    functor(Instr, Name, _),
    sodp_vm(Ref, Next, T).
sodp_vm(_, _, []).

sodp_text(Term, Text) :-
    copy_term(Term, Copy, _),
    numbervars(Copy, 0, _, [singletons(false)]),
    format(string(Text), "~W", [Copy, [quoted(true), numbervars(true)]]).
