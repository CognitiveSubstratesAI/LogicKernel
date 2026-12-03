% ORIGINAL: rows for put_byte/1,2, get_byte/1,2, peek_byte/1,2, peek_code/2, get_char/1, peek_char/1, peek_code/1 and
% bound character arguments (os/pl-file.c); test_byteio_swipl.jl runs them. Each `cN(R)` row runs with the current
% input open on a file holding `AB`
r(G, T, R) :- catch(( G -> R = yes(T) ; R = no ), error(F, _), R = raised(F)).
bin(Mode, S, G) :- open(lk_bytes, Mode, S, [type(binary)]),
    ( catch(G, E, true) -> Ok = yes ; Ok = no ), close(S), ( nonvar(E) -> throw(E) ; Ok == yes ).
pos(S, P) :- '$stream_property'(S, position(P)).
put_all([], _).
put_all([B|Bs], S) :- put_byte(S, B), put_all(Bs, S).
fill(Bs) :- bin(write, S, put_all(Bs, S)).
in(Bs, S, G) :- fill(Bs), bin(read, S, G).
out(S, G) :- bin(write, S, G).
txt(Bs, S, G) :- fill(Bs), open(lk_bytes, read, S),
    ( catch(G, E, true) -> Ok = yes ; Ok = no ), close(S), ( nonvar(E) -> throw(E) ; Ok == yes ).
after(S, G, R0-Next) :- r(G, x, R0), get_code(S, Next).

