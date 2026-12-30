% ORIGINAL: no swipl-devel counterpart. Loaded before packages/mqi/test_mqi.pl by test_s13plpk_mqi_upstream.jl: that file hands the
% flag os_argv to the server it has python start (run_test_script/3), and only PL_initialise! sets the flag, which the runner of the
% package tests does not call. A command line of the program's name alone adds no argument.
:- (   current_prolog_flag(os_argv, [_|_])
   ->  true
   ;   create_prolog_flag(os_argv, [swipl], [type(term)])
   ).
