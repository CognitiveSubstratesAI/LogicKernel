/*  Threads that hammer one shared table each, and an answer that does not depend on their order.

    ORIGINAL: LK-ONLY (S13STRESS), run by test_s13stress_swipl.jl; test_s13stress_swipl.out is swipl 11.1.0's output.
    By hand:  swipl -q -f none -F none -g s13_main,halt test_s13stress_swipl.pl
    Each row starts s13_workers/1 threads that wait for one another, so that they run at the same time, for a bounded number
    of steps (s13stress_threads.pl). A row answers what is missing, wrong or counted, never how the threads took turns.
*/

:- include(s13stress_threads).

%       ROWS

row(flag_own,      r_flag_own).
row(flag_shared,   r_flag_shared).
row(flag_counter,  r_flag_counter).
row(atom_same,     r_atom_same).
row(atom_gc,       r_atom_gc).
row(char_atom,     r_char_atom).
row(functor,       r_functor).
row(module,        r_module).
row(import,        r_import).
row(dyn_add,       r_dyn_add).
row(dyn_index,     r_dyn_index).
row(dyn_retract,   r_dyn_retract).
row(thread_local,  r_thread_local).
row(trie_insert,   r_trie_insert).
row(trie_update,   r_trie_update).
row(table_shared,  r_table_shared).
row(table_private, r_table_private).
row(record,        r_record).
row(record_erase,  r_record_erase).
row(queue,         r_queue).
row(queue_alias,   r_queue_alias).
row(mutex_alias,   r_mutex_alias).
row(mutex_own,     r_mutex_own).
row(stream_alias,  r_stream_alias).
row(stream_write,  r_stream_write).
row(format_pred,   r_format_pred).
row(op_shared,     r_op_shared).
row(op_module,     r_op_module).
row(global_var,    r_global_var).
row(wrap,          r_wrap).
row(reload,        r_reload).
row(load_once,     r_load_once).
row(engine,        r_engine).
row(engine_alias,  r_engine_alias).
row(thread_alias,  r_thread_alias).
row(tmp_file,      r_tmp_file).
row(locale,        r_locale).

%       Prolog flags

% new flags are added while all threads read them and a flag that was there before
r_flag_own(wrong(Rs)) :- steps(40, K), hammer(flag_own(K), Rs).

flag_own(K, I, N) :-
    misses(1, K, flag_own_(I), N1),
    misses(1, K, flag_own_there(I), N2),
    N is N1+N2.

flag_own_(I, J) :-
    s13_scale(S),
    atomic_list_concat([s13_flag, S, I, J], '_', F),
    V is I*100000+J,
    create_prolog_flag(F, V, []),
    current_prolog_flag(F, V1), V1 == V,
    current_prolog_flag(bounded, B), B == false,
    set_prolog_flag(F, 0),
    current_prolog_flag(F, V2), V2 == 0,
    set_prolog_flag(F, V).

flag_own_there(I, J) :-
    s13_scale(S),
    atomic_list_concat([s13_flag, S, I, J], '_', F),
    V is I*100000+J,
    current_prolog_flag(F, V1), V1 == V.

% one flag that holds a term with the same number twice: no thread sees half of a value
r_flag_shared(torn(Rs)) :-
    create_prolog_flag(s13_shared, v(0, 0), [type(term)]),
    steps(400, K),
    hammer(flag_shared(K), Rs).

flag_shared(K, I, N) :- misses(1, K, flag_shared_(I), N).

flag_shared_(I, J) :-
    V is I*100000+J,
    set_prolog_flag(s13_shared, v(V, V)),
    current_prolog_flag(s13_shared, X),
    X = v(A, B), A == B.

% flag/3 reads and writes in one step: no add is lost, also not the first of a key
r_flag_counter([left(D), keys(Bad)]) :-
    s13_workers(N), steps(300, K),
    flag(s13_counter, _, 0),
    hammer(flag_counter(K), _),
    flag(s13_counter, V, V), D is N*K-V,
    misses(1, 50, flag_key(K), Bad).

flag_counter(K, _, true) :-
    forall(between(1, K, J),
           ( flag(s13_counter, X, X+1),
             J1 is J mod 50+1,
             flag_name(K, J1, Key),
             flag(Key, Y, Y+1)
           )).

flag_name(K, J, Key) :- atomic_list_concat([s13_counter, K, J], '_', Key).

flag_key(K, J) :-
    s13_workers(N),
    flag_name(K, J, Key), flag(Key, V, 0),
    V =:= N*K//50.

