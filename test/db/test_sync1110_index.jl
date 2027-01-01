# ORIGINAL: white-box rows for the changes of pl-index.c and pl-index.h from V10.1.21 to af9e2e7e (11.1.0); the functions are static in
# upstream, and the installed swipl is 10.1.20, so the expected values are read off the C text at af9e2e7e.
# test/db/test_sync1110_index.jl — the static fast path of `firstClause!`/`nextClause!`, goals that see erased clauses, the count of the
# indexes being filled, and the indexes that are retired.
include(joinpath(@__DIR__, "index_testlib.jl"))

# TERM TYPES PER CHUNK: ALL — the keys of the fast path follow the term type: src/pl-index.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SYX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_syxs(n) = lk_sym(_SYX, Symbol(n))
_syxe(f, xs...) = mk_expr(_SYX, _SYX[_syxs(f), xs...])
_syxv(i) = lk_var(_SYX, UInt64(i))

"The answers of `goal` in generation `gen`, as heads; the candidates are the search's."
function _syx_search(p::IxPred{_SYX}, goal::_SYX, gen::LK.gen_t)::Vector{_SYX}
    chp = LK.ClauseChoice{_SYX}(nothing, LK.word(0))
    out = _SYX[]
    ld = p.db.ld
    ix_with_argv(ld, goal) do argv
        c = LK.firstClause!(ld, argv, gen, p.def, chp)
        while c !== nothing
            a = ix_answer(ld, goal, c.clause::LK.Clause{_SYX})
            a === nothing || push!(out, a)
            chp.cref === nothing && break
            c = LK.nextClause!(ld, chp, argv, gen, p.def)
        end
    end
    return out
end

"The clauses in the clause list of `p`, erased or not."
function _syx_clauses(p::IxPred{_SYX})
    out = LK.Clause{_SYX}[]
    c = p.def.impl_clauses.first_clause
    while c !== nothing
        push!(out, c.clause::LK.Clause{_SYX})
        c = c.next
    end
    return out
end

"Retract clause `cl` outside a transaction."
function _syx_retract!(p::IxPred{_SYX}, cl::LK.Clause{_SYX})
    LK.retract_clause!(p.db.gd, p.db.ld, cl, LK.gen_t(0)) || error("not retracted")
    return nothing
end

"A dynamic predicate `name(a1) .. name(an)`."
function _syx_dynamic(name::Symbol, n::Int)
    p = ix_pred(_SYX, name, 1; dynamic=true)
    foreach(i -> ix_assertz!(p, _syxe(name, _syxs("a$i"))), 1:n)
    return p
end

"The live indexes of `p`."
function _syx_indexes(p::IxPred{_SYX})
    cip = p.def.impl_clauses.clause_indexes
    cip === nothing && return LK.ClauseIndex{_SYX}[]
    return LK.ClauseIndex{_SYX}[ci for ci in cip if ci !== nothing]
end

"A search context for a goal of generation `gen`, with the transaction state `tr`."
_syx_ctx(p::IxPred{_SYX}, gen, tr=LK.ld_transaction{_SYX}()) = LK.index_context{_SYX}(
    LK.gen_t(gen), p.def, nothing, 0, LK._TOP_POSITION, false, LK.gen_t(0), tr,
    p.db.gd.clause_index
)

"An index on argument 1 that is not in any array; not realised."
_syx_table(p::IxPred{_SYX}) = LK.newClauseIndexTable(
    LK.hash_hints(20.0f0, false, 0x04, (0x01, 0x00, 0x00, 0x00)), false, _syx_ctx(p, 0)
)

_syx_done(t::Task, secs) = timedwait(() -> istaskdone(t), secs) === :ok

# first: a fill that is not counted off makes the next assert or retract of the predicate wait for ever, so the count is looked at before
# each of them and none is made while it is not zero (a failing testset ends the file). The database is not booted: the boot itself asserts
# into predicates it has indexed, and would wait there before this test had looked
@testset "syx0: a filled index is counted off (pl-index.c done_index_fill)" begin
    gd = LK.setupProlog(_SYX)
    db = IxDB{_SYX}(gd, LK.PL_local_data{_SYX}(gd))
    p = ix_pred(_SYX, :syx0, 1; dynamic=true, db=db)
    for i in 1:20
        (@atomic p.def.filling) == 0 || break
        ix_assertz!(p, _syxe(:syx0, _syxs("a$i")))
    end
    @test (@atomic p.def.filling) == 0
    goal = _syxe(:syx0, _syxs(:a7))
    @test length(_syx_search(p, goal, LK.global_generation(p.db.gd))) == 1
    @test !isempty(_syx_indexes(p))
    @test (@atomic p.def.filling) == 0
