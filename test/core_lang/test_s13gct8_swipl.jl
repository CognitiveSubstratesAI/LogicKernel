# ORIGINAL: LK-ONLY - the running totals of the clause collector (S13GCT8): `GD->clauses.erased_size`, `GD->clauses.dirty` and
# `GD->statistics.codes` after assert, retract, retractall, abolish, a reload and a collection (pl-proc.c assertDefinition, retract_clause,
# removeClausesPredicate, reconsultFinalizePredicate, cleanDefinition, registerDirtyDefinition, unregisterDirtyDefinition), and the request that
# is not made twice (pl-proc.c:2606-2628 registerDirtyDefinition, pl-thread.c isSignalledGCThread), swipl-devel 18168e629eab.
# allow-new-artifact: S13GCT10, the test of the S13GCT8 counters, asked for by the step's brief
# test/core_lang/test_s13gct8_swipl.jl
#   * NO swipl ORACLE: the sizes are the kernel's bytes, `clauses.dirty` and the request word are read by no Prolog goal. A total is compared
#     with a walk over the clauses (`_s8_walk`), which shares no code with the counters.
#   * No collection starts on its own in the rows on the totals: both arms of considerClauseGC are off (`_s8_env`).
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13GCT10); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - src/pl-proc.jl, src/pl-prims.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S8 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S8_PROGRAM = raw"""
:- dynamic s8a/1, s8r/1, s8x/2, s8b/1, s8c/1.
s8a(1).
s8r(1). s8r(2). s8r(3).
s8x(1, a). s8x(2, b). s8x(3, a).
s8b(1). s8b(f(X, Y, X)) :- s8a(X), s8a(Y).
s8_assert :- assertz(s8a(2)).
s8_retract :- retract(s8r(2)), !.
s8_retractall :- retractall(s8x(_, a)).
s8_abolish :- abolish(s8b/1).
s8_churn :- between(1, 3000, I), assertz(s8c(I)), retract(s8c(_)), fail.
s8_churn.
s8_cgc :- statistics(cgc, N), N > 0.
"""

"A database with the program loaded and nothing erased in it; no clause collection is asked for by the engine."
function _s8_env()
    f = joinpath(realpath(mktempdir()), "s13gct8.pl")
    write(f, _S8_PROGRAM)
    gd = LK.PL_global_data{_S8}()
    ld = LK.PL_local_data{_S8}(gd)
    gd.clauses_cgc_space_factor = 0                          # considerClauseGC: arm 1 off
    ld.clauses_cgc_inferences = typemax(Int)                 # arm 2 not entered
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    _s8_collect!(gd, ld)                                     # what the load erased
    return gd, ld
end

"Clause GC that leaves nothing erased: a clause erased in the current generation is not garbage, so the generation is moved on first."
function _s8_collect!(gd, ld)
    @atomic gd._generation += 1
    LK.pl_garbage_collect_clauses!(gd, ld) || error("clause GC failed")
    return nothing
end

_s8_def(gd, name::Symbol, arity::Int) =
    LK.isCurrentProcedure(sym_key(lk_sym(_S8, name)), arity, LK.MODULE_user(gd)).definition

"Run the goal `name` of the program once."
function _s8_run(gd, ld, name::Symbol)
    goal = LK.mk_expr(
        _S8, _S8[lk_sym(_S8, :(:)), lk_sym(_S8, :user), lk_sym(_S8, name)]
    )
    return length(LK.query_answers(ld, goal; limit=1)) == 1
end

"The clauses `def` lists, erased ones included."
function _s8_clauses(def)
    out = LK.Clause{_S8}[]
    c = def.impl_clauses.first_clause
    while c !== nothing
        push!(out, c.clause)
        c = c.next
    end
    return out
end

"One clause in bytes: the words of the clause and of its reference, 8 bytes each."
_s8_size(cl) = 8 * (LK.sizeofClause(length(cl.codes)) + LK.SIZEOF_CREF_CLAUSE)
_s8_erased(cl) = (cl.flags & LK.CL_ERASED) != 0

