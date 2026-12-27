% ORIGINAL: the rows of test/files/test_iri_open_swipl.jl — no swipl-devel counterpart.
% test/files/test_iri_open_swipl.pl — open/3,4, consult/1 and load_files/2 on an IRI (pl-file.c openStream, iri_hook IRI_OPEN):
% `'$iri':iri_hook/4` calls the handler a program registers with `iri_scheme_handler/2` (the clause register_iri_scheme/3 as a
% directive makes, boot/iri.pl). Each `tN(R)` is one row, run in order (the later rows read what the handler saw).
% Answers: yes(Value) | no | ex(Formal) | ball(Ball). Pinned from swipl 10.1.20 (the pin's build).
% UNVERIFIED on the kernel: gate decides
:- multifile '$iri':iri_scheme_handler/2.
:- dynamic '$iri':iri_scheme_handler/2.
'$iri':iri_scheme_handler(foo, user:h).
:- dynamic seen/2, tmp/1.
h(Action, IRI, R) :- describe(Action, D), assertz(seen(D, IRI)), r(Action, IRI, R).
describe(open(M, []), open(M, none)) :- !.
describe(open(M, [alias(A)]), open(M, alias(A))) :- !.
describe(open(M, [type(Ty)]), open(M, type(Ty))) :- !.
describe(open(M, _), open(M, other)) :- !.
describe(A, A).
has(IRI, S) :- sub_string(IRI, _, _, _, S).
r(open(Mode, _), IRI, R) :- !, o(Mode, IRI, R).
r(access(directory), _, false) :- !.
r(access(_), IRI, R) :- ( has(IRI, ".pl") -> R = true ; R = false ).
r(time, _, 1.0).
r(size, _, 1).
o(_, IRI, _) :- has(IRI, "fail"), !, fail.
o(_, IRI, _) :- has(IRI, "boom"), !, throw(oops).
o(_, IRI, R) :- has(IRI, "bad"), !, R = abc.
o(_, IRI, R) :- has(IRI, "int"), !, R = 7.
o(_, IRI, _) :- has(IRI, "unbound"), !.
o(_, IRI, R) :- has(IRI, "output"), !, current_output(R).
o(read, IRI, S) :- has(IRI, "consult"), !, open_string("p13iri(a). p13iri(b).\n", S).
o(read, _, S) :- !, open_string("hello. world.\n", S).
o(_, _, S) :- tmp_file(iri, F), open(F, write, S), assertz(tmp(F)).
plain(F0, F) :- ( nonvar(F0), F0 = existence_error(K, C), atom(C) -> atom_string(C, S), F = existence_error(K, S) ; F = F0 ).
ans(G, V, R) :- catch(( G -> R = yes(V) ; R = no ), E, ( E = error(F0, _) -> plain(F0, F), R = ex(F) ; R = ball(E) )).
nth(1, [X|_], X) :- !.
nth(N, [_|T], X) :- N > 1, N1 is N-1, nth(N1, T, X).
sn(N, R) :- findall(A-I, seen(A, I), L), ( nth(N, L, X) -> R = X ; R = none ).
t1(R) :- ans((open('foo://x', read, S), read(S, T), close(S)), T, R).
t2(R) :- ans((open('foo://x', read, S, [alias(iri_a)]), read(iri_a, T), close(S)), T, R).
t3(R) :- ans((open('foo://w', write, S), write(S, abc), write(S, '.\n'), close(S), tmp(F), open(F, read, In), read(In, T), close(In)), T, R).
t4(R) :- ans((open('foo://ap', append, S, [type(text)]), close(S)), x, R).
t5(R) :- ans(open('foo://fail', read, _), x, R).
t6(R) :- ans(open('foo://boom', read, _), x, R).
t7(R) :- ans(open('foo://bad', read, _), x, R).
t8(R) :- ans(open('foo://int', read, _), x, R).
t9(R) :- ans(open('foo://unbound', read, _), x, R).
t10(R) :- ans(open('bar://x', read, _), x, R).
t11(R) :- ans((open('foo://x', read, S), stream_property(S, file_name(N)), atom_string(N, Str), close(S)), Str, R).
t12(R) :- ans((open('foo://x', read, S, [type(binary)]), get_byte(S, B), stream_property(S, type(Ty)), close(S)), B-Ty, R).
t13(R) :- ans(open('foo://output', read, _), x, R).
t14(R) :- sn(1, R).
t15(R) :- sn(2, R).
t16(R) :- sn(3, R).
t17(R) :- sn(4, R).
t18(R) :- sn(5, R).
t19(R) :- ans((consult('foo://consult.pl'), findall(X, p13iri(X), L), length(L, Len), L = [First|_]), Len-First, R).
t20(R) :- ans((load_files('foo://consult2.pl', []), findall(X, p13iri(X), L), length(L, Len)), Len, R).
t21(R) :- ans(consult('foo://nothing'), x, R).
