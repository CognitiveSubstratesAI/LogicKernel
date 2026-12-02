# ORIGINAL: LK-ONLY — the stress rows of the hot lock sites (THR-LS1): raw Julia Tasks call the kernel's table functions; the expected values are the invariants of a table written by several tasks (one entry per key, no lost insert, one answer per key), not swipl-devel's output.
# test/thread/test_lock_sites.jl — the lock sites of step THR-LS1 (design evidence/DISPATCH/threads_design.md §0 step 5; evidence/THR-LS1/handoff.md).
# The kernel runs no Prolog thread yet; these rows need none: they start Julia tasks (`Threads.@spawn`) that call the functions that take the
# new locks directly. Upstream's reads of these tables are lock-free (pl-table.c, `COMPARE_AND_SWAP_PTR`); a Julia `Dict` or vector element has
# no compare-and-swap, so the kernel holds the lock (each site's DIVERGES names it). The rows:
#   * ls01 `lookupProcedure`: N tasks look up the same (name, arity) pairs of one module in different orders: one procedure per pair, the same for every task;
#   * ls02 `isCurrentProcedure` read while a writer adds: a reader sees `nothing` or a complete procedure of its key, and every pair is there at the end;
#   * ls03 `lookupModule`: N tasks create the same module names: one module per name, one own mutex each;
#   * ls04 `isCurrentModule` read while a writer creates modules;
#   * ls05 / ls06 `lookupBlob` through `lookupAtom`: the same texts from N tasks (one atom per text, one word), distinct texts (every insert kept, the table rehashes);
#   * ls07 `lookupFunctorDef`: the same (atom, arity) pairs from N tasks: one functor per pair;
#   * ls08 the lock hygiene: a lock held through every row is released, `isCurrentModule` under a held L_MODULE is the relock error and `_lookupHTable_modules` the read for it;
#   * ls09 `LOCKMODULE`/`UNLOCKMODULE` (pl-thread.h:332-333) count and refuse a relock;
#   * ls11 how often each site takes its lock on one task (a dropped lock changes the count); ls12 each site waits for a held lock (a collision is counted);
#   * ls10 an uncontended lock/unlock pair allocates nothing (the pattern of test/core_lang/test_local_stack.jl: a warm call, then `@allocated(f(x)) == 0`);
#   * THR-LS1c, the generation of the database (`gd._generation`, `@atomic`; `L_GENERATION` at pl-inline.h:717-719, pl-proc.c:1474-1477, 1580-1607,
#     1663-1670, 1922-1948, pl-transaction.c:308-343): ls13 N tasks bump it K times each (the total is exact, each generation handed out once);
#     ls14 one task, each site takes the lock once and advances the generation by one; ls15 a site waits for a held L_GENERATION and builds on the
#     holder's update (a site that read before the lock, or took none, answers the stale generation); ls16 an uncontended bump allocates nothing.
# With one Julia thread (`Threads.nthreads() == 1`) the tasks interleave at yield points only: the rows hold, but they stress less.
# NOT RUN when written (edit-only, 2026-12-02): every row is "UNVERIFIED on the kernel: the gate decides".
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — the database is built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# one booted database for the rows (each row names its own modules, texts and atoms: no row reads another's)
const LSGD = LK.PL_global_data{_P}()
const LSNT = 8                                                        # tasks per row

"Run `f(i)` for i in 1:n in `n` tasks and collect the results (a task that throws rethrows here)."
_tasks(f, n::Int=LSNT) = fetch.([Threads.@spawn(f(i)) for i in 1:n])

_nm(pre::AbstractString, k::Integer) = lk_sym(_P, Symbol(pre, k))
_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))

# ROW ls01: the procedure table of a module, written by N tasks
@testset "ls01 lookupProcedure: N tasks, the same pairs in other orders: one procedure per pair, the same for all (THR-LS1)" begin
    K = 150
    m = LK.lookupModule(LSGD, lk_sym(_P, :ls01_mod))
    names = [_nm("ls01_p", k) for k in 1:K]
    pairs = [(j, a) for j in 1:K for a in (0, 2)]
    n0 = length(m.procedures)
    got = _tasks() do i
        d = Dict{Tuple{Int, Int}, Any}()
        for (j, a) in circshift(pairs, 37 * i)
            d[(j, a)] = LK.lookupProcedure(names[j], a, m)
        end
        d
    end
    @test length(m.procedures) == n0 + 2K                           # no lost insert, no second entry for a pair
    for (j, a) in pairs
        p = got[1][(j, a)]
        @test all(d -> d[(j, a)] === p, got)                        # one answer per pair
        @test LK.isCurrentProcedure(LK.sym_key(names[j]), a, m) === p
        @test p.definition.arity == a && p.definition.functor_name == LK.sym_key(names[j])
    end
