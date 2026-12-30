% The program of the test_s13oddio_*_swipl.jl files (ORIGINAL, no upstream counterpart): sequences of calls on
% streams, on the database and on text built-ins. ONE program on both sides: s13oddio_gen.pl runs it under swipl
% 11.1.0 and writes the .out files, the test files run it in the kernel. s13oddio_seqs_K.pl (written by
% s13oddio_gen.py, fixed seed) holds seq(I, Steps); the steps of one sequence share their variables.
% A row's line: each step as its instance (yes), no(Goal) or ex(Goal, Error); then the properties of the streams and
% the bytes of the files the sequence made. Streams and references are words, the working directory is 'CWD'.
:- use_module(library(lists)).
:- use_module(library(memfile)).
:- use_module(library(unix)).
:- use_module(library(readutil)).

% N rows of the chunk; line/2 runs the No'th of them (the rows of all chunks are numbered in one sequence).
prepare(N) :- set_prolog_flag(stack_limit, 64000000), findall(I, seq(I, _), Is), length(Is, N).
line(No, Line) :- findall(I, seq(I, _), Is), nth1(No, Is, I), !, row_line(I, Line).

row_line(I, Line) :-
    seq(I, Steps), !,
    stream_property(In, alias(user_input)), stream_property(Out, alias(user_output)),
    stream_property(Err, alias(user_error)), current_input(CI), current_output(CO),
    mk('empty', []), open(empty, read, Empty), set_input(Empty),
    run_steps(Steps, Rs),
    streams_of(Steps, Ss0), sort(Ss0, _), dedup(Ss0, Ss),
    stream_lines(Ss, SL),
    catch(set_stream(In, alias(user_input)), _, true),
    catch(set_stream(Out, alias(user_output)), _, true),
    catch(set_stream(Err, alias(user_error)), _, true),
    seen_all(3), catch(set_input(CI), _, true), catch(set_output(CO), _, true),
    close_all(Ss), catch(close(Empty, [force(true)]), _, true),
    free_all(Steps),
    file_lines(I, FL),
    append([Rs, SL, FL], All),
    with_output_to(string(Line), ( write(I), write(' '), join(All) )).

join([]).
join([A]) :- !, write(A).
join([A|As]) :- write(A), write(' ; '), join(As).

run_steps([], []).
run_steps([G|Gs], [R|Rs]) :- step(G, R), run_steps(Gs, Rs).

% THE ORDER OF AN ENUMERATION OF A HASH TABLE (the keys of the records, the predicates and modules) is the table's own:
% such answers are compared as sorted texts, and a record read with an unbound key binds nothing
unordered(G) :- G = recorded(K, _), !, var(K).
unordered(G) :- G = recorded(K, _, _), !, var(K).
unordered(current_predicate(_)).
unordered(predicate_property(_, _)).
unordered(current_module(_)).
unordered((A, _)) :- unordered(A).
unbound_stream(G) :- nonvar(G), G = stream_property(S, _), var(S).
unbound_stream(G) :- nonvar(G), G = (stream_property(S, _), _), var(S).

% the predicates of module user and of no module named are the environment's: only the sequences' own are compared
own(current_predicate(_), L0, L) :- !, include(own_text, L0, L).
own(_, L, L).
own_text(T) :- ( sub_string(T, _, _, _, "p_") ; sub_string(T, _, _, _, "q_") ), !.

% `stream_property/2` of an unbound stream takes the first stream of the table, whichever that is: not asked
step(G, unbound(G1)) :- unbound_stream(G), !, text_of(G, G1).
step(G, R) :- G \= all(_), unordered(G), !,
    copy_term(G, G1),
    catch(( findall(S, ( limit(2000, G1), text_of(G1, S) ), L0) -> own(G, L0, L1), msort(L1, L), length(L, Len), O = set(G, Len, L) ; O = no(G) ), E,
          O = ex(G, E)),
    text_of(O, R).
step(all(G), R) :- unordered(G), !,
    copy_term(G, G1),
    catch(( findall(S, ( limit(2000, G1), text_of(G1, S) ), L0), own(G, L0, L1), msort(L1, L), O = set(G, L) ), E, O = ex(G, E)),
    text_of(O, R).
step(all(G), R) :- !,
    copy_term(G, G1),
    catch(( findall(G1, limit(30, G1), L) -> O = all(G, L) ; O = no(G) ), E, O = ex(G, E)),
    text_of(O, R).
step(module_property(M, exports(L)), R) :- !,
    catch(( module_property(M, exports(L0)) -> msort(L0, L), O = module_property(M, exports(L)) ; O = no(module_property(M, exports(L))) ),
          E, O = ex(module_property(M, exports(L)), E)),
    text_of(O, R).
step(G, R) :- catch(( call(G) -> O = G ; O = no(G) ), E, O = ex(G, E)), text_of(O, R).

