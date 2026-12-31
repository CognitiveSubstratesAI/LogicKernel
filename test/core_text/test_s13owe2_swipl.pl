% ORIGINAL: S13OWE2 rows: integers around the borders of the tagged range and of int64 through evaluation and format.
% The value X of a row is: s = stored (read back after is/2), l = a literal in the expression, c = computed in place.
lits([36028797018963967,-36028797018963967,36028797018963968,-36028797018963968,36028797018963969,-36028797018963969,72057594037927935,-72057594037927935,72057594037927936,-72057594037927936,72057594037927937,-72057594037927937,1152921504606846975,-1152921504606846975,1152921504606846976,-1152921504606846976,1152921504606846977,-1152921504606846977,4611686018427387903,-4611686018427387903,4611686018427387904,-4611686018427387904,4611686018427387905,-4611686018427387905,9223372036854775807,-9223372036854775807,9223372036854775808,-9223372036854775808,9223372036854775809,-9223372036854775809,18446744073709551615,-18446744073709551615,18446744073709551616,-18446744073709551616,18446744073709551617,-18446744073709551617]).
comps([e(2**55-1),e(-(2**55-1)),e(2**55+0),e(-(2**55+0)),e(2**55+1),e(-(2**55+1)),e(2**56-1),e(-(2**56-1)),e(2**56+0),e(-(2**56+0)),e(2**56+1),e(-(2**56+1)),e(2**60-1),e(-(2**60-1)),e(2**60+0),e(-(2**60+0)),e(2**60+1),e(-(2**60+1)),e(2**62-1),e(-(2**62-1)),e(2**62+0),e(-(2**62+0)),e(2**62+1),e(-(2**62+1)),e(2**63-1),e(-(2**63-1)),e(2**63+0),e(-(2**63+0)),e(2**63+1),e(-(2**63+1)),e(2**64-1),e(-(2**64-1)),e(2**64+0),e(-(2**64+0)),e(2**64+1),e(-(2**64+1))]).

vals(l, L) :- lits(L).
vals(s, L) :- lits(L0), stored(L0, L).
vals(c, L) :- comps(L0), unwrap(L0, L).
stored([], []).
stored([X|Xs], [Y|Ys]) :- Y is X + 0, stored(Xs, Ys).
unwrap([], []).
unwrap([e(X)|Xs], [X|Ys]) :- unwrap(Xs, Ys).