end

@testset "syx1: matching_clause: the first match and an alternative within the look-ahead" begin
    chain(ks) =
        foldr((k, next) -> LK.ClauseRef{_SYX}(next, k, nothing, nothing), ks; init=nothing)
    conf(n) = LK.clause_index_conf(0.0f0, 0.0f0, 0.0f0, n, 10)
    ks = LK.word[7, 1, 2, 3, 4, 7]
    c, n = LK.matching_clause(chain(ks), LK.word(7), conf(100))
    @test c.key == 7 && c.next.key == 1 && n.key == 7
    # `--maxsearch == 0` stops at the third clause after the match
    c, n = LK.matching_clause(chain(ks), LK.word(7), conf(3))
    @test c.key == 7 && n.key == 3
    # the search for the match itself has no limit
    c, n = LK.matching_clause(chain(ks), LK.word(4), conf(1))
    @test c.key == 4 && n.key == 7
    # key 0 matches every key; nothing after the match, no match, no list
    c, n = LK.matching_clause(chain(LK.word[1, 0, 7]), LK.word(7), conf(100))
    @test c.key == 0 && n.key == 7
    @test LK.matching_clause(chain(ks), LK.word(2), conf(100))[2] === nothing
    @test LK.matching_clause(chain(ks), LK.word(9), conf(100)) === (nothing, nothing)
    @test LK.matching_clause(chain(LK.word[]), LK.word(9), conf(100)) === (nothing, nothing)
end

@testset "syx2: the static fast path does not build an index context" begin
    p = ix_pred(_SYX, :s, 2)
    foreach(
        i -> ix_assertz!(
            p, _syxe(:s, i == 3 ? _syxe(:f, _syxs(:b)) : _syxs("a$i"), _syxs("v$i"))
        ),
        1:3
    )
    @test length(ix_call(p, _syxe(:s, _syxs(:a2), _syxv(1)))) == 1
    @test LK.is_clean_definition(p.def)
    clist, ld = p.def.impl_clauses, p.db.ld
    gen = LK.global_generation(p.db.gd)
    @test !clist.unindexed && clist.primary_index == 0
    # the context is marked in use: the general search refuses, the fast path does not look at it
    n(goal) = length(_syx_search(p, goal, gen))
    general(goal) = @test_throws AssertionError n(goal)
    ld.index_ctx.active = true
    try
        @test n(_syxe(:s, _syxs(:a2), _syxv(1))) == 1                      # an atom
        @test n(_syxe(:s, _syxe(:f, _syxv(2)), _syxv(1))) == 1              # a compound: its functor
        @test n(_syxe(:s, _syxs(:zz), _syxv(1))) == 0                      # no clause: an answer too
        general(_syxe(:s, lk_gnd(_SYX, 2.5), _syxv(1)))                    # a float
        general(_syxe(:s, lk_gnd(_SYX, "a2"), _syxv(1)))                   # a string
        # unbound: only when the candidate indexes are fixed and there is no index
        clist.clause_indexes = nothing
        clist.fixed_indexes = false
        general(_syxe(:s, _syxv(2), _syxv(1)))
        clist.fixed_indexes = true
        @test n(_syxe(:s, _syxv(2), _syxv(1))) == 3
        # a predicate that cannot be indexed
        clist.unindexed = true
        @test n(_syxe(:s, _syxs(:a2), _syxv(1))) == 1
        clist.unindexed = false
        # more than MIN_CLAUSES_FOR_INDEX clauses: 3 are not more than 3, and more than 2
        p.db.gd.clause_index.min_clauses = 3
        @test n(_syxe(:s, _syxs(:a2), _syxv(1))) == 1
        p.db.gd.clause_index.min_clauses = 2
        general(_syxe(:s, _syxs(:a2), _syxv(1)))
        p.db.gd.clause_index.min_clauses = 10
        # a dirty, a reloading and a dynamic predicate need the generation
        for bit in (LK.P_DIRTYREG, LK.P_RELOADING, LK.P_DYNAMIC)
            LK.set(p.def, bit)
            @test !LK.is_clean_definition(p.def)
            general(_syxe(:s, _syxs(:a2), _syxv(1)))
            LK.clear(p.def, bit)
        end
    finally
        ld.index_ctx.active = false
    end
