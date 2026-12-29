# ORIGINAL: LK-ONLY — the rows of the `@atomic` `gd._generation` and `ld.alerted` (step S13GENL): raw Julia Tasks call the kernel's functions; the
# expected values are the invariants of swipl-devel 18168e629eab's locked and compare-and-swap sites (pl-inline.h:717-719, pl-proc.c, pl-wam.c).
# test/thread/test_s13genl.jl — rows ls13-ls20 of THR-LS1c (the kernel runs no Prolog thread for them; `Threads.@spawn` starts the tasks):
#   * the generation of the database (`L_GENERATION` at pl-inline.h:717-719, pl-proc.c:1474-1477, 1580-1607, 1663-1670, 1922-1948,
#     pl-transaction.c:308-343): ls13 N tasks bump it K times each (the total is exact, each generation handed out once); ls14 one task, each
#     site takes the lock once and advances the generation by one; ls15 a site waits for a held L_GENERATION and builds on the holder's update;
#     ls16 an uncontended bump allocates nothing; ls17 the reload's region.
#   * `LD->alerted` (pl-global.h:520; swapped by updateAlerted and raiseSignal, pl-wam.c:207-273): ls18 a raise from another task, ls19 the
#     bits kept, ls20 no allocation.
# With one Julia thread (`Threads.nthreads() == 1`) the tasks interleave at yield points only: the rows hold, but they stress less.
# NOT RUN when written (edit-only): every row is "UNVERIFIED on the kernel: the gate decides".
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-inline.jl, src/pl-proc.jl, src/pl-transaction.jl, src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "alloc_pin.jl"))

const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# one booted database for the rows (each row names its own predicates: no row reads another's)
const LSGD = LK.PL_global_data{_P}()
const LSNT = 8                                                        # tasks per row

"Run `f(i)` for i in 1:n in `n` tasks and collect the results (a task that throws rethrows here)."
_tasks(f, n::Int=LSNT) = fetch.([Threads.@spawn(f(i)) for i in 1:n])

# ── THR-LS1c: the generation of the database ─────────────────────────────────────────────────────
_ls_gm() = LSGD.mutexes[LK.L_GENERATION + 1]

"The fact `name(k)` compiled for `user:name/1` on this task (not asserted): `(procedure, clause)`."
function _ls_fact(ld, name::Symbol, k::Int)
    m = LK.MODULE_user(LSGD)
    proc = LK.lookupProcedure(lk_sym(_P, name), 1, m)
    head = mk_expr(_P, _P[lk_sym(_P, name), lk_gnd(_P, k)])
    cl = LK.compileClause(LSGD, ld, head, nothing, proc, m)
    return proc, cl::LK.Clause{_P}
end

# ROW ls13: the counter under N tasks
@testset "ls13 next_generation!: N tasks bump K times each: the total is exact, each generation handed out once, L_GENERATION per bump (THR-LS1c)" begin
    K = 2000
    cm = _ls_gm()
    def = LK.lookupProcedure(lk_sym(_P, :ls13_p), 0, LK.MODULE_user(LSGD)).definition
    g0 = LK.global_generation(LSGD)
    c0 = cm.count
    got = _tasks() do i
        v = Vector{LK.gen_t}(undef, K)
        for j in 1:K
            v[j] = LK.next_generation!(LSGD, def)
            j % 64 == 0 && yield()
        end
        v
    end
    gens = reduce(vcat, got)
    @test LK.global_generation(LSGD) == g0 + LSNT * K                # no lost update
    @test length(gens) == LSNT * K && allunique(gens)                # gen = ++GD->_generation under the lock: one task per generation
    @test minimum(gens) == g0 + 1 && maximum(gens) == g0 + LSNT * K
    @test all(issorted, got)                                         # a task's own generations rise
    @test cm.count == c0 + LSNT * K                                  # one hold per bump (pl-inline.h:717-719)
    @test cm.lock_count == 0 && !islocked(cm.mutex)
end

