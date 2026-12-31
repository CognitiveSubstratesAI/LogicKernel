% ORIGINAL: a differential of the library as .qlf against the library as .pl (test_s13qlflib_swipl.jl; audit D-1742).
% Every row t(Name, Line) copies library files into a temporary directory under other module names, compiles them to .qlf with
% the flags of qlf_make/0 (optimise, optimise_debug) and loads them. swipl 11.1.0 writes test_s13qlflib_swipl.out.
% The files are compiled and loaded in one process; the module is wiped between two loads by giving each load its own copy.

:- use_module(library(readutil)).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(filesex)).

:- dynamic s13_dir/1, s13_seen/1.

user:message_hook(Term, Kind, _) :-
    Term = qlf(Q),
    functor(Q, Name, _),
    assertz(s13_seen(Kind-Name)).

work_dir(Dir) :-
    s13_dir(Dir), !.
work_dir(Dir) :-
    tmp_file(s13qlf, Dir),          % a second database of the same process counts from the start again
    (   exists_directory(Dir)
    ->  delete_directory_and_contents(Dir)
    ;   true
    ),
    make_directory(Dir),
    assertz(s13_dir(Dir)).

% copy library(Lib) to a file Dir/Name.pl whose module is Name
copy_lib(Lib, Name, Pl) :-
    absolute_file_name(library(Lib), From, [extensions([pl]), access(read)]),
    read_file_to_string(From, Text, []),
    atom_string(Lib, LibS),
    string_concat(":- module(", LibS, Head0),
    string_concat(":- module(", Name, Head),
    once(sub_string(Text, B, L, A, Head0)),
    sub_string(Text, 0, B, _, Before),
    sub_string(Text, _, A, 0, After),
    L > 0,
    work_dir(Dir),
    atomic_list_concat([Dir, '/', Name, '.pl'], Pl),
    setup_call_cleanup(
        open(Pl, write, Out),
        format(Out, "~s~s~s", [Before, Head, After]),
        close(Out)).

compile_qlf(Pl) :-
    setup_call_cleanup(
        ( current_prolog_flag(optimise, O), set_prolog_flag(optimise, true),
          current_prolog_flag(optimise_debug, D), set_prolog_flag(optimise_debug, true) ),
        qcompile(Pl, [imports([])]),
        ( set_prolog_flag(optimise, O), set_prolog_flag(optimise_debug, D) )).

qlf_of(Pl, Qlf) :-
    file_name_extension(Base, pl, Pl),
    file_name_extension(Base, qlf, Qlf).

answer(Goal, R, A) :-
    (   catch(Goal, error(F, C), true)
    ->  ( nonvar(F) -> A = error(F, C) ; A = true(R) )
    ;   A = no
    ).

% the goals of a copy of library(lists) in module M: answers, errors with the context the message names
goal(M, 1, R, M:sum_list([1,2,3], R)).
goal(M, 2, R, M:sum_list([1,a], R)).
goal(M, 3, R, M:max_list([1,a], R)).
goal(M, 4, R, M:numlist(a, 3, R)).
goal(M, 5, R, M:pairs_keys_values(R, [a,b], [1])).
goal(M, 6, R, M:list_to_set([a,b,a], R)).
goal(M, 7, R, M:max_member(R, [b,c,a])).
goal(M, 8, R, M:permutation([1,2], R)).
goal(M, 9, R, M:subtract([1,2,3], [2], R)).

answers(M, Lines) :-
    findall(N-A, (goal(M, N, R, G), answer(M:G, R, A0), copy_term_nat(A0, A)), L),
    maplist(line(M), L, Lines).