end

@testset "syx3: a duplicate primary key is the general search's" begin
    p = ix_pred(_SYX, :d, 2)
    foreach(a -> ix_assertz!(p, _syxe(:d, _syxs(a), _syxs(:x))), (:a, :a, :b))
    goal = _syxe(:d, _syxs(:a), _syxv(1))
    @test length(ix_call(p, goal)) == 2
    @test p.def.impl_clauses.primary_index == 0
    gen = LK.global_generation(p.db.gd)
    p.db.ld.index_ctx.active = true
    @test_throws AssertionError _syx_search(p, goal, gen)
    @test length(_syx_search(p, _syxe(:d, _syxs(:b), _syxv(1)), gen)) == 1
    p.db.ld.index_ctx.active = false
    @test length(_syx_search(p, goal, gen)) == 2
end

@testset "syx4: sees_erased and index_covers" begin
    p = _syx_dynamic(:g, 1)
    base = LK.GEN_TRANSACTION_BASE
    tr = LK.ld_transaction{_SYX}()
    tr.generation = base + 5
    tr.gen_start = LK.gen_t(12)
    p.def.last_erased = LK.gen_t(10)
    @test [LK.sees_erased(_syx_ctx(p, g)) for g in (9, 10, 11)] == [true, false, false]
    # a goal of the transaction: older than our last change, else as a goal of the start generation
    @test LK.sees_erased(_syx_ctx(p, base + 4, tr))
    @test !LK.sees_erased(_syx_ctx(p, base + 5, tr))
    p.def.last_erased = LK.gen_t(13)
    @test LK.sees_erased(_syx_ctx(p, base + 5, tr))
    # index_keeps_erased: the outermost level of a dynamic predicate
    ctx = _syx_ctx(p, 9)
    @test LK.index_keeps_erased(ctx)
    ctx.depth = 1
    @test !LK.index_keeps_erased(ctx)
    ctx.depth = 0
    LK.clear(p.def, LK.P_DYNAMIC)
    @test !LK.index_keeps_erased(ctx)
    LK.set(p.def, LK.P_DYNAMIC)

    ci = _syx_table(p)
    @test LK.index_good_from(ci) == LK.GOOD_NEVER == typemax(Int64)
    @test LK.index_covers(ci, _syx_ctx(p, 0))
    ci.skipped_erased = LK.gen_t(10)
    @test [LK.index_covers(ci, _syx_ctx(p, g)) for g in (9, 10, 11)] == [false, true, true]
    @test LK.index_covers(ci, _syx_ctx(p, base + 4, tr))              # gen_start 12
    ci.skipped_tr = true
    @test !LK.index_covers(ci, _syx_ctx(p, base + 4, tr))
    @test LK.index_covers(ci, _syx_ctx(p, base + 5, tr))
    @test LK.index_covers(ci, _syx_ctx(p, 11))
    tr.gen_start = LK.gen_t(9)
    @test !LK.index_covers(ci, _syx_ctx(p, base + 5, tr))
end

