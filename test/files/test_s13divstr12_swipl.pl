% The rows of test_s13divstr12_swipl.jl: aliases that are no plain names, stream_pair/3 and temporary files (os/pl-file.c,
% os/pl-os.c). all(-Text): one line `Name-Answer` per row.
row(alias_nil,     (open('/dev/null', read, _, [alias([])]), get_char([], C), close([])), C).
row(alias_empty,   (open('/dev/null', read, _, [alias('')]), get_char('', C), close('')), C).
row(alias_std,     open('/dev/null', read, _, [alias(user_input)]), ok).
row(alias_proto,   open('/dev/null', read, _, [alias(protocol)]), ok).
row(alias_twice,   (open('/dev/null', read, S, [alias(ds12a)]), catch(open('/dev/null', read, _, [alias(ds12a)]), E, true), close(S), E = error(F, _)), F).
row(pair_closed,   (open_null_stream(S), open('/dev/null', read, R), stream_pair(P, R, S), close(S), close(R), stream_pair(P, A, B), var(A), var(B)), ok).
row(pair_half,     (open_null_stream(S), open('/dev/null', read, R), stream_pair(P, R, S), close(S), stream_pair(P, A, B), A == R, var(B), close(R)), ok).
row(pair_alias,    (stream_pair(user_input, A, B), var(B)), A).
row(pair_integer,  stream_pair(1, _, _), ok).
row(pair_unbound,  (open_null_stream(S), stream_pair(_, _, S)), ok).
row(pair_no_input, (open_null_stream(S), stream_pair(_, foo, S)), ok).
row(tmp_deleted,   ('$tmp_file_stream'(txt, utf8, F, S), close(S), exists_file(F), delete_file(F), \+ exists_file(F)), ok).
row(system_io,     (open_null_stream(S), set_stream(S, alias(ds12b)), set_stream(S, alias(ds12c)), set_system_IO(user_input, ds12b, ds12c)), ok).

run(G, V, R) :-
    catch((call(G) -> R = yes(V) ; R = no), E, true),
    (   nonvar(E)
    ->  (   E = error(F, _) -> true ; F = E ),
        R = ex(F)
    ;   true
    ).

text(ex(existence_error(T, _)), ex(existence_error(T))) :- T \== stream, !.
text(ex(permission_error(A, B, _)), ex(permission_error(A, B))) :- !.
text(R, R).

all(Text) :-
    findall(N-T, (row(N, G, V), run(G, V, R), text(R, T)), L),
    with_output_to(atom(Text), forall(member(X, L), (print_row(X), nl))).

print_row(X) :-
    \+ \+ ( numbervars(X, 0, _), write_term(X, [quoted(true), numbervars(true)]) ).
