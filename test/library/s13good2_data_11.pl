% S13GOOD2 rows 11: thread, settings, increval, tables, gensym-free helpers of the home library.
:- s13g2_use(thread).
:- s13g2_use(settings).
:- s13g2_use(tables).
:- s13g2_use(increval).
:- s13g2_use(yall).
:- s13g2_use(apply).
:- discontiguous row/1, row/2.

:- table gp/1.
gp(1). gp(2).
:- dynamic gd/1 as incremental.
:- table gq/1 as incremental.
gq(X) :- gd(X).
:- setting(gs, integer, 3, "a number").

row(concurrent_maplist([X,Y]>>(Y is X+1), [1,2,3], L), L).
row(concurrent_maplist([X,Y,Z]>>(Z is X+Y), [1,2], [3,4], L), L).
row(concurrent_maplist([X]>>(X > 0), [1,2])).
row(concurrent_forall(between(1, 3, X), X > 0)).
row((findall(X-Y, concurrent_and(between(1, 3, X), Y is X*2), L0), msort(L0, L)), L).
row((findall(X-Y, concurrent_and(between(1, 3, X), Y is X*2, [threads(2)]), L0), msort(L0, L)), L).
row(call_in_thread(main, (A = 1)), A).
row(first_solution(V, [V = a, fail], [on_fail(continue)]), V).

row(current_setting(M:gs), M:gs).
row(setting(gs, V), V).
row((set_setting(gs, 5), setting(gs, V), restore_setting(gs), setting(gs, W)), V-W).
row((setting_property(gs, P)), P).
row(convert_setting_text(integer, '12', V), V).
row(convert_setting_text(atom, 'abc', V), V).
row(convert_setting_text(list(integer), '[1,2]', V), V).
row(list_settings(user)).
row((set_setting(gs, 9), save_settings('s.db'), restore_setting(gs), load_settings('s.db'), setting(gs, V), restore_setting(gs)), V).

row((findall(X, gp(X), L0), msort(L0, L), abolish_table_call(gp(_))), L).
row((findall(X, gp(X), _), abolish_table_pred(gp/1)), x).
row((findall(X, gp(X), _), abolish_table_subgoals(gp(_), [])), x).
row((retractall(gd(_)), incr_assert(gd(1)), findall(X, gq(X), A), incr_assertz(gd(2)), findall(Y, gq(Y), B0), msort(B0, B), incr_retract(gd(1)), findall(Z, gq(Z), C)), A-B-C).
row((retractall(gd(_)), incr_asserta(gd(1)), incr_retractall(gd(_)), findall(Z, gq(Z), C)), C).
row((findall(X, gq(X), _), incr_invalidate_call(gq(_)), incr_table_update), x).