@testset "syx5: an old goal's index holds the erased clause" begin
    p = _syx_dynamic(:q, 20)
    old = LK.global_generation(p.db.gd)
    _syx_retract!(p, _syx_clauses(p)[5])
    new = LK.global_generation(p.db.gd)
    @test new == old + 1 == p.def.last_erased
    @test length(_syx_search(p, _syxe(:q, _syxs(:a5)), old)) == 1
    ci = only(_syx_indexes(p))
    @test ci.keeps_erased && !ci.skipped_tr && ci.skipped_erased == 0
    @test LK.index_good_from(ci) == LK.GOOD_ALWAYS
    # as if the clause was erased after the index was made: in its bucket, and the bucket dirty
    @test ci.size == 20 && ci.dirty == 1 && sum(b -> b.dirty, ci.entries) == 1
    @test ci.resize_above == 40 && ci.resize_below == 19 ÷ 4
    @test LK.indexed_clauses(ci, p.def.impl_clauses) == 20
    # the other goals use it as well
    @test isempty(_syx_search(p, _syxe(:q, _syxs(:a5)), new))
    @test length(_syx_search(p, _syxe(:q, _syxs(:a6)), new)) == 1
    @test only(_syx_indexes(p)) === ci
    @test (@atomic p.def.filling) == 0
    # the old goal assessed the argument for itself
    @test (@atomic p.def.erased_args)[1].assessed
    @test !((@atomic :acquire p.def.impl_clauses.args)::Vector{LK.arg_info})[1].assessed
end

@testset "syx6: an index that skipped an erased clause is replaced for an old goal" begin
    p = _syx_dynamic(:q, 20)
    old = LK.global_generation(p.db.gd)
    _syx_retract!(p, _syx_clauses(p)[5])
    new = LK.global_generation(p.db.gd)
    @test length(_syx_search(p, _syxe(:q, _syxs(:a6)), new)) == 1
    ci = only(_syx_indexes(p))
    @test !ci.keeps_erased && ci.size == 19 && ci.dirty == 0
    @test ci.skipped_erased == new && LK.index_good_from(ci) == Int64(new)
    @test LK.indexed_clauses(ci, p.def.impl_clauses) == 19
    # a goal that is not old keeps it
    @test isempty(_syx_search(p, _syxe(:q, _syxs(:a5)), new))
    @test only(_syx_indexes(p)) === ci
    # the old goal must see a5
    @test length(_syx_search(p, _syxe(:q, _syxs(:a5)), old)) == 1
    ci2 = only(_syx_indexes(p))
    @test ci2 !== ci && ci2.keeps_erased && ci2.size == 20
end

@testset "syx15: an old goal of a static predicate scans the clause list" begin
    p = _syx_dynamic(:q, 20)
    old = LK.global_generation(p.db.gd)
    _syx_retract!(p, _syx_clauses(p)[5])
    new = LK.global_generation(p.db.gd)
    @test length(_syx_search(p, _syxe(:q, _syxs(:a6)), new)) == 1
    ci = only(_syx_indexes(p))
    LK.clear(p.def, LK.P_DYNAMIC)
    LK.set(p.def, LK.P_DIRTYREG)
    @test length(_syx_search(p, _syxe(:q, _syxs(:a5)), old)) == 1
    @test isempty(_syx_search(p, _syxe(:q, _syxs(:a5)), new))
    @test only(_syx_indexes(p)) === ci && !ci.keeps_erased
end

@testset "syx7: every clause is erased" begin
    p = _syx_dynamic(:r, 3)
    old = LK.global_generation(p.db.gd)
    foreach(cl -> _syx_retract!(p, cl), _syx_clauses(p))
    new = LK.global_generation(p.db.gd)
    @test p.def.impl_clauses.number_of_clauses == 0
    @test LK.no_visible_clause(p.def.impl_clauses, _syx_ctx(p, new))
    @test !LK.no_visible_clause(p.def.impl_clauses, _syx_ctx(p, old))
    @test isempty(_syx_search(p, _syxe(:r, _syxv(1)), new))
    @test isempty(_syx_indexes(p))
    @test length(_syx_search(p, _syxe(:r, _syxv(1)), old)) == 3
    @test length(_syx_search(p, _syxe(:r, _syxs(:a2)), old)) == 1
    @test isempty(_syx_search(p, _syxe(:r, _syxs(:a2)), new))
end