%       atoms, functors

% the threads make the same new atoms: a name has one atom
r_atom_same([distinct(D), same(S)]) :-
    steps(500, K),
    hammer(atom_same(K), Rs),
    yes(same(Rs), S),
    Rs = [L|_], sort(L, L1), length(L1, D0), D is D0-K.

atom_same(K, _, L) :-
    findall(A, ( between(1, K, J), atomic_list_concat([s13_same, K, J], '_', A) ), L).

% atoms come and go with the collector beside; those that are held keep their text
r_atom_gc(wrong(Rs)) :-
    steps(400, K),
    beside(garbage_collect_atoms, 5, atom_gc(K), Rs).

atom_gc(K, I, N) :-
    findall(J-A, ( between(1, K, J), atom_gc_name(I, J, A) ), Held),
    forall(between(1, K, J), ( atom_concat(s13_waste_, J, A), atom_length(A, _) )),
    findall(J, ( member(J-A, Held), \+ ( atom_gc_name(I, J, B), A == B ) ), Bad),
    length(Bad, N).

atom_gc_name(I, J, A) :- atomic_list_concat([s13_held, I, J], '_', A).

% the atoms of one character are found by their code, in tables made when they are first used
r_char_atom([wrong(Ns), same(S)]) :-
    steps(800, K0), K is min(K0, 20000),
    hammer(char_atom(K), Rs),
    findall(N, member(N-_, Rs), Ns),
    findall(L, member(_-L, Rs), Ls),
    yes(same(Ls), S).

char_atom(K, _, N-L) :-
    findall(C, ( between(1, K, J), Code is 0x4e00+J, char_code(C, Code) ), L),
    findall(J, ( nth1(J, L, C), Code is 0x4e00+J,
                 \+ ( char_code(C, X), X == Code, atom_length(C, 1),
                      atom_string(C, Str), string_code(1, Str, Y), Y == Code ) ), Bad),
    length(Bad, N).

% the threads make the same new functors, each with several arities
r_functor([wrong(Ns), same(S)]) :-
    steps(30, K),
    beside(garbage_collect_atoms, 3, functor_(K), Rs),
    findall(N, member(N-_, Rs), Ns),
    findall(L, member(_-L, Rs), Ls),
    yes(same(Ls), S).

functor_(K, _, N-L) :-
    findall(T, ( between(1, K, J), between(1, 4, A), functor_name(K, J, F), functor(T, F, A), numbervars(T, 0, _) ), L),
    misses(1, K, functor_there(K), N).

functor_there(K, J) :-
    functor_name(K, J, F),
    findall(A, ( current_functor(F, A), A > 0 ), As),
    msort(As, [1,2,3,4]).

functor_name(K, J, F) :- atomic_list_concat([s13_fun, K, J], '_', F).

%       modules

% each thread makes modules of its own in the one table, and calls what it put in them
r_module([wrong(Rs), missing(M)]) :-
    steps(40, K),
    hammer(module_(K), Rs),
    s13_workers(N),
    count(I-J, ( between(1, N, I), between(1, K, J), module_name(I, J, X), \+ current_module(X) ), M).

module_(K, I, N) :- misses(1, K, module_one(I), N).

module_one(I, J) :-
    module_name(I, J, M),
    V is I*1000+J,
    assertz(M:s13_here(V)),
    set_module(M:class(test)),
    M:s13_here(X), X == V,
    predicate_property(M:s13_here(_), number_of_clauses(C)), C >= 1,
    retractall(M:s13_here(_)),
    assertz(M:s13_here(V)),
    findall(Y, M:s13_here(Y), Ys), Ys == [V],
    module_property(M, class(Class)), Class == test.

module_name(I, J, M) :- atomic_list_concat([s13_mod, I, J], '_', M).

% All threads change the import list of one module. The list is read when they have ended.
r_import([wrong(Rs), left(L), found(F)]) :-
    steps(25, K),
    catch(delete_import_module(s13_imp, user), _, true),
    hammer(import(K), Rs),
    findall(X, import_module(s13_imp, X), Xs), sort(Xs, Set), length(Set, L0),
    length(Xs, L1),
    s13_workers(N),
    L is L0+L1-2*N*K,
    catch(findall(V, s13_imp:s13_base_4_1(V), F), error(E, _), F = E).

import(K, I, N) :- misses(1, K, import_one(I), N).

