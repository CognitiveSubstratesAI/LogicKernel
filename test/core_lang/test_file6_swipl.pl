% ORIGINAL: the rows of test/core_lang/test_file6_swipl.jl — no swipl-devel counterpart.
% tell/1, append/1, told/0, telling/1, see/1, seen/0, seeing/1, fill_buffer/1, peek_string/3, copy_stream_data/2,3
% (pl-file.c). Each `tN(R)` is one row; test_file6_swipl.out holds swipl 10.1.20's answers (18168e62). The test makes
% lk_f6_a, lk_f6_b, lk_f6_u8 and lk_f6_e in a fresh working directory; the rows make their own output files there.
% UNVERIFIED on the kernel: gate decides
ro(S) :- open(lk_f6_a, read, S).
ro8(S) :- open(lk_f6_u8, read, S, [encoding(utf8)]).
% the outcome of G: ok, failed or raised(Formal); the stream S is written as '<S>'
err(G, S, R) :- catch(( G -> R0 = ok ; R0 = failed ), error(E, _), R0 = raised(E)), hide(R0, S, R).
hide(T, S, R) :- T == S, !, R = '<S>'.
hide(T, S, R) :- compound(T), !, T =.. [F|As], hidel(As, S, Bs), R =.. [F|Bs].
hide(T, _, T).
hidel([], _, []).
hidel([H|T], S, [H2|T2]) :- hide(H, S, H2), hidel(T, S, T2).
yn(G, R) :- ( G -> R = yes ; R = no ).
% the characters of a file, as an atom (the file read as UTF-8)
slurp(F, A) :- open(F, read, S, [encoding(utf8)]), codes(S, Cs), close(S), atom_codes(A, Cs).
codes(S, Cs) :- get_code(S, C), ( C == -1 -> Cs = [] ; Cs = [C|T], codes(S, T) ).
sumc([], S, S).
sumc([C|T], S0, S) :- S1 is S0 + C, sumc(T, S1, S).
% a file of 5000 characters (more than the 4096-byte buffer)
big :- open(lk_f6_big, write, S), rep(5000, S), close(S).
rep(0, _) :- !.
rep(N, S) :- C is 97 + N mod 26, put_code(S, C), M is N-1, rep(M, S).
% --- tell/1, append/1, told/0, telling/1
t0(R) :- tell(lk_f6_o0), write(abc), told, slurp(lk_f6_o0, R).
t1(R) :- tell(lk_f6_o1), write(ab), told, append(lk_f6_o1), write(cd), told, slurp(lk_f6_o1, R).
t2(R) :- tell(lk_f6_o2), write(xxxx), told, tell(lk_f6_o2), write(y), told, slurp(lk_f6_o2, R).
t3(R) :- telling(R).
t4(R) :- tell(lk_f6_o4), telling(S), current_output(O), yn(S == O, A), told, telling(U), R = A-U.
t5(R) :- tell(lk_f6_o5), telling(S1), write(one), tell(lk_f6_o5), telling(S2), write(two), yn(S1 == S2, Y), told, telling(U),
    slurp(lk_f6_o5, A), R = Y-U-A.
t6(R) :- tell(lk_f6_o6a), tell(lk_f6_o6b), write(b), told, write(a), told, slurp(lk_f6_o6a, A), slurp(lk_f6_o6b, B), R = A-B.
t7(R) :- tell(user), telling(R).
t8(R) :- err(told, _, R).
t9(R) :- open(lk_f6_o9, write, S, [alias(lk_f6_al9)]), tell(lk_f6_al9), write(q), telling(T), yn(T == S, Y), told,
    yn(is_stream(S), Z), slurp(lk_f6_o9, A), R = Y-Z-A.
t10(R) :- open(lk_f6_o10, write, S), tell(S), write(z), told, slurp(lk_f6_o10, A), yn(is_stream(S), Z), R = A-Z.
t11(R) :- err(tell(_), _, R).
t12(R) :- err(tell(f(x)), _, R).
t13(R) :- err(tell(1), _, R).
t14(R) :- err(tell('lk_f6_nodir/f'), _, R).
t15(R) :- append(lk_f6_o15), write(x), told, slurp(lk_f6_o15, R).
t16(R) :- err(append(_), _, R).
t17(R) :- err(append(f(x)), _, R).
t18(R) :- tell(lk_f6_o18), current_output(S), close(S), telling(T), R = T.
t19(R) :- tell(lk_f6_o19), write(a), tell(user), telling(T), told, telling(U), R = T-U.
% --- see/1, seen/0, seeing/1
t20(R) :- see(lk_f6_a), get_char(C), get_char(D), seeing(S), current_input(I), yn(S == I, Y), seen, seeing(U), R = C-D-Y-U.
t21(R) :- see(lk_f6_a), get_char(C), seeing(S1), see(lk_f6_a), get_char(D), seeing(S2), yn(S1 == S2, Y), seen, R = C-D-Y.
t22(R) :- see(lk_f6_a), get_char(C), see(lk_f6_b), get_char(D), seen, get_char(E), seen, R = C-D-E.
t23(R) :- see(user), seeing(R).
t24(R) :- err(seen, _, R).
t25(R) :- err(see(lk_f6_nofile), _, R).
t26(R) :- err(see(_), _, R).
t27(R) :- open(lk_f6_a, read, S, [alias(lk_f6_ra)]), see(lk_f6_ra), get_char(C), seeing(T), yn(T == S, Y), seen,
    yn(is_stream(S), Z), R = C-Y-Z.
