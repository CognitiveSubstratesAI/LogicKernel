% The rows of test_s13cpstr_swipl.jl: library(prolog_stream) (packages/clib/prolog_stream.{c,pl}). ONE program on both
% sides. t01-t04 are the four tests of packages/clib/test_stream.pl, its callbacks as written there.
:- use_module(library(prolog_stream)).

:- dynamic msg/1, data/2, error/2.

stream_read(Stream, _) :-
    retract(error(Stream, E)),
    !,
    throw(E).
stream_read(_, _) :-
    retract(fail_next),
    !,
    fail.
stream_read(Stream, String) :-
    (   retract(data(Stream, String))
    ->  true
    ;   String = ""
    ).

stream_write(Stream, _String) :-
    retract(error(Stream, E)),
    !,
    throw(E).
stream_write(_, _) :-
    retract(fail_next),
    !,
    fail.
stream_write(Stream, String) :-
    assertz(msg(write(Stream, String))).

stream_close(Stream) :-
    retract(error(Stream, E)),
    !,
    throw(E).
stream_close(_) :-
    retract(fail_next),
    !,
    fail.
stream_close(Stream) :-
    assertz(msg(close(Stream))).

:- dynamic fail_next/0.

clean :- retractall(msg(_)), retractall(data(_,_)), retractall(error(_,_)), retractall(fail_next).

% the messages so far; a stream is printed as s
messages(Ms) :- findall(M, retract(msg(M)), Ms0), norm(Ms0, Ms).

norm(T, T) :- var(T), !.
norm(T, s) :- blob(T, stream), !.
norm(T0, T) :- compound(T0), !, T0 =.. [N|As0], norms(As0, As), T =.. [N|As].
norm(T, T).
norms([], []).
norms([A0|As0], [A|As]) :- norm(A0, A), norms(As0, As).

