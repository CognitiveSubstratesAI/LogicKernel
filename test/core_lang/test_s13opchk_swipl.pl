% S13OPCHK: reading and writing decide fast that an atom is no operator (pl-op.c op_names, swipl-devel ed5a27d60): no answer may change.
% Each row t_Id(R) answers a term, printed on one line by write_canonical/1. The rows run in order. Every question about a name is asked
% twice (two/2): a remembered "no" (or "yes") would show. The operator names of the rows start with z and occur in no library.

% how module M reads the name N as infix, prefix and postfix operator, and how it writes terms of N
reads(M, N, [I, P, S]) :-
    format(string(TI), "a ~q b", [N]), read1(M, TI, I),
    format(string(TP), "~q a", [N]), read1(M, TP, P),
    format(string(TS), "a ~q", [N]), read1(M, TS, S).

read1(M, Text, A) :-
    string_concat(Text, " .", Clause),
    setup_call_cleanup(open_string(Clause, In),
                       catch(( read_term(In, T, [module(M)]), A = T ), error(E, _), read_error(E, A)),
                       close(In)).
read_error(syntax_error(_), no) :- !.
read_error(E, E).

writes(M, N, [A, B, C, D, E]) :-
    I =.. [N, a, b], P =.. [N, a],
    write1(M, I, A), write1(M, P, B), write1(M, - N, C), write1(M, [N], D), write1(M, N+1, E).

write1(M, T, S) :-
    with_output_to(string(S), write_term(T, [module(M), quoted(true)])).

two(G, A) :-
    copy_term(G-A, G1-A1), copy_term(G-A, G2-A2),
    call(G1), call(G2),
    ( A1 == A2 -> A = A1 ; A = changed(A1, A2) ).

ask(M, N, R-W) :- two(reads(M, N, R0), R0), R = R0, two(writes(M, N, W0), W0), W = W0.
rd(M, N, R) :- two(reads(M, N, R0), R0), R = R0.

% never an operator
t_a01(R) :- ask(user, znone, R).
% asked before, made, cancelled, made again with another type
t_a02([A, B, C, D]) :-
    ask(user, zinf, A),
    op(700, xfx, zinf), ask(user, zinf, B),
    op(0, xfx, zinf), ask(user, zinf, C),
    op(200, xfy, zinf), ask(user, zinf, D).
% a prefix and a postfix operator, then all three kinds, one cancelled
t_a03([A, B, C, D]) :-
    op(300, fy, zpre), ask(user, zpre, A),
    op(300, xf, zpost), ask(user, zpost, B),
    op(300, fy, zall), op(400, yfx, zall), ask(user, zall, C),
    op(0, fy, zall), ask(user, zall, D).
% a name that is cancelled before it was an operator
t_a04([A, B]) :-
    op(0, xfx, zzero), ask(user, zzero, A),
    op(600, xfx, zzero), ask(user, zzero, B).
% a list of names, the reserved symbols, a name that must be quoted
t_a05([A, B, C, D, E]) :-
    rd(user, [], A), op(700, xfx, [zl1, zl2, []]),
    rd(user, zl1, B), rd(user, zl2, C), rd(user, [], D), op(0, xfx, []),
    op(700, xfx, 'z q'), ask(user, 'z q', E).
% protected names: the error, and what is read afterwards
t_a06([A, B, C]) :-
    catch(op(700, xfx, ','), error(A, _), true),
    catch(op(700, xfx, '|'), error(B, _), true),
    rd(user, '|', C).
% an operator outlives backtracking and a transaction that fails
t_a07([A, B, C]) :-
    rd(user, zback, A),
    \+ ( op(700, xfx, zback), fail ), rd(user, zback, B),
    \+ transaction(( op(700, xfx, ztrans), fail )), rd(user, ztrans, C).

% local to a module: the others do not see it
t_b01([A, B, C, D]) :-
    ask(zm1, zloc, A), op(700, xfx, zm1:zloc),
    ask(zm1, zloc, B), rd(zm2, zloc, C), rd(user, zloc, D).
% cancelled in one module, still an operator in another
t_b02([A, B, C, D]) :-
    op(700, xfx, zm1:zboth), op(700, xfx, zm2:zboth),
    rd(zm1, zboth, A), rd(zm2, zboth, B),
    op(0, xfx, zm1:zboth), rd(zm1, zboth, C), rd(zm2, zboth, D).
% inherited from user: hidden by the module, then inherited again (-1)
t_b03([A, B, C, D, E]) :-
    rd(zm3, zinh, A), op(700, xfx, user:zinh), rd(zm3, zinh, B),
    op(0, xfx, zm3:zinh), rd(zm3, zinh, C), rd(user, zinh, D),
    op(-1, xfx, zm3:zinh), rd(zm3, zinh, E).
% inherited from system, hidden in user, given back
t_b04([A, B, C, D, E]) :-
    ask(zm3, mod, A), op(0, yfx, mod), rd(user, mod, B), rd(zm3, mod, C),
    rd(system, mod, D), op(400, yfx, mod), ask(zm3, mod, E).
% a super module that is added and taken out after the name was asked
t_b05([A, B, C]) :-
    op(700, xfx, zm4:zsup), rd(zm5, zsup, A),
    add_import_module(zm5, zm4, start), rd(zm5, zsup, B),
    delete_import_module(zm5, zm4), rd(zm5, zsup, C).
