% ORIGINAL: library(apply_macros) as a user sees it (S13QLFHOME2, audit D-1813 item 3 (c)). `v(Variant, O, Line)` does one
% load in a fresh database, then gives one line per observation; test_s13qlfhome_swipl.out holds swipl 11.1.0's lines,
% written by s13qlfhome_gen.sh. Variant `none` loads two libraries and no apply_macros: it fails if a preload comes back.
% `O` is the value of the flag optimise while the variant runs (swipl: -O).
:- dynamic s13_loaded/0.

qh_load_variant(none) :- use_module(library(lists)), use_module(library(heaps)).
qh_load_variant(use) :- use_module(library(apply_macros)).
qh_load_variant(import_list) :- use_module(library(apply_macros), [expand_phrase/2]).
qh_load_variant(empty_list) :- use_module(library(apply_macros), []).
qh_load_variant(autoload) :-
    qh_text(qh_al, ":- autoload(library(apply_macros)).~n", []).
qh_load_variant(autoload_list) :-
    qh_text(qh_al, ":- autoload(library(apply_macros), [expand_phrase/2]).~n", []).
qh_load_variant(in_module) :-
    qh_text(qh_m, ":- module(qh_m, []).~n:- use_module(library(apply_macros)).~n", []).

qh_text(File, Format, Args) :-
    format(string(S), Format, Args),
    setup_call_cleanup(open_string(S, In), load_files(File, [stream(In)]), close(In)).

% `plain` while the body's goal is the one written, else `expanded`
qh_shape(Module, Body, Shape) :-
    qh_text(Module, ":- module(~w, []).~np(L) :- ~w.~n", [Module, Body]),
    clause(Module:p(_), Clause),
    !,
    strip_module(Clause, _, Plain),
    functor(Plain, Name, _),
    ( sub_string(Body, 0, _, _, Name) -> Shape = plain ; Shape = expanded ).

qh_obs(flag(F), Line) :- member(F, [optimise_apply, apply_macros_scope]),
    ( current_prolog_flag(F, V) -> Line = F-V ; Line = F-none ).
qh_obs(module, Line) :- ( current_module(apply_macros) -> Line = yes ; Line = no ).
qh_obs(source, Line) :-
    ( source_file(F), sub_atom(F, _, _, 0, '/apply_macros.pl') -> Line = yes ; Line = no ).
qh_obs(goal_expansion, Line) :-
    (   clause(system:goal_expansion(_, _), _, R), clause_property(R, file(F)),
        sub_atom(F, _, _, 0, '/apply_macros.pl')
    ->  Line = yes
    ;   Line = no
    ).
% an unbound head: only what is imported already, nothing is autoloaded by the question
qh_obs(imported, Line) :-
    findall(N/A, ( predicate_property(user:H, imported_from(apply_macros)), functor(H, N, A) ), L0),
    sort(L0, Line).
qh_obs(maplist, S) :- qh_shape(qh_a, "maplist(atom, L)", S).
qh_obs(forall, S) :- qh_shape(qh_b, "forall(member(X, L), atom(X))", S).
qh_obs(phrase, S) :- qh_shape(qh_c, "phrase(\"ab\", L)", S).
qh_obs(aggregate_all, S) :- qh_shape(qh_d, "aggregate_all(count, member(_, L), _)", S).

v(Variant, O, Line) :-
    set_prolog_flag(optimise, O),
    qh_load_variant(Variant),
    member(Obs, [flag(_), module, source, goal_expansion, imported, maplist, forall, phrase, aggregate_all]),
    qh_obs(Obs, R),
    format(atom(Line), '~w ~w ~w', [Variant, O, R]).
