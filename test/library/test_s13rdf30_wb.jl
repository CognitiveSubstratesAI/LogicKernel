# ORIGINAL: white-box tests of packages/semweb/rdf_db_gc.jl, rdf_db_args.jl and rdf_db_search.jl (S13RDF30).
# Each group of rows says where its expected values come from: the C of rdf_db.c at the pin (273ae2b588c1) or swipl
# 10.1.20. None is taken from our output.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF30 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine, a new database and the word of an atom by its text."
function _rdf30_setup()
    ld = LK.PL_local_data{_RDF30}(LK.PL_global_data{_RDF30}())
    db = LK.new_db()
    atom(s) = LK._atom_word!(ld, lk_sym(_RDF30, Symbol(s)))
    return ld, db, atom
end

"A triple of `s`, `p`, `o` (atoms) in the graph `g` (0 for none), not linked."
function _rdf30_triple(ld, db, s, p, o; g=0)
    t = LK.new_triple(db)
    t.subject_id = LK.ATOM_ID(s)
    t.predicate_r = LK.lookup_predicate(ld, db, p)
    t.object_resource = o
    g == 0 || (t.graph_id = LK.ATOM_ID(g))
    return t
end

"A literal of the integer `n`."
function _rdf30_int(db, n)
    lit = LK.new_literal(db)
    lit.objtype = LK.OBJ_INTEGER
    lit.integer = n
    return lit
end

"A literal of the text `s`, untyped unless `q`/`tl` say otherwise."
function _rdf30_str(db, s; q=LK.Q_NONE, tl=0)
    lit = LK.new_literal(db)
    lit.objtype = LK.OBJ_STRING
    lit.string = s
    lit.qualifier = q
    lit.type_or_lang = tl == 0 ? LK.atom_id(0) : LK.ATOM_ID(tl)
    return lit
end

"A triple whose object is the literal `lit`, matched as `how`."
function _rdf30_lit_triple(lit; how=LK.STR_MATCH_CASE, ending=nothing)
    t = LK.alloc_triple()
    t.object_is_literal = true
    t.object_literal = lit
    t.match_ = how
    t.tp_end = ending
    return t
end

# expected: rdf_current_db and the DIVERGES of rdf_db_gc.jl (one database per PL_global_data, where C has one)
@testset "rdf_current_db: one database per global data" begin
    gd = LK.PL_global_data{_RDF30}()
    a = LK.rdf_current_db(LK.PL_local_data{_RDF30}(gd))
    @test LK.rdf_current_db(LK.PL_local_data{_RDF30}(gd)) === a
    other = LK.PL_local_data{_RDF30}(LK.PL_global_data{_RDF30}())
    @test LK.rdf_current_db(other) !== a
end

# expected: the C of new_triple, link_triple, erase_triple, finalize_triple
@testset "link, erase and finalize a triple" begin
    ld, db, atom = _rdf30_setup()
    t = _rdf30_triple(ld, db, atom("s"), atom("p"), atom("o"); g=atom("g"))
    @test t.allocated
    LK.register_triple(db, t)
    pred = t.predicate_r
    n0 = (@atomic pred.triple_count)
    q = LK.open_query(ld, db)
    @test LK.link_triple(ld, db, t, q)
    @test db.created == 1
    @test (@atomic db.by_none.count) == 1
    @test (@atomic db.by_none.head) == (@atomic t.id)
    @test (@atomic db.by_none.tail) == (@atomic t.id)
    @test LK.postlink_triple(ld, db, t, q)
    @test (@atomic pred.triple_count) == n0 + 1
    t2 = _rdf30_triple(ld, db, atom("s2"), atom("p"), atom("o"))
    LK.register_triple(db, t2)
    @test LK.link_triple(ld, db, t2, q)
    @test (@atomic db.by_none.count) == 2
    @test (@atomic db.by_none.head) == (@atomic t.id)
    @test (@atomic db.by_none.tail) == (@atomic t2.id)
    @test (@atomic t.tp_next[LK.index_col[LK.BY_NONE + 1] + 1]) == (@atomic t2.id)
    @test_throws ErrorException LK.link_triple(ld, db, t, q)
    erased0 = db.erased
    t.is_duplicate = true
    @atomic db.duplicates = 1
    LK.erase_triple(ld, db, t, q)
    LK.erase_triple(ld, db, t, q)                   # the second call does nothing
    @test t.erased
    @test db.erased == erased0 + 1
    @test (@atomic db.duplicates) == 0
    @test (@atomic pred.triple_count) == n0
    LK.close_query(ld, db, q)
    db.resetting = true
    LK.finalize_deferred(ld, db, t)
    @test (@atomic t.id) != LK.TRIPLE_NO_ID         # a reset releases everything at once
    db.resetting = false
    LK.finalize_deferred(ld, db, t)
    @test (@atomic t.id) == LK.TRIPLE_NO_ID
