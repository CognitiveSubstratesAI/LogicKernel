% The generator of the test_s13oddlib_*_swipl data (ORIGINAL), run by swipl 11.1.0 from an empty scratch directory, in
% the environment `env -i HOME=<empty directory> LANG=C.UTF-8 TZ=UTC` (some rows follow the locale):
%  swipl -f none -F none -q s13oddlib_gen.pl -- preds [FILE...]  writes s13oddlib_data_K.pl beside itself,
%                                                                           without the lleft/4 rows of the files
%             swipl -f none -F none -q s13oddlib_gen.pl -- run K            the lines of chunk K, to standard output
% Left out, besides skip_lib/4 below and s13oddlib_left.pl: random answers, random salts, addresses, paths and the
% build date of this machine, and answers that differ between two runs.
:- initialization(main, main).
:- dynamic lleft/4.
:- multifile lleft/4.

main([preds|Files]) :- !, here(Dir), program,
    atom_concat(Dir, '/s13oddlib_left', Left), forall(member(F, [Left|Files]), user:consult(F)),
    findall(p(Lib, M, N, A, Meta), exported(Lib, M, N, A, Meta), Preds),
    findall(C-Rows, ( member(p(L, M, N, A, Meta), Preds), pred_rows(L, M, N, A, Meta, Rows), length(Rows, C) ), Sized),
    chunks(Sized, 1, 0, [], Dir).
main([run, KA]) :- !, atom_number(KA, K), program, user:lprepare(K, N), lines(1, N).
% `one I`: predicate I alone, each row's keys on user_error first (finds the rows that end swipl; never for an .out).
main([one, IA]) :- !, atom_number(IA, I), here(Dir), program, atom_concat(Dir, '/s13oddlib_left', Left), user:consult(Left),
    findall(p(Lib, M, N, A, Meta), exported(Lib, M, N, A, Meta), Preds), nth1(I, Preds, p(L, M, Name, A, Meta)),
    set_prolog_flag(stack_limit, 64000000), pred_rows(L, M, Name, A, Meta, Rows),
    forall(nth1(No, Rows, lrow(_, _, _, _, K)),
           ( format(user_error, "row ~w~n", [K]), user:lrun_row(No, L, M, Name, A, K, Line),
             writeln(user_output, Line), flush_output(user_output) )).
lines(From, N) :- forall(between(From, N, No), ( user:lrow_line(No, Line), writeln(user_output, Line), flush_output(user_output) )).
program :- here(Dir), atom_concat(Dir, '/s13oddlib_rows', Rows), user:consult(Rows).
here(Dir) :- source_file(here(_), File), !, file_directory_name(File, Dir).

pred_rows(L, M, N, A, Meta, Rows) :-
    lkeys(L, N, A, Meta, Keys),
    findall(lrow(L, M, N, A, K), ( member(K, Keys), \+ user:lleft(M, N, A, K), \+ user:by_address(N, K) ), Rows).

