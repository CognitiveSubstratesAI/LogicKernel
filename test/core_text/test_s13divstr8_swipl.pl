% The rows of test_s13divstr8_swipl.jl: r(Name, Result), under a stack limit of 4,000,000 bytes. all/1 answers one line per row.
dbl(0, "a") :- !.
dbl(N, S) :- N1 is N-1, dbl(N1, S1), string_concat(S1, S1, S).
big(S) :- dbl(18, S).
small(S) :- dbl(16, S).
lim(G, R) :- current_prolog_flag(stack_limit, Old), set_prolog_flag(stack_limit, 4000000),
    catch((G -> R = true ; R = false), error(E, _), R = E), set_prolog_flag(stack_limit, Old).
loop(0, _, _) :- !.
loop(N, S, G) :- call(G, S, L), L = [_|_], N1 is N-1, loop(N1, S, G).
out(S, L) :- with_output_to(codes(L), write(S)).
bytes(S, L) :- string_bytes(S, L, utf8).
r(codes_big, R) :- big(S), lim(string_codes(S, _), R).
r(chars_big, R) :- big(S), lim(string_chars(S, _), R).
r(acodes_big, R) :- big(S), lim(atom_codes(S, _), R).
r(achars_big, R) :- big(S), lim(atom_chars(S, _), R).
r(name_big, R) :- big(S), lim(name(S, _), R).
r(out_big, R) :- big(S), lim(out(S, _), R).
r(diff_big, R) :- big(S), lim(with_output_to(chars(_, _), write(S)), R).
r(format_big, R) :- big(S), lim(format(codes(_), "~w", [S]), R).
r(bytes_big, R) :- big(S), lim(bytes(S, _), R).
r(codes_bound, R) :- big(S), lim(string_codes(S, [_, _]), R).
r(codes_loop, R) :- small(S), lim(loop(20, S, string_codes), R).
r(chars_loop, R) :- small(S), lim(loop(20, S, string_chars), R).
r(acodes_loop, R) :- small(S), lim(loop(20, S, atom_codes), R).
r(out_loop, R) :- small(S), lim(loop(20, S, out), R).
r(bytes_loop, R) :- small(S), lim(loop(20, S, bytes), R).
r(string_big, R) :- big(S), lim(string_concat(S, "b", _), R).
r(after, L) :- string_codes("ab", L).
names([codes_big, chars_big, acodes_big, achars_big, name_big, out_big, diff_big, format_big, bytes_big, codes_bound,
       codes_loop, chars_loop, acodes_loop, out_loop, bytes_loop, string_big, after]).
all(A) :- names(Ns), findall(L, (member(N, Ns), r(N, R), format(atom(L), "~q", [N-R])), Ls), atomic_list_concat(Ls, '\n', A).
