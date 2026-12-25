% ORIGINAL: the rows of test/core_lang/test_arith_limits_swipl.jl (the flags max_integer_size, max_rational_size and
% max_rational_size_action of pl-arith.c, and the tripwire of pl-gmp.c's allocator check; AR1-PORT).
% test/core_lang/test_arith_limits_swipl.pl - one row `tN(R)` each; test_arith_limits_swipl.out holds swipl 10.1.20's answers
% (`ok`, then one line per row: its name and every solution), as the test's driver prints them. An error is caught inside the
% row and answered as err(Formal); a failure as the atom `failed`. Every row puts the flags back to their boot state.

err(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), R = err(E)).
reset(max_integer_size) :- set_prolog_flag(max_integer_size, infinite).
reset(max_rational_size) :- set_prolog_flag(max_rational_size, infinite).
reset(max_rational_size_action) :- set_prolog_flag(max_rational_size_action, error).
lim(F, V, G, R) :- setup_call_cleanup(set_prolog_flag(F, V), err(G, R), reset(F)).
lim2(F, V, F2, V2, G, R) :-
    setup_call_cleanup(( set_prolog_flag(F, V), set_prolog_flag(F2, V2) ), err(G, R), ( reset(F), reset(F2) )).

% max_integer_size: the flag
t0(R) :- lim(max_integer_size, 10 000, current_prolog_flag(max_integer_size, R0), R1), R = r(R1, R0).
t1(R) :- set_prolog_flag(max_integer_size, 10 000), set_prolog_flag(max_integer_size, infinite),
    err(current_prolog_flag(max_integer_size, _), R).
t2(R) :- lim(max_integer_size, 5, current_prolog_flag(max_integer_size, R0), _), R = R0.
t3(R) :- err(set_prolog_flag(max_integer_size, abc), R).
t4(R) :- err(set_prolog_flag(max_integer_size, 1.5), R).
t5(R) :- lim(max_integer_size, 18446744073709551000, current_prolog_flag(max_integer_size, R0), _), R = R0.

% max_integer_size: what it limits (a result, in bytes of limbs, past 1000)
t6(R) :- lim(max_integer_size, 1000, ( A is 1<<10000 + 1, integer(A) ), R).
t7(R) :- lim(max_integer_size, 1000, ( A is 1<<5000, integer(A) ), R).
t8(R) :- lim(max_integer_size, 100 000, ( A is 1<<10000 + 1, integer(A) ), R).
t9(R) :- lim(max_integer_size, 1000, ( A is 2**10000, integer(A) ), R).
t10(R) :- lim(max_integer_size, 1000, ( A is 7^3000, integer(A) ), R).
t11(R) :- lim(max_integer_size, 1000, ( X is 1<<4000, Y is X*X, integer(Y) ), R).
t12(R) :- lim(max_integer_size, 1000, ( X is 1<<4000, Y is X+X, integer(Y) ), R).
t13(R) :- lim(max_integer_size, 1000, ( X is 1<<10000, Y is X mod 1000, integer(Y) ), R).
t14(R) :- lim(max_integer_size, 2000, ( A is 1<<10000 + 1, integer(A) ), R).
t15(R) :- lim(max_integer_size, 2000, ( A is 1<<10000 + 1, integer(A) ), R0), R = r(R0).

% the limit is back to unlimited after the row (a plain big integer works)
t16(R) :- lim(max_integer_size, 1000, true, _), err(( A is 1<<20000, integer(A) ), R).

% max_rational_size
t17(R) :- lim(max_rational_size, 64, current_prolog_flag(max_rational_size, R0), _), R = R0.
t18(R) :- err(current_prolog_flag(max_rational_size, _), R).
t19(R) :- lim(max_rational_size, 8, ( X is rdiv(10**30, 7), rational(X) ), R).
t20(R) :- lim(max_rational_size, 100, ( X is rdiv(10**30, 7), rational(X) ), R).
t21(R) :- lim(max_rational_size, 8, ( X is rdiv(1, 3), rational(X) ), R).
t22(R) :- lim(max_rational_size, 8, ( X is rdiv(10**30, 7), integer(X) ), R).

% max_rational_size_action
t23(R) :- current_prolog_flag(max_rational_size_action, R).
t24(R) :- lim(max_rational_size_action, float, current_prolog_flag(max_rational_size_action, R0), _), R = R0.
t25(R) :- lim2(max_rational_size, 8, max_rational_size_action, float, ( X is rdiv(10**30, 7), float(X) ), R).
t26(R) :- lim2(max_rational_size, 8, max_rational_size_action, error, ( X is rdiv(10**30, 7), float(X) ), R).
t27(R) :- err(set_prolog_flag(max_rational_size_action, bar), R).
t28(R) :- lim(max_rational_size_action, error, current_prolog_flag(max_rational_size_action, R0), _), R = R0.