t28(R) :- see(lk_f6_a), get_char(C), seen, see(lk_f6_a), get_char(D), seen, R = C-D.
t29(R) :- ro(S), see(S), get_char(C), get_char(D), seeing(T), yn(T == S, Y), seen, yn(is_stream(S), Z), R = C-D-Y-Z.
t30(R) :- err(see(f(x)), _, R).
t31(R) :- seeing(R).
t33(R) :- see(lk_f6_a), tell(lk_f6_o33), current_input(I), current_output(O), copy_stream_data(I, O, 3), seen, told,
    slurp(lk_f6_o33, R).
t34(R) :- see(lk_f6_u8), get_code(C), seen, R = C.
% --- fill_buffer/1 and peek_string/3
t40(R) :- ro(S), fill_buffer(S), peek_string(S, 3, Str), get_char(S, C), close(S), R = Str-C.
t41(R) :- ro(S), peek_string(S, 3, Str), get_char(S, C), close(S), R = Str-C.
t42(R) :- ro(S), peek_string(S, 1000000, Str), codes(S, Cs), close(S), length(Cs, N), R = Str-N.
t43(R) :- ro(S), peek_string(S, 0, Str), close(S), R = Str.
t44(R) :- ro8(S), peek_string(S, 3, Str), get_code(S, C), close(S), R = Str-C.
t45(R) :- ro8(S), peek_string(S, 5, Str), close(S), R = Str.
t46(R) :- open(lk_f6_e, read, S), peek_string(S, 3, Str), get_char(S, C), close(S), R = Str-C.
t47(R) :- ro(S), err(peek_string(S, -1, _), S, R0), close(S), R = R0.
t48(R) :- ro(S), err(peek_string(S, a, _), S, R0), close(S), R = R0.
t49(R) :- ro(S), yn(peek_string(S, 3, "abc"), A), yn(peek_string(S, 3, "abd"), B), yn(peek_string(S, 3, abc), C), close(S),
    R = A-B-C.
t50(R) :- open(lk_f6_o50, write, S), err(peek_string(S, 3, _), S, R0), close(S), R = R0.
t51(R) :- ro(S), peek_string(S, 2, A), get_char(S, C), peek_string(S, 3, B), close(S), R = A-C-B.
t52(R) :- ro(S), close(S), err(peek_string(S, 3, _), S, R0), R = R0.
t53(R) :- ro(S), err(peek_string(S, _, _), S, R0), close(S), R = R0.
t54(R) :- ro(S), peek_string(S, 1000000, A), peek_string(S, 1000000, B), close(S), R = A-B.
t55(R) :- open(lk_f6_a, read, S, [buffer(false)]), err(fill_buffer(S), S, R0), close(S), R = R0.
t56(R) :- open(lk_f6_e, read, S), err(fill_buffer(S), S, R0), yn(at_end_of_stream(S), E), close(S), R = R0-E.
t57(R) :- ro(S), close(S), err(fill_buffer(S), S, R0), R = R0.
t58(R) :- open(lk_f6_o58, write, S), err(fill_buffer(S), S, R0), close(S), R = R0.
t59(R) :- ro(S), fill_buffer(S), fill_buffer(S), peek_string(S, 100, Str), close(S), R = Str.
t60(R) :- ro(S), codes(S, _), err(fill_buffer(S), S, R0), close(S), R = R0.
t61(R) :- big, open(lk_f6_big, read, S), peek_string(S, 4500, Str), string_length(Str, L), string_codes(Str, Cs),
    sumc(Cs, 0, Sum), codes(S, All), close(S), length(All, N), R = L-Sum-N.
