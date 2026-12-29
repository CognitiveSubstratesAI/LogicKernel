% ORIGINAL (S13THIN15): what swipl 11.1.0 (af9e2e7e) answers; every predicate name/1 is a row of test_s13thin15_swipl.out.
% The errors of fast_read/2 name the stream and the place where it stopped.

fast_read_row(Bytes, Answer) :-
    tmp_file(s13thin15, File),
    open(File, write, Out, [type(binary)]),
    fr_put(Bytes, Out),
    close(Out),
    open(File, read, In, [type(binary)]),
    catch(( fast_read(In, T), Answer = T ), E, fr_error(E, In, Answer)),
    close(In),
    delete_file(File).

fr_put([], _).
fr_put([B|Bs], Out) :- put_byte(Out, B), fr_put(Bs, Out).

fr_error(error(syntax_error(M), stream(S, Line, LinePos, CharNo)), In, Answer) :-
    S == In, !,
    atomic_list_concat([M, Line, LinePos, CharNo], ' ', Answer).
fr_error(E, _, Answer) :- term_to_atom(E, Answer).

fr_magic(A)        :- fast_read_row([85,0], A).
fr_magic_line2(A)  :- fast_read_row([10], A).
fr_int_short(A)    :- fast_read_row([118,3,1,2], A).
fr_int_long(A)     :- fast_read_row([118,9,1,2,3,4,5,6,7,8,9], A).
fr_atom_type(A)    :- fast_read_row([122,99], A).
fr_atom_short(A)   :- fast_read_row([122,11,5,97], A).
fr_term_short(A)   :- fast_read_row([114,10,3,13,1], A).
fr_term_big(A)     :- fast_read_row([114,129,128,128,0,3,9], A).
fr_size(A)         :- fast_read_row([114,128], A).
fr_size_over(A)    :- fast_read_row([114,255,255,255,255,255,255,255,255,255,127,1], A).
fr_illegal(A)      :- fast_read_row([118,0], A).
