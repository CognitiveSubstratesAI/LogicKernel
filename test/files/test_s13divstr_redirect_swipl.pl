% Rows of test_s13divstr_redirect_swipl.jl (S13DIVSTR4): r(Name, Answer). all/1 answers one line for each.
nc(G, R) :- catch((G -> R = yes ; R = no), error(E, _), R = E).
rd(0, _) :- !.
rd(N, S) :- get_code(S, _), N1 is N-1, rd(N1, S).
early(T0, Max, R) :- get_time(T), D is T-T0, (D < Max -> R = early ; R = late).
sig(G, S, R) :- thread_self(Me), thread_create((sleep(0.5), thread_signal(Me, S)), Id), catch((G, R = done), E, R = ex(E)), thread_join(Id, _).
% bom(false): else open/3 itself waits for the first bytes
pipe(C, S) :- open(pipe(C), read, S, [bom(false)]).
opts(O, R) :- catch(open('s13divstr4_none', read, _, O), error(E, _), true), R = E.

r(enc, [E, B, A]) :- with_output_to(atom(A), (current_output(S), stream_property(S, encoding(E)), write('a\u00e9'), byte_count(S, B))).
r(enc_wide, [B, C, A]) :- with_output_to(string(A), (current_output(S), write('\u20ac\U0001F600'), byte_count(S, B), character_count(S, C))).
r(format_enc, A) :- format(atom(A), '~@', [(current_output(S), stream_property(S, encoding(E)), write(E))]).
r(codes, C) :- with_output_to(codes(C), write('x\U0001F600')).
r(codes_tail, [C, T]) :- with_output_to(codes(C, T), write('\u00e9y')), T = [end].
r(chars_tail, [C, T]) :- with_output_to(chars(C, T), write('\u20acy')), T = [end].
r(empty, [A, S, C, D]) :- with_output_to(atom(A), true), with_output_to(string(S), true), with_output_to(codes(C), true), with_output_to(codes(D0, T), true), (D0 == T -> D = same ; D = differ).
r(nul, [N, L]) :- with_output_to(atom(A), put_char('\000\')), atom_length(A, N), atom_codes(A, L).
r(column, A) :- format(atom(A), '~w~t~10|~w~t~w~20|', ['\u20ac\u00e9', b, '\U0001F600']).
r(bound, [X, Y]) :- nc(with_output_to(atom('\u20ac'), write('\u20ac')), X), nc(with_output_to(atom(a), write('\u20ac')), Y).
r(popped, [A, R]) :- current_output(O), open_null_stream(N), set_output(N), with_output_to(atom(A), (write(x), close(N))), current_output(C), (stream_property(C, alias(user_output)) -> R = user_output ; R = other), set_output(O).
r(locale_first, E) :- opts([locale(foo), type(1)], E).
r(type_first, E) :- opts([type(1), locale(foo)], E).
r(locale_type, E) :- opts([locale(1)], E).
r(null_locale, R) :- open_null_stream(N), stream_property(N, locale(L)), with_output_to(atom(_), (current_output(S), stream_property(S, locale(M)))), (L == M -> R = same ; R = differ), close(N).
r(wait_held, [R, E]) :- open(pipe('head -c 20000 /dev/zero | tr "\\000" a; sleep 3'), read, S), rd(4096, S), get_time(T0), wait_for_input([S], L, 2), early(T0, 1.5, E), (L == [S] -> R = ready ; R = L), close(S).
r(wait_throw, [R, E]) :- pipe('sleep 3; echo a', S), get_time(T0), sig(wait_for_input([S], _, 3), throw(stop), R), early(T0, 2, E), close(S).
r(wait_again, [R, L, E]) :- pipe('sleep 4; echo a', S), get_time(T0), sig(wait_for_input([S], L, 1), true, R), early(T0, 1.4, E), close(S).
all(A) :- findall(L, (clause(r(N, _), _), (catch(r(N, R), E, R = raised(E)) -> true ; R = failed), format(atom(L), "~w: ~q", [N, R])), Ls), atomic_list_concat(Ls, '\n', A).