# ROW ls14: one task, every site: the lock once, the generation one up
@testset "ls14 one task: assert, retract, removeClausesPredicate!, transaction_commit take L_GENERATION once and advance the generation by one (THR-LS1c)" begin
    ld = LK.PL_local_data{_P}(LSGD)
    cm = _ls_gm()
    proc, cl = _ls_fact(ld, :ls14_f, 1)
    def = proc.definition
    g0, c0 = LK.global_generation(LSGD), cm.count
    LK.assertDefinition!(LSGD, def, cl, LK.CL_END)                   # pl-proc.c:1474-1477
    @test cl.generation_created == g0 + 1 && LK.global_generation(LSGD) == g0 + 1
    @test cm.count == c0 + 1
    @test LK.retract_clause!(LSGD, nothing, cl, LK.gen_t(0))         # pl-proc.c:1663-1670
    @test cl.generation_erased == g0 + 2 && LK.global_generation(LSGD) == g0 + 2
    @test cm.count == c0 + 2
    _, cl2 = _ls_fact(ld, :ls14_f, 2)
    LK.assertDefinition!(LSGD, def, cl2, LK.CL_END)
    @test cm.count == c0 + 3
    @test LK.removeClausesPredicate!(LSGD, def, 0, false) == 1       # pl-proc.c:1580-1607 (the clause retracted above is not counted)
    @test cl2.generation_erased == g0 + 4 && LK.global_generation(LSGD) == g0 + 4
    @test cm.count == c0 + 4
    _, cl3 = _ls_fact(ld, :ls14_g, 1)
    LK.tr_clause_table(ld.transaction)[cl3] = LK.GEN_ASSERTZ
    @test LK.transaction_commit(LSGD, ld)                            # pl-transaction.c:308-343
    @test cl3.generation_created == g0 + 5 && LK.global_generation(LSGD) == g0 + 5
    @test cm.count == c0 + 5
    @test cm.lock_count == 0 && !islocked(cm.mutex)
end

# ROW ls15: a site waits for the held lock and builds on the holder's update
"Hold L_GENERATION in a task, run `f()` in another, raise the generation by 5 under the hold, release: `(waited, g0, result)`."
function _ls_gen_blocked(f)
    cm = _ls_gm()
    held = Base.Event()
    release = Base.Event()
    t1 = Threads.@spawn begin
        LK.PL_LOCK(LSGD, LK.L_GENERATION)
        notify(held)
        wait(release)
        @atomic LSGD._generation = (@atomic LSGD._generation) + LK.gen_t(5)    # the holder's own update
        LK.PL_UNLOCK(LSGD, LK.L_GENERATION)
    end
    wait(held)
    g0 = LK.global_generation(LSGD)
    k0 = cm.collisions
    t2 = Threads.@spawn f()
    timedwait(() -> istaskdone(t2) || cm.collisions == k0 + 1, 30.0)
    waited = !istaskdone(t2) && cm.collisions == k0 + 1
    notify(release)
    wait(t1)
    return waited, g0, fetch(t2)
end

@testset "ls15 a generation site waits for L_GENERATION and builds on the holder's update: next_generation!, assert, retract, removeClausesPredicate!, transaction_commit (THR-LS1c)" begin
    ld = LK.PL_local_data{_P}(LSGD)
    def0 = LK.lookupProcedure(lk_sym(_P, :ls15_p), 0, LK.MODULE_user(LSGD)).definition
    waited, g0, r = _ls_gen_blocked(() -> LK.next_generation!(LSGD, def0))
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    proc, cl = _ls_fact(ld, :ls15_f, 1)
    def = proc.definition
    waited, g0, r = _ls_gen_blocked(
        () -> (LK.assertDefinition!(LSGD, def, cl, LK.CL_END); cl.generation_created)
    )
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    waited, g0, r = _ls_gen_blocked(
        () -> (LK.retract_clause!(LSGD, nothing, cl, LK.gen_t(0)); cl.generation_erased)
    )
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    _, cl2 = _ls_fact(ld, :ls15_f, 2)
    LK.assertDefinition!(LSGD, def, cl2, LK.CL_END)
    waited, g0, r = _ls_gen_blocked(
        () -> (LK.removeClausesPredicate!(LSGD, def, 0, false); cl2.generation_erased)
    )
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    _, cl3 = _ls_fact(ld, :ls15_g, 1)
    LK.tr_clause_table(ld.transaction)[cl3] = LK.GEN_ASSERTZ
    waited, g0, r = _ls_gen_blocked(
        () -> (LK.transaction_commit(LSGD, ld); cl3.generation_created)
    )
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    cm = _ls_gm()
    @test cm.lock_count == 0 && !islocked(cm.mutex)
end

# ROW ls16: the hot path allocates nothing
_ls_gen!(def) = (LK.next_generation!(LSGD, def); nothing)
_ls_gget() = (LK.global_generation(LSGD); nothing)

@testset "ls16 an uncontended next_generation! and a global_generation read allocate nothing (THR-LS1c)" begin
    def = LK.lookupProcedure(lk_sym(_P, :ls16_p), 0, LK.MODULE_user(LSGD)).definition
    _ls_gen!(def)
    _ls_gget()                                        # warm: compile before measuring
    @test @lk_least_allocated(_ls_gen!(def)) == 0
    @test @lk_least_allocated(_ls_gget()) == 0
    @test _ls_gm().lock_count == 0
end

