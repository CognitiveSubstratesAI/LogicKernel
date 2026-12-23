% evidence/WAM2/hook_probe_rows.pl -- WAM2D: the rows of test_wam2_swipl.jl "b_throw's rewrite loop", in the test driver's format
% (_R_DRIVER of test/core_lang/rules_common.jl), run on swipl 10.1.20 (the pin 18168e629eab's release). The hook rewrites foo(X) to
% w(foo(X)), w(X) to w(w(X)) (reached only if the loop offered a ball twice) and error(F, _) to error(F, rewritten).
% Run: swipl -q -g main -t halt hook_probe_rows.pl > hook_probe_rows.out 2>&1
:- style_check(-singleton).
:- style_check(-no_effect).
r(G) :- ( catch(call_cleanup(G, Det = true), E, (rx(E), fail)),
          ( Det == true -> D = det ; D = nondet ),
          ( cyclic_term(G) -> write(cyclic) ; write_canonical(G) ), write(' '), write(D), nl,
          fail ; true ), write(end), nl.
rx(error(F, _)) :- !, write_canonical(exception(F)), write(' det'), nl.
rx(E) :- write_canonical(exception(E)), write(' det'), nl.
:- multifile prolog:prolog_exception_hook/5.
:- dynamic prolog:prolog_exception_hook/5.
prolog:prolog_exception_hook(foo(X), w(foo(X)), _, _, _).
prolog:prolog_exception_hook(w(X), w(w(X)), _, _, _).
prolog:prolog_exception_hook(error(F, _), error(F, rewritten), _, _, _).
t1(B) :- catch(throw(foo(x)), B, true).
t2(B) :- catch(throw(error(type_error(a, b), c)), B, true).
t3(B) :- catch(throw(error(resource_error(memory), c)), B, true).
t4(B) :- catch(throw(error(resource_error(_), c)), B, true).
t5 :- throw(foo(x)).
t6(B) :- catch(catch(throw(foo(x)), foo(_), fail), B, true).
main :- r(t1(_)), r(t2(_)), r(t3(_)), r(t4(_)), r(t5), r(t6(_)).
