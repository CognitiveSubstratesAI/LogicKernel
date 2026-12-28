# ORIGINAL: LK-ONLY — the collector thread, white box (S13GCT11): the scan of another engine's frames against that engine's growth, no signal to
# the collector while a lock of the registration is waited for or held, the copied database without a collector, the halt with a collection
# requested or running (pl-thread.c `forThreadLocalDataUnsuspended`, `signalGCThread`, `GCmain`, `exitPrologThreads`; pl-proc.c
# `registerDirtyDefinition`, `retractClauseDefinition`; swipl-devel 18168e629eab). test/thread/test_s13gct10_wb.jl
# No goal reads these states, so no value here is swipl's: they are read off the C, and for the copy off src/gd_template.jl (upstream has no copy).
# The rows that need a second Julia thread (a live collector) are not run with one thread: `GCthread` starts none there.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-proc.jl, src/gd_template.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G10 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _G10_PROGRAM = raw"""
:- dynamic(f/1).
:- dynamic(g/1).
:- dynamic(h/1).
f(1). f(2). f(3).
g(1). g(2). g(3).
h(1). h(2). h(3).
"""

# a booted database with the program and the flag `gc_thread` on
function _g10_env(d::String)
    f = joinpath(d, "s13gct10.pl")
    write(f, _G10_PROGRAM)
    gd = LK.PL_global_data{_G10}()
    ld = LK.PL_local_data{_G10}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    return gd, ld
end

_g10_key(name::Symbol) = LK.sym_key(lk_sym(_G10, name))
_g10_def(gd, name::Symbol) =
    LK.isCurrentProcedure(_g10_key(name), 1, LK.MODULE_user(gd)).definition

_g10_until(f, secs=60.0) = timedwait(f, secs; pollint=0.01) === :ok

# a RUNNING thread record that no task runs, with a local data of its own
function _g10_record(gd)
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    info.thread_data.GD = gd
    @atomic info.thread_data.magic = LK.LD_MAGIC            # started: `initialise_thread`
    return info
end

# ── 1. the scan lock ────────────────────────────────────────────────────────────────────────────────────────────────────────────

@testset "S13GCT11 w01: an engine that is being scanned grows its frame vector after the scan" begin
    gd = LK.PL_global_data{_G10}()
    ld = LK.PL_local_data{_G10}(gd)
    ld.GD = gd
    other = _g10_record(gd).thread_data
    LK._resize_local!(other, 0)                             # compiled here, not under the lock
    n = length(other.frames)
    size = max(length(other.slots), n * LK.SIZEOF_LOCALFRAME) + LK.SIZEOF_LOCALFRAME
    seen = LK.PL_local_data{_G10}[]
    grower = Ref{Union{Nothing, Task}}(nothing)
    LK.forThreadLocalDataUnsuspended(
        ld,
        function (tld, ctx)
            push!(seen, tld)
            nslots = length(tld.slots)
            started = Threads.Atomic{Bool}(false)
            grower[] = Threads.@spawn begin
                started[] = true
                LK._resize_local!(tld, size)
            end
            # the engine stands at the lock before its first vector: neither the slots nor the frames grow (S13ENTERGC)
            @test _g10_until(() -> started[])
            @test !_g10_until(
                () -> length(tld.frames) != n || length(tld.slots) != nslots, 1.0
            )
            @test !istaskdone(grower[])
            LK.markPredicatesInEnvironments!(tld, ctx)      # what clause GC reads there
            @test length(tld.frames) == n
        end,
        gd
    )
    @test length(seen) == 1 && seen[1] === other            # not the caller's own
    @test _g10_until(() -> istaskdone(grower[])) && !istaskfailed(grower[])
    @test length(other.frames) == cld(size, LK.SIZEOF_LOCALFRAME) > n
    @test !islocked(other.scan_lock)
end

# ── 2. the signal comes after the last lock ─────────────────────────────────────────────────────────────────────────────────────

# a collector that takes requests and never works on them, and enough erased bytes that every registration asks for a collection
function _g10_fake_collector!(gd, ld)
    info = _g10_record(gd)
    gd.thread.gc_id = info.pl_tid
    gd.clauses_erased_size += 1 << 40
    @test LK.considerClauseGC!(gd, ld)
    return gd.thread
end

function _g10_clauses(def)
    out = LK.Clause{_G10}[]
    c = def.impl_clauses.first_clause
    while c !== nothing
        push!(out, c.clause)
        c = c.next
    end
    return out
end

_g10_asked(ts) = ts.gc_requests == LK.GCREQUEST_CGC

@testset "S13GCT11 w02: no request while L_TABLE or L_PREDICATE is another task's, one after its release" begin
    mktempdir() do d
        gd, ld = _g10_env(d)
        ts = _g10_fake_collector!(gd, ld)
        @test gd.thread_enabled                             # else PL_LOCK takes nothing
        f, g, h = _g10_def(gd, :f), _g10_def(gd, :g), _g10_def(gd, :h)
        fcl = _g10_clauses(f)
        @test length(fcl) == 3
        register(def) = LK.registerDirtyDefinition!(gd, ld, def)
        retract(cl) = LK.retract_clause!(gd, ld, cl, LK.gen_t(0))

        # both calls once without a rival: they compile, and each asks
        @test ts.gc_requests == 0
        @test retract(fcl[1]) && _g10_asked(ts)
        ts.gc_requests = 0

        # registerDirtyDefinition!: its last lock is L_TABLE
        begun = Threads.Atomic{Bool}(false)
        LK.PL_LOCK(gd, LK.L_TABLE)
        local t
        try
            t = Threads.@spawn (begun[]=true; register(g))
            @test _g10_until(() -> begun[])
            @test !_g10_until(() -> ts.gc_requests != 0 || istaskdone(t), 1.0)
            @test (g.flags & LK.P_DIRTYREG) == 0            # it waits for the table
        finally
            LK.PL_UNLOCK(gd, LK.L_TABLE)
        end
        @test _g10_until(() -> istaskdone(t)) && !istaskfailed(t)
        @test (g.flags & LK.P_DIRTYREG) != 0 && haskey(gd.procedures_dirty, g)
        @test _g10_asked(ts)
        ts.gc_requests = 0

        # retract_clause!: f is registered, so L_PREDICATE is its last lock before the signal
        @test (f.flags & LK.P_DIRTYREG) != 0
        cl = fcl[2]
        born = cl.generation_erased
        LK.PL_LOCK(gd, LK.L_PREDICATE)
        try
            t = Threads.@spawn retract(cl)
            @test _g10_until(() -> cl.generation_erased != born)    # past L_GENERATION
            @test !_g10_until(() -> ts.gc_requests != 0 || istaskdone(t), 1.0)
            @test (cl.flags & LK.CL_ERASED) == 0
        finally
            LK.PL_UNLOCK(gd, LK.L_PREDICATE)
        end
        @test _g10_until(() -> istaskdone(t)) && fetch(t) === true
        @test (cl.flags & LK.CL_ERASED) != 0
        @test _g10_asked(ts)
        ts.gc_requests = 0

        # the other way round: a task that is held up in the signal itself holds none of the three locks
        hcl = _g10_clauses(h)[1]
        lock(ts.gc_mutex)
        try
            t = Threads.@spawn retract(hcl)
            @test _g10_until(() -> (h.flags & LK.P_DIRTYREG) != 0)
            @test !_g10_until(() -> istaskdone(t), 1.0)     # it waits for gc_mutex
            for id in (LK.L_TABLE, LK.L_PREDICATE, LK.L_GENERATION)
                @test lk_lock_free(gd, id)
            end
            @test ts.gc_requests == 0
        finally
            unlock(ts.gc_mutex)
        end
        @test _g10_until(() -> istaskdone(t)) && fetch(t) === true
        @test _g10_asked(ts)
    end
end

"The name of the function a definition's left side `sig` defines, or `nothing`."
function _g10_defined(sig)
    while sig isa Expr && sig.head in (:where, :(::), :call)
        sig = sig.args[1]
    end
    sig isa Expr && sig.head === :. && (sig = sig.args[end])
    sig isa QuoteNode && (sig = sig.value)
    return sig isa Symbol ? sig : nothing
end

_g10_is_def(ex::Expr) =
    ex.head === :function ||
    (ex.head === :(=) && ex.args[1] isa Expr && ex.args[1].head in (:call, :where, :(::)))

"Push the function around every mention of the name `target` in the code `ex`; definitions of it, comments and strings are none."
function _g10_mentions!(out::Vector{Symbol}, ex, target::Symbol, around::Symbol)
    if ex isa QuoteNode
        _g10_mentions!(out, ex.value, target, around)
    elseif ex === target
        push!(out, around)
    elseif ex isa Expr
        if _g10_is_def(ex)
            name = _g10_defined(ex.args[1])
            name === nothing || (around = name)
            for a in ex.args[2:end]
                _g10_mentions!(out, a, target, around)
            end
        else
            for a in ex.args
                _g10_mentions!(out, a, target, around)
            end
        end
    end
    return out
end

# w02 and w04 read the lock order of a caller each; a new caller of `signalGCThread` joins this list and gets such a row.
@testset "S13GCT11 w03: the callers of signalGCThread in src are those of the C" begin
    probe = Meta.parseall(
        """
        "signalGCThread(a)"
        signalGCThread(x) = 1
        f(x) = LK.signalGCThread(x)    # signalGCThread(b)
        function g(x::T)::Int where {T}
            map(signalGCThread, x)
        end
        """
    )
    @test _g10_mentions!(Symbol[], probe, :signalGCThread, :toplevel) == [:f, :g]
    found = Symbol[]
    defined = 0
    for (dir, _, files) in walkdir(joinpath(pkgdir(LogicKernel), "src")), file in files
        endswith(file, ".jl") || continue
        text = read(joinpath(dir, file), String)
        occursin("signalGCThread", text) || continue
        defined += count(r"^function signalGCThread\("m, text)
        code = Meta.parseall(text; filename=file)
        _g10_mentions!(found, code, :signalGCThread, :toplevel)
    end
    @test defined == 1
    # the C's callers at af9e2e7e: pl-atom.c, pl-funct.c:366, pl-modul.c:213 and :232, pl-proc.c:334, :3051 and :3719
    @test unique(found) == [
        :considerAGCType, :considerAGC, :considerFunctorGC, :considerModuleGC,
        :destroyedTemporaryModule, :considerProcedureGC, :registerDirtyDefinition!,
        :reconsultFinalizePredicate
    ]
end

@testset "S13GCT11 w04: a dropped atom that spends the margin asks the collector without L_THREAD" begin
    mktempdir() do d
        gd, ld = _g10_env(d)
        ts = _g10_fake_collector!(gd, ld)
        @test gd.thread_enabled                             # else PL_LOCK takes nothing
        atoms = gd.atoms
        records = map((:s13g1b_w04a, :s13g1b_w04b)) do name
            w = LK._atom_word!(ld, lk_sym(_G10, name))
            p = LK.fetchAtomArray(atoms, LK.indexAtom(w))
            LK.register_atom(atoms, p)
            p
        end
        atoms.margin = 1
        drop(p) = (
            atoms.non_garbage=(@atomic atoms.unregistered);
            LK.unregister_atom(atoms, p, ld)
        )
        ts.gc_requests = 0

        # once without a rival: it compiles, and the database learns its main engine under L_THREAD
        @test drop(records[1]) && ts.gc_requests == LK.GCREQUEST_AGC
        ts.gc_requests = 0

        LK.PL_LOCK(gd, LK.L_THREAD)
        try
            t = Threads.@spawn drop(records[2])
            @test _g10_until(() -> istaskdone(t)) && !istaskfailed(t)
            @test ts.gc_requests == LK.GCREQUEST_AGC
        finally
            LK.PL_UNLOCK(gd, LK.L_THREAD)
        end
    end
end

# ── 3. the copied database ──────────────────────────────────────────────────────────────────────────────────────────────────────

# a database with a worker that has ended (no local data) and a hand-made collector record, both with an alias and a handle
function _g10_with_collector(order::Symbol)
    gd = LK.setupProlog(_G10)
    ld = LK.PL_local_data{_G10}(gd)
    ld.GD = gd
    LK._set_main_engine!(gd, ld)
    made = Dict{Symbol, LK.PL_thread_info{_G10}}()
    for who in (order === :gc ? (:gc, :worker) : (:worker, :gc))
        info = _g10_record(gd)
        @test LK.aliasThread!(ld, info.pl_tid, lk_sym(_G10, :thread), lk_sym(_G10, who))
        LK.create_thread_handle(gd, info)
        made[who] = info
    end
    worker = made[:worker]
    worker.status = LK.PL_THREAD_SUCCEEDED
    worker.thread_data = nothing
    LK.drop_boot_std_streams!(gd, ld)                       # a database with a live stream is not copied
    return gd, ld, made[:gc], worker
end

@testset "S13GCT11 w04: the copy leaves out a collector ($state, $order made first)" for (
    state, order
) in Iterators.product(
    (:running, :starting, :ended), (:gc, :worker)
)
    gd, ld, gc, worker = _g10_with_collector(order)
    ts = gd.thread
    ts.gc_initialized = true
    ts.gc_requests = LK.GCREQUEST_CGC
    if state === :running
        ts.gc_id = gc.pl_tid
        ts.gc_starting = true
        gc.cancel = LK.cancelGCThread
    elseif state === :starting                              # attached as `gc`, GC_id not set yet
        ts.gc_starting = true
    else                                                    # ended, not joined: `freePrologThread!` took its local data
        gc.cancel = LK.cancelGCThread
        gc.status = LK.PL_THREAD_SUCCEEDED
        gc.thread_data = nothing
    end
    push!(ts.ld_free_list, LK._bare_local_data(gd))
    @atomic gd.clauses_cgc_active = true

    c = LK.copy_global_data(gd)
    y = c.thread
    @test y !== ts
    @test (y.gc_id, y.gc_starting, y.gc_initialized, y.gc_requests) == (0, false, false, 0)
    @test y.gc_mutex !== ts.gc_mutex && y.gc_cond !== ts.gc_cond
    @test y.gc_cond.lock === y.gc_mutex
    @test !(@atomic c.clauses_cgc_active)
    @test isempty(y.ld_free_list)

    # the record, the alias, the handle's link and highest_id
    @test length(y.infos) == 3 && y.infos[gc.pl_tid] === nothing
    @test y.highest_id == (order === :gc ? 3 : 2)
    @test y.highest_allocated == 3
    @test !haskey(y.thread_table, _g10_key(:gc))
    gch = findfirst(h -> h !== nothing && h.info === gc, ts.handles)
    wh = findfirst(h -> h !== nothing && h.info === worker, ts.handles)
    @test y.handles[gch] !== nothing && y.handles[gch].info === nothing &&
        y.handles[gch].alias === nothing
    @test y.handles[gch].engine_id == gc.pl_tid

    # the worker is copied whole
    w = y.infos[worker.pl_tid]
    @test w !== worker && w.pl_tid == worker.pl_tid && w.status == LK.PL_THREAD_SUCCEEDED
    @test y.thread_table[_g10_key(:worker)] == worker.symbol == w.symbol != 0
    @test y.handles[wh].info === w

    # statistics(threads): a collector that still has its local data counts as ended in the copy
    @test c.statistics_threads_created == gd.statistics_threads_created
    @test c.statistics_threads_finished ==
        gd.statistics_threads_finished + (state === :ended ? 0 : 1)

    # the copy hands out the collector's slot again, then the next id
    @test y.free == [gc.pl_tid]
    @test LK.alloc_thread(c).pl_tid == gc.pl_tid
    @test LK.alloc_thread(c).pl_tid == 4

    # the source is as it was
    @test ts.infos[gc.pl_tid] === gc && ts.infos[worker.pl_tid] === worker
    @test ts.highest_id == 3 && ts.thread_table[_g10_key(:gc)] == gc.symbol != 0
    @test ts.handles[gch].info === gc && length(ts.ld_free_list) == 1
    @test ts.gc_requests == LK.GCREQUEST_CGC && ts.gc_initialized
    @test (@atomic gd.clauses_cgc_active)
end

@testset "S13GCT11 w05: a thread that only has the alias gc is no collector" begin
    gd, ld, gc, worker = _g10_with_collector(:worker)
    gc.thread_data = nothing                                # no engine to copy
    y = LK.copy_global_data(gd).thread
    @test y.infos[gc.pl_tid] !== nothing && y.highest_id == 3
    @test y.thread_table[_g10_key(:gc)] == gc.symbol != 0
end

# signal a clause collection, wait until the collector runs and has nothing left to do; its thread id
function _g10_start(gd, ld)::Int
    @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
    @test _g10_until(() -> LK.gc_running(gd) != 0)
    @test _g10_until(() -> gd.thread.gc_requests == 0)
    # the signal that starts the thread is raised in this engine when the thread has not set its id yet (pl-thread.c signalGCThread:
    # `raiseSignal(LD, sig)`); this engine would run that collection at its next call and count one more
    LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC) && LK.clearGcSignal!(ld, LK.SIG_CLAUSE_GC)
    return LK.gc_running(gd)
end

if Threads.nthreads() > 1
    @testset "S13GCT11 w06: the thread table of a live collector, copied" begin
        mktempdir() do d
            gd, ld = _g10_env(d)
            ts = gd.thread
            tid = _g10_start(gd, ld)
            info = ts.infos[tid]
            @test info.task isa Task && ts.infos[1].thread_data === ld
            stay = IdDict()
            y = Base.deepcopy_internal(ts, stay)
            @test y isa LK.thread_state{_G10} && y !== ts
            @test Base.deepcopy_internal(ts, stay) === y    # one source, one copy
            @test (y.gc_id, y.gc_starting) == (0, false)
            @test (y.gc_initialized, y.gc_requests) == (false, 0)
            @test y.infos[tid] === nothing && y.highest_id < tid
            @test y.infos[1] !== ts.infos[1] && y.infos[1].thread_data === nothing
            @test !haskey(y.thread_table, _g10_key(:gc))
            @test all(
                h -> h === nothing || h.info === nothing || any(i -> i === h.info, y.infos),
                y.handles
            )
            # no engine and no task was entered
            @test !any(k -> k isa LK.PL_local_data || k isa Task, keys(stay))
            # the collector never noticed
            @test LK.gc_running(gd) == tid && ts.infos[tid] === info
            @test LK.symbol_thread_handle(gd, ts.thread_table[_g10_key(:gc)]).engine_id ==
                tid
            @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
            @test _g10_until(() -> ts.gc_requests == 0)
            @test LK.gc_running(gd) == tid
            @test LK.exitPrologThreads!(gd, ld)
            @test _g10_until(() -> !ts.gc_starting)
        end
    end

    # ── 4. the halt ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

    @testset "S13GCT11 w07: a halt right after a request ends the collector" begin
        mktempdir() do d
            gd, ld = _g10_env(d)
            ts = gd.thread
            tid = _g10_start(gd, ld)
            @test LK.removeClausesPredicate!(gd, _g10_def(gd, :f), 0, false) == 3
            @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
            @test LK.exitPrologThreads!(gd, ld)
            @test _g10_until(() -> !ts.gc_starting)
            @test ts.gc_id == 0 && ts.infos[tid] === nothing
            @test !(@atomic gd.clauses_cgc_active)
        end
        mktempdir() do d
            gd, ld = _g10_env(d)
            gd.halt_exit = false
            _g10_start(gd, ld)
            @test LK.removeClausesPredicate!(gd, _g10_def(gd, :f), 0, false) == 3
            @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
            how = LK.PL_cleanup(gd, ld, 0 | LK.PL_CLEANUP_NO_CANCEL)
            @test how == LK.PL_CLEANUP_SUCCESS
            @test _g10_until(() -> !gd.thread.gc_starting)
            @test gd.thread.gc_id == 0
        end
    end

    @testset "S13GCT11 w08: a halt in the middle of a collection: it is finished, then the collector ends" begin
        mktempdir() do d
            gd, ld = _g10_env(d)
            ts = gd.thread
            tid = _g10_start(gd, ld)
            f = _g10_def(gd, :f)
            @test LK.removeClausesPredicate!(gd, f, 0, false) == 3      # registered without an engine: no signal
            # 10.1.20 did not collect a clause erased in the current generation; 10.1.21 does, so this erasure is no longer needed for f's
            @test LK.removeClausesPredicate!(gd, _g10_def(gd, :g), 0, false) == 3
            runs = gd.clauses_cgc_count
            stop = LK.gc_sig_request(LK.SIG_PLABORT)
            # another task keeps the dirty table, the first lock of a collection, until the halt has told the collector to stop
            held = Threads.Atomic{Bool}(false)
            told = Threads.Atomic{Bool}(false)
            keeper = Threads.@spawn begin
                LK.PL_LOCK(gd, LK.L_TABLE)
                try
                    held[] = true
                    told[] = _g10_until(() -> (ts.gc_requests & stop) != 0)
                finally
                    LK.PL_UNLOCK(gd, LK.L_TABLE)
                end
            end
            @test _g10_until(() -> held[])
            table = gd.mutexes[LK.L_TABLE + 1]
            waits = table.collisions
            @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
            # it stands at the table: pl_garbage_collect_clauses! reads the size of the dirty table under the lock, before it sets
            # `clauses_cgc_active` (its DIVERGES line)
            @test _g10_until(() -> table.collisions > waits)
            @test gd.clauses_cgc_count == runs
            # `$gc_clear` takes back the clause request alone, so the stop request is still there after the collection
            @test LK.exitPrologThreads!(gd, ld)
            @test _g10_until(() -> istaskdone(keeper)) && told[]
            @test _g10_until(() -> !ts.gc_starting)
            @test ts.gc_id == 0 && ts.infos[tid] === nothing
            @test gd.clauses_cgc_count == runs + 1
            @test !(@atomic gd.clauses_cgc_active)
            @test f.impl_clauses.erased_clauses == 0
            @test f.impl_clauses.first_clause === nothing
        end
    end
end
