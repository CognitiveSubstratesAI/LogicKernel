% The rows of test_filesex_swipl.jl: library(filesex)'s foreign predicates (packages/clib/files.c). ONE program on both
% sides; the rows run in order, in a fresh directory, and name only relative files and fixed absolute paths, so their
% lines do not depend on where they run. The rows t17 and t24 need a user who does not own / and /etc/passwd.
:- use_module(library(filesex)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

mk(F) :- open(F, write, S), close(S).
times(F, A, M) :- set_time_file(F, [access(A), modified(M)|_], []).
two(G1, G2, A-B) :- r(G1, y, A), r(G2, y, B).

% set_time_file/3
t(t01, L) :- mk(fa), r(( set_time_file(fa, T, []), T = [access(A), modified(M), changed(C)],
                         float(A), float(M), float(C) ), ok, L).
t(t02, L) :- r(( set_time_file(fa, _, [modified(1000000000), access(1000000001)]), times(fa, A, M) ), A-M, L).
% (long)f truncates; the modification time not named stays as stat gave it
t(t03, L) :- r(( set_time_file(fa, _, [access(1000000000.7)]), times(fa, A, M) ), A-M, L).
t(t04, L) :- r(( set_time_file(fa, _, [modified(1000000002.2)]), times(fa, A, M) ), A-M, L).
t(t05, L) :- r(( set_time_file(fa, _, [modified(now)]), times(fa, A, M), M > 1.7e9 ), A, L).
t(t06, L) :- r(set_time_file(fa, _, [modified(foo)]), y, L).
t(t07, L) :- r(set_time_file(fa, _, [modified(_)]), y, L).
t(t08, L) :- r(set_time_file(fa, _, [access(f(x))]), y, L).
t(t09, L) :- r(set_time_file(_, _, []), y, L).
t(t10, L) :- r(set_time_file('/nonexistent/x', _, []), y, L).
% new times that are no list, an open tail and an unknown option change nothing
t(t11, L) :- r(( set_time_file(fa, _, [access(1000000003), modified(1000000004)]),
                 set_time_file(fa, _, foo), set_time_file(fa, _, [bar]), set_time_file(fa, _, [bar|_]),
                 times(fa, A, M) ), A-M, L).
% an old-times list that cannot take the options: the results of the unifications are ignored
t(t12, L) :- r(set_time_file(fa, [foo], []), y, L).
t(t13, L) :- r(( set_time_file(fa, [access(1)|T], []), nonvar(T), T = [modified(M), changed(C)|E],
                 float(M), float(C) ), E, L).
t(t14, L) :- r(( set_time_file(fa, [modified(M)|T], []), M =:= 1000000004, nonvar(T),
                 T = [access(A), changed(_)] ), A, L).
% an option already in the list takes the time: unification, not a second element
t(t15, L) :- r(( set_time_file(fa, [access(A), modified(M), changed(_)], []) ), A-M, L).
t(t16, L) :- r(( set_time_file(fa, Old, [modified(1000000005)]), Old = [_, modified(M0), _], times(fa, _, M) ),
               M0-M, L).
t(t17, L) :- r(set_time_file('/', _, [modified(1)]), y, L).

% file_mode_/2 and chmod_/2
t(t18, L) :- mk(fm), r(( files_ex:chmod_(fm, 0o600), files_ex:file_mode_(fm, M) ), M, L).
t(t19, L) :- make_directory(dm), r(( files_ex:chmod_(dm, 0o750), files_ex:file_mode_(dm, M) ), M, L).
t(t20, L) :- r(files_ex:file_mode_('/nonexistent/x', M), M, L).
t(t21, L) :- r(files_ex:file_mode_(_, M), M, L).
t(t22, L) :- two(files_ex:file_mode_(fm, foo), files_ex:file_mode_(fm, 3), P),
             r(true, P, L).
t(t23, L) :- two(files_ex:chmod_(_, 0o600), files_ex:chmod_(fm, _), P), r(true, P, L).
t(t24, L) :- r(files_ex:chmod_('/etc/passwd', 0o600), y, L).
t(t25, L) :- two(files_ex:chmod_(fm, foo), files_ex:chmod_(fm, 1.5), P), r(true, P, L).
t(t26, L) :- r(files_ex:chmod_('/nonexistent/x', 0o600), y, L).
t(t27, L) :- r(files_ex:chmod_(fm, 99999999999), y, L).

% link_file/3
t(t28, L) :- mk(la), r(( link_file(la, lh, hard), same_file(la, lh) ), y, L).
t(t29, L) :- r(link_file(la, lh, hard), y, L).
t(t30, L) :- mk(lb), r(link_file(la, lb, symbolic), y, L).
t(t31, L) :- r(( link_file(la, ls, symbolic), read_link(ls, V, _) ), V, L).
t(t32, L) :- r(( link_file(nothere, ld, symbolic), read_link(ld, V, _) ), V, L).
t(t33, L) :- r(link_file(nothere, ln, hard), y, L).
t(t34, L) :- two(link_file(la, '/nonexistent/dir/x', hard), link_file(la, '/nonexistent/dir/x', symbolic), P),
             r(true, P, L).
t(t35, L) :- r(link_file(la, lz, foo), y, L).
t(t36, L) :- two(link_file(la, lz, "hard"), link_file(la, lz, 1), P), r(true, P, L).
t(t37, L) :- two(link_file(la, lz, foo(x)), link_file(la, lz, _), P), r(true, P, L).
t(t38, L) :- two(link_file(_, lz, hard), link_file(la, _, hard), P), r(true, P, L).
t(t39, L) :- two(link_file(f(x), lz, hard), link_file(la, f(x), symbolic), P), r(true, P, L).
t(t40, L) :- r(\+ exists_file(lz), y, L).

% the four are foreign predicates of the module files_ex, and '$activate_static_extension' raises on an unknown name
t(t41, L) :- r(( predicate_property(files_ex:set_time_file(_,_,_), foreign),
                 predicate_property(files_ex:link_file(_,_,_), foreign),
                 predicate_property(files_ex:file_mode_(_,_), foreign),
                 predicate_property(files_ex:chmod_(_,_), foreign) ), y, L).

% EACCES: no search permission on the directory
t(t42, L) :- make_directory(dn), files_ex:chmod_(dn, 0), r(files_ex:file_mode_('dn/x', M), M, L),
             files_ex:chmod_(dn, 0o700).
