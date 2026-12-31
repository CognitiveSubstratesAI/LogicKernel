% ORIGINAL: writes s13oddtop_msg_terms.pl (a term for every message head of boot/messages.pl, with ordinary and with
% unusual arguments) and, with `run`, the lines of s13oddtop_msg_rows.pl on swipl.
% Usage: swipl -f none -F none -q s13oddtop_msg_gen.pl -- terms | run
% The .out file of `run` is then normalised as test_s13oddtop_7_swipl.jl normalises: the home directory of swipl to <home>,
% the user's to <userhome>, a variable `_123` to `_N`, an address to `0xN`. Two runs compared after that.
:- initialization(main, main).

main([terms]) :-
    current_prolog_flag(home, Home), atom_concat(Home, '/boot/messages.pl', File),
    setup_call_cleanup(open(File, read, In), heads(In, Heads), close(In)),
    findall(Name-Term, variant_term(Heads, Name, Term), Pairs0),
    list_to_set(Pairs0, Pairs),
    setup_call_cleanup(
        open('s13oddtop_msg_terms.pl', write, Out),
        ( format(Out, "% ORIGINAL: written by s13oddtop_msg_gen.pl from boot/messages.pl.~n", []),
          forall(nth1(N, Pairs, Name-Term),
                 format(Out, "~W.~n", [msg_term(N, Name, Term), [quoted(true), numbervars(true)]])) ),
        close(Out)).
main([run]) :-
    consult(s13oddtop_msg_terms), consult(s13oddtop_msg_rows),
    forall(msg_term(N, _, _), (msg_line(N, L), writeln(L))).

heads(In, Heads) :-
    read_term(In, T, [module('$messages'), syntax_errors(dec10)]),
    (   T == end_of_file
    ->  Heads = []
    ;   T = (:- op(P, Ty, Nm)) -> '$messages':op(P, Ty, Nm), heads(In, Heads)
    ;   head(T, Kind, A) -> Heads = [Kind-A|Rest], heads(In, Rest)
    ;   heads(In, Heads)
    ).

head((H0 --> _), Kind, A) :- !,
    ( nonvar(H0), H0 = (H, _) -> true ; H = H0 ),
    nonvar(H), H =.. [Kind, A|_], kind(Kind).

kind(translate_message).
kind(translate_message2).
kind(prolog_message).
kind(iso_message).
kind(swi_message).
kind(syntax_error).
kind(unwind_message).
kind(query_result).

wrap(translate_message, M, M).
wrap(translate_message2, M, M).
wrap(prolog_message, M, M).
wrap(iso_message, F, error(F, _)).
wrap(swi_message, F, error(F, _)).
wrap(syntax_error, E, error(syntax_error(E), _)).
wrap(unwind_message, U, unwind(U)).
wrap(query_result, R, query_result(R)).

variant_term(Heads, Kind, Term) :-
    member(Kind-A, Heads),
    nonvar(A),
    member(V, [1, 2, 3, 4]),
    copy_term(A, A1),
    term_variables(A1, Vs),
    fill(V, Vs, 0),
    wrap(Kind, A1, Term).

pool(1, [foo, bar/2, user:baz/1, [a, b], "text", 3, x, 'a b']).
pool(2, [3, foo, 'A b'(_, _), [], -1, "s", a/0, 1.5]).
pool(3, [_, _, _, _, _, _, _, _]).
pool(4, [f(X, X, 'B'), '$VAR'(1), [x|_], 123456789012345678901234567890, {a}, 'x\ny', - 1, (a:-b)]) :- X = _.

fill(_, [], _).
fill(V, [X|Xs], I) :-
    pool(V, P), K is I mod 8, nth0(K, P, E), copy_term(E, X),
    I1 is I + 1, fill(V, Xs, I1).
