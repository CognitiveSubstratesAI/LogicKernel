% The rows of test_s13cstri_swipl.jl: library(streaminfo) (packages/clib/streaminfo.c and .pl). ONE program on
% both sides. No row prints a buffer address, a path or a file number. An output stream's "junk" part (the unused
% rest of its buffer) is cut off.
:- use_module(library(streaminfo)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

info(To, S) :- stream_info:'$stream_info'(To, S).

% a binary file of the bytes Codes, open for reading with N of them read
input(Codes, N, S) :-
    tmp_file(s13cstri, P),
    setup_call_cleanup(open(P, write, W, [type(binary)]), maplist(put_byte(W), Codes), close(W)),
    open(P, read, S, [type(binary)]),
    skip_bytes(N, S).

skip_bytes(0, _) :- !.
skip_bytes(N, S) :- get_byte(S, _), M is N-1, skip_bytes(M, S).

dump(Codes, N, Text) :-
    input(Codes, N, S),
    with_output_to(string(Text), info(current_output, S)),
    close(S).

zeros(N, L) :- length(L, N), maplist(=(0), L).

bytes(Pre, N, Post, L) :- zeros(N, Z), append([Pre, Z, Post], L).

% the arguments: each error of the C text
t(t01, L) :- r(info(current_output, foo), x, L).
t(t02, L) :- r(info(foo, user_input), x, L).
t(t03, L) :- r(info(_, user_input), x, L).
t(t04, L) :- r(info(current_output, _), x, L).
t(t05, L) :- r(info(current_output, 1), x, L).
t(t06, L) :- r(info(1, x), x, L).
% processed and unprocessed input
t(t07, L) :- r(dump(`hello world\n`, 2, T), T, L).
% nothing read yet, and everything read
t(t08, L) :- r(dump(`abc`, 0, T), T, L).
t(t09, L) :- r(dump(`abc\n`, 4, T), T, L).
% an empty file
t(t10, L) :- r(dump([], 0, T), T, L).
% 0-bytes: a run of ten prints nothing, a run of eleven its count; the byte after a run is passed over
t(t11, L) :- r(( bytes(`a`, 10, `bcd`, B), dump(B, 1, T) ), T, L).
t(t12, L) :- r(( bytes(`a`, 11, `bcd`, B), dump(B, 1, T) ), T, L).
t(t13, L) :- r(( bytes(`ab`, 1, `cd`, B), dump(B, 1, T) ), T, L).
t(t14, L) :- r(( bytes(`ab`, 12, [], B), dump(B, 1, T) ), T, L).
% bytes that are neither graphic nor white space
t(t15, L) :- r(dump([1, 127, 200, 255, 9, 32, 33, 126, 13], 1, T), T, L).
% a buffered output stream: the part before the unused rest of the buffer
t(t16, L) :- r(output_dump(T), T, L).
% stream_info/1
t(t17, L) :- r(print_dump(T), T, L).
t(t18, L) :- r(stream_info(no_such_alias), x, L).
t(t19, L) :- r(stream_info(f(a)), x, L).
t(t20, L) :- r(with_output_to(string(T), stream_info(9999)), T, L).

output_dump(Head) :-
    tmp_file(s13cstri, P),
    setup_call_cleanup(
        open(P, write, W, [type(binary)]),
        ( format(W, "abc", []),
          with_output_to(string(Text), info(current_output, W)) ),
        close(W)),
    ( sub_string(Text, B, _, _, "Possibly sent output (or junk):\n")
    -> sub_string(Text, 0, B, _, Head)
    ;  Head = Text
    ).

% the lines of stream_info/1 that depend on no path, address or file number
print_dump(Lines) :-
    input(`xyz\n`, 1, S),
    set_stream(S, alias(s13cstri_in)),
    with_output_to(string(Text), stream_info(S)),
    close(S),
    split_string(Text, "\n", "", All),
    include(kept, All, Kept),
    append(_, [""|Dump], All),
    !,
    append(Kept, Dump, Lines).

kept(Line) :-
    member(Prefix, ["mode:", "alias:", "type:", "newline:"]),
    string_concat(Prefix, _, Line),
    !.
