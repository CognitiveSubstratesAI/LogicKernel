% ORIGINAL: rows for put_byte/1,2, get_byte/1,2, peek_byte/1,2 and bound character arguments (os/pl-file.c); test_byteio_swipl.jl runs them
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