@testset "syx8: the argument cannot be indexed with the erased clauses" begin
    p = ix_pred(_SYX, :u, 1; dynamic=true)
    foreach(i -> ix_assertz!(p, _syxe(:u, _syxv(i))), 1:12)
    foreach(i -> ix_assertz!(p, _syxe(:u, _syxs("a$i"))), 1:12)
    old = LK.global_generation(p.db.gd)
    foreach(cl -> _syx_retract!(p, cl), _syx_clauses(p)[1:12])
    new = LK.global_generation(p.db.gd)
    goal = _syxe(:u, _syxs(:a3))
    @test length(_syx_search(p, goal, new)) == 1
    ci = only(_syx_indexes(p))
    # more than ci_max_var_fraction of the clauses have a variable: no index with them, the clause list is scanned
    @test length(_syx_search(p, goal, old)) == 13
    @test only(_syx_indexes(p)) === ci && !ci.keeps_erased
    ea = @atomic p.def.erased_args
    @test ea[1].assessed && ea[1].speedup == 0.0f0
    @test ((@atomic :acquire p.def.impl_clauses.args)::Vector{LK.arg_info})[1].speedup >
        1.5f0
    @test LK.erased_args_unindexable!(p.db.gd, 1, p.def.impl_clauses, ci, _syx_ctx(p, old))
    # an index on two arguments is not assessed: it may be replaced
    ci2 = _syx_table(p)
    ci2.args = (0x01, 0x02, 0x00, 0x00)
    @test !LK.erased_args_unindexable!(
        p.db.gd, 1, p.def.impl_clauses, ci2, _syx_ctx(p, old)
    )
end

@testset "syx9: fill_erased_clause! tells what it skipped" begin
    p = _syx_dynamic(:q, 1)
    cl = only(_syx_clauses(p))
    ci = _syx_table(p)
    LK.realize_clause_index!(ci)
    for (gen, want) in
        ((LK.gen_t(7), (true, false)), (LK.GEN_TRANSACTION_BASE, (false, true)))
        ef = LK.erased_fill(false, false, UInt32(0))
        cl.generation_erased = gen
        LK.fill_erased_clause!(p.db.gd, ci, cl, false, ef)
        @test (ef.skipped, ef.skipped_tr) == want && ef.kept == 0 && ci.size == 0
    end
    # a clause without a key is in all buckets, each dirty, and does not count
    v = ix_pred(_SYX, :v, 1; dynamic=true)
    ix_assertz!(v, _syxe(:v, _syxv(1)))
    ef = LK.erased_fill(false, false, UInt32(0))
    LK.fill_erased_clause!(v.db.gd, ci, only(_syx_clauses(v)), true, ef)
    @test all(b -> b.head !== nothing && b.dirty == 1, ci.entries)
    @test ci.dirty == ci.buckets == 32 && ci.size == 0 && ef.kept == 0
end

@testset "syx10: waitIndexFills waits until no index is being filled" begin
    p = _syx_dynamic(:q, 1)
    gd, def = p.db.gd, p.def
    @test LK.waitIndexFills(gd, def) === nothing
    LK.start_index_fill!(def)
    LK.start_index_fill!(def)
    waiter = Threads.@spawn LK.waitIndexFills(gd, def)
    @test !_syx_done(waiter, 0.2)
    LK.done_index_fill!(gd, def)
    @test !_syx_done(waiter, 0.2)
    LK.done_index_fill!(gd, def)
    @test _syx_done(waiter, 30)
    @test (@atomic def.filling) == 0
end

@testset "syx11: wait_for_index! fills an index of the array and gives up any other" begin
    p = _syx_dynamic(:q, 20)
    gd, def, clist = p.db.gd, p.def, p.def.impl_clauses
    ctx = _syx_ctx(p, LK.global_generation(gd))
    ci = _syx_table(p)
    LK.wait_for_index!(gd, ci, clist, ctx)                          # deleted: nobody will fill it
    @test ci.invalid && !ci.incomplete && ci.entries === nothing
    ci = _syx_table(p)
    LK.insertIndex!(def, clist, ci)
    @test LK.index_in_clist(clist, ci)
    LK.wait_for_index!(gd, ci, clist, ctx)
    @test !ci.invalid && !ci.incomplete && ci.size == 20
    @test (@atomic def.filling) == 0
end