% the boundaries: a rational of two limbs under a limit of two limbs; integers of 1000 and 1008 bytes under limits of 1000 and 1008
t29(R) :- lim(max_rational_size, 16, ( X is rdiv(1, 3), rational(X) ), R).
t30(R) :- lim(max_integer_size, 1000, ( X is 1<<7999, integer(X) ), R).
t31(R) :- lim(max_integer_size, 1000, ( X is 1<<8063, integer(X) ), R).
t32(R) :- lim(max_integer_size, 1008, ( X is 1<<8063, integer(X) ), R).
t33(R) :- lim(max_integer_size, 1007, ( X is 1<<8063, integer(X) ), R).

% the result's allocation is its limbs plus one limb: 126 limbs (1<<8063, and (1<<4000)^2 of 8001 bits) take 1016 bytes
t34(R) :- lim(max_integer_size, 1016, ( X is 1<<8063, integer(X) ), R).
t35(R) :- lim(max_integer_size, 1015, ( X is 1<<8063, integer(X) ), R).
t36(R) :- lim(max_integer_size, 1016, ( X is (1<<4000)^2, integer(X) ), R).
t37(R) :- lim(max_integer_size, 1007, ( X is (1<<4000)^2, integer(X) ), R).

% the integer results of +, - (binary), << and >> are one limb larger than they are; other results (a product, a negation) and the
% parts of a rational are their limbs: a 126-limb product passes 1008 bytes, raises 1007; the same plus 1, minus 1, or shifted right raises 1008/1015
t38(R) :- lim(max_integer_size, 1008, ( X is (1<<4000)*(1<<4000), integer(X) ), R).
t39(R) :- lim(max_integer_size, 1007, ( X is (1<<4000)*(1<<4000), integer(X) ), R).
t40(R) :- lim(max_integer_size, 1008, ( X is (1<<4000)*(1<<4000)+1, integer(X) ), R).
t41(R) :- lim(max_integer_size, 1016, ( X is (1<<4000)*(1<<4000)+1, integer(X) ), R).
t42(R) :- lim(max_integer_size, 1015, ( X is (1<<4000)*(1<<4000)-1, integer(X) ), R).
t43(R) :- lim(max_integer_size, 1008, ( X is ((1<<4000)*(1<<4000)) >> 1, integer(X) ), R).
t44(R) :- lim(max_integer_size, 1008, ( X is -((1<<4000)*(1<<4000)), integer(X) ), R).
% a rational result: the numerator and the denominator against the limit, each as its limbs
t45(R) :- lim(max_integer_size, 1000, ( X is rdiv(1<<7000, 3) * rdiv(1<<7000, 5), rational(X) ), R).
t46(R) :- lim(max_integer_size, 1000, ( X is rdiv(3, 1<<7000) * rdiv(5, 1<<7000), rational(X) ), R).
t47(R) :- lim(max_integer_size, 100 000, ( X is rdiv(1<<7000, 3) * rdiv(1<<7000, 5), rational(X) ), R).
t48(R) :- lim(max_integer_size, 1008, ( X is rdiv(1<<4000, 3) * rdiv(1<<4000, 3), rational(X) ), R).
t49(R) :- lim(max_integer_size, 1007, ( X is rdiv(1<<4000, 3) * rdiv(1<<4000, 3), rational(X) ), R).
t50(R) :- lim(max_integer_size, 1008, ( X is rdiv(3, 1<<4000) * rdiv(3, 1<<4000), rational(X) ), R).
t51(R) :- lim(max_integer_size, 1007, ( X is rdiv(3, 1<<4000) * rdiv(3, 1<<4000), rational(X) ), R).
t52(R) :- lim(max_integer_size, 1015, ( X is rdiv(1<<4000, 3) * rdiv(1<<4064, 3), rational(X) ), R).
t53(R) :- lim(max_integer_size, 1016, ( X is rdiv(1<<4000, 3) * rdiv(1<<4064, 3), rational(X) ), R).

% the limit is checked on the result, not on the estimate of the bits: a huge shift is the stack's error, `2**8000` (estimated at 2000 bytes) passes
t54(R) :- lim(max_integer_size, 1000, ( X is 1<<100000000000, integer(X) ), R).
t55(R) :- lim(max_integer_size, 1100, ( X is 2**8000, integer(X) ), R).
t56(R) :- lim(max_integer_size, 1999, ( X is 2**8000, integer(X) ), R).
t57(R) :- lim(max_integer_size, 2000, ( X is (1<<4000)*(1<<4000)*(1<<4000)*(1<<4000), integer(X) ), R).

% the three refusals of gmp_too_big (pl-gmp.c) through gmp_check_size: the limit max_integer_size first, then the stack limit.
% `1<<N` of 8 000 000 bits is 1 000 000 bytes plus a limb: past a stack limit of 1 000 000 bytes, but not past the estimate the kernel
% (pl-arith.c `check_int_bits`) makes of it. NOT rows at the boundary of the stack limit: swipl counts the stack in use too, so its boundary
% lies lower (a 875 000-byte integer already raises there); the rows below keep to sizes both sides agree on. The third case, memory
% (`PL_no_memory`), is no row: no input of an arithmetic function reaches it, the test file calls `gmp_too_big` for it.
lim_stk(S, V, G, R) :-
    current_prolog_flag(stack_limit, Old),
    setup_call_cleanup(( set_prolog_flag(stack_limit, S), set_prolog_flag(max_integer_size, V) ), err(G, R),
                       ( reset(max_integer_size), set_prolog_flag(stack_limit, Old) )).
