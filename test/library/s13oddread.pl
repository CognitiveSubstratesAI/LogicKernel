% ORIGINAL: the program of test/library/test_s13oddread_*_swipl.jl — no swipl-devel counterpart. It runs the same in
% swipl and in the kernel; the rows are s13oddread_rows_*.pl (s13oddread_gen.py wrote them). row_line(I, Line): Line is
% the answer of row I as one ASCII atom, made by a walk over the term (no writer), except where the row tests the writer.
:- set_prolog_flag(double_quotes, codes).
% the digit groups of ~D and ~:d are en_US's whatever the environment says (C.UTF-8 has none)
:- locale_create(L, 'C', [decimal_point('.'), thousands_sep(','), grouping([repeat(3)])]), set_locale(L).
:- multifile portray/1.
:- dynamic portray/1.
portray(pfoo) :- write('<pfoo>').
portray(pp(X)) :- write(portrayed), write_term(X, [portray(true)]).
portray(pfail) :- fail.
:- op(200, xfy, s13ops:(++>)).
:- op(700, xfx, s13ops:(===>)).
:- op(300, fy, s13ops:(neg)).
:- op(400, yf, s13ops:(!)).
:- op(0, yfx, s13ops:(+)).

row_line(I, Line) :-
    row(I, R),
    ( catch(answer(R, Cs), E, caught(E, Cs)) -> true ; Cs = "failed" ),
    number_codes(I, Ic),
    app(Ic, [32|Cs], All),
    atom_codes(Line, All).

caught(E, Cs) :- walk_top(E, C0), app("uncaught ", C0, Cs).

% read rows: Env is a list of f(Flag, Value) and o(Priority, Type, Name)
answer(rd(Env, Text), Cs) :-
    enter(Env, Undo),
    open_string(Text, S),
    read_one(S, C1),
    read_one(S, C2),
    close(S),
    leave(Undo),
    app(C1, [32,59,32|C2], Cs).
answer(wr(Opts, T), Cs) :- out(write_term(T, Opts), Cs).
answer(wp(P, T), Cs) :- out(wpred(P, T), Cs).
answer(cy(Opts, V, T), Cs) :- V = T, out(write_term(V, Opts), Cs).
answer(at(Opts, V, T, A), Cs) :- put_attr(V, s13m, A), out(write_term(T, Opts), Cs).
answer(fm(F, A), Cs) :- out(format(F, A), Cs).

s13g(T, _) :- write(g(T)).
wpred(write, T) :- write(T).
wpred(print, T) :- print(T).
wpred(writeq, T) :- writeq(T).
wpred(write_canonical, T) :- write_canonical(T).

out(Goal, Cs) :-
    with_output_to(codes(C0), catch(Goal, E, true)),
    norm(C0, C1),
    esc(C1, C2),
    ( var(E) -> Cs = C2 ; walk_top(E, Ec), app(C2, [32,33,32|Ec], Cs) ).

enter([], []).
enter([f(F, V)|Es], [U|Us]) :- !,
    ( current_prolog_flag(F, Old) -> U = f(F, Old) ; U = none ),
    catch(set_prolog_flag(F, V), _, true),
    enter(Es, Us).
enter([o(P, T, N)|Es], [o(0, T, N)|Us]) :-
    catch(op(P, T, N), _, true),
    enter(Es, Us).

leave([]).
leave([U|Us]) :- leave(Us), leave1(U).
leave1(none).
leave1(f(F, V)) :- catch(set_prolog_flag(F, V), _, true).
leave1(o(P, T, N)) :- catch(op(P, T, N), _, true).

read_one(S, Cs) :-
    catch(( read_term(S, T, [variable_names(Vn), singletons(Sn), subterm_positions(P), syntax_errors(error)]),
            walk_top(r(T, Vn, Sn, P), Cs) ),
          E,
          ( walk_top(E, C0), app("E ", C0, Cs) )).

walk_top(T, Cs) :-
    ( acyclic_term(T) -> term_variables(T, Vs), walk(T, Vs, Cs, []) ; Cs = "cyclic" ).

walk(T, Vs) --> { var(T) }, !, { vindex(Vs, T, 1, N), number_codes(N, C) }, "_", emit(C).
walk(T, _) --> { atom(T) }, !, "'", { atom_codes(T, C0), esc(C0, C) }, emit(C), "'".
walk(T, _) --> { T == [] }, !, "nil".
walk(T, _) --> { integer(T) }, !, { number_codes(T, C) }, "i", emit(C).
walk(T, _) --> { float(T) }, !, { number_codes(T, C) }, "f", emit(C).
walk(T, _) --> { rational(T) }, !, { rational(T, N, D), number_codes(N, Nc), number_codes(D, Dc) }, "r", emit(Nc), "/", emit(Dc).
walk(T, _) --> { string(T) }, !, "\"", { string_codes(T, C0), esc(C0, C) }, emit(C), "\"".
walk(T, Vs) --> { is_dict(T) }, !, { dict_pairs(T, Tag, Ps) }, "dict(", walk(Tag, Vs), ",", walk(Ps, Vs), ")".
walk(T, Vs) --> { compound(T) }, !,
    { compound_name_arguments(T, N, As), atom_codes_any(N, C0), esc(C0, C) },
    emit(C), "(", args(As, Vs), ")".
walk(_, _) --> "blob".

args([], _) --> [].
args([A|As], Vs) --> walk(A, Vs), args1(As, Vs).
args1([], _) --> [].
args1([A|As], Vs) --> ",", walk(A, Vs), args1(As, Vs).

atom_codes_any(N, C) :- ( atom(N) -> atom_codes(N, C) ; C = "[]" ).

emit([]) --> [].
emit([C|Cs]) --> [C], emit(Cs).

vindex([V|Vs], T, N0, N) :- ( V == T -> N = N0 ; N1 is N0+1, vindex(Vs, T, N1, N) ).

esc([], []).
esc([C|Cs], Out) :-
    ( C >= 32, C =< 126, C =\= 92 -> Out = [C|T]
    ; number_codes(C, N), app([92|N], [92|T], Out)
    ),
    esc(Cs, T).

% variable names of the writer: _123, _G123, _L123 become _#
norm([], []).
norm([0'_|Cs], [0'_, 0'#|T]) :- var_digits(Cs, R), !, norm(R, T).
norm([C|Cs], [C|T]) :- norm(Cs, T).
var_digits([C|Cs], R) :- ( C == 0'G ; C == 0'L ), !, digits1(Cs, R).
var_digits(Cs, R) :- digits1(Cs, R).
digits1([C|Cs], R) :- digit(C), digits(Cs, R).
digits([C|Cs], R) :- digit(C), !, digits(Cs, R).
digits(R, R).
digit(C) :- C >= 0'0, C =< 0'9.

app([], L, L).
app([H|T], L, [H|R]) :- app(T, L, R).

% the swipl side: print every line, a number on stderr every 100 rows
main(From) :-
    rows(N),
    forall(between(From, N, I),
           ( ( 0 =:= I mod 100 -> write(user_error, I), nl(user_error) ; true ),
             row_line(I, L), write(L), nl )).