"Every definition with clauses once: those of the modules, their thread-local instances, and the ones only the dirty table still holds."
function _s8_definitions(gd)
    seen = Base.IdSet{LK.Definition{_S8}}()
    for m in gd.modules, (_, proc) in m.procedures
        push!(seen, proc.definition)
    end
    foreach(d -> push!(seen, d), keys(gd.procedures_dirty))
    for def in collect(seen)
        def.local_ === nothing && continue
        for b in def.local_.blocks
            block = @atomic :acquire b.v
            block === nothing && continue
            foreach(d -> d === nothing || push!(seen, d), block)
        end
    end
    return [d for d in seen if (d.flags & LK.P_FOREIGN) == 0]
end

"(the bytes of the erased clauses, the live clauses) of the predicates registered dirty, and the code words of every listed clause."
function _s8_walk(gd)
    space = 0
    dirty = 0
    for def in keys(gd.procedures_dirty)
        cls = _s8_clauses(def)
        space += sum(_s8_size, filter(_s8_erased, cls); init=0)
        dirty += count(!_s8_erased, cls)
    end
    codes = 0
    for def in _s8_definitions(gd)
        codes += sum(cl -> length(cl.codes), _s8_clauses(def); init=0)
    end
    return (space=space, dirty=dirty, codes=codes)
end

_s8_totals(gd) = (
    space=gd.clauses_erased_size, dirty=gd.clauses_dirty, codes=gd.statistics_codes
)

"""
Run `f()`. The totals `erased_size` and `dirty` are the walk's before and after; `codes` moves by what the walk moves (its absolute value
is not compared). Answers the change of the three totals.
"""
function _s8_step(f, gd)
    t0, w0 = _s8_totals(gd), _s8_walk(gd)
    @test t0.space == w0.space && t0.dirty == w0.dirty
    @test f()
    t1, w1 = _s8_totals(gd), _s8_walk(gd)
    @test t1.space == w1.space
    @test t1.dirty == w1.dirty
    @test t1.codes - t0.codes == w1.codes - w0.codes
    return (
        space=t1.space - t0.space, dirty=t1.dirty - t0.dirty, codes=t1.codes - t0.codes
    )
end

@testset "s8 load: a collection after the load leaves no erased bytes and no dirty clauses" begin
    gd, _ = _s8_env()
    @test gd.clauses_erased_size == 0 && gd.clauses_dirty == 0
    @test gd.statistics_codes > 0
end

@testset "s8 assert: codes grows by the clause, dirty only when the predicate is registered (pl-proc.c assertDefinition)" begin
    gd, ld = _s8_env()
    def = _s8_def(gd, :s8a, 1)
    d = _s8_step(() -> _s8_run(gd, ld, :s8_assert), gd)
    new = last(_s8_clauses(def))
    @test d == (space=0, dirty=0, codes=length(new.codes))
    # registered: one of its two clauses is erased, the other counts; the next assert adds one
    first_ = first(_s8_clauses(def))
    d = _s8_step(() -> LK.retract_clause!(gd, ld, first_, LK.gen_t(0)), gd)
    @test d == (space=_s8_size(first_), dirty=1, codes=0)
    d = _s8_step(() -> _s8_run(gd, ld, :s8_assert), gd)
    @test d == (space=0, dirty=1, codes=length(new.codes))
end

@testset "s8 retract: the bytes of the clause, and dirty by registration, then one less (pl-proc.c retract_clause)" begin
    gd, ld = _s8_env()
    def = _s8_def(gd, :s8r, 1)
    c1, c2, c3 = _s8_clauses(def)
    d = _s8_step(() -> _s8_run(gd, ld, :s8_retract), gd)
    @test _s8_erased(c2) && !_s8_erased(c1) && !_s8_erased(c3)
    @test d == (space=_s8_size(c2), dirty=2, codes=0)        # registered with the two clauses left
    d = _s8_step(() -> LK.retract_clause!(gd, ld, c1, LK.gen_t(0)), gd)
    @test d == (space=_s8_size(c1), dirty=-1, codes=0)
    # already erased: nothing is counted twice
    @test !LK.retract_clause!(gd, ld, c1, LK.gen_t(0))
    @test _s8_totals(gd).space == _s8_size(c1) + _s8_size(c2) && gd.clauses_dirty == 1
