# ORIGINAL: OWN-S99A's gate - pl-proc.c considerClauseGC (swipl-devel 18168e629eab; src/pl-proc.jl `considerClauseGC!`), the counters it reads
# (`GD->clauses.erased_size_last` and the three factors of pl-setup.c:180-182, `LD->clauses.erased_skipped`, `LD->clauses.cgc_inferences`),
# the count of `visibleClauseCNT` (pl-inline.h:744-749) and the reset in markPredicatesInEnvironments (pl-gc.c:6474).
#   * NO swipl ORACLE: considerClauseGC is the decision of the clause-GC thread's trigger; swipl 10.1.20 answers it from no Prolog goal.
#     Every expected value is read from the C: the first arm (pl-proc.c:2312-2319) is `pending > codesize/space_factor` with unsigned
#     (`size_t`) arithmetic, the second (:2322-2345) runs at most once per 500 inferences.
#   * UNVERIFIED on the kernel: nothing was compiled when these rows were written (edit-only step); the gate decides.
#   * The testset "arm 2" calls `cgc_thread_stats` and `cgc_stats` (src/pl-thread.jl).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - the clauses go through the term layer (a consulted file)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and an engine with the dynamic predicate `cg_d/1` holding the facts `cg_d(1)`, `cg_d(2)`, `cg_d(3)`; the predicate's definition."
function _cg_db()
    f = joinpath(mktempdir(), "cgc1.pl")
    write(f, ":- dynamic cg_d/1.\ncg_d(1).\ncg_d(2).\ncg_d(3).\n")
    gd = LK.PL_global_data{_CG}()
    ld = LK.PL_local_data{_CG}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    # the load leaves erased clauses of the system's dynamic predicates: start from none
    _cg_collect!(gd, ld)
    def =
        LK.isCurrentProcedure(sym_key(lk_sym(_CG, :cg_d)), 1, LK.MODULE_user(gd)).definition
    return gd, ld, def
end

"""
Clause GC that leaves nothing erased. The generation is moved on first: 10.1.20 did not collect a clause erased in the current
one, 10.1.21 does (pl-proc.c ddi_is_garbage).
"""
function _cg_collect!(gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}) where {T}
    @atomic gd._generation += 1
    LK.pl_garbage_collect_clauses!(gd, ld) || error("clause GC failed")
    return nothing
end

"Erase the first `n` clauses of `def` (they stay in the list, flagged)."
function _cg_erase!(gd::LK.PL_global_data{T}, def::LK.Definition{T}, n::Int) where {T}
    c = def.impl_clauses.first_clause
    for _ in 1:n
        @assert LK.retract_clause!(gd, nothing, c.clause, LK.gen_t(0))
        c = c.next
    end
    return nothing
end

@testset "the counters start as setupProlog leaves them (pl-setup.c:180-182)" begin
    gd = LK.PL_global_data{_CG}()
    ld = LK.PL_local_data{_CG}(gd)
    @test gd.clauses_cgc_space_factor == 8
    @test gd.clauses_cgc_stack_factor == 0.03
    @test gd.clauses_cgc_clause_factor == 1.0
    @test gd.clauses_erased_size_last == 0
    @test ld.clauses_erased_skipped == 0 && ld.clauses_cgc_inferences == 0
end

@testset "considerClauseGC!: arm 1, the garbage since the last run (pl-proc.c:2312-2319)" begin
    gd, ld, def = _cg_db()
    # nothing erased: pending 0 is not above anything, and no inference ran, so arm 2 is not entered
    @test LK._statistics_erased(gd)[2] == 0
    @test !LK.considerClauseGC!(gd, ld)
    _cg_erase!(gd, def, 1)
    erased = LK._statistics_erased(gd)[2]
    @test erased > 0                                         # non-vacuity: there is garbage
    codesize = gd.statistics_codes * sizeof(LK.code)
    @test codesize > 0
    # a factor so large that codesize/factor is 0: any pending size is above it
    gd.clauses_cgc_space_factor = typemax(Int)
    @test LK.considerClauseGC!(gd, ld)
    # as after a run (erased_size_last == erased_size): pending 0
    gd.clauses_erased_size_last = erased
    @test !LK.considerClauseGC!(gd, ld)
    # size_t arithmetic: a last size above the current one wraps to a huge pending size
    gd.clauses_erased_size_last = erased + 1
    @test LK.considerClauseGC!(gd, ld)
    # space_factor 0 (and below) switches the arm off, whatever is pending
    gd.clauses_erased_size_last = 0
    gd.clauses_cgc_space_factor = 0
    @test !LK.considerClauseGC!(gd, ld)
    # the comparison is `pending > codesize/factor`, strict: with the factor codesize the quotient is 1, a pending size of 1 is not above it
    gd.clauses_cgc_space_factor = codesize
    @test erased >= 2
    gd.clauses_erased_size_last = erased - 1                 # pending == 1
    @test !LK.considerClauseGC!(gd, ld)
    gd.clauses_erased_size_last = erased - 2                 # pending == 2
    @test LK.considerClauseGC!(gd, ld)
    # not while the halt is cleaning up
    gd.halt_cleaning = LK.CLN_DATA
    @test !LK.considerClauseGC!(gd, ld)
    gd.halt_cleaning = LK.CLN_NORMAL
