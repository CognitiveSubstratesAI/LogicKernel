% ORIGINAL: the foreign library chr_support (S13CHR). No file of CHR loads it, and swipl installs no such library:
% each clause follows from chr_support.c and the Prolog definition in its comment. The test file binds it.

% swipl 10.1.20 has no object chr_support: the directive prints the error and succeeds, the load raises
% shared_object(open,Message) in the context of open_shared_object/3.
t_no_such_library :-
    catch('$syspreds':use_foreign_library_noi(user:foreign(chr_support)), error(E, context(C, _)), true),
    E == shared_object(open, 'chr_support: cannot open shared object file: No such file or directory'),
    C == system:open_shared_object/3.
t_directive_succeeds :- use_foreign_library(foreign(chr_support)).


t_member :- memberchk_eq(b, [a,b,c]).
t_member_var :- X = f(_), memberchk_eq(X, [a,X]).
t_member_identical_only :- \+ memberchk_eq(f(_), [f(_)]).
t_member_absent :- \+ memberchk_eq(d, [a,b,c]).
t_member_partial :- memberchk_eq(a, [a|_]), \+ memberchk_eq(b, [a|_]).
t_lookup_pair :- lookup_ht1(ht(2,0,t(_, k-v)), 3, k, V), V == v.
t_lookup_pair_other_key :- \+ lookup_ht1(ht(2,0,t(_, k-v)), 3, j, _).
t_lookup_list :- lookup_ht1(ht(1,0,t([a-1,b-2])), 5, b, V), V == 2.
t_lookup_list_absent :- \+ lookup_ht1(ht(1,0,t([a-1])), 5, b, _).
t_lookup_empty_bucket :- \+ lookup_ht1(ht(2,0,t(_, _)), 2, k, _).
t_lookup_values_clash :- \+ lookup_ht1(ht(1,0,t(k-v)), 0, k, w).
% the pinned difference: chr_support.c gives no value for a capacity of 0 or an unbound one
t_lookup_no_capacity :- \+ lookup_ht1(ht(0,0,t(k-v)), 0, k, _), \+ lookup_ht1(ht(_,0,t(k-v)), 0, k, _).
t_lookup_no_hash :- \+ lookup_ht1(ht(1,0,t(k-v)), _, k, _).
