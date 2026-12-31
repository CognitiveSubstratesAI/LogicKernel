% S13GOOD5 rows 25: edit, make, prolog_pack with a local folder, git on a repository that the rows make.
:- s13g2_use(edit).
:- s13g2_use(make).
:- s13g2_use(prolog_pack).
:- s13g2_use(git).
:- s13g2_use(lists).
:- s13g2_use(apply).
:- s13g2_use(readutil).
:- s13g2_use(process).
:- discontiguous row/1, row/2.
:- dynamic loc/1.

wr(F, S) :- setup_call_cleanup(open(F, write, O, [encoding(utf8)]), format(O, "~s", [S]), close(O)).
dir(D) :- exists_directory(D) -> true ; make_directory(D).

% the editor hook, only while edited/2 runs
:- multifile prolog_edit:edit_source/1.
prolog_edit:edit_source(Loc) :- nb_current(s13edit, on), assertz(user:loc(Loc)).

% edit: the location that the editor hook would get, without its folder
emk :- wr('e.pl', ":- module(e, [ep/1]).\nep(a).\nep(b).\neq.\n"), user:consult('e.pl').
edited(Spec, L) :- retractall(loc(_)),
    setup_call_cleanup(nb_setval(s13edit, on), prolog_edit:edit(Spec), nb_setval(s13edit, off)), findall(X, (loc(D), lshort(D, X)), L).
lshort(D, K) :- dict_pairs(D, _, P0), maplist(fshort, P0, K).
fshort(file-F, file-B) :- !, file_base_name(F, B).
fshort(K-V, K-V).

% make: a loaded file is changed and reloaded
mmk :- wr('m.pl', "mval(1).\n"), user:consult('m.pl').
remake(V) :- mmk, set_time_file('m.pl', _, [modified(0)]), wr('m.pl', "mval(2).\n"), make_reload_file_abs, findall(X, user:mval(X), V).
make_reload_file_abs :- absolute_file_name('m.pl', F), make:make_reload_file(F).

% prolog_pack on a folder of its own
pmk :- dir(src13), dir('src13/prolog'), wr('src13/pack.pl', "name(s13pk).\nversion('1.2.3').\ntitle('A pack of the rows').\nauthor('A', 'a@example.org').\n"),
    wr('src13/prolog/s13pk.pl', ":- module(s13pk, [s13val/1]).\ns13val(7).\n"), dir(packs13).
pinstall(Opts) :- pmk, absolute_file_name(src13, S0, [file_type(directory)]), uri_file_name(S, S0), absolute_file_name(packs13, P, [file_type(directory)]),
    prolog_pack:pack_install(S, [interactive(false), package_directory(P), silent(true), test(false), git(false), link(false)|Opts]).
pinfo(N, V) :- findall(P, (prolog_pack:pack_property(N, P0), p(P0, P)), V0), msort(V0, V).
p(P0, P) :- functor(P0, F, _), ( F == directory -> P = directory ; P = P0 ).

noage(git_log(H, A, _, C, _, T, S, R), git_log(H, A, C, T, S, R)).

% git on a repository of fixed dates and author
gmk :- ( exists_directory(repo) -> true ; make_directory(repo), gsetup ).
gsetup :-
    setenv('GIT_CONFIG_GLOBAL', '/dev/null'), setenv('GIT_CONFIG_NOSYSTEM', '1'),
    setenv('GIT_AUTHOR_DATE', '2020-01-02T03:04:05+00:00'), setenv('GIT_COMMITTER_DATE', '2020-01-02T03:04:05+00:00'),
    setenv('GIT_AUTHOR_NAME', 'A U Thor'), setenv('GIT_AUTHOR_EMAIL', 'a@example.org'),
    setenv('GIT_COMMITTER_NAME', 'C O Mitter'), setenv('GIT_COMMITTER_EMAIL', 'c@example.org'),
    g([init, '-q', '-b', main]), wr('repo/f.txt', "one\n"), g([add, 'f.txt']), g([commit, '-q', '-m', 'first']),
    g([tag, v1]), wr('repo/f.txt', "two\n"), g([commit, '-q', '-a', '-m', 'second subject']), g([branch, other]).
g(Args) :- git(Args, [directory(repo), output(_), error(_)]).

row((emk, edited(e:ep/1, L)), L).
row((emk, edited(eq/0, L)), L).
row((emk, edited(file('e.pl'), L)), L).
row((emk, edited(e, L)), L).
row((emk, edited(nothing_of_that_name, L)), L).
row((remake(V)), V).
row((mmk, make:make_reload_file('no_such_file')), ok).
row((pinstall([]), pinfo(s13pk, V)), V).
row((pinstall([]), prolog_pack:pack_property(s13pk, title(T))), T).
row((pinstall([]), use_module(library(s13pk)), s13val(X)), X).
row((pinstall([]), prolog_pack:pack_remove(s13pk, [interactive(false)]), \+ prolog_pack:pack_property(s13pk, _)), ok).
row(prolog_pack:pack_property(no_such_pack, version(_)), ok).

row((gmk, git_hash(H, [directory(repo)])), H).
row((gmk, git_describe(V, [directory(repo)])), V).
row((gmk, git_current_branch(B, [directory(repo)])), B).
row((gmk, git_default_branch(B, [directory(repo)])), B).
row((gmk, git_branches(B, [directory(repo)])), B).
row((gmk, git_tags(T, [directory(repo)])), T).
row((gmk, git_tags_on_branch(repo, main, T)), T).
row((gmk, git_ls_tree(C, [directory(repo), commit('HEAD')])), C).
row((gmk, git_shortlog(repo, L, []), maplist(noage, L, L1)), L1).
row((gmk, git_show(repo, 'HEAD', C, [diff(stat)])), C).
row((gmk, git_log_data(subject, git_log(h, a, d, s, r), V)), V).
row((gmk, git_open_file(repo, 'f.txt', main, S), read_string(S, _, T), close(S)), T).
row((gmk, git_remote_url(origin, U, [directory(repo)])), U).
row((gmk, (is_git_directory(repo) -> R = yes ; R = no)), R).
row((gmk, is_git_directory('repo/.git')), ok).
row(is_git_hash('0123456789012345678901234567890123456789'), ok).
row(is_git_hash(abc), ok).
row((gmk, git_process_output(['rev-list', '--count', 'HEAD'], [S]>>read_term(S, N, []), [directory(repo)])), N).
row((gmk, git_ls_remote(repo, R, [heads(true)]), length(R, N)), N).
row((gmk, git_remote_branches(repo, B)), B).
