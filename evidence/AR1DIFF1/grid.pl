min_pass(Goal, Min) :- between(1001, 1400, L), \+ \+ ( set_prolog_flag(max_integer_size, L), catch(Goal, error(resource_error(_),_), fail) ), !, Min = L.
min_pass(_, none).
limbs(0, 0) :- !.
limbs(X, N) :- A is abs(X), M is msb(A), N is (M+1+63)//64.
% formula: allocation limbs (or 0 for none)
alloc(+, A, B, N) :- limbs(A,UA), limbs(B,UB), N is max(UA,UB)+1.
alloc(-, A, B, N) :- alloc(+, A, B, N).
alloc(*, A, B, N) :- limbs(A,UA), limbs(B,UB), ( (A =:= 0 ; B =:= 0) -> N = 0 ; N is UA+UB ).
alloc(<<, A, S, N) :- ( A =:= 0 -> N = 0 ; S >= 0 -> limbs(A,UA), N is UA + S//64 + 1 ; S1 is -S, alloc(>>, A, S1, N) ).
alloc(>>, A, S, N) :- ( A =:= 0 -> N = 0 ; S >= 0 -> limbs(A,UA), W is UA - S//64, ( W > 0 -> N is W+1 ; N = 0 ) ; S1 is -S, alloc(<<, A, S1, N) ).
want(N, W) :- ( N =< 125 -> W = 1001 ; N*8 > 1400 -> W = none ; W is N*8 ).
desc(X, D) :- ( X =:= 0 -> D = zero ; A is abs(X), M is msb(A), S is sign(X), L is A /\ 1, D = d(S,M,L) ).
:- initialization(main).
main :-
  set_prolog_flag(max_integer_size, 100000000),
  Vals = [0, 1, -1, 7, 4611686018427387904, -4611686018427387904, 9223372036854775807, 18446744073709551616],
  findall(V, (member(B,[3999,4000,7998,7999,8000,8001,8062,8063,8064,8065,4032,4033,3968]), member(Sg,[1,-1]), member(Off,[0,-1,1]), V is Sg*((1<<B)+Off)), Bigs),
  append(Vals, Bigs, All),
  Ops = [+,-,*],
  forall(( member(Op,Ops), member(A,All), member(B,All) ),
         ( G =.. [Op,A,B], T = (X is G, integer(X)),
           alloc(Op,A,B,N), want(N,W), min_pass(T,M), set_prolog_flag(max_integer_size, 100000000),
           ( W == M -> true ; (desc(A,DA),desc(B,DB),format("MISMATCH ~w ~w ~w formula ~w swipl ~w~n", [Op,DA,DB,W,M])) ) )),
  Shifts = [0,1,2,63,64,65,127,128,129,3999,4000,-1,-64,-65,-128,-4000],
  forall(( member(Op,[<<,>>]), member(A,All), member(S,Shifts) ),
         ( G =.. [Op,A,S], T = (X is G, integer(X)),
           alloc(Op,A,S,N), want(N,W), min_pass(T,M), set_prolog_flag(max_integer_size, 100000000),
           ( W == M -> true ; (desc(A,DA),format("MISMATCH ~w ~w ~w formula ~w swipl ~w~n", [Op,DA,S,W,M])) ) )),
  format("done~n"), halt.