end

# ROW ls02: a reader against a writer
@testset "ls02 isCurrentProcedure while another task adds: nothing or a complete procedure (THR-LS1)" begin
    K = 300
    m = LK.lookupModule(LSGD, lk_sym(_P, :ls02_mod))
    names = [_nm("ls02_p", k) for k in 1:K]
    ks = [LK.sym_key(n) for n in names]
    done = Threads.Atomic{Bool}(false)
    writer = Threads.@spawn begin
        for k in 1:K
            LK.lookupProcedure(names[k], 0, m)
            k % 16 == 0 && yield()
        end
        done[] = true
    end
    readers = [
        Threads.@spawn(
            begin
                bad = 0
                while !done[]
                    for k in 1:K
                        p = LK.isCurrentProcedure(ks[k], 0, m)
                        p === nothing && continue
                        (p.definition.arity == 0 && p.definition.functor_name == ks[k]) || (bad += 1)
                    end
                    yield()
                end
                bad
            end
        ) for _ in 1:4
    ]
    wait(writer)
    @test all(==(0), fetch.(readers))
    @test length(m.procedures) == K
    @test all(k -> LK.isCurrentProcedure(ks[k], 0, m) !== nothing, 1:K)
end

# ROW ls03/ls04: the module table (L_MODULE)
@testset "ls03 lookupModule: N tasks, the same names: one module per name, one mutex of its own each (THR-LS1)" begin
    K = 100
    names = [_nm("ls03_m", k) for k in 1:K]
    n0 = length(LSGD.modules)
    got = _tasks() do i
        d = Vector{Any}(undef, K)
        for k in circshift(1:K, 11 * i)
            d[k] = LK.lookupModule(LSGD, names[k])
        end
        d
    end
    @test length(LSGD.modules) == n0 + K
    @test all(k -> all(d -> d[k] === got[1][k], got), 1:K)          # one module per name for every task
    @test all(k -> LK.isCurrentModule(LSGD.modules, names[k]) === got[1][k], 1:K)
    mods = got[1]
    @test allunique(objectid(m) for m in mods)
    @test allunique(objectid(m.mutex) for m in mods)                # a mutex of its own each (pl-modul.c: `m->mutex`)
    @test all(m.mutex.name == LK.sym_text(m.atom) for m in mods)
    @test all(m.mutex !== LSGD.modules.mutex for m in mods)           # not the table's L_MODULE
end

@testset "ls04 isCurrentModule while another task creates modules: nothing or the module of that name (THR-LS1)" begin
    K = 150
    names = [_nm("ls04_m", k) for k in 1:K]
    ks = [LK.sym_key(n) for n in names]
    done = Threads.Atomic{Bool}(false)
    writer = Threads.@spawn begin
        for k in 1:K
            LK.lookupModule(LSGD, names[k])
            k % 8 == 0 && yield()
        end
        done[] = true
    end
    readers = [
        Threads.@spawn(
            begin
                bad = 0
                while !done[]
                    for k in 1:K
                        m = LK.isCurrentModule(LSGD.modules, names[k])
                        m === nothing && continue
                        LK.sym_key(m.atom) == ks[k] || (bad += 1)
                    end
                    yield()
                end
                bad
            end
        ) for _ in 1:4
    ]
    wait(writer)
    @test all(==(0), fetch.(readers))
    @test all(k -> LK.isCurrentModule(LSGD.modules, names[k]) !== nothing, 1:K)
end

# ROW ls05/ls06: the atom table (L_REHASH_ATOMS)
@testset "ls05 lookupBlob (lookupAtom): the same texts from N tasks: one atom per text, one word (THR-LS1)" begin
    K = 1000
    texts = [_bytes("ls05_t$(k)") for k in 1:K]
    atoms = LSGD.atoms
    s0 = atoms.statistics_atoms
    got = _tasks() do i
        w = Vector{UInt64}(undef, K)
        for k in circshift(1:K, 131 * i)
            w[k] = LK.lookupAtom(atoms, texts[k])
        end
        w
    end
    @test atoms.statistics_atoms == s0 + K                          # every text inserted once
    @test all(w -> w == got[1], got)                                # the same word for every task
    @test allunique(got[1])
    @test [LK.lookupAtom(atoms, t) for t in texts] == got[1]        # a lookup finds what the tasks inserted
    @test atoms.statistics_atoms == s0 + K
