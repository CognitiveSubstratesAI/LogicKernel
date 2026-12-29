% S13S1104A2: the upstream tests of the flag commits made between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4), tests/core_lang/test_prolog_flag.pl.
% Each row t_Id(R) answers an atom; `yes` is what the commit's own test asks for. The rows run in order in one process.

yes(G, R) :- ( catch(G, E, true) -> ( var(E) -> R = yes ; E = error(F, _) -> term_to_atom(F, R) ; term_to_atom(E, R) ) ; R = no ).

% run G in a thread of its own and give its bindings back
in_thread(G) :-
    term_variables(G, Vs),
    thread_self(Me),
    thread_create(( catch(G, _, fail) -> thread_send_message(Me, fb_ok(Vs)) ; thread_send_message(Me, fb_no) ), Id, []),
    thread_join(Id, _),
    ( thread_peek_message(fb_no) -> thread_get_message(fb_no), fail ; thread_get_message(fb_ok(Vs)) ).

% d05ef95f5, compiled_flag_call
cf_get(V) :- current_prolog_flag(test_compiled_flag_call, V).
cf_term(V) :- current_prolog_flag(test_compiled_flag_term, V).
cf_undefined :- current_prolog_flag(test_compiled_flag_undefined, _).
cf_pushed(V) :- current_prolog_flag(test_compiled_flag_pushed, V).
cf_thread_id(V) :- current_prolog_flag(system_thread_id, V).
cf_var_key(K, V) :- current_prolog_flag(K, V).
flag_or_none(V) :- ( cf_pushed(V0) -> V = V0 ; V = none ).

t_value(R) :- yes(( set_prolog_flag(test_compiled_flag_call, hello), cf_get(V), V == hello ), R).
t_term(R) :- yes(( create_prolog_flag(test_compiled_flag_term, f(a,b), [type(term)]), cf_term(V), V == f(a,b) ), R).
t_unify(R) :- yes(( set_prolog_flag(test_compiled_flag_call, hello), \+ cf_get(world) ), R).
t_undefined(R) :- yes(( \+ cf_undefined ), R).
t_thread_local(R) :- yes(( set_prolog_flag(test_compiled_flag_call, global), in_thread(( set_prolog_flag(test_compiled_flag_call, local), cf_get(V) )), V == local ), R).
t_var_key(R) :- yes(( set_prolog_flag(test_compiled_flag_call, enum), findall(K, ( cf_var_key(K, enum), K == test_compiled_flag_call ), Ks), Ks == [test_compiled_flag_call] ), R).
t_cache_push_pop(R) :- yes(( flag_or_none(V0), push_prolog_flag(test_compiled_flag_pushed, pushed), flag_or_none(V1), pop_prolog_flag(test_compiled_flag_pushed), flag_or_none(V2), [V0,V1,V2] == [none,pushed,none] ), R).
t_cache_localise(R) :- yes(( set_prolog_flag(test_compiled_flag_call, global), in_thread(( cf_get(V0), set_prolog_flag(test_compiled_flag_call, local), cf_get(V1) )), [V0,V1] == [global,local] ), R).
t_computed(R) :- yes(( cf_thread_id(_), in_thread(( cf_thread_id(V), thread_self(Me), thread_property(Me, system_thread_id(Id)) )), V == Id ), R).
t_decompile(R) :- yes(( clause(cf_get(V), Body), Body == current_prolog_flag(test_compiled_flag_call, V) ), R).
% '$current_prolog_flag'/2 (V11.0.4:src/os/pl-prologflag.c:3009-3027, no test of the commit's own)
t_semidet(R) :- yes(( set_prolog_flag(test_compiled_flag_call, hello), findall(V, '$current_prolog_flag'(test_compiled_flag_call, V), Vs), Vs == [hello] ), R).
t_semidet_none(R) :- yes(( \+ '$current_prolog_flag'(test_compiled_flag_undefined, _) ), R).
t_semidet_type(R) :- yes(( catch('$current_prolog_flag'(1, _), error(E, _), true), E == type_error(atom, 1) ), R).

% 8f911f8a6, compiled_flag_call:concurrent_global_update (upstream: 100000 reads, 20000 updates)
read_flag_loop(N) :-
    forall(between(1, N, _),
           ( current_prolog_flag(test_concurrent_flag, f(L)),
             is_list(L)
           )).
update_flag_loop(N) :-
    findall(X, between(1, 20, X), L),
    forall(between(1, N, I),
           create_prolog_flag(test_concurrent_flag, f([I|L]),
                              [type(term)])).
t_concurrent_global_update(R) :- yes(concurrent_global_update, R).
concurrent_global_update :-
    create_prolog_flag(test_concurrent_flag, f([]), [type(term)]),
    thread_create(read_flag_loop(20000), R1, []),
    thread_create(read_flag_loop(20000), R2, []),
    thread_create(update_flag_loop(4000), W, []),
    thread_join(W, S1), thread_join(R1, S2), thread_join(R2, S3),
    [S1,S2,S3] == [true,true,true],
    current_prolog_flag(test_concurrent_flag, f([Last|_])),
    Last == 4000.
