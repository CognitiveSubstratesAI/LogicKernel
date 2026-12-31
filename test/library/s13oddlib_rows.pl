% The program of the test_s13oddlib_*_swipl.jl files (ORIGINAL, no upstream counterpart): the exported predicates of the
% libraries and of the packages with C code, called with the pool of s13oddargs_rows.pl (extended here), one program on
% both sides. s13oddlib_gen.pl wrote the rows of each chunk (s13oddlib_data_K.pl, lrow/5) and the .out files.
:- multifile mk/3.
:- ensure_loaded(s13oddargs_rows).
:- dynamic s13ol_r/5, s13ol_c/2, s13ol_dir/1, lrow/5.
:- prolog_load_context(directory, D), assertz(s13ol_dir(D)).

s13ol_c(a, 1).
s13ol_c(f(X, Y), Z) :- s13ol_c(X, Y), Z = "s".

% CLOSURES for the arguments a predicate calls (meta_predicate 0-9, // and ^).
closures([c_true, c_fail, c_foo, c_yall, c_eq, c_throw]).
mk(c_true, _, true).
mk(c_fail, _, fail).
mk(c_foo, _, foo).
mk(c_yall, _, G) :- G = '>>'([X], X = 1).
mk(c_eq, _, =(a)).
mk(c_throw, _, throw(e)).

% USABLE VALUES of one library or package, so that some rows reach past the argument checks.
mk(l123, _, [3, 1, 2]).
mk(sorted, _, [1, 2, 3]).
mk(pairs, _, [k-1, k-2, j-3]).
mk(nested, _, [[a, b], [c]]).
mk(assoc, _, t(k, v, <, t, t)).
mk(rb, _, t(Nil, black(Nil, k, v, Nil))) :- Nil = black('', _, _, '').
mk(ug, _, [1-[2], 2-[3], 3-[]]).
mk(edges, _, [1-2, 2-3]).
mk(heap, _, heap(2, t(1, a, [t(2, b, [])]))).
mk(opts, _, [a(1), b(2), a(3)]).
mk(optterm, _, a(_)).
mk(dict, _, D) :- atom_to_term('_{a:1,b:"x"}', D, _).
mk(dicts, _, D) :- atom_to_term('[t{id:1,n:a},t{id:2}]', D, _).
mk(term, _, f(X, g(Y, X), Y)).
mk(var_n, _, f('$VAR'(0), '$VAR'(3))).
mk(date, _, date(2024, 3, 5)).
mk(isotime, _, '2024-03-05T10:20:30Z').
mk(url, _, 'http://user@example.com:80/p%20q?x=1&y=2#frag').
mk(octets, _, [195, 169, 226, 130, 172]).
mk(b64, _, 'aGVsbG8=').
mk(word, _, caresses).
mk(word2, _, 'Running, Thompson and the c\u00e9l\u00e8bres flies').
mk(codes, _, Cs) :- atom_codes('12.5e3 abc_D x\n', Cs).
mk(optspec, _, [[opt(n), type(integer), default(1), shortflags([n]), longflags([num]), help('a number')]]).
mk(csvcodes, _, Cs) :- atom_codes('a,b\n1,"x y"\n', Cs).
mk(rows, _, [row(a, b), row(1, 'x,y')]).
mk(jsontext, _, '{"a":[1,2.5,null,true],"b":"\\u00e9"}').
mk(jsonterm, _, json([a-1, b= @(null)])).
mk(proto, _, protobuf([integer(1, 5), string(2, "ab")])).
mk(protocodes, _, [8, 5, 18, 2, 97, 98]).
mk(hex, _, '0aff10').
mk(number_text, _, '12.50').
mk(iri, _, 'http://example.org/s').
mk(pi, _, s13ol_c/2).
mk(head, _, s13ol_c(_, _)).
mk(clause, _, (h(X, Y) :- \+ X = Y, ( Y -> true ; maplist(p(X), [Y, "s", 'A b', 0'a]) ))).
mk(mf, _, H) :- s13ol_memory('ab\ncd\n', H).
mk(rs, _, S) :- s13ol_stream('<!DOCTYPE d [<!ELEMENT d (#PCDATA)>]><d x="1">t &amp; u</d>\n', S).
mk(jsonrs, _, S) :- s13ol_stream('{"a":[1,"b"]}\n', S).
mk(yamlrs, _, S) :- s13ol_stream('a: [1, b]\nc: ~\n', S).
mk(ttlrs, _, S) :- s13ol_stream('@prefix e: <http://example.org/> .\ne:s e:p "o"@en, 1, e:o .\n', S).
mk(resprs, _, S) :- s13ol_stream('*2\r\n$3\r\nabc\r\n:7\r\n', S).
mk(csvrs, _, S) :- s13ol_stream('a,b\n1,"x y"\n', S).
mk(ws, _, S) :- open_null_stream(S).

s13ol_memory(Text, H) :- new_memory_file(H), setup_call_cleanup(open_memory_file(H, write, S), write(S, Text), close(S)).
s13ol_stream(Text, S) :- s13ol_memory(Text, H), open_memory_file(H, read, S).

% The autoload flag is off while loading, so that what a library names with autoload/1,2 is loaded with it and not
% inside a row's inference limit.
lload(Lib) :- s13ol_lib(Lib, Spec), current_prolog_flag(autoload, Old), set_prolog_flag(autoload, false),
    catch(user:use_module(library(Spec)), E, print_message(error, E)), set_prolog_flag(autoload, Old).
s13ol_lib(Lib, A/B) :- atomic_list_concat([A, B], '/', Lib), !.
s13ol_lib(Lib, Lib).

% The driver of one chunk: lprepare/2 loads its libraries and keeps its rows, lrow_line/2 runs one. The libraries that
% the values above need (memory files) are loaded first.
lprepare(K, N) :-
    set_prolog_flag(stack_limit, 64000000), retractall(s13ol_r(_, _, _, _, _)), retractall(lrow(_, _, _, _, _)),
    lbase, s13ol_dir(Dir), atomic_list_concat([Dir, '/s13oddlib_data_', K], File), consult(File),
    findall(r(L, M, Name, A, Keys), lrow(L, M, Name, A, Keys), Rows),
    findall(L, member(r(L, _, _, _, _), Rows), Ls0), sort(Ls0, Ls),
    forall(member(L, Ls), lload(L)),
    lassert(Rows, 1, N0), N is N0 - 1.
% debug_on_error off: an error that escapes a row does not start the tracer.
lbase :- set_prolog_flag(debug_on_error, false), forall(member(L, [lists, apply, error, pairs, option, yall, memfile]), lload(L)).
lassert([], N, N).
lassert([r(L, M, Name, A, Keys)|T], No, N) :-
    assertz(s13ol_r(No, L, M:Name, A, Keys)), No1 is No + 1, lassert(T, No1, N).
lrow_line(No, Line) :- s13ol_r(No, L, M:Name, A, Keys), !, lrun_row(No, L, M, Name, A, Keys, Line).

% ONE ROW: the line `NUMBER MODULE:NAME/ARITY KEYS OUTCOME`; for the libraries that print, the text they printed too.
prints(listing).
prints(pprint).
prints(portray_text).
lrun_row(No, Lib, M, Name, _, Keys, Line) :-
    args(Keys, _, Args), Plain =.. [Name|Args], length(Args, Arity),
    ( prints(Lib) -> Goal = s13ol_text(M:Plain, _) ; Goal = M:Plain ),
    outcome(user:Goal, Outcome),
    norm(Outcome, Shown),
    numbervars(Shown, 0, _),
    format(atom(L0), "~W", [Shown, [quoted(true), numbervars(true), max_depth(12)]]),
    atomic_list_concat(Parts, '\n', L0), atomic_list_concat(Parts, '\\n', L2),
    cut(L2, L1),
    format(atom(Line), "~w ~q:~q/~w ~w ~w", [No, M, Name, Arity, Keys, L1]).
s13ol_text(Goal, Text) :- with_output_to(string(Text), Goal).
