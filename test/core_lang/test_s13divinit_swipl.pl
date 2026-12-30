% Expected values of test_s13divinit_swipl.jl, from swipl 11.1.0:
%   swipl -q -f none test_s13divinit_swipl.pl > test_s13divinit_swipl.out
% A -x state file that does not open is a fatal error (pl-init.c openResourceDB).
:- use_module(library(process)).
:- use_module(library(readutil)).

report(Args) :-
    current_prolog_flag(executable, Exe),
    process_create(Exe, ['-f', none|Args], [stdin(null), stdout(null), stderr(pipe(E)), process(P)]),
    read_string(E, _, S),
    close(E),
    process_wait(P, _),
    split_string(S, "\n", "\t]", Lines),
    forall(( member(L, Lines), sub_string(L, 0, _, _, "Could not open") ),
           format("~s~n", [L])).

:- report(['-x', '/nonexistent_s13divinit', '-g', halt]), halt.
