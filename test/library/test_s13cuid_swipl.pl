% The rows of test_s13cuid_swipl.jl: library(uid) (packages/clib/uid.c, uid.pl). ONE program on both sides. No row
% changes the ids or groups of the process: the set predicates are called with the present value (which the kernel
% of the system accepts as no change) or with arguments that are refused before the system call. No row prints a
% value that depends on the machine.
:- use_module(library(uid)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

t(t01, L) :- r(( getuid(U), integer(U), U >= 0 ), ok, L).
t(t02, L) :- r(( geteuid(U), getuid(R), U =:= R ), ok, L).
t(t03, L) :- r(( getgid(G), getegid(E), integer(G), G =:= E ), ok, L).
t(t04, L) :- r(getuid(abc), x, L).
t(t05, L) :- r(( getgroups(Gs), is_list(Gs), maplist(integer, Gs) ), ok, L).
% user_info/2, user_data/3: user 0 is root
t(t06, L) :- r(( user_info(0, I), user_data(name, I, N), user_data(uid, I, U), user_data(gid, I, G) ), N-U-G, L).
t(t07, L) :- r(( user_info(root, I), user_data(uid, I, U) ), U, L).
t(t08, L) :- r(( user_info("root", I), user_data(home, I, H), atom(H) ), ok, L).
t(t09, L) :- r(( getuid(U), user_info(U, I), user_data(uid, I, U2), U2 =:= U ), ok, L).
t(t10, L) :- r(( user_info(root, user_info(N, P, U, G, C, D, S)), maplist(atom, [N, P, C, D, S]), U-G == 0-0 ), ok, L).
t(t11, L) :- r(user_info(lk_no_such_user_s13, _), x, L).
t(t12, L) :- r(user_info(f(x), _), x, L).
t(t13, L) :- r(user_info(_, _), x, L).
t(t14, L) :- r(user_info(root, no), x, L).
% group_info/2, group_data/3: group 0 is root
t(t15, L) :- r(( group_info(0, I), group_data(name, I, N), group_data(gid, I, G) ), N-G, L).
t(t16, L) :- r(( group_info(root, I), group_data(gid, I, G), group_data(members, I, M), is_list(M) ), G, L).
t(t17, L) :- r(group_info(lk_no_such_group_s13, _), x, L).
t(t18, L) :- r(group_info(f(x), _), x, L).
t(t19, L) :- r(group_info(_, _), x, L).
% set*id: the present value, and the argument errors
t(t20, L) :- r(( getuid(U), setuid(U), getuid(U) ), ok, L).
t(t21, L) :- r(( getgid(G), setgid(G), getgid(G) ), ok, L).
t(t22, L) :- r(( geteuid(U), seteuid(U), geteuid(U) ), ok, L).
t(t23, L) :- r(( getegid(G), setegid(G), getegid(G) ), ok, L).
t(t24, L) :- r(setuid(abc), x, L).
t(t25, L) :- r(setgid(_), x, L).
t(t26, L) :- r(seteuid(4294967296), x, L).
t(t27, L) :- r(setegid(1.5), x, L).
t(t28, L) :- r(( getuid(U), ( U =:= 0 -> true ; catch(setuid(0), error(permission_error(A, B, _), _), true), A-B == setuid-uid ) ), ok, L).
% initgroups/2, setgroups/1: only arguments refused before the system call
t(t29, L) :- r(initgroups(root, abc), x, L).
t(t30, L) :- r(initgroups(_, 0), x, L).
t(t31, L) :- r(setgroups(abc), x, L).
t(t32, L) :- r(setgroups([0|_]), x, L).
t(t33, L) :- r(setgroups([abc]), x, L).
