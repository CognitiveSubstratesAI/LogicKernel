% ORIGINAL: the write side of tests/core_text/test_var_prefix.pl (swipl-devel 18168e62): its `var_prefix_write` unit, with `rd/4`, `wr/4` and
% `round_trip/2` as the file has them, and the flag and read rows the write rows lean on.
% test/core_text/test_var_prefix_swipl.pl - VARPFX's rows. Each `tN(R)` is one row; test_var_prefix_swipl.out holds swipl 10.1.20's answers
% (`ok`, then one line per row: its name and every solution), as the test's driver prints them. A string answer is the text the row writes;
% an error is caught inside the row and answered as err(Formal); a failure is answered as the atom `failed`.

:- set_prolog_flag(test_var_prefix_q:var_prefix, ?).
:- op(250, yfx, test_var_prefix_q:(?)).
:- set_prolog_flag(test_var_prefix_u:var_prefix, '_').

err(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), R = err(E)).

rd(M, String, Term, Bindings) :-
    term_string(Term, String, [module(M), variable_names(Bindings)]).
wr(M, Term, Bindings, String) :-
    with_output_to(string(String),
                   write_term(Term, [ module(M), quoted(true), numbervars(true), variable_names(Bindings) ])).
rw(M, S0, R) :- rd(M, S0, T, B), wr(M, T, B, R).
rt(M, S0) :- rd(M, S0, T, B), wr(M, T, B, Out), rd(M, Out, T2, _), T2 =@= T.

% the flag
t0(R) :- current_prolog_flag(test_var_prefix_q:var_prefix, R).
t1(R) :- current_prolog_flag(test_var_prefix:var_prefix, R).
t2(R) :- set_prolog_flag(test_var_prefix_t:var_prefix, true), current_prolog_flag(test_var_prefix_t:var_prefix, R),
         set_prolog_flag(test_var_prefix_t:var_prefix, false).
t3(R) :- err(set_prolog_flag(test_var_prefix_t:var_prefix, a), R).
t4(R) :- err(set_prolog_flag(test_var_prefix_t:var_prefix, '.'), R).

% reading
t5(R) :- rd(test_var_prefix_q, "f(?x,?x)", T, B), R = r(T, B).
t6(R) :- rd(test_var_prefix_q, "f(Foo,_foo,foo)", T, _), R = T.
t7(R) :- rd(test_var_prefix_q, "?x=?y", T, B), R = r(T, B).
t8(R) :- rd(test_var_prefix_q, "f(?, ?-, ??)", T, _), R = T.
t9(R) :- rd(test_var_prefix_q, "a? b", T, _), R = T.
t10(R) :- rd(test_var_prefix_u, "f(_x,Y,_)", T, B), R = r(T, B).

% the round trips of the file
t11(R) :- rw(test_var_prefix_q, "f(?x,?x,Foo,_foo)", R).
t12(R) :- rw(test_var_prefix_q, "?x=?y", R).
t13(R) :- rt(test_var_prefix_q, "f(?_,?_)"), R = true.            % (a fresh variable's name differs from run to run)
t14(R) :- rw(test_var_prefix_q, "f(?,?-)", R).
t15(R) :- rw(test_var_prefix_q, "a? b", R).
t16(R) :- rw(test_var_prefix_q, "?(a,?x)", R).
t17(R) :- rw(test_var_prefix_q, "?x?(?y)", R).
t18(R) :- rw(test_var_prefix_q, "=?(?x)", R).
t19(R) :- rw(test_var_prefix_q, "'?x'", R).
t20(R) :- rw(test_var_prefix_q, "f(_foo,'_foo','Foo')", R).
t21(R) :- rw(test_var_prefix_u, "f(_x,_x,Foo)", R).
t22(R) :- rw(test_var_prefix_u, "f('_x', x)", R).
t23(R) :- rt(test_var_prefix_q, "f(?x,?x,Foo,_foo)"), rt(test_var_prefix_q, "?x?(?y)"), rt(test_var_prefix_q, "f(_foo,'_foo','Foo')"),
          rt(test_var_prefix_u, "f('_x', x)"), R = true.

% $VAR(N) and variable_names
t24(R) :- wr(test_var_prefix_q, f('$VAR'(0),'$VAR'('_'),'$VAR'('Foo'),'$VAR'('?x')), [], R).
t25(R) :- wr(test_var_prefix_u, f('$VAR'(0),'$VAR'('_'),'$VAR'('Foo')), [], R).
t26(R) :- wr(user, f('$VAR'(0),'$VAR'('?x')), [], R).
t27(R) :- wr(test_var_prefix_q, f(X,Y), ['?x'=X, 'A'=Y], R).
t28(R) :- err(wr(test_var_prefix_q, f(X), [x=X], _), R).
t29(R) :- wr(test_var_prefix_q, f(_), [], S), sub_string(S, 0, 4, _, R).
t30(R) :- wr(test_var_prefix_q, f('$VAR'(27),'$VAR'(-1)), [], R).
t31(R) :- wr(test_var_prefix_q, 'Foo'+'_a'+a, [], R).
t32(R) :- wr(test_var_prefix_q, f('?x', ?), [], R).
t33(R) :- wr(test_var_prefix_u, f('_x', '_', 'X'), [], R).
