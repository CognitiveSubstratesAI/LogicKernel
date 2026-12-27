% ORIGINAL: the rows of test/core_lang/test_file4_swipl.jl — no swipl-devel counterpart.
% open_null_stream/1, byte_count/2, character_count/2, set_input/1, set_output/1, get/1 and get/2 (pl-file.c). Each `tN(R)`
% is one row; test_file4_swipl.out holds swipl 10.1.20's answers (18168e62). The test makes lk_f4_a, lk_f4_u8, lk_f4_sp and
% lk_f4_uni in a fresh working directory.
% UNVERIFIED on the kernel: gate decides
ro(S) :- open(lk_f4_a, read, S).
ro8(S) :- open(lk_f4_u8, read, S, [encoding(utf8)]).
sp(S) :- open(lk_f4_sp, read, S).
uni(S) :- open(lk_f4_uni, read, S, [encoding(utf8)]).
wo(S) :- open(lk_f4_out, write, S).
skipn(0, _) :- !.
skipn(N, S) :- get_code(S, _), M is N-1, skipn(M, S).
% the outcome of G: ok, failed or raised(Formal); the stream S is written as '<S>'
err(G, S, R) :- catch(( G -> R0 = ok ; R0 = failed ), error(E, _), R0 = raised(E)), hide(R0, S, R).
hide(T, S, R) :- T == S, !, R = '<S>'.
hide(T, S, R) :- compound(T), !, T =.. [F|As], hidel(As, S, Bs), R =.. [F|Bs].
hide(T, _, T).
hidel([], _, []).
hidel([H|T], S, [H2|T2]) :- hide(H, S, H2), hidel(T, S, T2).
shut(S) :- catch(close(S), error(_, _), true).
yn(G, R) :- ( G -> R = yes ; R = no ).
% --- open_null_stream/1: what is written is counted and dropped
t0(R) :- open_null_stream(S), write(S, abc), byte_count(S, B), character_count(S, C), close(S), R = B-C.
t1(R) :- open_null_stream(S), write(S, 'a\nb'), line_count(S, L), line_position(S, P), close(S), R = L-P.
t2(R) :- open_null_stream(S), atom_codes(A, [233, 28450]), write(S, A), byte_count(S, B), character_count(S, C), close(S), R = B-C.
t3(R) :- open_null_stream(S), '$stream_property'(S, mode(M)), '$stream_property'(S, encoding(E)),
    '$stream_property'(S, type(T)), '$stream_property'(S, buffer(Bf)), close(S), R = [M, E, T, Bf].
t4(R) :- open_null_stream(S), write(S, x), yn(is_stream(S), I), close(S), yn(is_stream(S), J), R = I-J.
t5(R) :- open_null_stream(S), err(get_code(S, _), S, R0), shut(S), R = R0.
t6(R) :- open_null_stream(S), err(peek_code(S, _), S, R0), shut(S), R = R0.
t7(R) :- open_null_stream(A), open_null_stream(B), yn(A == B, R), close(A), close(B).
t8(R) :- open_null_stream(S), format(S, "~w~a~n", [x, y]), byte_count(S, B), line_count(S, L), close(S), R = B-L.
t9(R) :- open_null_stream(S), tab(S, 3), byte_count(S, B), line_position(S, P), close(S), R = B-P.
t10(R) :- open_null_stream(S), write(S, ab), nl(S), line_count(S, L), line_position(S, P), byte_count(S, B), close(S), R = L-P-B.
t11(R) :- open_null_stream(S), err(byte_count(S, 5), S, R0), close(S), R = R0.
t12(R) :- open_null_stream(S), write(S, abc), close(S), err(byte_count(S, _), S, R).
% --- seek/4 and set_stream_position/2 on a null stream (Sseek_null: only an absolute position)
t13(R) :- open_null_stream(S), seek(S, 5, bof, N), byte_count(S, B), close(S), R = N-B.
t14(R) :- open_null_stream(S), write(S, abc), err(seek(S, 0, current, _), S, R0), shut(S), R = R0.
t15(R) :- open_null_stream(S), write(S, abc), ( catch(seek(S, 0, current, N), error(_, _), N = err) -> true ; N = failed ),
    shut(S), R = N.
t16(R) :- open_null_stream(S), write(S, abc), err(seek(S, 0, eof, _), S, R0), shut(S), R = R0.
t17(R) :- open_null_stream(S), write(S, abc), err(seek(S, -1, current, _), S, R0), shut(S), R = R0.
t18(R) :- open_null_stream(S), write(S, abc), '$stream_property'(S, position(P)), write(S, de),
    err(set_stream_position(S, P), S, R0), byte_count(S, B), close(S), R = R0-B.
t19(R) :- open_null_stream(S), write(S, abc), err(seek(S, 7, bof, _), S, R0), byte_count(S, B), close(S), R = R0-B.
% --- set_output/1
t20(R) :- current_output(Old), open_null_stream(S), set_output(S), write(hello), current_output(O), set_output(Old),
    byte_count(S, B), yn(O == S, Same), close(S), R = Same-B.