t62(R) :- big, open(lk_f6_big, read, S), fill_buffer(S), peek_string(S, 100000, Str), string_length(Str, L),
    string_codes(Str, Cs), sumc(Cs, 0, Sum), get_code(S, C), close(S), R = L-Sum-C.
t63(R) :- ro(S), fill_buffer(S), fill_buffer(S), get_char(S, C), close(S), R = C.
% --- copy_stream_data/2,3
t70(R) :- ro(I), open(lk_f6_c70, write, O), copy_stream_data(I, O), close(I), close(O), slurp(lk_f6_c70, R).
t71(R) :- ro(I), open(lk_f6_c71, write, O), copy_stream_data(I, O, 2), get_char(I, C), close(I), close(O),
    slurp(lk_f6_c71, A), R = A-C.
t72(R) :- ro(I), open(lk_f6_c72, write, O), copy_stream_data(I, O, 100), close(I), close(O), slurp(lk_f6_c72, R).
t73(R) :- ro(I), open(lk_f6_c73, write, O), copy_stream_data(I, O, 0), get_char(I, C), close(I), close(O),
    slurp(lk_f6_c73, A), R = A-C.
t74(R) :- ro(I), open(lk_f6_c74, write, O), copy_stream_data(I, O, -1), get_char(I, C), close(I), close(O),
    slurp(lk_f6_c74, A), R = A-C.
t75(R) :- ro(I), open(lk_f6_c75, write, O), err(copy_stream_data(I, O, a), I, R0), close(I), close(O), R = R0.
t76(R) :- ro8(I), open(lk_f6_c76, write, O, [encoding(utf8)]), copy_stream_data(I, O, 3), close(I), close(O),
    slurp(lk_f6_c76, R).
t77(R) :- ro8(I), open(lk_f6_c77, write, O, [encoding(utf8)]), copy_stream_data(I, O), close(I), close(O), slurp(lk_f6_c77, R).
t78(R) :- ro(I), close(I), open(lk_f6_c78, write, O), err(copy_stream_data(I, O), I, R0), close(O), R = R0.
t79(R) :- ro(I), open(lk_f6_c79, write, O), close(O), err(copy_stream_data(I, O), O, R0), close(I), R = R0.
t80(R) :- ro(I), ro(O), err(copy_stream_data(I, O), O, R0), close(I), close(O), R = R0.
t81(R) :- open(lk_f6_o81, write, I), open(lk_f6_c81, write, O), err(copy_stream_data(I, O), I, R0), close(I), close(O), R = R0.
t82(R) :- big, open(lk_f6_big, read, I), open(lk_f6_c82, write, O), copy_stream_data(I, O), close(I), close(O),
    slurp(lk_f6_c82, A), atom_length(A, L), R = L.
t83(R) :- big, open(lk_f6_big, read, I), open(lk_f6_c83, write, O), copy_stream_data(I, O, 4096), get_code(I, C), close(I),
    close(O), slurp(lk_f6_c83, A), atom_length(A, L), R = L-C.
t84(R) :- ro(I), get_char(I, _), open(lk_f6_c84, write, O), copy_stream_data(I, O), close(I), close(O), slurp(lk_f6_c84, R).
t85(R) :- ro(I), peek_string(I, 3, _), open(lk_f6_c85, write, O), copy_stream_data(I, O, 2), close(I), close(O),
    slurp(lk_f6_c85, R).
t86(R) :- ro(I), open(lk_f6_c86, write, O), err(copy_stream_data(I, O, _), I, R0), close(I), close(O), R = R0.
t87(R) :- ro(I), open(lk_f6_c87, write, O), err(copy_stream_data(I, O, 2.5), I, R0), close(I), close(O), R = R0.
t88(R) :- ro(I), err(copy_stream_data(I, _), I, R0), close(I), R = R0.
t89(R) :- err(copy_stream_data(_, _), _, R).
t90(R) :- ro(I), ro(O), err(copy_stream_data(I, O, 2), O, R0), close(I), close(O), R = R0.
% --- white-box set-ups: the test reads the kernel's stream table after them (not rows of the differential)
w1(R) :- see(lk_f6_a), R = ok.
w2(R) :- seen, R = ok.
w3(R) :- tell(lk_f6_w3), R = ok.
w4(R) :- told, R = ok.
w5(R) :- open(lk_f6_a, read, _), R = ok.
w6(R) :- open(lk_f6_a, read, S), fill_buffer(S), R = ok.
w7(R) :- open(lk_f6_a, read, S), peek_string(S, 3, _), R = ok.
w8(R) :- big, open(lk_f6_big, read, S), peek_string(S, 4500, _), R = ok.
w9(R) :- big, open(lk_f6_big, read, S), peek_string(S, 100000, _), R = ok.
