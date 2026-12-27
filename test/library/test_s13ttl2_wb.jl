# ORIGINAL: white-box tests of the statement parser of packages/semweb/turtle.jl (S13TTL2). The triples and the syntax
# errors of these texts are those of swipl 10.1.20 with the pinned turtle.c built by swipl-ld.
# NOT RUN here: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TTL2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A parser of `text` that collects its triples in the list `list`."
function _ttl2_parser(::Type{T}, text::String) where {T}
    ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
    bytes = Vector{UInt8}(codeunits(text))
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(bytes), Ref(length(bytes)), "r")
    list = LK.PL_new_term_ref(ld)
    ts = LK.ttl_new_turtle_parser(ld, s)
    ts.tail = LK.PL_copy_term_ref(ld, list)
    ts.head = LK.PL_new_term_ref(ld)
    return ld, ts, list
end

"Read all statements of `text`; whether all succeeded and the triples as writeq prints them."
function _ttl2_parse(::Type{T}, text::String) where {T}
    ld, ts, list = _ttl2_parser(T, text)
    ok = true
    while ok && ts.current_char != -1
        ok = LK.ttl_statement(ld, ts)
    end
    LK.PL_unify_nil(ld, ts.tail)
    return ok, String(copy(LK.PL_get_chars(ld, list, UInt32(LK.CVT_WRITEQ))))
end

const _TTL2_RDF = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
const _TTL2_XSD = "http://www.w3.org/2001/XMLSchema#"

_ttl2_xsd(type::String, v::String) = "literal(type('$(_TTL2_XSD)$type',$v))"

@testset "turtle.c my_wcscasecmp" begin
    cmp(a, b) = LK.ttl_my_wcscasecmp(LK.ttl_wcs(a), LK.ttl_wcs(b))
    @test cmp("Prefix", "PREFIX") == 0
    @test cmp("base", "BASF") < 0
    @test cmp("graphs", "GRAPH") > 0
    @test cmp("", "") == 0
end

@testset "turtle.c statement parser: triples" begin
    abc = "rdf('http://a','http://b','http://c')"
    @test _ttl2_parse(_TTL2, "<http://a> <http://b> <http://c> .") == (true, "[$abc]")
    @test _ttl2_parse(_TTL2, "  # only a comment\n") == (true, "[]")

    pa = "rdf('http://x/a','$(_TTL2_RDF)type','http://x/b')"
    pv = "rdf('http://x/a','$(_TTL2_RDF)type',literal(lang(en,v)))"
    pc(o) = "rdf('http://x/a','http://x/c',$o)"
    @test _ttl2_parse(
        _TTL2, "@prefix p: <http://x/> . p:a a p:b , 'v'@en ; p:c 42, 1.5, 1e3, true ."
    ) == (
        true,
        "[" *
        join(
            [pa, pv, pc(_ttl2_xsd("integer", "'42'")), pc(_ttl2_xsd("decimal", "'1.5'")),
                pc(_ttl2_xsd("double", "'1e3'")), pc(_ttl2_xsd("boolean", "true"))], ","
        ) * "]"
    )

    @test _ttl2_parse(_TTL2, "PREFIX p: <http://x/> p:a p:b \"v\"^^p:t .") ==
        (true, "[rdf('http://x/a','http://x/b',literal(type('http://x/t',v)))]")
    for directive in ("BASE <http://y/>", "base <http://y/>", "@base <http://y/> .")
        @test _ttl2_parse(_TTL2, "$directive <a> <b> <c> .") ==
            (true, "[rdf('http://y/a','http://y/b','http://y/c')]")
    end
end

