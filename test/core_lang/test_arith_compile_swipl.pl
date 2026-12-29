% ORIGINAL: the rows of test/core_lang/test_arith_compile_swipl.jl — no swipl-devel counterpart.
% test/core_lang/test_arith_compile_swipl.pl — AR1 d3's rows for arithmetic COMPILED under `optimise` (pl-comp.c compileArith,
% compileArithArgument; the arms A_ENTER .. A_FIRSTVAR_IS of pl-vmi.c run what they emit): comparisons and is/2 of a clause body are
% instructions, the operands of a function are compiled right to left, a variable is A_VAR0..2 or A_VAR, a number is
% A_INTEGER/A_MPZ/A_MPQ/A_DOUBLE, a one-character string or `[X]` is its code, `+` and `*` are A_ADD/A_MUL, the rest A_FUNC0/1/2.
% The rows are the answers of the pin's swipl (10.1.20, 18168e62); each `tN(R)` is one row, R the answer. A goal inside catch/3 or
% findall/3 is CALLED, not compiled, so every goal whose compilation is the point is in a clause of its own (`lt/2`, `add2/3`, ..).
% Directed rounding under optimise is test_arith_roundopt_swipl; the errors the compiler raises while compiling are the rows of
% test/compile/test_body_code_swipl.jl (a clause that does not compile is not in a program); the errors the instructions raise at
% run time are the rows t24 .. t27 here.
% UNTESTED on the kernel: written without a compile, the gate decides
:- set_prolog_flag(optimise, true).
lt(A, B) :- A < B.
le(A, B) :- A =< B.
gt(A, B) :- A > B.
ge(A, B) :- A >= B.
eq(A, B) :- A =:= B.
ne(A, B) :- A =\= B.
yn(P, A, B, X) :- ( call(P, A, B) -> X = y ; X = n ).
yn1(P, A, X) :- ( call(P, A) -> X = y ; X = n ).
cmp_all(Pairs, R) :-
    findall(X, ( member(P, [lt, le, gt, ge, eq, ne]), member(A-B, Pairs), yn(P, A, B, X) ), R).
% the six comparisons, the operands in variables 0 and 1 (A_VAR0, A_VAR1): integers, floats, mixed, big, rational
t0(R) :- cmp_all([1-2, 2-2, 3-2, -1-1], R).
t1(R) :- cmp_all([1.5-2.5, 2.0-2.0, 3.5-2.5, 2-2.0, 3-2.5, 2.5-3, 0.0-(-0.0)], R).
t2(R) :- cmp_all([100000000000000000000-1, 1-100000000000000000000, 100000000000000000000-100000000000000000000,
                  1r3-2r3, 2r3-1r3, 1r3-1r3, 1-1r2, 3r2-1, 1r2-0.5, 100000000000000000000-1.0e20], R).
% the operand a number of the clause: A_INTEGER, A_MPZ, A_MPQ, A_DOUBLE
lit_i(A) :- A < 3.
lit_z(A) :- A > 100000000000000000000.
lit_q(A) :- A =:= 1r3.
lit_d(A) :- A =\= 1.5.
lit_n(A) :- A < -3.
t3(R) :- findall(X, ( member(A, [1, 3, 4, -4, 100000000000000000001, 1r3, 1.5, 2.5, -3.5]),
                      member(P, [lit_i, lit_z, lit_q, lit_d, lit_n]), yn1(P, A, X) ), R).
% A_ADD and A_MUL: small, past 64 bits, float, rational, mixed
add2(A, B, Y) :- Y is A + B.
mul2(A, B, Y) :- Y is A * B.
t4(R) :- add2(1, 2, A), add2(9223372036854775807, 1, B), add2(1.5, 2, C), add2(1r3, 1r6, D),
         add2(-9223372036854775808, -1, E), add2(1r2, 0.5, F), R = [A, B, C, D, E, F].
t5(R) :- mul2(3, 4, A), mul2(4611686018427387904, 4, B), mul2(1.5, 2, C), mul2(2r3, 3r2, D),
         mul2(-4611686018427387904, 2, E), mul2(0, 1.5, F), mul2(100000000000, 100000000000, G), R = [A, B, C, D, E, F, G].
