# UPSTREAM: swipl-devel src/pl-thread.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-thread.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2026, University of Amsterdam,
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-thread.c: no hunk of the diff touches the ported functions (hunks: freePrologThread, system_thread_id, detach_engine, `$thread_local_predicate_size`, the predicate table), the rest is the TH1 row (cfile:pl-thread.c).
# PREDICATE REFERENCES — the slice of SWI-Prolog's pl-thread.c that records which predicates an
# ongoing enumeration (retract/1, clause/2, a call) references and at which generation, so that
# clause garbage collection keeps every clause those enumerations can still see. The rest of
# pl-thread.c is threads, which the kernel does not have; since Y1 `ThreadCPUTime`, the CPU time of the
# calling thread, which statistics/2 reads; the single-thread form of thread_exit/1; since TH1 engines (O_ENGINES, THREADS off)
# the thread blob, the handle, `get_interactor` and the engine predicates (an engine is a second local data over the same database).
# Since TH1-B the lock table: the L_* mutexes of the database (`new_PL_mutexes`), `PL_LOCK`/`PL_UNLOCK` (pl-thread.h),
# `holdsLock` and `enableThreads`; no call site takes a lock yet (the sites are placed by TH1-C).

# PORT: pl-thread.c cgcActivatePredicate
"Record that `def` is accessed in generation `gen`, if it is dirty (pl-thread.c)."
function cgcActivatePredicate!(
    gd::PL_global_data{T}, def::Definition{T}, gen::gen_t
)::Nothing where {T}
    ddi = get(gd.procedures_dirty, def, nothing)
    if ddi !== nothing
        ddi_add_access_gen!(ddi, gen)
    end
    return nothing
end

# PORT: pl-thread.c pushPredicateAccessObj
# DIVERGES: the reference stack is a Vector (upstream: blocks of doubling size). Upstream's
# `enterDefinition()` is a no-op macro (pl-incl.h), so there is nothing to port. NOT PORTED: the
# depth limit — upstream raises `representation_error(predicate references)` past 2^20 − 1000
# references (MAX_BLOCKS) and returns NULL, which its callers handle; here the stack grows without
# limit (the divergence audit, docs/divergence_audit.md).
"""
    pushPredicateAccessObj!(ld, gd, def) -> definition_ref

Push a reference to `def` at its current generation; the enumeration runs in that generation
(pl-thread.c).
"""
function pushPredicateAccessObj!(
    ld::PL_local_data{T}, gd::PL_global_data{T}, def::Definition{T}
)::definition_ref{T} where {T}
    gen = current_generation(gd, ld, def)
    while gen != current_generation(gd, ld, def)        # do … while(): no other thread can move it
        gen = current_generation(gd, ld, def)
    end
    dref = definition_ref{T}(def, gen)
    push!(ld.predicate_references, dref)
    return dref
end

# PORT: pl-thread.c popPredicateAccess
# DIVERGES: removes the vector entry (upstream clears the top entry, or shifts the entries above an
# out-of-order one down, and decrements `top` — the same stack afterwards).
"Pop the reference to `def` — normally the top one; out of order is possible (pl-thread.c)."
function popPredicateAccess!(ld::PL_local_data{T}, def::Definition{T})::Nothing where {T}
    refs = ld.predicate_references
    top = length(refs)
    if refs[top].predicate === def
        pop!(refs)
        return nothing
    end
    while top > 0                                   # Out of order!
        if refs[top].predicate === def
            deleteat!(refs, top)
            return nothing
        end
        top -= 1
    end
    @assert false "popPredicateAccess!: predicate not referenced"
    return nothing
end