# ROW ls17: reconsultFinalizePredicate's region (pl-proc.c:1922-1948): the lock once, and a held lock makes it wait
"A reload of `user:name/1` with the fact `name(1)` left at the reload generation and `name(2)` created at it: `(rl, def, r, old, new)`."
function _ls_reload(ld, name::Symbol)
    proc, cl1 = _ls_fact(ld, name, 1)
    def = proc.definition
    LK.assertDefinition!(LSGD, def, cl1, LK.CL_END)
    _, cl2 = _ls_fact(ld, name, 2)
    LK.assertDefinition!(LSGD, def, cl2, LK.CL_END)
    rl = LK.sf_reload{_P}(
        IdDict{LK.Procedure{_P}, LK.p_reload{_P}}(), LK.GEN_RELOAD(ld), 0,
        IdDict{LK.module_t{_P}, LK.m_reload{_P}}(), UInt32(0)
    )
    cl1.generation_erased = rl.reload_gen                            # what the reload left (delete_pending_clauses)
    cl2.generation_created = rl.reload_gen                           # what the reload added (assertProcedureSource)
    r = LK.p_reload{_P}(
        def, LK.gen_t(0), nothing, nothing, UInt64(LK.P_MODIFIED), UInt32(0)
    )
    return rl, def, r, cl1, cl2
end

@testset "ls17 reconsultFinalizePredicate takes L_GENERATION once, moves both clauses to one new generation, waits for a held lock (THR-LS1c)" begin
    ld = LK.PL_local_data{_P}(LSGD)
    cm = _ls_gm()
    rl, def, r, cl1, cl2 = _ls_reload(ld, :ls17_f)
    g0, c0 = LK.global_generation(LSGD), cm.count
    LK.reconsultFinalizePredicate(LSGD, ld, rl, def, r)
    @test cm.count == c0 + 1
    @test cl1.generation_erased == g0 + 1 && (cl1.flags & LK.CL_ERASED) != 0
    @test cl2.generation_created == g0 + 1 && LK.global_generation(LSGD) == g0 + 1
    rl, def, r, cl1, cl2 = _ls_reload(ld, :ls17_g)
    waited, g0, gen = _ls_gen_blocked(
        () -> (LK.reconsultFinalizePredicate(LSGD, ld, rl, def, r); cl2.generation_created)
    )
    @test waited && gen == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    @test cl1.generation_erased == g0 + 6
    @test cm.lock_count == 0 && !islocked(cm.mutex)
end

# ── THR-LS1c: `LD->alerted` (pl-global.h:520), `@atomic`; upstream swaps it in updateAlerted and raiseSignal (pl-wam.c:207-273) ─────────
# ROW ls18: a raise from another task while the owner polls the field, as the VM's I_ENTER test does (pl-vmi.c:1798)
"Poll `ld.alerted` (monotonic, as the VM) until `ALERT_SIGNAL` shows or 10 s pass: the value seen last."
function _ls_poll_signal(ld)
    t0 = time()
    a = @atomic :monotonic ld.alerted
    while (a & LK.ALERT_SIGNAL) == 0 && time() - t0 < 10.0
        yield()
        a = @atomic :monotonic ld.alerted
    end
    return a
end

@testset "ls18 raiseSignal in another task: the owner's poll sees ALERT_SIGNAL every round, its own limit bit kept; clearGcSignal! clears it (THR-LS1c)" begin
    K = 500
    ld = LK.PL_local_data{_P}(LSGD)
    ld.depth_info_limit = 1000                                       # an owner's bit the raise must keep (ALERT_DEPTHLIMIT)
    LK.updateAlerted(ld)
    a0 = @atomic :monotonic ld.alerted
    @test (a0 & LK.ALERT_DEPTHLIMIT) != 0 && (a0 & LK.ALERT_SIGNAL) == 0
    go = Channel{Int}(1)
    done = Channel{Int}(1)
    t = Threads.@spawn for i in go                                   # the raiser: one raise per round
        LK.raiseSignal(ld, LK.SIG_TUNE_GC)
        put!(done, i)
    end
    seen = kept = cleared = 0
    for i in 1:K
        put!(go, i)
        a = _ls_poll_signal(ld)
        (a & LK.ALERT_SIGNAL) != 0 || break                          # a raise the owner never sees
        seen += 1
        (a & LK.ALERT_DEPTHLIMIT) != 0 && (kept += 1)
        take!(done) == i || break                                    # the raise of this round is complete
        LK.clearGcSignal!(ld, LK.SIG_TUNE_GC)                        # PL_clearsig: updateAlerted's recompute
        a = @atomic :monotonic ld.alerted
        a == a0 && (cleared += 1)
    end
    close(go)
    wait(t)
    @test seen == K && kept == K && cleared == K
    @test (@atomic :monotonic ld.alerted) == a0 && !LK.is_signalled(ld)
end