t21(R) :- current_output(Old), open_null_stream(S), set_output(S), nl, put_char(a), line_count(S, L), set_output(Old),
    close(S), R = L.
t22(R) :- ro(S), err(set_output(S), S, R0), close(S), R = R0.
t23(R) :- err(set_output(foo), _, R).
t24(R) :- err(set_output(_), _, R).
t25(R) :- err(set_output(1), _, R).
t26(R) :- ro(S), close(S), err(set_output(S), S, R).
t27(R) :- err(set_output(user_output), _, R).
t28(R) :- current_output(Old), wo(S), set_output(S), current_output(O), set_output(Old), yn(O == S, R), close(S).
% --- set_input/1
t29(R) :- current_input(Old), ro(S), set_input(S), get_code(C), current_input(I), set_input(Old), yn(I == S, Same),
    close(S), R = Same-C.
t30(R) :- open_null_stream(S), err(set_input(S), S, R0), close(S), R = R0.
t31(R) :- wo(S), err(set_input(S), S, R0), shut(S), R = R0.
t32(R) :- err(set_input(foo), _, R).
t33(R) :- err(set_input(_), _, R).
t34(R) :- err(set_input(1), _, R).
t35(R) :- ro(S), close(S), err(set_input(S), S, R).
t36(R) :- err(set_input(user_input), _, R).
t37(R) :- current_input(Old), sp(S), set_input(S), get(C), set_input(Old), close(S), R = C.
% --- byte_count/2 and character_count/2 on an input stream
t38(R) :- ro(S), byte_count(S, B), character_count(S, C), close(S), R = B-C.
t39(R) :- ro(S), skipn(3, S), byte_count(S, B), character_count(S, C), line_count(S, L), close(S), R = B-C-L.
t40(R) :- ro(S), skipn(11, S), byte_count(S, B), character_count(S, C), line_count(S, L), close(S), R = B-C-L.
t41(R) :- ro8(S), skipn(3, S), byte_count(S, B), character_count(S, C), close(S), R = B-C.
t42(R) :- ro8(S), skipn(5, S), byte_count(S, B), character_count(S, C), line_count(S, L), close(S), R = B-C-L.
t43(R) :- err(byte_count(foo, _), _, R).
t44(R) :- err(byte_count(_, _), _, R).
t45(R) :- err(character_count(foo, _), _, R).
t46(R) :- err(character_count(_, _), _, R).
t47(R) :- err(byte_count(1, _), _, R).
t48(R) :- ro(S), close(S), err(character_count(S, _), S, R).
t49(R) :- ro(S), err(byte_count(S, 5), S, R0), close(S), R = R0.
t50(R) :- ro(S), err(byte_count(S, a), S, R0), close(S), R = R0.
t51(R) :- ro(S), set_stream(S, record_position(false)), err(byte_count(S, _), S, R0), shut(S), R = R0.
t52(R) :- ro(S), set_stream(S, record_position(false)), err(character_count(S, _), S, R0), shut(S), R = R0.
t53(R) :- ro(S), skipn(3, S), byte_count(S, 3), character_count(S, 3), close(S), R = ok.
% --- get/1 and get/2: the next character that is not layout, -1 at the end
t54(R) :- sp(S), get(S, A), get(S, B), get(S, C), get(S, D), get(S, E), close(S), R = [A, B, C, D, E].
t55(R) :- sp(S), err(get(S, 0'y), S, R0), get(S, C), close(S), R = R0-C.
t56(R) :- sp(S), err(get(S, 120), S, R0), close(S), R = R0.
t57(R) :- wo(S), err(get(S, _), S, R0), shut(S), R = R0.
t58(R) :- err(get(foo, _), _, R).
t59(R) :- err(get(_, _), _, R).
t60(R) :- open(lk_f4_a, read, S, [type(binary)]), err(get(S, _), S, R0), close(S), R = R0.
t61(R) :- sp(S), skipn(9, S), err(get(S, 5), S, R0), close(S), R = R0.
t62(R) :- sp(S), skipn(9, S), get(S, C), close(S), R = C.
t63(R) :- sp(S), err(get(S, a), S, R0), close(S), R = R0.
t64(R) :- sp(S), get(S, _), get_code(S, C), close(S), R = C.
t65(R) :- sp(S), get(S, _), line_count(S, L), byte_count(S, B), close(S), R = L-B.
t66(R) :- uni(S), get(S, C), get(S, D), close(S), R = C-D.
t67(R) :- ro(S), get(S, C), get(S, D), close(S), R = C-D.
t68(R) :- sp(S), err(get(S, -1), S, R0), close(S), R = R0.
t69(R) :- sp(S), skipn(9, S), get(S, A), err(get(S, B), S, R0), close(S), R = A-R0-B.
t70(R) :- err(get(user_error, _), _, R).
t71(R) :- open_null_stream(S), err(get(S, _), S, R0), shut(S), R = R0.
