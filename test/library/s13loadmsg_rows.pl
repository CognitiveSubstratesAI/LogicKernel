% The program of test_s13loadmsg_swipl.jl (ORIGINAL, no upstream counterpart): what is printed when a library is loaded
% as the first one with the flag autoload false. One program on both sides; a row gives the errors and warnings.
:- dynamic s13lm_seen/1.
user:message_hook(T, K, _) :- ( K == error ; K == warning ), assertz(user:s13lm_seen(T)).

s13lm_row(lists, N-L) :-
    set_prolog_flag(autoload, false), use_module(library(lists)), append([a], [b], L), s13lm_messages(N).
s13lm_row(thread, N-X) :-
    set_prolog_flag(autoload, false), use_module(library(thread)), call_in_thread(main, X = 1), s13lm_messages(N).

% no library is loaded by switching the flag off
s13lm_row(macros, A) :-
    set_prolog_flag(autoload, false), ( current_module(apply_macros) -> A = true ; A = false ).

s13lm_messages(L) :- findall(F, (s13lm_seen(T), s13lm_formal(T, F)), L).

s13lm_formal(error(F, _), F) :- !.
s13lm_formal(T, T).

s13lm_line(Which, Line) :-
    ( catch(s13lm_row(Which, R), error(F, _), R = ex(F)) -> true ; R = failed ),
    format(atom(Line), "~w ~q", [Which, R]).