@testset "turtle.c statement parser: blank nodes and collections" begin
    @test _ttl2_parse(_TTL2, "[ <http://p> \"q\" ] <http://r> () .") == (true,
        "[rdf(node(1),'http://p',literal(q)),rdf(node(1),'http://r','$(_TTL2_RDF)nil')]")
    @test _ttl2_parse(_TTL2, "<http://a> <http://b> [] .") ==
        (true, "[rdf('http://a','http://b',node(1))]")

    first_(n, v) = "rdf(node($n),'$(_TTL2_RDF)first',$(_ttl2_xsd("integer", v)))"
    rest(n, o) = "rdf(node($n),'$(_TTL2_RDF)rest',$o)"
    @test _ttl2_parse(_TTL2, "<http://a> <http://b> ( 1 2 ) .") == (
        true,
        "[" *
        join(
            [first_(1, "'1'"), rest(1, "node(2)"), first_(2, "'2'"),
                rest(2, "'$(_TTL2_RDF)nil'"), "rdf('http://a','http://b',node(1))"], ","
        ) * "]"
    )
end

@testset "turtle.c statement parser: TriG graphs" begin
    quad = "[rdf('http://a','http://b','http://c','http://g':1)]"
    body = "{ <http://a> <http://b> <http://c> . }"
    @test _ttl2_parse(_TTL2, "<http://g> $body") == (true, quad)
    @test _ttl2_parse(_TTL2, "<http://g> = $body") == (true, quad)
    @test _ttl2_parse(_TTL2, "GRAPH <http://g> $body") == (true, quad)
    # the last triple of a graph needs no `.`
    @test _ttl2_parse(_TTL2, "<http://g> { <http://a> <http://b> <http://c> }") ==
        (true, quad)
end

@testset "turtle.c statement parser: errors" begin
    for (text, format) in (
        ("<http://a> <http://b> .", LK.D_TURTLE),
        ("GRAPH <http://g> <http://a> <http://b> .", LK.D_TRIG),
        ("@nothing <http://a> .", LK.D_TURTLE),
        ("<http://a> <http://b> <http://c>", LK.D_TURTLE),
        ("} ", LK.D_TURTLE)
    )
        ld, ts, _ = _ttl2_parser(_TTL2, text)
        ts.on_error = LK.E_ERROR
        ts.format = format
        @test !LK.ttl_statement(ld, ts)
        @test ts.error_count >= 1
    end
end

# The lines `Got S P O` of turtle_parse(P, _, [count(N)]), as swipl 10.1.12 prints them on these texts: each name is cut
# after 255 bytes of UTF-8 and its bytes are printed as Latin-1 characters.
@testset "turtle.c r_name, o_name" begin
    w(s) = UInt32[UInt32(c) for c in s]
    iri(s) = LK.ttl_resource{_TTL2}(LK.R_RESOURCE, false, w(s), nothing, 0, nothing)
    lit(s, lang) = LK.ttl_object{_TTL2}(
        LK.O_LITERAL, nothing, length(s), w(s), lang === nothing ? nothing : w(lang),
        nothing
    )
    @test LK.ttl_r_name(iri("http://a/\u00e9")) == "<http://a/\u00c3\u00a9>"
    @test LK.ttl_r_name(iri("http://a/\u4e2d")) == "<http://a/\u00e4\u00b8\u00ad>"
    @test LK.ttl_o_name(lit("\u00e9\u4e2d", "en")) ==
        "\"\u00c3\u00a9\u00e4\u00b8\u00ad\"@en"
    @test LK.ttl_r_name(iri("http://" * "a"^300)) == "<http://" * "a"^247
    @test LK.ttl_o_name(lit("a"^300, nothing)) == "\"" * "a"^254
    @test LK.ttl_r_name(iri("http://" * "\u00e9"^200)) ==
        "<http://" * "\u00c3\u00a9"^123 * "\u00c3"
    @test LK.ttl_r_name(iri("http://" * "\u4e2d"^100)) ==
        "<http://" * "\u00e4\u00b8\u00ad"^82 * "\u00e4"
    bnode = LK.ttl_resource{_TTL2}(LK.R_BNODE, false, nothing, nothing, 1, nothing)
    @test LK.ttl_r_name(bnode) == "bnode(1)"
end