% A_FUNC0, A_FUNC1, A_FUNC2
fn0(Y) :- Y is pi.
fn0b(Y) :- Y is e.
fn0c(Y) :- Y is epsilon.
fn1(X, Y) :- Y is abs(X).
fn1b(X, Y) :- Y is sqrt(X).
fn1c(X, Y) :- Y is truncate(X).
fn1d(X, Y) :- Y is -X.
fn2(X, Y, Z) :- Z is max(X, Y).
fn2b(X, Y, Z) :- Z is X mod Y.
fn2c(X, Y, Z) :- Z is X // Y.
fn2d(X, Y, Z) :- Z is X - Y.
fn2e(X, Y, Z) :- Z is X / Y.
fn2f(X, Y, Z) :- Z is X ** Y.
fn2g(X, Y, Z) :- Z is X rdiv Y.
fn2h(X, Y, Z) :- Z is X << Y.
fn2i(X, Y, Z) :- Z is gcd(X, Y).
t6(R) :- fn0(A), fn0b(B), fn0c(C), fn1(-3, D), fn1(-1.5, E), fn1b(16, F), fn1c(2.7, G), fn1d(5, H), fn1d(1r3, I), R = [A, B, C, D, E, F, G, H, I].
t7(R) :- fn2(2, 3.0, A), fn2(2, 3, B), fn2b(-7, 3, C), fn2c(-7, 2, D), fn2d(10, 3, E), fn2e(7, 2, F), fn2e(8, 2, G),
         fn2f(2, 3, H), fn2f(2, -1, I), fn2g(4, 6, J), fn2h(1, 70, K), fn2i(12, 18, L), R = [A, B, C, D, E, F, G, H, I, J, K, L].
