% ORIGINAL: the rows of test/files/test_stream_pair_swipl.jl (its predicates are pl-file.c's stream_pair/3, the pair branches of
% get_stream_handle and pl_close, and the SH_NOPAIR users line_count/2 and friends; the first rows are the plunit_stream_pair
% block of tests/core_text/test_io.pl at the pin).
% test/files/test_stream_pair_swipl.pl - PORT-E2's rows. Each `tN(R)` is one row; test_stream_pair_swipl.out holds swipl 10.1.20's
% answers (`ok`, then one line per row: its name and every solution), as the test's driver prints them. An error is caught
% inside the row and answered as err(Formal) with the stream blobs left out; a failure is answered as the atom `failed`.

err(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), R = err(E)).
% the culprit of an error may be a stream blob (its text differs between the two systems): keep the formal's name and first argument only
errk(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), ( E =.. [N, A|_] -> R = err(N, A) ; R = err(E) )).
vb(X, V) :- ( var(X) -> V = unbound ; V = bound ).

% test_io's stream_pair block: a single stream (+Pair is an alias)
t0(R) :- stream_pair(user_input, In, Out), vb(Out, V), R = r(In, V).
t1(R) :- stream_pair(user_output, In, Out), vb(In, V), R = r(V, Out).
% test_io's `close`: a pair of two streams, closed, then written to, then taken apart again
t2(R) :- open_null_stream(S), stream_pair(Pair, user_input, S), close(Pair),
    catch(write(Pair, hello), error(existence_error(T, _), _), true), R = T.
t3(R) :- open_null_stream(S), stream_pair(Pair, user_input, S), close(Pair),
    stream_pair(Pair, In, Out), vb(Out, V), R = r(In, V).

% making a pair
t4(R) :- stream_pair(P, user_input, user_output), stream_pair(P, I, O), R = r(I, O).
t5(R) :- stream_pair(P1, user_input, user_output), stream_pair(P2, user_input, user_output), ( P1 == P2 -> R = same ; R = different ).
t6(R) :- stream_pair(P, user_input, user_output), stream_pair(P, user_input, B), R = B.
t7(R) :- stream_pair(P, user_input, user_output), err(stream_pair(P, user_output, _), R).
t8(R) :- stream_pair(P, user_input, user_output), ( stream_pair(P, _, user_input) -> R = unified ; R = failed ).
t9(R) :- stream_pair(P, user_input, user_output), ( is_stream(P) -> R = stream ; R = no_stream ).
t10(R) :- stream_pair(P, user_input, user_output), ( stream_pair(P, A, B), atom(A), atom(B) -> R = aliases ; R = other ).

% errors of the -Pair mode
t11(R) :- errk(stream_pair(_, foo, user_output), R).
t12(R) :- errk(stream_pair(_, user_input, foo), R).
t13(R) :- errk(stream_pair(_, 1, user_output), R).
t14(R) :- errk(stream_pair(_, user_input, 1), R).
t15(R) :- errk(stream_pair(_, _, user_output), R).
t16(R) :- errk(stream_pair(_, user_input, _), R).
t17(R) :- errk(stream_pair(_, user_output, user_output), R).
t18(R) :- errk(stream_pair(_, user_input, user_input), R).
t19(R) :- errk(stream_pair(_, f(x), user_output), R).

% errors of the +Pair mode: not a stream, not a pair
t20(R) :- errk(stream_pair(foo, _, _), R).
t21(R) :- errk(stream_pair(1, _, _), R).
t22(R) :- errk(stream_pair(f(x), _, _), R).
t23(R) :- errk(stream_pair("str", _, _), R).
t24(R) :- errk(stream_pair([], _, _), R).
t25(R) :- errk(stream_pair(1.5, _, _), R).

