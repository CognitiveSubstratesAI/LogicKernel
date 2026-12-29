# ORIGINAL: white-box tests of packages/semweb (S13RDF34): what a program cannot see of match_numerical,
# do_broadcast, mark_duplicate, update_duplicates, get_partial_triple, get_graph and unify_triple. The expected
# values are from the C of rdf_db.c at the pin (273ae2b588c1; the function and its line are named at each group).
# None is taken from our output. The answers a program sees are in test_s13rdf34_swipl.jl.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF34W = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine, its database and the word of an atom by its text."
function _rdf34w_setup()
    ld = LK.PL_local_data{_RDF34W}(LK.PL_global_data{_RDF34W}())
    atom(s) = LK._atom_word!(ld, lk_sym(_RDF34W, Symbol(s)))
    return ld, LK.rdf_current_db(ld), atom
end

"A new term reference holding the atom `s`."
function _rdf34w_atom(ld, s)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, LK.PL_new_atom(ld, codeunits(s)))
    return t
end

"A new term reference holding the integer `n`."
function _rdf34w_int(ld, n)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, t, n)
    return t
end

"A new term reference holding `name(args...)`."
function _rdf34w_compound(ld, name, args...)
    av = LK.PL_new_term_refs(ld, length(args))
    for (i, a) in enumerate(args)
        @test LK.PL_put_term(ld, av + i - 1, a)
    end
    f = LK.PL_new_functor(
        ld, LK.PL_new_atom(ld, codeunits(name)), length(args)
    )
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_cons_functor_v(ld, t, f, av)
    return t
end

# expected: the C of match_numerical, rdf_db.c:4864: a non-numeric stored value fails; a pattern without a text
# (`literal(eq(type(<numeric>,_)),_)`) takes every numeric value
@testset "match_numerical: a pattern without a value" begin
    ld, db, atom = _rdf34w_setup()
    lit(tl, q) = begin
        l = LK.new_literal(db)
        l.objtype = LK.OBJ_STRING
        l.string = atom("5")
        l.qualifier = q
        l.type_or_lang = tl == "" ? LK.atom_id(0) : LK.ATOM_ID(atom(tl))
        l
    end
    typed = lit("http://www.w3.org/2001/XMLSchema#integer", LK.Q_TYPE)
    pattern = LK.new_literal(db)
    pattern.objtype = LK.OBJ_STRING
    pattern.string = LK.word(0)
    @test LK.match_numerical(ld, LK.STR_MATCH_EQ, pattern, nothing, typed)
    @test !LK.match_numerical(ld, LK.STR_MATCH_EQ, pattern, nothing, lit("", LK.Q_NONE))
    @test !LK.match_numerical(
        ld, LK.STR_MATCH_EQ, pattern, nothing, lit("http://ex/other", LK.Q_TYPE)
    )
end

# expected: the C of do_broadcast, rdf_db.c:8135: a monitor whose mask does not take the event is not called, and
# FALSE is returned when one that is called raises (here: the monitored predicate does not exist)
@testset "do_broadcast: the mask, and a monitor that raises" begin
    ld, db, _ = _rdf34w_setup()
    goal = _rdf34w_compound(
        ld, ":", _rdf34w_atom(ld, "s13rdf34m"), _rdf34w_atom(ld, "no_hook")
    )
    av = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_term(ld, av, goal)
    @test LK.PL_put_integer(ld, av + 1, 1)
    ctx = LK.control_t{_RDF34W}(0, UInt(0), nothing)
    @test LK.rdf_monitor(ld, av, 2, ctx) == LK.FTRUE
    term = _rdf34w_atom(ld, "event")
    @test LK.do_broadcast(ld, db, term, 2)
    @test !LK.do_broadcast(ld, db, term, 1)
end

"The stored triples of `db`, in `by_none` order."
function _rdf34w_triples(db)
    out = []
    t = LK.fetch_triple(db.triple_array, @atomic db.by_none.head)
    while t !== nothing
        push!(out, t)
        t = LK.triple_follow_hash(db.triple_array, t, LK.index_col[LK.BY_NONE + 1])
    end
    return out
end

# expected: the C of rdf_broadcast at 11.0.4 (packages-semweb 7b58a73): each way out discards the foreign frame. An update that
# changes nothing is no event, and answers true.
@testset "rdf_broadcast: an update that changes nothing calls no monitor and leaves no frame" begin
    ld, db, _ = _rdf34w_setup()
    @test LK.rdf_assert4(
        ld, _rdf34w_atom(ld, "s"), _rdf34w_atom(ld, "p"), _rdf34w_atom(ld, "o"),
        _rdf34w_atom(ld, "g")
    ) == LK.FTRUE
    t = only(_rdf34w_triples(db))
    goal = _rdf34w_compound(
        ld, ":", _rdf34w_atom(ld, "s13rdf34m"), _rdf34w_atom(ld, "no_hook")
    )
    av = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_term(ld, av, goal)
    @test LK.PL_put_integer(ld, av + 1, Int(UInt32(LK.EV_UPDATE)))
    ctx = LK.control_t{_RDF34W}(0, UInt(0), nothing)
    @test LK.rdf_monitor(ld, av, 2, ctx) == LK.FTRUE
    frame = ld.fli_context
    size = ld.fliframes[frame].size
    @test LK.rdf_broadcast(ld, db, LK.EV_UPDATE, t, t)
    @test (ld.fli_context, ld.fliframes[ld.fli_context].size) == (frame, size)
end