import_one(I, J) :-
    import_name(I, J, B),
    Fact =.. [B, J],
    assertz(B:Fact),
    add_import_module(s13_imp, B, end),
    atom_concat(B, '_gone', G),
    Gone =.. [G, J],
    assertz(G:Gone),
    add_import_module(s13_imp, G, start),
    delete_import_module(s13_imp, G).

import_name(I, J, B) :- atomic_list_concat([s13_base, I, J], '_', B).

%       dynamic predicates

:- dynamic s13_add/2, s13_ix/3, s13_pool/1, s13_count/2.
:- thread_local s13_mine/2.

% clauses are added and half of them removed again while the collector of clauses runs
r_dyn_add([wrong(Rs), count(C), sum(S)]) :-
    retractall(s13_add(_, _)),
    steps(200, K0), K is K0*2,
    beside(garbage_collect_clauses, 10, dyn_add(K), Rs),
    s13_workers(N),
    findall(J, s13_add(_, J), Js),
    length(Js, C0), C is C0-N*K0,
    sum_list(Js, S0), S is S0-N*K0*(K0+1),
    retractall(s13_add(_, _)).

dyn_add(K, I, N) :-
    misses(1, K, dyn_add_one(I), N1),
    findall(J, s13_add(I, J), Js),
    findall(J, ( between(1, K, J), J mod 2 =:= 0 ), Want),
    ( Js == Want -> N = N1 ; N = N1+order ).

dyn_add_one(I, J) :-
    assertz(s13_add(I, J)),
    (   J mod 2 =:= 0
    ->  true
    ;   retract(s13_add(I, J)),
        \+ s13_add(I, J)
    ).

% facts are looked up on either argument while others are added: the clause indexes are made and grow meanwhile
r_dyn_index([wrong(Rs), all(C)]) :-
    retractall(s13_ix(_, _, _)),
    forall(between(1, 200, X), ( Y is -X, assertz(s13_ix(X, Y, old)) )),
    steps(200, K),
    beside(garbage_collect_clauses, 10, dyn_index(K), Rs),
    s13_workers(N),
    count(X, s13_ix(X, _, _), C0), C is C0-200-N*K,
    retractall(s13_ix(_, _, _)).

dyn_index(K, I, N) :- misses(1, K, dyn_index_one(I), N).

dyn_index_one(I, J) :-
    X is J mod 200+1,
    findall(Y-O, s13_ix(X, Y, O), L1), X1 is -X, L1 == [X1-old],
    findall(Z, s13_ix(Z, X1, _), L2), L2 == [X],
    New is I*1000000+J, New1 is -New,
    assertz(s13_ix(New, New1, I)),
    findall(Y-O, s13_ix(New, Y, O), L3), L3 == [New1-I],
    findall(Z, s13_ix(Z, New1, _), L4), L4 == [New].

% Each clause of a pool is retracted by one thread: a new call of retract/1 for each clause, not its later answers.
r_dyn_retract([left(L), twice(T), missing(M)]) :-
    retractall(s13_pool(_)),
    steps(500, K),
    forall(between(1, K, J), assertz(s13_pool(J))),
    beside(garbage_collect_clauses, 10, dyn_retract, Rs),
    count(X, s13_pool(X), L),
    append(Rs, All), length(All, N), sort(All, Set), length(Set, N1),
    T is N-N1, M is K-N1.

dyn_retract(_, Js) :-
    (   once(retract(s13_pool(J)))
    ->  Js = [J|T],
        dyn_retract(_, T)
    ;   Js = []
    ).

% each thread has its own clauses of one thread-local predicate
r_thread_local([wrong(Rs), here(C)]) :-
    retractall(s13_mine(_, _)),
    assertz(s13_mine(0, 0)),
    steps(300, K),
    beside(garbage_collect_clauses, 5, thread_local_(K), Rs),
    findall(X, s13_mine(X, _), C).

thread_local_(K, I, N) :-
    forall(between(1, K, J), ( assertz(s13_mine(I, J)), ( J mod 3 =:= 0 -> retract(s13_mine(I, J)) ; true ) )),
    findall(X-J, s13_mine(X, J), L),
    findall(I-J, ( between(1, K, J), J mod 3 =\= 0 ), Want),
    ( L == Want -> N = 0 ; length(L, N) ).

%       tries and tables

% Keys all threads insert and keys of each thread. How many threads get true for a common key is not asked.
r_trie_insert([own(Os), wrong(W), all(A)]) :-
    trie_new(T),
    steps(250, K),
    hammer(trie_insert_(T, K), Rs),
    findall(X, member(X-_, Rs), Os),
    findall(X, member(_-X, Rs), W),
    s13_workers(N),
    count(Key, trie_gen(T, Key, _), A0), A is A0-K-N*K,
    trie_destroy(T).

