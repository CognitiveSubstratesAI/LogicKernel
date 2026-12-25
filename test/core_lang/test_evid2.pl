% ORIGINAL: the rows of test/core_lang/test_evid2.jl — not an upstream file.
% test/core_lang/test_evid2.pl — EVID2's rows (audit D-1443): the observable behaviour of the C names SMALLGAP2, SMALLGAP3 and SMALLGAP4
% leave to a Julia construct. Each `tN(R)` is one row; test_evid2.out holds the pin's (swipl 10.1.20, 18168e62) answers: R is the
% answer term, or false, or error(Formal, Context) (a Context is not compared: rows wanting one print the Formal only).
%   t0-t3    pl-bisim.c pool_alloc, pool_create, free_graph, free_automaton (term_factorized/3, term_minimal/2, term_automaton/2, automaton_minimal/2)
%   t4-t5    pl-variant.c add_node_buffer (=@= on terms with thousands of nodes)
%   t6       pl-setup.c agc_handler (garbage_collect_atoms/0 and the atoms that stay)
%   t7-t8    pl-read.c need_unlock, unlock (read_term, a syntax error, an atom GC in between)
%   t9       pl-read.c static_assert (the character classes PL_CTYPE_* and UC_* agree)
%   t10-t11  pl-dtoa.c ACQUIRE_DTOA_LOCK, FREE_DTOA_LOCK (float to text)
%   t12-t13  pl-rsort.c nested_cmp (dict_pairs/3 and sort/4 order)
%   t14      pl-idgset.c lock_set, unlock_set (incremental tabling)
%   t15-t17  pl-op.c copyOperatorSymbol, freeOperatorSymbol (module operator tables)
%   t18-t19  pl-modul.c unallocProcedureSymbol, unallocList ('$destroy_module'/1)
%   t20-t21  pl-termhash.c push_var, push_attvar (variant_sha1/2, variant_hash/2)
%   t22-t23  pl-string.c addUTF8Buffer, backSkipUTF8 (non-ASCII text)
%   t24-t26  pl-trie.c move_buffer, grow_codes (trie_gen/2 state, long keys, trie_gen_compiled/2)
%   t27      pl-coverage.c save_state (a nondeterministic foreign predicate's retry state)
%   t29-t30  pl-flag.c freeFlagSymbol (flag/3 values replaced)
%   t31-t32  pl-termwalk.c ac_clearTermAgenda (the same walk twice on a shared and a cyclic term)
%   t33-t34  pl-transaction.c tr_free_clause_symbol (transaction/1)
%   t35      pl-cont.c cleanupCont (reset/3 and shift/1 continuations)
%   t36      os/pl-glob.c mb_add_path (expand_file_name/2 on a non-ASCII file name)
%   t37      pl-rec.c markAtomsRecord (recorded atoms across an atom GC)
%   t38      pl-funct.c FUNCTOR (the builtin functor table)
% UNTESTED on the kernel: written without a compile, the gate decides
:- dynamic d/1, ip_id/1.
:- table ip/1 as incremental.
:- dynamic ip_id/1 as incremental.
ip(X) :- ip_id(X).
ans(T, G, R) :- catch(( G -> R = T ; R = false ), error(E, _), R = error(E)).

% pl-bisim.c: the pool of the graph (counted, then allocated), free_graph, the automaton
t0(R) :- ans(S-Sub, ( T = g(a), X = f(T, T), term_factorized(X, S0, Sub0), S0 = S, Sub0 = Sub, X \== a ), R).
t1(R) :- ans(N-Same, ( numlist(1, 2000, Is), findall(f(a), member(_, Is), L1),
        term_minimal(L1, M), length(M, N), M = [H|Tl], ( maplist(==(H), Tl) -> Same = yes ; Same = no ) ), R).
t2(R) :- ans(A, ( X = f(a, g(a)), term_automaton(X, A) ), R).
t3(R) :- ans(M, ( term_automaton(f(g(a), g(a)), A), automaton_minimal(A, M) ), R).
% pl-variant.c: the node buffer grows past its first size
t4(R) :- ans(A-B, ( numlist(1, 4000, L1), numlist(1, 4000, L2), ( L1 =@= L2 -> A = variant ; A = other ),
        length(V1, 5000), length(V2, 5000), ( V1 =@= V2 -> B = variant ; B = other ) ), R).
t5(R) :- ans(A-B-C, ( numlist(1, 4000, L1), append(P, [_], L1), append(P, [x], L2), ( L1 =@= L2 -> A = variant ; A = other ),
        length(V1, 5000), length(V2, 5000), append(V1, [Z], W1), append(V2, [Z, Z], W2), ( W1 =@= W2 -> B = variant ; B = other ),
        length(V3, 3000), length(V4, 3000), append(V3, [Q, Q], W3), append(V4, [Q, _], W4), ( W3 =@= W4 -> C = variant ; C = other ) ), R).
% pl-setup.c agc_handler: an atom made before the atom GC is the same after it
t6(R) :- ans(Same, ( atom_concat(evid2_agc_, 123, A), garbage_collect_atoms, atom_concat(evid2_agc_, 123, B),
        ( A == B -> Same = same ; Same = different ) ), R).
% pl-read.c: the atoms of a read term stay locked until the read is done; a syntax error unlocks them
t7(R) :- ans(T-Vs, ( open_string("foo(evid2_a, 'hello world', Z, \"str\", [x|Y], 0'c).", S),
        read_term(S, T, [variable_names(Vs0)]), close(S), garbage_collect_atoms, length(Vs0, N), Vs = N ), R).
t8(R) :- ans(F-T, ( catch(term_to_atom(_, 'foo(evid2_b, '), error(syntax_error(F), _), true),
        garbage_collect_atoms, term_to_atom(T, 'foo(evid2_b, c)') ), R).
% pl-read.c static_assert: classification of characters by the PL_CTYPE_* table of the tokeniser
t9(R) :- ans(L, findall(C-Ts, ( member(C, [a, 'A', '1', ' ', '_', '.', '\n', '(', 'é', 'Z']),
        findall(T, ( member(T, [alnum, alpha, csym, csymf, digit(_), graph, lower, upper, punct, space, white, print, cntrl, end_of_line]),
                     char_type(C, T) ), Ts) ), L), R).
% pl-dtoa.c: the shortest text of a float (David Gay's dtoa, mode 0) and the fixed forms
t10(R) :- ans(L, findall(A, ( member(F, [0.1, 0.30000000000000004, 1.0e10, 1.0e-10, 123456789.123, 5.0e-324, 1.7976931348623157e308,
                             1.0e15, 1.0e22, 100.0, -0.0, 2.5e-5]), format(atom(A), '~w', [F]) ), L), R).
t11(R) :- ans(L, findall(A, ( member(F, [0.1, 1.5, 2.0e10, 1.0e-7]), member(Fmt, ['~15g', '~3e', '~4f', '~0f', '~10|~a']),
                        Fmt \== '~10|~a', format(atom(A), Fmt, [F]) ), L), R).
% pl-rsort.c: the order of keys the dict machinery sorts
t12(R) :- ans(P, ( dict_create(D, t, [b-1, a-2, c-3, z-4, k-5]), dict_pairs(D, t, P) ), R).
t13(R) :- ans(L, ( sort(1, @>=, [b-1, a-2, c-3, a-9], L) ), R).
% pl-idgset.c: the dependency sets of incremental tabling
t14(R) :- ans(L1-L2-L3, ( retractall(ip_id(_)), assertz(ip_id(1)), findall(X, ip(X), A1), sort(A1, L1),
        assertz(ip_id(2)), findall(X, ip(X), A2), sort(A2, L2), retract(ip_id(1)), findall(X, ip(X), A3), sort(A3, L3) ), R).
% pl-op.c: a module's operator table, the copy a new module's lookup makes and its removal
t15(R) :- ans(A-B-C-D, ( opm:op(700, xfx, evid2_arrow), ( opm:current_op(P, Ty, evid2_arrow) -> A = P/Ty ; A = none ),
        ( current_op(_, _, evid2_arrow) -> B = in_user ; B = not_in_user ),
        opm:op(0, xfx, evid2_arrow), ( opm:current_op(_, _, evid2_arrow) -> C = still ; C = removed ),
        ( catch(opm2:current_op(_, _, evid2_arrow), _, fail) -> D = in_opm2 ; D = not_in_opm2 ) ), R).
t16(R) :- ans(A-B-C, ( op(750, xfy, evid2_user_op), ( opm3:current_op(P, T, evid2_user_op) -> A = P/T ; A = none ),
        opm3:op(0, xfy, evid2_user_op), ( opm3:current_op(_, _, evid2_user_op) -> B = still ; B = hidden ),
        ( current_op(P2, T2, evid2_user_op) -> C = P2/T2 ; C = gone ) ), R).
t17(R) :- ans(L, ( op(700, xfx, [evid2_o1, evid2_o2]), findall(N-P-T, ( member(N, [evid2_o1, evid2_o2]), current_op(P, T, N) ), L) ), R).
% pl-modul.c: a module's procedure table and super list, up to the module's destruction
t18(R) :- ans(A-B-C, ( assertz(dm:p(1)), assertz(dm:p(2)), findall(X, dm:p(X), A),
        add_import_module(dm, system, start), findall(S, import_module(dm, S), Ss), msort(Ss, B),
        ( current_predicate(dm:p/1) -> C = defined ; C = undefined ) ), R).
t19(R) :- ans(A-B-C, ( assertz(dm2b:q(1)), ( catch('$destroy_module'(dm2b), error(E0, _), true) -> C = E0 ; C = none ),
        set_module(dm2:class(temporary)), assertz(dm2:q(1)), assertz(dm2:q(2)), add_import_module(dm2, system, start),
        '$destroy_module'(dm2),
        ( current_module(dm2) -> A = alive ; A = gone ), ( catch(dm2:q(_), error(E, _), true) -> B = E ; B = false ) ), R).
% pl-termhash.c: variables numbered in walk order, the cells restored; an attributed variable
t20(R) :- ans(A-B-C-D, ( variant_sha1(f(X, Y, X), H1), variant_sha1(f(A1, B1, A1), H2), variant_sha1(f(A1, B1, B1), H3),
        ( H1 == H2 -> A = same ; A = different ), ( H1 == H3 -> B = same ; B = different ),
        ( var(X), var(Y), X \== Y -> C = cells_intact ; C = changed ),
        variant_hash(f(X, Y, X), V1), variant_hash(f(Y, X, Y), V2), ( V1 == V2 -> D = same ; D = different ) ), R).
t21(R) :- ans(A-B-C-D, ( put_attr(X, evid2_m, 1), catch(variant_sha1(f(X), _), error(E, _), true),
        ( nonvar(E) -> A = E ; A = no_error ),
        put_attr(Y, evid2_m, 2), variant_hash(f(X, X), V1), variant_hash(f(Y, Y), V2), ( V1 == V2 -> B = same ; B = different ),
        get_attr(X, evid2_m, C), get_attr(Y, evid2_m, D) ), R).
% pl-string.c: UTF-8 text, forwards and backwards
t22(R) :- ans(A-B-C-D, ( atom_length('héllo wörld ✓', A), sub_atom('aé✓b', 1, 2, After, B0), B = B0-After,
        char_code(Ch, 0x2713), C = Ch, atom_codes(Atm, [0x1F600, 0xe9, 0x41]), atom_length(Atm, D) ), R).
t23(R) :- ans(L-Str, ( findall(B-S, sub_atom('é✓z', B, 1, _, S), L), sub_string("é✓z€", 2, 2, After, SS), Str = SS-After ), R).
% pl-trie.c: the state a trie enumeration keeps between answers, long keys, the compiled form
t24(R) :- ans(N-M-K, ( trie_new(T), forall(between(1, 500, I), trie_insert(T, f(I, k), I)),
        findall(V, trie_gen(T, _, V), Vs), length(Vs, N), sum_list(Vs, Sum), M = Sum,
        aggregate_all(count, ( trie_gen(T, K1, _), trie_gen(T, K2, _), K1 == K2 ), K) ), R).
t25(R) :- ans(V-N, ( trie_new(T), numlist(1, 2000, L), trie_insert(T, L, long), trie_lookup(T, L, V),
        append(L, [x], L2), trie_insert(T, L2, longer), findall(Z, trie_gen(T, _, Z), Zs), msort(Zs, S), length(S, N) ), R).
t26(R) :- ans(N, ( trie_new(T), forall(between(1, 300, I), trie_insert(T, g(I, h(I)))),
        trie_insert(T, g(a, b)), aggregate_all(count, trie_gen_compiled(T, _), N) ), R).
% pl-coverage.c save_state: the retry address of a nondeterministic foreign predicate
t27(R) :- ans(L-M, ( findall(B-A, sub_atom(abcd, B, 1, A, _), L), findall(X-Y, ( between(1, 3, X), between(1, 2, Y) ), M) ), R).
% pl-flag.c: flag/3 replaces a value and returns the old one
t29(R) :- ans(_, ( flag(evid2_k0, _, 2**70) ), R).
t30(R) :- ans(A-B-C-D, ( flag(evid2_k, A, 2**40), flag(evid2_k, B, 1.5), flag(evid2_k, C, 7), flag(evid2_k, D, D + 1) ), R).
% pl-termwalk.c: a second walk of the same term gives the same answer (no mark left behind)
t31(R) :- ans(A-B-C-D-E, ( T = g(Y), X = f(T, T, Y, Z), term_variables(X, V1), term_variables(X, V2), length(V1, A), length(V2, B),
        ( ground(X) -> C = ground ; C = nonground ), ( ground(g(a)) -> D = ground ; D = nonground ),
        Z = 1, term_variables(X, V3), length(V3, E) ), R).
t32(R) :- ans(A-B-C-D, ( X = f(X, Y), ( cyclic_term(X) -> A = cyclic ; A = acyclic ), term_variables(X, V1), term_variables(X, V2),
        length(V1, B0), length(V2, B1), B = B0/B1, ( ground(X) -> C = ground ; C = nonground ),
        copy_term(X, X2), ( cyclic_term(X2) -> D = cyclic ; D = acyclic ), Y == Y ), R).
% pl-transaction.c: a transaction's clause table, committed and discarded
t33(R) :- ans(A-B-C, ( retractall(d(_)), ( transaction(( assertz(d(1)), fail )) -> A = ok ; A = rolled_back ),
        findall(X, d(X), B), transaction(( assertz(d(2)), assertz(d(3)), retract(d(2)) )), findall(Y, d(Y), C) ), R).
t34(R) :- ans(A-B, ( retractall(d(_)), assertz(d(1)),
        catch(transaction(( retract(d(1)), assertz(d(7)), throw(evid2_ball) )), evid2_ball, A = caught), findall(X, d(X), B) ), R).
% pl-cont.c: delimited continuations
t35(R) :- ans(A-B-C, ( reset(evid2_p(X), Ball, Cont), A = Ball, call(Cont), B = X,
        reset(evid2_p(Y), Ball2, Cont2), ( Cont2 == 0 -> C = done ; call(Cont2), C = Y-Ball2 ) ), R).
evid2_p(X) :- shift(ball(1)), X = after_shift.
% os/pl-glob.c: a file name with a non-ASCII character in a pattern's expansion
% (the paths are built with atomic_list_concat/2: directory_file_path/3 is library(filesex), which the kernel does not load)
t36(R) :- ans(L, ( tmp_file(evid2, Dir), make_directory(Dir),
        forall(member(N, ['é.evid2', 'z.evid2', '✓.evid2']), ( atomic_list_concat([Dir, '/', N], P), open(P, write, S), close(S) )),
        atomic_list_concat([Dir, '/*.evid2'], Pat), expand_file_name(Pat, Fs0), findall(B, ( member(F, Fs0), file_base_name(F, B) ), Bs),
        msort(Bs, L),
        forall(member(N, ['é.evid2', 'z.evid2', '✓.evid2']), ( atomic_list_concat([Dir, '/', N], P), delete_file(P) )), delete_directory(Dir) ), R).
% pl-rec.c: the atoms of a recorded term stay across an atom GC
t37(R) :- ans(X-Y, ( atom_concat(evid2_rec_, 77, A), recorda(evid2_key, f(A, "s", [A, b], 1.5), Ref), garbage_collect_atoms,
        recorded(evid2_key, X, Ref), erase(Ref), garbage_collect_atoms, X = f(A2, _, _, _), atom_concat(evid2_rec_, 77, Y0), Y = A2-Y0 ), R).
% pl-funct.c: the functors built in at start
t38(R) :- ans(L, findall(N/A, ( member(N/A, [(',')/2, '[|]'/2, '{}'/1, (:-)/2, (-)/1, (:)/2, call/1, '$VAR'/1, evid2_no_such/9]),
        current_functor(N, A) ), L), R).