end

@testset "ls06 lookupBlob (lookupAtom): distinct texts from N tasks: every insert kept, through the rehash (THR-LS1)" begin
    K = 1500
    atoms = LSGD.atoms
    s0 = atoms.statistics_atoms
    b0 = atoms.table.buckets
    texts = [[_bytes("ls06_t$(i)_$(k)") for k in 1:K] for i in 1:LSNT]
    got = _tasks() do i
        UInt64[LK.lookupAtom(atoms, t) for t in texts[i]]
    end
    @test atoms.statistics_atoms == s0 + LSNT * K
    @test allunique(vcat(got...))                                   # no two texts share an atom, none lost
    @test atoms.table.buckets >= b0
    for i in 1:LSNT
        @test UInt64[LK.lookupAtom(atoms, t) for t in texts[i]] == got[i]
    end
    @test atoms.statistics_atoms == s0 + LSNT * K                     # the second pass inserted nothing
end

# ROW ls07: the functor table (L_FUNCTOR)
@testset "ls07 lookupFunctorDef: N tasks, the same (atom, arity) pairs: one functor per pair (THR-LS1)" begin
    K = 300
    atoms = LSGD.atoms
    functors = LSGD.functors
    aw = UInt64[LK.lookupAtom(atoms, _bytes("ls07_a$(k)")) for k in 1:K]
    pairs = [(j, a) for j in 1:K for a in 1:3]
    f0 = functors.statistics_functors
    got = _tasks() do i
        d = Dict{Tuple{Int, Int}, UInt64}()
        for (j, a) in circshift(pairs, 53 * i)
            d[(j, a)] = LK.lookupFunctorDef(functors, aw[j], a)
        end
        d
    end
    @test functors.statistics_functors == f0 + 3K                   # every pair inserted once
    @test all(d -> d == got[1], got)                                # the same word for every task and pair
    @test allunique(values(got[1]))
    for (j, a) in pairs
        @test LK.isCurrentFunctor(functors, aw[j], a) == got[1][(j, a)]
    end
    @test functors.statistics_functors == f0 + 3K
end

# ROW ls08: the lock hygiene
@testset "ls08 every lock the sites take is released; a held L_MODULE refuses isCurrentModule and allows _lookupHTable_modules (THR-LS1)" begin
    for id in (LK.L_MODULE, LK.L_REHASH_ATOMS, LK.L_FUNCTOR)
        cm = LSGD.mutexes[id + 1]
        @test cm.lock_count == 0 && !islocked(cm.mutex) && (@atomic cm.owner) === nothing
        @test cm.count > 0                                          # the rows above and the boot took it
    end
    @test LSGD.modules.mutex === LSGD.mutexes[LK.L_MODULE + 1]
    @test LSGD.atoms.mutex === LSGD.mutexes[LK.L_REHASH_ATOMS + 1]
    @test LSGD.functors.mutex === LSGD.mutexes[LK.L_FUNCTOR + 1]
    @test all(m.mutex.lock_count == 0 && !islocked(m.mutex.mutex) for m in LSGD.modules)
    user = lk_sym(_P, :user)
    LK.PL_LOCK(LSGD, LK.L_MODULE)
    try
        @test_throws ErrorException LK.isCurrentModule(LSGD.modules, user)    # a relock is an error (the risk of every later site)
        @test LK._lookupHTable_modules(LSGD.modules, user) === LK.MODULE_user(LSGD)
    finally
        LK.PL_UNLOCK(LSGD, LK.L_MODULE)
    end
    @test LK.isCurrentModule(LSGD.modules, user) === LK.MODULE_user(LSGD)
    @test !islocked(LSGD.modules.mutex.mutex) && LSGD.modules.mutex.lock_count == 0
end

