# ORIGINAL: white-box tests of the foreign predicates of packages/semweb/turtle.jl (S13TTL3). The expectations are the
# answers of swipl 10.1.20 with the pinned turtle.c built by swipl-ld; the rows marked DIVERGES are ours.
# NOT RUN here: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TTL3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# Each row is `t(Name, Atom)`: the atom is what the row wrote, or the term it got as `term_to_atom/2` writes it.
const _TTL3_PROGRAM = raw"""
:- use_foreign_library(foreign(turtle)).

p(Text, Options, P) :- open_string(Text, S), create_turtle_parser(P, S, Options).

w(G, A) :- with_output_to(codes(C), (current_output(O), call(G, O))), atom_codes(A, C).

r(G, T, A) :- ( catch(G, error(E, _), true) -> ( nonvar(E) -> x(E, T2) ; T2 = T ) ; T2 = no ),
              term_to_atom(T2, A).

refs(A, B) :- '$atom_references'(ttl3_graph_a, A), '$atom_references'(ttl3_graph_b, B).

x(permission_error(X, Y, _), permission_error(X, Y)) :- !.
x(E, E).

t(local_plain, A) :- r(turtle_pn_local(abc), yes, A).
t(local_space, A) :- r(turtle_pn_local('a b'), yes, A).
t(local_dot, A) :- r(turtle_pn_local('a.b'), yes, A).
t(local_last_dot, A) :- r(turtle_pn_local('a.'), yes, A).
t(local_empty, A) :- r(turtle_pn_local(''), yes, A).
t(local_wide, A) :- atom_codes(X, [0'a, 0x3b1]), r(turtle_pn_local(X), yes, A).
t(prefix_hash, A) :- r(iri_turtle_prefix('http://x.org/ns#abc', P), P, A).
t(prefix_slash_end, A) :- r(iri_turtle_prefix('http://x.org/', P), P, A).
t(prefix_none, A) :- r(iri_turtle_prefix(abc, P), P, A).
t(prefix_bad_local, A) :- r(iri_turtle_prefix('http://x.org/a b', P), P, A).
t(prefix_empty, A) :- r(iri_turtle_prefix('', P), P, A).

t(uri, A) :- w([O]>>turtle_write_uri(O, 'http://a b>'), A).
t(quoted_short, A) :- w([O]>>turtle_write_quoted_string(O, 'a"b\\c\td', false), A).
t(quoted_control, A) :- atom_codes(X, [1]), w([O]>>turtle_write_quoted_string(O, X, false), A).
t(quoted_long, A) :- w([O]>>turtle_write_quoted_string(O, 'a"b\nc"', _), A).
t(quoted_long_flag, A) :- w({L}/[O]>>turtle_write_quoted_string(O, 'x\ny', L), _), term_to_atom(L, A).
t(pn_local_slash, A) :- w([O]>>turtle_write_pn_local(O, 'a/b_c-d.e'), A).
t(pn_local_first_dot, A) :- w([O]>>turtle_write_pn_local(O, '.x.'), A).

t(triple, A) :-
    p('<http://a> <http://b> <http://c> .', [], P), r(turtle_parse(P, Ts, []), Ts, A).
t(statement, A) :-
    p('<http://a> <http://b> <http://c> . <http://d> <http://e> <http://f> .', [], P),
    r(turtle_parse(P, Ts, [parse(statement)]), Ts, A).
t(count, A) :-
    p('<http://a> <http://b> <http://c> .', [], P),
    r(turtle_parse(P, Ts, [count(N)]), N-Ts, A).
t(format_auto, A) :- p('', [], P), r(turtle_format(P, F), F, A).
t(format_trig, A) :- p('', [format(trig)], P), r(turtle_format(P, F), F, A).
t(base, A) :- p('', [base_uri('http://x/y')], P), r(turtle_base(P, B), B, A).
t(base_none, A) :- p('', [], P), r(turtle_base(P, B), B, A).
t(graph_option, A) :- p('', [graph(g)], P), r(turtle_graph(P, G), G, A).
t(graph_set, A) :-
    p('', [], P), turtle_set_graph(P, g), turtle_set_graph(P, h), r(turtle_graph(P, G), G, A).
t(graph_references, A) :-                   % the references of two atoms after each step, less those at the start
    p('', [], P), refs(A0, B0),
    turtle_set_graph(P, ttl3_graph_a), refs(A1, B1),
    turtle_set_graph(P, ttl3_graph_b), refs(A2, B2),
    turtle_set_graph(P, ttl3_graph_b), refs(A3, B3),
    destroy_turtle_parser(P), refs(A4, B4),
    findall(X/Y, ( member(I-J, [A1-B1, A2-B2, A3-B3, A4-B4]), X is I-A0, Y is J-B0 ), L),
    term_to_atom(L, A).
t(prefixes, A) :-
    p('@prefix ex: <http://e/> .', [], P), turtle_parse(P, _, []),
    r(turtle_prefixes(P, M), M, A).
t(errors, A) :- p('', [], P), r(turtle_error_count(P, N), N, A).
t(bad_format, A) :- r(p('', [format(foo)], _), yes, A).
t(bad_on_error, A) :- r(p('', [on_error(foo)], _), yes, A).
t(bad_parse, A) :- p('', [], P), r(turtle_parse(P, _, [parse(x)]), yes, A).
t(destroyed, A) :- p('', [], P), destroy_turtle_parser(P), r(turtle_parse(P, _, []), yes, A).
t(no_parser, A) :- r(turtle_format(foo, _), yes, A).
"""

