% REMGAP2 probe: the predicate-name markers ($alias_stream/2, $stream_property/2, $stream_properties/2, $streams_properties/2).
r(G, R) :- catch(( call(G) -> R = true ; R = false ), error(F, _), R = error(F)).
:- initialization(main).
main :-
    forall(member(Id-G, [
        a1-( '$alias_stream'(user_input, S), is_stream(S) ),
        a2-( '$alias_stream'(nonesuch_alias, _) ),
        a3-( '$alias_stream'(1, _) ),
        a4-( '$alias_stream'(_, _) ),
        a5-( '$alias_stream'(user_output, S), stream_property(S, alias(user_output)) ),
        p1-( '$stream_property'(user_input, mode(M)), M == read ),
        p2-( '$stream_property'(user_input, mode(write)) ),
        p3-( '$stream_property'(user_input, nonesuch_prop) ),
        p4-( '$stream_property'(nonesuch_stream, mode(_)) ),
        l1-( '$stream_properties'(user_input, L), memberchk(mode(read), L), memberchk(alias(user_input), L) ),
        l2-( '$stream_properties'(nonesuch_stream, _) ),
        s1-( '$streams_properties'(mode(read), Ps), memberchk(_-mode(read), Ps) ),
        s2-( '$streams_properties'(alias(user_error), Ps), length(Ps, 1) ),
        s3-( '$streams_properties'(nonesuch_prop, _) )
      ]),
      ( r(G, R), format("~w ~q~n", [Id, R]) )),
    main2,
    halt.

% the atom-property rows and the property-name rows the kernel test checks (test_remgap2.jl, tg-marker rows)
main2 :-
    forall(member(Id-G, [
        q1-( '$stream_property'(user_input, input) ),
        q2-( '$stream_property'(user_output, input) ),
        q3-( '$stream_property'(user_output, output) ),
        q4-( '$stream_property'(nonesuch_stream, input) ),
        n1-( '$stream_properties'(user_input, L), forall(member(N, [input, mode, alias, type, eof_action, buffer]), ( member(P, L), functor(P, N, _) )) ),
        n2-( '$stream_properties'(user_input, L), \+ ( member(P, L), functor(P, output, 0) ) )
      ]),
      ( r(G, R), format("~w ~q~n", [Id, R]) )).