% the module name is written as `m', so the two loads are comparable
line(M, N-A0, Line) :-
    rename(A0, M, m, A),
    numbervars(A, 0, _),
    format(string(Line), "~d ~q", [N, A]).

rename(T, F, To, To) :- T == F, !.
rename(T0, F, To, T) :-
    compound(T0), !,
    T0 =.. [N|Args0],
    maplist({F,To}/[X0,X]>>rename(X0, F, To, X), Args0, Args),
    T =.. [N|Args].
rename(T, _, _, T).

% how a file was compiled: the context of an arithmetic error names the predicate where is/2 is inline (optimise)
loaded_from(M, How) :-
    catch(M:sum_list([a], _), error(_, context(PI, _)), true),
    ( PI = system:_ -> How = plain ; How = optimised ).

% t01: the same library loaded from .qlf and from .pl (the .pl named with its extension): answers and messages
t(t01, Line) :-
    copy_lib(lists, s13_from_qlf, Pl1),
    compile_qlf(Pl1),
    file_name_extension(Base1, pl, Pl1),
    load_files(Base1, [silent(true), imports([])]),
    loaded_from(s13_from_qlf, From1),
    answers(s13_from_qlf, L1),
    copy_lib(lists, s13_from_pl, Pl2),
    load_files(Pl2, [silent(true), imports([])]),
    loaded_from(s13_from_pl, From2),
    answers(s13_from_pl, L2),
    findall(S, s13_seen(S), Seen),
    maplist({L2}/[X,Y]>>( memberchk(X, L2) -> Y = same(X) ; Y = differs(X) ), L1, Cmp),
    exclude([C]>>(C = same(_)), Cmp, Differ),
    format(string(Line), "~q ~q differ=~q seen=~q qlf=~w", [From1, From2, Differ, Seen, L1]).

% t02: a .qlf older than a changed .pl is not loaded: the new clause is there, and the .qlf is written again
t(t02, Line) :-
    work_dir(Dir),
    atomic_list_concat([Dir, '/s13_stale.pl'], Pl),
    put_stale(Pl, old),
    compile_qlf(Pl),
    put_stale(Pl, new),
    later(Pl),
    retractall(s13_seen(_)),
    file_name_extension(Base, pl, Pl),
    load_files(Base, [silent(true), imports([])]),
    s13_stale:version(V),
    findall(S, s13_seen(S), Seen),
    format(string(Line), "~q ~q", [V, Seen]).

% t03: the same with a .qlf that may not be written: the source is loaded, a warning says why
t(t03, Line) :-
    work_dir(Dir),
    atomic_list_concat([Dir, '/s13_stale_ro.pl'], Pl),
    put_stale_ro(Pl, old),
    compile_qlf(Pl),
    qlf_of(Pl, Qlf),
    put_stale_ro(Pl, new),
    later(Pl),
    chmod(Qlf, -w),
    retractall(s13_seen(_)),
    file_name_extension(Base, pl, Pl),
    load_files(Base, [silent(true), imports([])]),
    s13_stale_ro:version(V),
    findall(S, s13_seen(S), Seen),
    chmod(Qlf, +w),
    format(string(Line), "~q ~q", [V, Seen]).

% t04: a .pl that is only newer (its content unchanged) keeps its .qlf
t(t04, Line) :-
    work_dir(Dir),
    atomic_list_concat([Dir, '/s13_touched.pl'], Pl),
    put_file(Pl, ":- module(s13_touched, [version/1]).~nversion(old).~n", []),
    compile_qlf(Pl),
    qlf_of(Pl, Qlf),
    time_file(Qlf, T0),
    later(Pl),
    retractall(s13_seen(_)),
    file_name_extension(Base, pl, Pl),
    load_files(Base, [silent(true), imports([])]),
    s13_touched:version(V),
    time_file(Qlf, T1),
    ( T0 == T1 -> Kept = kept ; Kept = written ),
    findall(S, s13_seen(S), Seen),
    format(string(Line), "~q ~q ~q", [V, Kept, Seen]).

put_stale(Pl, V) :- put_file(Pl, ":- module(s13_stale, [version/1]).~nversion(~q).~n", [V]).
put_stale_ro(Pl, V) :- put_file(Pl, ":- module(s13_stale_ro, [version/1]).~nversion(~q).~n", [V]).

put_file(Pl, Format, Args) :-
    setup_call_cleanup(open(Pl, write, Out), format(Out, Format, Args), close(Out)).

later(Pl) :-
    time_file(Pl, T0),
    T is T0 + 100,
    set_time_file(Pl, _, [modified(T)]).
