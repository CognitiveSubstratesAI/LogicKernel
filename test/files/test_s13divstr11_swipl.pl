% The rows of test_s13divstr11_swipl.jl: wait_for_input/3 whose ready list does not unify, prompt/2, prompt1/1, protocol/1 and
% see/1, tell/1 and their kin (os/pl-file.c). all(-Text): one line `Name-Answer` per row.
row(one_ready,      (ready('echo a', S), wait_for_input([S], L, 5), length(L, N)), N).
row(one_closed,     (ready('echo a', S), wait_for_input([S], [], 5)), ok).
row(one_other,      (ready('echo a', S), wait_for_input([S], [x], 5)), ok).
row(one_atom,       (ready('echo a', S), wait_for_input([S], foo, 5)), ok).
row(one_longer,     (ready('echo a', S), wait_for_input([S], [_,b], 5)), ok).
row(two_ready,      (ready('echo a', S), ready('echo b', T), wait_for_input([S,T], L, 5), length(L, N)), N).
row(two_closed,     (ready('echo a', S), ready('echo b', T), wait_for_input([S,T], [], 5)), ok).
row(two_shorter,    (ready('echo a', S), ready('echo b', T), wait_for_input([S,T], [_], 5)), ok).
row(two_longer,     (ready('echo a', S), ready('echo b', T), wait_for_input([S,T], [_,_,_], 5)), ok).
row(buffered,       (ready('echo a', S), peek_char(S, C), wait_for_input([S], L, 5), length(L, N)), C/N).
row(buffered_closed,(ready('echo a', S), peek_char(S, _), wait_for_input([S], [], 5)), ok).
row(none_list,      wait_for_input([], L, 0), L).
row(none_atom,      wait_for_input([], foo, 0), ok).
row(not_input,      (tmp(F), open(F, write, S), wait_for_input([S], _, 0)), ok).
row(no_stream,      wait_for_input([no_such_stream], _, 0), ok).
row(prompt_same,    (prompt(P, P), prompt(Q, Q), P == Q), ok).
row(prompt_set,     (prompt(O, 'new> '), prompt(N, O)), N).
row(prompt_other,   prompt(no_such_prompt, x), ok).
row(prompt_type,    prompt(_, 12), ok).
row(prompt_var,     (prompt(_, V), atom(V)), ok).
row(prompt1_atom,   (prompt1(abc), prompt1(X)), X).
row(prompt1_string, (prompt1("de f"), prompt1(X)), X).
row(prompt1_int,    (prompt1(12), prompt1(X)), X).
row(prompt1_wide,   (prompt1("\u20AC"), prompt1(X), atom_codes(X, L)), L).
row(prompt1_type,   prompt1(f(x)), ok).
row(protocol_off,   protocolling(_), ok).
row(protocol_on,    (protocol('p.txt'), protocolling(X), noprotocol), X).
row(protocol_gone,  protocolling(_), ok).
row(tell_file,      (tell('t.txt'), telling(S), write(hello), told, telling(U), S \== U), U).
row(tell_text,      (open('t.txt', read, S), read_term(S, T, []), close(S)), T).
row(append_file,    (append('t.txt'), write(' + 1.'), nl, told, open('t.txt', read, S), read(S, T), close(S)), T).
row(tell_twice,     (tell('u.txt'), telling(S1), tell(user), telling(U), tell('u.txt'), telling(S2), told, (S1 == S2 -> E = same ; E = other)), U/E).
row(see_file,       (see('t.txt'), read(T), seen, seeing(U)), T/U).
row(see_twice,      (see('t.txt'), get_char(A), see(user), seeing(U), see('t.txt'), get_char(B), seen), A/U/B).
row(see_missing,    see('no_such_file.txt'), ok).
row(see_type,       see(12), ok).
row(tell_var,       tell(_), ok).
row(seen_user,      (seen, seeing(U)), U).
row(told_user,      (told, telling(U)), U).

ready(Cmd, S) :-
    open(pipe(Cmd), read, S, [bom(false)]),
    wait_for_input([S], _, 20).

tmp('w.txt').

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
