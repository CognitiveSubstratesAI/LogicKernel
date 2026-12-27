% ORIGINAL: the goals of test/library/test_s13plt_xsb_stress.jl on packages/swipy/xsb_tests/test_stress.pl.
% Both hold in swipl 10.1.13 with its janus.so (the build of the pin has no janus); py_dot/3 and py_dot/4 are the pin's there.

% test_stress/0 calls XSB's py_dot(Module, Obj, Method, Ret). In janus.pl:450 the fourth argument of py_dot/4 is the
% option list of py_call/3 (janus.c:2148), here the unbound result.
stress_raises :-
    catch(test_stress:test_stress, error(E, Ctx), true),
    E == instantiation_error,
    nonvar(Ctx),
    Ctx = context(PI, _),
    PI == janus:py_call/3.

% what the file is for, by py_dot/3: Python's list of 999999 integers is numlist/3's.
stress_list :-
    N is 1 000 000,
    Max is N-1,
    py_func(stressTest, 'StressClass'(), Obj),
    py_dot(Obj, func0(N), List),
    numlist(1, Max, List2),
    List == List2.
