% ORIGINAL: the rows of test/core_lang/test_g1gc_safe_points.jl - no swipl-devel counterpart (G1-GC's own: one program per safe point of docs/g1gc_safe_points.md).
% test/core_lang/test_g1gc_safe_points.pl - one row `gN(R)` per SAFE site (the SITE block of the table): each calls the predicate whose body passes
% ALLOW_GC to ensureGlobalSpace. test_g1gc_safe_points.out holds swipl's answers (10.1.20, pin 18168e62), printed by the driver of the .jl.
% The .jl runs every row twice, with ld.gc_force off and on, and compares both with the .out.
% A row prints plain terms: no blob, no dict, no continuation (`g19` prints the ball and the continuation's size class only).

% an attributed variable: put_attr/3, get_attr/3
g1(R) :- put_attr(X, m, 1), get_attr(X, m, R).
% put_attrs/2 replaces the whole list
g2(R) :- put_attrs(X, att(m, 1, [])), get_attr(X, m, R).
% del_attr/2: the last attribute gone, a plain variable again
g3(R) :- put_attr(X, m, 1), del_attr(X, m), ( attvar(X) -> R = attvar ; R = plain ).
% del_attrs/1
g4(R) :- put_attr(X, m, 1), put_attr(X, n, 2), del_attrs(X), ( attvar(X) -> R = attvar ; R = plain ).
% '$attv_unify'/2: bind an attributed variable without a wakeup
g5(R) :- put_attr(X, m, 1), '$attv_unify'(X, a), R = X.
% '$freeze'/2 through freeze/2
g6(R) :- freeze(X, foo), get_attr(X, freeze, R).
% '$suspend'/3
g7(R) :- '$suspend'(X, m, true), get_attr(X, m, R).
% functor/3, compound_name_arity/3, =../2, compound_name_arguments/3
g8(R) :- functor(T, foo, 3), R = T.
g9(R) :- compound_name_arity(T, foo, 2), R = T.
g10(R) :- T =.. [f, a, b], R = T.
g11(R) :- compound_name_arguments(T, f, [a, b]), R = T.
% '$length'/2: a list of fresh variables
g12(R) :- '$length'(L, 3), R = L.
% b_setval/2 and nb_setval/2
g13(R) :- b_setval(g1gc_v, 1), b_getval(g1gc_v, R).
g14(R) :- nb_setval(g1gc_w, f(_)), nb_getval(g1gc_w, R).
% the findall bag: '$collect_findall_bag'/2 and the copy of each answer
g15(R) :- findall(f(X), member(X, [1, 2]), R).
% the recorded database: recorded/2 copies the record to the global stack
g16(R) :- recorda(g1gc_key, foo(a, _)), recorded(g1gc_key, R).
% copy_term/2: copy_term_refs
g17(R) :- copy_term(f(X, _, X), R).
% dict_create/3: PL_get_dict_ex; the answer is the value, not the dict
g18(R) :- dict_create(D, t, [a-1]), get_dict(a, D, R).
% a continuation: shift/1 builds the environment (put_environment)
g19_p :- shift(ball), true.
g19(R) :- reset(g19_p, B, C), ( C == 0 -> K = done ; K = cont ), R = B-K.
% not a safe point (bind_attvar_const keeps flags 0): the wakeup of a frozen variable must record nothing of its own
g20(R) :- freeze(X, true), X = 1, R = X.
% the other callers of copyRecordToGlobal (one row per call site of the kernel's pl-rec.jl and pl-trie.jl):
% recorded/3 with a bound reference (the key is unified, not looked up)
g21(R) :- recorda(g1gc_k2, foo(a), Ref), recorded(K, T, Ref), R = K-T.
% instance/2 of a record reference
g22(R) :- recorda(g1gc_k3, bar(_), Ref), instance(Ref, T), R = T.
% PL_recorded: the value of a trie node is a record
g23(R) :- trie_new(Tr), trie_insert(Tr, g1gc_k4, f(a, _)), trie_lookup(Tr, g1gc_k4, R).
% G1-B: bind_attvar_const (pl-attvar.c:212) reached through functor/3 and compound_name_arity/3 on an attributed variable (frozen: the wakeup runs)
g24(R) :- freeze(X, true), functor(X, foo, 2), R = X.
g25(R) :- freeze(X, true), compound_name_arity(X, bar, 1), R = X.
% G1-B: setarg/3 (pl-prims.c:2854): a backtrackable assignment to a bound argument, undone, then kept
g26(R) :- T = f(a, b), ( setarg(1, T, x), fail ; true ), setarg(2, T, y), R = T.
% G1-B: the dict predicates' retry loops (pl-dict.c:1697 put_dict/3, :1877 select_dict/3, :1836 del_dict/4, :1629 dict_same_keys/2's unify_dict_copy)
g27(R) :- put_dict(_{a:1}, t{b:2}, D), dict_pairs(D, T, P), R = T-P.
g28(R) :- select_dict(_{a:A}, t{a:1, b:2}, Rest), dict_pairs(Rest, T, P), R = A-T-P.
g29(R) :- del_dict(a, t{a:1, b:2}, V, D), dict_pairs(D, T, P), R = V-T-P.
g30(R) :- dict_same_keys(t{a:1, b:2}, D), dict_pairs(D, T, P), R = T-P.
% msort/2: the room for the sorted list (pl-list.c:483)
g31(R) :- msort([c, a, b, a], R).
% prolog:break_hook/7 (pl-wam.c:1431 callBreakHook): a break-point on the I_ENTER of g32p/1, the hook answers `continue`
:- multifile prolog:break_hook/7.
:- dynamic g32p/1.
prolog:break_hook(_, _, _, _, _, _, continue).
g32q(f(a)).
g32p(X) :- g32q(X).
g32(R) :- clause(g32p(_), _, C), '$break_at'(C, 0, true), g32p(R), '$break_at'(C, 0, false).
% functor/4 and '$filled_array'/4 (pl-prims.c:2576, :2618): the new compound's room
g33(R) :- functor(T, foo, 2, compound), R = T.
g34(R) :- '$filled_array'(T, foo, 2, f(a)), R = T.
% the parser's builders (pl-read.c): a compound, a list, a dict; an attributed variable and a labelled one, read under the flag var_tag(attvar)
g35(R) :- term_to_atom(R, 'f(X, g(Y, X))').
g36(R) :- term_to_atom(R, '[a, X, b|X]').
g37(R) :- term_to_atom(D, 't{b:X, a:X}'), dict_pairs(D, T, P), R = T-P.
g38r(Text, T) :- current_prolog_flag(var_tag, Old), set_prolog_flag(var_tag, attvar),
    call_cleanup(term_to_atom(T, Text), set_prolog_flag(var_tag, Old)).
g38(R) :- g38r('X{a:g(1), b:Y}', X), get_attr(X, a, A), get_attr(X, b, B), del_attrs(X), R = A-B.
g39(R) :- g38r('f(X{= : g(1)}, Y{= : Z}, X, Y)', R).
% S13DIVDICT1: a fast heap term put on the stacks, get_dict/5 and put_dict/4 (their retry loops)
g40(R) :- '$fast_record'(f(X, "s", X), H), '$fast_recorded'(H, R).
g41(R) :- get_dict(a, t{a:1, b:2}, V, D, 9), dict_pairs(D, T, P), R = V-T-P.
g42(R) :- put_dict(a, t{a:1, b:2}, f(_), D), dict_pairs(D, T, P), R = T-P.
% S13DIVSTR8: the list of a text (pl-codelist.h INIT_SEQ_STRING): codes, characters, with an unbound end, and unified with a partial list
g43(R) :- string_codes("ab", R).
g44(R) :- X = f(_), atom_chars(abc, [A, b|T]), R = X-A-T.
g45(R) :- X = f(Y, Y), with_output_to(codes(R0, T), write(ab)), R = X-R0-T.
g46(R) :- X = f(Y), freeze(Y, true), atom_codes(ab, [Z|_]), frozen(Y, _), del_attrs(Y), R = X-Z.
% S13TAB7: the delay lists of the answers (pl-tabling.c update_delay_list_any, unify_dependency), $tbl_set_delay_list/1, answer_update_delay_list
:- table u43/0, v43/0, p43/2.
u43 :- tnot(v43).
v43 :- tnot(u43).
p43(X, Y) :- p43(X, Z), e43(Z, Y).
p43(X, Y) :- e43(X, Y).
e43(1, 2).
e43(2, 3).
e43(3, 1).
g47(R) :- findall(Y, p43(1, Y), L0), sort(L0, L), u43, '$tbl_delay_list'(D), length(D, N), R = L-N.
g48(R) :- '$tbl_set_delay_list'([x, y]), '$tbl_delay_list'(R), '$tbl_set_delay_list'([]).
g49(R) :- ( u43 -> true ), '$tbl_set_delay_list'([]), current_table(u43, T), '$tbl_answer_update_dl'(T, S), '$tbl_delay_list'(D), length(D, N), R = S-N.
% S13TAB8: set_idg_current and put_supervisor_goal (S_INCR_DYNAMIC, S_TABLED with a compound argument)
:- table i50/1 as incremental.
:- dynamic([d50/1], [incremental(true)]).
d50(1).
i50(X) :- d50(X).
:- table t51/2.
t51(f(X), X).
t51(f(_), b).
g50(R) :- X = f(_), findall(Y, i50(Y), L1), assertz(d50(2)), findall(Y, i50(Y), L2), sort(L2, L), R = X-L1-L.
g51(R) :- X = f(_), forall(t51(f(a), _), true), findall(Y, t51(f(a), Y), L0), sort(L0, L), R = X-L.
% S13READ4: the reader's position terms
g52(R) :- read_term_from_atom('a+f(-b)', T, [subterm_positions(P)]), R = T-P.
g53(R) :- read_term_from_atom('t{a:1}', _, [subterm_positions(R)]).
% S13TGTA: '$btree_avl_put'/4 (11.1.0); a swipl without it answers through the Prolog definition
g54(R) :- a54(c, t(a,1,>,t,t(b,2,-,t,t)), 3, R).
a54(K, T0, V, T) :- catch('$btree_avl_put'(K, T0, V, T), error(existence_error(procedure, _), _), put_assoc(K, T0, V, T)).
% S13UPROWS2: '$undo'/1; the goal runs at the next call after the failure
g55(R) :- nb_setval(u55, none), ( undo(nb_setval(u55, ran(f(_)))), fail ; true ), nb_getval(u55, R).
% S13RULE1R: argument(N) of prolog_frame_attribute/3; the frame's argument is used after the call, so a collection keeps it
g56(R) :- a56(f(_), R).
a56(A, R) :- prolog_current_frame(F), prolog_frame_attribute(F, argument(1), R), A = f(_).
