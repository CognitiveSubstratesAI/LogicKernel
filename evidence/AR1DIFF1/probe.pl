min_pass(Goal, Min) :- between(1001, 1300, L), \+ \+ ( set_prolog_flag(max_integer_size, L), catch(( call(Goal) -> true ; true ), E, (E = error(resource_error(_),_) -> fail ; true)) ), !, Min = L.
p(Name, G) :- ( min_pass(G, M) -> true ; M = none ), format("~w ~w~n", [Name, M]).
:- initialization(main).
main :-
  A = ((1<<4000)*(1<<4000)),
  p(mul, (X is A, integer(X))),
  p(sub1, (X1 is A-1, integer(X1))),
  p(add1, (X2 is A+1, integer(X2))),
  p(shr1, (X3 is A>>1, integer(X3))),
  p(shr63, (X4 is A>>63, integer(X4))),
  p(shr64, (X5 is A>>64, integer(X5))),
  p(shr65, (X6 is A>>65, integer(X6))),
  p(shr128, (X7 is A>>128, integer(X7))),
  p(neg, (X8 is -A, integer(X8))),
  p(shl1_A, (X9 is (A>>64)<<1, integer(X9))),
  p(sub1_small, (Y1 is (A>>64)-1, integer(Y1))),
  p(a64sub, (Y2 is A - (1<<4000), integer(Y2))),
  p(sub_big_small, (Y3 is (1<<4000) - A, integer(Y3))),
  halt.
