# ORIGINAL: rows of S13DIVPRIMS: what the step wrote in src/pl-prims.jl after pl-prims.c (swipl-devel 18168e629eab), asked of both systems.
# allow-new-artifact: S13DIVPRIMS, the rows of its commits; upstream's tests of these predicates have no row for them
# test/core_lang/test_s13divprims_swipl.jl
#   * One program for both systems: `dp_run(File)` writes a line `Id Answer` per `dp_row/3`. `_DP_PINNED` is swipl 10.1.20's file; where
#     that swipl is on the PATH it is asked again and must still say the same.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-prims.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

const _DP_PROGRAM = raw"""
dp_run(F) :-
    open(F, write, S, [encoding(utf8)]),
    forall(dp_row(I, G, R), ( dp_ans(G, R, A), numbervars(A, 0, _), format(S, "~w ~W~n", [I, A, [quoted(true), numbervars(true)]]) )),
    close(S).
dp_ans(G, R, A) :- catch(( G -> A = yes(R) ; A = no ), E, ( E = error(F, _) -> A = error(F) ; A = ball(E) )).
dp_av(V, X) :- put_attr(X, dpva, V).

% atom_number/2
dp_row(an01, atom_number('12', N), N).
dp_row(an02, atom_number("2.5", N), N).
dp_row(an03, atom_number('12x', N), N).
dp_row(an04, atom_number('\x967\\x968\', N), N).
dp_row(an05, atom_number('\xe9\', N), N).
dp_row(an06, atom_number(A, 12), A).
dp_row(an07, atom_number(A, 2.5), A).
dp_row(an08, atom_number(A, 1r3), A).
dp_row(an09, ( X is -(2**100), atom_number(A, X) ), A).
dp_row(an10, atom_number('012', 12), t).
dp_row(an11, atom_number(A, foo), A).
dp_row(an12, atom_number(f(x), N), N).
dp_row(an13, atom_number(_, _), t).
dp_row(an14, atom_number(f(x), 12), t).
dp_row(an15, atom_number(12, N), N).
dp_row(an16, ( atom_codes(C, [0'1, 0'2, 0, 0'3]), atom_number(C, N) ), N).
dp_row(an17, atom_number('', N), N).
% atomic_list_concat/2,3: the buffer turns wide at the first wide text, before or after others
dp_row(al01, atomic_list_concat([a, '\xe9\', '\x20ac\', b, '\xff\'], A), A).
dp_row(al02, atomic_list_concat(['\x20ac\', a, '\x1F600\', 12], '\xe9\', A), A).
dp_row(al03, atomic_list_concat([a, b, c], '\x20ac\', A), A).
dp_row(al04, atomic_list_concat(['\xe9\', '\xff\', 1.5], A), A).
dp_row(al05, ( atomic_list_concat(['\x20ac\', a], A), atom_length(A, L), atom_codes(A, Cs) ), L-Cs).
dp_row(al06, atomic_list_concat(L, '\x20ac\', 'a\x20ac\b\x20ac\\xe9\'), L).
dp_row(al07, atomic_list_concat([a, _], '\x20ac\', 'a\x20ac\b'), t).
dp_row(al08, atomics_to_string(['\xe9\', '\x20ac\'], A), A).
dp_row(al09, atomic_list_concat([], A), A).
% $skip_list/3 of a cyclic list: the walk ends where two cells hold the same list, at whatever addresses they lie
dp_row(sk01, ( L = [a|L], '$skip_list'(N, L, T), T = [H|_] ), N-H).
dp_row(sk02, ( L = [a, b|L], '$skip_list'(N, L, T), T = [H|_] ), N-H).
dp_row(sk03, ( M = [a, b, c|M], L = [x, y, z|M], '$skip_list'(N, L, T), T = [H|_] ), N-H).
dp_row(sk04, ( L = [a|L], G = g(L), arg(1, G, L1), '$skip_list'(N, L1, T), T = [H|_] ), N-H).
% nb_setarg/3 of values larger than the room left: the compound is found again after the copy, which may collect
dp_row(nb01, ( T = f(0, k), dp_nbs(60, T), arg(1, T, X), dp_len_sum(X, 0, N, 0, S), arg(2, T, K) ), N-S-K).
% the standard order with the flag iso: a float before every integer and rational, by the tags
dp_row(io01, dp_iso(( compare(A, 1, 2.0), compare(B, 3.0, 1r3), compare(C, 5, 1.0), compare(D, f(1), f(2.0)) )), [A, B, C, D]).
dp_row(io02, dp_iso(msort([3, 1.0, 2, 5.0, a, 1r2, "s"], L)), L).
dp_row(io03, dp_iso(( 1 @< 2.0 -> R = y ; R = n )), R).
dp_row(io04, dp_iso(( X is 2**80, compare(A, X, 1.0Inf), compare(B, 2.0, 2.0), compare(C, X, X) )), [A, B, C]).
dp_row(io05, ( compare(A, 1, 2.0), compare(B, 1, 1.0), msort([3, 1.0, 2, 5.0, 1r2], L) ), [A, B|L]).
dp_row(io06, dp_iso(( 1 == 1.0 -> R = y ; R = n )), R).
% functor/4 and '$filled_array'/4: an arity is a size_t
dp_row(fa01, functor(X, f, 9223372036854775807, compound), X).
dp_row(fa02, functor(X, f, 9223372036854775808, compound), X).
dp_row(fa03, functor(X, f, 4611686018427387904, _), X).
dp_row(fa04, functor(X, f, 18446744073709551616, compound), X).
dp_row(fa05, functor(_, f, 9223372036854775808, atom), t).
dp_row(fa06, functor(_, _, 9223372036854775808, compound), t).
dp_row(fa07, '$filled_array'(X, f, 9223372036854775807, a), X).
dp_row(fa08, '$filled_array'(X, f, 9223372036854775808, a), X).
% sub_atom/5, sub_string/5, sub_atom_icasechk/3: a position is a size_t, 2^64-1 is "not given"
dp_row(sa01, sub_atom(abc, 18446744073709551615, _, _, c), t).
dp_row(sa02, sub_atom(abc, 18446744073709551615, _, _, a), t).
dp_row(sa03, sub_atom(abc, 9223372036854775808, _, _, _), t).
dp_row(sa04, sub_atom(abc, 1, 9223372036854775807, A, S), A-S).
dp_row(sa05, sub_atom(abc, 1, L, 9223372036854775807, S), L-S).
dp_row(sa06, sub_atom(abc, B, 1, 9223372036854775807, S), B-S).
dp_row(sa07, sub_atom(abc, B, _, 9223372036854775807, c), B).
dp_row(sa08, sub_atom(abc, 9223372036854775807, _, _, ''), t).
dp_row(sa09, sub_atom(abc, 18446744073709551616, _, _, _), t).
dp_row(sa10, sub_string("abc", 2, 9223372036854775806, A, S), A-S).
dp_row(sa11, findall(B-L-A, sub_atom(abc, B, L, A, _), R), R).
dp_row(sa12, sub_atom_icasechk(abc, 9223372036854775808, a), t).
dp_row(sa13, sub_atom_icasechk(abc, 9223372036854775807, a), t).
dp_row(sa14, sub_atom_icasechk('xABc', S, b), S).
% '$free_variable_set'/3: the module, ^, a variable goal
dp_row(fv01, ( T = X^(m:foo(X, Y, Z)), '$free_variable_set'(T, G, V), V = v(1, 2) ), G-V-Y-Z).
dp_row(fv02, ( '$free_variable_set'(m:(X^(n:foo(X, Y))), G, V), V = v(1) ), G-Y).
dp_row(fv03, ( '$free_variable_set'(m:G0, G, V), G0 = 1 ), G-V).
dp_row(fv04, '$free_variable_set'(_^a, G, V), G-V).
dp_row(fv05, ( L = [a|L], '$free_variable_set'(X^foo(X, Y, L), G, V), arg(2, G, Y1) ), V-Y1-Y).

% the depth limit is a size_t (call_with_depth_limit/3 with 2^64-1 leaves its limit behind, no row)
dp_row(dl01, call_with_depth_limit(true, 9223372036854775807, R), R).
dp_row(dl02, call_with_depth_limit(true, 9223372036854775808, R), R).
dp_row(dl03, call_with_depth_limit(true, 18446744073709551614, R), R).
dp_row(dl04, call_with_depth_limit(true, 18446744073709551616, R), R).
dp_row(dl05, ( call_with_depth_limit(( '$depth_limit'(9223372036854775808, O, H), '$depth_limit_true'(9223372036854775808, O, H, _, _) ), 9223372036854775808, _), O > 9223372036854775808 ), true).
dp_row(dl06, ( call_with_depth_limit(( '$depth_limit'(10, O, H), '$depth_limit_true'(10, O, H, _, _) ), 100, _), integer(O) ), true).
dp_row(dl07, findall(X, call_with_depth_limit(member(X, [a, b]), 9223372036854775808, _), R), R).

% statistics/2: the keys that belong to the process, not to the thread that asks; $cmd_option_set/2 takes file name texts
:- dynamic dp_ix/2.
dp_row(st01, ( thread_self(M), statistics(stack, S), thread_create(( statistics(stack, B), thread_send_message(M, dp_st(B)) ), T, []), thread_get_message(dp_st(S1)), thread_join(T, _), S1 - S >= 100000 ), true).
dp_row(st02, ( thread_self(M), statistics(process_epoch, S), thread_create(( statistics(process_epoch, B), thread_send_message(M, dp_st(B)) ), T, []), thread_get_message(dp_st(S1)), thread_join(T, _), S1 =:= S ), true).
dp_row(st03, ( statistics(process_cputime, S), thread_create(thread_get_message(dp_go), T, []), thread_statistics(T, process_cputime, S1), thread_send_message(T, dp_go), thread_join(T, _), S1 =:= S ), true).
dp_row(st04, ( forall(between(1, 200, X), assertz(dp_ix(X, X))), statistics(indexes_created, S), dp_ix(100, _), statistics(indexes_created, S1), S1 > S ), true).
dp_row(st05, ( forall(between(1, 200, X), assertz(dp_iy(X, X, X))), dp_iy(100, _, _), dp_iy(_, 100, _), statistics(indexes_destroyed, S), retractall(dp_iy(_, _, _)), garbage_collect_clauses, statistics(indexes_destroyed, S1), N is S1 - S ), N).
dp_row(co01, ( '$cmd_option_set'(class, '\xe9\\x20ac\'), '$cmd_option_val'(class, V) ), V).
dp_row(co02, ( '$cmd_option_set'(class, 'a\000\b'), '$cmd_option_val'(class, V) ), V).
dp_row(co03, '$cmd_option_set'(class, _), t).
dp_row(co04, ( '$cmd_option_set'(class, [a, b]), '$cmd_option_val'(class, V) ), V).
dp_row(co05, '$cmd_option_set'(class, f(x)), t).
dp_row(co06, '$cmd_option_set'(nokey, 1), t).
dp_row(co07, '$cmd_option_set'(stack_limit, '12x'), t).
dp_row(co08, '$cmd_option_set'(stack_limit, 1.5), t).
dp_row(co09, '$cmd_option_val'(goal, V), V).
dp_row(co10, '$cmd_option_val'("class", V), V).
dp_row(fh01, ( X = g(_), '$fast_record'(f(X, X), P), '$fast_recorded'(P, f(A, B)), same_term(A, B) ), true).
dp_row(fh02, ( L = [a|L], '$fast_record'(L, P), '$fast_recorded'(P, R), R = [H|R1], R1 == R ), H).
dp_row(fh03, ( '$fast_record'(h("abc", "abc", Z, Z, 1.5, 100000000000000000000, a, 7, []), P), '$fast_recorded'(P, V) ), V).
dp_row(fh04, ( put_attr(V, dpfh, f(V, W)), '$fast_record'(q(V, W, V), P), '$fast_recorded'(P, q(V1, W1, V2)), V1 == V2, get_attr(V1, dpfh, f(V3, W2)), V3 == V1, W2 == W1, V1 \== V ), true).
dp_row(fh05, ( '$fast_record'(f(g(X), Y, h(Z)), P), '$fast_recorded'(P, f(g(X1), Y1, h(Z1))), compare(O1, X1, Y1), compare(O2, Y1, Z1), compare(O3, X1, Z1) ), [O1, O2, O3]).
dp_row(fh06, ( '$fast_record'(f(X, X), P), '$fast_recorded'(P, f(A, B)), '$fast_recorded'(P, f(C, D)), A == B, C == D, A \== C ), true).
dp_row(fh07, ( '$fast_record'("s", P), '$fast_recorded'(P, V), '$fast_record'(b, P1), '$fast_recorded'(P1, V1), '$fast_record'(_, P2), '$fast_recorded'(P2, V2) ), [V, V1, V2]).
dp_row(fh08, ( put_attr(V, dpfh, 1), '$fast_record'(V, P), '$fast_recorded'(P, V1), get_attr(V1, dpfh, A) ), A).
dp_row(fh09, ( put_attr(V, dpfh, [x, "y"]), '$fast_record'(q(V, V), P), '$fast_recorded'(P, q(V1, V2)), garbage_collect, V1 == V2, get_attr(V1, dpfh, A) ), A).
dp_row(fh10, ( numlist(1, 60, L), foldl([_, T0, f(T0, T0)]>>true, L, _, T), '$fast_record'(T, P), '$fast_recorded'(P, f(A, B)), same_term(A, B) ), true).
dp_row(fh11, ( put_attr(V, dpfh, 1), '$fast_record'(q(V, V, _), P), call_residue_vars('$fast_recorded'(P, q(V1, _, _)), Vs), Vs == [V1] ), true).
dp_row(va01, ( maplist(dp_av(1), [X, Y, Z]), A = f(g(X)), h(A, A) =@= h(f(g(Y)), f(g(Z))) ), true).
dp_row(va02, ( maplist(dp_av(1), [X, Y]), A = f(g(X)), B = f(g(Y)), h(A, A) =@= h(B, B) ), true).
dp_row(va03, ( maplist(dp_av(1), [Q, X, W]), p(Q, X) =@= p(X, W) ), true).
dp_row(va04, p(_, X) =@= p(X, _), true).
dp_row(va05, ( maplist(dp_av(1), [Q, X]), maplist(dp_av(2), [W, R]), p(Q, W, X) =@= p(X, R, W) ), true).
dp_row(va06, ( maplist(dp_av(1), [Q, X]), p(Q, W, X) =@= p(X, _, W) ), true).
dp_row(va07, ( maplist(dp_av(1), [Q, X]), p(Q, X) =@= p(X, _) ), true).
dp_row(va08, ( maplist(dp_av(1), [X, Y]), p(X, X) =@= p(Y, Y) ), true).
dp_row(va09, ( maplist(dp_av(1), [X, Y, Z]), p(X, X) =@= p(Y, Z) ), true).
dp_row(va10, ( dp_av(f(X), X), dp_av(f(Y), Y), p(X, X) =@= p(Y, Y) ), true).
dp_row(va11, ( put_attrs(X, "s"), put_attrs(Y, "s"), X =@= Y ), true).
dp_row(va12, ( put_attrs(X, "s"), put_attrs(Y, "t"), X =@= Y ), true).
dp_row(va13, ( put_attrs(X, []), put_attrs(Y, []), X =@= Y ), true).
dp_row(va14, ( put_attrs(X, 1.5), put_attrs(Y, 1.5), X =@= Y ), true).
dp_row(va15, ( put_attrs(X, 1), put_attrs(Y, 1), X \=@= Y ), true).
dp_iso(G) :- set_prolog_flag(iso, true), call_cleanup(G, set_prolog_flag(iso, false)).
dp_nbs(0, _) :- !.
dp_nbs(I, T) :- dp_nl(1, 5000, G), G = [_|_], dp_nl(I, 5000, L), nb_setarg(1, T, L), I1 is I-1, dp_nbs(I1, T).
dp_nl(I, N, []) :- I > N, !.
dp_nl(I, N, [I|T]) :- I1 is I+1, dp_nl(I1, N, T).
dp_len_sum([], N, N, S, S).
dp_len_sum([H|T], N0, N, S0, S) :- N1 is N0+1, S1 is S0+H, dp_len_sum(T, N1, N, S1, S).
% open_string/2: the encoding of the stream is the text's: ISO Latin-1 when every character is, else UTF-8
dp_row(os01, ( open_string("abc", S), stream_property(S, encoding(E)), close(S) ), E).
dp_row(os02, ( open_string('ab\xe9\', S), stream_property(S, encoding(E)), read_string(S, _, X), close(S) ), E-X).
dp_row(os03, ( open_string("ab\x20ac\", S), stream_property(S, encoding(E)), read_string(S, _, X), close(S) ), E-X).
dp_row(os04, ( open_string("\xe9\\xe9\z", S), get_char(S, _), get_char(S, _), byte_count(S, B), close(S) ), B).
dp_row(os05, ( open_string([0'a, 0xe9], S), stream_property(S, encoding(E)), close(S) ), E).
dp_row(os06, ( open_string('\x20ac\\xe9\z', S), get_char(S, _), get_char(S, _), byte_count(S, B), close(S) ), B).
% string_code/3, get_string_code/3: the errors
dp_row(sc01, string_code(I, "abc", -5), I).
dp_row(sc02, string_code(I, "abc", 0x110000), I).
dp_row(sc03, string_code(I, "abc", f(x)), I).
dp_row(sc04, string_code(-1, "abc", C), C).
dp_row(sc05, string_code(0, "abc", C), C).
dp_row(sc06, findall(I, string_code(I, "a\x20ac\b\x20ac\", 0x20ac), L), L).
dp_row(sc07, findall(I-C, string_code(I, "a\x1F600\", C), L), L).
dp_row(sc08, get_string_code(4, "abc", C), C).
dp_row(sc09, ( I is 2**80, get_string_code(I, "abc", C) ), C).
dp_row(sc10, string_code(I, "abc", "b"), I).
% string_bytes/3: the bytes to a text
dp_row(sb01, string_bytes(S, [0x61, 256], utf8), S).
dp_row(sb02, string_bytes(S, [0x3d, 0xd8, 0x00, 0xde], utf16le), S).
dp_row(sb03, string_bytes(S, [0x3d, 0xd8, 0x41, 0], utf16le), S).
dp_row(sb04, string_bytes(S, [0x3d, 0xd8, 0x41], utf16le), S).
dp_row(sb05, string_bytes(S, [0xe9, 0], utf16le), S).
dp_row(sb06, string_bytes(S, [0x20, 0xac], utf16be), S).
dp_row(sb07, string_bytes(_, [a|_], utf8), t).
dp_row(sb08, string_bytes(_, [1, b], utf8), t).
dp_row(sb09, string_bytes(S, "ab", utf8), S).
dp_row(sb10, string_bytes("a\x20ac\", L, iso_latin_1), L).
dp_row(sb11, string_bytes("a\x20ac\\x1F600\", L, utf16be), L).
dp_row(sb12, string_bytes(S, [], utf8), S).
% split_string/4, sub_atom_icasechk/3: the last, empty field; the simple case mapping of pl-umap.c
% term_hash/2 of a term that shares its subterms: linear, a subterm met again gives its hash
dp_row(th01, ( dp_dag(60, T), term_hash(T, H) ), H).
dp_row(th02, ( dp_dag(60, T), setarg(1, T, _), term_hash(T, H) ), H).
dp_row(th03, ( dp_dag(3, T), copy_term(T, C), term_hash(T, H), term_hash(f(f(f(a, a), f(a, a)), f(f(a, a), f(a, a))), H1), term_hash(C, H2) ), [H, H1, H2]).
dp_row(th04, ( term_hash(12, H), term_hash("ab", H1), term_hash(_, H2) ), [H, H1, H2]).
dp_dag(0, a) :- !.
dp_dag(N, f(X, X)) :- N1 is N - 1, dp_dag(N1, X).
dp_row(ss01, split_string("/home//jan///nice/path", "/", "", L), L).
dp_row(ss02, split_string("  \x20ac\ ; b;;", ";", " \x20ac\", L), L).
dp_row(ss03, split_string("", "", "", L), L).
dp_row(ic01, sub_atom_icasechk('a\x20ac\\x130\b', S, '\x20ac\i'), S).
dp_row(ic02, sub_atom_icasechk('a\x1E9E\b', S, '\xdf\'), S).
dp_row(ic03, sub_atom_icasechk('a\x10A0\b', S, '\x2D00\'), S).
"""