end

@testset "a new database has nothing erased by the boot in a thread-local predicate" begin
    # the engine that boots the template ends with its instances (free_prolog_thread): the next engine of thread 1 finds none of them
    gd = LK.PL_global_data{_CG}()
    left = 0
    for m in gd.modules, (_, proc) in m.procedures
        def = proc.definition
        def.local_ === nothing && continue
        for b in def.local_.blocks
            block = @atomic :acquire b.v
            block === nothing || (left += count(!isnothing, block))
        end
    end
    @test left == 0
end

@testset "a clause erased in a thread-local predicate counts: GD->clauses.erased, erased_size" begin
    f = joinpath(mktempdir(), "cgc2.pl")
    write(f, ":- thread_local cg_t/1.\ncg_t(1).\ncg_t(2).\n")
    gd = LK.PL_global_data{_CG}()
    ld = LK.PL_local_data{_CG}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    _cg_collect!(gd, ld)
    n0, s0 = LK._statistics_erased(gd)
    @test (n0, s0) == (0, 0)
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_CG, :cg_t)), 1, LK.MODULE_user(gd))
    def = LK.getProcDefinition(gd, ld, proc)                 # this thread's instance
    @test (def.flags & LK.P_LOCALISED) != 0
    @test LK.retract_clause!(gd, ld, def.impl_clauses.first_clause.clause, LK.gen_t(0))
    @test !haskey(gd.procedures_dirty, def)                  # its owner's local clause GC collects it
    # swipl 11.1.0: erased_clauses goes up by 1 and erased_clause_space by 112, garbage_collect_clauses/0 takes both back
    n1, s1 = LK._statistics_erased(gd)
    @test n1 == 1 && s1 > 0
    _cg_collect!(gd, ld)
    @test LK._statistics_erased(gd) == (0, 0)
end

@testset "considerClauseGC!: arm 2 is not entered before the inferences pass the mark (pl-proc.c:2322)" begin
    gd, ld, def = _cg_db()
    ld.clauses_erased_skipped = 10^9                        # would decide for GC if arm 2 ran
    ld.statistics.inferences = 100
    ld.clauses_cgc_inferences = 100                          # `inferences > cgc_inferences` is strict
    @test !LK.considerClauseGC!(gd, ld)
    @test ld.clauses_cgc_inferences == 100                   # untouched
    ld.clauses_cgc_inferences = 101
    @test !LK.considerClauseGC!(gd, ld)
    @test ld.clauses_cgc_inferences == 101
end

# needs cgc_stats and cgc_thread_stats (src/pl-thread.jl), whose sum of ld.clauses_erased_skipped these rows read
@testset "considerClauseGC!: arm 2, the cost of skipping erased clauses" begin
    gd, ld, def = _cg_db()
    ld.statistics.inferences = 1000
    ld.clauses_cgc_inferences = 0
    ld.clauses_erased_skipped = 0
    # 0 skipped is not above (local stack * 0.03 + dirty clauses * 1.0), whatever those are
    @test !LK.considerClauseGC!(gd, ld)
    @test ld.clauses_cgc_inferences == 1500                  # inferences + 500, set before the decision
    # the mark moved: the next call within the 500 inferences is not entered
    ld.clauses_erased_skipped = 10^9
    @test !LK.considerClauseGC!(gd, ld)
    @test ld.clauses_cgc_inferences == 1500
    # past the mark, many skipped erased clauses: collect
    ld.statistics.inferences = 1501
    @test LK.considerClauseGC!(gd, ld)
    @test ld.clauses_cgc_inferences == 2001
    # the factors are what the sum is compared with: a skipped count of 5 against dirty clauses * factor
    _cg_erase!(gd, def, 1)
    ld.statistics.inferences = 3000
    dirty = gd.clauses_dirty
    @test dirty == 2                                         # cg_d is registered dirty with its 2 remaining clauses
    gd.clauses_cgc_stack_factor = 0.0
    gd.clauses_cgc_clause_factor = 1.0
    ld.clauses_erased_skipped = dirty                        # equal: not above
    @test !LK.considerClauseGC!(gd, ld)
    ld.statistics.inferences = 4000
    ld.clauses_erased_skipped = dirty + 1
    @test LK.considerClauseGC!(gd, ld)
    ld.statistics.inferences = 5000
    gd.clauses_cgc_clause_factor = 2.0                       # dirty * 2.0 == dirty + 2 > dirty + 1: no longer above
    @test !LK.considerClauseGC!(gd, ld)
    # not while the halt is cleaning up
    ld.statistics.inferences = 6000
    gd.clauses_cgc_clause_factor = 0.0
    ld.clauses_erased_skipped = 10^9
    gd.halt_cleaning = LK.CLN_DATA
    @test !LK.considerClauseGC!(gd, ld)
    gd.halt_cleaning = LK.CLN_NORMAL
    # clause GC already running: cgc_thread_stats answers false
    ld.statistics.inferences = 7000
    @atomic gd.clauses_cgc_active = true
    @test !LK.considerClauseGC!(gd, ld)
    @atomic gd.clauses_cgc_active = false
    ld.statistics.inferences = 8000
    @test LK.considerClauseGC!(gd, ld)