end

# expected: the C of create_triple_hashes and link_triple_hash
@testset "a new hash takes the triples that are there" begin
    ld, db, atom = _rdf30_setup()
    t = _rdf30_triple(ld, db, atom("s"), atom("p"), atom("o"))
    LK.register_triple(db, t)
    LK.link_triple_hash(ld, db, t)
    before = Int(t.linked)
    ic = findfirst(i -> !db.hash[i].created, 2:LK.INDEX_TABLES)
    @test ic !== nothing
    LK.create_triple_hashes(ld, db, 1, [ic])        # ic is the 0-based index of db.hash[ic + 1]
    h = db.hash[ic + 1]
    @test h.created
    @test Int(t.linked) == before + 1
    u = _rdf30_triple(ld, db, atom("s2"), atom("p"), atom("o"))
    LK.register_triple(db, u)
    LK.link_triple_hash(ld, db, u)
    @test Int(u.linked) == before + 1
    LK.create_triple_hashes(ld, db, 1, [ic])        # a second request adds nothing
    @test Int(t.linked) == before + 1
end

# expected: the C of free_triple and free_unallocated_triple
@testset "free a temporary triple" begin
    ld, db, _ = _rdf30_setup()
    p = _rdf30_lit_triple(_rdf30_int(db, 3))
    p.allocated = false
    LK.free_triple(ld, db, p, false)
    @test !p.object_is_literal
end

# expected: the C of match_literals and match_object: `lt` takes values below the pattern, `between` both ends
@testset "match_object: ordered integer literals" begin
    ld, db, _ = _rdf30_setup()
    val = _rdf30_lit_triple(_rdf30_int(db, 5))
    m(how, n, e=nothing) = LK.match_object(
        ld, val, _rdf30_lit_triple(_rdf30_int(db, n); how=how, ending=e), 0x00
    )
    @test [m(LK.STR_MATCH_LT, n) for n in (4, 5, 6)] == [false, false, true]
    @test [m(LK.STR_MATCH_LE, n) for n in (4, 5, 6)] == [false, true, true]
    @test [m(LK.STR_MATCH_GE, n) for n in (4, 5, 6)] == [true, true, false]
    @test [m(LK.STR_MATCH_GT, n) for n in (4, 5, 6)] == [true, false, false]
    @test [m(LK.STR_MATCH_CASE, n) for n in (4, 5, 6)] == [false, true, false]
    b(lo, hi) = m(LK.STR_MATCH_BETWEEN, lo, _rdf30_int(db, hi))
    @test b(5, 5)
    @test b(4, 6)
    @test !b(6, 9)
    @test !b(1, 4)
end

# expected: the C of match_object's string branch and of match_triples
@testset "match_object: kinds, language and resources" begin
    ld, db, atom = _rdf30_setup()
    x, en, fr = atom("abc"), atom("en"), atom("fr")
    val = _rdf30_lit_triple(_rdf30_str(db, x; q=LK.Q_LANG, tl=en))
    m(lit; how=LK.STR_MATCH_CASE, flags=0x00) =
        LK.match_object(ld, val, _rdf30_lit_triple(lit; how=how), flags)
    any_ = LK.new_literal(db)
    @test m(any_)                                   # nothing known of the object
    @test !m(_rdf30_int(db, 1))                     # another kind
    @test m(_rdf30_str(db, x))                      # no language asked
    @test !m(_rdf30_str(db, x); how=LK.STR_MATCH_PLAIN)
    @test !m(_rdf30_str(db, x); flags=LK.MATCH_QUAL)
    @test m(_rdf30_str(db, x; q=LK.Q_LANG, tl=en); flags=LK.MATCH_QUAL)
    @test !m(_rdf30_str(db, x; q=LK.Q_LANG, tl=fr))
    @test !m(_rdf30_str(db, atom("abd")))
    @test m(_rdf30_str(db, atom("ab")); how=LK.STR_MATCH_PREFIX)
    @test !m(_rdf30_str(db, atom("bc")); how=LK.STR_MATCH_PREFIX)
    res = LK.alloc_triple()
    res.object_resource = atom("o")
    pat = LK.alloc_triple()
    @test LK.match_object(ld, res, pat, 0x00)       # an open object
    pat.object_resource = atom("o")
    @test LK.match_object(ld, res, pat, 0x00)
    @test !LK.match_object(ld, val, pat, 0x00)      # a literal is no resource
    pat.object_resource = atom("other")
    @test !LK.match_object(ld, res, pat, 0x00)
    pl = _rdf30_lit_triple(_rdf30_str(db, x))
    @test !LK.match_object(ld, res, pl, 0x00)
