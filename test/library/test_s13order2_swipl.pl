% S13ORDER2: enumerations over a table of upstream's. Every key is a built-in atom, a functor with a built-in name or a small integer, so its
% word, and with it its bucket, is the same in every process. An atom that is not in src/ATOMS (op, '.') gets the next free number, which
% depends on the flags the build has: initPrologFlags runs before initBuildIns and initOperators (pl-setup.c setupProlog).
o_names([print, module, table, foreign, append, fail, dynamic, halt]).
o_text(L, A) :- findall(N, ( member(X, L), ( compound(X) -> functor(X, N, _) ; N = X ) ), Ns), format(atom(A), "~q", [Ns]).

o_flags(A) :-
    Ks = [7, print, 3, system, error(_, _), 100, table, module(_), 42, fail, 12],
    forall(member(K, Ks), set_flag(K, 1)),
    findall(K, ( current_flag(K), memberchk(K, Ks) ), L), o_text(L, A).
o_modules(A) :-
    o_names(Ms), forall(member(M, Ms), assertz(M:s13o2(1))),
    findall(M, ( current_module(M), memberchk(M, [system, user|Ms]) ), L), o_text(L, A).
o_local_ops(A) :-
    o_names(Ns), forall(member(N, Ns), op(700, xfx, print:N)),
    findall(N, '$local_op'(_, _, print:N), L), o_text(L, A).
o_ops(A) :- findall(N, ( current_op(_, _, N), N \== '.' ), L), o_text(L, A).
o_op_dot(A) :- findall(P-T, current_op(P, T, '.'), L), format(atom(A), "~q", [L]).
o_ops_prefix(A) :- findall(N, current_op(_, fx, N), L), o_text(L, A).
o_op_types(A) :- findall(T, current_op(_, T, -), L), o_text(L, A).
o_keys(A) :-
    Ks = [7, print, 3, system, error(_, _), 100, table, module(_), 42, fail, 12],
    forall(member(K, Ks), recordz(K, s13o2)),
    findall(K, ( current_key(K), memberchk(K, Ks) ), L), o_text(L, A).
o_recorded(A) :- findall(K, recorded(K, s13o2), L), o_text(L, A).
o_recorded_two(A) :- recordz(table, s13o3), recordz(7, s13o3), recordz(table, s13o3), findall(K, recorded(K, s13o3), L), o_text(L, A).
o_exports(A) :-
    forall(member(F, [error/2, module/1, error/1, (^)/2, (+)/2, (-)/2, (-)/1, (^)/2, (/)/2, (//)/2]), ( F = N/Ar, functor(H, N, Ar), assertz(s13o2_m:H), s13o2_m:export(F) )),
    module_property(s13o2_m, exports(L)), findall(P, ( member(N/Ar, L), atomic_list_concat([N, Ar], P) ), Ps), o_text(Ps, A).
o_formats(A) :-
    forall(member(C, [z, y, x, h, j, 'P', '3', !, k]), format_predicate(C, s13o2_f(_, _))),
    forall(member(C-P, [z-fz, y-fy, x-fx, h-fh, j-fj, 'P'-f_p, '3'-f3, !-fc, k-fk]), ( H =.. [P, _, _], assertz(H), format_predicate(C, H) )),
    findall(N, ( current_format_predicate(_, Q), strip_module(Q, _, H), functor(H, N, _) ), L), o_text(L, A).
s13o2_f(_, _).
o_cut(A) :- once(current_key(_)), once(current_flag(_)), once(current_format_predicate(_, _)), once(recorded(_, _)), A = cut.
% the names of system predicates, of the C ones and of those of the boot files, are held by the functor of their definition (pl-atom.c global_atom)
o_held(A) :-
    findall(L, ( member(P, [safe_f, same_f, abolish_mo, seei, set_fl]), '$atom_completions'(P, L) ), Ls),
    append(Ls, All), o_text(All, A).
