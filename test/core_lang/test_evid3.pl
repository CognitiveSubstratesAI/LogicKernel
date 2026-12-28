% ORIGINAL: the rows of test/core_lang/test_evid3.jl — not an upstream file.
% test/core_lang/test_evid3.pl — EVID3's rows (audit D-1443 (1)): the observable behaviour of the 21 GAPS4 (c) candidates that leave to a
% Julia construct. Each `tN(R)` is one row; test_evid3.out holds the pin's (swipl 10.1.20, 18168e62) answers: R is the answer term, or
% false, or error(Formal) (a Context is not compared).
%   t0-t3    pl-alloc.c globalBlob (strings of every length around the word size, wide strings, a long string kept in a clause)
%   t4-t6    pl-alloc.c stack_malloc, stack_realloc, stack_free (statistics(stack, X) grows with the stacks, shrinks with trim_stacks)
%   t7-t8    pl-alloc.c malloc_property, set_malloc (not registered without tcmalloc)
%   t9       pl-atom.c track_atom ('$track_atom'/2 does not exist in a release build)
%   t10-t11  pl-comp.c freeVarDefs (a clause with 400 variables), make_atom_reachable (atoms made at run time inside a called conjunction)
%   t12-t13  pl-gmp.c mp_alloc, mp_realloc, mp_free (big integers built, grown and dropped)
%   t14-t15  pl-prof.c prof_release_def (reset_profiler leaves no node holding a definition); free_relatives has a white-box row in test_evid3.jl (a hand-built call tree)
%   t16-t19  pl-vmi.c VMH (wakeup; trie_gen_compiled/2: the compiled trie, trie_gen_type_error)
%   t20-t22  pl-gmp.c cleanupGMP (the integers at the bounds of its constants MPZ_MIN/MAX_TAGGED, MPZ_MIN/MAX_INT64, MPZ_MAX_UINT64)
% UNTESTED on the kernel: written without a compile, the gate decides
ans(T, G, R) :- catch(( G -> R = T ; R = false ), error(E, _), R = error(E)).