# PORT: pl-thread.c popNPredicateAccess
# (swipl-devel cbf4e189, src/pl-thread.c:8682-8704)
# DIVERGES: the reference stack is a Vector, so the entries go with `pop!` (upstream clears the top entry and decrements `top`);
# `leaveDefinition()` is a no-op macro (see `pushPredicateAccessObj!`).
"Pop the `n` top predicate references; the number left, upstream's `refs->top` (pl-thread.c)."
function popNPredicateAccess!(ld::PL_local_data, n::Integer)::Int
    refs = ld.predicate_references
    while n > 0
        @assert !isempty(refs) "popNPredicateAccess!: no reference left"
        pop!(refs)
        n -= 1
    end
    return length(refs)
end

# PORT: pl-thread.c markAccessedPredicates
"Record every referenced predicate's generation with clause GC (pl-thread.c)."
function markAccessedPredicates!(
    ld::PL_local_data{T}, gd::PL_global_data{T}
)::Nothing where {T}
    for dref in ld.predicate_references
        cgcActivatePredicate!(gd, dref.predicate, dref.generation)
    end
    return nothing
end

# PORT: pl-thread.c ThreadCPUTime
# DIVERGES: the pthread's clock is `CLOCK_THREAD_CPUTIME_ID`, the calling thread's: the kernel runs on
# the thread that calls it (`pthread_getcpuclockid(info->tid)` upstream); the system time of a
# thread is 0.0, as upstream's.
"""
    ThreadCPUTime(which) -> Float64

The CPU seconds the calling thread has used (pl-thread.c): the user time; the system time is 0.0.
"""
function ThreadCPUTime(which::Int)::Float64
    which == CPU_SYSTEM && return 0.0
    t = _clock_gettime(CLOCK_THREAD_CPUTIME_ID)
    return t === nothing ? 0.0 : t
end

# ---- ENGINES: THE THREAD BLOB, THE HANDLE AND `get_interactor` (TH1 engines, pl-thread.c at 18168e62) ----
# An engine is a second local data over the same database (`_create_engine`, below): the kernel has ONE OS thread, so the engine is entered
# on the caller's Julia task and a query is tied to the explicit `ld` argument (upstream: `PL_set_engine`/`TLD_set_LD`, the interactor
# mutex and the engine's own pthread identity have no counterpart). DIVERGES (TH1): the per-thread state the kernel keeps in the database
# (`reload_generation`, `locale.current`, `stacks_params`, `signals_handlers`, `halt_thread`, `paths_CWDdir`, `ld_table`) is ONE process copy
# that the engine shares: an engine runs interleaved, never concurrently, so nothing observes the difference until a thread has a
# local data of its own (the existing owner-TH1 notes on those fields).

# PORT: pl-thread.c thread_blob
# DIVERGES: no `release`, `write`, `save` or `load` slots (`PL_blob_t` has none): there is no atom GC, so a handle lives as long as
# `gd.thread.handles` (`engine_destroy/1` frees the engine, never the handle) and a handle is written `<thread>(0x...)`, the term layer's
# blob form, for an engine too (upstream: `<engine>(N,0x...)` / `<thread>(N,0x...)`): no row prints one. The payload is the handle's
# number in `gd.thread.handles` (upstream: the pointer).
"The blob type of a thread or engine handle (pl-thread.c `thread_blob`): unique by payload, non-text, named `thread`."
const thread_blob = PL_blob_t(PL_BLOB_UNIQUE, "thread")

# PORT: pl-thread.c initThreads
# DIVERGES: only the blob type is registered here (the thread table of `GD->thread` is `thread_state`, made with the database).
"Register the thread blob type in `atoms` (pl-thread.c)."
function initThreads!(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, thread_blob)
    return nothing
end

# ORIGINAL: the number of a handle as the 8 bytes of its blob (`thread_handle **` upstream, a pointer).
"The 8 bytes of a thread blob: the handle's number in `gd.thread.handles`, little-endian."
_thread_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))

