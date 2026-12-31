% S13GOOD3 rows 12: whole small CHR programs over chr_runtime.
:- s13g2_use(chr).
:- s13g2_use(lists).
:- discontiguous row/1, row/2.

:- chr_constraint gcd/1, candidate/1, prime/1, upto/1, leq/2, fib/2, upfib/1, min_/1, num/1, sum_/1, total/1, edge/2, path/2,
   dom/2, col/1, cell/2, item/2, bag/1, count/1, tick/1, pass/2.

gcd(0) <=> true.
gcd(N) \ gcd(M) <=> 0 < N, N =< M | L is M - N, gcd(L).

upto(1) <=> true.
upto(N) <=> candidate(N), M is N - 1, upto(M).
candidate(1) <=> true.
candidate(N) <=> N > 1 | M is N - 1, prime(N), candidate(M).
prime(I) \ prime(J) <=> J mod I =:= 0 | true.

reflexivity @ leq(X, X) <=> true.
antisymmetry @ leq(X, Y), leq(Y, X) <=> X = Y.
idempotence @ leq(X, Y) \ leq(X, Y) <=> true.
transitivity @ leq(X, Y), leq(Y, Z) ==> leq(X, Z).

upfib(0) <=> fib(0, 1), fib(1, 1).
upfib(N) <=> N > 0 | M is N - 1, upfib(M), step(N).
step(N) :- N > 1, !, A is N - 1, B is N - 2, mk(A, B, N).
step(_).
mk(_, _, N) :- tick(N).
fib(A, V1), fib(B, V2) \ tick(N) <=> A =:= N - 1, B =:= N - 2 | V is V1 + V2, fib(N, V).

min_(N) \ min_(M) <=> N =< M | true.

num(X), sum_(S0) <=> S is S0 + X | sum_(S).

edge(X, Y) ==> path(X, Y).
path(X, Y), edge(Y, Z) ==> X \== Z | path(X, Z).
path(X, Y) \ path(X, Y) <=> true.

dom(_, []) <=> fail.
dom(X, [V]) <=> X = V.
dom(X, L) <=> nonvar(X) | memberchk(X, L).
dom(X, L1), dom(X, L2) <=> intersection(L1, L2, L) | dom(X, L).

col(a), col(b) <=> col(c).

item(K, V) \ item(K, W) <=> V \== W | fail.
bag(X), count(N0) <=> nonvar(X), N is N0 + 1 | count(N).

pass(N, A) <=> N > 0 | M is N - 1, B is A + N, pass(M, B).

store(L) :- findall(C, current_chr_constraint(_:C), L0), msort(L0, L).

row((gcd(12), gcd(18), store(L)), L).
row((gcd(1071), gcd(462), store(L)), L).
row((gcd(7), gcd(5), store(L)), L).
row((gcd(100), store(L)), L).
row((upto(20), store(L)), L).
row((upto(50), store(L0), length(L0, N)), N).
row((candidate(10), store(L)), L).
row((prime(3), prime(9), prime(7), prime(14), store(L)), L).
row((leq(A, B), leq(B, C), leq(C, A), store(L)), A-B-C-L).
row((leq(A, B), leq(B, C), store(L0), length(L0, N)), N).
row((leq(A, B), leq(B, A), store(L)), A-B-L).
row((leq(a, b), leq(b, c), leq(c, d), store(L)), L).
row((leq(X, Y), X = Y, store(L)), L).
row((leq(X, Y), leq(Y, Z), X = Z, store(L)), L).
row((leq(X, 1), leq(1, X), store(L)), X-L).
row((upfib(10), store(L0), member(fib(10, V), L0)), V).
row((upfib(15), findall(V, current_chr_constraint(_:fib(15, V)), L)), L).
row((min_(5), min_(3), min_(9), min_(4), store(L)), L).
row((sum_(0), num(1), num(2), num(3), store(L)), L).
row((num(10), num(20), sum_(5), store(L)), L).
row((edge(a, b), edge(b, c), edge(c, d), findall(X-Y, current_chr_constraint(_:path(X, Y)), P0), msort(P0, P)), P).
row((edge(a, b), edge(b, a), store(L)), L).
row((dom(X, [1,2,3]), dom(X, [2,3,4]), dom(X, [3,9])), X).
row((dom(X, [1,2]), dom(X, [3,4])), X).
row((dom(X, [r,g,b]), dom(X, [g,b,y]), store(L)), X-L).
row((dom(X, [a,b,c]), X = b, store(L)), X-L).
row((dom(X, [a,b,c]), X = z), X).
row((col(a), col(a), col(b), store(L)), L).
row((item(k, 1), item(k, 1), store(L)), L).
row((item(k, 1), item(k, 2)), x).
row((count(0), bag(x), bag(y), bag(z), store(L)), L).
row((count(0), bag(X), store(L0), X = v, store(L1)), L0-L1).
row((pass(100, 0), store(L)), L).
row((member(N, [6, 4]), gcd(12), gcd(N), store(L)), N-L).
row((member(N, [1, 2, 3]), num(N), sum_(0), store(L), N >= 2), N-L).
row((gcd(6), !, fail ; store(L)), L).
row((catch((gcd(6), throw(x)), x, true), store(L)), L).
row((leq(A, B), current_chr_constraint(_:leq(P, Q)), P == A, Q == B), ok).
row((current_chr_constraint(C), true), C).
row((upto(10), current_chr_constraint(user:prime(P))), P).
row((gcd(9), chr_show_store(user))).
row((leq(a, b), leq(c, d), chr_show_store(user))).
row(chr_show_store(user)).
row((once(chr_leash(none)), chr_trace, gcd(4), gcd(2), chr_notrace, once(chr_leash(default)), store(L)), L).
row(once(chr_leash(all))).
row(once(chr_leash([call,exit]))).
row(once(chr_leash(-all))).
row((once(chr_leash(all)), once(chr_leash(default)))).
row((chr_leash(all), chr_notrace)).
row((chr_leash(nosuch))).
row((chr_leash(none))).
row((chr_trace, chr_notrace, gcd(10), gcd(4), store(L)), L).
row((leq(X, Y), copy_term(X-Y, C, G)), C-G).
row((leq(X, y), frozen(X, G)), G).
row((leq(X, Y), term_attvars(X-Y, Vs), length(Vs, N)), N).
row((dom(X, [1,2]), attvar(X)), x).
row((gcd(X), X = 4, store(L)), L).
row((num(N), sum_(1), N = 4, store(L)), L).
