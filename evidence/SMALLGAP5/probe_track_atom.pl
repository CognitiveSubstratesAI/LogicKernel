% SMALLGAP5 probe (swipl 10.1.20): the O_DEBUG_ATOMGC-only predicate $track_atom/2 (pl-atom.c, BeginPredDefs) is
% not defined in a release build; neither is the C-only static_assert / pthread key visible from Prolog.
:- initialization(main, main).
main :-
    ( catch(current_predicate(system:'$track_atom'/2), _, fail) -> T = yes ; T = no ),
    format("track_atom_current=~w~n", [T]),
    ( predicate_property(system:'$track_atom'(_,_), defined) -> P = yes ; P = no ),
    format("track_atom_defined=~w~n", [P]),
    catch(call('$track_atom'(x, [])), error(E, _), true),
    format("track_atom_call=~q~n", [E]).
