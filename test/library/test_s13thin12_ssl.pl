% The rows of test_s13thin12_ssl.jl: which error of libcrypto a context reports, in one thread and in others. An error
% takes the OLDEST entry of the queue of its thread and leaves the rest, so the order of the rows is part of them.
:- use_foreign_library(foreign(ssl4pl)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(E, _), R0 = ex(E)),
    format(atom(Line), "~q", [R0]).

context(Options) :- '_ssl_context'(server, _, Options, _).

pair   :- context([certificate_key_pairs(["x"-"y"])]).
cipher :- context([cipher_list('NOPE')]).
none   :- context([]).

% the line of Goal in a thread of its own
in_thread(Goal, Line) :-
    message_queue_create(Q),
    thread_create(( r(Goal, done, L), thread_send_message(Q, L) ), Id),
    thread_join(Id),
    thread_get_message(Q, Line),
    message_queue_destroy(Q).

t(t01, L) :- r(none, done, L).
t(t02, L) :- r(pair, done, L).
t(t03, L) :- in_thread(pair, L).
t(t04, L) :- r(pair, done, L).
t(t05, L) :- in_thread(cipher, L).
t(t06, L) :- r(cipher, done, L).
t(t07, L) :- in_thread((none, pair), L).
t(t08, L) :- in_thread(pair, L).
t(t09, L) :- r(pair, done, L).
