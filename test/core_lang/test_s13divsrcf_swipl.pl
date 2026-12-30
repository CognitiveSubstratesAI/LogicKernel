% Expected values of test_s13divsrcf_swipl.jl, from swipl 11.1.0:
%   swipl -q -f none -F none -g "consult('test_s13divsrcf_swipl.pl'), s13srcf_all, halt" > test_s13divsrcf_swipl.out
% prolog_debug/1 takes the topic as ISO Latin-1 text (pl-debug.c prolog_debug, PL_get_chars).
s13srcf_row(N, R) :-
    s13srcf(N, G),
    (   catch(G, error(F, _), true)
    ->  ( nonvar(F) -> R0 = F ; R0 = true )
    ;   R0 = false
    ),
    format(atom(R), "~q", [R0]).

s13srcf(1, prolog_debug('\x100\')).
s13srcf(2, prolog_debug('12\x0\zz')).
s13srcf(3, prolog_nodebug("a\x0\b")).
s13srcf(4, prolog_debug('\xE9\')).
s13srcf(5, prolog_debug(1)).
s13srcf(6, prolog_debug("msg_vmi")).

s13srcf_all :- forall(between(1, 6, N), ( s13srcf_row(N, R), format("~w~n", [R]) )).