trie_insert_(T, K, I, O-W) :-
    forall(between(1, K, J), ( trie_insert(T, all(f(J), "text", J), J) -> true ; true )),
    misses(1, K, trie_insert_own(T, I), O),
    misses(1, K, trie_insert_there(T, I), W).

trie_insert_there(T, I, J) :-
    trie_lookup(T, own(I, [J]), V), V == v(I, J),
    trie_lookup(T, all(f(J), "text", J), W), W == J.

trie_insert_own(T, I, J) :-
    trie_insert(T, own(I, [J]), v(I, J)),
    \+ trie_insert(T, own(I, [J]), v(I, J)),
    trie_lookup(T, own(I, [J]), V), V == v(I, J).

% The value of a key changes below nodes all threads share, and each thread makes and drops tries of its own. No thread deletes
% from the shared trie.
r_trie_update([wrong(Rs), all(A)]) :-
    trie_new(T),
    trie_insert(T, k(0, 0), stay),
    steps(200, K),
    beside(garbage_collect_atoms, 3, trie_update_(T, K), Rs),
    findall(Key-V, trie_gen(T, Key, V), A0), sort(A0, A1), length(A1, A2),
    s13_workers(N), A is A2-1-7*N,
    trie_destroy(T).

trie_update_(T, K, I, N) :- misses(1, K, trie_update_one(T, I), N).

trie_update_one(T, I, J) :-
    J1 is J mod 7,
    trie_update(T, k(J1, I), v(J)),
    trie_lookup(T, k(J1, I), V), V == v(J),
    trie_lookup(T, k(0, 0), S), S == stay,
    trie_new(Own),
    trie_insert(Own, k(J1, I), J), trie_insert(Own, k(J1, x), J),
    trie_delete(Own, k(J1, I), W), W == J,
    findall(X, trie_gen(Own, X, _), Xs), Xs == [k(J1, x)],
    trie_destroy(Own).

:- table s13_path/2 as shared.
:- table s13_fib/2.

s13_path(X, Y) :- s13_path(X, Z), s13_edge(Z, Y).
s13_path(X, Y) :- s13_edge(X, Y).

s13_edge(X, Y) :- between(1, 12, X0), X0 = X, Y is X mod 12+1.

% the shared tables of one cycle, made by the threads in different orders
r_table_shared([wrong(Rs)]) :-
    s13_scale(S),
    findall(R, ( between(1, S, _), abolish_all_tables, hammer(table_shared, R) ), Rs0),
    append(Rs0, Rs1), sort(Rs1, Rs).

table_shared(I, N) :- misses(1, 12, table_shared_one(I), N).

table_shared_one(I, J) :-
    X is (I*5+J) mod 12+1,
    findall(Y, s13_path(X, Y), Ys), sort(Ys, Set), numlist(1, 12, Set), length(Ys, 12).

s13_fib(0, 0).
s13_fib(1, 1).
s13_fib(N, F) :- N > 1, N1 is N-1, N2 is N-2, s13_fib(N1, F1), s13_fib(N2, F2), F is F1+F2.

% private tables: each thread makes and drops its own
r_table_private(sums(S)) :-
    steps(3, K),
    beside(garbage_collect_atoms, 3, table_private(K), Rs),
    sort(Rs, S).

table_private(K, _, F) :-
    forall(between(1, K, _), ( abolish_all_tables, s13_fib(60, _) )),
    s13_fib(60, F).

%       records

r_record([wrong(Rs), count(C), sum(S)]) :-
    steps(300, K),
    hammer(record_(K), Rs),
    s13_workers(N),
    findall(J, recorded(s13_rec, r(_, J)), Js),
    length(Js, C0), C is C0-N*K,
    sum_list(Js, S0), S is S0-N*K*(K+1)//2,
    forall(recorded(s13_rec, _, Ref), erase(Ref)).

record_(K, I, N) :- misses(1, K, record_one(K, I), N).

record_one(K, I, J) :-
    recordz(s13_rec, r(I, J), Ref),
    instance(Ref, T), T == r(I, J),
    atomic_list_concat([s13_rec, K, I, J], '_', Key),
    recorda(Key, "own"),
    recorded(Key, V, Ref2), V == "own",
    erase(Ref2),
    \+ recorded(Key, _).

