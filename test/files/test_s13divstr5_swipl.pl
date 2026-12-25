% Rows of test_s13divstr5_swipl.jl (S13DIVSTR5): r(Name, Answer). all/1 answers one line for each.
nc(G, R) :- catch((G -> R = yes ; R = no), error(E, _), R = E).
msg(G, R) :- catch((G -> R = yes ; R = no), error(E, context(_, M)), (R = E-M0, (var(M) -> M0 = none ; M0 = M))).
file(Name, Text) :- open(Name, write, S), write(S, Text), close(S).
in(S) :- file('s13divstr5_in', 'hello world\nand more\n'), open('s13divstr5_in', read, S).
% the stream argument of an error is its own handle: `stream` in its place
same(S, E, R) :- E = P-M, P =.. [F|As], (append(Bs, [S0|Cs], As), S0 == S -> append(Bs, [stream|Cs], Ds) ; Ds = As), Q =.. [F|Ds], R = Q-M.
append([], L, L).
append([H|T], L, [H|R]) :- append(T, L, R).
pair(G, P, R) :- in(I), open_null_stream(O), stream_pair(P, I, O), set_prolog_flag(error_ambiguous_stream_pair, true), msg(G, R0), set_prolog_flag(error_ambiguous_stream_pair, false), (R0 = _-_ -> same(P, R0, R) ; R = R0), close(I), close(O).

r(seek_pair, R) :- pair(seek(P, 3, bof, _), P, R).
r(size_pair, R) :- pair('$size_stream'(P, _), P, R).
r(count_pair, R) :- pair(byte_count(P, _), P, R).
r(position_pair, R) :- pair(set_stream_position(P, '$stream_position'(1, 1, 1, 1)), P, R).
r(position_negative, [R, B, C]) :- in(S), get_char(S, _), msg(set_stream_position(S, '$stream_position'(0, 1, 0, -5)), R0), same(S, R0, R), byte_count(S, B), character_count(S, C), close(S).
r(position_wraps, [L, P]) :- in(S), set_stream_position(S, '$stream_position'(0, 4294967298, 4294967299, 0)), line_count(S, L), line_position(S, P), close(S).
r(position_float, R) :- in(S), msg(set_stream_position(S, '$stream_position'(0, 1.0, 0, 0)), R), close(S).
r(seek_float, R) :- in(S), msg(seek(S, 1.0, bof, _), R), close(S).
r(seek_negative, R) :- in(S), msg(seek(S, -1, bof, _), R), close(S).
r(seek_method, R) :- in(S), msg(seek(S, 0, foo, _), R), close(S).
r(seek_eof, [A, B, C]) :- in(S), seek(S, -2, eof, A), seek(S, -3, current, B), get_char(S, C), close(S).
r(current_closed, [R1, R2]) :- in(S), close(S), nc(current_input(S), R1), nc(current_output(S), R2).
r(current_alias, [R1, R2]) :- nc(current_input(user_input), R1), nc(current_output(user_output), R2).
r(current_other, R) :- in(S), nc(current_input(S), R), close(S).
r(source, [R, F, L]) :- '$set_source_location'(f1, 7), msg('$set_source_location'(f2, x), R), source_location(F, L).
r(source_unbound, [R, F, L]) :- '$set_source_location'(f1, 7), msg('$set_source_location'(_, 3), R), source_location(F, L).
r(copy, A) :- in(S), with_output_to(atom(A), (current_output(O), copy_stream_data(S, O, 5), put_char('|'), copy_stream_data(S, O))), close(S).
r(copy_len, R) :- in(S), msg(copy_stream_data(S, user_error, x), R), close(S).
all(A) :- findall(L, (clause(r(N, _), _), (catch(r(N, R), E, R = raised(E)) -> true ; R = failed), format(atom(L), "~w: ~q", [N, R])), Ls), atomic_list_concat(Ls, '\n', A).
% (not a row: the stream stays open, test_s13divstr5_swipl.jl looks at its lock)
kept(yes) :- file(kept, abc), open(kept, read, S, [alias(s13divstr5_kept)]), catch(set_stream_position(S, '$stream_position'(0, 1, 0, -5)), _, true).