# expected: the C of update_duplicates, rdf_db.c:6959, and mark_duplicate, rdf_db.c:6919: each triple of an equal
# pair is marked and counted once
@testset "update_duplicates marks and counts each duplicate once" begin
    ld, db, _ = _rdf34w_setup()
    for (o, g) in (("o", "g1"), ("o", "g2"), ("other", "g1"))
        @test LK.rdf_assert4(
            ld, _rdf34w_atom(ld, "s"), _rdf34w_atom(ld, "p"), _rdf34w_atom(ld, o),
            _rdf34w_atom(ld, g)
        ) == LK.FTRUE
    end
    @test (@atomic db.duplicates) == 0
    @test LK.update_duplicates(ld, db)
    @test (@atomic db.duplicates) == 2
    @test db.duplicates_up_to_date
    @test db.maintain_duplicates
    ts = _rdf34w_triples(db)
    @test [t.is_duplicate for t in ts] == [true, true, false]
    LK.mark_duplicate(ld, db, ts[2], nothing)
    @test (@atomic db.duplicates) == 2
    @test LK.update_duplicates(ld, db)          # the marks are cleared first
    @test (@atomic db.duplicates) == 2
end

# expected: the C of get_partial_triple, rdf_db.c:6529: TRUE, FALSE (nothing can match) and -1 (error);
# `exact` sets STR_MATCH_ICASE as the C does
@testset "get_partial_triple: 1, 0, -1 and the match types" begin
    ld, db, atom = _rdf34w_setup()
    var() = LK.PL_new_term_ref(ld)
    @test LK.rdf_assert4(
        ld, _rdf34w_atom(ld, "s"), _rdf34w_atom(ld, "p"), _rdf34w_atom(ld, "o"),
        _rdf34w_atom(ld, "g")
    ) == LK.FTRUE
    partial(p, o) = begin
        t = LK.triple()
        (LK.get_partial_triple(ld, db, var(), p, o, LK.term_t(0), t), t)
    end
    rc, t = partial(_rdf34w_atom(ld, "p"), var())
    @test rc == 1 && t.predicate_r !== nothing
    @test partial(_rdf34w_atom(ld, "nosuch"), var())[1] == 0
    @test partial(_rdf34w_int(ld, 1), var())[1] == -1
    LK.PL_clear_exception(ld)

    literal2(c) = _rdf34w_compound(ld, "literal", c, var())
    rc, t = partial(var(), literal2(_rdf34w_compound(ld, "exact", _rdf34w_atom(ld, "x"))))
    @test rc == 1 && t.match_ == LK.STR_MATCH_ICASE
    @test t.object_literal.string == atom("x")
    rc, t = partial(
        var(),
        literal2(
            _rdf34w_compound(ld, "between", _rdf34w_atom(ld, "a"), _rdf34w_atom(ld, "c"))
        )
    )
    @test rc == 1 && t.match_ == LK.STR_MATCH_BETWEEN
    @test t.tp_end !== t.object_literal                 # the end is its own literal (DIVERGES)
    @test t.object_literal.string == atom("a") && t.tp_end.string == atom("c")
end

# expected: the C of get_graph, rdf_db.c:6693
@testset "get_graph: an atom, Graph:Line, and another term" begin
    ld, _, atom = _rdf34w_setup()
    t = LK.triple()
    @test LK.get_graph(ld, _rdf34w_atom(ld, "g"), t)
    @test t.graph_id == LK.ATOM_ID(atom("g")) && t.line == LK.NO_LINE
    g7 = _rdf34w_compound(ld, ":", _rdf34w_atom(ld, "h"), _rdf34w_int(ld, 7))
    @test LK.get_graph(ld, g7, t)
    @test t.graph_id == LK.ATOM_ID(atom("h")) && t.line == 7
    @test !LK.get_graph(ld, _rdf34w_int(ld, 1), t)
    @test LK.PL_exception(ld, 0) != 0
end

# expected: the C of unify_triple, rdf_db.c:6855: 1 (C's TRUE), 0 (FALSE: the bindings are undone) and -1 (ERROR:
# an exception is pending); inversed swaps subject and object and names the predicate `inverse_of(P)`
@testset "unify_triple: 1, 0, -1 and inversed" begin
    ld, db, atom = _rdf34w_setup()
    t = LK.new_triple(db)
    t.subject_id = LK.ATOM_ID(atom("s"))
    t.predicate_r = LK.lookup_predicate(ld, db, atom("p"))
    t.object_resource = atom("o")
    t.graph_id = LK.ATOM_ID(atom("g"))
    var() = LK.PL_new_term_ref(ld)
    function is_atom(r, s)
        a = LK.PL_get_atom(ld, r)
        return a !== nothing && lk_eq(a, lk_sym(_RDF34W, Symbol(s)))
    end

    s, p, o = var(), var(), var()
    @test LK.unify_triple(ld, s, p, o, LK.term_t(0), t, false) == 1
    @test is_atom(s, "s") && is_atom(p, "p") && is_atom(o, "o")

    p, o = var(), var()
    @test LK.unify_triple(ld, _rdf34w_atom(ld, "zz"), p, o, LK.term_t(0), t, false) == 0
    @test LK.PL_is_variable(ld, p) && LK.PL_is_variable(ld, o)

    s, o = var(), var()
    @test LK.unify_triple(ld, s, LK.term_t(0), o, _rdf34w_int(ld, 1), t, false) == -1
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)

    s, p, o = var(), var(), var()
    @test LK.unify_triple(ld, s, p, o, LK.term_t(0), t, true) == 1
    @test is_atom(s, "o") && is_atom(o, "s")
    @test LK.PL_is_functor(ld, p, lk_sym(_RDF34W, :inverse_of), 1)
end