% pl-alloc.c globalBlob: header, data, pad, header words; len+1 bytes rounded up to words
cs(N, Cs) :- length(Cs, N), maplist(=(0'a), Cs).
blob_ok(N) :- cs(N, Cs), string_codes(S, Cs), string_length(S, N), string_codes(S, Cs2), Cs2 == Cs,
    ( N >= 3 -> sub_string(S, 1, 1, _, One), One == "a" ; true ).
t0(R) :- ans(L, findall(N-ok, ( member(N, [0, 1, 6, 7, 8, 9, 15, 16, 17, 63, 64, 65, 1000]), blob_ok(N) ), L), R).
t1(R) :- ans(A-B-C-D, ( S = "é✓z", string_length(S, A), string_concat("é", X, S), B = X,
        sub_string(S, 1, 1, _, C), string_code(3, S, D) ), R).
t2(R) :- ans(N-Same, ( cs(4001, Cs), string_codes(S, Cs), assertz(longs(S)), garbage_collect, longs(S2),
        string_length(S2, N), ( S2 == S -> Same = same ; Same = other ) ), R).
t3(R) :- ans(L, ( string_concat("ab", "cdefgh", S1), string_concat(S1, "ijklmnopq", S2), string_length(S2, Len),
        sub_string(S2, 6, 4, After, Sub), L = Len-Sub-After ), R).
:- dynamic longs/1.

% pl-alloc.c stack_malloc/stack_realloc/stack_free: GD->statistics.stack_space is what statistics(stack, X) reads
t4(R) :- ans(P, ( statistics(stack, S0), integer(S0), S0 > 0, P = positive ), R).
t5(R) :- ans(G, ( statistics(stack, S0), numlist(1, 1000000, L), statistics(stack, S1), length(L, _),
        ( S1 > S0 -> G = grown ; G = same ) ), R).
t6(R) :- ans(T, ( numlist(1, 1000000, L), sum_list(L, _), statistics(stack, S1), nb_setval(evid3_s1, S1), true,
        garbage_collect, trim_stacks, statistics(stack, S2), nb_getval(evid3_s1, S1b),
        S1c is S1b + 4096, ( S2 =< S1c -> T = not_larger ; T = larger ) ), R).

% pl-alloc.c malloc_property, set_malloc: registered only when tcmalloc's symbols are linked
t7(R) :- ans(x, malloc_property(_), R).
t8(R) :- ans(x, set_malloc('tcmalloc.max_total_thread_cache_bytes'(1000000)), R).

% pl-atom.c track_atom: PRED_IMPL inside #ifdef O_DEBUG_ATOMGC
t9(R) :- ans(x, '$track_atom'(foo, _), R).

% pl-comp.c freeVarDefs: the variable table of a clause, here 400 variables
t10(R) :- ans(N-Y, ( numlist(1, 400, Is), length(Vs, 400), Head =.. [bigv|Vs],
        Body = ( Vs = Is ),
        assertz(( Head :- Body )), length(Args, 400), Goal =.. [bigv|Args], call(Goal), Args = [A1|_],
        last(Args, Y), A1 == 1, length(Args, N) ), R).
t11(R) :- ans(Same, ( atom_codes(A, "evid3_runtime_atom_one"), atom_codes(B, "evid3_runtime_atom_two"),
        G = ( atom(A), garbage_collect_atoms, atom(B), A \== B ), call(G),
        atom_length(A, LA), atom_length(B, LB), Same = LA-LB ), R).

% pl-gmp.c mp_alloc, mp_realloc, mp_free: the memory of big numbers (the size limit itself: evidence/EVID3/probe_gmp.out)
fact(0, 1) :- !.
fact(N, F) :- N1 is N-1, fact(N1, F1), F is N*F1.
t12(R) :- ans(M-B, ( fact(300, F), M is F mod 1000003, B is msb(F) ), R).
t13(R) :- ans(L, ( findall(M, ( between(1, 60, K), X is 3**(K*500), M is X mod 1009 ), L0), sum_list(L0, S), length(L0, Len),
        L = Len-S ), R).

% pl-prof.c prof_release_def, free_relatives: the profiler's tables after a reset
t14(R) :- ans(L, ( reset_profiler, prof_statistics(A, B, C, D, E, F, G, H), L = [A, B, C, D, E, F, G, H] ), R).
t15(R) :- ans(L, ( reset_profiler, reset_profiler, prof_statistics(A, B, C, _, E, _, _, H), L = [A, B, C, E, H] ), R).

% pl-vmi.c VMH: the helper of the attributed-variable wakeup and the helpers of trie_gen_compiled/2 (S_TRIE_GEN)
t16(R) :- ans(Y-W, ( freeze(X, Y = 1), freeze(Z, W = 2), f(X, Z) = f(a, b) ), R).
t17(R) :- ans(K, ( trie_new(T), trie_insert(T, key), trie_gen_compiled(T, K) ), R).
t18(R) :- ans(x, trie_gen_compiled(notatrie, _), R).
t19(R) :- ans(x, ( freeze(X, fail), X = a ), R).

% pl-gmp.c cleanupGMP: the constants it clears (MPZ_MIN_TAGGED, MPZ_MAX_TAGGED, MPZ_MIN_INT64, MPZ_MAX_INT64, MPZ_MAX_UINT64) bound put_mpz,
% mpz_to_int64 and mpz_to_uint64: a number just inside or outside a bound must read back, unify and order as the same integer
t20(R) :- ans(L, findall(A-ok, ( member(K, [60, 63, 64]), member(D, [-1, 0, 1]), member(Sg, [1, -1]),
        X is Sg*(2**K+D), format(atom(A), '~d', [X]), atom_number(A, Y), X == Y, Z is X+1-1, Z == X ), L), R).
t21(R) :- ans(L, ( X is 9223372036854775807, Y is X+1, Z is Y-1, Z == X, W is -9223372036854775808, V is W-1, U is V+1, U == W,
        N is abs(W), integer(N), A is (2**64-1) /\ 255, B is (2**64-1) >> 60, C is msb(2**64), D is truncate(1.8446744073709552e19),
        L = [Y, V, N, A, B, C, D] ), R).
t22(R) :- ans(L, ( X is 2**60-1, Y is X+1, compare(O, X, Y), Y =:= 2**60, Y == 1152921504606846976, succ(X, S), S == Y,
        Y2 is Y-1, Y2 == X,
        msort([1152921504606846976, 1152921504606846975, 9223372036854775808, -9223372036854775809, 0, 18446744073709551616], M),
        L = O-M ), R).

% '$prof_statistics' and '$prof_procedure_data' have 9 arguments since 11.1.0 (the last: the global stack), 8 in 10.1.20
prof_statistics(A, B, C, D, E, F, G, H) :-
    catch('$prof_statistics'(A, B, C, D, E, F, G, H, _), error(existence_error(_, _), _), '$prof_statistics'(A, B, C, D, E, F, G, H)).
