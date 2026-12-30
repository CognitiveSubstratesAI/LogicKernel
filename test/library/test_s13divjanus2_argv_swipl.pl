% S13DIVJANUS2: py_initialize/3 reads its Argv as Python reads a command line (janus.c py_initialize_, PyConfig): the
% first element is the program's name, the options end at the first other element, `-I` isolates.
:- use_module(library(janus)).

t_argv(A) :-
    py_initialize(python3, [p, '-I', a, b], []),
    py_call(sys:argv, V), py_call(sys:flags:isolated, I), py_call(sys:path:count(''), C),
    format(atom(A), "~q", [V-I-C]).