# swipl 10.1.20's file, in the order of the rows
const _DP_PINNED = raw"""
an01 yes(12)
an02 yes(2.5)
an03 no
an04 yes(12)
an05 no
an06 yes('12')
an07 yes('2.5')
an08 yes('1r3')
an09 yes('-1267650600228229401496703205376')
an10 yes(t)
an11 error(type_error(number,foo))
an12 error(type_error(atom,f(x)))
an13 error(instantiation_error)
an14 no
an15 error(type_error(atom,12))
an16 yes(12)
an17 no
al01 yes('aé€bÿ')
al02 yes('€éaé😀é12')
al03 yes('a€b€c')
al04 yes('éÿ1.5')
al05 yes(2-[8364,97])
al06 yes([a,b,é])
al07 yes(t)
al08 yes("é€")
al09 yes('')
sk01 yes(1-a)
sk02 yes(3-b)
sk03 yes(6-a)
sk04 yes(1-a)
nb01 yes(5000-12502500-k)
io01 yes([>,<,>,>])
io02 yes([1.0,5.0,1r2,2,3,"s",a])
io03 yes(n)
io04 yes([>,=,=])
io05 yes([<,>,1r2,1.0,2,3,5.0])
io06 yes(n)
fa01 error(resource_error(stack))
fa02 error(resource_error(stack))
fa03 error(resource_error(stack))
fa04 error(representation_error(size_t(18446744073709551616)))
fa05 no
fa06 error(instantiation_error)
fa07 error(resource_error(stack))
fa08 error(resource_error(stack))
sa01 yes(t)
sa02 no
sa03 no
sa04 no
sa05 no
sa06 no
sa07 no
sa08 no
sa09 error(representation_error(size_t(18446744073709551616)))
sa10 no
sa11 yes([0-0-3,0-1-2,0-2-1,0-3-0,1-0-2,1-1-1,1-2-0,2-0-1,2-1-0,3-0-0])
sa12 no
sa13 no
sa14 yes(2)
fv01 yes((m:foo(A,1,2))-v(1,2)-1-2)
fv02 yes((n:foo(A,1))-1)
fv03 yes((m:A)-v(1))
fv04 yes(a-v)
fv05 yes(v(A)-A-A)
dl01 yes(1)
dl02 yes(1)
dl03 error(representation_error(depth_limit))
dl04 error(representation_error(size_t(18446744073709551616)))
dl05 yes(true)
dl06 yes(true)
dl07 yes([a,b])
st01 yes(true)
st02 yes(true)
st03 yes(true)
st04 yes(true)
st05 yes(2)
co01 yes('é€')
co02 error(representation_error(nul_terminated_string('a\0\b')))
co03 error(instantiation_error)
co04 yes(ab)
co05 error(type_error(string,f(x)))
co06 no
co07 no
co08 no
co09 error(existence_error(cmd_option,goal))
co10 error(existence_error(cmd_option,"class"))
fh01 yes(true)
fh02 yes(a)
fh03 yes(h("abc","abc",A,A,1.5,100000000000000000000,a,7,[]))
fh04 yes(true)
fh05 yes([>,<,<])
fh06 yes(true)
fh07 yes(["s",b,A])
fh08 yes(1)
fh09 yes([x,"y"])
fh10 yes(true)
fh11 yes(true)
va01 no
va02 yes(true)
va03 no
va04 yes(true)
va05 yes(true)
va06 yes(true)
va07 yes(true)
va08 yes(true)
va09 no
va10 yes(true)
va11 yes(true)
va12 no
va13 no
va14 yes(true)
va15 yes(true)
os01 yes(iso_latin_1)
os02 yes(iso_latin_1-"abé")
os03 yes(utf8-"ab€")
os04 yes(2)
os05 yes(iso_latin_1)
os06 yes(5)
sc01 error(type_error(character_code,-5))
sc02 error(type_error(character_code,1114112))
sc03 error(type_error(character,f(x)))
sc04 error(domain_error(not_less_than_zero,-1))
sc05 no
sc06 yes([2,4])
sc07 yes([1-97,2-128512])
sc08 error(domain_error(range(1,3),4))
sc09 error(representation_error(int64_t(1208925819614629174706176)))
sc10 yes(2)
sb01 error(representation_error(encoding))
sb02 error(representation_error(code_point))
sb03 error(syntax_error(illegal_utf16_sequence))
sb04 error(syntax_error(incomplete_multibyte_sequence))
sb05 yes("é")
sb06 yes("€")
sb07 error(instantiation_error)
sb08 error(type_error(character_code,b))
sb09 error(type_error(list,"ab"))
sb10 error(representation_error(encoding))
sb11 yes([0,97,32,172,216,61,222,0])
sb12 yes("")
th01 yes(3214655162)
th02 yes(A)
th03 yes([80974262,80974262,80974262])
th04 yes([360275195,2141133425,A])
ss01 yes(["","home","","jan","","","nice","path"])
ss02 yes(["","b","",""])
ss03 yes([""])
ic01 yes(1)
ic02 yes(1)
ic03 yes(1)
"""

