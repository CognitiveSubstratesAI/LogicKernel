% S13S1104C: the upstream tests of fixes made between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4): text, dicts, transactions, arithmetic, streams.
% Each row t_Id(R) answers an atom; `yes` is what the commit's own test asks for. The rows run in order in one process.

yes(G, R) :- ( catch(G, E, true) -> ( var(E) -> R = yes ; E = error(F, _) -> term_to_atom(F, R) ; term_to_atom(E, R) ) ; R = no ).

% 9c5dd06b4, tests/core_text/test_text.pl sub_atom:icasechk and the eight after it
t_ic(R) :- yes(( sub_atom_icasechk('Jan Wielemaker', S, wiel), S == 4 ), R).
t_ic_nonletter(R) :- yes(\+ sub_atom_icasechk('Jan Wielemaker', _, 'jan@'), R).
t_ic_upper_needle(R) :- yes(\+ sub_atom_icasechk('Jan Wielemaker', _, 'WIEL'), R).
t_ic_latin1(R) :- yes(( sub_atom_icasechk('L\'\xC9\COLE', S, '\xE9\cole'), S == 2 ), R).
t_ic_wide(R) :- yes(( sub_atom_icasechk('\x3A3\\x39F\\x3A6\\x399\\x391\', S, '\x3C6\\x3B9\\x3B1\'), S == 2 ), R).
t_ic_mixed(R) :- yes(( sub_atom_icasechk('L\'\xC9\COLE \x20AC\', S, '\xE9\cole'), S == 2 ), R).
t_ic_non_bmp(R) :- yes(( sub_atom_icasechk('x\x10400\\x10401\', S, '\x10428\\x10429\'), S == 1 ), R).
t_ic_start_non_bmp(R) :- yes(sub_atom_icasechk('\x10400\\x10401\X', 2, x), R).
t_ic_start_fail(R) :- yes(\+ sub_atom_icasechk('\x3A3\\x39F\\x3A6\\x399\\x391\', 1, '\x3C6\\x3B9\\x3B1\'), R).
% the end of the haystack: a needle as long as the rest matches, one longer does not (pl-prims.c, `hay.length-i < nlen`)
t_ic_end(R) :- yes(( sub_atom_icasechk('xAB', S, ab), S == 1, \+ sub_atom_icasechk('xAB', _, abc), \+ sub_atom_icasechk(abc, 5, '') ), R).

% 723bb3e91, tests/transaction/test_transactions.pl transaction:bulk_events
:- dynamic sc_p/1.
sc_bulk_event(Action, _ClauseRef) :- ( nb_current(sc_bulk_events, L0) -> nb_setval(sc_bulk_events, [Action|L0]) ; true ).
t_bulk_events(R) :- yes(sc_bulk_events, R).
sc_bulk_events :-
    prolog_listen(sc_p/1, sc_bulk_event),
    assertz(sc_p(1)),
    nb_setval(sc_bulk_events, []),
    transaction(user:( assertz(sc_p(2)), retract(sc_p(1)) ), [bulk(true)]),
    nb_getval(sc_bulk_events, Events0),
    prolog_unlisten(sc_p/1, sc_bulk_event),
    msort(Events0, Events),
    Events == [assertz, retract].

% 723bb3e91, tests/tabling/test_transact_mono.pl test_transact_mono_3:bulk_retract
:- dynamic sc_d/1 as monotonic.
:- table sc_mp/1 as (monotonic).
:- table sc_mq/1 as (monotonic).
sc_mp(X) :- sc_d(X).
sc_mq(Y) :- sc_mp(X), Y is X*10.
t_bulk_retract(R) :- yes(sc_bulk_retract, R).
sc_bulk_retract :-
    assertz(sc_d(1)), assertz(sc_d(2)),
    findall(X, sc_mq(X), Q0), msort(Q0, [10,20]),
    transaction(user:retract(sc_d(1)), [bulk(true)]),
    findall(X, sc_mq(X), Q),
    Q == [20].

% c16200e4a, tests/core_lang/test_dict.pl 'dict_pairs/3' (B is created first and has the lower handle, so the pairs are sorted)
t_dict_pairs_order(R) :- yes(( atom_codes(B, "sc_dict_pairs_order_b"), atom_codes(A, "sc_dict_pairs_order_a"),
    dict_pairs(D, t, [B-1, A-2]), dict_pairs(D, _, Pairs), Pairs = [K1-_, K2-_], K1 == A, K2 == B ), R).

% b5003fb35, tests/rational/test_ieee754.pl: pow_negative, pow_zero, pow_underflow, erfc_large, erfc_underflow, exact_at_inf, correct_rnding
sc_roundto(Exp, r(Rc,Rp,Rn,Rz)) :-
    Rc is roundtoward(Exp, to_nearest), Rp is roundtoward(Exp, to_positive),
    Rn is roundtoward(Exp, to_negative), Rz is roundtoward(Exp, to_zero).
t_pow_negative(R) :- yes(( sc_roundto((-2.5)**3.0, r(_,Rp,Rn,Rz)), Rn =< -15.625, -15.625 =< Rp, Rz < 0 ), R).
t_pow_zero(R) :- yes(( sc_roundto(2.0**(-1.0Inf), r(R1,R2,R3,R4)), [R1,R2,R3,R4] == [0.0,0.0,0.0,0.0] ), R).
t_pow_underflow(R) :- yes(( sc_roundto(0.5**2000.0, r(_,Rp,Rn,Rz)), Rp > 0.0, Rn == 0.0, Rz == 0.0 ), R).
% V11.0.4's form of erfc_large: the C library may be a few ulp off, so the bounds need not hold the true value
t_erfc_large(R) :- yes(( T = 1.5374597944280348e-12, sc_roundto(erfc(5.0), r(_,Rp,Rn,_)), max(abs(Rp-T), abs(Rn-T))/T < 1.0e-15 ), R).
t_erfc_underflow(R) :- yes(( sc_roundto(erfc(10.0), r(_,Rp,Rn,_)), Rp >= 2.0e-45, Rn >= 0.0 ), R).
t_exact_at_inf(R) :- yes(( sc_roundto(exp(-1.0Inf), A), sc_roundto(erf(1.0Inf), B), sc_roundto(tanh(-1.0Inf), C),
    [A,B,C] == [r(0.0,0.0,0.0,0.0), r(1.0,1.0,1.0,1.0), r(-1.0,-1.0,-1.0,-1.0)] ), R).
% the lower limit of cosh/1 and acosh/1 (CR_FUNC_L): 1.0 and 0.0 are not left downwards
t_limit(R) :- yes(( sc_roundto(cosh(0.0), r(1.0,P,1.0,1.0)), P > 1.0, sc_roundto(acosh(1.0), r(0.0,Q,0.0,0.0)), Q > 0.0 ), R).
% correct_rnding draws ten random values of X in [Low,High] per function; here they are fixed points of the range
sc_correct_rnd(Exp, X, L, H) :-
    forall(( between(1, 10, I), X is L+(I-0.37)/10*(H-L) ), ( sc_roundto(Exp, Rs), sc_check_round(Rs) -> true ; throw(sc_rnd(Exp)) )).
sc_check_round(r(R,R,R,R)) :- float(R), ( float_class(R, infinite) ; abs(R) =< 10, R =:= integer(R) ), !.
sc_check_round(r(Rc,Rp,Rn,Rz)) :-
    abs((Rp-Rc+Rn-Rz)/max(1.0,abs(Rc))) < 4e-15,
    Rn =< Rc, Rc =< Rp, ( Rc < 0 -> Rz >= Rc, Rn < Rz ; Rz =< Rc, Rz < Rp ), Rn < Rp.
t_correct_rnding(R) :- yes((
    sc_correct_rnd(exp(X),X,-5,5), sc_correct_rnd(log(X),X,0,50), sc_correct_rnd(sin(X),X,-pi,pi), sc_correct_rnd(tan(X),X,-pi,pi),
    sc_correct_rnd(asin(X),X,-1,1), sc_correct_rnd(acos(X),X,-1,1), sc_correct_rnd(atan2(X,1.0),X,-5,5),
    sc_correct_rnd(sinh(X),X,-5,5), sc_correct_rnd(cosh(X),X,-5,5), sc_correct_rnd(tanh(X),X,-5,5) ), R).
t_correct_rnding_hyp(R) :- yes((
    sc_correct_rnd(asinh(X),X,-5,5), sc_correct_rnd(acosh(X),X,1,5), sc_correct_rnd(atanh(X),X,-1,1) ), R).
% as the unit does: lgamma/1 of X =< 0 is an overflow, which is infinity under this flag and an error without it
t_correct_rnding_pow(R) :- yes(setup_call_cleanup(set_prolog_flag(float_overflow, infinity), sc_pow, set_prolog_flag(float_overflow, error)), R).
sc_pow :-
    Pi is pi, sc_correct_rnd(X**Pi,X,0,10), sc_correct_rnd(Pi**X,X,-5,5), sc_correct_rnd(X**3.0,X,-5,5),
    sc_correct_rnd(erf(X),X,-5,5), sc_correct_rnd(erfc(X),X,-5,5), sc_correct_rnd(lgamma(X),X,-5,5).

% cf75eade6, beside tests/core_text/test_write.pl write_quoted: a space and a visible symbol are written as they are (the first case and
% the `default` of the switch)
t_wq_plain(R) :- yes(( with_output_to(string(S), write_term('a b\x20AC\', [quoted(true)])), string_codes(S, [0'', 0'a, 0' , 0'b, 0x20AC, 0'']) ), R).