# ROW ls09: LOCKMODULE / UNLOCKMODULE
@testset "ls09 LOCKMODULE/UNLOCKMODULE take the module's own mutex, count, and refuse a relock (pl-thread.h:332-333)" begin
    m = LK.lookupModule(LSGD, lk_sym(_P, :ls09_mod))
    cm = m.mutex
    c0 = cm.count
    @test LK.LOCKMODULE(m) === nothing
    @test cm.lock_count == 1 && cm.count == c0 + 1 && islocked(cm.mutex) && (@atomic cm.owner) === current_task()
    @test_throws ErrorException LK.LOCKMODULE(m)
    @test cm.count == c0 + 1 && cm.lock_count == 1
    @test LK.UNLOCKMODULE(m) === nothing
    @test cm.lock_count == 0 && !islocked(cm.mutex) && (@atomic cm.owner) === nothing
    # another module's mutex is free while this one is held, and a lookup of procedures in it takes it
    other = LK.lookupModule(LSGD, lk_sym(_P, :ls09_other))
    LK.LOCKMODULE(m)
    try
        @test LK.lookupProcedure(lk_sym(_P, :ls09_p), 0, other) isa LK.Procedure
        @test other.mutex.count > 0 && other.mutex.lock_count == 0
    finally
        LK.UNLOCKMODULE(m)
    end
    # the module's lock is held by another task: a lookup waits, counts a collision and then answers
    held = Base.Event()
    release = Base.Event()
    t1 = Threads.@spawn begin
        LK.LOCKMODULE(m)
        notify(held)
        wait(release)
        LK.UNLOCKMODULE(m)
    end
    wait(held)
    k0 = cm.collisions
    t2 = Threads.@spawn LK.lookupProcedure(lk_sym(_P, :ls09_q), 0, m)
    @test timedwait(() -> cm.collisions == k0 + 1, 30.0) === :ok
    @test !istaskdone(t2)                                           # waits for t1's hold
    notify(release)
    wait(t1)
    @test fetch(t2) isa LK.Procedure
    @test cm.lock_count == 0 && !islocked(cm.mutex)
end

# ROW ls10: an uncontended pair allocates nothing
_ls_pair!(cm::LK.counting_mutex) = (LK.countingMutexLock(cm); LK.countingMutexUnlock(cm); nothing)
_ls_pl!(gd) = (LK.PL_LOCK(gd, LK.L_FLAG); LK.PL_UNLOCK(gd, LK.L_FLAG); nothing)
_ls_lm!(m) = (LK.LOCKMODULE(m); LK.UNLOCKMODULE(m); nothing)

@testset "ls10 an uncontended lock/unlock pair allocates nothing: countingMutexLock, PL_LOCK, LOCKMODULE (THR-LS1)" begin
    cm = LK.counting_mutex("L_ALLOC_ROW")
    m = LK.lookupModule(LSGD, lk_sym(_P, :ls10_mod))
    _ls_pair!(cm); _ls_pl!(LSGD); _ls_lm!(m)                          # warm: compile before measuring
    @test @allocated(_ls_pair!(cm)) == 0
    @test @allocated(_ls_pl!(LSGD)) == 0
    @test @allocated(_ls_lm!(m)) == 0
    @test cm.lock_count == 0 && m.mutex.lock_count == 0
end

# ROW ls11: how often each site takes its lock, on one task (deterministic: no race needed). A "drop the lock" mutant changes the count.
@testset "ls11 the lock count of a site, one task: lookupProcedure 2 new / 1 known, isCurrentProcedure 1, isCurrentModule 1, lookupModule 2 new / 1 known, lookupAtom 1, lookupFunctorDef 1 (THR-LS1)" begin
    m = LK.lookupModule(LSGD, lk_sym(_P, :ls11_mod))
    cm = m.mutex
    n = _nm("ls11_p", 1)
    c0 = cm.count
    p = LK.lookupProcedure(n, 0, m)                                 # new: the read, then the add
    @test cm.count == c0 + 2
    @test LK.lookupProcedure(n, 0, m) === p                         # known: the read only
    @test cm.count == c0 + 3
    @test LK.isCurrentProcedure(LK.sym_key(n), 0, m) === p
    @test cm.count == c0 + 4
    @test LK.isCurrentProcedure(LK.sym_key(n), 7, m) === nothing    # no such pair: still the read
    @test cm.count == c0 + 5
    @test cm.lock_count == 0
    mt = LSGD.modules.mutex
    nm = _nm("ls11_m", 1)
    c0 = mt.count
    @test LK.isCurrentModule(LSGD.modules, nm) === nothing
    @test mt.count == c0 + 1
    m2 = LK.lookupModule(LSGD, nm)                                  # new: isCurrentModule, then PL_LOCK(L_MODULE)
    @test mt.count == c0 + 3
    @test LK.lookupModule(LSGD, nm) === m2                          # known: isCurrentModule only
    @test mt.count == c0 + 4
    @test mt.lock_count == 0
    at = LSGD.atoms.mutex
    c0 = at.count
    w = LK.lookupAtom(LSGD.atoms, _bytes("ls11_atom"))              # new
    @test at.count == c0 + 1
    @test LK.lookupAtom(LSGD.atoms, _bytes("ls11_atom")) == w       # known: the lookup is under the lock too
    @test at.count == c0 + 2
    @test at.lock_count == 0
    ft = LSGD.functors.mutex
    c0 = ft.count
    f = LK.lookupFunctorDef(LSGD.functors, w, 2)                    # new
    @test ft.count == c0 + 1
    @test LK.lookupFunctorDef(LSGD.functors, w, 2) == f             # known
    @test ft.count == c0 + 2
    @test ft.lock_count == 0
