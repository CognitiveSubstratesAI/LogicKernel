% The rows of test_s13divstr6_swipl.jl: r(Name, Result). all/1 answers one line per row.
r(concat_both, L) :- findall(X-Y, (freeze(X, true), atom_concat(X, Y, ab)), L).
r(concat_right, L) :- findall(Y, (freeze(Y, true), atom_concat(a, Y, ab)), L).
r(concat_left, L) :- findall(X, (freeze(X, true), atom_concat(X, b, ab)), L).
r(concat_result, L) :- findall(Z, (freeze(Z, true), atom_concat(a, b, Z)), L).
r(concat_string, L) :- findall(X-Y, (freeze(Y, true), string_concat(X, Y, "ab")), L).
r(concat_goal, L) :- findall(X, (freeze(X, X \== ''), atom_concat(X, _, ab)), L).
r(concat_unbound, E) :- freeze(X, true), catch(atom_concat(X, b, _), error(E, _), true).
r(codes, X) :- freeze(X, true), atom_codes(X, "ab").
r(chars, X) :- freeze(X, true), string_chars(X, [a, b]).
r(length, E) :- freeze(X, true), catch(atom_length(X, _), error(E, _), true).
r(sub, E) :- freeze(X, true), catch(sub_atom(X, _, _, _, a), error(E, _), true).
r(partial, E) :- freeze(X, true), catch(atom_length([a|X], _), error(E, _), true).
r(written, A) :- term_to_atom(f('\u0142 b', '\u00e9', "x"), A).
all(A) :- findall(L, (clause(r(N, _), _), (catch(r(N, R), E, R = raised(E)) -> true ; R = failed), format(atom(L), "~w: ~q", [N, R])), Ls), atomic_list_concat(Ls, '\n', A).
