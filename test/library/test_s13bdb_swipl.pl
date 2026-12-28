% The rows of test_s13bdb_swipl.jl: the foreign library bdb4pl (packages/bdb/bdb4pl.c) through library(bdb), over
% libdb 5.3. ONE program on both sides; the database files and environment homes are made in the working directory.
% A row's line: yes(T) | no | ex(Formal); a bdb(Code, Message, Object) formal is shown without the object, and a blob is
% not printed. Rows run in order in one process.
:- use_module(library(bdb)).
:- use_module(library(lists)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

norm(ex(error(F0, _)), ex(F)) :- !, formal(F0, F).
norm(R, R).

formal(F0, F) :- F0 = bdb(C, M, _), !, F = bdb(C, M).
formal(F0, F) :- F0 =.. [N, A, O], blob(O, _), \+ atom(O), !, F =.. [N, A, blob].
formal(F0, F) :- F0 = permission_error(A, B, O), \+ atomic(O), !, F = permission_error(A, B, O).
formal(F0, F) :- F0 = permission_error(A, B, O), blob(O, T), T \== text, T \== reserved_symbol, !,
    F = permission_error(A, B, T).
formal(F, F).

% run Goal with DB open on the file Name
with_db(Name, Opts, DB, Goal) :-
    setup_call_cleanup(
        bdb_open(Name, update, DB, Opts),
        Goal,
        bdb_close(DB)).

% open, put, get, getall, enum, del
t(t01, L) :- r(with_db(f01, [], D, (bdb_put(D, k, v), bdb_get(D, k, V))), V, L).
t(t02, L) :- r(with_db(f02, [], D, bdb_get(D, nokey, V)), V, L).
t(t03, L) :- r(with_db(f03, [], D, (bdb_put(D, k, v1), bdb_put(D, k, v2), bdb_getall(D, k, Vs))), Vs, L).
t(t04, L) :- r(with_db(f04, [], D, (bdb_put(D, k, v1), bdb_del(D, k, v1), bdb_getall(D, k, Vs))), Vs, L).
t(t05, L) :- r(with_db(f05, [], D, (bdb_put(D, k, v1), bdb_del(D, k, other))), x, L).
t(t06, L) :- r(with_db(f06, [], D, (bdb_put(D, a, 1), bdb_put(D, b, 2), findall(K-V, bdb_enum(D, K, V), P0),
                                     msort(P0, P))), P, L).
t(t07, L) :- r(with_db(f07, [], D, (bdb_put(D, a, 1), bdb_del(D, a, _), \+ bdb_get(D, a, _))), x, L).
t(t08, L) :- r(with_db(f08, [], D, (bdb_put(D, f(X, Y, X), g(Y, "s", 1.5)), bdb_get(D, f(A, B, A), V))), A-B-V, L).
t(t09, L) :- r(with_db(f09, [], D, bdb_del(D, nokey, _)), x, L).
t(t10, L) :- r(with_db(f10, [], D, (bdb_put(D, a, 1), bdb_put(D, b, 1), bdb_delall(D, a, _),
                                     findall(K, bdb_enum(D, K, _), Ks))), Ks, L).

% duplicates
t(t11, L) :- r(with_db(f11, [duplicates(true)], D,
                       (bdb_put(D, k, a), bdb_put(D, k, b), bdb_put(D, k, c), bdb_getall(D, k, Vs))), Vs, L).
t(t12, L) :- r(with_db(f12, [duplicates(true)], D,
                       (bdb_put(D, k, a), bdb_put(D, k, b), findall(V, bdb_get(D, k, V), Vs))), Vs, L).
t(t13, L) :- r(with_db(f13, [duplicates(true)], D,
                       (bdb_put(D, k, a), bdb_put(D, k, b), bdb_put(D, k, c), bdb_del(D, k, b),
                        bdb_getall(D, k, Vs))), Vs, L).
t(t14, L) :- r(with_db(f14, [duplicates(true)], D,
                       (bdb_put(D, k, a), bdb_put(D, k, b), bdb_put(D, j, c), bdb_delall(D, k, _),
                        findall(K-V, bdb_enum(D, K, V), P))), P, L).
t(t15, L) :- r(with_db(f15, [duplicates(true)], D,
                       (bdb_put(D, k, p(1)), bdb_put(D, k, p(2)), bdb_put(D, k, q),
                        bdb_delall(D, k, p(_)), bdb_getall(D, k, Vs))), Vs, L).

% the data types
t(t16, L) :- r(with_db(f16, [key(atom), value(atom)], D, (bdb_put(D, 'a b', 'C d'), bdb_get(D, 'a b', V))), V, L).
t(t17, L) :- r(with_db(f17, [key(atom), value(atom)], D, bdb_put(D, f(x), y)), x, L).
t(t18, L) :- r(with_db(f18, [key(c_string), value(c_string)], D, (bdb_put(D, abc, "def"), bdb_get(D, "abc", V))),
               V, L).
t(t19, L) :- r(with_db(f19, [key(c_long), value(c_long)], D, (bdb_put(D, 5, -7), bdb_get(D, 5, V))), V, L).
t(t20, L) :- r(with_db(f20, [key(c_long)], D, bdb_put(D, a, b)), x, L).
t(t21, L) :- r(with_db(f21, [value(c_long)], D, bdb_put(D, a, 1.5)), x, L).
t(t22, L) :- r(with_db(f22, [key(c_blob), value(c_blob)], D, (bdb_put(D, "a\x0\b", "c"), bdb_get(D, "a\x0\b", V))),
               V, L).
t(t23, L) :- r(with_db(f23, [], D, bdb_put(D, _, v)), x, L).
t(t24, L) :- r(with_db(f24, [key(atom)], D, (bdb_put(D, k, "str"), bdb_get(D, k, V))), V, L).

% open: files, modes and options
t(t25, L) :- r((with_db(f25, [], D, bdb_put(D, k, 1)),
                bdb_open(f25, read, D2, []), bdb_get(D2, k, V), bdb_close(D2)), V, L).
t(t26, L) :- r(bdb_open(no_such_file, read, _, []), x, L).
t(t27, L) :- r(bdb_open(f27, sideways, _, []), x, L).
t(t28, L) :- r(bdb_open(f28, update, _, [nonsense(true)]), x, L).
t(t29, L) :- r(bdb_open(f29, update, _, [key(int)]), x, L).
t(t30, L) :- r(bdb_open(f30, update, _, [type(queue)]), x, L).
t(t31, L) :- r(bdb_open(f31, update, _, [duplicates(yes_please)]), x, L).
t(t32, L) :- r(bdb_open(f32, update, _, [foo]), x, L).
t(t33, L) :- r(with_db(f33, [type(hash)], D, (bdb_put(D, k, v), bdb_get(D, k, V))), V, L).
t(t34, L) :- r((with_db(f34, [database(one)], D, bdb_put(D, k, 1)),
                with_db(f34, [database(two)], E, \+ bdb_get(E, k, _))), x, L).

% closed handles and blobs
t(t35, L) :- r((bdb_open(f35, update, D, []), bdb_close(D), bdb_put(D, a, b)), x, L).
t(t36, L) :- r((bdb_open(f36, update, D, []), bdb_close(D), bdb_close(D)), x, L).
t(t37, L) :- r(bdb_put(not_a_db, a, b), x, L).
t(t38, L) :- r((bdb_open(f38, update, D, []), findall(x, bdb_current(D), Xs), length(Xs, N), bdb_close(D),
                \+ bdb_current(D)), N, L).

% properties of the version
t(t39, L) :- r((bdb_version(V), integer(V), V >= 50000), x, L).

% environments: bdb_init/2 with a home, its properties, transactions
home(H) :- ( exists_directory(H) -> true ; make_directory(H) ).

env(H, Opts, E) :- home(H), bdb_init(E, [home(H), create(true)|Opts]).

t(t40, L) :- r((env(e40, [], E), bdb_environment_property(E, home(H0)), file_base_name(H0, H),
                bdb_close_environment(E)), H, L).
t(t41, L) :- r((env(e41, [init_txn(true)], E),
                bdb_environment_property(E, init_txn(T)), bdb_environment_property(E, init_log(G)),
                bdb_environment_property(E, init_lock(K)), bdb_close_environment(E)), T-G-K, L).
t(t42, L) :- r((env(e42, [], E), bdb_environment_property(E, nosuch(_))), x, L).
t(t43, L) :- r((env(e43, [], E), bdb_open(f43, update, D, [environment(E)]), bdb_put(D, k, v), bdb_get(D, k, V),
                bdb_close(D), bdb_close_environment(E)), V, L).
t(t44, L) :- r((env(e44, [init_txn(true)], E),
                bdb_open(f44, update, D, [environment(E), auto_commit(true)]),
                bdb_transaction(E, bdb_put(D, k, v)), bdb_getall(D, k, Vs),
                bdb_close(D), bdb_close_environment(E)), Vs, L).
t(t45, L) :- r((env(e45, [init_txn(true)], E),
                bdb_open(f45, update, D, [environment(E), auto_commit(true)]),
                \+ bdb_transaction(E, (bdb_put(D, k, v), fail)), \+ bdb_get(D, k, _),
                bdb_close(D), bdb_close_environment(E)), x, L).
t(t46, L) :- r((env(e46, [init_txn(true)], E),
                bdb_open(f46, update, D, [environment(E), auto_commit(true)]),
                catch(bdb_transaction(E, (bdb_put(D, k, v), throw(oops))), oops, true),
                \+ bdb_get(D, k, _), bdb_close(D), bdb_close_environment(E)), x, L).
t(t47, L) :- r(bdb_init(_, [home(no_such_dir_s13bdb)]), x, L).
t(t48, L) :- r(bdb_init(_, [nonsense(true)]), x, L).
t(t49, L) :- r(bdb_init(_, [foo]), x, L).
t(t50, L) :- r(bdb_init(_, [home(a, b)]), x, L).
t(t51, L) :- r((env(e51, [], E), bdb_close_environment(E), bdb_close_environment(E)), x, L).
t(t52, L) :- r(bdb_close_environment(not_an_env), x, L).
t(t53, L) :- r(bdb_transaction(not_an_env, true), x, L).
t(t54, L) :- r((env(e54, [], E), bdb_current_environment(E)), x, L).
% the default environment (bdb_init/1): last, because it is initialised once in a process
t(t55, L) :- r((home(d), bdb_init([home(d), create(true)]), bdb_open(f55, update, D, []), bdb_put(D, k, v),
                bdb_get(D, k, V), bdb_close(D)), V, L).
t(t56, L) :- r(bdb_init([home(d), create(true)]), x, L).
t(t57, L) :- r((bdb_environment_property(default, home(H0)), file_base_name(H0, H)), H, L).
t(t58, L) :- r((bdb_open(f58, update, D, []), bdb_closeall, \+ bdb_current(D)), x, L).
% config/1 is validated and not applied; the blob of an environment exists as soon as it is made
t(t59, L) :- r((home(h08), bdb_init(E, [home(h08), create(true), config([set_data_dir(nowhere)])]),
                bdb_close_environment(E)), x, L).
t(t60, L) :- r(bdb_init(_, [config([bad])]), x, L).
t(t61, L) :- r((env(h10, [], E), bdb:bdb_is_open_env(E), bdb_close_environment(E)), x, L).

% d(Name, Line): the forced differences of packages/bdb/bdb4pl.jl (`# DIVERGES`). Not run by the oracle.
% Our exact answers are in test_s13bdb_swipl.jl.
:- discontiguous d/2.
% bdb_getall/3 without duplicates unifies the value as the database's value type (upstream has this from 10.1.21 on)
d(d01, L) :- r(with_db(g01, [value(atom)], D, (bdb_put(D, k, 'A b'), bdb_getall(D, k, Vs))), Vs, L).
d(d02, L) :- r(with_db(g02, [value(c_long)], D, (bdb_put(D, k, 42), bdb_getall(D, k, Vs))), Vs, L).
% a choice point of a database closed by now: cut, and redo
d(d03, L) :- r((bdb_open(g03, update, D, []), bdb_put(D, a, 1), bdb_put(D, b, 2),
                bdb_enum(D, _, _), bdb_close(D), !), x, L).
d(d04, L) :- r((bdb_open(g04, update, D, []), bdb_put(D, a, 1), bdb_put(D, b, 2),
                bdb_enum(D, _, _), bdb_close(D), fail), x, L).
d(d05, L) :- r((bdb_open(g05, update, D, [duplicates(true)]), bdb_put(D, k, 1), bdb_put(D, k, 2),
                bdb_get(D, k, _), bdb_close(D), fail), x, L).
% closing an environment closes its databases
d(d06, L) :- r((env(h06, [], E), bdb_open(g06, update, D, [environment(E)]), bdb_close_environment(E),
                bdb_put(D, a, 1)), x, L).
% bdb_init/1 without home/1
d(d07, L) :- r((bdb_init([create(true)]), \+ bdb_environment_property(default, home(_))), x, L).

% w(Name, Line): rows added with the mutant list of S13BDB2. Not run by the oracle (no swipl here has the package): the
% answers in test_s13bdb_swipl.jl are read from bdb4pl.c and libdb 5.3.
:- discontiguous w/2.
% a nested transaction that fails takes back its own changes only
w(w01, L) :- r((env(i01, [init_txn(true)], E),
                bdb_open(j01, update, D, [environment(E), auto_commit(true)]),
                bdb_transaction(E, (bdb_put(D, a, 1), \+ bdb_transaction(E, (bdb_put(D, b, 2), fail)))),
                findall(K-V, bdb_enum(D, K, V), P), bdb_close(D), bdb_close_environment(E)), P, L).
w(w02, L) :- r((env(i02, [init_txn(false)], E),
                catch(bdb_transaction(E, true), Err, (bdb_close_environment(E), throw(Err)))), x, L).
w(w03, L) :- r((home(i03), bdb_init(_, [home(i03), create(true), init_txn(maybe)])), x, L).
% the blobs: order (by the number of the handle; the C's is by address), text, state
w(w04, L) :- r((bdb_open(j04a, update, A, []), bdb_open(j04b, update, B, []), A @< B, \+ B @< A,
                bdb_close(A), bdb_close(B)), x, L).
w(w05, L) :- r(with_db(j05, [], D, (format(atom(X), '~w', [D]), sub_atom(X, 0, 6, _, P))), P, L).
w(w06, L) :- r((bdb_open(j06, update, D, []), bdb:bdb_is_open(D), bdb_close(D), \+ bdb:bdb_is_open(D)), x, L).
w(w07, L) :- r(bdb:bdb_is_open(foo), x, L).
w(w08, L) :- r(with_db(j08, [], D, (bdb_put(D, a, 1), bdb_put(D, b, 2), bdb:bdb_del(D, a),
                                     findall(K-V, bdb_enum(D, K, V), P))), P, L).
w(w09, L) :- r(with_db(j09, [], D, bdb:bdb_del(D, nokey)), x, L).
% a cursor stops at the next key, and goes on past a value that does not unify
w(w10, L) :- r(with_db(j10, [duplicates(true)], D,
                       (bdb_put(D, k, a), bdb_put(D, k, b), bdb_put(D, l, c), bdb_getall(D, k, Vs),
                        findall(V, bdb_get(D, k, V), Ws))), Vs-Ws, L).
w(w11, L) :- r(with_db(j11, [], D, (bdb_put(D, a, 1), bdb_put(D, b, 2), findall(K, bdb_enum(D, K, 2), Ks))), Ks, L).
w(w12, L) :- r(with_db(j12, [duplicates(true)], D, (bdb_put(D, k, a), bdb_put(D, k, b), bdb_get(D, k, b))), x, L).
w(w13, L) :- r(with_db(j13, [duplicates(true)], D, (bdb_put(D, k, a), bdb_getall(D, nokey, _))), x, L).
w(w14, L) :- r((env(i14a, [], A), env(i14b, [], B), A @< B, format(atom(X), '~w', [A]), sub_atom(X, 0, 10, _, P),
                bdb_close_environment(A), bdb_close_environment(B)), P, L).
w(w15, L) :- r(with_db(j15, [key(atom), value(atom)], D, (atom_codes(A, [233,8364]), bdb_put(D, A, A), bdb_get(D, A, V),
                                                           atom_codes(V, Cs))), Cs, L).
% three pairs: whatever order the hash gives, one enumeration has to go on past the second pair, whose value does not unify
w(w16, L) :- r(with_db(j16, [], D, (bdb_put(D, a, 1), bdb_put(D, b, 2), bdb_put(D, c, 3),
                                    findall(V-Ks, (member(V, [1,2,3]), findall(K, bdb_enum(D, K, V), Ks)), Ps))), Ps, L).
% the database in the error of a failed open has no DB, and its blob is not closed yet: existence_error(db, D)
w(w17, L) :- r((catch(bdb_open('no_directory/j17', read, _, []), error(E, _), true), arg(_, E, D), blob(D, bdb),
                catch(bdb_close(D), error(X, _), true), X = existence_error(N, D1), (D1 == D -> R = same ; R = other)), N-R, L).
% g(Name, Line): a second thread waits inside libdb for the page that a transaction of this thread holds. Answers of swipl
% 11.1.0 with bdb4pl.c 4e7a3a012df5 and libdb 5.3.28.
:- discontiguous g/2.
waiting_put(Dir, File, Action, S-V) :-
    env(Dir, [init_txn(true), init_lock(true), thread(true)], E),
    bdb_open(File, update, D, [environment(E)]),
    bdb_put(D, a, 1),
    thread_self(Me),
    ignore(bdb_transaction(E, ( bdb_put(D, a, 2),
                                thread_create(( thread_send_message(Me, going), bdb_put(D, a, 3) ), _,
                                              [alias(waiting_put)]),
                                thread_get_message(going),
                                sleep(0.5),
                                Action ))),
    thread_join(waiting_put, S),
    bdb_get(D, a, V),
    bdb_close(D),
    bdb_close_environment(E).
g(g01, L) :- r(waiting_put(m01, n01, true, P), P, L).
g(g02, L) :- r(waiting_put(m02, n02, fail, P), P, L).
% s(Name, Line): 10.1.21 (packages-bdb c4b1cf0, 840fcff); the installed swipl is 10.1.20 and does not give these answers.
% Values from bdb4pl.c and upstream's test_bdb.pl (invalid_term). A value is written as one type and read as another.
:- discontiguous s/2.
read_as(File, Type0, Value0, Type, Goal, DB) :-
    with_db(File, [value(Type0)], D, bdb_put(D, key, Value0)),
    setup_call_cleanup(bdb_open(File, read, DB, [value(Type)]), Goal, bdb_close(DB)).

s(s01, L) :- r(( atom_codes(J, [3,255,255,255,255,255,255,255,16,1,2,3]),
                 read_as(k01, atom, J, term, bdb_get(D, key, _), D) ), x, L).
s(s02, L) :- r(read_as(k02, atom, '', term, bdb_get(D, key, _), D), x, L).
s(s03, L) :- r(read_as(k03, atom, abc, c_long, bdb_get(D, key, _), D), x, L).
s(s04, L) :- r(read_as(k04, atom, abcdefghi, c_long, bdb_get(D, key, _), D), x, L).
s(s05, L) :- r(read_as(k05, atom, abc, c_string, bdb_get(D, key, _), D), x, L).
s(s06, L) :- r(read_as(k06, c_string, abc, atom, ( bdb_get(D, key, V), atom_length(V, N) ), D), N, L).
s(s07, L) :- r(read_as(k07, atom, abc, c_long, bdb_getall(D, key, _), D), x, L).
s(s08, L) :- r(read_as(k08, term, f(x), term, bdb_getall(D, key, Vs), D), Vs, L).
s(s09, L) :- r(license:licensed(Id, 'BerkeleyDB (libdb, used by library(bdb))'), Id, L).
s(s10, L) :- r(with_db(k10, [database('a\0\b')], _, true), x, L).
s(s11, L) :- r(bdb_init(_, [config([set_data_dir('a\0\b')])]), x, L).