end

# expected: the C of match_triples
@testset "match_triples: subject, graph, line and predicate" begin
    ld, db, atom = _rdf30_setup()
    t = _rdf30_triple(ld, db, atom("s"), atom("p"), atom("o"); g=atom("g"))
    t.line = 7
    q = LK.open_query(ld, db)
    m(p, flags=0x00) = LK.match_triples(ld, db, t, p, q, flags)
    p = LK.alloc_triple()
    @test m(p)
    p.subject_id = LK.ATOM_ID(atom("other"))
    @test !m(p)
    p.subject_id = LK.ATOM_ID(atom("s"))
    p.graph_id = LK.ATOM_ID(atom("h"))
    @test m(p)                                      # the graph counts with MATCH_SRC only
    @test !m(p, LK.MATCH_SRC)
    p.graph_id = LK.ATOM_ID(atom("g"))
    p.line = 8
    @test !m(p, LK.MATCH_SRC)
    p.line = 7
    @test m(p, LK.MATCH_SRC)
    p.predicate_r = LK.lookup_predicate(ld, db, atom("q"))
    @test !m(p)
    p.predicate_r = t.predicate_r
    @test m(p)
    LK.close_query(ld, db, q)
end

"A new term reference holding the atom `s`."
function _rdf30_atom_ref(ld, s)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, LK.PL_new_atom(ld, codeunits(s)))
    return t
end

"A new term reference holding `name(args...)`, the arguments being references."
function _rdf30_compound(ld, name, args...)
    av = LK.PL_new_term_refs(ld, length(args))
    for (i, a) in enumerate(args)
        @test LK.PL_put_term(ld, av + i - 1, a)
    end
    fd = LK.PL_new_functor(ld, LK.PL_new_atom(ld, codeunits(name)), length(args))
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_cons_functor_v(ld, t, fd, av)
    return t
end

"The printed text of the pending exception, which is cleared."
function _rdf30_ball(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    ex == 0 && return ""
    s = sprint(print, lk_answer(ld, ex))
    LK.PL_clear_exception(ld)
    return s
end

# expected: the C of get_lit_atom_ex and get_existing_predicate
@testset "literal atoms and known predicates" begin
    ld, db, atom = _rdf30_setup()
    a = _rdf30_atom_ref(ld, "en")
    @test LK.get_lit_atom_ex(ld, a, 0x00) == atom("en")
    var = LK.PL_new_term_ref(ld)
    @test LK.get_lit_atom_ex(ld, var, LK.LIT_PARTIAL) == 0
    @test LK.get_lit_atom_ex(ld, var, 0x00) === nothing
    @test occursin("instantiation_error", _rdf30_ball(ld))   # PL_type_error of a variable
    three = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, three, 3)
    @test LK.get_lit_atom_ex(ld, three, LK.LIT_PARTIAL) === nothing
    @test occursin("type_error", _rdf30_ball(ld))

    name = _rdf30_atom_ref(ld, "knows")
    @test LK.get_existing_predicate(ld, db, name) == (0, nothing)
    p = LK.lookup_predicate(ld, db, atom("knows"))
    rc, found = LK.get_existing_predicate(ld, db, name)
    @test rc == 1
    @test found === p
    lit = _rdf30_compound(ld, "literal", a)
    @test LK.get_existing_predicate(ld, db, lit) == (0, nothing)
    @test LK.get_existing_predicate(ld, db, three) == (-1, nothing)
    @test occursin("rdf_predicate", _rdf30_ball(ld))
