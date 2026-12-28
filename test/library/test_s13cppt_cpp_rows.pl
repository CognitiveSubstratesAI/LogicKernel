% ORIGINAL: no swipl-devel counterpart. Rows on the plugin of packages/cpp/test_cpp.cpp that upstream's test_cpp.pl does not hold,
% called by test/library/test_s13cppt_cpp_upstream.jl after that file is loaded. The expected answers are those of swipl 10.1.20
% with upstream's own test_cpp plugin (built with 10.1.13), asked on 2026-12-25.

cppt_enum_order :-
    create_map_str_str(M),
    forall(member(K-V, [ab-1,aa-2,b-3,ac-4]), insert_or_assign_map_str_str(M, K, V)),
    findall(K-V, enum_map_str_str(M, a, K, V), L),
    L == ["aa"-"2","ab"-"1","ac"-"4"].

cppt_enum_ground_key :-
    create_map_str_str(M),
    insert_or_assign_map_str_str(M, k, v),
    \+ enum_map_str_str(M, x, k, _),
    findall(V, enum_map_str_str(M, k, k, V), L),
    L == ["v"],
    \+ enum_map_str_str(M, k, _, zz).

cppt_enum_prune :-
    create_map_str_str(M),
    forall(member(K-V, [ab-1,aa-2,b-3]), insert_or_assign_map_str_str(M, K, V)),
    once(enum_map_str_str(M, a, _, _)).

cppt_free_blob :-
    create_my_blob(foo, B),
    free_blob(B),
    \+ free_blob(B),
    \+ free_blob(foo).

cppt_atom_term :-
    atom_term_insert(cppt_k, f(X,X,_)),
    atom_term_find(cppt_k, T),
    T =@= f(A,A,_),
    catch(atom_term_insert(cppt_k, g), E, true),
    subsumes_term(error(permission_error(insert,atom_term,cppt_k),_), E),
    atom_term_erase(cppt_k),
    atom_term_size(N),
    N == 0.

cppt_record_ext2 :-
    record_ext2(f(_,"s",1.5), S),
    record_ext2(T, S),
    T =@= f(_,"s",1.5),
    catch(record_ext2(_, foo), E, true),
    subsumes_term(error(type_error(string,foo),context(record_ext2/2,_)), E).

cppt_malloc_free :-
    malloc_free(f(1,'A b'), Q),
    Q == "f(1,'A b')".

cppt_unify_atom_list_c :-
    unify_atom_list_c([a,"b c",1,f(x)], L),
    L == [a,'b c','1','f(x)'],
    \+ unify_atom_list([a], [b]).

cppt_modules :-
    predicate_property(system:unify_zero_0(_), defined),
    \+ predicate_property(system:unify_zero_0(_), imported_from(_)),
    predicate_property(user:add(_,_,_), defined),
    \+ predicate_property(user:add(_,_,_), imported_from(_)).
