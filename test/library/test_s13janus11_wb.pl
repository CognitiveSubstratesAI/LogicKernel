% ORIGINAL: no swipl-devel counterpart. White-box cases of library(janus) that call Python (S13JANUS11).
% Expected values come from packages/swipy/janus/janus.c and the documentation in janus.pl (the conversion table and
% the errors). swipl 10.1.20 passes all of them when it is given the two directories of its library(janus):
% swipl -p library=<home>/library/ext/swipy -p foreign=<home>/lib/<arch>
% The text Python gets from a term is read with repr(), which makes the Prolog-to-Python direction exact.

:- use_module(library(janus)).
:- use_module(library(plunit)).

repr(Value, Text) :-
    py_call(builtins:repr(Value), Text, [py_string_as(string)]).

% used by the Julia half of this test: py_call(Obj:Attr = Value), deprecated
s13janus11_setattr :-
    py_call(sys:s13janus11_attr = 5),
    py_call(sys:s13janus11_attr = 6),
    py_call(sys:s13janus11_attr, 6).

test_s13janus11 :-
    run_tests([s13janus11_to_prolog, s13janus11_to_python, s13janus11_iter, s13janus11_errors,
               s13janus11_back, s13janus11_gil]).

% used by the Julia half: a call back from Python reaches the database that called Python. The fact is of this load only.
:- dynamic s13janus11_fact/1.
s13janus11_callback :-
    py_call(janus:query_once("s13janus11_fact(X)"), D),
    get_dict('X', D, here).

% In a thread of 512 KiB of C stack 5000 levels do not fit (measured: 496 bytes a level or more). The level where the conversion stops is ours, not swipl's.
s13janrec_small(Goal, Status) :-
    thread_create(Goal, Id, [c_stack(524288)]),
    thread_join(Id, Status).

s13janrec_to_prolog :-
    s13janrec_small(py_call(eval("__import__('functools').reduce(lambda x, _: [x], range(5000), [])", py{}, py{}), _), Status),
    Status = exception(error(python_error('RecursionError', _), _)),
    s13janrec_small(py_call(int("7"), 7), true).

s13janrec_to_python :-
    numlist(1, 5000, L),
    foldl([_,A,[A]]>>true, L, [], Deep),
    s13janrec_small(py_call(len(Deep), _), Status),
    Status = exception(error(python_error('RecursionError', _), _)),
    s13janrec_small(py_call(len([a]), 1), true).

:- begin_tests(s13janus11_to_prolog).

test(int64_max, X == 9223372036854775807) :-
    py_call(int("9223372036854775807"), X).
test(int64_min, X == -9223372036854775808) :-
    py_call(int("-9223372036854775808"), X).
test(above_int64, X == 9223372036854775808) :-
    py_call(int("9223372036854775808"), X).
test(below_int64, X == -9223372036854775809) :-
    py_call(int("-9223372036854775809"), X).
test(float, X == 1.5) :-
    py_call(float("1.5"), X).
test(str_is_atom, X == hello) :-
    py_call(str(hello), X).
test(str_as_string, X == "hi") :-
    py_call(str(hi), X, [py_string_as(string)]).
test(list, X == [1,2,3]) :-
    py_call(list([1,2,3]), X).
test(dict, [A,B] == [1,x]) :-
    py_call(dict(py{a:1, b:x}), D),
    is_dict(D),
    get_dict(a, D, A),
    get_dict(b, D, B).
test(tuple, X == -(1,2,3)) :-
    py_call(tuple([1,2,3]), X).
test(empty_tuple, X == -()) :-
    py_call(tuple([]), X).
test(none, X == @(none)) :-
    py_call(builtins:list([]):clear(), X).
% 10.1.21 (packages-swipy 459af9c): an integer key that is no small integer makes the {k:v} form; -1 is a key.
test(big_int_key, X == {1180591620717411303424:a, b:1}) :-
    py_call(eval("{2**70: 'a', 'b': 1}", py{}, py{}), X).
test(big_negative_int_key, X == {-1180591620717411303424:a}) :-
    py_call(eval("{-(2**70): 'a'}", py{}, py{}), X).
test(minus_one_key, A == a) :-
    py_call(eval("{-1: 'a'}", py{}, py{}), X),
    is_dict(X),
    get_dict(-1, X, A).