% ev(Op, X, R): R is the outcome of Op on the expression X
ev(Op, X, R) :- catch(ev1(Op, X, R), error(E, _), R = err(E)).
ev1(add1, X, R) :- R is X + 1.
ev1(sub1, X, R) :- R is X - 1.
ev1(dbl, X, R) :- R is X + X.
ev1(zero, X, R) :- R is X - X.
ev1(neg, X, R) :- R is -(X).
ev1(abs, X, R) :- R is abs(X).
ev1(sign, X, R) :- R is sign(X).
ev1(mul, X, R) :- R is X * 3.
ev1(sq, X, R) :- R is X * X.
ev1(idiv, X, R) :- R is X // 7.
ev1(mod, X, R) :- R is X mod 7.
ev1(modn, X, R) :- R is X mod -7.
ev1(rmod, X, R) :- R is 7 mod X.
ev1(rem, X, R) :- R is X rem 7.
ev1(div, X, R) :- R is div(X, 7).
ev1(slash, X, R) :- R is X / 1.
ev1(half, X, R) :- R is X / 2.
ev1(min, X, R) :- R is min(X, 0).
ev1(max, X, R) :- R is max(X, 0).
ev1(minf, X, R) :- R is min(X, 36028797018963968.0).
ev1(maxf, X, R) :- R is max(X, 36028797018963968.0).
ev1(gcd, X, R) :- R is gcd(X, 12).
ev1(gcdx, X, R) :- R is gcd(X, X).
ev1(pow2, X, R) :- R is X ** 2.
ev1(hat2, X, R) :- R is X ^ 2.
ev1(expn, X, R) :- R is 2 ^ (X mod 70).
ev1(hat0, X, R) :- R is 1 ^ X.
ev1(int, X, R) :- R is integer(X).
ev1(float, X, R) :- R is float(X).
ev1(trunc, X, R) :- R is truncate(X).
ev1(addf, X, R) :- R is X + 0.5.
ev1(mulf, X, R) :- R is X * 1.0.
ev1(shr, X, R) :- R is X >> 1.
ev1(shl, X, R) :- R is X << 1.
ev1(and, X, R) :- R is X /\ 255.
ev1(or, X, R) :- R is X \/ 1.
ev1(xor, X, R) :- R is xor(X, 3).
ev1(not, X, R) :- R is \ X.
ev1(msb, X, R) :- R is msb(abs(X)).
ev1(lsb, X, R) :- R is lsb(abs(X)).
ev1(getbit, X, R) :- R is getbit(abs(X), 55).
ev1(eqf, X, R) :- ( X =:= float(X) -> R = y ; R = n ).
ev1(ltf, X, R) :- ( X < float(X) -> R = y ; R = n ).
ev1(gtf, X, R) :- ( X > float(X) -> R = y ; R = n ).
ev1(ltc, X, R) :- F is float(X), ( F < X -> R = y ; R = n ).
ev1(sel, X, R) :- ( X + 0 > 36028797018963968 -> R = y ; R = n ).
ev1(std, X, R) :- Y is X, F is float(X), compare(R, Y, F).
ev1(tint, X, R) :- Y is X + 0, ( integer(Y) -> R = Y ; R = n ).
ev1(uni, X, R) :- Y is X + 0, Z is X * 1, ( Y == Z -> R = y ; R = n ).
ev1(succ, X, R) :- Y is X, succ(Y, R).
ev1(plus, X, R) :- Y is X, plus(Y, 1, R).

% fm(F, X, A): format F on the one argument X
fm(F, X, A) :- catch(format(atom(A), F, [X]), error(E, _), A = err(E)).
fname(d, '~d').
fname(dd, '~D').
fname(d2, '~2d').
fname(dd2, '~2D').
fname(f, '~f').
fname(f0, '~0f').
fname(f2, '~2f').
fname(e, '~e').
fname(g, '~g').
fname(a, '~a').
fname(w, '~w').
fname(p, '~p').

tx(codes, X, R) :- Y is X, number_codes(Y, Cs), atom_codes(R, Cs).
tx(rt, X, R) :- Y is X, number_codes(Y, Cs), number_codes(Z, Cs), ( Z == Y -> R = y ; R = n ).
tx(print, X, R) :- Y is X, with_output_to(string(R), print(Y)).
tx(canon, X, R) :- Y is X, with_output_to(string(R), write_canonical(Y)).
tx(atomn, X, R) :- Y is X, atom_number(A, Y), atom_length(A, R).

evs(_, _, [], []).
evs(Op, How, [X|Xs], [R|Rs]) :- ev(Op, X, R), evs(Op, How, Xs, Rs).
fms(_, [], []).
fms(F, [X|Xs], [R|Rs]) :- fm(F, X, R), fms(F, Xs, Rs).
txs(_, [], []).
txs(T, [X|Xs], [R|Rs]) :- tx(T, X, R), txs(T, Xs, Rs).

plus0([], []).
plus0([X|Xs], [X+0|Ys]) :- plus0(Xs, Ys).