@testset "syx12: an invalid index is skipped until it is retired" begin
    p = _syx_dynamic(:q, 20)
    gd, def, clist = p.db.gd, p.def, p.def.impl_clauses
    @test length(_syx_search(p, _syxe(:q, _syxs(:a6)), LK.global_generation(gd))) == 1
    ci = only(_syx_indexes(p))
    hints = LK.hash_hints(1.0f0, false, 0x00, ci.args)
    @test LK.get_existing_index(clist.clause_indexes, hints) === ci
    @test length(LK.unify_index_pattern(def)) == 1
    ci.invalid = true
    @test LK.UNUSABLECI(ci) && LK.UNUSABLECI(nothing)
    @test LK.get_existing_index(clist.clause_indexes, hints) === nothing
    @test LK.unify_index_pattern(def) === nothing
    ix_assertz!(p, _syxe(:q, _syxs(:a21)))                            # not added to it
    @test ci.size == 20
    @test LK.index_after(clist, ci)[2] == 2
    ea = LK.erased_arg_info!(def)
    ea[1].assessed = true
    LK.retireIndex!(gd, def, clist, ci)
    @test !LK.index_in_clist(clist, ci) && LK.index_after(clist, ci)[2] == 0
    @test !ea[1].assessed                                           # replaceIndex() forgets both assessments
    @test LK.retireIndex!(gd, def, clist, ci) === nothing           # already removed
end

@testset "syx13: the assessments of the old goals" begin
    p = _syx_dynamic(:q, 2)
    def = p.def
    @test (@atomic def.erased_args) === nothing
    @test LK.clear_erased_assessments!(def) === nothing
    ea = LK.erased_arg_info!(def)
    @test length(ea) == 1 && !ea[1].assessed && LK.erased_arg_info!(def) === ea
    for reset! in (LK.clearTriedIndexes!, LK.reconsiderIndexes!)
        ea[1].assessed = true
        reset!(def)
        @test !ea[1].assessed
    end
    ddi = LK.dirty_def_info{_SYX}(UInt16(0), UInt16(0), def, LK.gen_t[])
    ea[1].assessed = true
    LK.cleanClauseIndexes!(p.db.gd, def, def.impl_clauses, ddi, LK.gen_t(1))
    @test !ea[1].assessed
    # assessed_clauses
    clist = def.impl_clauses
    clist.erased_clauses = UInt(5)
    @test LK.assessed_clauses(clist, false) == 2 && LK.assessed_clauses(clist, true) == 7
    clist.erased_clauses = UInt(0)
end

@testset "syx14: cleanClauseIndex! drops an index dimensioned for clauses that are gone" begin
    for (keeps, buckets, n, dropped) in (
        (true, 256, 20, true), (false, 256, 20, false), (true, 128, 20, false),
        (true, 64, 7, false), (true, 128, 7, true)
    )
        p = _syx_dynamic(:q, 20)
        gd, def, clist = p.db.gd, p.def, p.def.impl_clauses
        _syx_search(p, _syxe(:q, _syxs(:a6)), LK.global_generation(gd))
        ci = only(_syx_indexes(p))
        ci.keeps_erased = keeps
        ci.buckets = UInt32(buckets)                                # n clauses: below buckets/8, and not below resize_below
        clist.number_of_clauses = UInt32(n)
        @test n >= ci.resize_below
        ddi = LK.dirty_def_info{_SYX}(UInt16(0), UInt16(0), def, LK.gen_t[])
        LK.cleanClauseIndex!(gd, def, clist, ci, ddi, LK.gen_t(1))
        @test LK.index_in_clist(clist, ci) == !dropped
    end
end

"`f` runs in a second task while an index of `p` is counted as being filled: whether `seen()` kept its value until the fill was counted off."
function _syx_waits_for_fill(f, seen, p::IxPred{_SYX})
    gd, def = p.db.gd, p.def
    before = seen()
    LK.start_index_fill!(def)
    task = Threads.@spawn f()
    waited = !_syx_done(task, 0.2) && seen() == before
    LK.done_index_fill!(gd, def)
    ended = _syx_done(task, 60)
    ended && fetch(task)                                            # an error of `f` is an error here
    return waited && ended && seen() != before
end

