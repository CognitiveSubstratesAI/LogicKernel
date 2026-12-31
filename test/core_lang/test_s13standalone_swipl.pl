% The program of the stand-alone states of test_s13standalone_swipl.jl; swipl 11.1.0's lines are in the .out file.
base(A0, A) :- file_base_name(A0, A).
main :-
    current_prolog_flag(argv, Argv), writeq(argv(Argv)), nl,
    current_prolog_flag(os_argv, [_|Os0]), maplist(base, Os0, Os), writeq(os_argv(Os)), nl,
    current_prolog_flag(resource_database, R), base(R, RB), writeq(db(RB)), nl,
    current_prolog_flag(executable, E), base(E, EB), writeq(exe(EB)), nl,
    current_prolog_flag(saved_program_class, C), writeq(class(C)), nl,
    halt.