end

@testset "s8 retractall: every clause that matches" begin
    gd, ld = _s8_env()
    c1, c2, c3 = _s8_clauses(_s8_def(gd, :s8x, 2))
    d = _s8_step(() -> _s8_run(gd, ld, :s8_retractall), gd)
    @test _s8_erased(c1) && !_s8_erased(c2) && _s8_erased(c3)
    @test d == (space=_s8_size(c1) + _s8_size(c3), dirty=1, codes=0)
end

@testset "s8 abolish: a fact and a rule (pl-proc.c removeClausesPredicate, resetProcedure)" begin
    gd, ld = _s8_env()
    def = _s8_def(gd, :s8b, 1)
    c1, c2 = _s8_clauses(def)
    @test _s8_size(c1) < _s8_size(c2)                        # the sizes differ: the sum is not a count
    d = _s8_step(() -> _s8_run(gd, ld, :s8_abolish), gd)
    @test _s8_erased(c1) && _s8_erased(c2)
    @test d == (space=_s8_size(c1) + _s8_size(c2), dirty=0, codes=0)
    # with one clause erased before, the predicate is registered and its live clause leaves `dirty`
    gd, ld = _s8_env()
    c1, c2 = _s8_clauses(_s8_def(gd, :s8b, 1))
    @test LK.retract_clause!(gd, ld, c1, LK.gen_t(0))
    @test gd.clauses_dirty == 1
    d = _s8_step(() -> _s8_run(gd, ld, :s8_abolish), gd)
    @test d == (space=_s8_size(c2), dirty=-1, codes=0)
end

@testset "s8 reload: the clauses the new text lacks (pl-proc.c reconsultFinalizePredicate)" begin
    gd, ld = _s8_env()
    f = joinpath(realpath(mktempdir()), "s13gct8b.pl")
    load() = LK.load_file!(gd, ld, f)[1] === :ok
    write(f, "s8s(1).\ns8s(2).\ns8s(3).\n")
    @test load()
    _s8_collect!(gd, ld)
    def = _s8_def(gd, :s8s, 1)
    c1, c2, c3 = _s8_clauses(def)
    write(f, "s8s(1).\ns8s(4).\n")
    t0 = _s8_totals(gd)
    n0 = gd.clauses_erased
    @test t0.space == 0 && n0 == 0
    @test load()
    @test !_s8_erased(c1) && _s8_erased(c2) && _s8_erased(c3)
    @test def.impl_clauses.number_of_clauses == 2
    # endReconsult collects before it answers (pl-srcfile.c): the two clauses are unlinked already
    @test length(_s8_clauses(def)) == 2 && first(_s8_clauses(def)) === c1
    @test !haskey(gd.procedures_dirty, def)
    # What stays is a fact of '$loading_file'/3 and one of a thread-local mode store, erased after that collection. swipl 11.1.0, no gc
    # thread, load_files/2 of these two texts: statistics(erased_clauses) +2, erased_clause_space +256, codes +18. `codes` holds
    # clauses no predicate lists: a clause with a database reference is freed with the reference (pl-proc.c freeClause).
    t1 = _s8_totals(gd)
    @test gd.clauses_erased == 2
    @test t1.space == 256
    @test t1.codes - t0.codes == 18
    @test t1.dirty == _s8_walk(gd).dirty
end