end

# ROW ls12: the lock excludes. Hold the lock in one task, call the site in another: it waits (a collision is counted) and answers once the lock is free.
"Hold `cm` in a task, run `f()` in another: `(waited, result)`; `waited` is true when `f` was still waiting after it counted a collision."
function _blocked_by(cm::LK.counting_mutex, f)
    held = Base.Event()
    release = Base.Event()
    t1 = Threads.@spawn begin
        LK.countingMutexLock(cm)
        notify(held)
        wait(release)
        LK.countingMutexUnlock(cm)
    end
    wait(held)
    k0 = cm.collisions
    t2 = Threads.@spawn f()
    timedwait(() -> istaskdone(t2) || cm.collisions == k0 + 1, 30.0)
    waited = !istaskdone(t2) && cm.collisions == k0 + 1
    notify(release)
    wait(t1)
    return waited, fetch(t2)
end

@testset "ls12 a site waits for its lock: isCurrentProcedure, isCurrentModule, lookupModule, lookupAtom, lookupFunctorDef (THR-LS1)" begin
    m = LK.lookupModule(LSGD, lk_sym(_P, :ls12_mod))
    n = _nm("ls12_p", 1)
    p = LK.lookupProcedure(n, 0, m)
    waited, r = _blocked_by(m.mutex, () -> LK.isCurrentProcedure(LK.sym_key(n), 0, m))
    @test waited && r === p
    waited, r = _blocked_by(m.mutex, () -> LK.lookupProcedure(n, 0, m))
    @test waited && r === p
    waited, r = _blocked_by(LSGD.modules.mutex, () -> LK.isCurrentModule(LSGD.modules, lk_sym(_P, :ls12_mod)))
    @test waited && r === m
    waited, r = _blocked_by(LSGD.modules.mutex, () -> LK.lookupModule(LSGD, lk_sym(_P, :ls12_mod2)))
    @test waited && r === LK.isCurrentModule(LSGD.modules, lk_sym(_P, :ls12_mod2))
    w = LK.lookupAtom(LSGD.atoms, _bytes("ls12_atom"))
    waited, r = _blocked_by(LSGD.atoms.mutex, () -> LK.lookupAtom(LSGD.atoms, _bytes("ls12_atom")))
    @test waited && r == w
    f = LK.lookupFunctorDef(LSGD.functors, w, 1)
    waited, r = _blocked_by(LSGD.functors.mutex, () -> LK.lookupFunctorDef(LSGD.functors, w, 1))
    @test waited && r == f
    for cm in (m.mutex, LSGD.modules.mutex, LSGD.atoms.mutex, LSGD.functors.mutex)
        @test cm.lock_count == 0 && !islocked(cm.mutex)
    end
end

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
    waited, g0, r = _ls_gen_blocked(() -> (LK.assertDefinition!(LSGD, def, cl, LK.CL_END); cl.generation_created))
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    waited, g0, r = _ls_gen_blocked(() -> (LK.retract_clause!(LSGD, nothing, cl, LK.gen_t(0)); cl.generation_erased))
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    _, cl2 = _ls_fact(ld, :ls15_f, 2)
    LK.assertDefinition!(LSGD, def, cl2, LK.CL_END)
    waited, g0, r = _ls_gen_blocked(() -> (LK.removeClausesPredicate!(LSGD, def, 0, false); cl2.generation_erased))
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    _, cl3 = _ls_fact(ld, :ls15_g, 1)
    LK.tr_clause_table(ld.transaction)[cl3] = LK.GEN_ASSERTZ
    waited, g0, r = _ls_gen_blocked(() -> (LK.transaction_commit(LSGD, ld); cl3.generation_created))
    @test waited && r == g0 + 6 && LK.global_generation(LSGD) == g0 + 6
    cm = _ls_gm()
    @test cm.lock_count == 0 && !islocked(cm.mutex)
