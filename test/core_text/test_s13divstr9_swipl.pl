% ORIGINAL: the rows of test_s13divstr9_swipl.jl (os/pl-files.c MarkExecutable): the file of the error is the atom of the name's bytes.
% The names are printed as code lists, so the encoding of the output does not matter.
r(mark_ascii, F) :- mark('/nonexist_divstr9', F).
r(mark_latin1, F) :- mark('/nonexist_divstr9\u00e9', F).
r(mark_wide, F) :- mark('/nonexist_divstr9\u65e5', F).
mark(N, T-Cs) :- catch('$mark_executable'(N), error(existence_error(T, F), _), true), atom_codes(F, Cs).
all(A) :- findall(L, (member(N, [mark_ascii, mark_latin1, mark_wide]), r(N, R), format(atom(L), "~q", [N-R])), Ls),
    atomic_list_concat(Ls, '\n', A).