# PORT: pl-thread.c symbol_thread_handle
# DIVERGES: the atom is a term `a` (`nothing` = 0) and the database is an argument; the handle is the one `a`'s blob payload numbers.
"The handle the atom `a` names when it is a thread blob, else `nothing` (pl-thread.c)."
function symbol_thread_handle(
    gd::PL_global_data{T}, a::Union{Nothing, T}
)::Union{Nothing, thread_handle{T}} where {T}
    (a === nothing || !is_blob(a)) && return nothing
    at = atomValue(gd.atoms, blob_handle(a))
    at.type === thread_blob || return nothing
    return gd.thread.handles[Int(reinterpret(Int64, at.name[1:8])[1])]
end

# PORT: pl-thread.c create_thread_handle
# DIVERGES: the handle is a Julia object numbered in `gd.thread.handles`; no mutex is allocated for an engine (no OS thread), and
# `info->symbol` is the blob atom.
"The handle of the thread record `info`, made with its blob on first use (pl-thread.c)."
function create_thread_handle(
    gd::PL_global_data{T}, info::PL_thread_info{T}
)::thread_handle{T} where {T}
    symbol = info.symbol
    if symbol !== nothing
        return symbol_thread_handle(gd, symbol)::thread_handle{T}
    end
    th = thread_handle{T}(
        info, nothing, nothing, info.pl_tid, UInt32(0), length(gd.thread.handles) + 1,
        0, 0, nothing, nothing, false
    )
    push!(gd.thread.handles, th)
    bytes = _thread_bytes(th.serial)
    w, _ = lookupBlob(gd.atoms, bytes, length(bytes), thread_blob)    # lookupBlob((char*)&ref, sizeof(ref), &thread_blob, &new)
    th.symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
    info.symbol = th.symbol
    return th
end

# PORT: pl-thread.c unify_thread_id
# DIVERGES: the database is an argument; `nothing` for the info is the main thread, which has no record here and answers its alias `main`.
# The `PL_unify_integer(id, info->pl_tid)` branch ("during destruction") cannot be reached: `create_thread_handle` does not fail.
"Unify `id` with the identifier of the thread `info`: its alias, else its blob (pl-thread.c)."
function unify_thread_id(
    gd::PL_global_data{T}, ld::PL_local_data{T}, id::term_t,
    info::Union{Nothing, PL_thread_info{T}}
)::Bool where {T}
    info === nothing && return PL_unify_atom(ld, id, mk_sym(T, :main))
    th = create_thread_handle(gd, info)
    name = th.alias !== nothing ? th.alias : th.symbol
    return PL_unify_atom(ld, id, name::T)
end

# PORT: pl-thread.c aliasThread
# DIVERGES: the thread is its record `info` (upstream: the id `tid`, looked up in `GD->threads`) and the database is an argument; the
# message queues have no table (`queueTable` is NULL: no queue exists), so only a thread name can be taken. `PL_register_atom` does not
# exist (no atom GC). A taken name raises `permission_error(create, Type, Name)` with the message "Alias name already taken".
"Give the thread `info` the alias `name`; false (the error raised) when the name is taken (pl-thread.c)."
function aliasThread!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::PL_thread_info{T}, type::T, name::T
)::Bool where {T}
    if haskey(gd.thread.thread_table, sym_key(name))
        obj = PL_new_term_ref(ld)
        PL_put_atom(ld, obj, name)
        return PL_error(
            ld, "", 0, "Alias name already taken", ERR_PERMISSION, mk_sym(T, :create),
            type, obj
        )
    end
    th = create_thread_handle(gd, info)
    th.alias = name
    gd.thread.thread_table[sym_key(name)] = th.serial     # addNewHTable(threadTable, name, info->symbol)
    return true
end

# PORT: pl-thread.c unalias_thread
"Remove the alias of the handle `th` from the thread table (pl-thread.c)."
function unalias_thread!(gd::PL_global_data{T}, th::thread_handle{T})::Nothing where {T}
    name = th.alias
    if name !== nothing
        if pop!(gd.thread.thread_table, sym_key(name), 0) != 0    # deleteHTable(threadTable, th->alias)
            th.alias = nothing
        end
    end
    return nothing