% the threads take the records of one key out of its list, each its own ones, while all read the list
r_record_erase([erased(E), left(L)]) :-
    steps(100, K0), s13_workers(N), K is K0*N,
    forall(between(1, K, J), recordz(s13_erase, J)),
    hammer(record_erase, Rs),
    sum_list(Rs, E0), E is E0-K,
    count(X, recorded(s13_erase, X), L).

record_erase(I, E) :-
    s13_workers(N),
    count(J, ( recorded(s13_erase, J, Ref), J mod N =:= I-1, erase(Ref) ), E).

%       queues and mutexes

% two threads write a small queue, two read it: each message arrives once
r_queue([count(C), sum(S), order(O)]) :-
    message_queue_create(Q, [max_size(8)]),
    steps(400, K),
    hammer(queue_(Q, K), Rs),
    append(Rs, All), length(All, N), C is N-2*K,
    findall(J, member(_-J, All), Js), sum_list(Js, S0), S is S0-K*(K+1),
    findall(I, ( member(L, Rs), member(I, [1, 2]), findall(J, member(I-J, L), Xs), msort(Xs, Ys), Xs \== Ys ), O),
    message_queue_destroy(Q).

queue_(Q, K, I, []) :-
    I =< 2,
    !,
    forall(between(1, K, J), thread_send_message(Q, m(I, J))),
    thread_send_message(Q, end(I)).
queue_(Q, _, I, L) :- I1 is I-2, queue_read(Q, I1, L).

queue_read(Q, I, L) :-
    thread_get_message(Q, X),
    (   X = m(W, J)
    ->  L = [W-J|T],
        queue_read(Q, I, T)
    ;   L = []
    ).

% queues with a name of their own come and go in the one table
r_queue_alias([wrong(Rs)]) :- steps(150, K), hammer(queue_alias(K), Rs).

queue_alias(K, I, N) :- misses(1, K, queue_alias_one(I), N).

queue_alias_one(I, J) :-
    atomic_list_concat([s13_queue, I, J], '_', A),
    message_queue_create(Q, [alias(A)]), Q == A,
    thread_send_message(A, x(I, J)),
    thread_send_message(A, y(J)),
    message_queue_property(A, size(S)), S == 2,
    thread_get_message(A, y(Y)), Y == J,
    thread_get_message(A, x(X, _)), X == I,
    message_queue_destroy(A),
    catch(( thread_peek_message(A, _), fail ), error(existence_error(_, _), _), true).

% a mutex is made by the first thread that names it: what it guards loses no step
r_mutex_alias([lost(L)]) :-
    retractall(s13_count(_, _)),
    steps(20, K),
    forall(between(1, K, J), assertz(s13_count(J, 0))),
    hammer(mutex_alias(K), _),
    s13_workers(N),
    count(J, ( s13_count(J, V), V =\= N*8 ), L),
    forall(between(1, K, J), ( mutex_name(K, J, M), mutex_destroy(M) )).

mutex_alias(K, _, true) :-
    forall(between(1, K, J), ( mutex_name(K, J, M), forall(between(1, 8, _), with_mutex(M, mutex_step(J))) )).

mutex_step(J) :- retract(s13_count(J, V)), !, V1 is V+1, assertz(s13_count(J, V1)).

mutex_name(K, J, M) :- atomic_list_concat([s13_mutex, K, J], '_', M).

r_mutex_own([wrong(Rs)]) :- steps(200, K), hammer(mutex_own(K), Rs).

mutex_own(K, I, N) :- misses(1, K, mutex_own_one(I), N).

mutex_own_one(I, J) :-
    atomic_list_concat([s13_own, I, J], '_', A),
    mutex_create(M, [alias(A)]), M == A,
    mutex_lock(A), mutex_trylock(A),
    mutex_property(A, status(S)), S = locked(Me, C), thread_self(Self), Me == Self, C == 2,
    mutex_unlock(A), mutex_unlock(A),
    mutex_destroy(A).

%       streams

r_stream_alias([wrong(Rs), left(L)]) :-
    steps(80, K),
    hammer(stream_alias(K), Rs),
    count(A, ( stream_property(_, alias(A)), sub_atom(A, 0, _, _, s13_stream) ), L).

stream_alias(K, I, N) :- misses(1, K, stream_alias_one(I), N).

