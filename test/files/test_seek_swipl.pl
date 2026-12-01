% ORIGINAL: the rows of test/files/test_seek_swipl.jl — no swipl-devel counterpart.
% seek/4, set_stream_position/2 and set_end_of_stream/1 (pl-file.c). Each `tN(R)` is one row; test_seek_swipl.out
% holds swipl 10.1.20's answers (18168e62). The test makes lk_seek_in and lk_seek_u8 in a fresh working directory.
% UNVERIFIED on the kernel: gate decides
ro(S) :- open(lk_seek_in, read, S).
ro8(S) :- open(lk_seek_u8, read, S, [encoding(utf8)]).
wo(S) :- open(lk_seek_out, write, S).
rall(S, Cs) :- get_code(S, C), ( C == -1 -> Cs = [] ; Cs = [C|T], rall(S, T) ).
outtext(T) :- open(lk_seek_out, read, S), rall(S, Cs), close(S), atom_codes(T, Cs).
skipn(0, _) :- !.
skipn(N, S) :- get_code(S, _), M is N-1, skipn(M, S).
pos(S, P) :- '$stream_property'(S, position(P)).
eos(S, E) :- '$stream_property'(S, end_of_stream(E)).
errflag(S, E) :- '$stream_property'(S, error(E)).
% the outcome of G: ok, failed or raised(Formal, Message); the stream S is written as '<S>'
err(G, S, R) :- catch(( G -> R0 = ok ; R0 = failed ), error(E, C), (cmsg(C, M), R0 = raised(E, M))), hide(R0, S, R).
full(G, S, R) :- catch(( G -> R0 = ok ; R0 = failed ), error(E, C), R0 = raised(E, C)), hide(R0, S, R).
cmsg(C, M) :- nonvar(C), C = context(_, M0), !, M = M0.
cmsg(_, nocontext).
hide(T, S, R) :- T == S, !, R = '<S>'.
hide(T, S, R) :- compound(T), !, T =.. [F|As], hidel(As, S, Bs), R =.. [F|Bs].
hide(T, _, T).
hidel([], _, []).
hidel([H|T], S, [H2|T2]) :- hide(H, S, H2), hidel(T, S, T2).
shut(S) :- catch(close(S), error(_, _), true).
% --- seek/4 on a file
t0(R) :- ro(S), seek(S, 4, bof, N), get_code(S, C), close(S), R = N-C.
t1(R) :- ro(S), get_code(S, _), seek(S, 2, current, N), get_code(S, C), close(S), R = N-C.
t2(R) :- ro(S), skipn(2, S), seek(S, -1, current, N), get_code(S, C), close(S), R = N-C.
t3(R) :- ro(S), skipn(3, S), seek(S, 0, current, N), get_code(S, C), close(S), R = N-C.
t4(R) :- ro(S), seek(S, -2, eof, N), get_code(S, C), close(S), R = N-C.
t5(R) :- ro(S), seek(S, 0, eof, N), get_code(S, C), close(S), R = N-C.
t6(R) :- ro(S), seek(S, 100, bof, N), get_code(S, C), close(S), R = N-C.
t7(R) :- ro(S), get_code(S, _), seek(S, 100, bof, N), get_code(S, C), close(S), R = N-C.
t8(R) :- ro(S), get_code(S, _), seek(S, 0, bof, N), get_code(S, C), close(S), R = N-C.
t9(R) :- ro(S), get_code(S, _), seek(S, 18, bof, N), get_code(S, C), close(S), R = N-C.
t10(R) :- ro(S), get_code(S, _), seek(S, 19, bof, N), get_code(S, C), close(S), R = N-C.
t11(R) :- ro(S), get_code(S, _), seek(S, 5, bof, _), pos(S, P), close(S), R = P.
t12(R) :- ro(S), seek(S, 1, bof, _), line_count(S, L), line_position(S, Q), close(S), R = L-Q.
t13(R) :- ro(S), skipn(13, S), seek(S, 0, bof, _), pos(S, P0), get_code(S, C), pos(S, P1), close(S), R = r(P0, C, P1).
t14(R) :- ro(S), rall(S, _), eos(S, E0), seek(S, 0, bof, _), eos(S, E1), get_code(S, C), close(S), R = r(E0, E1, C).
t15(R) :- ro(S), rall(S, _), get_code(S, _), eos(S, E0), seek(S, 2, bof, _), eos(S, E1), get_code(S, C), close(S), R = r(E0, E1, C).
t16(R) :- ro(S), seek(S, 1, bof, N), seek(S, 1, current, M), close(S), R = N-M.
t17(R) :- ro(S), err(seek(S, 3, bof, 99), S, R0), get_code(S, C), close(S), R = R0-C.
t18(R) :- ro(S), err(seek(S, 3, bof, 3), S, R0), close(S), R = R0.
t19(R) :- open(lk_seek_in, read, S, [alias(lk_seek_a)]), seek(lk_seek_a, 6, bof, N), get_code(lk_seek_a, C), close(S), R = N-C.
% --- seek/4 in units of the encoding
t20(R) :- ro8(S), seek(S, 3, bof, N), get_code(S, C), pos(S, P), close(S), R = r(N, C, P).
t21(R) :- ro(S), set_stream(S, encoding(unicode_be)), seek(S, 2, bof, N), pos(S, P), get_code(S, C), close(S), R = r(N, P, C).
t22(R) :- ro(S), set_stream(S, encoding(unicode_be)), get_code(S, _), seek(S, 1, current, N), get_code(S, C), close(S), R = N-C.
t23(R) :- ro(S), set_stream(S, encoding(unicode_le)), seek(S, -1, eof, N), pos(S, P), close(S), R = N-P.
t24(R) :- open(lk_seek_in, read, S, [type(binary)]), seek(S, 3, bof, N), pos(S, P), close(S), R = N-P.
% --- seek/4 without a buffer and without a position record
t25(R) :- ro(S), set_stream(S, buffer(false)), get_code(S, _), seek(S, 3, bof, N), get_code(S, C), close(S), R = N-C.
t26(R) :- wo(S), set_stream(S, buffer(false)), write(S, abc), seek(S, 1, bof, N), put_char(S, 'X'), close(S), outtext(T), R = N-T.
t27(R) :- ro(S), set_stream(S, record_position(false)), skipn(2, S), seek(S, -1, current, N), get_code(S, C), close(S), R = N-C.
t28(R) :- ro(S), set_stream(S, record_position(false)), skipn(2, S), seek(S, 0, current, N), get_code(S, C), close(S), R = N-C.
t29(R) :- ro(S), set_stream(S, record_position(false)), get_code(S, _), seek(S, 100, bof, N), get_code(S, C), close(S), R = N-C.
t30(R) :- wo(S), write(S, abcdef), set_stream(S, record_position(false)), seek(S, 0, current, N), close(S), R = N.
t31(R) :- wo(S), write(S, abcdef), set_stream(S, record_position(false)), seek(S, 2, bof, N), write(S, z), close(S), outtext(T), R = N-T.
% --- seek/4 on an output file
t32(R) :- wo(S), write(S, abcdef), seek(S, 1, bof, N), put_char(S, 'X'), close(S), outtext(T), R = N-T.
t33(R) :- wo(S), write(S, abc), seek(S, -1, current, N), write(S, 'Z'), close(S), outtext(T), R = N-T.
t34(R) :- wo(S), write(S, abcdef), seek(S, 0, bof, _), seek(S, 0, eof, N), write(S, g), close(S), outtext(T), R = N-T.
t35(R) :- wo(S), write(S, ab), seek(S, 4, bof, N), write(S, c), close(S), outtext(T), R = N-T.
% --- seek/4 on a memory stream (open_string/2)
t36(R) :- open_string("abc", S), seek(S, 1, bof, N), get_code(S, C), close(S), R = N-C.
t37(R) :- open_string("abcdefghij", S), seek(S, 2, eof, N), get_code(S, C), close(S), R = N-C.
t38(R) :- open_string("abc", S), err(seek(S, -1, eof, _), S, R0), close(S), R = R0.
t39(R) :- open_string("abc", S), err(seek(S, 100, bof, _), S, R0), errflag(S, E), close(S), R = R0-E.
t40(R) :- open_string("abc", S), seek(S, 3, bof, N), get_code(S, C), close(S), R = N-C.
t41(R) :- open_string("abc", S), skipn(3, S), seek(S, 0, bof, N), get_code(S, C), close(S), R = N-C.
t42(R) :- open_string("abc", S), get_code(S, _), err(seek(S, 10, current, _), S, R0), shut(S), R = R0.
% --- seek/4: the errors
t43(R) :- err(seek(user_input, 0, _, _), user_input, R).
t44(R) :- err(seek(user_input, 0, 1, _), none, R).
t45(R) :- ro(S), full(seek(S, 0, bad, _), S, R0), close(S), R = R0.
t46(R) :- ro(S), full(seek(S, foo, bof, _), S, R0), close(S), R = R0.
t47(R) :- err(seek(user_input, _, bof, _), none, R).
t48(R) :- err(seek(user_input, 1.5, bof, _), none, R).
t49(R) :- err(seek(user_input, 100000000000000000000000, bof, _), none, R).
t50(R) :- err(seek(foo, x, bad, _), none, R).
t51(R) :- err(seek(foo, x, bof, _), none, R).
t52(R) :- err(seek(foo, 0, bof, _), none, R).
t53(R) :- err(seek(_, 0, bof, _), none, R).
t54(R) :- err(seek(1, 0, bof, _), none, R).
t55(R) :- ro(S), full(seek(S, -1, bof, _), S, R0), close(S), R = R0.
t56(R) :- ro(S), set_stream(S, encoding(unicode_be)), err(seek(S, -1, bof, _), S, R0), close(S), R = R0.
t57(R) :- ro(S), skipn(2, S), err(seek(S, -5, current, _), S, R0), errflag(S, E), get_code(S, C), close(S), R = r(R0, E, C).
t58(R) :- ro(S), err(seek(S, -100, eof, _), S, R0), errflag(S, E), get_code(S, C), close(S), R = r(R0, E, C).
t59(R) :- ro(S), close(S), err(seek(S, 0, bof, _), S, R).
% --- set_stream_position/2
t60(R) :- ro(S), skipn(2, S), pos(S, P), get_code(S, _), set_stream_position(S, P), get_code(S, C), close(S), R = C.
t61(R) :- ro(S), skipn(13, S), pos(S, P), rall(S, _), set_stream_position(S, P), line_count(S, L), line_position(S, Q), pos(S, P1), get_code(S, C), pos(S, P2), close(S), R = r(L, Q, P1, C, P2).
t62(R) :- ro(S), set_stream_position(S, '$stream_position'(7,5,3,4)), pos(S, P1), get_code(S, C), pos(S, P2), close(S), R = r(P1, C, P2).
t63(R) :- ro(S), set_stream_position(S, '$stream_position'(0,4294967301,4294967299,0)), line_count(S, L), line_position(S, Q), close(S), R = L-Q.
t64(R) :- ro(S), set_stream_position(S, '$stream_position'(0,2147483648,0,0)), pos(S, P1), close(S), R = P1.
t65(R) :- ro(S), set_stream_position(S, '$stream_position'(100,3,4,100)), pos(S, P1), get_code(S, C), close(S), R = P1-C.
t66(R) :- ro(S), rall(S, _), set_stream_position(S, '$stream_position'(0,1,0,0)), eos(S, E), get_code(S, C), close(S), R = E-C.
t67(R) :- wo(S), write(S, abc), pos(S, P), write(S, def), set_stream_position(S, P), write(S, 'X'), close(S), outtext(T), R = T.
t68(R) :- open_string("abc", S), get_code(S, _), pos(S, P), get_code(S, _), set_stream_position(S, P), get_code(S, C), close(S), R = C.
t69(R) :- open_string("abc", S), full(set_stream_position(S, '$stream_position'(0,1,0,100)), S, R0), errflag(S, E), shut(S), R = R0-E.
t70(R) :- ro(S), err(set_stream_position(S, '$stream_position'(0,1,0,-1)), S, R0), errflag(S, E), pos(S, P1), shut(S), R = r(R0, E, P1).
% --- set_stream_position/2: the errors
t71(R) :- ro(S), full(set_stream_position(S, foo), S, R0), close(S), R = R0.
t72(R) :- ro(S), err(set_stream_position(S, _), S, R0), close(S), R = R0.
t73(R) :- ro(S), err(set_stream_position(S, '$stream_position'(1,1,1)), S, R0), close(S), R = R0.
t74(R) :- ro(S), err(set_stream_position(S, f(1,1,0,0)), S, R0), close(S), R = R0.
t75(R) :- ro(S), err(set_stream_position(S, '$stream_position'(a,1,0,0)), S, R0), pos(S, P1), close(S), R = R0-P1.
t76(R) :- ro(S), err(set_stream_position(S, '$stream_position'(0,a,0,0)), S, R0), pos(S, P1), close(S), R = R0-P1.
t77(R) :- ro(S), err(set_stream_position(S, '$stream_position'(0,1,a,0)), S, R0), pos(S, P1), close(S), R = R0-P1.
t78(R) :- ro(S), err(set_stream_position(S, '$stream_position'(0,1,0,a)), S, R0), pos(S, P1), close(S), R = R0-P1.
t79(R) :- ro(S), err(set_stream_position(S, '$stream_position'(0,_,0,0)), S, R0), pos(S, P1), close(S), R = R0-P1.
t80(R) :- ro(S), err(set_stream_position(S, '$stream_position'(100000000000000000000000,1,0,0)), S, R0), pos(S, P1), close(S), R = R0-P1.
t81(R) :- err(set_stream_position(_, bar), none, R).
t82(R) :- err(set_stream_position(1, bar), none, R).
t83(R) :- err(set_stream_position(foo, bar), none, R).
t84(R) :- ro(S), close(S), err(set_stream_position(S, '$stream_position'(0,1,0,0)), S, R).
t85(R) :- ro(S), set_stream(S, record_position(false)), full(set_stream_position(S, '$stream_position'(0,1,0,0)), S, R0), close(S), R = R0.
% --- set_end_of_stream/1
t86(R) :- wo(S), write(S, abcdef), seek(S, 3, bof, _), set_end_of_stream(S), close(S), outtext(T), R = T.
t87(R) :- wo(S), write(S, abc), set_end_of_stream(S), close(S), outtext(T), R = T.
t88(R) :- wo(S), write(S, abcdef), flush_output(S), seek(S, 2, bof, _), set_end_of_stream(S), write(S, 'Z'), close(S), outtext(T), R = T.
t89(R) :- wo(S), write(S, abcdef), flush_output(S), seek(S, 2, bof, _), write(S, 'XY'), set_end_of_stream(S), close(S), outtext(T), R = T.
t90(R) :- wo(S), write(S, ab), seek(S, 4, bof, _), set_end_of_stream(S), close(S), outtext(T), R = T.
t91(R) :- wo(S), write(S, abc), seek(S, 0, bof, _), set_end_of_stream(S), close(S), outtext(T), R = T.
t92(R) :- open(lk_seek_out, write, S, [alias(lk_seek_w)]), write(S, abcdef), seek(lk_seek_w, 2, bof, _), set_end_of_stream(lk_seek_w), close(S), outtext(T), R = T.
t93(R) :- ro(S), full(set_end_of_stream(S), S, R0), close(S), R = R0.
t94(R) :- open_string("abc", S), err(set_end_of_stream(S), S, R0), close(S), R = R0.
t95(R) :- err(set_end_of_stream(foo), none, R).
t96(R) :- err(set_end_of_stream(_), none, R).
t97(R) :- err(set_end_of_stream(1), none, R).
t98(R) :- wo(S), close(S), err(set_end_of_stream(S), S, R).