end

# expected: the C of get_object and get_literal
@testset "the object of a triple to store" begin
    ld, db, atom = _rdf30_setup()
    obj(term) = (t=LK.new_triple(db); (LK.get_object(ld, db, term, t), t))
    ok, t = obj(_rdf30_atom_ref(ld, "o"))
    @test ok && !t.object_is_literal && t.object_resource == atom("o")
    n = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, n, 42)
    ok, t = obj(_rdf30_compound(ld, "literal", n))
    @test ok && t.object_is_literal
    @test t.object_literal.objtype == LK.OBJ_INTEGER && t.object_literal.integer == 42
    tagged = _rdf30_compound(
        ld, "lang", _rdf30_atom_ref(ld, "en"), _rdf30_atom_ref(ld, "x")
    )
    ok, t = obj(_rdf30_compound(ld, "literal", tagged))
    lit = t.object_literal
    @test ok && lit.objtype == LK.OBJ_STRING && lit.qualifier == LK.Q_LANG
    @test lit.type_or_lang == LK.ATOM_ID(atom("en")) && lit.string == atom("x")
    ok, t = obj(_rdf30_compound(ld, "literal", _rdf30_compound(ld, "f", n)))
    @test ok && t.object_literal.objtype == LK.OBJ_TERM
    @test !isempty(t.object_literal.record)         # the record is its bytes (DIVERGES)
    ok, _ = obj(_rdf30_compound(ld, "literal", LK.PL_new_term_ref(ld)))
    @test !ok                                       # a stored literal must be ground
    @test occursin("instantiation_error", _rdf30_ball(ld))
    ok, _ = obj(n)
    @test !ok
    @test occursin("rdf_object", _rdf30_ball(ld))
end

# expected: the C of put_begin_end and transaction_depth
@testset "begin and end of a transaction" begin
    ld, _, atom = _rdf30_setup()
    for be in ("begin", "end")
        t = LK.PL_new_term_ref(ld)
        @test LK.put_begin_end(ld, t, be, 2)
        @test LK.PL_is_functor(ld, t, lk_sym(_RDF30, Symbol(be)), 1)
        a = LK.PL_new_term_ref(ld)
        @test LK.PL_get_arg(ld, 1, t, a)
        @test LK.PL_get_integer(ld, a) == 2
    end
end

# expected: the DIVERGES of rdf_transaction (only a live snapshot is taken; a released one is a type error)
@testset "a released snapshot is not taken" begin
    ld, _, _ = _rdf30_setup()
    db = LK.rdf_current_db(ld)
    ss = LK.new_snapshot(ld, db)
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_snapshot(ld, db, t, ss)
    @test LK.get_snapshot(ld, db, t) == (1, ss)
    @test LK.release_snapshot(ld, ss.symbol)
    @test LK.get_snapshot(ld, db, t) == (-1, nothing)
    opts = LK.PL_new_term_ref(ld)
    @test LK.PL_put_nil(ld, opts)
    @test LK.PL_cons_list(ld, opts, _rdf30_compound(ld, "snapshot", t), opts)
    goal = _rdf30_atom_ref(ld, "true")
    @test LK.rdf_transaction(ld, goal, _rdf30_atom_ref(ld, "id"), opts) == LK.FFALSE
    ball = _rdf30_ball(ld)
    @test occursin("type_error", ball) && occursin("rdf_snapshot", ball)
end

"`rdf_monitor(goal, mask)` as the foreign predicate is called."
function _rdf30_monitor(ld, goal, mask)
    av = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_term(ld, av, goal)
    @test LK.PL_put_integer(ld, av + 1, Int(mask))
    ctx = LK.control_t{_RDF30}(0, UInt(0), nothing)
    return LK.rdf_monitor(ld, av, 2, ctx)
end

"The monitors of `db` as `(functor, module, mask)`, in list order."
function _rdf30_monitors(db)
    out = Tuple{Any, Any, Int}[]
    cb = db.callback_list
    while cb !== nothing
        push!(out, (cb.functor, cb.module_, Int(cb.mask)))
        cb = cb.next
    end
    return out