stream_alias_one(I, J) :-
    atomic_list_concat([s13_stream, I, J], '_', A),
    format(string(Text), 'x(~w,~w). ', [I, J]),
    open_string(Text, S),
    set_stream(S, alias(A)),
    stream_property(S1, alias(A)), S1 == S,
    read(A, X), X == x(I, J),
    close(A),
    \+ stream_property(_, alias(A)),
    ( J mod 20 =:= 0 -> forall(stream_property(_, mode(_)), true) ; true ).

% all threads write lines to one stream: each line is whole
r_stream_write([lines(L), same(Same)]) :-
    tmp_file_stream(text, File, Out),
    steps(150, K),
    hammer(stream_write(Out, K), _),
    close(Out),
    open(File, read, In), read_string(In, _, Str), close(In),
    delete_file(File),
    split_string(Str, "\n", "", Lines0), exclude(==(""), Lines0, Lines),
    s13_workers(N),
    length(Lines, L0), L is L0-N*K,
    findall(X, ( between(1, N, I), between(1, K, J), stream_line(I, J, X) ), Want0),
    msort(Lines, Got), msort(Want0, Want),
    yes(Got == Want, Same).

stream_write(Out, K, I, true) :-
    forall(between(1, K, J), ( stream_line(I, J, X), format(Out, '~s~n', [X]) )).

stream_line(I, J, X) :- format(string(X), 'line ~w of ~w, ~`xt~40|', [J, I]).

% format_predicate/2 changes the table format/2 reads. The table is there before they start.
r_format_pred([wrong(Rs)]) :- format_predicate(z, s13_format(_, _)), steps(80, K), hammer(format_pred(K), Rs).

format_pred(K, I, N) :-
    nth1(I, [h, u, x, y], C),
    misses(1, K, format_pred_one(C), N).

format_pred_one(C, J) :-
    format_predicate(C, s13_format(_, _)),
    atomic_list_concat([~, C, '|~w'], F),
    format(atom(A), F, [J, J]),
    atomic_list_concat(['<', J, '>|', J], B),
    A == B.

s13_format(_, X) :- format('<~w>', [X]).

%       operators

% all threads add operators to one module
r_op_shared([wrong(Rs), missing(M)]) :-
    steps(80, K),
    hammer(op_shared(K), Rs),
    s13_workers(N),
    count(I-J, ( between(1, N, I), between(1, K, J), \+ op_there(I, J) ), M).

op_shared(K, I, N) :- misses(1, K, op_shared_one(I), N).

op_shared_one(I, J) :-
    op_name(I, J, Op), op_pri(I, J, P),
    op(P, xfx, s13_ops:Op),
    op_there(I, J),
    atomic_list_concat([a, Op, b], ' ', Text),
    term_to_atom_in(s13_ops, Text, T), T =.. L, L == [Op, a, b],
    op(200, fy, s13_ops:Op),
    op(0, fy, s13_ops:Op),
    \+ current_op(_, fy, s13_ops:Op).

op_there(I, J) :- op_name(I, J, Op), op_pri(I, J, P), current_op(P1, xfx, s13_ops:Op), !, P1 == P.

op_name(I, J, Op) :- atomic_list_concat([s13_op, I, J], '_', Op).
op_pri(I, J, P) :- P is 300+(I*50+J) mod 400.

term_to_atom_in(M, Text, T) :- term_string(T, Text, [module(M)]).

% one operator, another priority in the module of each thread
r_op_module([wrong(Rs)]) :- steps(150, K), hammer(op_module(K), Rs).

op_module(K, I, N) :-
    atom_concat(s13_opm_, I, M),
    misses(1, K, op_module_one(M, I), N).

op_module_one(M, I, J) :-
    P is 100*I+J mod 90+1,
    op(P, yfx, M:s13_same_op),
    current_op(P1, yfx, M:s13_same_op), !, P1 == P,
    term_to_atom_in(M, "a s13_same_op b s13_same_op c", T),
    T = s13_same_op(s13_same_op(a, b), C), C == c.

%       global variables, wrappers

% a global variable is the thread's own
r_global_var([wrong(Rs), here(V)]) :-
    nb_setval(s13_var, main),
    steps(300, K),
    beside(garbage_collect_atoms, 3, global_var(K), Rs),
    nb_getval(s13_var, V).

global_var(K, I, N) :- misses(1, K, global_var_one(I), N).

global_var_one(I, J) :-
    atomic_list_concat([s13_value, I, J], '_', A),
    nb_setval(s13_var, v(A, J)),
    atom_concat(s13_key_, J, Key), nb_setval(Key, I),
    b_setval(s13_bvar, A),
    nb_getval(s13_var, v(B, _)), B == A,
    nb_getval(Key, I1), I1 == I,
    b_getval(s13_bvar, C), C == A.

