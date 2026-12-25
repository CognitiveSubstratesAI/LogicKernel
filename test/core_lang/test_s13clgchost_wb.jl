# ORIGINAL: S13CLGCHOST — `pl_garbage_collect_clauses` (pl-proc.c:2684-2778 at the pin 18168e629eab, src/pl-proc.jl) and the engines the host made
# with `PL_local_data{T}(gd)`, on every term type. Upstream gives every engine a thread record (`PL_create_engine`, pl-thread.c:7119), so the walk
# over the threads finds it at rest too; the ones made here share the main thread's record and are found by `markPredicatesHostEngines`:
#   * a clause such an engine can still see stays: through a predicate reference, the frame of an open query, the start of a transaction;
#   * it goes once the engine has let go of it, and an engine that has ended holds nothing;
#   * the same when the record names one of them, and when an engine with a record of its own collects.
# No Prolog goal shows a second engine of one thread, so the expected values are read from the C code (`ddi_is_garbage`, pl-proc.c:2488).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — markPredicatesHostEngines and the clause GC: src/pl-thread.jl, src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _HC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"No clause GC of its own accord: `considerClauseGC` answers false for `ld`."
_hc_quiet!(ld) = (ld.clauses_cgc_inferences=typemax(Int); ld)

"A database whose `hc_d/1` holds the facts 1, 2, 3, its engine, a second engine of the same thread record, and the definition."
function _hc_new()
    f = joinpath(realpath(mktempdir()), "s13clgchost.pl")
    write(f, ":- dynamic hc_d/1.\nhc_d(1).\nhc_d(2).\nhc_d(3).\n")
    gd = LK.PL_global_data{_HC}()
    ld = _hc_quiet!(LK.PL_local_data{_HC}(gd))
    ld.GD = gd
    gd.clauses_cgc_space_factor = 0
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    second = _hc_quiet!(LK.PL_local_data{_HC}(gd))
    second.GD = gd
    @test second.thread_info === ld.thread_info
    def = _hc_proc(gd).definition
    _hc_collect!(gd, ld)                                        # what the load erased
    @test _hc_count(def) == 3
    return gd, ld, second, def
end

_hc_proc(gd) =
    LK.isCurrentProcedure(LK.sym_key(lk_sym(_HC, :hc_d)), 1, LK.MODULE_user(gd))

"Clause GC by `ld`; a clause erased in the current generation is not garbage, so the generation is moved on first."
function _hc_collect!(gd, ld)
    @atomic gd._generation += 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    return nothing
end

"How many clauses `def` lists, erased ones included."
function _hc_count(def)::Int
    n = 0
    c = def.impl_clauses.first_clause
    while c !== nothing
        n += 1
        c = c.next
    end
    return n
end

"Erase the last clause of `def`."
function _hc_erase_last!(gd, def)
    c = def.impl_clauses.first_clause
    while c.next !== nothing
        c = c.next
    end
    @test LK.retract_clause!(gd, nothing, c.clause, LK.gen_t(0))
    return nothing
end

@testset "a predicate reference of a second host engine keeps the clause" begin
    gd, ld, second, def = _hc_new()
    LK.pushPredicateAccessObj!(second, gd, def)
    _hc_erase_last!(gd, def)
    second.clauses_erased_skipped = 5
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 3
    @test second.clauses_erased_skipped == 0                    # pl-gc.c:5924
    @test !islocked(second.scan_lock)
    LK.popPredicateAccess!(second, def)
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 2
end

@testset "an open query of a second host engine answers from the clauses it started with" begin
    gd, ld, second, def = _hc_new()
    fid = LK.PL_open_foreign_frame(second)
    a = LK.PL_new_term_refs(second, 1)
    qid = LK.PL_open_query(
        gd, second, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, _hc_proc(gd), a
    )
    found = Int[]
    while length(found) < 10
        rc = LK.PL_next_solution(gd, second, qid)
        rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST || break
        push!(found, Int(lk_value(lk_answer(second, a))))
        if length(found) == 1
            _hc_erase_last!(gd, def)
            _hc_collect!(gd, ld)
            @test _hc_count(def) == 3
        end
        rc == LK.PL_S_LAST && break
    end
    LK.PL_close_query(second, qid)
    LK.PL_close_foreign_frame(second, fid)
    @test found == [1, 2, 3]
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 2
end