# ROW ls19: one task, deterministic: the raise keeps every other bit, twice is once; the recompute follows the state
@testset "ls19 raiseSignal ors ALERT_SIGNAL into the bits it finds (twice: both signals pending, one bit); updateAlerted recomputes them (THR-LS1c)" begin
    ld = LK.PL_local_data{_P}(LSGD)
    LK.updateAlerted(ld)
    a0 = @atomic :monotonic ld.alerted
    @test (a0 & (LK.ALERT_SIGNAL | LK.ALERT_DEPTHLIMIT)) == 0
    ld.depth_info_limit = 5
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == a0 | LK.ALERT_DEPTHLIMIT
    @test LK.raiseSignal(ld, LK.SIG_TUNE_GC)
    @test (@atomic :monotonic ld.alerted) == a0 | LK.ALERT_DEPTHLIMIT | LK.ALERT_SIGNAL   # alerted|ALERT_SIGNAL
    @test LK.raiseSignal(ld, LK.SIG_GC)
    @test (@atomic :monotonic ld.alerted) == a0 | LK.ALERT_DEPTHLIMIT | LK.ALERT_SIGNAL
    @test LK.pendingGcSignal(ld, LK.SIG_GC) && LK.pendingGcSignal(ld, LK.SIG_TUNE_GC)
    @test LK.clearGcSignal!(ld, LK.SIG_GC)                           # SIG_TUNE_GC still pending: the bit stays
    @test (@atomic :monotonic ld.alerted) == a0 | LK.ALERT_DEPTHLIMIT | LK.ALERT_SIGNAL
    @test LK.clearGcSignal!(ld, LK.SIG_TUNE_GC)
    @test (@atomic :monotonic ld.alerted) == a0 | LK.ALERT_DEPTHLIMIT
    ld.depth_info_limit = LK.DEPTH_NO_LIMIT
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == a0
end

# ROW ls19b: a bit of the pending word is set and cleared by ONE atomic operation (pl-incl.h:2455-2456 WSIGMASK_SET, WSIGMASK_CLEAR: ATOMIC_OR,
# ATOMIC_AND), so a raise by one thread is never lost to a raise or a clear of another. The field test is the deterministic half.
@testset "ls19b raises and clears of several tasks: no pending signal is lost (pl-wam.c:258-273, pl-fli.c:5431-5440)" begin
    @test Base.isfieldatomic(LK.ld_gc, :sig_pending)
    ld = LK.PL_local_data{_P}(LSGD)
    LK.resetSignals!(ld)
    kept = (LK.SIG_GC, LK.SIG_TUNE_GC, 10, 12)                       # each is raised by its own task and cleared by nobody else
    lost = Threads.Atomic{Int}(0)
    tasks = map(kept) do sig
        Threads.@spawn for i in 1:20_000
            LK.raiseSignal(ld, sig)
            LK.pendingSignal(ld, sig) == 1 || Threads.atomic_add!(lost, 1)
            LK.clearGcSignal!(ld, sig)
            LK.pendingSignal(ld, sig) == 0 || Threads.atomic_add!(lost, 1)
            i == 20_000 && LK.raiseSignal(ld, sig)
        end
    end
    foreach(wait, tasks)
    @test lost[] == 0
    @test all(sig -> LK.pendingSignal(ld, sig) == 1, kept)
    @test count_ones(@atomic ld.gc.sig_pending) == length(kept)
    LK.resetSignals!(ld)
    @test !LK.is_signalled(ld)
    LK.updateAlerted(ld)
end

# ROW ls20: the hot read and the two swaps allocate nothing
_ls_alert_poll(ld) = (@atomic :monotonic ld.alerted) != 0            # the I_ENTER test (pl-vmi.c:1798)
_ls_upd!(ld) = (LK.updateAlerted(ld); nothing)
_ls_raise!(ld) = (LK.raiseSignal(ld, LK.SIG_TUNE_GC); nothing)
_ls_clear!(ld) = (LK.clearGcSignal!(ld, LK.SIG_TUNE_GC); nothing)

@testset "ls20 the alerted poll, updateAlerted, raiseSignal and clearGcSignal! allocate nothing (THR-LS1c)" begin
    ld = LK.PL_local_data{_P}(LSGD)
    _ls_alert_poll(ld)
    _ls_upd!(ld)
    _ls_raise!(ld)
    _ls_clear!(ld)   # warm: compile before measuring
    @test @lk_least_allocated(_ls_alert_poll(ld)) == 0
    @test @lk_least_allocated(_ls_upd!(ld)) == 0
    @test @lk_least_allocated(_ls_raise!(ld)) == 0
    @test @lk_least_allocated(_ls_clear!(ld)) == 0
    @test !LK.is_signalled(ld)
end
