# ORIGINAL: the clause reference count of pl-proc.c (acquire_clause, release_clause, freeClauseRef, lingerClauseRef, gcClauseRefs); swipl-devel has no unit test for the count, and no predicate shows it.
# test/db/test_procref1.jl — PROCREF1: the count of a clause's references and the lingering clause references.
#
# EXPECTED VALUES are hand-worked from the C (swipl-devel 18168e629eab, src/pl-proc.c), because swipl cannot be asked:
# no Prolog predicate reports `clause->references` or `GD->clauses.lingering`.
#   * newClauseRef() calls acquire_clause(): a clause asserted into a predicate without an index is held by ONE clause
#     reference (assertDefinition, pl-proc.c), so `references == 1`.
#   * release_clause() lowers the count and, at 0, calls freeClause(), which gives back the source-file references
#     (unallocClause, pl-proc.c:1727-1743): `releaseSourceFileNo(owner)` when owner != source, then `releaseSourceFileNo(source)`.
#   * cleanDefinition() unlinks an erased clause's reference and calls lingerClauseRef(); garbage_collect_clauses ends with
#     gcClauseRefs(), which calls freeClauseRef() for each lingering reference whose predicate no thread walks.
#   * lingerClauseRef() frees at once while `GD->halt.cleaning == CLN_DATA`.
include(joinpath(@__DIR__, "index_testlib.jl"))

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PR = lk_term_type(Union{Int64, Float64, String})
_prs(n) = lk_sym(_PR, Symbol(n))
_prg(v) = lk_gnd(_PR, v)
_pre(f, xs...) = mk_expr(_PR, _PR[_prs(f), xs...])

"The clauses of `def`, in list order (the one extractor of the rows)."
function _pr_list(def::LK.Definition{T})::Vector{LK.Clause{T}} where {T}
    out = LK.Clause{T}[]
    c = def.impl_clauses.first_clause
    while c !== nothing
        push!(out, c.clause::LK.Clause{T})
        c = c.next
    end
    return out
end

"A database with `p/1` dynamic and the facts `p(1) … p(n)` asserted."
function _pr_db(n::Int)
    db = IxDB{_PR}()
    p = ix_pred(_PR, :p, 1; dynamic=true, db=db)
    for i in 1:n
        ix_assertz!(p, _pre(:p, _prg(i)))
    end
    return db, p
end

