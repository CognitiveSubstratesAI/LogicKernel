/*  Threads that work at the same time on what the foreign libraries of packages/ share: tables of handles, pools, one socket table.

    ORIGINAL: LK-ONLY (S13STRESS), run by test_s13stresspkg_swipl.jl; its head says which swipl gave which line of the .out file.
    The threads and their answers: test/thread/s13stress_threads.pl.
*/

:- include('../thread/s13stress_threads').

row(yaml,      r_yaml).
row(alarm,     r_alarm).
row(limit,     r_limit).
row(memfile,   r_memfile).
row(hash,      r_hash).
row(uuid,      r_uuid).
row(socket,    r_socket).
row(sgml,      r_sgml).
row(zlib,      r_zlib).
row(rdf_add,   r_rdf_add).
row(rdf_same,  r_rdf_same).
row(rdf_trans, r_rdf_trans).
row(turtle,    r_turtle).
row(table,     r_table).
row(pcre,      r_pcre).

need(Libs) :- forall(member(L, Libs), use_module(library(L))).

% a row whose threads only answer how many of their steps went wrong
wrong(Steps, Goal, [wrong(Rs)]) :- steps(Steps, K), hammer(wrong_(K, Goal), Rs).
wrong_(K, Goal, I, N) :- misses(1, K, call(Goal, I), N).

%       yaml, clib

r_yaml(A) :- need([yaml]), wrong(40, yaml_one, A).

yaml_one(I, J) :-
    X = _{thread:I, step:J, list:[I, J, "text"]},
    with_output_to(string(S), yaml_write(current_output, X)),
    yaml_read(string(S), Y),
    get_dict(thread, Y, I1), I1 == I,
    get_dict(step, Y, J1), J1 == J,
    get_dict(list, Y, L), L == [I, J, "text"].

% alarms that do not go off: each thread finds its own in the one schedule
r_alarm([wrong(Rs), left(L)]) :-
    need([time]),
    steps(100, K),
    beside(garbage_collect_atoms, 5, wrong_(K, alarm_one), Rs),
    count(Id, current_alarm(_, s13_never(_, _), Id, _), L).

alarm_one(I, J) :-
    T is 1000+J,
    alarm(T, s13_never(I, J), Id, [remove(false)]),
    findall(X, current_alarm(_, user:s13_never(I, _), X, scheduled), Xs), Xs == [Id],
    remove_alarm(Id),
    \+ current_alarm(_, user:s13_never(I, _), _, _).

s13_never(_, _).

% limits that are met beside limits that are not
r_limit(A) :- need([time]), wrong(6, limit_one, A).

limit_one(_, _) :-
    call_with_time_limit(60, true),
    catch(( call_with_time_limit(0.01, thread_get_message(s13_never)), fail ), E, true),
    E == time_limit_exceeded,
    call_with_time_limit(60, true).

r_memfile(A) :- need([memfile]), wrong(100, memfile_one, A).

memfile_one(I, J) :-
    new_memory_file(M),
    open_memory_file(M, write, Out), format(Out, '~w-~w', [I, J]), close(Out),
    memory_file_to_atom(M, A),
    atomic_list_concat([I, J], -, B), A == B,
    free_memory_file(M).

r_hash(A) :- need([sha, md5]), wrong(100, hash_one, A).

hash_one(_, J) :-
    sha_hash(abc, H, []), hash_atom(H, A), A == a9993e364706816aba3e25717850c26c9cd0d89d,
    md5_hash(abc, M, []), M == '900150983cd24fb0d6963f7d28e17f72',
    atom_concat(text, J, T), sha_hash(T, H1, []), sha_hash(T, H2, []), H1 == H2.

r_uuid([twice(T)]) :-
    need([uuid]),
    steps(100, K),
    hammer(uuid_(K), Rs),
    append(Rs, All), length(All, N), sort(All, Set), length(Set, N1), T is N-N1.

uuid_(K, _, L) :- findall(U, ( between(1, K, _), uuid(U) ), L).

% sockets come and go in the one table of the sockets
r_socket(A) :- need([socket]), wrong(80, socket_one, A).

socket_one(_, _) :-
    tcp_socket(S),
    tcp_setopt(S, reuseaddr),
    tcp_bind(S, localhost:Port), integer(Port), Port > 0,
    tcp_listen(S, 1),
    tcp_close_socket(S).

%       sgml, zlib

r_sgml(A) :- need([sgml]), wrong(25, sgml_one, A).

sgml_one(I, J) :-
    format(string(S), '<a x="~w"><b>~w</b><c/></a>', [I, J]),
    load_structure(string(S), T, [dialect(xml)]),
    atom_number(I1, I), atom_number(J1, J),
    T == [element(a, [x=I1], [element(b, [], [J1]), element(c, [], [])])].

r_zlib(A) :- need([zlib, memfile]), wrong(25, zlib_one, A).

zlib_one(I, J) :-
    new_memory_file(M),
    open_memory_file(M, write, O, [encoding(octet)]), zopen(O, Z, [format(gzip)]),
    format(Z, '~w ~w ~`xt~200|', [I, J]), close(Z),
    open_memory_file(M, read, In, [encoding(octet)]), zopen(In, U, []),
    read_string(U, _, S), close(U),
    free_memory_file(M),
    format(string(W), '~w ~w ~`xt~200|', [I, J]), S == W.

