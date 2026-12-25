% ORIGINAL: no swipl-devel counterpart (S13SEMWT). Replays the random actions recorded by packages/semweb/rnd_test.pl's
% record/1 (test_s13semwt_rnd.reply, seed 111, 400 actions, swipl 10.1.12) and writes the database that results. The
% numbers come from the file, so the result does not depend on the random generator.

semwt_replay(N, Out) :-
    rdf_random_test:replay(N),
    rdf_db:rdf_statistics(triples(T)),
    findall(P-L, semwt_sub(P, L), Sub0),
    msort(Sub0, Sub),
    findall(rdf(S, P, O, G), rdf_db:rdf(S, P, O, G), L0),
    msort(L0, All),
    open(Out, write, St),
    format(St, 'triples ~w~n', [T]),
    format(St, 'subproperty ~q~n', [Sub]),
    forall(member(X, All), format(St, '~q~n', [X])),
    close(St).

semwt_sub(P, L) :-
    member(P, [a, p1, p2, p3]),
    findall(Q, rdf_db:rdf(Q, 'http://www.w3.org/2000/01/rdf-schema#subPropertyOf', P), L0),
    sort(L0, L).
