% ORIGINAL: the rows of test/core_lang/test_arith_gc_swipl.jl — no swipl-devel counterpart.
% test/core_lang/test_arith_gc_swipl.pl — AR1-GCWALK-1's rows: a stack collection INSIDE a clause compiled under `optimise`, where the
% variables the arithmetic reads (A_VAR, A_VAR0-A_VAR2 of pl-vmi.c; pl-gc.c walk_and_mark marks them like B_VAR*) and writes first
% (A_FIRSTVAR_IS, cleared like B_FIRSTVAR) live across the collection. Each row makes a BIG integer first (an indirect cell low on the
% global stack: only a mark of the variable that holds it keeps it), a list above it (so a collected cell below slides), calls
% garbage_collect, then reads the big integer through the A_* instruction and answers r(Value, List). The .out holds the pin's
% (swipl 10.1.20, 18168e62) answers.
% UNTESTED on the kernel: written without a compile, the gate decides
% t1-t4 read Y through abs(Y) (the same value, Y > 0): `X is Y+1` would be compiled to A_ADD_FC, which has no A_VAR* operand
% (pl-comp.c compileSubClause tries compileSimpleAddition before compileArith, also under `optimise`)
:- set_prolog_flag(optimise, true).

% A_FIRSTVAR_IS (Y, X) and A_VAR (Y at a frame slot beyond the first three)
t1(R) :- t1a(0, 0, 0, R).
t1a(_, _, _, R) :- Y is 7**30, numlist(1, 4, L), garbage_collect, X is abs(Y)+1, R = r(X, L).

% A_VAR0 (Y is argument 0)
t2(R) :- Y is 7**30, numlist(1, 4, L), t2a(Y, L, R).
t2a(Y, L, R) :- garbage_collect, X is abs(Y)+1, R = r(X, L).

% A_VAR1 (Y is argument 1)
t3(R) :- Y is 7**30, numlist(1, 4, L), t3a(0, Y, L, R).
t3a(_, Y, L, R) :- garbage_collect, X is abs(Y)+1, R = r(X, L).

% A_VAR2 (Y is argument 2)
t4(R) :- Y is 7**30, numlist(1, 4, L), t4a(0, 0, Y, L, R).
t4a(_, _, Y, L, R) :- garbage_collect, X is abs(Y)+1, R = r(X, L).

% a collection BEFORE the first assignment of X (A_FIRSTVAR_IS not yet run: its slot is cleared), a comparison after it (A_LT's A_VAR)
t5(R) :- t5a(0, 0, 0, R).
t5a(_, _, _, R) :- Y is 7**30, numlist(1, 4, L), garbage_collect, X is Y*2, Y < X, garbage_collect, R = r(X, L).