@testset "s8 collect: what is unlinked leaves the totals, what is kept stays (pl-proc.c cleanDefinition)" begin
    gd, ld = _s8_env()
    def = _s8_def(gd, :s8r, 1)
    c1, c2, c3 = _s8_clauses(def)
    @test LK.retract_clause!(gd, ld, c1, LK.gen_t(0))
    @test LK.retract_clause!(gd, ld, c2, LK.gen_t(0))
    c2.generation_erased = LK.global_generation(gd) + 1      # as if erased after the collection starts (ddi_is_garbage)
    d = _s8_step(() -> LK.pl_garbage_collect_clauses!(gd, ld), gd)
    @test _s8_clauses(def) == [c2, c3]
    @test d == (space=(-_s8_size(c1)), dirty=0, codes=(-length(c1.codes)))
    @test gd.clauses_erased_size == gd.clauses_erased_size_last == _s8_size(c2)
    # SYNC: 10.1.21: at the generation of its erasure c2 is garbage: it goes, and the predicate is unregistered with its one clause
    c2.generation_erased = LK.global_generation(gd)
    d = _s8_step(() -> LK.pl_garbage_collect_clauses!(gd, ld), gd)
    @test _s8_clauses(def) == [c3]
    @test d == (space=(-_s8_size(c2)), dirty=-1, codes=(-length(c2.codes)))
    @test gd.clauses_erased_size == 0 && gd.clauses_dirty == 0 &&
        !haskey(gd.procedures_dirty, def)
end

@testset "s8 statistics(codes): the counter (pl-prims.c:6193)" begin
    gd, ld = _s8_env()
    v = LK.number()
    gd.statistics_codes += 7                                 # no walk over the clauses finds these
    @test LK.swi_statistics(ld, :codes, v) == 1
    @test v.i == gd.statistics_codes
end

"Register `def` again with the engine; true when considerClauseGC was entered (its second arm sets the inference mark)."
function _s8_considers(gd, ld, def)
    ld.clauses_erased_skipped = 0                            # the cost of arm 2 is not met
    ld.clauses_cgc_inferences = 0
    ld.statistics.inferences = 1000
    LK.registerDirtyDefinition!(gd, ld, def)
    entered = ld.clauses_cgc_inferences != 0
    entered && @test ld.clauses_cgc_inferences == 1500       # inferences + 500
    return entered
end

@testset "s8 request: a collection asked for or running is not asked for again (pl-proc.c registerDirtyDefinition)" begin
    gd, ld = _s8_env()
    ts = gd.thread
    def = _s8_def(gd, :s8r, 1)
    @test LK.retract_clause!(gd, ld, first(_s8_clauses(def)), LK.gen_t(0))
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    # the record of a collector thread that runs: nothing serves its request word, so a request stays readable
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    ts.gc_id = info.pl_tid
    @test LK.gc_running(gd) == info.pl_tid
    ts.gc_requests = 0
    @test _s8_considers(gd, ld, def)                         # the control: neither asked for nor running
    @test ts.gc_requests == 0                                # considered, and not worth it
    ts.gc_requests = LK.GCREQUEST_CGC
    @test !_s8_considers(gd, ld, def)
    ts.gc_requests = LK.GCREQUEST_AGC                        # the request for an atom collection is another one
    @test _s8_considers(gd, ld, def)
    ts.gc_requests = 0
    @atomic gd.clauses_cgc_active = true
    @test !_s8_considers(gd, ld, def)
    @atomic gd.clauses_cgc_active = false
    # worth it (arm 1: any erased byte is above codesize / typemax): the request word takes it, this engine gets no signal
    gd.clauses_cgc_space_factor = typemax(Int)
    LK.registerDirtyDefinition!(gd, ld, def)
    @test ts.gc_requests == LK.GCREQUEST_CGC
    @test !LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)
    gd.clauses_cgc_space_factor = 0
    # the collector is gone: its request word is not read, the pending signal of this engine is
    info.status = LK.PL_THREAD_RESERVED
    @test LK.gc_running(gd) == 0
    @test _s8_considers(gd, ld, def)
    LK.raiseSignal(ld, LK.SIG_CLAUSE_GC)
    @test !_s8_considers(gd, ld, def)
    ts.gc_id = 0
    ts.gc_requests = 0
end

@testset "s8 request: a caller without an engine, or whose engine has no database, registers and asks for nothing" begin
    for attached in (false, true)
        gd, ld = _s8_env()
        def = _s8_def(gd, :s8r, 1)
        gd.clauses_cgc_space_factor = typemax(Int)           # any erased byte would be worth a collection
        ld.GD = nothing
        cl = first(_s8_clauses(def))
        @test LK.retract_clause!(gd, nothing, cl, LK.gen_t(0))
        LK.unregisterDirtyDefinition!(gd, def)
        @test gd.clauses_dirty == 0
        LK.registerDirtyDefinition!(gd, attached ? ld : nothing, def)
        @test haskey(gd.procedures_dirty, def) && gd.clauses_dirty == 2
        @test !LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC) && gd.thread.gc_requests == 0
    end