s13_wrapped(X, Y) :- Y is X+1.

% wrappers are put on and taken off while all threads call the predicate. One thread changes
% the wrappers at a time (the mutex): the row asks what the calls beside it answer, and after the threads
% whether a wrapper still goes on and off.
r_wrap([wrong(Rs), on(On), off(Off), then(Y)]) :-
    steps(60, K),
    beside(garbage_collect_clauses, 10, wrap(K), Rs),
    forall(( between(1, 4, I), wrap_name(I, W) ), ignore(unwrap_predicate(user:s13_wrapped/2, W))),
    wrap_predicate(user:s13_wrapped(_, _), s13_last, Wrapped, s13_through(Wrapped)),
    yes(wrap_there, On),
    unwrap_predicate(user:s13_wrapped/2, s13_last),
    yes(wrap_there, Off),
    s13_wrapped(1, Y).

wrap_there :- '$wrapped_predicate'(user:s13_wrapped(_, _), Ws), memberchk(s13_last-_, Ws).

wrap(K, I, N) :- wrap_name(I, W), misses(1, K, wrap_one(W), N).

wrap_name(I, W) :- atom_concat(s13_wrapper_, I, W).

wrap_one(W, J) :-
    with_mutex(s13_wrap, wrap_predicate(user:s13_wrapped(_, _), W, Wrapped, s13_through(Wrapped))),
    s13_wrapped(J, X), X =:= J+1,
    s13_wrapped(X, Y), Y =:= J+2,
    with_mutex(s13_wrap, ignore(unwrap_predicate(user:s13_wrapped/2, W))),
    s13_wrapped(Y, Z), Z =:= J+3.

s13_through(G) :- call(G).

%       source files

% a file is loaded again and again while the others call what it holds
r_reload([wrong(Rs), facts(F)]) :-
    tmp_file_stream(text, File0, S0), close(S0), delete_file(File0),
    atom_concat(File0, '.pl', File),
    reload_write(File),
    load_files(user:File, [silent(true)]),
    steps(4, K),
    hammer(reload(File, K), Rs),
    findall(X-Y, s13_r:s13_reloaded(X, Y), L), length(L, F),
    unload_file(File),
    delete_file(File).

reload_write(File) :-
    setup_call_cleanup(
        open(File, write, S),
        ( format(S, ':- module(s13_r, [s13_reloaded/2]).~n', []),
          forall(between(1, 30, X), ( Y is X*X, format(S, 's13_reloaded(~w, ~w).~n', [X, Y]) )),
          format(S, 's13_sum(S) :- findall(Y, s13_reloaded(_, Y), L), sum_list(L, S).~n', [])
        ),
        close(S)).

reload(File, K, 1, 0) :- !, forall(between(1, K, _), load_files(user:File, [silent(true), if(true)])).
reload(_, K, _, N) :- K1 is K*60, misses(1, K1, reload_call, N).

reload_call(J) :-
    X is J mod 30+1,
    s13_r:s13_reloaded(X, Y), !, Y =:= X*X.

:- dynamic s13_loads/1.

% all threads ask for the same files: each is loaded once, and there when the call ends
r_load_once([wrong(Rs), loads(D)]) :-
    retractall(s13_loads(_)),
    steps(6, K0), K is min(K0, 60),
    tmp_file(s13_dir, Dir), make_directory(Dir),
    forall(between(1, K, J), load_once_write(Dir, J)),
    hammer(load_once(Dir, K), Rs),
    count(J, s13_loads(J), D0), D is D0-K,
    forall(between(1, K, J), ( load_once_file(Dir, J, F), unload_file(F), delete_file(F) )),
    delete_directory(Dir).

load_once_file(Dir, J, F) :- atomic_list_concat([Dir, /, s13_once_, J, '.pl'], F).

load_once_write(Dir, J) :-
    load_once_file(Dir, J, F),
    setup_call_cleanup(
        open(F, write, S),
        format(S, ':- module(s13_once_~w, []).~n:- assertz(user:s13_loads(~w)).~ns13_v(~w).~n', [J, J, J]),
        close(S)).

load_once(Dir, K, _, N) :- misses(1, K, load_once_one(Dir), N).

load_once_one(Dir, J) :-
    load_once_file(Dir, J, F),
    load_files(user:F, [silent(true), if(not_loaded)]),
    atom_concat(s13_once_, J, M),
    M:s13_v(V), V == J.