end

# PORT: pl-thread.c get_interactor
# DIVERGES: returns the handle or `nothing` (upstream: a Bool and `*thp`); the database and the local data are arguments; a text atom
# is looked up by its `sym_key` in `gd.thread.thread_table`, which gives the handle's number (upstream: the symbol).
"The engine handle `t` names (a blob or an alias), else `nothing`, the error raised when `warn` (pl-thread.c)."
function get_interactor(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, warn::Bool
)::Union{Nothing, thread_handle{T}} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        symbol = a
        while true                                          # from_symbol:
            th = symbol_thread_handle(gd, symbol)
            if th !== nothing && (th.flags & TH_IS_INTERACTOR) != 0
                if th.info !== nothing ||
                   (th.flags & (TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)) != 0
                    return th
                end
                warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), t)
            elseif !is_blob(symbol)                         # isTextAtom(symbol)
                serial = get(gd.thread.thread_table, sym_key(symbol), 0)
                if serial != 0
                    symbol = gd.thread.handles[serial].symbol::T    # symbol = word2atom(w); goto from_symbol
                    continue
                end
                warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), t)
            else
                warn && PL_type_error(ld, "engine", t)
            end
            return nothing
        end
    else
        warn && PL_type_error(ld, "engine", t)
    end
    return nothing
end

# PORT: pl-thread.c is_engine
# (PRED_IMPL("is_engine", 1, is_engine, 0), pl-thread.c:4504-4510 at the pin)
"`is_engine(@Term)`: true when `Term` is a live engine, or one whose last answer is still to be taken (pl-thread.c)."
function pl_is_engine(ld::PL_local_data{T}, a1::term_t)::foreign_t where {T}
    return get_interactor(_query_gd(ld), ld, a1, false) !== nothing ? FTRUE : FFALSE
end

# PORT: pl-thread.c pl_thread_self
# (FRG("thread_self", 1, pl_thread_self, ISO), pl-ext.c:186; pl-thread.c:2662-2672 `unify_thread_id`,
# 2759-2763 `pl_thread_self` at the pin: `return unify_thread_id(self, LD->thread.info);`)
# DIVERGES: the main thread has no thread record and no handle here: `unify_thread_id` of it unifies its alias, `main` (swipl 10.1.19:
# `thread_self(X)` gives `X = main`). Inside an engine `ld.thread_info` is the engine's record and the answer is its alias or its
# blob handle (`engine_self/1` is `thread_self(E), is_engine(E)`). NOT PORTED: threads other than the main thread and the engines.
"`thread_self(-Thread)`: the identifier of the calling thread: `main`, or the engine's own handle inside an engine (pl-thread.c)."
function pl_thread_self(ld::PL_local_data{T}, self::term_t)::foreign_t where {T}
    return unify_thread_id(_query_gd(ld), ld, self, ld.thread_info) ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_exit as pl_thread_exit1_va
