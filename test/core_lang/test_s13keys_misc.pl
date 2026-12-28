% S13KEYS2: operator types and priorities (pl-op.c), the keys of '$source_file_property'/3, '$set_source_file'/3 and '$set_source_files'/1 (pl-srcfile.c), the
% options and keys of the zip predicates (pl-zip.c) and the ranks of the blob types (pl-atom.c), 11.1.0. Each row t_Id(R) answers the list of the results of
% its goals: the goal, no, or the formal part of the error; a stream or another blob is its type.
a([], []).
a([G|T], [A|TA]) :- r(G, A), a(T, TA).
r(G, A) :- catch(( G -> A0 = G ; A0 = no ), E, ( E = error(F, _) -> A0 = F ; A0 = E )), s(A0, A).
s(X, '_') :- var(X), !.
s(X, T) :- blob(X, T), T \== text, T \== reserved_symbol, !.
s(X, Y) :- compound(X), !, X =.. [F|As], ss(As, Bs), Y =.. [F|Bs].
s(X, X).
ss([], []).
ss([H|T], [A|B]) :- s(H, A), ss(T, B).
t(Gs, R) :- a(Gs, As), format(atom(R), "~q", [As]).
t_ops(R) :- findall(op(P, T, N), ( '$local_op'(P, T, system:N), \+ N == $ ), L0), msort(L0, L), format(atom(R), "~q", [L]).
t_op_types(R) :- t([op(200, xfx, user:s13_o), op(200, fy, user:s13_o), op(200, yf, user:s13_o), current_op(_, xfx, s13_o), current_op(_, fy, s13_o), current_op(_, yf, s13_o), current_op(_, xf, s13_o),
    op(0, yf, user:s13_o), current_op(_, yf, s13_o), op(200, xf, user:s13_p), op(200, fx, user:s13_p), op(200, xfy, user:s13_p), op(200, yfx, user:s13_p), current_op(_, xfy, s13_p),
    current_op(_, yfx, s13_p), current_op(_, xf, s13_p), current_op(_, fx, s13_p)], R).
t_op_bad(R) :- t([op(200, yfy, user:x), op(200, 1, user:x), op(200, _, user:x), op(1201, xfx, user:x), op(-1, xfx, user:x), op(-2, xfx, s13_m:x), op(-1, xfx, s13_m:x), op(a, xfx, user:x),
    op(_, xfx, user:x), op(4294967296, xfx, user:x), op(200, xfx, system:x), op(200, xfx, user:1), op(200, xfx, user:[a|b]), op(200, xfx, user:[a, 1]), op(200, xfx, user:_), op(200, xfx, user:(',')),
    op(1000, xfy, user:('|')), op(200, fy, user:('|')), op(1101, xfy, user:('|')), op(0, xfy, user:('|')), op(200, xfx, user:[])], R).
t_op_current_bad(R) :- t([current_op(a, _, _), current_op(0, _, _), current_op(1201, _, _), current_op(_, yfy, _), current_op(_, 1, _), current_op(_, _, 1), current_op(_, _, f(x)), current_op(200, xfx, nosuchop)], R).

src(F) :- F = '/s13keys_no_file.pl', open_string("a(1).\na(2).\nb.\n", S), load_files(user:F, [stream(S)]), close(S).
t_src(R) :- src(F), t(['$source_file_property'(F, load_count, _), '$source_file_property'(F, reloading, _), '$source_file_property'(F, number_of_clauses, _), '$source_file_property'(F, resource, _),
    '$source_file_property'(F, from_state, _), '$set_source_file'(F, resource, maybe), '$set_source_file'(F, resource, true), '$source_file_property'(F, resource, _),
    '$source_file_property'(F, resource, on), '$source_file_property'(F, resource, off), '$set_source_file'(F, resource, false), '$source_file_property'(F, resource, _),
    '$set_source_file'(F, load_count, 1), '$source_file_property'(F, load_count, a)], R).
t_src_loaded(R) :- src(F), ( '$source_file_property'(F, loaded, T), float(T) -> R = float ; R = no ).
t_src_bad(R) :- t(['$source_file_property'(nofile, load_count, _), '$source_file_property'(nofile, reloading, _), '$source_file_property'(nofile, number_of_clauses, _), '$source_file_property'(nofile, resource, _),
    '$source_file_property'(nofile, from_state, _), '$source_file_property'(nofile, loaded, _), '$source_file_property'(nofile, nokey, _), '$source_file_property'(nofile, 1, _),
    '$source_file_property'(1, nokey, _), '$source_file_property'(_, load_count, _), '$source_file_property'(nofile, _, _), '$set_source_file'(nofile, resource, true),
    '$set_source_file'(nofile, nokey, true), '$set_source_files'(nokey), '$set_source_files'(1), '$set_source_files'(_)], R).

zip(F) :- tmp_file(s13keys, F), open(F, write, S, [type(binary)]), zip_open_stream(S, Z, [close_parent(true)]), entry(Z, a, [time(1.0e9)]), entry(Z, 'b c', [method(store), level(9), time(1.0e9), comment("cm")]),
    zip_close_(Z, _).
