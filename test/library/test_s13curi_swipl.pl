% The rows of test_s13curi_swipl.jl: library(uri) (packages/clib/uri.c, uri.pl), among them the cases of swipl's
% packages/clib/test_uri.pl. ONE program on both sides. Non-ASCII text is printed as codes.
:- use_module(library(uri)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

res(In, Out) :- uri_resolve(In, 'http://a/b/c/d;p?q', Out).
trip(IRI0, C) :- atom_codes(IRI, IRI0), uri_iri(URI, IRI), uri_iri(URI, X), atom_codes(X, C).
iri(URI0, C) :- atom_codes(URI, URI0), uri_iri(URI, IRI), atom_codes(IRI, C).
auth(A, U, P, H, Port) :-
    uri_authority_components(A, C),
    uri_authority_data(user, C, U), uri_authority_data(password, C, P),
    uri_authority_data(host, C, H), uri_authority_data(port, C, Port).
mk(H, Port, A) :-
    uri_authority_data(user, C, jan), uri_authority_data(host, C, H),
    uri_authority_data(port, C, Port), uri_authority_components(A, C).
enc(Comp, V, E) :- uri_encoded(Comp, V, E).

% test_uri.pl: iri trips
t(t01, L) :- r(( trip("http://a.b/\x41A\", C1), iri("http://a.b/\x41A\", C2), iri("http://a.b/\xA8\", C3) ), C1-C2-C3, L).
% test_uri.pl: resolve
t(t02, L) :- r(findall(O, ( member(I, ['g:h', g, './g', 'g/', '/g', '//g', '?y', 'g?y']), res(I, O) ), Os), Os, L).
t(t03, L) :- r(findall(O, ( member(I, ['#s', 'g#s', 'g?y#s', ';x', 'g;x', 'g;x?y#s', '', '.']), res(I, O) ), Os), Os, L).
t(t04, L) :- r(findall(O, ( member(I, ['./', '..', '../', '../g', '../..', '../../', '../../g']), res(I, O) ), Os), Os, L).
% test_uri.pl: normalise
t(t05, L) :- r(uri_normalized('eXAMPLE://a/./b/../b/%63/%7bfoo%7d', N), N, L).
t(t06, L) :- r(uri_normalized_iri('eXAMPLE://a/./b/../b/%63/%7bfoo%7d', N), N, L).
t(t07, L) :- r(findall(N, ( member(U, ['http://a.b/a%3f?x', 'http://a.b/a?x=1&y=2', 'http://a.b/a?x=1&y=2#aap', 'http://a.b/a?x=1&y=2#aap+noot', 'http://a.b:3020/']), uri_normalized_iri(U, N) ), Ns), Ns, L).
t(t08, L) :- r(( uri_iri('http://x.y/z?q%3Dr=1%3D2%C3%BC&x=y', I), atom_codes(I, C) ), C, L).
% test_uri.pl: query
t(t09, L) :- r(uri_query_components('a=b&c=d', Q), Q, L).
t(t10, L) :- r(uri_query_components(S, [a=b, c=d]), S, L).
t(t11, L) :- r(( numlist(1, 1050, VL), atom_codes(V, VL), uri_query_components(S, [name=V]), uri_query_components(S, Q), Q == [name=V] ), ok, L).
% test_uri.pl: authority
t(t12, L) :- r(auth('jan@swi-prolog.org:3040', U, P, H, Po), [U, P, H, Po], L).
t(t13, L) :- r(auth('jan:xxx@swi-prolog.org:3040', U, P, H, Po), [U, P, H, Po], L).
t(t14, L) :- r(auth('jan@[::1]:3040', U, P, H, Po), [U, P, H, Po], L).
t(t15, L) :- r(auth('jan@[::1]ex:3040', U, P, H, Po), [U, P, H, Po], L).
t(t16, L) :- r(auth('jan@[::1]', U, P, H, Po), [U, P, H, Po], L).
t(t17, L) :- r(mk('swi-prolog.org', 3040, A), A, L).
t(t18, L) :- r(mk('::1', 3040, A), A, L).
% test_uri.pl: encode
t(t19, L) :- r(( enc(query_value, '=&', A), enc(query_value, 'a+b', B), enc(query_value, 'a:b', C), enc(query_value, D, 'a+b') ), [A, B, C, D], L).
t(t20, L) :- r(( enc(path, 'a+b', A), enc(path, B, 'a+b'), enc(path, 'a:b', C), enc(path, '=&', D), enc(path, '/a b?', E), enc(path, '%', F) ), [A, B, C, D, E, F], L).
t(t21, L) :- r(( atom_codes(P, [246, 228, 252, 245]), enc(path, P, X) ), X, L).
% test_uri.pl: edit
t(t22, L) :- r(findall(U, ( member(P-B, [test-'http://my.com:4242', '/test'-'http://my.com:4242', '/test'-'http://my.com:4242/tmp', test-'http://my.com:4242/tmp/']), uri_edit([path(P)], B, U) ), Us), Us, L).
% components, both directions
t(t23, L) :- r(uri_components('http://u@h:80/p/q?a=1#f', C), C, L).
t(t24, L) :- r(uri_components('urn:isbn:0451450523?x#y', C), C, L).
t(t25, L) :- r(uri_components("mailto:x@y", C), C, L).
t(t26, L) :- r(uri_components(U, uri_components(http, 'h:80', '/p', 'a=1', f)), U, L).
t(t27, L) :- r(uri_components(U, urn_components(urn, isbn, '1', _, _)), U, L).
t(t28, L) :- r(uri_components(U, uri_components(_, _, p, '', '')), U, L).
t(t29, L) :- r(uri_components(U, uri_components(1, _, p, _, _)), U, L).
t(t30, L) :- r(uri_components(U, x), U, L).
t(t31, L) :- r(uri_components(f(a), C), C, L).
t(t32, L) :- r(( uri_components('a://b/c', D), uri_data(path, D, P), uri_data(authority, D, A) ), P-A, L).
t(t33, L) :- r(findall(U, ( member(U, ['http:x', 'c:x', 'a b:x', x, '//a']), uri_is_global(U) ), Us), Us, L).
t(t34, L) :- r(uri_is_global(_), x, L).
% other modes and errors
t(t35, L) :- r(uri_query_components('a=1&', Q), Q, L).
t(t36, L) :- r(uri_query_components('a=1&b', Q), Q, L).
t(t37, L) :- r(uri_query_components('a%20b=c+d%26;e=%zz', Q), Q, L).
t(t38, L) :- r(uri_query_components(S, [a-'b c', d(1), 'e&'-'=']), S, L).
t(t39, L) :- r(uri_query_components(S, [f(a, b)]), S, L).
t(t40, L) :- r(uri_query_components(S, _), S, L).
t(t41, L) :- r(uri_encoded(nope, a, X), X, L).
t(t42, L) :- r(uri_encoded(1, a, X), X, L).
t(t43, L) :- r(( enc(fragment, 'a/b?c#d', A), enc(segment, 'a/b@c:d', B) ), A-B, L).
t(t44, L) :- r(uri_authority_components('h:', C), C, L).
t(t45, L) :- r(uri_authority_components('u%20x:p@h:ab', C), C, L).
t(t46, L) :- r(uri_authority_components(A, uri_authority(u, p, h, '80')), A, L).
t(t47, L) :- r(uri_normalized('HTTP://User@Host.COM:80/a/b/../c/./d/..?Q=%7e#F+g', N), N, L).
t(t48, L) :- r(uri_normalized('URN:ISBN:ABC%41', N), N, L).
t(t49, L) :- r(( uri_normalized('g', 'http://a/b/c', A), uri_normalized('//X.y/%41', 'HTTP://a', B) ), A-B, L).
t(t50, L) :- r(uri_resolve(g, 'http://a', X), X, L).
t(t51, L) :- r(uri_resolve(g, _, X), X, L).
t(t52, L) :- r(uri_normalized(_, X), X, L).
t(t53, L) :- r(( iri_normalized('HTTP://a/%41/b c', A), iri_normalized('b', 'http://a/c', B) ), A-B, L).
t(t54, L) :- r(( uri_file_name(U, '/tmp/a b'), uri_file_name(U, F) ), U-F, L).
% uri.c of 10.1.21: only the shortest UTF-8 of a Unicode character is one; what a %-encoded reserved character or % says
% is kept; a path that starts with // has no authority to follow; a base without a path
t(t55, L) :- r(findall(Cs, ( member(X, ['%C0%80', '%C1%BF', '%C2%80', '%E0%80%80', '%E0%A0%80', '%ED%A0%80', '%EE%80%80', '%F0%80%80%80', '%F0%9F%98%80', '%F4%8F%BF%BF', '%F4%90%80%80', '%F8%88%80%80%80', '%FC%84%80%80%80%80', '%FE%80']), uri_encoded(path, A, X), atom_codes(A, Cs) ), Es), Es, L).
t(t56, L) :- r(( uri_encoded(query_value, X, 'a%C3%A9%C3'), atom_codes(X, Cs) ), Cs, L).
t(t57, L) :- r(findall(N, ( member(X, ['http://h/a%2Fb%3fc%23d%5B%5d%40%3A', 'http://h/%25%37e', 'http://h/a?x%2f=%3D%26%25&b=%20+%41', 'http://h/a#%2F%23%25%41', 'http://U%40%41@h%2F%3a/']), uri_normalized(X, N) ), Es), Es, L).
t(t58, L) :- r(findall(Cs, ( member(X, ['http://h/a%2Fb%3fc%C3%A9', 'http://h/%25?%C3%A9%2f', 'http://%C3%89%2F/', 'a%zz%4']), iri_normalized(X, N), atom_codes(N, Cs) ), Es), Es, L).
t(t59, L) :- r(findall(Cs, ( member(X, ['http://h/a%2Fb%3fc%C3%A9', 'http://h/%25?%C3%A9%2f']), uri_normalized_iri(X, N), atom_codes(N, Cs) ), Es), Es, L).
t(t60, L) :- r(findall(N, ( member(X, ['file:/.//a', '/.//a/b', '/a/..//b', 'x:/..//b', 'http://h/.//a', '//h/.//a']), uri_normalized(X, N) ), Es), Es, L).
t(t61, L) :- r(findall(N, ( member(X-B, ['/.//a'-'x:/b', '..//a'-'x:/b/c', '..//a'-'http://h/b/c', './/a'-'/b', '/.//g'-'/x/y']), uri_resolve(X, B, N) ), Es), Es, L).
t(t62, L) :- r(findall(N, ( member(X, [g, './g', '../g', 'g/..', 'g?x#y', '']), uri_resolve(X, 'http://a', N) ), Es), Es, L).
t(t63, L) :- r(findall(N, ( member(X, [g, '%41/../%2f', '?y']), uri_normalized(X, 'http://a?q', N) ), Es), Es, L).
t(t64, L) :- r(findall(U, ( member(P, ['//a', '/a', '//', '/']), uri_components(U, uri_components(x, _, P, _, _)) ), Es), Es, L).
t(t65, L) :- r(findall(Len-Len2, ( member(N, [254, 255, 256, 257]), length(Cs, N), maplist(=(0'a), Cs), atom_codes(A, [0'/|Cs]), uri_resolve(A, 'http://h', X), atom_length(X, Len), uri_normalized(A, Y), atom_length(Y, Len2) ), Es), Es, L).
t(t66, L) :- r(( length(Cs, 300), maplist(=(0'a), Cs), atom_codes(A, Cs), atom_concat(A, '%4', B), uri_normalized(B, 'http://h/b/', X), sub_atom(X, _, 5, 0, S) ), S, L).
t(t67, L) :- r(findall(N, ( member(X, ['a%zz%4', '%', '%2', '%25%', '%C3%4']), uri_normalized(X, N) ), Es), Es, L).
t(t68, L) :- r(findall(N, ( member(X, ['urn:a%3Ab:c%2Fd%41', 'URN:x:%C0%80']), uri_normalized(X, N) ), Es), Es, L).
% the goals of the comparison of the packages that ended the run: an encoded two byte character in each part, and a wrong second argument
t(t69, L) :- r(findall(N, ( member(X, ['HTTP://WWW.Example.ORG/%7Ea/%c3%a9', 'http://h/%e4%b8%ad', 'http://h/%f0%9f%98%80']), uri_normalized(X, N) ), Es), Es, L).
t(t70, L) :- r(uri_iri('http://a/%C3%A9', [a|b]), x, L).
% SYNC: packages-clib 158284f: a parameter without `=` has the empty value, an empty one is skipped (read from uri.c;
% swipl 11.1.0 raises syntax_error(illegal_uri_query) for t71 and t73-t75 and answers ['flag&key'=val], ['&a'='1','&b'='x=y',c='']
% in the others)
t(t71, L) :- r(uri_query_components('a%20b', Q), Q, L).
t(t72, L) :- r(uri_query_components('flag&key=val', Q), Q, L).
t(t73, L) :- r(uri_query_components('a=1&flag', Q), Q, L).
t(t74, L) :- r(uri_query_components('&', Q), Q, L).
t(t75, L) :- r(uri_query_components('a=1;noval;b=2', Q), Q, L).
t(t76, L) :- r(uri_query_components('&a=1&&b=x=y&c=&', Q), Q, L).
% a % that encodes nothing: as it is in an IRI, %25 in a URI
t(t77, L) :- r(findall(N-M, ( member(X, ['http://a.b/c%zz', 'http://a.b/c%', 'http://a.b/c%4', 'http://a.b/c?q=%zz', 'http://a.b/%zz%25%2f']), uri_normalized_iri(X, N), uri_normalized(X, M) ), Es), Es, L).
