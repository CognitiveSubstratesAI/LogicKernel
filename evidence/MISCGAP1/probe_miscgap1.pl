% MISCGAP1 probe: the text swipl 10.1.20 writes for what test/core_text/test_miscgap1.jl checks.
%   swipl -g main -t halt probe_miscgap1.pl > probe_miscgap1.out
% lines 1-4: write/1 of four big integers (writeMPZ, mpz_get_str_ex); line 5: write/1 of a fresh variable is `_` and digits
% (var_name_ptr, varName); lines 6-8: what writeq/1 puts BETWEEN the quotes of an atom (write_chars, write_wchars, putQuoted).
q(Atom) :- with_output_to(string(S), writeq(Atom)), sub_string(S, 1, _, 1, I), format("~w~n", [I]).
main :-
    X1 is 2**100, write(X1), nl,
    X2 is -(2**100), write(X2), nl,
    X3 is 10**40, write(X3), nl,
    X4 is 2**64-1, write(X4), nl,
    ( with_output_to(string(S), write(_)), string_concat("_", D, S), number_string(_, D) -> writeln(var_ok) ; writeln(var_bad) ),
    q('a\nb\'c'),
    q('tab\there'),
    q('back\\slash').
