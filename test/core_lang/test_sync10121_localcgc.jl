# ORIGINAL: the unit test of the local clause GC of swipl-devel V10.1.21 (pl-proc.c "Local clause GC", pl-setup.c cgc_handler,
# pl-thread.c gcByGCThread). The expected values are read from the C of 10.1.21: the swipl on PATH is 10.1.20, which has no local clause GC.
# test/core_lang/test_sync10121_localcgc.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the clause lists, the thread-local definitions and the engine's local data, on every term type: src/pl-proc.jl, src/pl-setup.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _LC_PL = """
:- thread_local lc_t/1.
:- dynamic lc_d/1.
:- assertz(lc_t(1)), assertz(lc_t(2)), assertz(lc_t(3)).
:- assertz(lc_d(1)), assertz(lc_d(2)), assertz(lc_d(3)).
lc_key(K, V) :- '\$local_clauses'(K, V).
lc_err(E) :- catch('\$local_clauses'(foo, _), error(E, _), true).
"""

"A database with three clauses in the thread-local `lc_t/1` and the dynamic `lc_d/1`; the counts of the local clause GC start from zero."
function _lc_new(extra="")
    f = joinpath(realpath(mktempdir()), "lc.pl")
    write(f, _LC_PL * extra)
    gd = LK.PL_global_data{_LC}()
    ld = LK.PL_local_data{_LC}(gd)
    ld.GD = gd
    gd.clauses_cgc_space_factor = 0                          # considerClauseGC() answers false
    ld.clauses_cgc_inferences = typemax(Int)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    LK.pl_garbage_collect_clauses!(gd, ld)                   # what the load erased
    cl = ld.clauses_local
    cl.erased = cl.threshold = cl.collections = cl.reclaimed = 0
    @atomic ld.gc.sig_pending = UInt64(0)
    return gd, ld, _lc_def(gd, ld, :lc_t)
end
function _lc_def(gd, ld, name)
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_LC, name)), 1, LK.MODULE_user(gd))
    return LK.getProcDefinition(gd, ld, proc)
end
function _lc_clauses(def)
    cs = Any[]
    c = def.impl_clauses.first_clause
    while c !== nothing
        push!(cs, c.clause)
        c = c.next
    end
    return cs
end
_lc_erase!(gd, ld, def, i) = LK.retract_clause!(gd, ld, _lc_clauses(def)[i], LK.gen_t(0))
_lc_pending(ld) =
    ((@atomic ld.gc.sig_pending) & LK.SIGMASK_MASK(LK.SIG_CLAUSE_GC)) != 0
_lc_dirty(gd, def) = haskey(gd.procedures_dirty, def)
_lc_erased(def) = Int(def.impl_clauses.erased_clauses)

@testset "lc01: registerErasedClauses counts the clauses of a thread-local predicate, no other" begin
    gd, ld, def = _lc_new()
    cl = ld.clauses_local
    @test (def.flags & LK.P_LOCALISED) != 0 && length(_lc_clauses(def)) == 3
    @test _lc_erase!(gd, ld, def, 1)
    @test cl.erased == 1 && cl.threshold == 1024
    @test !_lc_dirty(gd, def) && (def.flags & LK.P_DIRTYREG) == 0
    @test _lc_erased(def) == 1 && !_lc_pending(ld)
    d = _lc_def(gd, ld, :lc_d)
    @test _lc_erase!(gd, ld, d, 1)
    @test cl.erased == 1 && _lc_dirty(gd, d)
    # registered globally: left to the global clause GC
    LK.registerDirtyDefinition!(gd, ld, def)
    @test _lc_erase!(gd, ld, def, 2)
    @test cl.erased == 1
    # without an engine there is no count
    gd, _, def = _lc_new()
    @test _lc_erase!(gd, nothing, def, 1)
    @test _lc_dirty(gd, def)
end

@testset "lc02: the signal is raised when the count reaches the threshold" begin
    gd, ld, def = _lc_new()
    cl = ld.clauses_local
    @test !LK.localClauseGCDue(ld)                           # no threshold yet
    cl.threshold = 2
    _lc_erase!(gd, ld, def, 1)
    @test !_lc_pending(ld) && !LK.localClauseGCDue(ld)
    _lc_erase!(gd, ld, def, 2)
    @test _lc_pending(ld) && LK.localClauseGCDue(ld)
    LK.postponeLocalClauseGC(ld)
    @test cl.threshold == 4 && cl.erased == 2 && !LK.localClauseGCDue(ld)
    # abolish and the like count all they erased
    LK.removeClausesPredicate!(gd, ld, def, 0, false)
    @test cl.erased == 3
    # three at once, counted as three
    gd, ld, def = _lc_new()
    LK.removeClausesPredicate!(gd, ld, def, 0, false)
    @test ld.clauses_local.erased == 3
end

@testset "lc03: localClauseGC unlinks the erased clauses and sets the next threshold" begin
    gd, ld, def = _lc_new()
    cl = ld.clauses_local
    c3 = _lc_clauses(def)[3]
    _lc_erase!(gd, ld, def, 1)
    _lc_erase!(gd, ld, def, 2)
    @test LK.localClauseGC(gd, ld) == 2
    @test _lc_clauses(def) == [c3] && _lc_erased(def) == 0
    @test cl.erased == 0 && cl.threshold >= 1024 && !cl.active
    @test cl.collections == 1 && cl.reclaimed == 2
    @test LK.localClauseGC(gd, ld) == 0 && cl.collections == 2 && cl.reclaimed == 2
end

@testset "lc04: a clause this thread can still see stays and counts for the next threshold" begin
    gd, ld, def = _lc_new()
    cl = ld.clauses_local
    dref = LK.pushPredicateAccessObj!(ld, gd, def)
    @test dref.predicate === def
    _lc_erase!(gd, ld, def, 1)
    @test LK.localClauseGC(gd, ld) == 0
    @test _lc_erased(def) == 1 && cl.erased == 1 && cl.threshold >= 1025
    LK.popPredicateAccess!(ld, def)
    @test LK.localClauseGC(gd, ld) == 1 && _lc_erased(def) == 0
    # the definition being walked is skipped
    _lc_erase!(gd, ld, def, 1)
    @atomic ld.thread_info.access_predicate = def
    @test LK.localClauseGC(gd, ld) == 0 && _lc_erased(def) == 1 && cl.erased == 1
    @atomic ld.thread_info.access_predicate = nothing
    @test LK.localClauseGC(gd, ld) == 1
end

@testset "lc05: not in a transaction, not while it runs" begin
    gd, ld, def = _lc_new()
    cl = ld.clauses_local
    _lc_erase!(gd, ld, def, 1)
    ld.transaction.generation = LK.GEN_TRANSACTION_BASE
    @test LK.localClauseGC(gd, ld) == 0
    @test cl.threshold == 2 && cl.collections == 0 && _lc_erased(def) == 1
    ld.transaction.generation = LK.gen_t(0)
    cl.threshold = 1024
    cl.active = true
    @test LK.localClauseGC(gd, ld) == 0 && cl.threshold == 2 && _lc_erased(def) == 1
    cl.active = false
    @test LK.localClauseGC(gd, ld) == 1
end

@testset "lc06: a definition registered for the global clause GC is left to it" begin
    gd, ld, def = _lc_new()
    _lc_erase!(gd, ld, def, 1)
    LK.registerDirtyDefinition!(gd, ld, def)
    @test LK.localClauseGC(gd, ld) == 0 && _lc_erased(def) == 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test _lc_erased(def) == 0 && !_lc_dirty(gd, def)
    # garbage_collect_clauses/0 runs the local clause GC first
    _lc_erase!(gd, ld, def, 1)
    n = ld.clauses_local.collections
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test _lc_erased(def) == 0 && ld.clauses_local.collections == n + 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)             # nothing erased: not run again
    @test ld.clauses_local.collections == n + 1
end

# SYNC 11.0.4: 208da714f: the handler runs there as usual (before: the global clause GC waited, and with a listener the local one)
@testset "lc07: SIG_CLAUSE_GC in a critical section" begin
    gd, ld, def = _lc_new()
    cl = ld.clauses_local
    cl.threshold = 1
    _lc_erase!(gd, ld, def, 1)
    @test _lc_pending(ld)
    LK.startCritical(ld)
    @test LK.PL_handle_signals(ld) == 1
    @test _lc_erased(def) == 0 && !_lc_pending(ld)           # ran, and no predicate is dirty
    # a dirty predicate and no gc thread: the global clause GC runs too
    d = _lc_def(gd, ld, :lc_d)
    _lc_erase!(gd, ld, d, 1)
    cl.threshold = 1
    _lc_erase!(gd, ld, def, 1)
    @test LK.PL_handle_signals(ld) == 1
    @test _lc_erased(def) == 0 && _lc_erased(d) == 0 && !_lc_pending(ld)
    @test LK.endCritical(ld)
    @test LK.PL_handle_signals(ld) == 0
end

@testset "lc08: a listener of `erase` does not postpone it in a critical section" begin
    gd, ld, def = _lc_new("lc_h(_).\n:- prolog_listen(erase, lc_h).\n")
    cl = ld.clauses_local
    cl.threshold = 1
    _lc_erase!(gd, ld, def, 1)
    LK.startCritical(ld)
    @test LK.PL_handle_signals(ld) == 1
    @test _lc_erased(def) == 0 && cl.collections == 1
    LK.endCritical(ld)
end

@testset "lc09: with a gc thread the handler does the local clause GC only" begin
    gd, ld, def = _lc_new(":- set_prolog_flag(gc_thread, true).\n")
    @test !LK.gcByGCThread(ld)                               # none runs
    d = _lc_def(gd, ld, :lc_d)
    _lc_erase!(gd, ld, d, 1)
    _lc_erase!(gd, ld, def, 1)
    gd.thread.gc_id = ld.thread_info.pl_tid                  # as if this running thread were the collector
    try
        @test LK.gcByGCThread(ld)
        LK.cgc_handler(gd, ld, LK.SIG_CLAUSE_GC)
        @test _lc_erased(def) == 1 && _lc_erased(d) == 1     # the threshold is not reached
        ld.clauses_local.threshold = 1
        @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_FALSE  # flag gc_code: false (11.1.0)
        LK.cgc_handler(gd, ld, LK.SIG_CLAUSE_GC)
        @test _lc_erased(def) == 1
        @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_CLAUSE
        LK.cgc_handler(gd, ld, LK.SIG_CLAUSE_GC)
        @test _lc_erased(def) == 0 && _lc_erased(d) == 1
    finally
        gd.thread.gc_id = 0
    end
    LK.cgc_handler(gd, ld, LK.SIG_CLAUSE_GC)
    @test _lc_erased(d) == 0
end

@testset "lc10: a clause erased at the generation clause GC starts at is garbage" begin
    gd, ld, def = _lc_new()
    cl = _lc_clauses(def)[1]
    _lc_erase!(gd, ld, def, 1)
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    e = cl.generation_erased
    @test LK.ddi_is_garbage(ddi, e, cl) && LK.ddi_is_garbage(ddi, e + 1, cl)
    @test !LK.ddi_is_garbage(ddi, e - 1, cl)
    LK.ddi_add_access_gen!(ddi, e)                           # a frame at the generation of the erasure does not see it
    @test LK.ddi_is_garbage(ddi, e, cl)
    LK.ddi_add_access_gen!(ddi, e - 1)
    @test !LK.ddi_is_garbage(ddi, e, cl)
end

"The bindings of the last argument of `goal`, one per answer."
function _lc_ask(ld, name, args...)
    v = lk_var(_LC, UInt64(1))
    t = LK.mk_expr(_LC, _LC[lk_sym(_LC, name), args..., v])
    goal = LK.mk_expr(_LC, _LC[lk_sym(_LC, Symbol(":")), lk_sym(_LC, :user), t])
    return [LK.child(LK.child(a, 3), 2 + length(args)) for a in LK.query_answers(ld, goal)]
end

@testset "lc11: \$local_clauses/2" begin
    gd, ld, def = _lc_new()
    cl = ld.clauses_local
    cl.erased, cl.threshold, cl.collections, cl.reclaimed = 5, 2000, 7, 11
    for (k, v) in ((:erased, 5), (:threshold, 2000), (:collections, 7), (:reclaimed, 11))
        @test lk_value.(_lc_ask(ld, :lc_key, lk_sym(_LC, k))) == [v]
    end
    e = only(_lc_ask(ld, :lc_err))
    @test LK.sym_text(LK.child(e, 1)) == "domain_error"
    @test LK.sym_text(LK.child(e, 2)) == "local_clauses_key" &&
        LK.sym_text(LK.child(e, 3)) == "foo"
end
