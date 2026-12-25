% ORIGINAL: the oracle program of test_s13sslt_wb.jl. Run by swipl 10.1.20 with its ssl4pl.so:
%   swipl -q -f none -F none -p foreign=$B -p library=$P test_s13sslt_swipl.pl DIR
% where B = build/packages/ssl and P = packages/ssl of swipl-devel; its output is test_s13sslt_swipl.out.
% DIR holds leaf.crt, ca.crt, leaf.pub and ca.crl, made with openssl as test_s13sslt_wb.jl makes them. None is kept
% in the tree: the rows of the .out that depend on the certificate are of an earlier set of files, and the test
% replaces them by what openssl prints for its own.
:- use_module(library(ssl)).
:- use_module(library(base64)).

row(Name, Goal, Result) :-
    (   catch(findall(Result, Goal, L), error(E, _), L = ex(E)) -> true ; L = failed ),
    format("~w ~q~n", [Name, L]).

file(Dir, F, Path) :- atomic_list_concat([Dir, F], /, Path).
with(Dir, F, S, Goal) :-
    file(Dir, F, P),
    setup_call_cleanup(open(P, read, S, [type(binary)]), Goal, close(S)).
cert(Dir, F, C) :- with(Dir, F, S, load_certificate(S, C)).

:- initialization(main, main).

main([Dir]) :-
    cert(Dir, 'leaf.crt', Leaf),
    cert(Dir, 'ca.crt', CA),
    forall(member(N, [subject, issuer, not_before, not_after, version, serial, public_key,
                      crls, sans, signature, signature_algorithm, hash, to_be_signed]),
           ( T =.. [N, V], row(N, certificate_field(Leaf, T), V) )),
    row(ca_sans, certificate_field(CA, sans(V1)), V1),
    row(ca_crls, certificate_field(CA, crls(V2)), V2),
    row(enum, (certificate_field(Leaf, F), functor(F, FN, _)), FN),
    row(no_field, certificate_field(Leaf, colour(V3)), V3),
    row(bad_field, certificate_field(Leaf, subject), x),
    row(bad_arity, certificate_field(Leaf, f(_, _)), x),
    row(not_cert, certificate_field(foo, serial(V4)), V4),
    row(issued, verify_certificate_issuer(Leaf, CA), yes),
    row(not_issued, verify_certificate_issuer(CA, Leaf), yes),
    row(issued_not_cert, verify_certificate_issuer(Leaf, 1), yes),
    cert(Dir, 'leaf.crt', Leaf2),
    row(same, same_certificate(Leaf, Leaf2), yes),
    row(not_same, same_certificate(Leaf, CA), yes),
    row(same_not_cert, same_certificate(a, CA), yes),
    row(public_key, with(Dir, 'leaf.pub', S1, load_public_key(S1, K1)), K1),
    row(public_bad, with(Dir, 'leaf.crt', S6, load_public_key(S6, K6)), K6),
    row(crl, with(Dir, 'ca.crl', S7, load_crl(S7, C7)), C7),
    row(crl_bad, with(Dir, 'leaf.crt', S8, load_crl(S8, C8)), C8),
    row(written, ( with_output_to(string(W), (current_output(O), write_certificate(O, Leaf, []))),
                   file(Dir, 'leaf.crt', LP), read_file_to_string(LP, W2, []), (W == W2 -> R9 = equal ; R9 = differs) ), R9),
    row(write_not_cert, write_certificate(user_output, foo, []), yes).