entry(Z, N, Os) :- zipper_open_new_file_in_zip(Z, N, S, Os), format(S, "text of ~w~n", [N]), close(S).
rd(Z) :- zip(F), open(F, read, S, [type(binary)]), zip_open_stream(S, Z, [close_parent(true)]).
t_zip_options(R) :- tmp_file(s13keys, F), open(F, write, S, [type(binary)]), t([zip_open_stream(S, _, [close_parent(maybe)]), zip_open_stream(S, _, a), zip_open_stream(1, _, []), zip_open_stream(_, _, [])], R0),
    zip_open_stream(S, Z, []), t([zipper_open_new_file_in_zip(Z, x, _, [level(0)]), zipper_open_new_file_in_zip(Z, x, _, [level(10)]), zipper_open_new_file_in_zip(Z, x, _, [level(a)]),
    zipper_open_new_file_in_zip(Z, x, _, [method(none)]), zipper_open_new_file_in_zip(Z, x, _, [method(1)]), zipper_open_new_file_in_zip(Z, x, _, [time(a)]), zipper_open_new_file_in_zip(Z, x, _, [zip64(maybe)]),
    zipper_open_new_file_in_zip(Z, x, _, [extra(_)]), zipper_open_new_file_in_zip(Z, x, _, [comment(_)]), zipper_open_new_file_in_zip(Z, x, _, [level(0), method(none)]),
    zipper_open_new_file_in_zip(Z, 1, _, []), zipper_open_new_file_in_zip(Z, _, _, []), zipper_open_new_file_in_zip(noz, x, _, [])], R1), entry(Z, a, []), zip_close_(Z, _), close(S), atom_concat(R0, R1, R).
t_zip_goto(R) :- rd(Z), t([zipper_goto(Z, first), zip_file_info_(Z, _, _), zipper_goto(Z, next), zip_file_info_(Z, _, _), zipper_goto(Z, next), zipper_goto(Z, file(a)), zipper_goto(Z, file("b c")),
    zipper_goto(Z, file(nofile)), zipper_goto(Z, nokey(1)), zipper_goto(Z, 1), zipper_goto(Z, _)], R), zip_close_(Z, _).
t_zip_goto_atom(R) :- rd(Z), t([zipper_goto(Z, last)], R).
t_zip_open_bad(R) :- rd(Z), zipper_goto(Z, first), t([zipper_open_current(Z, _, [type(none)]), zipper_open_current(Z, _, [type(1)]), zipper_open_current(Z, _, [encoding(none)]), zipper_open_current(Z, _, [bom(maybe)]),
    zipper_open_current(Z, _, [release(maybe)]), zipper_open_current(Z, _, [reposition(maybe)])], R).
zo(Os, P, R) :- rd(Z), zipper_goto(Z, first), zipper_open_current(Z, S, Os), r(stream_property(S, P), A), read_string(S, _, T), close(S), format(atom(R), "~q", [A-T]).
t_zip_open(R) :- zo([], encoding(_), R).
t_zip_open_binary(R) :- zo([type(binary)], encoding(_), R).
t_zip_open_encoding(R) :- zo([encoding(iso_latin_1)], encoding(_), R).
t_zip_open_type(R) :- zo([type(binary)], type(_), R).
t_zip_open_bom(R) :- zo([bom(false)], bom(_), R).
t_zip_open_reposition(R) :- zo([reposition(true)], reposition(_), R).
t_zip_open_no_reposition(R) :- zo([], reposition(_), R).

% the order of blobs of different types is the order of the ranks
t_ranks(R) :- findall(K-T, ( member(T, [text, reserved_symbol, ucs_text, mutex, message_queue, thread, record, clause, trie, zipper, undo, closure, stream, locale]), blob_type_property(T, rank(K)) ), L0),
    keysort(L0, L), findall(T, member(_-T, L), Ts), format(atom(R), "~q", [Ts]).
t_rank_order(R) :- mutex_create(M), message_queue_create(Q), open_null_stream(S), thread_self(Me), thread_create(true, T), trie_new(Tr), L = [zzz, S, [], Tr, M, Q, T], msort(L, L1), s(L1, L2),
    thread_join(T, _), mutex_destroy(M), message_queue_destroy(Q), close(S), format(atom(R), "~q ~w", [L2, Me]).
t_blob_bad(R) :- t([blob_type_property(notype, rank(_)), blob_type_property(1, rank(_)), blob_type_property(text, nokey(_)), blob_type_property(text, unique), blob_type_property(text, nocopy), blob_type_property(text, padding(_)),
    blob_type_property(ucs_text, padding(_)), blob_type_property(stream, padding(_)), set_blob_type(notype, gc_margin(1)), set_blob_type(stream, 1), set_blob_type(stream, gc_margin), set_blob_type(stream, rank(1)),
    set_blob_type(stream, gc_margin(a)), set_blob_type(stream, gc_margin(-1)), set_blob_type(stream, gc_margin(7)), blob_type_property(stream, gc_margin(_)), set_blob_type(stream, gc_margin(0))], R).

go :- rows(L), forall(member(G, L), ( call(G, R) -> format("~w ~w~n", [G, R]) ; format("~w failed~n", [G]) )).
rows([t_ops, t_op_types, t_op_bad, t_op_current_bad, t_src, t_src_loaded, t_src_bad, t_zip_options, t_zip_goto, t_zip_goto_atom, t_zip_open_bad, t_zip_open, 
      t_zip_open_binary, t_zip_open_encoding, t_zip_open_type, t_zip_open_bom, t_zip_open_reposition, t_zip_open_no_reposition, t_ranks, t_rank_order, 
      t_blob_bad]).