%       engines

% an engine is taken from a queue, asked once and put back: it goes from thread to thread
r_engine([wrong(Rs), answers(A), ended(E)]) :-
    message_queue_create(Q),
    steps(60, K),
    forall(between(1, 6, X), ( engine_create(X-Y, between(1, K, Y), Eng), thread_send_message(Q, e(Eng, X, 1)) )),
    hammer(engine_(Q), Rs0),
    findall(W, member(r(W, _, _), Rs0), Rs),
    findall(X, member(r(_, X, _), Rs0), Xs), sum_list(Xs, A0), A is A0-6*K,
    findall(X, member(r(_, _, X), Rs0), Es), sum_list(Es, E),
    message_queue_destroy(Q).

engine_(Q, _, r(W, A, E)) :- engine_turn(Q, 0, W, 0, A, 0, E).

engine_turn(Q, W0, W, A0, A, E0, E) :-
    thread_get_message(Q, e(Eng, X, N), [timeout(0)]),
    !,
    (   engine_next(Eng, T)
    ->  ( T == X-N -> W1 = W0 ; W1 is W0+1 ),
        N1 is N+1, A1 is A0+1,
        thread_send_message(Q, e(Eng, X, N1)),
        engine_turn(Q, W1, W, A1, A, E0, E)
    ;   E1 is E0+1,
        engine_turn(Q, W0, W, A0, A, E1, E)
    ).
engine_turn(_, W, W, A, A, E, E).

r_engine_alias([wrong(Rs), left(L)]) :-
    steps(20, K),
    beside(garbage_collect_atoms, 3, engine_alias(K), Rs),
    count(A, ( current_engine(A), atom(A), sub_atom(A, 0, _, _, s13_eng) ), L).

engine_alias(K, I, N) :- misses(1, K, engine_alias_one(I), N).

engine_alias_one(I, J) :-
    atomic_list_concat([s13_eng, I, J], '_', A),
    engine_create(X, member(X, [I, J]), E, [alias(A)]), E == A,
    engine_next(A, X1), X1 == I,
    engine_next(A, X2), X2 == J,
    engine_destroy(A),
    catch(( engine_next(A, _), fail ), error(existence_error(_, _), _), true).

%       threads, temporary files, locales

r_thread_alias([wrong(Rs), left(L)]) :-
    steps(10, K),
    hammer(thread_alias(K), Rs),
    count(A, ( thread_property(T, alias(A)), T \== main, sub_atom(A, 0, _, _, s13_thread) ), L).

thread_alias(K, I, N) :- misses(1, K, thread_alias_one(I), N).

thread_alias_one(I, J) :-
    atomic_list_concat([s13_thread, I, J], '_', A),
    thread_self(Me),
    thread_create(thread_alias_child(Me, J), Id, [alias(A)]), Id == A,
    thread_get_message(from(X, Y)), X == A, Y == J,
    thread_send_message(A, stop),
    thread_join(A, S), S == exited(J).

thread_alias_child(Parent, J) :-
    thread_self(Me),
    thread_send_message(Parent, from(Me, J)),
    thread_get_message(stop),
    thread_exit_with(J).

thread_exit_with(J) :- thread_exit(J).

% no two threads get one name
r_tmp_file([twice(T), left(L)]) :-
    steps(25, K),
    hammer(tmp_file_(K), Rs),
    append(Rs, All), length(All, N0), sort(All, Set), length(Set, N1),
    T is N0-N1,
    s13_workers(N), L is N0-2*N*K.

tmp_file_(K, _, Fs) :-
    findall(F, ( between(1, K, _), tmp_file_one(F) ), Fs).

tmp_file_one(F) :- tmp_file(s13_tmp, F).
tmp_file_one(F) :- tmp_file_stream(text, F, S), close(S), delete_file(F).

r_locale([wrong(Rs)]) :- steps(150, K), hammer(locale_(K), Rs).

locale_(K, I, N) :- misses(1, K, locale_one(I), N).

locale_one(I, J) :-
    atomic_list_concat([s13_locale, I, J], '_', A),
    nth1(I, [a, b, c, d], Sep),
    locale_create(L, "C", [alias(A), thousands_sep(Sep), grouping([repeat(3)])]), L == A,
    locale_property(A, thousands_sep(X)), X == Sep,
    format(string(S), '~:d', [1234567]), S \== "",
    locale_destroy(A).