end

@testset "GD->clauses.dirty: the clauses of the predicates registered dirty" begin
    gd, ld, def = _cg_db()
    @test gd.clauses_dirty == 0
    _cg_erase!(gd, def, 2)
    @test haskey(gd.procedures_dirty, def)
    @test gd.clauses_dirty == def.impl_clauses.number_of_clauses == 1
end

@testset "pl_garbage_collect_clauses! records the size left (pl-proc.c:2957)" begin
    gd, ld, def = _cg_db()
    _cg_erase!(gd, def, 1)
    gd.clauses_erased_size_last = 55                         # a stale value: the run replaces it
    erased = LK._statistics_erased(gd)[2]
    @test erased > 0
    # an enumeration that sees the clause: the run keeps it (pl-proc.c ddi_is_garbage) and records its size
    seen = LK.definition_ref{_CG}(def, LK.global_generation(gd) - 1)
    LK.pushPredicateAccessObj!(ld, gd, def)
    LK._set_def_ref!(ld.predicate_references, @atomic(ld.predicate_references.top), seen)
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test gd.clauses_erased_size_last == LK._statistics_erased(gd)[2] == erased
    gd.clauses_erased_size_last = 55
    LK.popPredicateAccess!(ld, def)
    # SYNC: 10.1.21: erased in the current generation and seen by nobody: it is garbage
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test gd.clauses_erased_size_last == LK._statistics_erased(gd)[2] == 0   # everything was unlinked: nothing is pending
    # a collection that finds nothing dirty does not touch it
    gd.clauses_erased_size_last = 77
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test gd.clauses_erased_size_last == 77
end

@testset "visibleClauseCNT counts the clauses a search skips (pl-inline.h:744-749)" begin
    gd, ld, def = _cg_db()
    c1 = def.impl_clauses.first_clause.clause
    c2 = def.impl_clauses.first_clause.next.clause
    @test LK.retract_clause!(gd, nothing, c1, LK.gen_t(0))
    gen = LK.global_generation(gd)
    @test ld.clauses_erased_skipped == 0
    @test LK.visibleClauseCNT(ld, c2, gen)                   # visible: not counted
    @test ld.clauses_erased_skipped == 0
    @test !LK.visibleClauseCNT(ld, c1, gen)                  # erased: counted
    @test ld.clauses_erased_skipped == 1
    @test !LK.visibleClauseCNT(ld, c1, gen)
    @test ld.clauses_erased_skipped == 2
    # the form without the engine keeps no count
    @test !LK.visibleClauseCNT(c1, gen, ld.reload_generation)
    @test ld.clauses_erased_skipped == 2
end

@testset "a clause search adds what it skips to its thread's count (pl-index.c next_clause_unindexed, setClauseChoice)" begin
    gd, ld, def = _cg_db()
    r1 = def.impl_clauses.first_clause
    r2 = r1.next
    @test LK.retract_clause!(gd, nothing, r1.clause, LK.gen_t(0))
    @test LK.retract_clause!(gd, nothing, r2.next.clause, LK.gen_t(0))
    ld.clauses_erased_skipped = 0
    argv = LK.argv_frame(ld, LK.PL_new_term_refs(ld, 1))     # cg_d(_): no key
    chp = LK.ClauseChoice{_CG}(nothing, LK.word(0))
    gen = LK.global_generation(gd)
    # the search passes cg_d(1), answers cg_d(2) and passes cg_d(3) when it looks for the next one
    @test LK.firstClause!(ld, argv, gen, def, chp) === r2
    @test ld.clauses_erased_skipped == 2
    @test LK.nextClause!(ld, chp, argv, gen, def) === nothing
    @test ld.clauses_erased_skipped == 2                     # counted once
end

@testset "markPredicatesInEnvironments! resets the skipped count (pl-gc.c:6474)" begin
    gd, ld, def = _cg_db()
    ld.clauses_erased_skipped = 7
    LK.markPredicatesInEnvironments!(ld, gd)
    @test ld.clauses_erased_skipped == 0
end
