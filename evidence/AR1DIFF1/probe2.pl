min_pass(Goal, Min) :- between(1001, 1300, L), \+ \+ ( set_prolog_flag(max_integer_size, L), catch(Goal, error(resource_error(_),_), fail) ), !, Min = L.
p(Name, G) :- ( min_pass(G, M) -> true ; M = none ), format("~w ~w~n", [Name, M]).
:- initialization(main).
main :-
  set_prolog_flag(max_integer_size, 100000000),
  A is (1<<4000)*(1<<4000), B is A-1, C is 1<<4000, D is 1<<8062,
  forall(member(S,[1,63,64,65,127,128,129,200]), (Gs = (X is A>>S, integer(X)), p(shr(S), Gs))),
  p(sub1_A, (X1 is A-1, integer(X1))),
  p(sub1_B, (X2 is B-1, integer(X2))),
  p(shr1_B, (X3 is B>>1, integer(X3))),
  p(shl1_B, (X4 is B<<1, integer(X4))),
  p(shl_C64, (X5 is C<<64, integer(X5))),
  p(shl_C3999, (X5b is C<<3999, integer(X5b))),
  p(neg_B, (X6 is -B, integer(X6))),
  p(mul_CC, (X7 is C*C, integer(X7))),
  p(mul_CC_div, (X8 is (C*C) // C, integer(X8))),
  p(sub_A_A, (X9 is A-A, integer(X9))),
  p(sub_A_Aneg, (X10 is A-(-A), integer(X10))),
  p(abs_A, (X11 is abs(A), integer(X11))),
  p(A_div_2, (X12 is A//2, integer(X12))),
  p(A_div_C, (X13 is A//C, integer(X13))),
  p(A_mod_C, (X14 is A mod C, integer(X14))),
  p(msb, (X15 is msb(A), integer(X15))),
  p(gcd, (X16 is gcd(A,C), integer(X16))),
  p(plus_small_A, (X17 is A+1, integer(X17))),
  halt.