r(Goal, T, Line) :-
    clean,
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    norm(R, R1),
    copy_term(R1, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

wr(S) :- open_prolog_stream(user, write, S, []).
rd(S) :- open_prolog_stream(user, read, S, []).
quiet_close(S) :- catch(close(S), _, true).

read_data(D, Reply) :- rd(In), assertz(data(In, D)), read_string(In, _, Reply), close(In).

caught(G, E) :- catch((G, E = none), error(F, C), E = error(F, C)).

% the handlers run in the thread that uses the stream, not in the one that opened it (S13DIVCLIB2)
:- dynamic who/2, boom/0, res/1.
s13ps:stream_read(_, T) :- user:here(read), ( retract(user:boom) -> throw(boom) ; T = "x" ).
s13ps:stream_write(_, _) :- user:here(write).
s13ps:stream_close(_) :- user:here(close).
here(K) :- thread_self(Me), assertz(who(K, Me)).
seen(L) :- thread_self(Me), findall(K-W, ( retract(who(K, X)), ( X == Me -> W = caller ; W = other ) ), L).
in_thread(G, R) :- thread_create(( catch(G, E, true), assertz(res(G-E)) ), Id), thread_join(Id, _), retract(res(R)).
% test_stream.pl: write, read, error_write, error_close
t(t01, L) :- r(( wr(Out), write(Out, 'Hello world'), close(Out), messages(Ms) ), Ms, L).
t(t02, L) :- r(( rd(In), assertz(data(In, "Hello world")), read_string(In, _, Reply), close(In),
                 messages(Ms) ), Reply-Ms, L).
t(t03, L) :- r(( wr(Out), assertz(error(Out, error(type_error(atom, 1), _))),
                 catch((write(Out, 'Hello world'), close(Out)), E, true),
                 subsumes_term(error(type_error(atom, 1), _), E), messages(Ms), Ms = [close(_)] ), ok-Ms, L).
t(t04, L) :- r(( wr(Out), assertz(error(Out, error(type_error(atom, 1), _))),
                 catch(close(Out), E, true),
                 subsumes_term(error(type_error(atom, 1), _), E), messages(Ms) ), ok-Ms, L).
% the arguments
t(t05, L) :- r(open_prolog_stream(user, append, _, []), x, L).
t(t06, L) :- r(open_prolog_stream(user, _, _, []), x, L).
t(t07, L) :- r(open_prolog_stream(user, 1, _, []), x, L).
t(t08, L) :- r(open_prolog_stream(1, write, _, []), x, L).
t(t09, L) :- r(( caught(open_prolog_stream(user, write, x, []), E), messages(Ms) ), E-Ms, L).
% what a read handler may answer
t(t10, L) :- r(read_data([0'a, 0'b], R), R, L).
t(t11, L) :- r(read_data(f('B c', 1+2, "d"), R), R, L).
t(t12, L) :- r(read_data(12.5, R), R, L).
t(t13, L) :- r(( length(Cs, 3000), maplist(=(0'x), Cs), read_data(Cs, R), string_length(R, N) ), N, L).
t(t14, L) :- r(read_data("h\u00e9 \u2200 \U0001D518", R), R, L).
t(t15, L) :- r(( wr(Out), write(Out, 'h\u00e9 \u2200 \U0001D518'), close(Out), messages(Ms) ), Ms, L).
% flush and position
t(t16, L) :- r(( wr(Out), write(Out, ab), flush_output(Out), messages(M1), close(Out), messages(M2) ), M1-M2, L).
t(t17, L) :- r(( wr(Out), write(Out, abc), line_position(Out, P), stream_property(Out, encoding(Enc)), close(Out) ), P-Enc, L).
t(t18, L) :- r(( rd(In), assertz(data(In, "a. ")), assertz(data(In, "b.")), read(In, A), read(In, B), read(In, C), close(In) ), [A,B,C], L).
% a handler that fails or throws
t(t19, L) :- r(( rd(In), assertz(fail_next), caught(get_code(In, _), E), quiet_close(In) ), E, L).
t(t20, L) :- r(( wr(Out), write(Out, a), assertz(fail_next), caught(flush_output(Out), E), quiet_close(Out) ), E, L).
t(t21, L) :- r(( wr(Out), assertz(fail_next), caught(close(Out), E) ), E, L).
t(t22, L) :- r(( rd(In), assertz(error(In, error(type_error(atom, 2), _))), caught(get_code(In, _), E), quiet_close(In) ), E, L).
% the functions a stream does not have
t(t23, L) :- r(( wr(Out), catch(seek(Out, 0, bof, _), error(F, _), true), close(Out) ), F, L).
t(t24, L) :- r(( wr(Out), caught(set_stream(Out, encoding(utf8)), E), quiet_close(Out) ), E, L).
% the seek slots (S13FSEEK): seek/4 calls seek64, set_stream_position/2 wants seek
t(t25, L) :- r(( wr(Out), catch(set_stream_position(Out, '$stream_position'(0,1,0,0)), error(F, _), true), close(Out) ), F, L).
t(t26, L) :- r(( rd(In), assertz(data(In, "abcdef")), get_char(In, A), seek(In, 2, current, P), get_char(In, B), close(In) ), A-P-B, L).
t(t27, L) :- r(( rd(In), assertz(data(In, "abcdef")), get_char(In, A), catch(seek(In, 100, bof, P), error(F, _), true), get_char(In, B), quiet_close(In) ), A-F-P-B, L).
t(t28, L) :- r(( wr(Out), ( stream_property(Out, reposition(R)) -> true ; R = none ), ( stream_property(Out, position(_)) -> Q = pos ; Q = nopos ), close(Out) ), R-Q, L).
% a failed close of an aliased stream names the alias: the report comes before the close hooks (S__close)
t(t29, L) :- r(( wr(Out), set_stream(Out, alias(s13closen)), assertz(fail_next), caught(close(Out), E) ), E, L).
% the handlers run in the thread that uses the stream (S13DIVCLIB2)
t(t30, L) :- r(( open_prolog_stream(s13ps, read, In, []), in_thread(( get_char(In, _), close(In), seen(_) ), (_, _, seen(S))-_) ), S, L).
t(t31, L) :- r(( in_thread(open_prolog_stream(s13ps, write, _, []), open_prolog_stream(_, _, Out, _)-_), put_char(Out, a), close(Out), seen(S) ), S, L).
t(t32, L) :- r(( open_prolog_stream(s13ps, read, In, []), assertz(boom), in_thread(get_char(In, _), _-E), seen(S), get_char(In, C), seen(S2), close(In), seen(S3) ), [E, S, C, S2, S3], L).