@testset "PROCREF1: the clause reference count" begin
    @testset "newClauseRef takes a reference" begin
        db, p = _pr_db(2)
        cls = _pr_list(p.def)
        @test length(cls) == 2
        @test all(cl -> cl.references == 1, cls)
        cref = LK.newClauseRef(cls[1], LK.word(0))
        @test cref.clause === cls[1]
        @test cls[1].references == 2                    # one more reference to the same clause
        @test cls[2].references == 1                    # the other clause is not touched
    end

    @testset "acquire_clause! and release_clause!" begin
        db, p = _pr_db(1)
        cl = _pr_list(p.def)[1]
        LK.acquire_clause!(cl)
        @test cl.references == 2
        LK.acquire_clause!(cl)
        @test cl.references == 3
        LK.release_clause!(db.gd, cl)
        @test cl.references == 2
        LK.release_clause!(db.gd, cl)
        @test cl.references == 1
    end

    @testset "the last release frees the clause: its source-file references go back" begin
        db, p = _pr_db(1)
        cl = _pr_list(p.def)[1]
        sf = LK.lookupSourceFile(db.gd, _prs(:procref1_source), true)::LK.SourceFile{_PR}
        ow = LK.lookupSourceFile(db.gd, _prs(:procref1_owner), true)::LK.SourceFile{_PR}
        cl.source_no = UInt32(sf.index)                 # as assert_term() leaves a loaded clause
        cl.owner_no = UInt32(ow.index)
        LK.acquireSourceFile(sf)                        # the clause's own reference to each file
        LK.acquireSourceFile(ow)
        sf0, ow0 = sf.references, ow.references
        LK.acquire_clause!(cl)                          # references == 2
        LK.release_clause!(db.gd, cl)                   # 1: not the last
        @test (sf.references, ow.references) == (sf0, ow0)
        LK.release_clause!(db.gd, cl)                   # 0: freeClause
        @test cl.references == 0
        @test sf.references == sf0 - UInt32(1)
        @test ow.references == ow0 - UInt32(1)
    end

    @testset "owner == source: one reference given back" begin
        db, p = _pr_db(1)
        cl = _pr_list(p.def)[1]
        sf = LK.lookupSourceFile(db.gd, _prs(:procref1_same), true)::LK.SourceFile{_PR}
        cl.source_no = UInt32(sf.index)
        cl.owner_no = UInt32(sf.index)
        LK.acquireSourceFile(sf)                        # one reference, as assert_term() takes
        sf0 = sf.references
        LK.release_clause!(db.gd, cl)                   # references 1 -> 0
        @test sf.references == sf0 - UInt32(1)
    end

    @testset "freeClauseRef! gives back the reference's clause" begin
        db, p = _pr_db(1)
        cl = _pr_list(p.def)[1]
        cref = LK.newClauseRef(cl, LK.word(0))
        @test cl.references == 2
        LK.freeClauseRef!(db.gd, cref)
        @test cl.references == 1
    end

    @testset "lingerClauseRef! and gcClauseRefs!" begin
        db, p = _pr_db(1)
        gd = db.gd
        cl = _pr_list(p.def)[1]
        cref = LK.newClauseRef(cl, LK.word(0))
        @test isempty(gd.clauses_lingering)
        @test gd.clauses_lingering_count == 0
        LK.lingerClauseRef!(gd, cref)
        @test length(gd.clauses_lingering) == 1
        @test gd.clauses_lingering[1] === cref
        @test gd.clauses_lingering_count == 1
        @test cl.references == 2                        # lingering keeps the reference
        LK.gcClauseRefs!(gd)
        @test isempty(gd.clauses_lingering)
        @test gd.clauses_lingering_count == 0
        @test cl.references == 1                        # freeClauseRef gave it back
        LK.gcClauseRefs!(gd)                            # no work
        @test cl.references == 1
    end

    @testset "lingerClauseRef! frees at once while halt cleans the data" begin
        db, p = _pr_db(1)
        gd = db.gd
        cl = _pr_list(p.def)[1]
        cref = LK.newClauseRef(cl, LK.word(0))
        gd.halt_cleaning = LK.CLN_DATA
        LK.lingerClauseRef!(gd, cref)
        gd.halt_cleaning = LK.CLN_NORMAL
        @test isempty(gd.clauses_lingering)
        @test gd.clauses_lingering_count == 0
        @test cl.references == 1
    end

    @testset "predicates_in_use and activePredicate" begin
        db, p = _pr_db(1)
        q = ix_pred(_PR, :q, 1; dynamic=true, db=db)
        @test isempty(LK.predicates_in_use(db.gd))
        @test LK.activePredicate([p.def], p.def)
        @test !LK.activePredicate([q.def], p.def)
        @test !LK.activePredicate(LK.Definition{_PR}[], p.def)
        @test LK.activePredicate([q.def, p.def], p.def)
    end

    @testset "clause GC lingers the unlinked reference and frees it" begin
        db, p = _pr_db(3)
        r = ix_pred(_PR, :r, 1; dynamic=true, db=db)
        cls = _pr_list(p.def)
        cl3 = cls[3]
        @test cl3.references == 1
        ix_retract!(p, _pre(:p, _prg(3)); after=_ -> false)
        ix_assertz!(r, _pre(:r, _prg(1)))               # a newer generation: p(3) is collectable
        before = cl3.references                         # 1 (the list's), plus an index entry if the retract built an index
        @test before >= 1
        ix_gc!(db)
        @test length(_pr_list(p.def)) == 2              # unlinked
        @test cl3.references == before - 1              # the list's reference lingered, then gcClauseRefs gave it back
        @test isempty(db.gd.clauses_lingering)
        @test db.gd.clauses_lingering_count == 0
        @test cls[1].references == 1 && cls[2].references == 1
    end
end