%       semweb

rdf_name(I, J, S) :- atomic_list_concat(['http://s13/', I, /, J], S).

% each thread adds triples of its own to the one database, and removes half of them again
r_rdf_add([wrong(Rs), left(L)]) :-
    need([semweb/rdf_db]),
    steps(60, K0), K is K0*2,
    hammer(rdf_add(K), Rs),
    s13_workers(N),
    count(S, rdf(S, 'http://s13/p', _), L0), L is L0-N*K0,
    rdf_retractall(_, 'http://s13/p', _).

rdf_add(K, I, N) :- misses(1, K, rdf_add_one(I), N).

rdf_add_one(I, J) :-
    rdf_name(I, J, S),
    rdf_assert(S, 'http://s13/p', literal(J)),
    findall(O, rdf(S, 'http://s13/p', O), Os), Os == [literal(J)],
    (   J mod 2 =:= 0
    ->  true
    ;   rdf_retractall(S, 'http://s13/p', _),
        \+ rdf(S, 'http://s13/p', _)
    ).

% the threads add the same triples, with the same new literals and resources: each is there once
r_rdf_same([seen(Rs), left(L)]) :-
    need([semweb/rdf_db]),
    steps(60, K),
    hammer(rdf_same(K), Rs),
    findall(S-O, rdf(S, 'http://s13/q', O), All), sort(All, Set), length(Set, L0), L is L0-K,
    rdf_retractall(_, 'http://s13/q', _).

rdf_same(K, _, N) :- misses(1, K, rdf_same_one, N).

rdf_same_one(J) :-
    rdf_name(all, J, S), atom_concat(value_, J, V),
    rdf_assert(S, 'http://s13/q', literal(V)),
    once(rdf(S, 'http://s13/q', literal(X))), X == V,
    once(rdf(Y, 'http://s13/q', literal(V))), Y == S.

% transactions, half of them given up, and snapshots
r_rdf_trans([wrong(Rs), left(L)]) :-
    need([semweb/rdf_db]),
    steps(20, K0), K is K0*2,
    hammer(rdf_trans(K), Rs),
    s13_workers(N),
    count(S, rdf(S, 'http://s13/t', _), L0), L is L0-N*K0,
    rdf_retractall(_, 'http://s13/t', _).

rdf_trans(K, I, N) :- misses(1, K, rdf_trans_one(I), N).

rdf_trans_one(I, J) :-
    rdf_name(I, J, S),
    rdf_snapshot(Snap),
    catch(rdf_transaction(rdf_trans_do(S, J)), s13_stop, true),
    ( J mod 2 =:= 0 -> rdf(S, 'http://s13/t', _) ; \+ rdf(S, 'http://s13/t', _) ), !,
    rdf_transaction(\+ rdf(S, 'http://s13/t', _), s13, [snapshot(Snap)]),
    rdf_delete_snapshot(Snap).

rdf_trans_do(S, J) :-
    rdf_assert(S, 'http://s13/t', literal(J)),
    rdf(S, 'http://s13/t', literal(X)), !, X == J,
    ( J mod 2 =:= 0 -> true ; throw(s13_stop) ).

r_turtle(A) :- need([semweb/turtle]), wrong(20, turtle_one, A).

turtle_one(I, J) :-
    format(string(Text), '@prefix e: <http://s13/>.~ne:a~w e:p ~w, "~w".~n', [I, J, I]),
    setup_call_cleanup(open_string(Text, S), rdf_read_turtle(stream(S), Ts, [base_uri('http://s13/')]), close(S)),
    atom_concat('http://s13/a', I, Sub),
    findall(X, member(rdf(X, 'http://s13/p', _), Ts), Xs), Xs == [Sub, Sub].

%       table, pcre

% the threads open the same file of columns, each as a table of its own
r_table(A) :-
    need([table]),
    tmp_file_stream(text, File, Out),
    forall(between(1, 40, X), ( Y is X*X, format(Out, '~w\t~w~n', [X, Y]) )),
    close(Out),
    wrong(20, table_one(File), A),
    delete_file(File).

table_one(File, I, J) :-
    new_table(File, [key(integer, [sorted, unique]), square(integer)], [field_separator(0'\t)], T),
    X is (I*7+J) mod 40+1,
    in_table(T, [key(X), square(Y)], _), !, Y =:= X*X,
    findall(K, in_table(T, [key(K)], _), Ks), numlist(1, 40, Ks),
    free_table(T).

% new expressions in all threads, and one all threads use
r_pcre([wrong(Rs)]) :-
    need([pcre]),
    re_compile("([a-z]+)([0-9]+)", All, []),
    steps(60, K),
    beside(garbage_collect_atoms, 5, wrong_(K, pcre_one(All)), Rs).

pcre_one(All, I, J) :-
    format(string(P), 'x~wy~wz', [I, J]),
    re_compile(P, Re, [capture_type(atom)]),
    re_match(Re, P),
    \+ re_match(Re, "x0y0z"),
    format(string(S), 'abc~w', [J]),
    re_matchsub(All, S, D),
    get_dict(1, D, A), string(A), A == "abc".