# (PRED_IMPL("thread_exit", 1, thread_exit, 0), pl-thread.c:3027-3046 at the pin; its PRED_DEF is under
# `#ifdef O_PLMT`, which the oracle's build has)
# DIVERGES: upstream's `handles_unwind(NULL, …)` is `handles_unwind(ld, 0, …)` (src/pl-wam.jl). The ball
# is built from term references, as `PL_unify_term(ex, PL_FUNCTOR, FUNCTOR_unwind1, PL_FUNCTOR,
# FUNCTOR_thread_exit1, PL_TERM, A1)` (see src/pl-error.jl). `PL_permission_error(op, type, culprit)` is
# its body, `PL_error(NULL, 0, NULL, ERR_PERMISSION, …)` (pl-error.c); the culprit is `unify_thread_id(tid, LD->thread.info)`,
# `main` or, inside an engine, the engine (TH1 engines). Upstream opens a query with
# `PL_Q_EXCEPT_THREAD_EXIT` in `start_thread` only (pl-thread.c:2219-2221), which is not ported: no query
# of the kernel's own has the flag, so the `unwind(thread_exit(Term))` arm is reached only from a query
# the host opens with it.
"""
`thread_exit(+Term)`: raise `unwind(thread_exit(Term))` where the running query handles it
(`PL_Q_EXCEPT_THREAD_EXIT`); else a permission error naming the calling thread (pl-thread.c).
"""
function pl_thread_exit1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    if handles_unwind(ld, 0, PL_Q_EXCEPT_THREAD_EXIT)
        ex = _message_term(ld, :unwind, _message_term(ld, :thread_exit, A1))
        return PL_raise_exception(ld, ex) ? FTRUE : FFALSE
    else
        tid = PL_new_term_ref(ld)
        rc =
            tid != 0 && unify_thread_id(_query_gd(ld), ld, tid, ld.thread_info) &&
            PL_error(
                ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :exit), mk_sym(T, :thread), tid
            )
        return rc ? FTRUE : FFALSE
    end
end

# PORT: pl-thread.c BeginPredDefs as PL_predicates_from_thread
# DIVERGES: the ported entry only (upstream's table is under `O_ENGINES` and `O_PLMT`, pl-thread.c).
"pl-thread.c's registration table (`BeginPredDefs(thread)`): `thread_exit/1`."
const PL_predicates_from_thread = (
    PL_extension("thread_exit", 1, pl_thread_exit1_va, PL_FA_VARARGS),
)

# PORT: pl-thread.c _PL_mutexes as new_PL_mutexes
# (pl-thread.c:302-337 at the pin: 30 `COUNT_MUTEX_INITIALIZER` entries, ids 0-29 of pl-thread.h:242-271)
# DIVERGES (TH1-B, representation only): upstream's table is one process-wide array; the kernel has one table per database,
# in `gd.mutexes`, because a database is a value and module-level mutable state is refused (tools/lint_globals.jl). A copy of the
# database gets its own unlocked table (`Base.deepcopy_internal` of `counting_mutex`, src/pl-incl.jl). The Windows-only L_DDE
# and L_CSTACK are left out.
"The lock table of a new database: one unlocked `counting_mutex` per L_* id, in upstream's order (pl-thread.c `_PL_mutexes[]`); entry `id + 1` is `L_*`."
function new_PL_mutexes()::Vector{counting_mutex}
    names = (
        "L_MISC", "L_ALLOC", "L_REHASH_ATOMS", "L_FLAG", "L_FUNCTOR", "L_RECORD",
        "L_THREAD", "L_MUTEX", "L_PREDICATE", "L_MODULE", "L_SRCFILE", "L_TABLE",
        "L_BREAK", "L_FILE", "L_SEETELL", "L_PLFLAG", "L_OP", "L_INIT", "L_TERM",
        "L_FOREIGN", "L_OS", "L_LOCALE", "L_SORTR", "L_UMUTEX", "L_INIT_ATOMS",
        "L_CGCGEN", "L_EVHOOK", "L_OSDIR", "L_ALERT", "L_GENERATION"
    )
    return counting_mutex[counting_mutex(n) for n in names]
end

# PORT: pl-thread.h countingMutexLock
# (pl-thread.h:288-302 at the pin, the O_CONTENTION_STATISTICS branch)
# DIVERGES (TH1-B): the mutex is a `ReentrantLock` where upstream's is a non-recursive pthread mutex, so a task that locks a
# mutex it holds would wait for itself; the kernel raises an error instead (`owner` is the holding task).
"Take `cm`: count a collision when it is held, wait for it, then count the lock (pl-thread.h)."
function countingMutexLock(cm::counting_mutex)::Nothing
    me = current_task()
    (@atomic cm.owner) === me &&
        error("countingMutexLock: $(cm.name) is locked by this task already")
    if !trylock(cm.mutex)
        cm.collisions += UInt32(1)
        lock(cm.mutex)
    end
    cm.count += UInt64(1)
    cm.lock_count += UInt32(1)
    @atomic cm.owner = me
    return nothing
