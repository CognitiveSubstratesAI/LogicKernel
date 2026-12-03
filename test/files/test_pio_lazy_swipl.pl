% ORIGINAL: rows for library(pure_input) (phrase_from_file/2,3, stream_to_lazy_list/2, lazy_list_location//1,
% lazy_list_character_count//1), which call fill_buffer/1, read_pending_codes/3 and read_pending_chars/3 (os/pl-file.c);
% test_pio_swipl.jl runs them in a program of their own, because a library that does not load must not hide test_pio_swipl.pl's rows.
:- use_module(library(pure_input)).
:- use_module(library(dcg/basics)).

r(G, T, R) :- catch(( G -> R = yes(T) ; R = no ), error(F, _), R = raised(F)).
put(Cs) :- open(lk_pio, write, W, [encoding(utf8)]), format(W, '~s', [Cs]), close(W).
as(0, []) :- !.
as(N, [0'a|T]) :- N1 is N-1, as(N1, T).
... --> [] | [_], ... .
seq([]) --> [].
seq([E|Es]) --> [E], seq(Es).
get_all(Codes) --> seq(Codes), ( \+ [_] ; { \+ ground(Codes) } ), !.

t1(R) :- put(`aba`), r(phrase_from_file("aba", lk_pio), x, R).
t2(R) :- put(`aba`), r(phrase_from_file(([A],...,[A]), lk_pio), A, R).
t3(R) :- put(``), r(phrase_from_file([], lk_pio), x, R).
t4(R) :- put(`aba`), r(phrase_from_file((...,"c",...), lk_pio), x, R).
t5(R) :- put(`abc`), r(phrase_from_file(get_all(C), lk_pio), C, R).
t6(R) :- put(`abc`), r(phrase_from_file(([X],[Y],[Z],remainder(_)), lk_pio, [as(chars)]), [X,Y,Z], R).
t7(R) :- as(100, Cs), put(Cs), open(lk_pio, read, S, [encoding(utf8)]), set_stream(S, buffer_size(25)),
    r(( stream_to_lazy_list(S, L), length(L, N) ), N, R), close(S).
t8(R) :- put(`ab\ncd`), r(( catch(phrase_from_file(("ab\n", syntax_error(oops)), lk_pio),
        error(syntax_error(E), file(_, Ln, LP, CN)), true) ), [E,Ln,LP,CN], R).
t9(R) :- put(`abcd`), r(phrase_from_file(([_,_], lazy_list_character_count(C), remainder(_)), lk_pio), C, R).
t10(R) :- put([97,233,8364,98]), r(phrase_from_file(string(S), lk_pio, [encoding(utf8)]), S, R).
