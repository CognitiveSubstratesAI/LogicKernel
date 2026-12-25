% ORIGINAL: the rows of test/core_lang/test_s13write3_swipl.jl — no swipl-devel counterpart.
% test/core_lang/test_s13write3_swipl.pl — each `sN(R)` answers the text a write gives when the portray hook leaves a signal
% pending: writeTerm (pl-write.c) handles it before the next level is written.
:- dynamic on/1.
:- multifile portray/1.
:- dynamic portray/1.
portray(b) :- on(G), thread_self(M), thread_signal(M, G), fail.
w(G, T, R) :-
    assertz(on(G)),
    with_output_to(atom(R), catch(write_term(T, [portray(true)]), E, (write('|'), write(E)))),
    retractall(on(_)).
s1(R) :- w(write(sig), f(a,b,c), R).
s2(R) :- w(write(sig), [a,b,c], R).
s3(R) :- w(write(sig), b+c, R).
s4(R) :- w(write(sig), {b,c}, R).
s5(R) :- w(write(sig), f(b,g(b,h(c))), R).
s6(R) :- w(throw(stop), f(a,b,c), R).
s7(R) :- w(throw(stop), [a,b,c], R).
s8(R) :- w(throw(stop), [a,b|c], R).
s9(R) :- w(throw(stop), k(g(b,1),2), R).
s10(R) :- w(throw(stop), t{x:b,y:c}, R).
s11(R) :- w(write(sig), t{x:b,y:c}, R).
s12(R) :- w(throw(stop), b*c-d, R).
s13(R) :- w(throw(stop), f(a,b,c), _), with_output_to(atom(R), print(f(d,t{x:1},[e]))).
s14(R) :- w(true, f(a,b,c), R).
% write_size/4 (pl-write.c): the limits stop the write; the stream it writes to is its own.
portray(p(G)) :- call(G).
ws(T, O, R) :- ( write_size(T, W, H, O) -> term_to_atom(W-H, R) ; R = no ).
dbl(0, T, T) :- !.
dbl(N, T0, T) :- N1 is N-1, dbl(N1, f(T0,T0), T).
cnt(G, R) :- nb_setval(s13w3, 0), ( G -> A = yes ; A = no ), nb_getval(s13w3, N), term_to_atom(A-N, R).
inc :- nb_getval(s13w3, N0), N is N0+1, nb_setval(s13w3, N), fail.
s15(R) :- dbl(60, a, T), ws(T, [max_width(1000)], R).
s16(R) :- dbl(60, 'a\n', T), ws(T, [max_height(1000)], R).
s17(R) :- numlist(1, 2000, L0), findall(p(inc), member(_, L0), L), cnt(write_size(L, _, _, [portray(true),max_width(10)]), R).
s18(R) :- numlist(1, 10, L0), findall(p(inc), member(_, L0), L), cnt(write_size(L, _, _, [portray(true),max_width(200)]), R).
s19(R) :- P = (current_output(S), stream_property(S, encoding(E)), write(E)), ws(p(P), [portray(true)], R).
s20(R) :- P = (current_output(S), line_position(S, N), format("~|~t~w~5+", [N])), ws(ab-p(P), [portray(true)], R).
s21(R) :- catch(ws(p(throw(oops)), [portray(true)], R), oops, R = oops).
s22(R) :- atom_length(abc, _), length(Cs, 300), maplist(=(0'x), Cs), atom_codes(A, Cs), catch(ws([A,p(throw(oops))], [portray(true),max_width(10)], R), oops, R = oops).
s23(R) :- length(Cs, 300), maplist(=(0'x), Cs), atom_codes(A, Cs), ws(A, [max_width(299)], R1), ws(A, [max_width(300)], R2), atomic_list_concat([R1,R2], +, R).
s24(R) :- ws('a\u65E5\U0001F600b', [quoted(true)], R).
s25(R) :- with_output_to(atom(R), (write(a), ws(b, [max_width(0)], X), write(X), ws(cd, [], Y), write(Y))).
s26(R) :- ws(p((write(x), nl, write(yz))), [portray(true)], R).
s27(R) :- catch(ws(x, [spacing(no)], R), error(E, _), term_to_atom(E, R)).
s28(R) :- P = (current_output(S), stream_property(S, buffer(B)), write(B)), with_output_to(atom(R), (current_output(_), ws(p(P), [portray(true)], X), write(X))).
% write_term/2's options (pl-write.c pl_write_term3): the errors, `[]` as "not given", the last of portray and portrayed.
q(T, O, R) :- with_output_to(atom(R), catch(( write_term(T, O) -> true ; write('FAIL') ), error(E,_), ( write('E:'), writeq(E) ))).
q29(R) :- q(a, [attributes([])], R).
q30(R) :- q(a, [blobs([])], R).
q31(R) :- q('$VAR'(3), [portrayed(true),portray(false)], R).
q32(R) :- q('$VAR'(3), [portray(false),portrayed(true)], R).
q33(R) :- q('$VAR'(3), [portrayed(false),portray=true], R).
q34(R) :- q('$VAR'(3), [portray,portrayed(false)], R).
q35(R) :- q('$VAR'(3), [portray(true),numbervars(false)], R).
q36(R) :- X = f(X), with_output_to(atom(R), ( catch(write_term(X, [cycles(false)]), error(domain_error(D,_),_), true), write(D) )).
q37(R) :- q('a b', [back_quotes([])], R).
q38(R) :- q(a, [spacing([])], R).
q39(R) :- q([a,b,c,d,e,f,g,h,i,j,k,l], [max_depth(5),truncated(X)], R0), atomic_list_concat([R0,X], R).
q40(R) :- q([a,b], [max_depth(5),truncated(X)], R0), atomic_list_concat([R0,X], R).
q41(R) :- q(f(a), [truncated(true)], R).
q42(R) :- q(f(a), [truncated(foo)], R).
q43(R) :- q(f(a), [fullstop(true),nl(true)], R0), atom_length(R0, L), atom_concat(R1, '\n', R0), atomic_list_concat([R1,L], R).
q44(R) :- q(-, [fullstop(true)], R0), atom_concat(R0, end, R).
q45(R) :- q(f(X), [variable_names(['X'=X|_])], R).
q46(R) :- q('`', [quoted(true),back_quotes(symbol_char)], R).
q47(R) :- q("a`b", [quoted(true),back_quotes(string)], R).
q48(R) :- q({a,b}, [ignore_ops(true),brace_terms(true)], R).
q49(R) :- q([a,b], [no_lists(true)], R).
q50(R) :- q([a,b], [dotlists(true)], R).
q51(R) :- q('a\x1\b', [quoted(true),character_escapes_unicode(false)], R).
q52(R) :- q('a\x1\b', [quoted(true),character_escapes_unicode(true)], R).
q53(R) :- q(f(a,-1,- 1,1-2), [portable(true),spacing(next_argument)], R).
q54(R) :- q(abcdefghijklmnop, [max_text(5)], R).
q55(R) :- q(x, [portray_goal(s13w3_undefined)], R).
q56(R) :- q(x, [priority(1201)], R).