% exported by a module file, read before and after the file is loaded; the file's own clauses use it
t_b06([A, B, C, D, E]) :-
    rd(user, zexp, A), rd(zm6, zexp, B),
    tmp_file(zex, Base), atom_concat(Base, '.pl', File),
    setup_call_cleanup(open(File, write, Out),
                       format(Out, ":- module(zexfile, [zv/1, op(700, xfx, zexp)]).~n:- op(700, xfx, zhid).~nzv(1 zhid 2).~nzv(1 zexp 2).~n", []),
                       close(Out)),
    setup_call_cleanup(true, use_module(zm6:File), delete_file(File)),
    rd(zm6, zexp, C), rd(user, zexp, D), rd(zm6, zhid, HM), rd(zexfile, zhid, HF),
    findall(X, zexfile:zv(X), L), E = [HM, HF, L].
% the operators of an abolished module go, those of the others stay; the name can be made again
t_b07([A, B, C, D, E]) :-
    op(700, xfx, zm7:zabo), op(700, xfx, zm8:zabo),
    rd(zm7, zabo, A), abolish_module(zm7), rd(zm7, zabo, B), rd(zm8, zabo, C),
    op(700, xfx, zm7:zabo), rd(zm7, zabo, D), rd(user, mod, E).
% a temporary module that is destroyed
t_b08([A, B, C, D]) :-
    in_temporary_module(ztmp, op(700, xfx, ztmp:zdes), rd(ztmp, zdes, A)),
    rd(user, zdes, B), rd(user, zinh, C),
    op(700, xfx, zdes), rd(user, zdes, D).

% names made at run time, the atom collector between the questions
t_c01([A, B, C]) :-
    atom_concat(zdyn, 1, N1), rd(user, N1, A),
    forall(between(1, 2000, I), ( atom_concat(zgarb_, I, G), read1(user, G, _) )),
    garbage_collect_atoms,
    atom_concat(zdyn, 1, N2), op(700, xfx, N2), garbage_collect_atoms,
    atom_concat(zdyn, 1, N3), rd(user, N3, B),
    op(0, xfx, N3), garbage_collect_atoms, rd(user, zdyn1, C).
% many names: every second one is an operator
t_c02([Yes, No]) :-
    forall(( between(1, 600, I), I mod 2 =:= 0 ), ( atom_concat(zmany, I, N), op(700, xfx, N) )),
    aggregate_all(count, ( between(1, 600, I), many(I, yes), I mod 2 =:= 0 ), Yes),
    aggregate_all(count, ( between(1, 600, I), many(I, no), I mod 2 =:= 1 ), No).
many(I, A) :-
    atom_concat(zmany, I, N), rd(user, N, [T, _, _]),
    ( T == no -> A = no ; T =.. [N, a, b] -> A = yes ).
% what current_op/3 answers agrees
t_c03(L) :-
    op(700, xfx, zcur), op(200, fy, zcur), op(0, xfx, zcur),
    findall(P-T, current_op(P, T, zcur), L0), msort(L0, L).

% a thread makes and cancels the operator while this one reads, in turns
t_d01([A, B, C, D]) :-
    thread_self(Me), rd(user, zthr, A),
    thread_create(turns(Me), Id),
    step(Id, op(700, xfx, zthr)), rd(user, zthr, B),
    step(Id, op(0, xfx, zthr)), rd(user, zthr, C),
    step(Id, op(200, xfy, zthr)), rd(user, zthr, D),
    thread_send_message(Id, stop), thread_join(Id).
turns(Main) :-
    thread_get_message(M),
    ( M = do(G) -> call(G), thread_send_message(Main, done), turns(Main) ; true ).
step(Id, G) :- thread_send_message(Id, do(user:G)), get60(done).
get60(M) :- thread_self(Me), thread_get_message(Me, M, [timeout(60)]).      % no wait without an end
% this thread makes it, another reads
t_d02([A, B, C]) :-
    in_thread(rd(user, zthr2, A), A), op(700, xfx, zthr2),
    in_thread(rd(user, zthr2, B), B), op(0, xfx, zthr2), in_thread(rd(user, zthr2, C), C).
in_thread(G, A) :-
    thread_self(Me),
    thread_create(( call(G), thread_send_message(Me, answer(A)) ), Id),
    get60(answer(A)), thread_join(Id).
% two threads make operators while this one reads: all are there at the end, and no read raises anything but "no operator"
t_d03([Bad, Yes]) :-
    thread_create(make(1), I1), thread_create(make(2), I2),
    aggregate_all(count, ( between(1, 400, I), atom_concat(zrace, I, N), reads(user, N, [T, _, _]),
                           T \== no, \+ T =.. [N, a, b] ), Bad),
    thread_join(I1), thread_join(I2),
    aggregate_all(count, ( between(1, 400, I), atom_concat(zrace, I, N), rd(user, N, [T, _, _]), T =.. [N, a, b] ), Yes).
make(K) :- forall(( between(1, 400, I), I mod 2 =:= K mod 2 ), ( atom_concat(zrace, I, N), op(700, xfx, N) )).

row(a01). row(a02). row(a03). row(a04). row(a05). row(a06). row(a07).
row(b01). row(b02). row(b03). row(b04). row(b05). row(b06). row(b07). row(b08).
row(c01). row(c02). row(c03).
row(d01). row(d02). row(d03).

answer(I, S) :-
    atom_concat(t_, I, N), G =.. [N, R],
    ( catch(G, Ex, true) -> ( nonvar(Ex) -> A = raised(Ex) ; A = R ) ; A = failed ),
    with_output_to(string(S), write_term(A, [ignore_ops(true), quoted(true), numbervars(false), module(system)])).
% for the test file, which compares row by row
answer_atom(I, A) :- answer(I, S), atom_string(A, S).

go :- forall(row(I), ( answer(I, S), format("~w ~w~n", [I, S]) )).