end

# PORT: pl-thread.h countingMutexUnlock
# (pl-thread.h:304-309 at the pin)
"Release `cm`; it requires an open hold (`lock_count > 0`) (pl-thread.h)."
function countingMutexUnlock(cm::counting_mutex)::Nothing
    @assert cm.lock_count > 0 "countingMutexUnlock: $(cm.name) is not locked"
    cm.lock_count -= UInt32(1)
    @atomic cm.owner = nothing
    unlock(cm.mutex)
    return nothing
end

# PORT: pl-thread.h PL_LOCK
# (pl-thread.h:325 at the pin: `IF_MT(id, countingMutexLock(&_PL_mutexes[id]))`; `IF_MT` is
# `if ( id == L_THREAD || GD->thread.enabled ) g`, pl-thread.h:286)
# DIVERGES (TH1-B): a function of the database and the id (upstream: a macro over the global GD and `_PL_mutexes`).
"`PL_LOCK(id)`: take the L_* mutex `id` while threads are enabled; L_THREAD is always taken (pl-thread.h)."
function PL_LOCK(gd::PL_global_data, id::Int)::Nothing
    (id == L_THREAD || gd.thread_enabled) && countingMutexLock(gd.mutexes[id + 1])
    return nothing
end

# PORT: pl-thread.h PL_UNLOCK
# (pl-thread.h:326 at the pin)
"`PL_UNLOCK(id)`: release the L_* mutex `id` under the same condition as `PL_LOCK` (pl-thread.h)."
function PL_UNLOCK(gd::PL_global_data, id::Int)::Nothing
    (id == L_THREAD || gd.thread_enabled) && countingMutexUnlock(gd.mutexes[id + 1])
    return nothing
end

# PORT: pl-thread.h holdsLock
# (pl-thread.h:336-340 at the pin)
# The table is the database's (see `new_PL_mutexes`); as upstream, the answer is true when any owner holds it (`lock_count > 0`).
"Is the L_* mutex `id` held, by any owner? (pl-thread.h `holdsLock`, meant for assertions)"
function holdsLock(gd::PL_global_data, id::Int)::Bool
    return gd.mutexes[id + 1].lock_count > 0
end

# PORT: pl-thread.c enableThreads
# (pl-thread.c:606-634 at the pin)
# DIVERGES (TH1-B): takes the engine `ld` (upstream reads the global GD and calls `PL_error(NULL, ...)` on the calling thread's
# LD); the database is the running query's (`_query_gd`).
"""
    enableThreads(ld, enable) -> Bool

Enable or disable threads at run time (pl-thread.c): enabling always succeeds; disabling holds L_THREAD and succeeds
when one thread is alive (`threads_created - threads_finished == 1`), else raises `permission_error(modify, flag, threads)`.
"""
function enableThreads(ld::PL_local_data{T}, enable::Bool)::Bool where {T}
    gd = _query_gd(ld)
    if enable
        gd.thread_enabled = true                        # print system message?
    else
        PL_LOCK(gd, L_THREAD)
        if gd.statistics_threads_created - gd.statistics_threads_finished == 1  # I am alone :-(
            gd.thread_enabled = false
        else
            key = PL_new_term_ref(ld)
            PL_put_atom(ld, key, mk_sym(T, :threads))
            PL_UNLOCK(gd, L_THREAD)
            return PL_error(
                ld, "", 0, "Active threads", ERR_PERMISSION, mk_sym(T, :modify),
                mk_sym(T, :flag), key
            )
        end
        PL_UNLOCK(gd, L_THREAD)
    end
    return true
end
