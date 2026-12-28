% ORIGINAL (S13CSTACK): what swipl 11.1.0 (af9e2e7e) answers; every predicate name/1 is a row of test_s13cstack_order_swipl.out.
% The ORDER of the answers of two built-ins: by the functor's index, and by the registration of the blob types (the first eleven: what
% comes later is registered by the first use of a stream or a locale, or by a library).
or_arith(A) :-
    findall(N/I, ( current_arithmetic_function(T), functor(T, N, I) ), L), term_to_atom(L, A).
or_arith_first(A) :- once(current_arithmetic_function(T)), functor(T, N, I), term_to_atom(N/I, A).
or_blob_types(A) :-
    findall(T, blob_type_property(T, rank(_)), L0), length(L, 11), append(L, _, L0), !, term_to_atom(L, A).
or_blob_first(A) :- once(blob_type_property(T, P)), term_to_atom(T-P, A).