end

# ── the collections the engine asks for by itself (gcthread_plan.md step S5) ────────────────────────────────────────
# swipl 10.1.20, `ch(N) :- between(1, N, I), assertz(c(I)), retract(c(I)), fail.` with N = 100000, no call of garbage_collect_clauses:
# `statistics(cgc, C)` goes from 0 to more than 100 with `set_prolog_gc_thread(true)`, with `false`, and with `cgc_space_factor` 0 (the
# second test of considerClauseGC is still on). The rows below compare `> 0`, never the number.

"`_s8_env` with both arms of considerClauseGC as given and the flag `gc_thread` on or off."
function _s8_churn_env(; gc_thread::Bool, space_factor::Int, arm2::Bool)
    gd, ld = _s8_env()
    if gc_thread
        LK.setPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    else
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    end
    gd.clauses_cgc_space_factor = space_factor
    ld.clauses_cgc_inferences = arm2 ? 0 : typemax(Int)
    return gd, ld
end

@testset "s8 churn, no collector thread: the engine collects by itself, and no thread is made (pl-proc.c considerClauseGC)" begin
    gd, ld = _s8_churn_env(; gc_thread=false, space_factor=8, arm2=false)
    count = gd.clauses_cgc_count
    made = gd.statistics_threads_created
    @test _s8_run(gd, ld, :s8_churn)
    @test gd.clauses_cgc_count > count
    @test _s8_run(gd, ld, :s8_cgc)
    @test gd.statistics_threads_created == made
    # a halt with no collector thread
    gd.halt_exit = false
    @test LK.PL_cleanup(gd, ld, 0 | LK.PL_CLEANUP_NO_CANCEL) == LK.PL_CLEANUP_SUCCESS
    @test gd.thread.gc_id == 0
end

@testset "s8 churn, space factor 0 and no second test: nothing is collected" begin
    gd, ld = _s8_churn_env(; gc_thread=false, space_factor=0, arm2=false)
    count = gd.clauses_cgc_count
    _s8_run(gd, ld, :s8_churn)
    @test gd.clauses_cgc_count == count
    @test length(_s8_clauses(_s8_def(gd, :s8c, 1))) == 3000
    @test gd.clauses_erased_size > 0
end

@testset "s8 churn, space factor 0: the test on skipped erased clauses still asks (pl-proc.c considerClauseGC)" begin
    gd, ld = _s8_churn_env(; gc_thread=false, space_factor=0, arm2=true)
    # any skipped clause is enough: what one retract skips here is not upstream's number
    gd.clauses_cgc_stack_factor = 0.0
    gd.clauses_cgc_clause_factor = 0.0
    count = gd.clauses_cgc_count
    _s8_run(gd, ld, :s8_churn)
    @test gd.clauses_cgc_count > count
end

if Threads.nthreads() > 1
    @testset "s8 churn with the collector thread: it is started by the request and collects (pl-proc.c, pl-thread.c)" begin
        gd, ld = _s8_churn_env(; gc_thread=true, space_factor=8, arm2=false)
        count = gd.clauses_cgc_count
        made = gd.statistics_threads_created
        _s8_run(gd, ld, :s8_churn)
        @test timedwait(() -> gd.clauses_cgc_count > count, 60.0) === :ok
        # the first request may be done by the engine itself: GCthread answers 0 until the thread it started is attached (pl-thread.c)
        @test timedwait(() -> gd.thread.gc_id > 0, 60.0) === :ok
        @test gd.statistics_threads_created == made + 1
        @test _s8_run(gd, ld, :s8_cgc)
        @test LK.exitPrologThreads!(gd, ld)
        @test timedwait(() -> !gd.thread.gc_starting, 60.0) === :ok
        @test gd.thread.gc_id == 0
    end
end