@testset "syx16: what adds or erases a clause, and clause GC, wait for the fills; last_erased" begin
    p = _syx_dynamic(:q, 20)
    gd, ld, def, clist = p.db.gd, p.db.ld, p.def, p.def.impl_clauses
    count() = Int(clist.number_of_clauses)
    erased(cl) = (cl.flags & LK.CL_ERASED) != 0
    # assertDefinition_()
    @test _syx_waits_for_fill(count, p) do
        ix_assertz!(p, _syxe(:q, _syxs(:b1)))
    end
    @test count() == 21 && def.last_erased == 0
    _syx_search(p, _syxe(:q, _syxs(:a6)), LK.global_generation(gd))
    ci = only(_syx_indexes(p))
    # retract_clause()
    cl = _syx_clauses(p)[5]
    @test _syx_waits_for_fill(() -> erased(cl), p) do
        LK.retract_clause!(gd, ld, cl, LK.gen_t(0))
    end
    @test def.last_erased == cl.generation_erased == LK.global_generation(gd)
    # cleanDefinition(): the index is cleaned when no other is being filled
    ddi = LK.dirty_def_info{_SYX}(UInt16(0), LK.DDI_MARKING, def, LK.gen_t[])
    @test ci.dirty == 1
    @test _syx_waits_for_fill(() -> ci.dirty, p) do
        LK.cleanDefinition!(gd, ld, def, ddi, LK.global_generation(gd), nothing, Ref(true))
    end
    @test ci.dirty == 0 && ci.size == 20 && only(_syx_indexes(p)) === ci
    # reconsultFinalizePredicate()
    rl = LK.sf_reload{_SYX}(
        IdDict{LK.Procedure{_SYX}, LK.p_reload{_SYX}}(), LK.GEN_RELOAD(ld), 0,
        IdDict{LK.module_t{_SYX}, LK.m_reload{_SYX}}(), UInt32(0)
    )
    r = LK.p_reload{_SYX}(
        def, LK.gen_t(0), nothing, nothing, UInt64(LK.P_MODIFIED), UInt32(0)
    )
    cl = _syx_clauses(p)[5]
    cl.generation_erased = rl.reload_gen                            # what the reload left
    @test _syx_waits_for_fill(() -> erased(cl), p) do
        LK.reconsultFinalizePredicate(gd, ld, rl, def, r)
    end
    @test count() == 19 &&
        def.last_erased == cl.generation_erased == LK.global_generation(gd)
    # removeClausesPredicate(), whose callers hold the lock
    @test _syx_waits_for_fill(count, p) do
        LK.PL_LOCK(gd, LK.L_PREDICATE)
        try
            LK.removeClausesPredicate!(gd, ld, def, 0, false)
        finally
            LK.PL_UNLOCK(gd, LK.L_PREDICATE)
        end
    end
    @test count() == 0 && def.last_erased == LK.global_generation(gd)
    @test (@atomic def.filling) == 0
end

# S13N14FIN-I2 (SYNC: 11.1.3 cbac036f6): a clause without a key stands in the list of every cell, so its retract is passed on to the deep
# indexes of each. No program was found in which a list index has such a clause and keeps its deep indexes (swipl 11.1.3 asked as well),
# so the bucket of a real deep index is given the retract directly.
@testset "a retract without a key reaches the deep indexes of every cell (deleteActiveClauseFromBucket)" begin
    p = ix_pred(_SYX, :syx_deep, 2; dynamic=true)
    for i in 1:100, f in (:a, :b)
        ix_assertz!(p, _syxe(:syx_deep, _syxe(f, _syxs("k$i")), _syxs("v$i")))
    end
    gen = LK.global_generation(p.db.gd)
    for f in (:a, :b)
        @test length(
            _syx_search(p, _syxe(:syx_deep, _syxe(f, _syxs("k50")), _syxv(1)), gen)
        ) == 1
    end
    lists = [ci for ci in _syx_indexes(p) if ci.is_list]
    @test length(lists) == 1
    ndeep = 0
    for cb in lists[1].entries
        cells, c = Any[], cb.head
        while c !== nothing
            push!(cells, c.clauses)
            c = c.next
        end
        deep = [cl for cl in cells if cl.clause_indexes !== nothing]
        isempty(deep) && continue
        ndeep += length(deep)
        before = [cl.number_of_clauses for cl in cells]
        agenda = LK.deleteActiveClauseFromBucket!(cb, LK.word(0))
        @test agenda !== nothing && Set(objectid.(agenda)) == Set(objectid.(deep))
        @test [cl.number_of_clauses for cl in cells] == before .- 1
    end
    @test ndeep >= 1                                        # premise: the searches above built a deep index
end