% the operands right to left, nested: a subtraction and a division are not commutative
nest(A, B, C, D, Y) :- Y is (A - B) * (C - D) + (A mod B) - A // B + (-C) - max(A, D) / 2.
t8(R) :- nest(17, 5, 9, 4, Y), nest(5, 3, 2, 1, Z), R = Y-Z.
% variables past the third (A_VAR with an operand), the first-variable is (A_FIRSTVAR_IS) in a chain, a comparison on them
slots(A, B, C, D, E, F, Y) :- Y is A + B * C - D + E * F.
slotcmp(A, B, C, D, E) :- E > D, D >= C, C > B, B > A.
chain(A, Y) :- B is A + 1, C is B * 2, D is C - A, E is D * D, F is E - B, Y = [B, C, D, E, F].
% the comparison instructions A_LT .. A_NE themselves: an operand that is an expression (10.1.21 compiles `Var < Var` and `Var < Int` to one instruction)
xlt(A, B) :- A + 0 < B.
xle(A, B) :- A + 0 =< B.
xgt(A, B) :- A + 0 > B.
xge(A, B) :- A + 0 >= B.
xeq(A, B) :- A + 0 =:= B.
xne(A, B) :- A + 0 =\= B.
t28(R) :- findall(X-Y-Os, ( member(X-Y, [1-2, 2-2, 3-2, 2.0-2, 1-1.5, 100000000000000000000-3]), findall(O, ( member(O, [xlt, xle, xgt, xge, xeq, xne]), G =.. [O, X, Y], call(G) ), Os) ), R).
t9(R) :- slots(1, 2, 3, 4, 5, 6, A), chain(7, B), yn1(slotcmp5, 0, C), R = [A, B, C].
slotcmp5(A) :- slotcmp(A, 1, 2, 3, 4).
% a variable bound to a compound, read at run time (the slow path of A_VAR)
ev(X, Y) :- Y is X.
t10(R) :- ev(1 + 2 * 3, A), ev(7, B), ev(2.5, C), ev(max(3, 4) - abs(-2), D), ev(1r3 + 1r3, E), ev(sqrt(16) + 1, F), R = [A, B, C, D, E, F].
% the code of a one-character string or `[X]`, compiled as the integer
ch1(Y) :- Y is "a".
ch2(Y) :- Y is "a" + 1.
ch3(Y) :- Y is [0'b].
ch4(Y) :- Y is "a" + [0'b] * 2.
ch5(X, Y) :- Y is X + "a".
t11(R) :- ch1(A), ch2(B), ch3(C), ch4(D), ch5(1, E), R = [A, B, C, D, E].
% is/2 with its left side bound: A_IS unifies (by SWI's identity: 3 is no 3.0), or binds an unbound left side
ischk(L, X) :- L is X.
lit3(X) :- 3 is X.
lit3f(X) :- 3.0 is X.
t12(R) :- findall(Z, ( member(L-X, [3-(1+2), 3.0-(1+2), 7-(1+2), f(x)-1, 3-3.0, 3.0-3.0, 100000000000000000000-(10**20), 1r3-(1 rdiv 3), 1r3-(1/3.0)]),
                      ( ischk(L, X) -> Z = y ; Z = n ) ), R0),
          findall(Z, ( member(X, [1+2, 3.0, 3, 2+2]), ( lit3(X) -> Z = y ; Z = n ) ), R1),
          findall(Z, ( member(X, [1+2, 3.0, 3, 2+2]), ( lit3f(X) -> Z = y ; Z = n ) ), R2),
          ischk(U, 2 + 3), R = [R0, R1, R2, U].
void_is :- _ is 1 + 2.
t13(R) :- ( void_is -> R = ok ; R = failed ).
% a comparison or is/2 that fails goes to the next clause or alternative
alt(X, R) :- X < 0, R = neg.
alt(X, R) :- X =:= 0, R = zero.
alt(X, R) :- X > 0, R = pos.
isalt(X, R) :- 4 is X, R = four.
isalt(_, other).
t14(R) :- findall(Z, ( member(X, [-1, 0, 1, 2.5, -0.0, 1r3, -100000000000000000000]), alt(X, Z) ), R0),
          findall(Z, ( member(X, [2+2, 4.0, 5, 8/2, 2**2]), isalt(X, Z) ), R1), R = R0-R1.
% a loop and a recursion: A_FIRSTVAR_IS with the last call optimised, the stack unwound, the integers past 64 bits
sumto(N, S) :- sumto(N, 0, S).
sumto(0, S, S) :- !.
sumto(N, A, S) :- A1 is A + N, N1 is N - 1, sumto(N1, A1, S).
fact(0, 1) :- !.
fact(N, F) :- N1 is N - 1, fact(N1, F1), F is N * F1.
t15(R) :- sumto(100, A), sumto(1000, B), fact(25, C), fact(5, D), R = [A, B, C, D].
% nan and inf
nancmp(Y) :- N is nan, ( N =:= N -> Y = eq ; Y = ne ).
nancmp2(Y) :- N is nan, ( N < 1 -> Y = lt ; Y = nlt ).
nancmp3(Y) :- N is nan, ( N =\= 1 -> Y = ne ; Y = eq ).
infcmp(Y) :- I is inf, ( I > 100000000000000000000 -> Y = gt ; Y = ngt ).
t16(R) :- nancmp(A), nancmp2(B), nancmp3(C), infcmp(D), R = [A, B, C, D].
% the arithmetic stack and the rounding mode after a comparison that fails and one that succeeds, then an is/2
t17(R) :- ( lt(2, 1) -> A = y ; A = n ), ( lt(1, 2) -> B = y ; B = n ), add2(1, 2, C), Y is 1 / 3.0, R = [A, B, C, Y].
% bigints through every function arm
t18(R) :- fn2f(2, 100, A), fn2h(1, 100, B), fn2c(100000000000000000000, 3, C), fn2b(100000000000000000000, 7, D),
          fn1(-100000000000000000000, E), fn2i(100000000000000000000, 15000000000000, F), R = [A, B, C, D, E, F].
% rationals and floats through the function arms
t19(R) :- fn2g(1, 3, A), fn2e(1r3, 2, B), fn2d(1r2, 1r3, C), fn1(-2r3, D), fn1b(2r1, E), fn2(1r3, 0.25, F), R = [A, B, C, D, E, F].
% a conversion of the operands at run time: integer, rational, float in one expression
t20(R) :- ev(1 + 1r2 + 0.5, A), ev(2 * 1r3 * 3, B), ev(1 / 3 + 1 / 3.0, C), ev(10 ** 20 / 10 ** 18, D), R = [A, B, C, D].
% evaluation inside a compound that is a function's operand in the clause itself
mix(X, Y) :- Y is max(X + 1, X * 2) - min(X, 3) + abs(X - 10).
t21(R) :- mix(0, A), mix(5, B), mix(20, C), mix(2.5, D), R = [A, B, C, D].
% an unknown evaluable inside a bound variable, a character, a list of two: the error the INSTRUCTION raises at run time
ex(G, F) :- catch(( G -> F = no_error ), error(F, _), true).
div0(Y) :- Y is 1 / 0.
idiv0(Y) :- Y is 1 // 0.
oflow(Y) :- Y is 1.0e308 * 10.0.
t22(R) :- ex(ev(foo, _), A), ex(ev(_, _), B), ex(ev(1 / 0, _), C), ex(lt(a, 1), D), ex(lt(_, 1), E), ex(add2(1, a, _), F), ex(add2(_, 1, _), G), R = [A, B, C, D, E, F, G].
t23(R) :- ex(fn1(a, _), A), ex(fn2(1, b, _), B), ex(fn2c(1, 0, _), C), ex(fn2e(1, 0, _), D), ex(div0(_), E), ex(idiv0(_), F), ex(oflow(_), G), ex(mul2(1.0e308, 10.0, _), H), R = [A, B, C, D, E, F, G, H].
t24(R) :- ex(ev("ab", _), A), ex(ev([1, 2], _), B), ex(ev([], _), C), ex(ev(f(x), _), D), R = [A, B, C, D].
t25(R) :- ex(fn2h(1, a, _), A), ex(fn2f(0, -1, _), B), ex(fn2f(0.0, -1, _), C), ex(fn1b(-1, _), D), ex(fn2b(1, 0, _), E), ex(fn2b(1.5, 1, _), F), R = [A, B, C, D, E, F].
% the answer of a failed is/2 or comparison after an error: the arithmetic stack is unwound (the next evaluations are right)
t26(R) :- ex(add2(_, 1, _), A), add2(2, 3, B), ex(div0(_), C), mul2(2, 3, D), ex(lt(a, 1), E), ( lt(1, 2) -> F = y ; F = n ), R = [A, B, C, D, E, F].
% nested catches around errors of the instructions: the error ball's context is not in the row, only its formal
t27(R) :- ex(( add2(1, 2, X), ev(foo, _), X > 0 ), A), ex(( add2(1, 2, X), X > 0 ), B), R = [A, B].