row(l_add1, R) :- vals(l, L), evs(add1, l, L, R).
row(l_sub1, R) :- vals(l, L), evs(sub1, l, L, R).
row(l_dbl, R) :- vals(l, L), evs(dbl, l, L, R).
row(l_zero, R) :- vals(l, L), evs(zero, l, L, R).
row(l_neg, R) :- vals(l, L), evs(neg, l, L, R).
row(l_abs, R) :- vals(l, L), evs(abs, l, L, R).
row(l_sign, R) :- vals(l, L), evs(sign, l, L, R).
row(l_mul, R) :- vals(l, L), evs(mul, l, L, R).
row(l_sq, R) :- vals(l, L), evs(sq, l, L, R).
row(l_idiv, R) :- vals(l, L), evs(idiv, l, L, R).
row(l_mod, R) :- vals(l, L), evs(mod, l, L, R).
row(l_modn, R) :- vals(l, L), evs(modn, l, L, R).
row(l_rmod, R) :- vals(l, L), evs(rmod, l, L, R).
row(l_rem, R) :- vals(l, L), evs(rem, l, L, R).
row(l_div, R) :- vals(l, L), evs(div, l, L, R).
row(l_slash, R) :- vals(l, L), evs(slash, l, L, R).
row(l_half, R) :- vals(l, L), evs(half, l, L, R).
row(l_min, R) :- vals(l, L), evs(min, l, L, R).
row(l_max, R) :- vals(l, L), evs(max, l, L, R).
row(l_minf, R) :- vals(l, L), evs(minf, l, L, R).
row(l_maxf, R) :- vals(l, L), evs(maxf, l, L, R).
row(l_gcd, R) :- vals(l, L), evs(gcd, l, L, R).
row(l_gcdx, R) :- vals(l, L), evs(gcdx, l, L, R).
row(l_pow2, R) :- vals(l, L), evs(pow2, l, L, R).
row(l_hat2, R) :- vals(l, L), evs(hat2, l, L, R).
row(l_expn, R) :- vals(l, L), evs(expn, l, L, R).
row(l_hat0, R) :- vals(l, L), evs(hat0, l, L, R).
row(l_int, R) :- vals(l, L), evs(int, l, L, R).
row(l_float, R) :- vals(l, L), evs(float, l, L, R).
row(l_trunc, R) :- vals(l, L), evs(trunc, l, L, R).
row(l_addf, R) :- vals(l, L), evs(addf, l, L, R).
row(l_mulf, R) :- vals(l, L), evs(mulf, l, L, R).
row(l_shr, R) :- vals(l, L), evs(shr, l, L, R).
row(l_shl, R) :- vals(l, L), evs(shl, l, L, R).
row(l_and, R) :- vals(l, L), evs(and, l, L, R).
row(l_or, R) :- vals(l, L), evs(or, l, L, R).
row(l_xor, R) :- vals(l, L), evs(xor, l, L, R).
row(l_not, R) :- vals(l, L), evs(not, l, L, R).
row(l_msb, R) :- vals(l, L), evs(msb, l, L, R).
row(l_lsb, R) :- vals(l, L), evs(lsb, l, L, R).
row(l_getbit, R) :- vals(l, L), evs(getbit, l, L, R).
row(l_eqf, R) :- vals(l, L), evs(eqf, l, L, R).
row(l_ltf, R) :- vals(l, L), evs(ltf, l, L, R).
row(l_gtf, R) :- vals(l, L), evs(gtf, l, L, R).
row(l_ltc, R) :- vals(l, L), evs(ltc, l, L, R).
row(l_sel, R) :- vals(l, L), evs(sel, l, L, R).
row(l_std, R) :- vals(l, L), evs(std, l, L, R).
row(l_tint, R) :- vals(l, L), evs(tint, l, L, R).
row(l_uni, R) :- vals(l, L), evs(uni, l, L, R).
row(l_succ, R) :- vals(l, L), evs(succ, l, L, R).
row(l_plus, R) :- vals(l, L), evs(plus, l, L, R).
row(l_fmt_d, R) :- vals(l, L), fname(d, F), fms(F, L, R).
row(l_fmt_dd, R) :- vals(l, L), fname(dd, F), fms(F, L, R).
row(l_fmt_d2, R) :- vals(l, L), fname(d2, F), fms(F, L, R).
row(l_fmt_dd2, R) :- vals(l, L), fname(dd2, F), fms(F, L, R).
row(l_fmt_f, R) :- vals(l, L), fname(f, F), fms(F, L, R).
row(l_fmt_f0, R) :- vals(l, L), fname(f0, F), fms(F, L, R).
row(l_fmt_f2, R) :- vals(l, L), fname(f2, F), fms(F, L, R).
row(l_fmt_e, R) :- vals(l, L), fname(e, F), fms(F, L, R).
row(l_fmt_g, R) :- vals(l, L), fname(g, F), fms(F, L, R).
row(l_fmt_a, R) :- vals(l, L), fname(a, F), fms(F, L, R).
row(l_fmt_w, R) :- vals(l, L), fname(w, F), fms(F, L, R).
row(l_fmt_p, R) :- vals(l, L), fname(p, F), fms(F, L, R).
row(s_add1, R) :- vals(s, L), evs(add1, s, L, R).
row(s_sub1, R) :- vals(s, L), evs(sub1, s, L, R).
row(s_dbl, R) :- vals(s, L), evs(dbl, s, L, R).
row(s_zero, R) :- vals(s, L), evs(zero, s, L, R).
row(s_neg, R) :- vals(s, L), evs(neg, s, L, R).
row(s_abs, R) :- vals(s, L), evs(abs, s, L, R).
row(s_sign, R) :- vals(s, L), evs(sign, s, L, R).
row(s_mul, R) :- vals(s, L), evs(mul, s, L, R).
row(s_sq, R) :- vals(s, L), evs(sq, s, L, R).
row(s_idiv, R) :- vals(s, L), evs(idiv, s, L, R).
row(s_mod, R) :- vals(s, L), evs(mod, s, L, R).
row(s_modn, R) :- vals(s, L), evs(modn, s, L, R).
row(s_rmod, R) :- vals(s, L), evs(rmod, s, L, R).
row(s_rem, R) :- vals(s, L), evs(rem, s, L, R).
row(s_div, R) :- vals(s, L), evs(div, s, L, R).
row(s_slash, R) :- vals(s, L), evs(slash, s, L, R).
row(s_half, R) :- vals(s, L), evs(half, s, L, R).
row(s_min, R) :- vals(s, L), evs(min, s, L, R).
row(s_max, R) :- vals(s, L), evs(max, s, L, R).
row(s_minf, R) :- vals(s, L), evs(minf, s, L, R).
row(s_maxf, R) :- vals(s, L), evs(maxf, s, L, R).
row(s_gcd, R) :- vals(s, L), evs(gcd, s, L, R).
row(s_gcdx, R) :- vals(s, L), evs(gcdx, s, L, R).
row(s_pow2, R) :- vals(s, L), evs(pow2, s, L, R).
row(s_hat2, R) :- vals(s, L), evs(hat2, s, L, R).
row(s_expn, R) :- vals(s, L), evs(expn, s, L, R).
row(s_hat0, R) :- vals(s, L), evs(hat0, s, L, R).
row(s_int, R) :- vals(s, L), evs(int, s, L, R).
row(s_float, R) :- vals(s, L), evs(float, s, L, R).
row(s_trunc, R) :- vals(s, L), evs(trunc, s, L, R).
row(s_addf, R) :- vals(s, L), evs(addf, s, L, R).
row(s_mulf, R) :- vals(s, L), evs(mulf, s, L, R).
row(s_shr, R) :- vals(s, L), evs(shr, s, L, R).
row(s_shl, R) :- vals(s, L), evs(shl, s, L, R).
row(s_and, R) :- vals(s, L), evs(and, s, L, R).
row(s_or, R) :- vals(s, L), evs(or, s, L, R).
row(s_xor, R) :- vals(s, L), evs(xor, s, L, R).
row(s_not, R) :- vals(s, L), evs(not, s, L, R).
row(s_msb, R) :- vals(s, L), evs(msb, s, L, R).
row(s_lsb, R) :- vals(s, L), evs(lsb, s, L, R).
row(s_getbit, R) :- vals(s, L), evs(getbit, s, L, R).
row(s_eqf, R) :- vals(s, L), evs(eqf, s, L, R).
row(s_ltf, R) :- vals(s, L), evs(ltf, s, L, R).
row(s_gtf, R) :- vals(s, L), evs(gtf, s, L, R).
row(s_ltc, R) :- vals(s, L), evs(ltc, s, L, R).
row(s_sel, R) :- vals(s, L), evs(sel, s, L, R).
row(s_std, R) :- vals(s, L), evs(std, s, L, R).
row(s_tint, R) :- vals(s, L), evs(tint, s, L, R).
row(s_uni, R) :- vals(s, L), evs(uni, s, L, R).
row(s_succ, R) :- vals(s, L), evs(succ, s, L, R).
row(s_plus, R) :- vals(s, L), evs(plus, s, L, R).
row(s_fmt_d, R) :- vals(s, L), fname(d, F), fms(F, L, R).
row(s_fmt_dd, R) :- vals(s, L), fname(dd, F), fms(F, L, R).
row(s_fmt_d2, R) :- vals(s, L), fname(d2, F), fms(F, L, R).
row(s_fmt_dd2, R) :- vals(s, L), fname(dd2, F), fms(F, L, R).
row(s_fmt_f, R) :- vals(s, L), fname(f, F), fms(F, L, R).
row(s_fmt_f0, R) :- vals(s, L), fname(f0, F), fms(F, L, R).
row(s_fmt_f2, R) :- vals(s, L), fname(f2, F), fms(F, L, R).
row(s_fmt_e, R) :- vals(s, L), fname(e, F), fms(F, L, R).
row(s_fmt_g, R) :- vals(s, L), fname(g, F), fms(F, L, R).
row(s_fmt_a, R) :- vals(s, L), fname(a, F), fms(F, L, R).
row(s_fmt_w, R) :- vals(s, L), fname(w, F), fms(F, L, R).
row(s_fmt_p, R) :- vals(s, L), fname(p, F), fms(F, L, R).
row(c_add1, R) :- vals(c, L), evs(add1, c, L, R).
row(c_sub1, R) :- vals(c, L), evs(sub1, c, L, R).
row(c_dbl, R) :- vals(c, L), evs(dbl, c, L, R).
row(c_zero, R) :- vals(c, L), evs(zero, c, L, R).
row(c_neg, R) :- vals(c, L), evs(neg, c, L, R).
row(c_abs, R) :- vals(c, L), evs(abs, c, L, R).
row(c_sign, R) :- vals(c, L), evs(sign, c, L, R).
row(c_mul, R) :- vals(c, L), evs(mul, c, L, R).
row(c_sq, R) :- vals(c, L), evs(sq, c, L, R).
row(c_idiv, R) :- vals(c, L), evs(idiv, c, L, R).
row(c_mod, R) :- vals(c, L), evs(mod, c, L, R).
row(c_modn, R) :- vals(c, L), evs(modn, c, L, R).
row(c_rmod, R) :- vals(c, L), evs(rmod, c, L, R).
row(c_rem, R) :- vals(c, L), evs(rem, c, L, R).
row(c_div, R) :- vals(c, L), evs(div, c, L, R).
row(c_slash, R) :- vals(c, L), evs(slash, c, L, R).
row(c_half, R) :- vals(c, L), evs(half, c, L, R).
row(c_min, R) :- vals(c, L), evs(min, c, L, R).
row(c_max, R) :- vals(c, L), evs(max, c, L, R).
row(c_minf, R) :- vals(c, L), evs(minf, c, L, R).
row(c_maxf, R) :- vals(c, L), evs(maxf, c, L, R).
row(c_gcd, R) :- vals(c, L), evs(gcd, c, L, R).
row(c_gcdx, R) :- vals(c, L), evs(gcdx, c, L, R).
row(c_pow2, R) :- vals(c, L), evs(pow2, c, L, R).
row(c_hat2, R) :- vals(c, L), evs(hat2, c, L, R).
row(c_expn, R) :- vals(c, L), evs(expn, c, L, R).
row(c_hat0, R) :- vals(c, L), evs(hat0, c, L, R).
row(c_int, R) :- vals(c, L), evs(int, c, L, R).
row(c_float, R) :- vals(c, L), evs(float, c, L, R).
row(c_trunc, R) :- vals(c, L), evs(trunc, c, L, R).
row(c_addf, R) :- vals(c, L), evs(addf, c, L, R).
row(c_mulf, R) :- vals(c, L), evs(mulf, c, L, R).
row(c_shr, R) :- vals(c, L), evs(shr, c, L, R).
row(c_shl, R) :- vals(c, L), evs(shl, c, L, R).
row(c_and, R) :- vals(c, L), evs(and, c, L, R).
row(c_or, R) :- vals(c, L), evs(or, c, L, R).
row(c_xor, R) :- vals(c, L), evs(xor, c, L, R).
row(c_not, R) :- vals(c, L), evs(not, c, L, R).
row(c_msb, R) :- vals(c, L), evs(msb, c, L, R).
row(c_lsb, R) :- vals(c, L), evs(lsb, c, L, R).
row(c_getbit, R) :- vals(c, L), evs(getbit, c, L, R).
row(c_eqf, R) :- vals(c, L), evs(eqf, c, L, R).
row(c_ltf, R) :- vals(c, L), evs(ltf, c, L, R).
row(c_gtf, R) :- vals(c, L), evs(gtf, c, L, R).
row(c_ltc, R) :- vals(c, L), evs(ltc, c, L, R).
row(c_sel, R) :- vals(c, L), evs(sel, c, L, R).
row(c_std, R) :- vals(c, L), evs(std, c, L, R).
row(c_tint, R) :- vals(c, L), evs(tint, c, L, R).
row(c_uni, R) :- vals(c, L), evs(uni, c, L, R).
row(c_succ, R) :- vals(c, L), evs(succ, c, L, R).
row(c_plus, R) :- vals(c, L), evs(plus, c, L, R).
row(c_fmt_d, R) :- vals(c, L), fname(d, F), fms(F, L, R).
row(c_fmt_dd, R) :- vals(c, L), fname(dd, F), fms(F, L, R).
row(c_fmt_d2, R) :- vals(c, L), fname(d2, F), fms(F, L, R).
row(c_fmt_dd2, R) :- vals(c, L), fname(dd2, F), fms(F, L, R).
row(c_fmt_f, R) :- vals(c, L), fname(f, F), fms(F, L, R).
row(c_fmt_f0, R) :- vals(c, L), fname(f0, F), fms(F, L, R).
row(c_fmt_f2, R) :- vals(c, L), fname(f2, F), fms(F, L, R).
row(c_fmt_e, R) :- vals(c, L), fname(e, F), fms(F, L, R).
row(c_fmt_g, R) :- vals(c, L), fname(g, F), fms(F, L, R).
row(c_fmt_a, R) :- vals(c, L), fname(a, F), fms(F, L, R).
row(c_fmt_w, R) :- vals(c, L), fname(w, F), fms(F, L, R).
row(c_fmt_p, R) :- vals(c, L), fname(p, F), fms(F, L, R).
row(p_fmt_d, R) :- lits(L0), plus0(L0, L), fname(d, F), fms(F, L, R).
row(p_fmt_f, R) :- lits(L0), plus0(L0, L), fname(f, F), fms(F, L, R).
row(p_fmt_f0, R) :- lits(L0), plus0(L0, L), fname(f0, F), fms(F, L, R).
row(p_fmt_e, R) :- lits(L0), plus0(L0, L), fname(e, F), fms(F, L, R).
row(p_fmt_g, R) :- lits(L0), plus0(L0, L), fname(g, F), fms(F, L, R).
row(t_codes, R) :- vals(c, L), txs(codes, L, R).
row(t_rt, R) :- vals(c, L), txs(rt, L, R).
row(t_print, R) :- vals(c, L), txs(print, L, R).
row(t_canon, R) :- vals(c, L), txs(canon, L, R).
row(t_atomn, R) :- vals(c, L), txs(atomn, L, R).
row(d01, S) :- format(atom(S), '~0f', [36028797018963969+0]).

answer_atom(Id, A) :-
    row(Id, R),
    term_to_atom(R, A).

go :-
    forall(clause(row(Id, _), _), ( answer_atom(Id, A) -> format("~w ~w~n", [Id, A]) ; format("~w ~w~n", [Id, failed]) )).