const _TTL3_LIBRARY = raw"""
:- use_module(library(semweb/turtle)).

t(read_string, A) :-
    rdf_read_turtle(atom('<http://a> <http://b> <http://c> .'), Ts, []), term_to_atom(Ts, A).
"""

"The text of the atom the row `name` of the program `program` gives; `NOROW` if it has no answer."
function _ttl3_row(::Type{T}, program::String, name::Symbol) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    path = joinpath(mktempdir(), "ttl3.pl")
    write(path, program)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    g = LK.mk_expr(T, T[lk_sym(T, :t), lk_sym(T, name), lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
    for a in LK.query_answers(ld, q)
        return String(LK.sym_text(LK.child(LK.child(a, 3), 3)))
    end
    return "NOROW"
end

@testset "turtle.c local names and prefixes" begin
    for (name, want) in (
        (:local_plain, "yes"), (:local_space, "no"), (:local_dot, "yes"),
        (:local_last_dot, "yes"),                   # a `.` is a local escape (asked of swipl 10.1.12)
        (:local_empty, "yes"), (:local_wide, "yes"),
        (:prefix_hash, "'http://x.org/ns#'"), (:prefix_slash_end, "'http://x.org/'"),
        (:prefix_none, "''"), (:prefix_bad_local, "no"),
        (:prefix_empty, "no")                       # DIVERGES (pinned): the empty atom has no prefix here
    )
        @test (name, _ttl3_row(_TTL3, _TTL3_PROGRAM, name)) == (name, want)
    end
end

@testset "turtle.c writers" begin
    for (name, want) in (
        (:uri, "<http://a%20b%3e>"),
        (:quoted_short, raw"\"a\\\"b\\c\td\""),     # asked of swipl 10.1.12
        (:quoted_control, "\"u0001\""),
        (:quoted_long, "\"\"\"a\"b\nc\\\"\"\"\""),
        (:quoted_long_flag, "true"),
        (:pn_local_slash, raw"a\/b_c-d.e"),
        (:pn_local_first_dot, raw"\.x\.")
    )
        @test (name, _ttl3_row(_TTL3, _TTL3_PROGRAM, name)) == (name, want)
    end
end

@testset "turtle.c parser predicates" begin
    abc = "rdf('http://a','http://b','http://c')"
    for (name, want) in (
        (:triple, "[$abc]"), (:statement, "[$abc]"), (:count, "1-[]"),
        (:format_auto, "auto"), (:format_trig, "trig"), (:base, "'http://x/y'"),
        (:base_none, "no"),
        # DIVERGES (pinned): the parser sets the type of an atom resource, so the graph is answered
        (:graph_option, "g"), (:graph_set, "h"),
        # DIVERGES (pinned): the port keeps one reference for the graph it holds
        (:graph_references, "[1/0,0/1,0/1,0/0]"),
        (:prefixes, "[ex-'http://e/']"), (:errors, "0"),
        (:bad_format, "domain_error(format_option,foo)"),
        (:bad_on_error, "domain_error(on_error_option,foo)"),
        (:bad_parse, "domain_error(parse_option,x)"),
        # DIVERGES (pinned): a destroyed parser raises a permission error
        (:destroyed, "permission_error(access,destroyed_turtle_parser)"),
        (:no_parser, "no")
    )
        @test (name, _ttl3_row(_TTL3, _TTL3_PROGRAM, name)) == (name, want)
    end
end

@testset "library(semweb/turtle) reads a string" begin
    @test _ttl3_row(_TTL3, _TTL3_LIBRARY, :read_string) ==
        "[rdf('http://a','http://b','http://c')]"
end