% pair and the side its user asks for: write goes to the write side, read to the read side
t26(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    get_char(P, C), close(P), R = C.
t27(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    write(P, hello), close(P), R = ok.
t28(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    peek_char(P, C), close(P), R = C.
t29(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    nl(P), put_char(P, a), close(P), R = ok.
t30(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    ( is_stream(P) -> R = stream ; R = no_stream ), close(P).

% close/1 of a pair, once, twice, after one side was closed
t31(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P), close(P), R = ok.
t32(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P), close(P), close(P), R = ok.
t33(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(In), close(P), R = ok.
t34(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(Out), close(P), R = ok.
t35(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(In), close(Out), close(P), R = ok.
t36(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P),
    stream_pair(P, I, O), vb(I, VI), vb(O, VO), R = r(VI, VO).
t37(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(In),
    stream_pair(P, I, O), vb(I, VI), vb(O, VO), R = r(VI, VO), close(P).
t38(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(Out),
    stream_pair(P, I, O), vb(I, VI), vb(O, VO), R = r(VI, VO), close(P).
t39(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(Out),
    errk(write(P, hello), R), close(P).
t40(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(In),
    errk(get_char(P, _), R), close(P).
t41(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P),
    ( is_stream(P) -> R = stream ; R = no_stream ).
t42(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P),
    errk(get_char(P, _), R).
t43(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P),
    errk(close(P, [force(false)]), R).
t44(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P, [force(true)]), R = ok.
t45(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(P),
    errk(close(In), R).
t46(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out), close(In), close(Out),
    errk(write(P, x), R), close(P).

% the users of PL_get_stream_handle (SH_NOPAIR) and a pair: flag error_ambiguous_stream_pair false (the default): the read side is used
t47(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    current_prolog_flag(error_ambiguous_stream_pair, F), line_count(P, N), close(P), ( integer(N) -> R = r(F, int) ; R = r(F, other) ).
t48(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    line_position(P, N), close(P), ( integer(N) -> R = int ; R = other ).
t49(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    character_count(P, N), close(P), ( integer(N) -> R = int ; R = other ).
% ... and true: the pair is refused, type_error(stream, Pair)
t50(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    setup_call_cleanup(set_prolog_flag(error_ambiguous_stream_pair, true),
                       errk(line_count(P, _), R),
                       set_prolog_flag(error_ambiguous_stream_pair, false)),
    close(P).
t51(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    setup_call_cleanup(set_prolog_flag(error_ambiguous_stream_pair, true),
                       errk(line_position(P, _), R),
                       set_prolog_flag(error_ambiguous_stream_pair, false)),
    close(P).
t52(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    setup_call_cleanup(set_prolog_flag(error_ambiguous_stream_pair, true),
                       errk(set_stream(P, record_position(true)), R),
                       set_prolog_flag(error_ambiguous_stream_pair, false)),
    close(P).
t53(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    setup_call_cleanup(set_prolog_flag(error_ambiguous_stream_pair, true),
                       errk(seek(P, 0, bof, _), R),
                       set_prolog_flag(error_ambiguous_stream_pair, false)),
    close(P).
% the flag does not touch a lookup that asks for a side (write/get_char name it), nor is_stream/1
t54(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    setup_call_cleanup(set_prolog_flag(error_ambiguous_stream_pair, true),
                       ( write(P, x), get_char(P, C), is_stream(P), R = ok(C) ),
                       set_prolog_flag(error_ambiguous_stream_pair, false)),
    close(P).
% a single-sided blob is no pair: SH_NOPAIR does not touch it
t55(R) :- open('/dev/null', read, In),
    setup_call_cleanup(set_prolog_flag(error_ambiguous_stream_pair, true),
                       ( line_count(In, N), integer(N), R = ok ),
                       set_prolog_flag(error_ambiguous_stream_pair, false)),
    close(In).
t56(R) :- open('/dev/null', read, In), stream_pair(In, I, O), vb(O, V), ( I == In -> R = r(same, V) ; R = r(other, V) ), close(In).
t57(R) :- open_null_stream(Out), stream_pair(Out, I, O), vb(I, V), ( O == Out -> R = r(V, same) ; R = r(V, other) ), close(Out).
t58(R) :- open('/dev/null', read, In), close(In), errk(stream_pair(In, _, _), R).

% flag false: the READ side's position answers (the write side's would be another number)
t59(R) :- open('/dev/null', read, In), open_null_stream(Out), nl(Out), nl(Out), stream_pair(P, In, Out),
    line_count(P, N), line_count(Out, M), line_count(In, K), close(P), R = r(N, M, K).
t60(R) :- open('/dev/null', read, In), open_null_stream(Out), write(Out, ab), stream_pair(P, In, Out),
    line_position(P, N), line_position(Out, M), close(P), R = r(N, M).
% '$put_token'/2 takes PL_get_stream_handle: flag true refuses the pair
t61(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    setup_call_cleanup(set_prolog_flag(error_ambiguous_stream_pair, true),
                       errk('$put_token'(P, x), R),
                       set_prolog_flag(error_ambiguous_stream_pair, false)),
    close(P).
t62(R) :- open_null_stream(Out), '$put_token'(Out, x), close(Out), R = ok.

% a lookup that asks for no side and no SH_NOPAIR ("dubious") takes the read side: '$stream_property'/2 (SH_ERRORS|SH_UNLOCKED)
t63(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    '$stream_property'(P, mode(M)), close(P), R = M.
t64(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    ( '$stream_property'(P, input) -> R = input ; R = not_input ), close(P).
t65(R) :- open('/dev/null', read, In), open_null_stream(Out), stream_pair(P, In, Out),
    ( '$stream_property'(P, output) -> R = output ; R = not_output ), close(P).