end

# ROW ls16: the hot path allocates nothing
_ls_gen!(def) = (LK.next_generation!(LSGD, def); nothing)
_ls_gget() = (LK.global_generation(LSGD); nothing)

@testset "ls16 an uncontended next_generation! and a global_generation read allocate nothing (THR-LS1c)" begin
    def = LK.lookupProcedure(lk_sym(_P, :ls16_p), 0, LK.MODULE_user(LSGD)).definition
    _ls_gen!(def); _ls_gget()                                        # warm: compile before measuring
    @test @allocated(_ls_gen!(def)) == 0
    @test @allocated(_ls_gget()) == 0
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
        IdDict{LK.Procedure{_P}, LK.p_reload{_P}}(), LK.GEN_RELOAD, 0, IdDict{LK.module_t{_P}, LK.m_reload{_P}}(), UInt32(0)
    )
    cl1.generation_erased = rl.reload_gen                            # what the reload left (delete_pending_clauses)
    cl2.generation_created = rl.reload_gen                           # what the reload added (assertProcedureSource)
    r = LK.p_reload{_P}(def, LK.gen_t(0), nothing, nothing, UInt64(LK.P_MODIFIED), UInt32(0))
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
    waited, g0, gen = _ls_gen_blocked(() -> (LK.reconsultFinalizePredicate(LSGD, ld, rl, def, r); cl2.generation_created))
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

@testset "ls18 raiseGcSignal! in another task: the owner's poll sees ALERT_SIGNAL every round, its own limit bit kept; clearGcSignal! clears it (THR-LS1c)" begin
    K = 500
    ld = LK.PL_local_data{_P}(LSGD)
    ld.depth_info_limit = 1000                                       # an owner's bit the raise must keep (ALERT_DEPTHLIMIT)
    LK.updateAlerted(ld)
    a0 = @atomic :monotonic ld.alerted
    @test (a0 & LK.ALERT_DEPTHLIMIT) != 0 && (a0 & LK.ALERT_SIGNAL) == 0
    go = Channel{Int}(1)
    done = Channel{Int}(1)
    t = Threads.@spawn for i in go                                   # the raiser: one raise per round
        LK.raiseGcSignal!(ld, LK.SIG_TUNE_GC)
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
@testset "ls19 raiseGcSignal! ors ALERT_SIGNAL into the bits it finds (twice: both signals pending, one bit); updateAlerted recomputes them (THR-LS1c)" begin
    ld = LK.PL_local_data{_P}(LSGD)
    LK.updateAlerted(ld)
    a0 = @atomic :monotonic ld.alerted
    @test (a0 & (LK.ALERT_SIGNAL | LK.ALERT_DEPTHLIMIT)) == 0
    ld.depth_info_limit = 5
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == a0 | LK.ALERT_DEPTHLIMIT
    @test LK.raiseGcSignal!(ld, LK.SIG_TUNE_GC)
    @test (@atomic :monotonic ld.alerted) == a0 | LK.ALERT_DEPTHLIMIT | LK.ALERT_SIGNAL   # alerted|ALERT_SIGNAL
    @test LK.raiseGcSignal!(ld, LK.SIG_GC)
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

# ROW ls20: the hot read and the two swaps allocate nothing
_ls_alert_poll(ld) = (@atomic :monotonic ld.alerted) != 0            # the I_ENTER test (pl-vmi.c:1798)
_ls_upd!(ld) = (LK.updateAlerted(ld); nothing)
_ls_raise!(ld) = (LK.raiseGcSignal!(ld, LK.SIG_TUNE_GC); nothing)
_ls_clear!(ld) = (LK.clearGcSignal!(ld, LK.SIG_TUNE_GC); nothing)

@testset "ls20 the alerted poll, updateAlerted, raiseGcSignal! and clearGcSignal! allocate nothing (THR-LS1c)" begin
    ld = LK.PL_local_data{_P}(LSGD)
    _ls_alert_poll(ld); _ls_upd!(ld); _ls_raise!(ld); _ls_clear!(ld)   # warm: compile before measuring
    @test @allocated(_ls_alert_poll(ld)) == 0
    @test @allocated(_ls_upd!(ld)) == 0
    @test @allocated(_ls_raise!(ld)) == 0
    @test @allocated(_ls_clear!(ld)) == 0
    @test !LK.is_signalled(ld)
end