% nested 50 deep, eleven times: every level entered is left again
test(nested, true) :-
    forall(between(1, 11, _),
           ( py_call(eval("__import__('functools').reduce(lambda x, _: [x], range(50), [])", py{}, py{}), X),
             X = [_] )).
test(true, X == @(true)) :-
    py_call(bool(1), X).
test(false, X == @(false)) :-
    py_call(bool(0), X).

:- end_tests(s13janus11_to_prolog).

:- begin_tests(s13janus11_to_python).

test(int64_max, T == "9223372036854775807") :-
    repr(9223372036854775807, T).
test(int64_min, T == "-9223372036854775808") :-
    repr(-9223372036854775808, T).
test(above_int64, T == "9223372036854775808") :-
    repr(9223372036854775808, T).
test(float, T == "1.5") :-
    repr(1.5, T).
test(atom, T == "'hello'") :-
    repr(hello, T).
test(string, T == "'hi'") :-
    repr("hi", T).
test(list, T == "[1, 2]") :-
    repr([1,2], T).
test(dict, T == "{'a': 1}") :-
    repr(py{a:1}, T).
test(tuple, T == "(1, 2)") :-
    repr(-(1,2), T).
test(empty_tuple, T == "()") :-
    repr(-(), T).
test(none, T == "None") :-
    repr(@(none), T).
test(true, T == "True") :-
    repr(@(true), T).

% SYNC: 11.1.3 d554b7d (test_janus.pl janus_gc:tuple_element): the references to element 1 besides the tuple's own and
% the call's are none (swipl 11.1.3: 0; 11.1.0: 1)
test(tuple_element, Extra == 0) :-
    py_call(builtins:eval("lambda t, i: __import__('sys').getrefcount(t[i]) - 2", py({})), F),
    py_call(F:'__call__'(-(x, -(y)), 1), Extra).

:- end_tests(s13janus11_to_python).

:- begin_tests(s13janus11_iter).

test(range, Xs == [0,1,2]) :-
    findall(X, py_iter(range(0,3), X), Xs).
test(empty, fail) :-
    py_iter(range(0,0), _).

:- end_tests(s13janus11_iter).

:- begin_tests(s13janus11_errors).

test(zero_division, error(python_error('ZeroDivisionError', _), _)) :-
    py_call(operator:truediv(1, 0), _).
test(value_error, error(python_error('ValueError', _), _)) :-
    py_call(int("x"), _).

:- end_tests(s13janus11_errors).

:- begin_tests(s13janus11_back).

test(query_once, [T,Y] == [@(true),42]) :-
    py_call(janus:query_once("Y is X+1", py{'X':41}), D),
    get_dict(truth, D, T),
    get_dict('Y', D, Y).
test(query_once_fails, T == @(false)) :-
    py_call(janus:query_once("fail"), D),
    get_dict(truth, D, T).
test(query_once_raises, error(python_error('PrologError', _), _)) :-
    py_call(janus:query_once("X is foo+1"), _).
% the query is run to its end inside one Python function, as in upstream's test_janus.pl (demo:bench_query_iter)
test(query_iterates, Xs == [1,2,3]) :-
    py_module(s13janus11_iterates,
              "import janus_swi as janus\n\c
               def xs():\n\c
               \s   return [d['X'] for d in janus.query('between(1,3,X)')]\n"),
    py_call(s13janus11_iterates:xs(), Xs).
test(cmd, R == @(true)) :-
    py_call(janus:cmd(user, atom, abc), R).
test(apply_once, R == 2) :-
    py_call(janus:apply_once(user, succ, 1), R).

:- end_tests(s13janus11_back).

% janus.c py_with_gil, py_gil_owner: the GIL is held while the goal runs, and by nobody after it.
:- begin_tests(s13janus11_gil).

test(goal_fails, fail) :-
    py_with_gil(fail).
test(goal_raises, error(s13janus11_ball)) :-
    py_with_gil(throw(error(s13janus11_ball, _))).
test(owner, T == Me) :-
    thread_self(Me),
    py_with_gil(py_gil_owner(T)).
test(no_owner, fail) :-
    py_with_gil(true),
    py_gil_owner(_).

:- end_tests(s13janus11_gil).