% --- rows
t1(R) :- in([0,65,128,255], S, r(( get_byte(S,A), get_byte(S,B), get_byte(S,C), get_byte(S,D), get_byte(S,E) ), [A,B,C,D,E], R)).
t2(R) :- in([7,8], S, r(( peek_byte(S,A), peek_byte(S,B), get_byte(S,C), peek_byte(S,D) ), [A,B,C,D], R)).
t3(R) :- in([], S, r(( peek_byte(S,A), get_byte(S,B) ), [A,B], R)).
t4(R) :- in([10,66], S, r(( peek_byte(S,A), pos(S,P) ), [A,P], R)).
t5(R) :- in([10,66], S, r(( get_byte(S,A), peek_byte(S,B), pos(S,P) ), [A,B,P], R)).
t6(R) :- in([65,66], S, ( r(get_byte(S,66), x, R0), get_byte(S,Next), R = R0-Next )).
t7(R) :- in([65,66], S, ( r(peek_byte(S,66), x, R0), get_byte(S,Next), R = R0-Next )).
t8(R) :- in([65,66], S, ( r(get_byte(S,-1), x, R0), get_byte(S,Next), R = R0-Next )).
t9(R) :- in([65], S, r(get_byte(S,end_of_file), x, R)).
t10(R) :- in([65], S, r(get_byte(S,foo), x, R)).
t11(R) :- in([65], S, r(get_byte(S,a), x, R)).
t12(R) :- in([65], S, r(get_byte(S,-2), x, R)).
t13(R) :- in([65], S, r(get_byte(S,1.5), x, R)).
t14(R) :- in([65], S, r(get_byte(S,300), x, R)).
t15(R) :- in([65], S, r(peek_byte(S,foo), x, R)).
t16(R) :- in([65], S, r(peek_byte(S,-2), x, R)).
t17(R) :- out(S, r(put_byte(S,256), x, R)).
t18(R) :- out(S, r(put_byte(S,-1), x, R)).
t19(R) :- out(S, r(put_byte(S,a), x, R)).
t20(R) :- out(S, r(put_byte(S,_), x, R)).
t21(R) :- out(S, r(put_byte(S,1.0), x, R)).
t22(R) :- out(S, r(put_byte(S,100000000000000000000), x, R)).
t23(R) :- r(put_byte(_,256), x, R).
t24(R) :- r(put_byte(_,65), x, R).
t25(R) :- r(get_byte(_,_), x, R).
t26(R) :- r(peek_byte(_,_), x, R).
t27(R) :- r(put_byte(lk_no_such_stream,65), x, R).
t28(R) :- r(get_byte(lk_no_such_stream,_), x, R).
t29(R) :- fill([65]), open(lk_bytes, read, S), r(get_byte(S,_), x, R0), close(S), ( R0 = raised(permission_error(A,B,_)) -> R = p(A,B) ; R = R0 ).
t30(R) :- fill([65]), open(lk_bytes, read, S), r(peek_byte(S,_), x, R0), close(S), ( R0 = raised(permission_error(A,B,_)) -> R = p(A,B) ; R = R0 ).
t31(R) :- open(lk_bytes, write, S), r(put_byte(S,65), x, R0), close(S), ( R0 = raised(permission_error(A,B,_)) -> R = p(A,B) ; R = R0 ).
t32(R) :- in([65], S, ( r(put_byte(S,66), x, R0), ( R0 = raised(permission_error(A,B,_)) -> R = p(A,B) ; R = R0 ) )).
t33(R) :- out(S, ( r(get_byte(S,_), x, R0), ( R0 = raised(permission_error(A,B,_)) -> R = p(A,B) ; R = R0 ) )).
t34(R) :- r(put_byte(65), x, R).
t35(R) :- r(get_byte(_), x, R).
t36(R) :- r(peek_byte(_), x, R).
t37(R) :- fill([1,2,3]), bin(append, S, put_byte(S,4)), bin(read, T, r(( get_byte(T,A), get_byte(T,B), get_byte(T,C), get_byte(T,D), get_byte(T,E) ), [A,B,C,D,E], R)).
t38(R) :- txt([65,66], S, after(S, get_char(S,-1), R)).
t39(R) :- txt([], S, after(S, get_char(S,-1), R)).
t40(R) :- txt([65,66], S, after(S, get_char(S,end_of_file), R)).
t41(R) :- txt([], S, after(S, get_char(S,end_of_file), R)).
t42(R) :- txt([65,66], S, after(S, get_char(S,-2), R)).
t43(R) :- txt([65,66], S, after(S, get_char(S,foo), R)).
t44(R) :- txt([65,66], S, after(S, get_char(S,97), R)).
t45(R) :- txt([65,66], S, after(S, get_char(S,'A'), R)).
t46(R) :- txt([65,66], S, after(S, get_char(S,100000000000000000000), R)).
t47(R) :- txt([65,66], S, after(S, get_char(S,55296), R)).
t48(R) :- txt([65,66], S, after(S, get_char(S,"end_of_file"), R)).
t49(R) :- txt([65,66], S, after(S, get_code(S,-1), R)).
t50(R) :- txt([], S, after(S, get_code(S,-1), R)).
t51(R) :- txt([65,66], S, after(S, get_code(S,end_of_file), R)).
t52(R) :- txt([], S, after(S, get_code(S,end_of_file), R)).
t53(R) :- txt([65,66], S, after(S, get_code(S,-2), R)).
t54(R) :- txt([65,66], S, after(S, get_code(S,foo), R)).
t55(R) :- txt([65,66], S, after(S, peek_char(S,-1), R)).
t56(R) :- txt([], S, after(S, peek_char(S,-1), R)).
t57(R) :- txt([65,66], S, after(S, peek_char(S,end_of_file), R)).
t58(R) :- txt([], S, after(S, peek_char(S,end_of_file), R)).
t59(R) :- txt([65,66], S, after(S, peek_char(S,-2), R)).
t60(R) :- txt([65,66], S, after(S, peek_char(S,foo), R)).
t61(R) :- in([], S, r(get_byte(S,-1), x, R)).
t62(R) :- in([], S, r(get_byte(S,end_of_file), x, R)).
t63(R) :- in([], S, r(peek_byte(S,-1), x, R)).
t64(R) :- in([], S, r(peek_byte(S,end_of_file), x, R)).
t65(R) :- txt([65], S, r(put_code(S,-1), x, R)).
t66(R) :- txt([65], S, r(put_code(S,end_of_file), x, R)).
t67(R) :- txt([65], S, r(skip(S,-1), x, R)).
t68(R) :- txt([65], S, r(skip(S,end_of_file), x, R)).
after1(G, R0-Next) :- r(G, x, R0), get_code(Next).
t69(R) :- txt([65,66], S, r(( peek_code(S,A), peek_code(S,B), get_code(S,C), peek_code(S,D) ), [A,B,C,D], R)).
t70(R) :- txt([], S, r(( peek_code(S,A), get_code(S,B) ), [A,B], R)).
t71(R) :- txt([65,66], S, after(S, peek_code(S,-1), R)).
t72(R) :- txt([], S, after(S, peek_code(S,-1), R)).
t73(R) :- txt([], S, after(S, peek_code(S,end_of_file), R)).
t74(R) :- txt([65,66], S, after(S, peek_code(S,end_of_file), R)).
t75(R) :- txt([65,66], S, after(S, peek_code(S,65), R)).
t76(R) :- txt([65,66], S, after(S, peek_code(S,'A'), R)).
t77(R) :- txt([65,66], S, after(S, peek_code(S,foo), R)).
t78(R) :- txt([65,66], S, after(S, peek_code(S,-2), R)).
t79(R) :- r(peek_code(_,_), x, R).
t80(R) :- r(peek_code(lk_no_such_stream,_), x, R).
t81(R) :- open(lk_bytes, write, S), r(peek_code(S,_), x, R0), close(S), ( R0 = raised(permission_error(A,B,_)) -> R = p(A,B) ; R = R0 ).
t82(R) :- in([65], S, ( r(peek_code(S,_), x, R0), ( R0 = raised(permission_error(A,B,_)) -> R = p(A,B) ; R = R0 ) )).
% t83: a byte peeked inside the escape sequence ESC [ A: the line position after it shows the sequence was kept
t83(R) :- in([27,91,65], S, r(( get_byte(S,A), peek_byte(S,B), get_byte(S,C), get_byte(S,D), pos(S,P) ), [A,B,C,D,P], R)).
% --- rows on the current input
c1(R) :- r(( get_char(A), get_char(B), get_char(C) ), [A,B,C], R).
c2(R) :- r(( peek_char(A), peek_char(B), get_char(C), peek_char(D) ), [A,B,C,D], R).
c3(R) :- r(( peek_code(A), peek_code(B), get_code(C), peek_code(D) ), [A,B,C,D], R).
c4(R) :- r(( get_char(_), get_char(_), peek_char(A), get_char(B) ), [A,B], R).
c5(R) :- r(( get_char(_), get_char(_), peek_code(A), get_code(B) ), [A,B], R).
c6(R) :- after1(get_char('A'), R).
c7(R) :- after1(get_char('Z'), R).
c8(R) :- after1(get_char(foo), R).
c9(R) :- after1(get_char(-1), R).
c10(R) :- after1(peek_char('A'), R).
c11(R) :- after1(peek_char('Z'), R).
c12(R) :- after1(peek_char(1.5), R).
c13(R) :- after1(peek_char(end_of_file), R).
c14(R) :- after1(peek_code(65), R).
c15(R) :- after1(peek_code('A'), R).
c16(R) :- after1(peek_code(66), R).
c17(R) :- after1(peek_code(foo), R).
c18(R) :- after1(peek_code(-2), R).