end

# expected: the C of rdf_monitor and rdf_is_broadcasting; a list per database and a monitor found by its functor
# and module are the DIVERGES of rdf_db_search.jl
@testset "monitors: a list per database, found by functor and module" begin
    ld, _, _ = _rdf30_setup()
    db = LK.rdf_current_db(ld)
    goal(m) = _rdf30_compound(ld, ":", _rdf30_atom_ref(ld, m), _rdf30_atom_ref(ld, "hook"))
    @test !LK.rdf_is_broadcasting(db, UInt32(0x1))
    @test _rdf30_monitor(ld, goal("m1"), 0x1) == LK.FTRUE
    @test _rdf30_monitor(ld, goal("m2"), 0x4) == LK.FTRUE
    first_two = _rdf30_monitors(db)
    @test length(first_two) == 2
    @test first_two[1][1] == first_two[2][1]        # one functor
    @test first_two[1][2] != first_two[2][2]        # two modules
    @test [x[3] for x in first_two] == [0x1, 0x4]
    @test db.joined_mask == 0x5
    @test LK.rdf_is_broadcasting(db, UInt32(0x4))
    @test !LK.rdf_is_broadcasting(db, UInt32(0x2))
    @test _rdf30_monitor(ld, goal("m1"), 0x2) == LK.FTRUE   # the same monitor: a new mask
    @test [x[3] for x in _rdf30_monitors(db)] == [0x2, 0x4]
    @test db.joined_mask == 0x6
    other, _, _ = _rdf30_setup()
    @test isempty(_rdf30_monitors(LK.rdf_current_db(other)))
end

# expected: the C of rdf_assert3 and rdf_retractall3
@testset "retract every triple that matches" begin
    ld, _, _ = _rdf30_setup()
    db = LK.rdf_current_db(ld)
    db.gc_thread_started = true                     # no Prolog GC thread here: rdf_db.pl is not loaded
    a(s) = _rdf30_atom_ref(ld, s)
    for (s, o) in (("s", "o1"), ("s", "o2"), ("t", "o1"))
        @test LK.rdf_assert3(ld, a(s), a("p"), a(o)) == LK.FTRUE
    end
    erased = db.erased
    created = db.created
    @test created == 3
    var() = LK.PL_new_term_ref(ld)
    retract(s, p, o) =
        (av=LK.PL_new_term_refs(ld, 3);
            @test LK.PL_put_term(ld, av, s) && LK.PL_put_term(ld, av + 1, p) &&
                LK.PL_put_term(ld, av + 2, o);
            LK.rdf_retractall3(ld, av, 3, LK.control_t{_RDF30}(0, UInt(0), nothing)))
    @test retract(var(), a("nothing"), var()) == LK.FTRUE
    @test db.erased == erased
    @test retract(a("s"), var(), var()) == LK.FTRUE
    @test db.erased == erased + 2
    @test retract(a("s"), var(), var()) == LK.FTRUE
    @test db.erased == erased + 2
    @test db.created == created
end

# expected: the C of update_triple
@testset "what an update action makes" begin
    ld, db, atom = _rdf30_setup()
    t = _rdf30_triple(ld, db, atom("s"), atom("p"), atom("o"))
    q = LK.open_query(ld, db)
    up(name, value) =
        LK.update_triple(
            ld, db, _rdf30_compound(ld, name, _rdf30_atom_ref(ld, value)), t, q
        )
    @test up("subject", "s") == (true, nothing)
    @test up("predicate", "p") == (true, nothing)
    @test up("object", "o") == (true, nothing)
    ok, new = up("subject", "s2")
    @test ok && new.subject_id == LK.ATOM_ID(atom("s2"))
    @test new.predicate_r === t.predicate_r && new.object_resource == atom("o")
    ok, new = up("predicate", "q")
    @test ok && new.predicate_r !== t.predicate_r && new.subject_id == t.subject_id
    ok, new = up("object", "o2")
    @test ok && new.object_resource == atom("o2")
    @test t.object_resource == atom("o")            # the old triple is not changed
    ok, new = up("nonsense", "x")
    @test !ok && new === nothing
    @test occursin("rdf_action", _rdf30_ball(ld))
    LK.close_query(ld, db, q)
end