t58(R) :- lim_stk(1 000 000, 1 000 000 000 000, ( X is 1<<2000000, integer(X) ), R).
t59(R) :- lim_stk(1 000 000, 1 000 000 000 000, ( X is 1<<8000000, integer(X) ), R).
t60(R) :- lim_stk(1 000 000, 1 000 000 000 000, ( X is 1<<16000000, integer(X) ), R).
t61(R) :- lim_stk(1 000 000, 1000, ( X is 1<<8000000, integer(X) ), R).
t62(R) :- lim_stk(1 000 000, 1 000 000, ( X is 1<<8000000, integer(X) ), R).
t63(R) :- lim_stk(1 000 000, 2 000 000, ( X is 1<<8000000, integer(X) ), R).
t64(R) :- lim_stk(1 000 000, 2 000 000, ( X is 1<<2000000, integer(X) ), R).
t65(R) :- lim_stk(1 000 000, 1 000 000 000 000, ( X is 1<<8000000, integer(X) ), _), err(( Y is 1<<100000, integer(Y) ), R).

% the block GMP asks for is sized from the OPERANDS, before the result is known (pl-gmp.c mp_alloc -> gmp_check_size): mpz_add and
% mpz_sub ask max(un,vn)+1 limbs, mpz_mul un+vn (none for a zero operand), mpz_mul_2exp un+cnt/64+1, mpz_fdiv_q_2exp un-cnt/64+1 while
% that is above 0. Y is 126 limbs (8001 bits), built before the limit is set. Under 1000 bytes nothing is checked.
t66(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is Y>>1, integer(X) ), R).
t67(R) :- Y is 1<<8000, lim(max_integer_size, 1016, ( X is Y>>1, integer(X) ), R).
t68(R) :- Y is 1<<8000, lim(max_integer_size, 1007, ( X is Y>>64, integer(X) ), R).
t69(R) :- Y is 1<<8000, lim(max_integer_size, 1008, ( X is Y>>64, integer(X) ), R).
t70(R) :- Y is 1<<8000, lim(max_integer_size, 1000, ( X is Y>>128, integer(X) ), R).
% a negative operand, and a negative shift count (the direction turns round)
t71(R) :- Y is -(1<<8000), lim(max_integer_size, 1015, ( X is Y>>1, integer(X) ), R).
t72(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is Y<< -1, integer(X) ), R).
t73(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is Y>> -1, integer(X) ), R).
t74(R) :- Y is 1<<8000, lim(max_integer_size, 1000, ( X is Y>> -1, integer(X) ), R).
% a shift that leaves nothing of the operand asks for no block; a shift of 0 is 0
t75(R) :- Z is 1<<9000, lim(max_integer_size, 1000, ( X is Z>>9000, integer(X) ), R).
t76(R) :- Z is 1<<9000, lim(max_integer_size, 1000, ( X is Z>>20000, integer(X) ), R).
t77(R) :- Z is 1<<9000, lim(max_integer_size, 1000, ( X is 0<<100000, integer(X) ), R), Z > 0.
t78(R) :- Z is 1<<9000, lim(max_integer_size, 1000, ( X is 0*Z, integer(X) ), R).
% a difference that is zero, a sum with 0, a product with 1: the operand's limbs decide
t79(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is Y-Y, integer(X) ), R).
t80(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is Y+0, integer(X) ), R).
t81(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is Y*1, integer(X) ), R).
t82(R) :- Y is 1<<8000, lim(max_integer_size, 1016, ( X is Y*1, integer(X) ), R).
% a product whose result has one limb less than un+vn (2^3999 squared: 125 limbs from 63+63)
t83(R) :- lim(max_integer_size, 1007, ( X is (1<<3999)*(1<<3999), integer(X) ), R).
t84(R) :- lim(max_integer_size, 1008, ( X is (1<<3999)*(1<<3999), integer(X) ), R).
% the larger operand on the RIGHT of + and - (max(un,vn)+1 is the right operand's block), and a shift by a negative count of 64 bits,
% where the two directions ask for different blocks (`<< -64` shifts right: 126 limbs; `>> -64` shifts left: 128 limbs)
t85(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is 1+Y, integer(X) ), R).
t86(R) :- Y is 1<<8000, lim(max_integer_size, 1016, ( X is 1+Y, integer(X) ), R).
t87(R) :- Y is 1<<8000, lim(max_integer_size, 1015, ( X is 1-Y, integer(X) ), R).
t88(R) :- Y is 1<<8000, lim(max_integer_size, 1007, ( X is Y<< -64, integer(X) ), R).
t89(R) :- Y is 1<<8000, lim(max_integer_size, 1008, ( X is Y<< -64, integer(X) ), R).
t90(R) :- Y is 1<<8000, lim(max_integer_size, 1023, ( X is Y>> -64, integer(X) ), R).
t91(R) :- Y is 1<<8000, lim(max_integer_size, 1024, ( X is Y>> -64, integer(X) ), R).