@testset "the start of a transaction in a second host engine keeps the clause" begin
    gd, ld, second, def = _hc_new()
    second.transaction.gen_start = LK.global_generation(gd)
    _hc_erase_last!(gd, def)
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 3
    second.transaction.gen_start = LK.gen_t(0)
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 2
end

@testset "an engine that has ended holds nothing" begin
    gd, ld, second, def = _hc_new()
    LK.pushPredicateAccessObj!(second, gd, def)
    _hc_erase_last!(gd, def)
    @atomic second.magic = UInt64(0)                            # as `freePrologThread` leaves it: `acquire_ldata` gives none
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 2
end

@testset "the shared record names the second engine: the caller's walk over the threads passes over its own record" begin
    gd, ld, second, def = _hc_new()
    info = second.thread_info
    info.thread_data = second
    @test info.status == LK.PL_THREAD_RUNNING
    LK.pushPredicateAccessObj!(second, gd, def)
    _hc_erase_last!(gd, def)
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 3
    LK.popPredicateAccess!(second, def)
    _hc_collect!(gd, ld)
    @test _hc_count(def) == 2
end

@testset "an engine with a record of its own collects: both host engines keep their clauses" begin
    gd, ld, second, def = _hc_new()
    LK.TLD_set_LD(nothing)                                      # the calling task has no engine attached
    e = LK.PL_create_engine(ld)
    @test e !== nothing && e.thread_info !== ld.thread_info
    @test ld.thread_info.thread_data === ld                     # the record names the first one
    for holder in (second, ld)
        n = _hc_count(def)
        LK.pushPredicateAccessObj!(holder, gd, def)
        _hc_erase_last!(gd, def)
        _hc_collect!(gd, e)
        @test _hc_count(def) == n
        LK.popPredicateAccess!(holder, def)
        _hc_collect!(gd, e)
        @test _hc_count(def) == n - 1
    end
    LK.TLD_set_LD(nothing)
end

@testset "the collector waits for the scan lock of a second host engine" begin
    gd, ld, second, def = _hc_new()
    LK.pushPredicateAccessObj!(second, gd, def)
    _hc_erase_last!(gd, def)
    @atomic gd._generation += 1
    lock(second.scan_lock)
    collector = try
        t = Threads.@spawn LK.pl_garbage_collect_clauses!(gd, ld)
        @test timedwait(() -> istaskdone(t), 2.0; pollint=0.01) === :timed_out
        t
    finally
        unlock(second.scan_lock)
    end
    @test timedwait(() -> istaskdone(collector), 60.0; pollint=0.01) === :ok
    @test fetch(collector)
    @test _hc_count(def) == 3
end

"`cgc_thread_stats` by `ld`: threads, local size in bytes, skipped erased clauses."
function _hc_stats(ld)
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    return (s.threads, s.local_size, s.erased_skipped)
end

@testset "cgc_thread_stats counts every engine once, a second host engine too (pl-thread.c:8412)" begin
    gd, ld, second, def = _hc_new()
    main = ld.thread_info
    main.thread_data = nothing
    ld.lTop, second.lTop = 3, 0
    ld.clauses_erased_skipped, second.clauses_erased_skipped = 2, 5
    t0, l0, e0 = _hc_stats(ld)                                  # an empty stack adds nothing
    second.lTop = 4
    want = (t0 + 1, l0 + 4 * sizeof(LK.word), e0 + 5)
    @test _hc_stats(ld) == want                                 # the caller by the record, the other from the list
    @test _hc_stats(second) == want                             # and the other way round
    main.thread_data = second                                   # the record names one of them
    @test _hc_stats(ld) == want
    @test _hc_stats(second) == want
    main.thread_data = nothing
    lock(second.scan_lock)
    counter = try
        t = Threads.@spawn _hc_stats(ld)
        @test timedwait(() -> istaskdone(t), 2.0; pollint=0.01) === :timed_out
        t
    finally
        unlock(second.scan_lock)
    end
    @test fetch(counter) == want
end