"The lines `dp_run` writes in the database `db`, the program at `prog`."
function _dp_lines(db::_RDB, prog::String, out::String)::Vector{String}
    st, _ = LK.load_file!(db.gd, db.ld, prog)
    @test st === :ok
    @test length(_rcall(db, _rf("dp_run", _rs(out)))) == 1
    return isfile(out) ? readlines(out) : String[]
end

@testset "S13DIVPRIMS: the rows answer as swipl's" begin
    mktempdir() do tmp
        dir = realpath(tmp)
        prog = joinpath(dir, "dp.pl")
        write(prog, _DP_PROGRAM)
        pinned = String.(split(chomp(_DP_PINNED), '\n'))
        ids = [m.captures[1] for m in eachmatch(r"^dp_row\((\w+),"m, _DP_PROGRAM)]
        @test !isempty(ids) && allunique(ids)
        @test first.(split.(pinned, ' '; limit=2)) == ids
        ours = _dp_lines(_RDB(), prog, joinpath(dir, "ours.txt"))
        @test length(ours) == length(pinned)
        for (a, b) in zip(ours, pinned)
            @test a == b
        end
        if _R_SWIPL
            theirs = joinpath(dir, "theirs.txt")
            run(
                pipeline(
                    `swipl -q -f none -F none -g "consult('$prog'),dp_run('$theirs'),halt" -t "halt(1)"`;
                    stdin=devnull
                )
            )
            @test readlines(theirs) == pinned
        end
    end
end