text_of(O0, R) :-
    copy_term(O0, O1), norm(O1, O), numbervars(O, 0, _),
    with_output_to(string(R), write_term(O, [quoted(true), numbervars(true), max_depth(40)])).

norm(X, Y) :- var(X), !, Y = X.
norm(X, '<cyclic>') :- \+ acyclic_term(X), !.
norm(X, Y) :- blob(X, Type), Type \== text, Type \== ucs_text, Type \== reserved_symbol, !,
    atom_concat('<', Type, T1), atom_concat(T1, '>', Y).
norm(X, Y) :- atom(X), !, hide_cwd(X, X1), hide_vars(X1, Y).
norm(X, Y) :- string(X), !, hide_cwd(X, A), hide_vars(A, B), atom_string(B, Y).
% A KNOWN DIFFERENCE (S13FIXD3): swipl's boot files are compiled with the flag optimise, so arithmetic inside a system
% predicate is inline and its errors name that predicate (flag/3: '$syspreds':update_flag/3); ours name system:(is)/2.
norm(context(P, M), context(arithmetic_of_flag, M1)) :-
    nonvar(P), ( P = system:(is)/2 ; P = '$syspreds':update_flag/3 ), !, norm(M, M1).
% the key is strxfrm's: it follows the language setting of the machine (test_collation_key.jl compares the keys)
norm(collation_key(X, K), collation_key(Y, '<key>')) :- string(K), !, norm(X, Y).
norm(X, Y) :- compound(X), !, compound_name_arguments(X, N, As), norm_args(As, Bs), compound_name_arguments(Y, N, Bs).
norm(X, X).
norm_args([], []).
norm_args([A|As], [B|Bs]) :- norm(A, B), norm_args(As, Bs).

hide_cwd(X, Y) :-
    working_directory(D, D),
    ( sub_atom(X, B, L, A, D)
    -> sub_atom(X, 0, B, _, Pre), S is B + L, sub_atom(X, S, A, 0, Post), atomic_list_concat([Pre, 'CWD/', Post], Y)
    ;  atom(X) -> Y = X ; atom_string(Y, X) ).

% a variable written into an atom or a string (`_G123`, `_123`) has a name of the run: its number goes
hide_vars(X, Y) :-
    atom(X), sub_atom(X, _, 1, _, '_'), atom_codes(X, Cs), hide_codes(Cs, 0' , Ds), Cs \== Ds, !, atom_codes(Y, Ds).
hide_vars(X, X).
hide_codes([], _, []).
hide_codes([0'_, C|Cs], P, [0'_, 0'N|Ds]) :-
    \+ code_type(P, csym), code_type(C, digit), !, drop_digits(Cs, Es), hide_codes(Es, 0'N, Ds).
hide_codes([C|Cs], _, [C|Ds]) :- hide_codes(Cs, C, Ds).
drop_digits([C|Cs], Es) :- code_type(C, digit), !, drop_digits(Cs, Es).
drop_digits(Es, Es).

% the streams that a sequence's variables hold after it ran
streams_of(T, []) :- var(T), !.
streams_of(T, [T]) :- blob(T, stream), !.
streams_of(T, L) :- compound(T), !, compound_name_arguments(T, _, As), maplist(streams_of, As, Ls), append(Ls, L).
streams_of(_, []).
dedup([], []).
dedup([X|Xs], [X|Ys]) :- exclude(==(X), Xs, Xs1), dedup(Xs1, Ys).

stream_lines([], []).
stream_lines([S|Ss], [L|Ls]) :-
    catch(findall(P, ( stream_property(S, P), \+ P = file_no(_) ), Ps), E, Ps = ex(E)),
    text_of(props(Ps), L), stream_lines(Ss, Ls).

close_all([]).
close_all([S|Ss]) :- catch(close(S, [force(true)]), _, true), close_all(Ss).

seen_all(0) :- !.
seen_all(N) :- catch(seen, _, true), catch(told, _, true), M is N - 1, seen_all(M).

free_all([]).
free_all([new_memory_file(M)|T]) :- !, catch(free_memory_file(M), _, true), free_all(T).
free_all([_|T]) :- free_all(T).

% the files a sequence may make: f<I>_1 and f<I>_2; their bytes, then they go
file_lines(I, Ls) :- findall(L, ( member(K, [1, 2]), file_of(I, K, F), exists_file(F), bytes(F, L0), text_of(file(K, L0), L) ), Ls).
file_of(I, K, F) :- atomic_list_concat([f, I, '_', K], F).
bytes(F, L) :- catch(( open(F, read, S, [type(binary)]), read_stream_to_codes(S, L), close(S) ), E, L = ex(E)).

format_atom_(F, Args, A) :- format(atom(A), F, Args).

% make a file of the given bytes
mk(F, Bytes) :- open(F, write, S, [type(binary)]), maplist(put_byte(S), Bytes), close(S).
