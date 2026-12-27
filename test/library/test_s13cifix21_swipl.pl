% The rows of test_s13cifix21_swipl.jl: an atom without text (a stream blob) where a predicate compares an atom with
% names. C compares atom handles, so the blob is just another name: the predicate raises its own error. ONE program
% on both sides.

:- use_module(library(memfile)).
:- use_module(library(md5)).
:- use_module(library(sha)).
:- use_module(library(hash_stream)).

% t(Name, Line): the answer of the row, with the blob written as `blob`
t(Name, Line) :-
    open_null_stream(S),
    row(Name, S, Goal),
    (   catch(( call(Goal) -> R0 = yes ; R0 = no ), error(F, _), R0 = ex(F))
    ->  true
    ),
    close(S),
    blob(R0, S, R),
    format(atom(Line), "~q", [R]).

blob(T, S, blob) :- T == S, !.
blob(T, S, R) :- compound(T), !, T =.. [N|As0], blobs(As0, S, As), R =.. [N|As].
blob(T, _, T).

blobs([], _, []).
blobs([H0|T0], S, [H|T]) :- blob(H0, S, H), blobs(T0, S, T).

row(k1, S, statistics(S, _)).
row(k2, S, sort(0, S, [b, a], _)).
row(k3, S, create_prolog_flag(S, a, [])).
row(k4, S, set_prolog_flag(S, b)).
row(k5, S, current_prolog_flag(S, _)).
row(k6, S, set_prolog_flag(var_prefix, S)).
row(k7, S, prolog_listen(S, true)).
row(p1, S, md5_hash(abc, _, [encoding(S)])).
row(p2, S, sha_hash(abc, _, [algorithm(S)])).
row(p3, S, sha_hash(abc, _, [encoding(S)])).
row(p4, S, ( new_memory_file(M), open_memory_file(M, S, _) )).
row(p5, S, ( new_memory_file(M), open_memory_file(M, write, _, [encoding(S)]) )).
row(p6, S, ( open_null_stream(O), open_hash_stream(O, _, [algorithm(S)]) )).