% THE LIBRARIES, in the order of the files. Not here: tabling (deprecated, exports nothing: table/1 is system's),
% pcre and unicode (this swipl has no C library for them), ansi_term, persistency, thread, thread_pool, increval,
% prolog_source, dialect (left out by the step).
libs([lists, apply, assoc, rbtrees, pairs, ugraphs, ordsets, option, error, debug, aggregate, solution_sequences,
      strings, dicts, occurs, terms, varnumbers, nb_set, gensym, heaps, random, edinburgh, backcomp, date, url, utf8,
      base64, base32, main, optparse, csv, 'dcg/basics', 'dcg/high_order', prolog_code, pprint, portray_text, yall,
      arithmetic, settings, intercept, macros, quasi_quotations, listing,
      uri, readutil, sha, md5, crypt, memfile, process, socket, streampool, time, unix, uuid, filesex, yaml, json,
      protobufs, sgml, zlib, table, porter_stem, snowball, double_metaphone, isub, redis, 'semweb/turtle',
      'semweb/rdf_ntriples', 'semweb/rdf_db', crypto, ssl, archive]).

exported(Lib, M, N, A, Meta) :-
    libs(Libs), member(Lib, Libs), user:lload(Lib),
    lib_module(Lib, M), module_property(M, exports(Es0)), sort(Es0, Es), member(N/A, Es), \+ skip_lib(Lib, N, A, _),
    functor(H, N, A),
    ( predicate_property(M:H, meta_predicate(Spec)) -> meta_places(Spec, A, Meta) ; Meta = [] ).
lib_module(Lib, M) :- user:s13ol_lib(Lib, Spec), absolute_file_name(library(Spec), P, [file_type(prolog), access(read)]),
    module_property(M, file(P)), !.
meta_places(Spec, A, Ps) :-
    findall(P, ( between(1, A, P), arg(P, Spec, S), ( integer(S) -> true ; S == (//) -> true ; S == (^) ) ), Ps).

% LEFT OUT by name, each with its reason.
skip_lib(main, main, 0, runs_main_and_halts).
skip_lib(main, cli_enable_development_system, _, changes_the_flags_of_the_driver).
skip_lib(debug, list_debug_topics, _, lists_the_topics_of_what_is_loaded).
skip_lib(random, getrand, _, random_state).
skip_lib(random, setrand, _, random_state).
skip_lib(edinburgh, N, _, changes_the_driver) :- memberchk(N, [debug, nodebug, unknown, fileerrors]).
skip_lib(edinburgh, display, _, writes_to_user_output_past_the_current_stream).
skip_lib(backcomp, N, _, changes_the_driver_or_answers_the_machine) :-
    memberchk(N, [at_initialization, lock_predicate, unlock_predicate, thread_at_exit, current_thread, current_mutex,
                  message_queue_size, convert_time, '$set_prompt', set_base_module, '$declare_module', '$home', '$argv',
                  '$arch', '$version', eval_license, read_history, '$sig_atomic', '$apropos_match']).
skip_lib(settings, N, _, writes_files_or_lists_what_is_loaded) :- memberchk(N, [save_settings, list_settings]).
skip_lib(listing, listing, 0, prints_every_predicate).
skip_lib(process, N, _, starts_signals_or_waits_for_processes) :-
    memberchk(N, [process_create, process_kill, process_group_kill, process_wait, process_set_method]).
skip_lib(process, N, _, answers_the_machine) :- memberchk(N, [process_id, process_which]).
skip_lib(socket, N, _, opens_waits_or_uses_the_network) :-
    memberchk(N, [tcp_connect, tcp_accept, tcp_listen, tcp_bind, tcp_select, tcp_socket, udp_socket, unix_domain_socket,
                  socket_create, udp_receive, udp_send, negotiate_socks_connection]).
skip_lib(socket, N, _, answers_the_machine) :- memberchk(N, [gethostname, tcp_host_to_address, host_address]).
skip_lib(streampool, N, _, waits) :- memberchk(N, [dispatch_stream_pool, stream_pool_main_loop]).
skip_lib(time, N, _, a_timer_that_fires_in_a_later_row) :- memberchk(N, [alarm, alarm_at]).
skip_lib(unix, N, _, forks_signals_waits_redirects_or_answers_the_machine) :- N \== pipe.
skip_lib(uuid, uuid, _, random_or_the_clock).
skip_lib(filesex, N, _, changes_or_lists_the_file_system) :- \+ memberchk(N, [directory_file_path, relative_file_name]).
skip_lib(redis, N, _, needs_a_server) :-
    \+ memberchk(N, [redis_read, redis_write, redis_array_dict, redis_disconnect, redis_property, redis_current_command,
                     redis_server]).
skip_lib('semweb/rdf_db', N, _, machine_figures_files_or_a_hook_that_stays) :-
    memberchk(N, [rdf_gc, rdf_make, rdf_statistics, rdf_monitor, rdf_warm_indexes, rdf_set, rdf_debug]).
skip_lib(crypto, N, _, needs_a_key_or_random_numbers) :-
    memberchk(N, [crypto_n_random_bytes, crypto_generate_prime, ed25519_new_keypair, ed25519_sign, ed25519_verify,
                  ed25519_seed_keypair, ed25519_keypair_public_key, ecdsa_sign, ecdsa_verify, rsa_sign, rsa_verify,
                  rsa_private_decrypt, rsa_private_encrypt, rsa_public_decrypt, rsa_public_encrypt,
                  crypto_password_hash, crypto_data_encrypt, crypto_data_decrypt]).
skip_lib(ssl, N, _, needs_a_key_the_network_or_the_machine) :-
    memberchk(N, [load_private_key, system_root_certificates, ssl_secure_ciphers, ssl_negotiate]).
skip_lib(archive, N, _, writes_the_file_system) :- memberchk(N, [archive_create, archive_extract]).

% THE ROWS
% the values of each library, by its name
values(lists, [l123, sorted, pairs, nested]).
values(apply, [l123, nested, pairs]).
values(assoc, [assoc, pairs]).
values(rbtrees, [rb, pairs]).
values(pairs, [pairs, l123]).
values(ugraphs, [ug, edges, l123]).
values(ordsets, [sorted, l123]).
values(option, [opts, optterm]).
values(aggregate, [l123, pairs]).
values(solution_sequences, [l123, optterm]).
values(strings, [word2, codes]).
values(dicts, [dict, dicts]).
values(occurs, [term, var_n]).
values(terms, [term, l123]).
values(varnumbers, [var_n, term]).
values(heaps, [heap, pairs]).
values(random, [l123, sorted]).
values(backcomp, [l123, pairs, word]).
values(date, [date, isotime]).
values(url, [url, word2]).
values(uri, [url, iri, word2]).
values(utf8, [octets, codes]).
values(base64, [b64, word2]).
values(base32, [b64, word2]).
values(optparse, [optspec, l123]).
values(csv, [csvcodes, rows, csvrs]).
values('dcg/basics', [codes]).
values('dcg/high_order', [codes, l123]).
values(prolog_code, [pi, head, clause]).
values(pprint, [clause, dict]).
values(listing, [pi, head, clause]).
values(portray_text, [codes, word]).
values(readutil, [rs, codes]).
values(sha, [word2, octets]).
values(md5, [word2, octets]).
values(crypt, [word, octets]).
values(memfile, [mf, word2]).
values(sgml, [rs, number_text, word]).
values(zlib, [rs, ws]).
values(porter_stem, [word, word2]).
values(snowball, [word, word2]).
values(double_metaphone, [word, word2]).
values(isub, [word, word2]).
values(json, [jsontext, jsonterm, jsonrs, dict]).
values(yaml, [yamlrs, dict]).
values(protobufs, [proto, protocodes]).
values(redis, [resprs, ws, l123]).
values('semweb/turtle', [ttlrs, ws]).
values('semweb/rdf_ntriples', [ttlrs, iri]).
values('semweb/rdf_db', [iri, word]).
values(crypto, [hex, octets, word]).
values(ssl, [rs]).

% THE ROWS of one predicate: the all-variable rows, the rows with a usable value at each place, then the pool's rows of
% s13oddargs_rows.pl; a called argument takes a closure; at most 40.
lkeys(Lib, Name, Arity, Meta, Rows) :-
    user:offset(Name, Arity, Off), user:keys(Arity, Off, Pool0),
    ( values(Lib, Vs) -> good_rows(Arity, Vs, Good) ; Good = [] ),
    ( Arity > 0, Pool0 = [F1|Pool1] -> append([F1|Good], Pool1, All0) ; All0 = Pool0 ),
    numbered(All0, 0, Meta, All1), user:dedup(All1, [], All2),
    first(40, All2, Rows).
good_rows(0, _, []) :- !.
good_rows(Arity, Vs, Rows) :-
    findall(Row, ( between(1, Arity, P), member(V, Vs), good_base(B), length(Row, Arity), good_fill(Row, 1, P, V, B) ), Rs0),
    user:dedup(Rs0, [], Rs), first(16, Rs, Rows).
good_base([v, v, v, v, v, v, v, v, v]).
good_base([list, atom, one, v, v, v, v, v, v]).
good_fill([], _, _, _, _).
good_fill([H|T], I, P, V, Base) :-
    ( I =:= P -> H = V ; J is (I - 1) mod 9, nth0(J, Base, H) ), I1 is I + 1, good_fill(T, I1, P, V, Base).
numbered([], _, _, []).
numbered([Row|T], I, Meta, [Row1|T1]) :- closes(Row, 1, I, Meta, Row1), I1 is I + 1, numbered(T, I1, Meta, T1).
closes([], _, _, _, []).
closes([K|Ks], P, I, Meta, [K1|Ks1]) :-
    ( memberchk(P, Meta), K \== v -> user:closures(Cs), J is (I + P) mod 6, nth0(J, Cs, K1) ; K1 = K ),
    P1 is P + 1, closes(Ks, P1, I, Meta, Ks1).
first(N, L, F) :- ( length(F, N), append(F, _, L) -> true ; F = L ).

% chunks: whole predicates, at most 900 rows each, a new file where the packages begin
chunks([], K, _, Acc, Dir) :- !, write_chunk(Dir, K, Acc).
chunks([C-Rows|T], K, Sum, Acc, Dir) :-
    ( Sum > 0, ( Sum + C > 900 -> true ; Rows = [lrow(uri, _, _, _, _)|_], \+ nb_current(s13ol_split, true) )
    -> ( Rows = [lrow(uri, _, _, _, _)|_] -> nb_setval(s13ol_split, true) ; true ),
       write_chunk(Dir, K, Acc), K1 is K + 1, chunks(T, K1, C, [Rows], Dir)
    ;  Sum1 is Sum + C, chunks(T, K, Sum1, [Rows|Acc], Dir) ).
write_chunk(Dir, K, Acc0) :-
    reverse(Acc0, Acc), atomic_list_concat([Dir, '/s13oddlib_data_', K, '.pl'], Out),
    setup_call_cleanup(open(Out, write, S, [encoding(utf8)]),
        ( format(S, "% Written by s13oddlib_gen.pl under swipl 11.1.0; not edited by hand.~n", []),
          forall(( member(Rows, Acc), member(Row, Rows) ), format(S, "~q.~n", [Row])) ),
        close(S)).
