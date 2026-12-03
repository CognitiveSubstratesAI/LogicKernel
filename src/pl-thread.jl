# UPSTREAM: swipl-devel src/pl-thread.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-thread.h @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-builtin.h @ 18168e629eab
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
# `holdsLock` and `enableThreads`. Since THR-LS1 `LOCKMODULE`/`UNLOCKMODULE` and the hot lock sites: the procedure table of a
# module (src/pl-proc.jl), the module table (src/pl-modul.jl), the atom and functor tables (src/pl-atom.jl, src/pl-funct.jl),
# the database generation (src/pl-inline.jl, src/pl-proc.jl, src/pl-transaction.jl).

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

# ---- THE CURRENT LOCAL DATA: `GLOBAL_LD`, `TLD_set_LD` AND `GET_LD` (THR-TL1, pl-thread.h / pl-builtin.h at 18168e62) ----
# Upstream keeps the engine a thread runs in a thread-local slot (`TLD_KEY PL_ldata`, pl-thread.h:423-426) that `PL_set_engine` and
# `TLD_set_LD` write and every `GET_LD` reads. Here the slot is the calling Julia task's (task-local storage under `PL_ldata`):
# `PL_next_solution` (src/pl-wam.jl) binds its `ld` there and puts the previous value back when it returns (upstream's
# `PL_set_engine` in and back out), so every Prolog run (a load through `query_answers`, a thread's goal through `callProlog`, an
# engine's resume) has its local data in the slot. A task that runs no query has `nothing` there (a thread with no engine: NULL).

"The task-local storage key of the current local data (pl-thread.h `TLD_KEY PL_ldata`)."
const PL_ldata = :LogicKernel_PL_ldata

# PORT: pl-thread.h GLOBAL_LD
# DIVERGES: a function of the calling Julia task (`TLD_get(PL_ldata)`): the task's storage is read without creating it, so a
# task that never bound a local data reads `nothing` without allocating.
"The local data the calling Julia task runs a query in, or `nothing` (pl-thread.h `GLOBAL_LD`)."
function GLOBAL_LD()::Union{Nothing, AbstractLocalData}
    s = current_task().storage
    s === nothing && return nothing
    ld = get(s::IdDict{Any, Any}, PL_ldata, nothing)
    return ld isa AbstractLocalData ? ld : nothing
end

# PORT: pl-thread.h TLD_set_LD
# DIVERGES: the slot is the calling Julia task's (see `GLOBAL_LD`); `nothing` clears it.
"Make `ld` the calling Julia task's current local data (pl-thread.h `TLD_set_LD`)."
function TLD_set_LD(ld::Union{Nothing, AbstractLocalData})::Nothing
    task_local_storage()[PL_ldata] = ld
    return nothing
end

# PORT: pl-builtin.h GET_LD
# DIVERGES: a function of the database `gd`: the current local data counts only when it is `gd`'s (a process may hold several
# databases, upstream one `GD`); otherwise, and outside any query, it is `nothing`.
"The local data of `gd` the calling Julia task runs a query in, or `nothing` (pl-builtin.h `GET_LD`)."
function GET_LD(gd::PL_global_data{T})::Union{Nothing, PL_local_data{T}} where {T}
    ld = GLOBAL_LD()
    ld isa PL_local_data{T} || return nothing
    ld.GD === gd || return nothing
    return ld
end

# ORIGINAL: `LD->reload.generation` for the functions that have the database only (`hasClausesDefinition`, `num_visible_clauses`,
# `getClauses`, `setDefaultSupervisor`): the current local data's, GEN_INVALID outside a query (no reload runs there).
"`LD->reload.generation` of `GET_LD(gd)`, or GEN_INVALID when the calling task runs no query of `gd`."
function _ld_reload_generation(gd::PL_global_data{T})::gen_t where {T}
    ld = GET_LD(gd)
    ld === nothing && return GEN_INVALID
    return ld.reload_generation
end

# ---- ENGINES: THE THREAD BLOB, THE HANDLE AND `get_interactor` (TH1 engines, pl-thread.c at 18168e62) ----
# An engine is a second local data over the same database (`_create_engine`, below): the kernel has ONE OS thread, so the engine is entered
# on the caller's Julia task and a query is tied to the explicit `ld` argument (upstream: `PL_set_engine`/`TLD_set_LD`, the interactor
# mutex and the engine's own pthread identity have no counterpart). DIVERGES (TH1): the per-thread state the kernel keeps in the database
# (`locale.current`, `stacks_params`, `signals_handlers`, `halt_thread`, `paths_CWDdir`, `ld_table`) is ONE process copy
# that the engine shares: an engine runs interleaved, never concurrently, so nothing observes the difference until a thread has a
# local data of its own (the existing owner-TH1 notes on those fields).

# PORT: pl-thread.c thread_blob
# DIVERGES: no `release`, `write`, `save` or `load` slots (`PL_blob_t` has none): there is no atom GC, so a handle lives as long as
# `gd.thread.handles` (`engine_destroy/1` frees the engine, never the handle) and a handle is written `<thread>(0x...)`, the term layer's
# blob form, for an engine too (upstream: `<engine>(N,0x...)` / `<thread>(N,0x...)`): no row prints one. The payload is the handle's
# number in `gd.thread.handles` (upstream: the pointer).
"The blob type of a thread or engine handle (pl-thread.c `thread_blob`): unique by payload, non-text, named `thread`."
const thread_blob = PL_blob_t(PL_BLOB_UNIQUE, "thread")

# PORT: pl-thread.c initMessageQueues as initThreads
# DIVERGES: only the registration of `thread_blob` (no message queue blob; the thread table of `GD->thread` is `thread_state`, made with the database).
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
# `info->symbol` is the blob atom. A new handle is numbered and pushed on `gd.thread.handles` under L_THREAD (THR-C1b: a Julia Vector
# cannot take a concurrent push; upstream mallocs the handle and takes no lock here). So no caller may hold L_THREAD when the handle is
# still to be made: `aliasThread!` makes it before it locks.
"The handle of the thread record `info`, made with its blob on first use (pl-thread.c)."
function create_thread_handle(
    gd::PL_global_data{T}, info::PL_thread_info{T}
)::thread_handle{T} where {T}
    symbol = info.symbol
    if symbol !== nothing
        return symbol_thread_handle(gd, symbol)::thread_handle{T}
    end
    PL_LOCK(gd, L_THREAD)
    th = thread_handle{T}(
        info, nothing, nothing, info.pl_tid, UInt32(0), length(gd.thread.handles) + 1,
        0, 0, nothing, nothing, false
    )
    push!(gd.thread.handles, th)
    th.symbol = _thread_handle_blob!(gd, th)
    info.symbol = th.symbol
    PL_UNLOCK(gd, L_THREAD)
    return th
end

# ORIGINAL: the blob a handle's symbol is, shared by `create_thread_handle` and `register_main_thread!` (upstream makes it inline).
"The thread blob of the handle `th` (its number is the payload), made on first use."
function _thread_handle_blob!(gd::PL_global_data{T}, th::thread_handle{T})::T where {T}
    bytes = _thread_bytes(th.serial)
    w, _ = lookupBlob(gd.atoms, bytes, length(bytes), thread_blob)    # lookupBlob((char*)&ref, sizeof(ref), &thread_blob, &new)
    return _blob_term!(gd.atoms, gd.atom_symbols, T, w)
end

# not a marked port: pl-init.c is not one of this file's UPSTREAM files. `PL_initialise`
# (aliasThread(PL_thread_self(), ATOM_thread, ATOM_main), pl-init.c:1606 at the pin).
# DIVERGES (TH1): the main thread has no record here (`info === nothing`, engine id 1, `ld.thread_info === nothing`), so its handle is made with no
# `info` and `alias` `main` and is entered in `thread_table` directly (`aliasThread!` takes a thread record). It is the FIRST handle of the
# database (`handles[1]`): called when a database is made (`setupProlog`); a database copied from the template gets a copy of that handle
# (`_copy_main_thread`, src/gd_template.jl). A handle that is no engine (no `TH_IS_INTERACTOR`, no record) is no interactor: `get_interactor`
# raises `type_error(engine, main)` for it, as upstream does. Idempotent.
"Register the main thread: its handle (id 1, alias `main`) is the first of `gd.thread.handles` and `main` is in the thread table."
function register_main_thread!(gd::PL_global_data{T})::Nothing where {T}
    isempty(gd.thread.handles) || return nothing
    th = thread_handle{T}(
        nothing, nothing, nothing, 1, UInt32(0), 1, 0, 0, nothing, nothing, false
    )
    push!(gd.thread.handles, th)
    th.symbol = _thread_handle_blob!(gd, th)
    th.alias = mk_sym(T, :main)
    gd.thread.thread_table[sym_key(th.alias::T)] = th.serial
    return nothing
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
# DIVERGES: the thread is its record `info` (upstream: the id `tid`, looked up in `GD->threads`) and the database is an argument; a
# name in the message queue table (`gd.message_queues`, upstream's `queueTable`, empty until the first queue is made) is taken as a thread name is. `PL_register_atom` does not
# exist (no atom GC). A taken name raises `permission_error(create, Type, Name)` with the message "Alias name already taken".
"Give the thread `info` the alias `name`; false (the error raised) when the name is taken (pl-thread.c)."
function aliasThread!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::PL_thread_info{T}, type::T, name::T
)::Bool where {T}
    th = create_thread_handle(gd, info)                 # (made before the lock: see create_thread_handle; both callers made it already)
    PL_LOCK(gd, L_THREAD)
    if haskey(gd.thread.thread_table, sym_key(name)) || haskey(gd.message_queues, sym_key(name))   # queueTable && lookupHTableWP(queueTable, name)
        PL_UNLOCK(gd, L_THREAD)
        obj = PL_new_term_ref(ld)
        PL_put_atom(ld, obj, name)
        return PL_error(
            ld, "", 0, "Alias name already taken", ERR_PERMISSION, mk_sym(T, :create),
            type, obj
        )
    end
    th.alias = name
    gd.thread.thread_table[sym_key(name)] = th.serial     # addNewHTable(threadTable, name, info->symbol)
    PL_UNLOCK(gd, L_THREAD)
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

# PORT: pl-thread.c is_engine as pl_is_engine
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

# PORT: pl-thread.h LOCKMODULE
# (pl-thread.h:332 at the pin: `countingMutexLock((module)->mutex)`, no `IF_MT` condition)
"`LOCKMODULE(m)`: take the module's own mutex (pl-thread.h)."
function LOCKMODULE(m::module_t)::Nothing
    countingMutexLock(m.mutex)
    return nothing
end

# PORT: pl-thread.h UNLOCKMODULE
# (pl-thread.h:333 at the pin)
"`UNLOCKMODULE(m)`: release the module's own mutex (pl-thread.h)."
function UNLOCKMODULE(m::module_t)::Nothing
    countingMutexUnlock(m.mutex)
    return nothing
end

# PORT: pl-thread.h holdsLock
# (pl-thread.h:336-340 at the pin)
# The table is the database's (see `new_PL_mutexes`); as upstream, the answer is true when any owner holds it (`lock_count > 0`).
"Is the L_* mutex `id` held, by any owner? (pl-thread.h `holdsLock`, meant for assertions)"
function holdsLock(gd::PL_global_data, id::Int)::Bool
    return gd.mutexes[id + 1].lock_count > 0
end

# PORT: pl-thread.h EXIT_REQ_PROCESS
# (pl-thread.h:75 at the pin) `ld.thread_exit_requested`: the process halts (exitPrologThreads; THR-C2).
"Exit request: the process halts (pl-thread.h `EXIT_REQ_PROCESS`)."
const EXIT_REQ_PROCESS = 1

# PORT: pl-thread.h EXIT_REQ_THREAD
# (pl-thread.h:76 at the pin) `ld.thread_exit_requested`: the thread is asked to end (THR-C2).
"Exit request: the thread ends (pl-thread.h `EXIT_REQ_THREAD`)."
const EXIT_REQ_THREAD = 2

# PORT: pl-thread.h ALERT_QUEUE_RD
# (pl-thread.h:212 at the pin) `ld.thread_alert_type`: the thread waits to read a queue (dispatch_cond_wait; THR-C2).
"Alert type: the thread waits on a queue's `cond_var` (pl-thread.h `ALERT_QUEUE_RD`)."
const ALERT_QUEUE_RD = 1

# PORT: pl-thread.h ALERT_QUEUE_WR
# (pl-thread.h:213 at the pin) `ld.thread_alert_type`: the thread waits to write a full queue (THR-C2).
"Alert type: the thread waits on a queue's `drain_var` (pl-thread.h `ALERT_QUEUE_WR`)."
const ALERT_QUEUE_WR = 2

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

# ---- ENGINES: CREATING, DESTROYING, POSTING AND FETCHING (TH1 engines, pl-thread.c at 18168e62) ----

# PORT: pl-thread.c copy_local_data
# DIVERGES: the fields the kernel's local data has (the rest of upstream's list has no counterpart: `encoding`, `arith.rat`,
# `gmp.max_integer_size`, the thread-local flag table (the flags are the database's, ONE copy: `prolog_flag`
# of `GD`), `fli.string_buffers`, the locale (`locale.current` is in the database), `tabling.node_pool`, the message queue, the
# predicate references and the coverage data are not per local data here). `copyStandardStreams` shares the standard streams: the
# creator's `IO_streams` entries are the engine's. `statistics.start_time` is the engine's own (`ld_statistics()` of `_bare_local_data`).
"Copy the creator `ldold`'s settings into the new engine `ldnew`, whose thread record is `info` (pl-thread.c)."
function copy_local_data!(
    ldnew::PL_local_data{T}, ldold::PL_local_data{T}, info::PL_thread_info{T}
)::Nothing where {T}
    ldnew.prompt_current = ldold.prompt_current                 # ldnew->prompt = ldold->prompt
    ldnew.prompt_first = ldold.prompt_first
    ldnew.prompt_first_used = ldold.prompt_first_used
    ldnew.prompt_next = ldold.prompt_next
    ldnew.IO_streams = copy(ldold.IO_streams)                   # copyStandardStreams(ldnew, ldold, attr->flags)
    ldnew.IO_initialised = ldold.IO_initialised
    ldnew.modules_source = ldold.modules_source                 # ldnew->modules = ldold->modules
    ldnew.modules_typein = ldold.modules_typein
    ldnew.debugstatus_skiplevel = ldold.debugstatus_skiplevel   # ldnew->_debugstatus = ldold->_debugstatus
    ldnew.debugstatus_tracing = ldold.debugstatus_tracing
    ldnew.debugstatus_debugging = ldold.debugstatus_debugging
    if ldold.debugstatus_skiplevel != SKIP_VERY_DEEP
        ldnew.debugstatus_debugging = false
        ldnew.debugstatus_tracing = false
        ldnew.debugstatus_skiplevel = SKIP_VERY_DEEP
    end
    ldnew.prolog_flag_mask = ldold.prolog_flag_mask
    ldnew.prolog_flag_occurs_check = ldold.prolog_flag_occurs_check
    ldnew.prolog_flag_incomparable_error = ldold.prolog_flag_incomparable_error
    ldnew.prolog_flag_access_level = ldold.prolog_flag_access_level
    ldnew.prolog_flag_unknown_option = ldold.prolog_flag_unknown_option
    ldnew.prolog_flag_write_attributes = ldold.prolog_flag_write_attributes
    ldnew.arith_f_flags = ldold.arith_f_flags
    ldnew.arith_rat_max_size = ldold.arith_rat_max_size             # ldnew->arith.rat = ldold->arith.rat
    ldnew.arith_rat_action_float = ldold.arith_rat_action_float
    ldnew.gmp_max_integer_size = ldold.gmp_max_integer_size
    ldnew.stacks_limit = info.stack_limit                       # (`attr->stack_limit`, in positions)
    rnew = ldnew.tabling.restraint                              # ldnew->tabling.restraint = ldold->tabling.restraint
    rold = ldold.tabling.restraint
    rnew.max_table_subgoal_size_action = rold.max_table_subgoal_size_action
    rnew.max_table_subgoal_size = rold.max_table_subgoal_size
    rnew.max_table_answer_size_action = rold.max_table_answer_size_action
    rnew.max_table_answer_size = rold.max_table_answer_size
    rnew.max_answers_for_subgoal_action = rold.max_answers_for_subgoal_action
    rnew.max_answers_for_subgoal = rold.max_answers_for_subgoal
    rnew.max_incomplete_subgoals_action = rold.max_incomplete_subgoals_action
    rnew.max_incomplete_subgoals = rold.max_incomplete_subgoals
    rnew.max_scc_subgoals_action = rold.max_scc_subgoals_action
    rnew.max_scc_subgoals = rold.max_scc_subgoals
    ldnew.table_flags_compile_threshold = ldold.table_flags_compile_threshold
    ldnew.table_flags_drop_intermediate = ldold.table_flags_drop_intermediate
    # (`reload.generation` is not copied, as upstream: the new local data keeps GEN_INVALID, THR-TL1)
    if !info.debug
        ldnew.debugstatus_tracing = false
        ldnew.debugstatus_debugging = false
        setPrologRunMode!(ldnew, RUN_MODE_NORMAL)
    end
    updateAlerted(ldnew)
    return nothing
end

# PORT: pl-thread.c PL_create_engine as _create_engine
# DIVERGES: the engine is a second local data over the database `gd` (`_bare_local_data`: no `initIO`; the creator's streams are copied by
# `copy_local_data!`); there is no pthread and no `PL_set_engine` (the local data is an argument everywhere). The thread
# initialisation goals run (`thread_init_goals!`, pl-thread.c:7003) and no event is raised (pl-thread.c:6927-7010 raises none). The thread ids
# count up from 2 and are never reused (upstream reuses a free slot). NOT PORTED: the creator's `inherit_from`.
# The test of `PL_thread_attach_engine` at pl-thread.c:6944-6951 (`!GD->thread.enabled || GD->halt.cleaning != CLN_NORMAL`: `-1`, so `NULL` here) is made first.
"A new engine, created from `ld`, whose stacks may grow to `stack_limit` positions (pl-thread.c `PL_create_engine`)."
function _create_engine(
    gd::PL_global_data{T}, ld::PL_local_data{T}, stack_limit::Int
)::Union{Nothing, PL_local_data{T}} where {T}
    (!gd.thread_enabled || gd.halt_cleaning != CLN_NORMAL) && return nothing   # PL_thread_attach_engine: `return -1` (pl-thread.c:6944-6951), PL_create_engine: NULL
    eld = _bare_local_data(gd)
    PL_LOCK(gd, L_THREAD)                           # alloc_thread: the slot is taken under L_THREAD (pl-thread.c:1004-1060)
    gd.thread.highest_id += 1
    info = PL_thread_info{T}(
        gd.thread.highest_id, 1, true, true, false, false, stack_limit, PL_THREAD_RUNNING,
        eld, nothing, :user, nothing, nothing, 0, 0, false, nothing
    )                                               # detached: `attrs = {0}` has no PL_THREAD_NOT_DETACHED (pl-thread.c:6967, 4101)
    push!(gd.thread.infos, info)                    # index = pl_tid
    PL_UNLOCK(gd, L_THREAD)
    eld.thread_info = info
    copy_local_data!(eld, ld, info)
    thread_init_goals!(gd, eld)
    return eld
end

# PORT: pl-thread.c PL_thread_attach_engine as thread_init_goals
# (the call of `PROCEDURE_dthread_init0`, pl-thread.c:7003)
# DIVERGES: the procedure is looked up in `system` at each call (`lookupProcedure`), where upstream keeps it in
# `GD->procedures.dthread_init0` (`LOOKUPPROC(dthread_init0)`, pl-ext.c:374): no database field, the same procedure. `PL_thread_attach_engine`
# has no function of its own here (there is no pthread to attach: `_create_engine` is the part of it an engine needs); the call is made in the
# engine's own local data `eld` (upstream: `LD` is the new engine at that point) after `copy_local_data!` and the thread record are in place.
"Run the thread initialisation goals (`'\$thread_init'/0`, boot/toplevel.pl) for the new engine `eld`; the result is ignored (pl-thread.c:7003)."
function thread_init_goals!(gd::PL_global_data{T}, eld::PL_local_data{T})::Nothing where {T}
    pred = lookupProcedure(mk_sym(T, Symbol("\$thread_init")), 0, MODULE_system(gd))
    PL_call_predicate(gd, eld, MODULE_system(gd), PL_Q_NORMAL, pred, 0)    # (void)PL_call_predicate(MODULE_system, PL_Q_NORMAL, ...)
    return nothing
end

# PORT: pl-thread.c PL_thread_at_exit
# DIVERGES: the database and the local data are arguments (`GET_LD`); `func` is a Julia callable called as `func(gd, ld, closure)` (upstream:
# `void (*function)(void *)` called with the closure, `LD` implicit), kept for the database's life (see `register_event_function`). The
# `global` flag is `is_global`. A global function is registered on the list of `thread_exit` (`GD->event.hook.onthreadexit`) and runs for
# every engine that is destroyed, a local one on the list of `this_thread_exit` (`LD->event.hook.onthreadexit`: the list of `ld`, the
# thread that registers), at the head of its list (`last` false, as upstream), before the Prolog listeners that are registered later.
"Run `func(gd, ld, closure)` when this thread (`is_global` false) or any thread (true) exits, while Prolog queries still work (pl-thread.c)."
function PL_thread_at_exit(
    gd::PL_global_data{T}, ld::PL_local_data{T}, func::F, closure::C, is_global::Bool
)::Bool where {T, F, C}
    loc = event_location{T}(is_global ? PLEV_THREAD_EXIT : PLEV_THIS_THREAD_EXIT, nothing)
    return register_event_function(
        gd, ld, loc, nothing, false, func, closure, 0, EV_CALLBACK_VOID
    )
end

# PORT: pl-thread.c freePrologThread
# (swipl-devel 18168e62, src/pl-thread.c:722-868; `after_fork` is false, `threads_ready` holds: no post-mortem call)
# DIVERGES: the engine's local data is dropped by the garbage collector (`freeStacks`, `freePrologLocalData`,
# `releaseReservedAtoms`, `maybe_free_local_data`; `freeThreadSignals` (THR-SIG1) and `cleanupLocalDefinitions` (THR-TL1) are called, at upstream's places); the thread's statistics are not kept (`info->statistics` and
# `GD->statistics.thread_cputime` have no field); the message queue is destroyed and its entry of `gd.thread_queues` deleted under
# L_THREAD, as upstream; `startCritical`/`endCritical` block signals (none here) and
# the test `ld->stacks.argument.base` (stacks initialised) is always true: `_bare_local_data` makes them; `info->in_exit_hooks` has no field
# (nothing reads it). What upstream writes to
# `Serror` is collected on the local data's `messages` (`_qlf_Sdprintf!`, `_qlf_pl_write!`: the term unquoted, no newline flag).
# `ld` is `LD` at the call (a thread calls it from `start_thread`, `PL_destroy_engine` sets the engine), so `this_thread_exit` is raised.
# `acquire_ldata(creator)` is a single read of the creator's local data (kept alive by Julia's collector). An acknowledged exit
# (`EXIT_REQ_PROCESS`, set by exitPrologThreads) has no `pthread_detach` (a Task needs none); `sem_post` is a `put!` on
# `gd.thread.sem_canceled`. THE ENGINE TAIL (DIVERGES): `_create_engine` does not count `threads_created` and `_destroy_engine!`
# drops the record itself, so for an engine `threads_finished++`, `free_thread_info` and `ld->thread.info = NULL` are left out (path:
# count engines in `_create_engine` and let this function free them; row: statistics after engine_destroy). THE MUTEX RELEASE: as at
# the pin, a mutex the thread holds stays locked by it (oracle 10.1.20: `locked(<thread>,1)`); 11.1.0 unlocks them here
# (af9e2e7e pl-thread.c:782-786 calling pl-mutex.c:493-520), for the af9e2e7e sync.
"Run the exit events of the thread or engine `ld` (`this_thread_exit`, `thread_exit`) and release its thread record (pl-thread.c `freePrologThread`)."
function freePrologThread!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::PL_thread_info{T}
)::Nothing where {T}
    PL_LOCK(gd, L_THREAD)                                   # the !after_fork branch
    if info.status == PL_THREAD_RUNNING
        info.status = PL_THREAD_EXITED                      # foreign pthread_exit()
    end
    acknowledge = ld.thread_exit_requested == EXIT_REQ_PROCESS
    PL_UNLOCK(gd, L_THREAD)
    rc1 = callEventHook(gd, ld, PLEV_THIS_THREAD_EXIT)      # `LD == ld`
    rc2 = callEventHook(gd, ld, PLEV_THREAD_EXIT, info)
    if (!rc1 || !rc2) && ld.exception_term != 0
        _qlf_Sdprintf!(ld, "Event hook \"thread_finished\" left an exception\n")
        _qlf_pl_write!(ld, ld.exception_term)               # PL_write_term(Serror, exception_term, 1200, PL_WRT_QUOTED|PL_WRT_NEWLINE)
        PL_clear_exception(ld)
    end
    cleanupLocalDefinitions(ld)                             # (THR-TL1) the thread's copies of thread-local predicates
    freeThreadSignals(ld)                                   # freeThreadSignals(ld)  (THR-SIG1)
    creator = ld.thread_creator                             # if ( ld->thread.creator && (ldcreator = acquire_ldata(ld->thread.creator)) )
    if creator !== nothing
        ldcreator = creator.thread_data
        if ldcreator isa PL_local_data{T} && ldcreator.thread_seq_id == ld.thread_creator_seq_id
            info.joined_by_creator = true
        end
    end

    PL_LOCK(gd, L_THREAD)
    if !info.is_engine                                      # THE ENGINE TAIL (DIVERGES), see above
        gd.statistics_threads_finished += 1                 # GD->statistics.threads_finished++
    end
    q = get(gd.thread_queues, info.pl_tid, nothing)
    q === nothing || destroy_thread_message_queue(q)        # destroy_thread_message_queue(&ld->thread.messages)
    delete!(gd.thread_queues, info.pl_tid)
    info.thread_data = nothing                              # avoid a loop
    info.has_tid = false                                    # needed?
    PL_UNLOCK(gd, L_THREAD)

    if !info.is_engine                                      # THE ENGINE TAIL (DIVERGES)
        (info.detached || acknowledge) && free_thread_info(gd, info)
        ld.thread_info = nothing                            # ld->thread.info = NULL
    end
    acknowledge && put!(gd.thread.sem_canceled, 1)          # sem_post(sem_canceled_ptr)
    return nothing
end

# PORT: pl-thread.c PL_thread_destroy_engine as _destroy_engine!
# DIVERGES: the engine is the handle's (`PL_destroy_engine(th->info->thread_data)` and `PL_thread_destroy_engine()` of the current
# engine are one function here: there is no current engine to compare with); `free_prolog_thread` is `freePrologThread!` (the
# exit events), then the thread record dropped from `gd.thread.infos` and from the handle.
"Leave the engine of the handle `th`: the last user ends it (pl-thread.c)."
function _destroy_engine!(gd::PL_global_data{T}, th::thread_handle{T})::Nothing where {T}
    info = th.info::PL_thread_info{T}
    info.open_count -= 1
    if info.open_count == 0
        freePrologThread!(gd, info.thread_data::PL_local_data{T}, info)
        gd.thread.infos[info.pl_tid] = nothing
        th.info = nothing
    end
    return nothing
end

# PORT: pl-thread.c destroy_interactor
# DIVERGES: no mutex (no OS thread: `unlock` has no counterpart); the query is closed in the engine's own local data, passed
# explicitly (`PL_set_engine`).
"Close the engine of the handle `th` and make its handle empty again (pl-thread.c)."
function destroy_interactor!(
    gd::PL_global_data{T}, th::thread_handle{T}, gc::Bool
)::Nothing where {T}
    if th.interactor_query != 0
        eld = (th.info::PL_thread_info{T}).thread_data::PL_local_data{T}
        PL_close_query(eld, th.interactor_query)
        th.interactor_query = 0
    end
    if th.info !== nothing
        _destroy_engine!(gd, th)
        gd.thread.engines_finished += 1
    end
    th.interactor_package = nothing                 # PL_erase(th->interactor.package)
    th.flags &= ~(TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)
    unalias_thread!(gd, th)
    return nothing
end

# PORT: pl-thread.c done_interactor
"The engine of the handle `th` computed its last result: free it, keep the handle valid for the final `engine_next/2` (pl-thread.c)."
function done_interactor!(gd::PL_global_data{T}, th::thread_handle{T})::Nothing where {T}
    th.flags |= TH_INTERACTOR_DONE
    _destroy_engine!(gd, th)
    gd.thread.engines_finished += 1
    return nothing
end

# PORT: pl-thread.c copy_debug_mode
"Give the engine `to` the debug and trace mode of the caller `from` (pl-thread.c)."
function copy_debug_mode(to::PL_local_data{T}, from::PL_local_data{T})::Nothing where {T}
    if to.debugstatus_debugging != from.debugstatus_debugging
        debugmode(to, from.debugstatus_debugging, nothing, UInt32(0))
    end
    if to.debugstatus_tracing != from.debugstatus_tracing
        tracemode(to, from.debugstatus_tracing, nothing)
    end
    return nothing
end

# PORT: pl-thread.c make_engine_options
const make_engine_options = (
    PL_option_t(:stack_limit, OPT_SIZE | OPT_INF),
    PL_option_t(:alias, OPT_ATOM),
    PL_option_t(:inherit_from, OPT_TERM)
)

# PORT: pl-thread.c engine_create as pl_engine_create
# (PRED_IMPL("$engine_create", 3, engine_create, 0), pl-thread.c:4097-4170 at the pin)
# DIVERGES: the option `stack_limit` is in bytes and the engine's limit in positions (words): `min(bytes ÷ 8, typemax(Int) >> 8)` (`stacks_limit`
# is multiplied by 8 where bytes are wanted, src/pl-gmp.jl); `inherit_from` is read and ignored, as upstream. The goal's record is made in
# the caller's local data and read in the engine's (`PL_record`/`PL_recorded` take the local data explicitly; a record holds its own
# values). The `assert(0)` (TBD: copy exception) of upstream is an error. NOT PORTED: `PL_unregister_atom(th->symbol)` (no atom GC).
"`\$engine_create(-Handle, +GoalAndTemplate, +Options)`: make an engine that runs `Goal`, answering `Template` (pl-thread.c)."
function pl_engine_create(
    ld::PL_local_data{T}, A1::term_t, A2::term_t, A3::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    vals = PL_scan_options(ld, A3, 0, "engine_option", make_engine_options)
    vals === nothing && return FFALSE
    stack = vals[1] === nothing ? 0 : vals[1]::Int
    alias = vals[2] === nothing ? nothing : vals[2]::T
    limit = stack != 0 ? min(stack ÷ 8, typemax(Int) >> 8) : ld.stacks_limit   # attrs.stack_limit

    eld = _create_engine(gd, ld, limit)
    eld === nothing &&
        return PL_error(ld, "", 0, "", ERR_RESOURCE, mk_sym(T, :memory)) ? FTRUE : FFALSE   # PL_no_memory() (the end of engine_create, pl-error.c:929)
    info = eld.thread_info::PL_thread_info{T}
    info.is_engine = true
    th = create_thread_handle(gd, info)
    th.flags |= TH_IS_INTERACTOR
    gd.thread.engines_created += 1

    if alias !== nothing
        if !aliasThread!(gd, ld, info, mk_sym(T, :engine), alias)
            destroy_interactor!(gd, th, false)
            return FFALSE
        end
    end

    if !unify_thread_id(gd, ld, A1, info)
        destroy_interactor!(gd, th, false)
        if PL_exception(ld, 0) == 0
            return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, A1) ? FTRUE : FFALSE
        end
        return FFALSE
    end

    pred = lookupProcedure(mk_sym(T, :call), 1, MODULE_system(gd))
    r = PL_record(ld, A2)
    t = PL_new_term_ref(eld)                        # WITH_LD(new)
    argv = PL_new_term_refs(eld, 2)
    th.interactor_argv = argv
    if t != 0 && argv != 0 && PL_recorded(eld, r, t) && _PL_get_arg(eld, 1, t, argv) &&
        _PL_get_arg(eld, 2, t, argv + 1)
        th.interactor_query = PL_open_query(
            gd, eld, nothing, PL_Q_CATCH_EXCEPTION | PL_Q_ALLOW_YIELD | PL_Q_EXT_STATUS,
            pred,
            argv + 1
        )
    else
        error(
            "\$engine_create/3: the goal could not be copied into the engine (upstream: assert(0), TBD: copy exception)"
        )
    end
    PL_erase(r)
    return FTRUE
end

# PORT: pl-thread.c engine_destroy as pl_engine_destroy
# (PRED_IMPL("engine_destroy", 1, engine_destroy, 0), pl-thread.c:4233-4247 at the pin)
# DIVERGES (TH1): an engine that is running (its query is inside `engine_next/2`, so it is the caller of the running engine or the
# engine itself) is not destroyed: `permission_error(destroy, engine, E)`, as for the engine itself; upstream waits for the engine's
# mutex, which the running call holds (a deadlock on one thread). `th->info == LD->thread.info` needs `th.info` to exist: the main
# thread has no record here.
"`engine_destroy(+Engine)`: destroy the engine (pl-thread.c)."
function pl_engine_destroy(ld::PL_local_data{T}, A1::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    th = get_interactor(gd, ld, A1, true)
    th === nothing && return FFALSE
    if (th.info !== nothing && th.info === ld.thread_info) || th.running
        return if PL_error(
            ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :destroy), mk_sym(T, :engine), A1
        )
            FTRUE
        else
            FFALSE
        end
    end
    destroy_interactor!(gd, th, false)
    return FTRUE
end

# PORT: pl-thread.c engine_post as pl_engine_post2
# (PRED_IMPL("engine_post", 2, engine_post, 0), pl-thread.c:4437-4461 at the pin)
# DIVERGES (TH1): posting to a running engine is `permission_error(post_to, engine, E)` (upstream waits for the mutex the running
# `engine_next/2` holds); a record made in the caller's local data is read in the engine's by `engine_fetch/1`.
"`engine_post(+Engine, +Term)`: make `Term` available to `engine_fetch/1` of the engine (pl-thread.c)."
function pl_engine_post2(ld::PL_local_data{T}, A1::term_t, A2::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    th = get_interactor(gd, ld, A1, true)
    th === nothing && return FFALSE
    if th.interactor_package === nothing && !th.running
        th.interactor_package = PL_record(ld, A2)
        return FTRUE
    end
    return if PL_error(
        ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :post_to), mk_sym(T, :engine), A1
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-thread.c engine_fetch as pl_engine_fetch
# (PRED_IMPL("engine_fetch", 1, engine_fetch, 0), pl-thread.c:4473-4502 at the pin)
"`engine_fetch(-Term)`: the term `engine_post/2,3` delivered to the running engine (pl-thread.c)."
function pl_engine_fetch(ld::PL_local_data{T}, A1::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    info = ld.thread_info
    if info !== nothing && info.is_engine
        th = symbol_thread_handle(gd, info.symbol)::thread_handle{T}
        package = th.interactor_package             # a local: JET narrows it, not the field read twice
        if package !== nothing
            tmp = PL_new_term_ref(ld)
            rc = tmp != 0 && PL_recorded(ld, package, tmp) && PL_unify(ld, A1, tmp)
            th.interactor_package = nothing         # PL_erase(th->interactor.package)
            return rc ? FTRUE : FFALSE
        end
    end

    exv = PL_new_term_refs(ld, 2)
    return if (
        exv != 0 && PL_unify_atom(ld, exv, mk_sym(T, :delivery)) &&
        unify_thread_id(gd, ld, exv + 1, info) &&
        PL_existence_error3(
            ld, mk_sym(T, :term), exv, exv + 1, "engine_fetch", 1, "Use engine_post/2,3"
        )
    )
        FTRUE
    else
        FFALSE
    end
end

# ---- ENGINES: engine_next/2, engine_post/3 AND THE ANSWER (TH1 engines, pl-thread.c at 18168e62) ----

# PORT: pl-thread.c YIELD_ENGINE_YIELD
# (#define YIELD_ENGINE_YIELD 256, pl-thread.c:4290: the code `engine_yield/1` makes `PL_next_solution` return)
const YIELD_ENGINE_YIELD = 256

# PORT: pl-thread.c thread_symbol
# DIVERGES: the database is an argument; the main thread has no record, so its symbol is its alias `main`.
"The symbol the posting thread of an engine call is known by: the engine's caller thread inside an engine, else its own (pl-thread.c)."
function thread_symbol(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Union{Nothing, T} where {T}
    info = ld.thread_info
    info === nothing && return mk_sym(T, :main)
    if info.is_engine
        th = symbol_thread_handle(gd, info.symbol)::thread_handle{T}
        return th.interactor_thread
    end
    return info.symbol
end

# PORT: pl-thread.c interactor_post_answer_nolock
# (pl-thread.c:4293-4389 at the pin; `activate_interactor` = the engine's record gets its thread id, `suspend_interactor` = it loses it)
# DIVERGES: the database and the caller's local data are arguments, the engine's local data is the one of its record (`WITH_LD`), the
# answer travels through `PL_record` (made in the engine's local data) and `PL_recorded` (read in the caller's): a record holds its own
# values, no `duplicate_term`. The engine is marked `running` while its query runs (see `interactor_post_answer`). The default case
# (an unknown yield code) raises in the caller's local data and the engine stays active (upstream raises in the engine's, unsuspended).
"Run the engine `th` to its next answer and unify it with `term`; `package` is the term to hand to it (pl-thread.c)."
function interactor_post_answer_nolock(
    gd::PL_global_data{T}, ld::PL_local_data{T}, th::thread_handle{T}, ref::term_t,
    package::Union{Nothing, term_t}, term::term_t
)::Bool where {T}
    if package !== nothing && th.interactor_package !== nothing
        return PL_error(
            ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :post_to), mk_sym(T, :engine), ref
        )
    end

    if th.interactor_query == 0
        if (th.flags & TH_INTERACTOR_NOMORE) != 0
            th.flags &= ~TH_INTERACTOR_NOMORE
            th.flags |= TH_INTERACTOR_DONE
            return false
        end
        return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), ref)
    end

    if package !== nothing
        th.interactor_package = PL_record(ld, package)
    end

    info = th.info::PL_thread_info{T}
    eld = info.thread_data::PL_local_data{T}
    info.has_tid = true                             # activate_interactor
    copy_debug_mode(eld, ld)
    q = th.interactor_query
    th.running = true
    rc = try
        PL_next_solution(gd, eld, q)
    finally
        th.running = false
    end

    r = nothing                                     # the answer, recorded in the engine's local data
    if rc == PL_S_TRUE
        r = PL_record(eld, th.interactor_argv)
    elseif rc == PL_S_LAST
        r = PL_record(eld, th.interactor_argv)
        PL_close_query(eld, q)
        th.interactor_query = 0
        done_interactor!(gd, th)
        th.flags |= TH_INTERACTOR_NOMORE
    elseif rc == PL_S_FALSE
        PL_close_query(eld, q)
        th.interactor_query = 0
        done_interactor!(gd, th)
        info.has_tid = false                        # suspend_interactor
        return false
    elseif rc == PL_S_EXCEPTION
        er = PL_record(eld, PL_exception(eld, q))
        PL_close_query(eld, q)
        th.interactor_query = 0
        done_interactor!(gd, th)
        info.has_tid = false                        # suspend_interactor
        ex = PL_new_term_ref(ld)
        ok = ex != 0 && PL_recorded(ld, er, ex) && PL_raise_exception(ld, ex)
        PL_erase(er)
        return ok
    elseif rc == YIELD_ENGINE_YIELD                 # engine_yield/1
        r = PL_record(eld, PL_yielded(eld, q))      # the query stays open: the next call resumes after the yield
    else
        info.has_tid = false
        ex = PL_new_term_ref(ld)
        return ex != 0 && PL_put_integer(ld, ex, rc) &&
               PL_domain_error(ld, "engine_yield_code", ex)
    end

    info.has_tid = false                            # suspend_interactor
    t = PL_new_term_ref(ld)
    ok = t != 0 && PL_recorded(ld, r::record{T}, t) && PL_unify(ld, term, t)
    PL_erase(r::record{T})
    return ok
end

# PORT: pl-thread.c interactor_post_answer
# (pl-thread.c:4402-4423 at the pin)
# DIVERGES (TH1): a call to an engine that is already running (an engine that calls `engine_next/2` on itself, or on the engine that is
# calling it) is `permission_error(resume, engine, Engine)`, made BEFORE the caller's symbol is set (the nested call would reset it);
# upstream waits for the engine's mutex, which the running call holds (the call would wait for itself). The mutex itself does not exist here.
"Post `package` (if any) to the engine `ref` names and unify its next answer with `term` (pl-thread.c)."
function interactor_post_answer(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ref::term_t,
    package::Union{Nothing, term_t}, term::term_t
)::Bool where {T}
    th = get_interactor(gd, ld, ref, true)
    th === nothing && return false
    if th.running                                   # DIVERGES (TH1): upstream blocks on the mutex
        return PL_error(
            ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :resume), mk_sym(T, :engine), ref
        )
    end
    th.interactor_thread = thread_symbol(gd, ld)
    rc = try
        interactor_post_answer_nolock(gd, ld, th, ref, package, term)
    finally
        th.interactor_thread = nothing
    end
    return rc
end

# PORT: pl-thread.c engine_next as pl_engine_next
# (PRED_IMPL("engine_next", 2, engine_next, 0), pl-thread.c:4428-4433 at the pin)
"`engine_next(+Engine, -Term)`: run the engine to its next answer (pl-thread.c)."
function pl_engine_next(ld::PL_local_data{T}, A1::term_t, A2::term_t)::foreign_t where {T}
    return interactor_post_answer(_query_gd(ld), ld, A1, nothing, A2) ? FTRUE : FFALSE
end

# PORT: pl-thread.c engine_post as pl_engine_post3
# (PRED_IMPL("engine_post", 3, engine_post, 0), pl-thread.c:4465-4470 at the pin)
"`engine_post(+Engine, +Term, -Next)`: `engine_post/2` and `engine_next/2` in one (pl-thread.c)."
function pl_engine_post3(
    ld::PL_local_data{T}, A1::term_t, A2::term_t, A3::term_t
)::foreign_t where {T}
    return interactor_post_answer(_query_gd(ld), ld, A1, A2, A3) ? FTRUE : FFALSE
end

# ---- THREAD PROPERTIES: thread_property/2 (TH1, pl-thread.c:3150-3512 and get_prop_def :8376 at 18168e62) ----
# `thread_property/2` runs over the thread records of the database: the engines (`gd.thread.infos`, by `pl_tid`) and the main thread, which
# has no record here (its slot 1 stays `nothing`) and is answered as a record `nothing`, as `unify_thread_id` does. DIVERGES (TH1): the
# enumeration state (`tprop_enum`: tid, the property cursor, the two enumeration flags) is ONE integer, the `PL_retry` context
# (`ForeignRedoInt`) where upstream allocates it (`allocForeignState`): a cut has nothing to free.

# PORT: pl-thread.c get_prop_def
# DIVERGES: returns `(rc, index)`, the index into the property names `names` (upstream: a pointer into the `tprop` list); `rc` as
# upstream: 1 the property is given, 0 a variable (enumerate), -1 an error raised. A property is its name with ONE argument.
"The property `t` names in `names` (1 and its index), 0 when `t` is a variable, -1 with the error raised (pl-thread.c)."
function get_prop_def(
    ld::PL_local_data{T}, t::term_t, expected::Symbol, names::NTuple{N, Symbol}
)::Tuple{Int, Int} where {T, N}
    f = PL_get_functor(ld, t)
    if f !== nothing
        key = sym_key(f[1])
        for i in 1:N
            if f[2] == 1 && key == sym_key(mk_sym(T, names[i]))
                return (1, i)
            end
        end
        PL_error(ld, ERR_DOMAIN, mk_sym(T, expected), t)
        return (-1, 0)
    end
    PL_is_variable(ld, t) && return (0, 0)
    PL_error(ld, ERR_TYPE, mk_sym(T, expected), t)
    return (-1, 0)
end

# PORT: pl-thread.c get_thread
# (pl-thread.c:2580-2628 at the pin)
# DIVERGES: returns the thread id `pl_tid` (0: false, the error raised when `warn`), as the record is read again from the id by the caller;
# the main thread (id 1, no record) is its handle (`register_main_thread!`: the text alias `main` is in `thread_table`, as upstream's
# `threadTable`) or the integer 1.
"The thread id of the thread `t` names (an integer, an alias or a handle), 0 when there is none (pl-thread.c)."
function get_thread(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, warn::Bool
)::Int where {T}
    i = -1
    a = PL_get_atom(ld, t)
    if a !== nothing
        symbol = a
        while true                                          # from_symbol:
            th = symbol_thread_handle(gd, symbol)
            if th !== nothing
                thinfo = th.info
                if thinfo !== nothing && thinfo.status >= PL_THREAD_RUNNING
                    i = th.engine_id
                    break
                end
                if thinfo === nothing && th.engine_id == 1    # the main thread's handle: no record (`_thread_slot_valid` accepts slot 1)
                    i = 1
                    break
                end
                warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)    # no_thread
                return 0
            elseif !is_blob(symbol)                         # isTextAtom(symbol)
                serial = get(gd.thread.thread_table, sym_key(symbol), 0)
                if serial != 0
                    symbol = gd.thread.handles[serial].symbol::T    # symbol = word2atom(w)
                    continue
                end
                warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)    # no_thread
                return 0
            else
                warn && PL_type_error(ld, "thread", t)
                return 0
            end
        end
    else
        n = PL_get_integer(ld, t)
        if n === nothing
            warn && PL_type_error(ld, "thread", t)
            return 0
        end
        i = n
    end

    if i < 1 || i > gd.thread.highest_id || !_thread_slot_valid(gd, i)
        warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)    # no_thread
        return 0
    end
    return i
end

# ORIGINAL: the test `THREAD_STATUS_INVALID(GD->thread.threads[i]->status)` of get_thread/advance_state, on the kernel's table: the main
# thread (slot 1) is always valid, a slot of an engine that was destroyed is `nothing` (upstream: its status is UNUSED).
"Whether the thread id `i` (1 <= i <= highest_id) is a running thread or engine."
function _thread_slot_valid(gd::PL_global_data{T}, i::Int)::Bool where {T}
    i == 1 && return true
    info = gd.thread.infos[i]
    return info !== nothing && info.status >= PL_THREAD_RUNNING
end

# PORT: pl-thread.c symbol_alias
"The alias of the thread handle the blob `symbol` names, or `nothing` (pl-thread.c)."
function symbol_alias(
    gd::PL_global_data{T}, symbol::Union{Nothing, T}
)::Union{Nothing, T} where {T}
    th = symbol_thread_handle(gd, symbol)
    th === nothing && return nothing
    return th.alias
end

# PORT: pl-thread.c PL_thread_self
# DIVERGES: the local data is an argument (`GET_LD`); the main thread has no record here (`ld.thread_info === nothing`) and is id 1.
# The `-1` of a thread with no Prolog thread cannot be reached (every local data of the kernel belongs to the main thread or an engine).
"The id of the calling thread: its record's `pl_tid`, 1 for the main thread (pl-thread.c `PL_thread_self`)."
function PL_thread_self(ld::PL_local_data{T})::Int where {T}
    info = ld.thread_info
    info === nothing && return 1
    return info.pl_tid
end

# PORT: pl-thread.c PL_unify_thread_id
# DIVERGES: the database and the local data are arguments; the main thread (id 1) has no record and is unified through
# `unify_thread_id` with `nothing`; the test of an unused or reserved slot is on the kernel's table (a destroyed engine's slot is `nothing`).
"Unify `t` with the identifier of the thread `i`: 1 or 0 as the unification, -1 when `i` is no thread (pl-thread.c)."
function PL_unify_thread_id(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, i::Int
)::Int where {T}
    if i < 1 || i > gd.thread.highest_id
        return -1
    end
    info = i == 1 ? nothing : gd.thread.infos[i]
    if i != 1 && (
        info === nothing || info.status == PL_THREAD_UNUSED ||
        info.status == PL_THREAD_RESERVED
    )
        return -1
    end
    return unify_thread_id(gd, ld, t, info) ? 1 : 0
end

# PORT: pl-thread.c PL_get_thread_id_ex
# DIVERGES: the id is the result (`nothing`: false, the error raised), not an out parameter.
"The id of the thread `t` names (an integer, an alias or a handle), `nothing` with the error raised when there is none (pl-thread.c)."
function PL_get_thread_id_ex(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Int} where {T}
    tid = get_thread(gd, ld, t, true)
    return tid == 0 ? nothing : tid
end

# PORT: pl-thread.c PL_get_thread_alias
# DIVERGES: the alias is the result (`nothing`: false); the database and the local data are arguments; the main thread has no record
# and no handle here, its alias is `main` (upstream registers it with `aliasThread` at start).
"The alias atom of the thread `tid` (0: the calling thread), or `nothing` when it has none (pl-thread.c)."
function PL_get_thread_alias(
    gd::PL_global_data{T}, ld::PL_local_data{T}, tid::Int
)::Union{Nothing, T} where {T}
    tid == 0 && (tid = PL_thread_self(ld))
    if tid < 1 || tid > gd.thread.highest_id
        return nothing
    end
    tid == 1 && return mk_sym(T, :main)
    info = gd.thread.infos[tid]
    info === nothing && return nothing
    return symbol_alias(gd, info.symbol)
end

# PORT: pl-thread.c unify_thread_status
# (pl-thread.c:2698-2765 at the pin; `unify_engine_status` :2690-2696)
# DIVERGES: the main thread is a record `nothing` and is running; the lock (`lock`) has no counterpart. `info.return_value` is the
# thread's recorded result; no engine ends with a status that reads it (a finished engine's slot is dropped), so the statuses `exited`,
# `exception` and `nomem` are reached only with a record whose status was set by hand (the white-box rows of the engines test).
"Unify `status` with the status `stat` of the thread `info`: `running`, `suspended` (an engine not entered), `exited(T)`, `true`, `false`, `exception(T)` (pl-thread.c)."
function unify_thread_status(
    gd::PL_global_data{T}, ld::PL_local_data{T}, status::term_t,
    info::Union{Nothing, PL_thread_info{T}}, stat::Int
)::Bool where {T}
    if stat == PL_THREAD_CREATED || stat == PL_THREAD_RUNNING
        if info !== nothing && info.is_engine && !info.has_tid
            return PL_unify_atom(ld, status, mk_sym(T, :suspended))    # unify_engine_status
        end
        return PL_unify_atom(ld, status, mk_sym(T, :running))
    elseif stat == PL_THREAD_EXITED || stat == PL_THREAD_EXCEPTION
        tmp = PL_new_term_ref(ld)
        rc = true
        rv = info === nothing ? nothing : info.return_value
        if rv !== nothing
            rc = PL_recorded(ld, rv, tmp)
        end
        rc || return raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        a1 = PL_new_term_ref(ld)                            # PL_unify_term(status, PL_FUNCTOR, f, PL_TERM, tmp)
        return PL_unify_functor(
                   ld, status, mk_sym(T, stat == PL_THREAD_EXITED ? :exited : :exception), 1
               ) && _PL_get_arg(ld, 1, status, a1) && PL_unify(ld, a1, tmp)
    elseif stat == PL_THREAD_SUCCEEDED
        return PL_unify_atom(ld, status, mk_sym(T, Symbol("true")))
    elseif stat == PL_THREAD_FAILED
        return PL_unify_atom(ld, status, mk_sym(T, Symbol("false")))
    elseif stat == PL_THREAD_NOMEM
        # exception(error(resource_error(memory), _))
        a1 = PL_new_term_ref(ld)
        a2 = PL_new_term_ref(ld)
        a3 = PL_new_term_ref(ld)
        return PL_unify_functor(ld, status, mk_sym(T, :exception), 1) &&
               _PL_get_arg(ld, 1, status, a1) &&
               PL_unify_functor(ld, a1, mk_sym(T, :error), 2) &&
               _PL_get_arg(ld, 1, a1, a2) &&
               PL_unify_functor(ld, a2, mk_sym(T, :resource_error), 1) &&
               _PL_get_arg(ld, 1, a2, a3) &&
               PL_unify_atom(ld, a3, mk_sym(T, :memory))
    end
    return false                                            # default: can happen in current_thread/2
end

# ORIGINAL: the names of upstream's `tprop_list` (pl-thread.c:3355-3367), in its order; the property functions below are called by index
# (`_tprop_call`) where upstream calls a function pointer.
const THREAD_PROPERTY_NAMES = (
    :id, :alias, :status, :detached, :debug, :debug_mode, :engine, :thread,
    :system_thread_id, :size, :class
)

# PORT: pl-thread.c thread_id_property
"`id(Id)`: the number of the thread (pl-thread.c)."
function thread_id_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    return PL_unify_integer(ld, prop, info === nothing ? 1 : info.pl_tid)
end

# PORT: pl-thread.c thread_alias_property
# DIVERGES: the alias of the main thread is `main` (it has no record here).
"`alias(Alias)`: the alias of the thread, when it has one (pl-thread.c)."
function thread_alias_property(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}},
    prop::term_t
)::Bool where {T}
    info === nothing && return PL_unify_atom(ld, prop, mk_sym(T, :main))
    alias = symbol_alias(gd, info.symbol)
    alias === nothing && return false
    return PL_unify_atom(ld, prop, alias)
end

# PORT: pl-thread.c thread_status_property
"`status(Status)`: the status of the thread (pl-thread.c)."
function thread_status_property(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}},
    prop::term_t
)::Bool where {T}
    stat = info === nothing ? PL_THREAD_RUNNING : info.status
    return unify_thread_status(gd, ld, prop, info, stat)
end

# PORT: pl-thread.c thread_detached_property
"`detached(Bool)`: whether the thread is detached; the main thread is not (pl-thread.c)."
function thread_detached_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, prop, info === nothing ? false : info.detached)
end

# PORT: pl-thread.c thread_debug_property
"`debug(Bool)`: whether the thread can be debugged (pl-thread.c)."
function thread_debug_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, prop, info === nothing ? true : info.debug)
end

# PORT: pl-thread.c thread_debug_mode_property
# DIVERGES: the local data of the main thread is not kept in the database: it is read when `ld` is the main thread's own, else the
# property fails (upstream: `info->thread_data`, which the main thread has).
"`debug_mode(Bool)`: whether the thread is in debug mode (pl-thread.c)."
function thread_debug_mode_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    dbgmode = nothing
    PL_LOCK(gd, L_THREAD)                               # (pl-thread.c:3259 at the pin)
    if info === nothing
        ld.thread_info === nothing && (dbgmode = ld.debugstatus_debugging)
    elseif info.thread_data !== nothing
        dbgmode = (info.thread_data::PL_local_data{T}).debugstatus_debugging
    end
    PL_UNLOCK(gd, L_THREAD)
    dbgmode === nothing && return false
    return PL_unify_bool_ex(ld, prop, dbgmode)
end

# PORT: pl-thread.c thread_engine_property
"`engine(Bool)`: whether the thread is an engine (pl-thread.c)."
function thread_engine_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, prop, info === nothing ? false : info.is_engine)
end

# PORT: pl-thread.c thread_thread_property
"`thread(Thread)`: the thread an engine is called from (pl-thread.c)."
function thread_thread_property(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}},
    prop::term_t
)::Bool where {T}
    (info === nothing || !info.is_engine) && return false
    th = symbol_thread_handle(gd, info.symbol)
    (th === nothing || th.interactor_thread === nothing) && return false
    caller = th.interactor_thread::T                    # a local: JET narrows it, not the field read twice
    alias = symbol_alias(gd, caller)
    return PL_unify_atom(ld, prop, alias === nothing ? caller : alias)
end

# PORT: pl-thread.c system_thread_id
# DIVERGES: the kernel runs on the OS threads Julia gives it and has no thread record of its own: the identifier is the calling
# thread's (`gettid`, as `PID_IDENTIFIES_THREAD` builds answer), on Linux; elsewhere -1, upstream's "cannot tell" (the property then fails).
"The operating system's id of the calling thread, -1 when the kernel cannot tell (pl-thread.c)."
function system_thread_id()::Int
    Sys.islinux() || return -1
    return Int(ccall(:gettid, Cint, ()))
end

# PORT: pl-thread.c thread_tid_property
# DIVERGES: an engine runs on the thread that entered it, so its id is that of the calling thread (upstream records it when the engine is
# entered: `set_system_thread_id`, activate_interactor); the main thread (no record) always has one, as upstream's `has_tid` of main.
# THE THREAD'S OWN ID (DIVERGES, THR-SIG1): `start_thread` sets `has_tid` (set_system_thread_id) but the record keeps no `pid`, so only
# the calling thread's own record (and an engine's) answers; another running thread's property fails, as before `has_tid` was set.
"`system_thread_id(Id)`: the operating system's id of the thread, while it is entered (pl-thread.c)."
function thread_tid_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    if info === nothing || (info.has_tid && (info.is_engine || info === ld.thread_info))
        tid = system_thread_id()
        tid != -1 && return PL_unify_integer(ld, prop, tid)
    end
    return false
end

# PORT: pl-thread.c sizeof_thread
# DIVERGES: the kernel's own count in bytes, not upstream's (the C structs `sizeof(*info)` and `sizeof(*ld)` have no Julia value: the
# sizes of the record's fields, 8 bytes a word); the global, local and trail stacks and their spares as the kernel measures them
# (`_size_stack`); the thread-local definitions as `sizeof_local_definitions` counts them. NOT counted, named: the argument stack (the
# kernel has none), the message queue (no queue exists) and the tabling node pool. The main thread has no record
# or kept local data: `ld` counts when it IS the main thread's, else 0 (upstream: `info->thread_data`, which main has).
"The bytes the thread `info` uses, 0 when it is not running (pl-thread.c)."
function sizeof_thread(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}
)::Int where {T}
    size = sizeof(PL_thread_info{T})
    tld = nothing
    if info === nothing
        ld.thread_info === nothing && (tld = ld)
    else
        info.status != PL_THREAD_RUNNING && return 0
        tld = info.thread_data
    end
    if tld !== nothing
        eld = tld::PL_local_data{T}
        size += sizeof(PL_local_data{T})
        size += _size_stack(eld, :global) + 8 * eld.global_spare
        size += _size_stack(eld, :local) + 8 * eld.local_spare
        size += _size_stack(eld, :trail) + 8 * eld.trail_spare
        size += sizeof_local_definitions(eld)               # size += sizeof_local_definitions(ld) (pl-thread.c:3170)
    end
    return size
end

# PORT: pl-thread.c thread_size_property
"`size(Bytes)`: the memory the thread uses, when it is running (pl-thread.c)."
function thread_size_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)                               # (pl-thread.c:3330 at the pin)
    size = sizeof_thread(ld, info)
    PL_UNLOCK(gd, L_THREAD)
    size != 0 && return PL_unify_int64(ld, prop, size)
    return false
end

# PORT: pl-thread.c thread_class_property
# DIVERGES: the main thread has no class (upstream: `info->class` is NULL).
"`class(Class)`: the class of the thread, when it has one (pl-thread.c)."
function thread_class_property(
    ld::PL_local_data{T}, info::Union{Nothing, PL_thread_info{T}}, prop::term_t
)::Bool where {T}
    info === nothing && return false
    return PL_unify_atom(ld, prop, mk_sym(T, info.class))
end

# ORIGINAL: the call `(*p->function)(info, arg)` of thread_property/2: the property function number `p` of `THREAD_PROPERTY_NAMES`.
"Call the property function number `p` on the thread `info` and the argument `arg`."
function _tprop_call(
    gd::PL_global_data{T}, ld::PL_local_data{T}, p::Int,
    info::Union{Nothing, PL_thread_info{T}}, arg::term_t
)::Bool where {T}
    p == 1 && return thread_id_property(ld, info, arg)
    p == 2 && return thread_alias_property(gd, ld, info, arg)
    p == 3 && return thread_status_property(gd, ld, info, arg)
    p == 4 && return thread_detached_property(ld, info, arg)
    p == 5 && return thread_debug_property(ld, info, arg)
    p == 6 && return thread_debug_mode_property(ld, info, arg)
    p == 7 && return thread_engine_property(ld, info, arg)
    p == 8 && return thread_thread_property(gd, ld, info, arg)
    p == 9 && return thread_tid_property(ld, info, arg)
    p == 10 && return thread_size_property(ld, info, arg)
    return thread_class_property(ld, info, arg)
end

# ORIGINAL: `tprop_enum` as one integer, the `PL_retry` context: tid (bits 0-23), the property number (24-39), `enum_threads` (bit 40) and
# `enum_properties` (bit 41).
_tprop_pack(tid::Int, p::Int, enum_threads::Bool, enum_properties::Bool)::Int =
    tid | (p << 24) | (Int(enum_threads) << 40) | (Int(enum_properties) << 41)

# PORT: pl-thread.c advance_state as tprop_advance_state
# DIVERGES: the state is the tuple `(tid, p, enum_threads, enum_properties)`, returned advanced with the success flag first; a slot
# whose engine was destroyed (`nothing`) is skipped as upstream skips the status UNUSED and RESERVED.
"Advance the enumeration of thread_property/2 to its next property or thread; false when there is none (pl-thread.c)."
function tprop_advance_state(
    gd::PL_global_data{T}, tid::Int, p::Int, enum_threads::Bool, enum_properties::Bool
)::Tuple{Bool, Int, Int} where {T}
    if enum_properties
        p += 1
        p <= length(THREAD_PROPERTY_NAMES) && return (true, tid, p)
        p = 1
    end
    if enum_threads
        while true
            tid += 1
            tid > gd.thread.highest_id && return (false, tid, p)
            _thread_slot_valid(gd, tid) && break
        end
        return (true, tid, p)
    end
    return (false, tid, p)
end

# PORT: pl-thread.c thread_property as pl_thread_property
# (PRED_IMPL("thread_property", 2, thread_property, PL_FA_NONDETERMINISTIC), pl-thread.c:3404-3512 at the pin; NDET|PL_FA_ISO, :8849)
# DIVERGES: see the section head (the state is the retry integer); the main thread is a record `nothing`.
"`thread_property(?Thread, ?Property)`: the properties of the threads and engines, on backtracking (pl-thread.c)."
function pl_thread_property(
    ld::PL_local_data{T}, thread::term_t, property::term_t, ctx::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(ctx)
    gd = _query_gd(ld)
    tid = 0
    p = 1
    enum_threads = false
    enum_properties = false

    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, thread)
            rc, idx = get_prop_def(ld, property, :thread_property, THREAD_PROPERTY_NAMES)
            rc == -1 && return FFALSE
            tid = 1
            enum_threads = true
            if rc == 1
                p = idx
            else
                enum_properties = true
            end
        else
            tid = get_thread(gd, ld, thread, true)
            tid == 0 && return FFALSE
            rc, idx = get_prop_def(ld, property, :thread_property, THREAD_PROPERTY_NAMES)
            rc == -1 && return FFALSE
            if rc == 1
                p = idx
            else
                enum_properties = true
            end
        end
    elseif ctl == FRG_REDO
        c = PL_foreign_context(ctx)
        tid = c & 0xffffff
        p = (c >> 24) & 0xffff
        enum_threads = ((c >> 40) & 1) != 0
        enum_properties = ((c >> 41) & 1) != 0
    else
        return FTRUE                                        # FRG_CUTTED: the state is an integer, nothing to free
    end

    arg = PL_new_term_ref(ld)
    enum_properties || _PL_get_arg(ld, 1, property, arg)

    while true
        info = tid == 1 ? nothing : gd.thread.infos[tid]
        if _thread_slot_valid(gd, tid) && _tprop_call(gd, ld, p, info, arg)
            if enum_properties
                a2 = PL_new_term_ref(ld)                    # PL_unify_term(property, PL_FUNCTOR, f, PL_TERM, arg)
                PL_unify_functor(ld, property, mk_sym(T, THREAD_PROPERTY_NAMES[p]), 1) &&
                _PL_get_arg(ld, 1, property, a2) && PL_unify(ld, a2, arg) ||
                    return FFALSE
            end
            if enum_threads
                unify_thread_id(gd, ld, thread, info) || return FFALSE
            end

            more, tid, p = tprop_advance_state(gd, tid, p, enum_threads, enum_properties)
            more && return PL_retry(_tprop_pack(tid, p, enum_threads, enum_properties))
            return FTRUE
        end

        more, tid, p = tprop_advance_state(gd, tid, p, enum_threads, enum_properties)
        more || return FFALSE
    end
end

# PORT: pl-thread.c gc_wait as pl_gc_wait
# (PRED_IMPL("$gc_wait", 1, gc_wait, 0), pl-thread.c:7299-7324 at the pin)
# DIVERGES (TH1): the predicate is the loop of the GC thread (boot/gc.pl `gc_loop`): it blocks on `GD->thread.gc.cond` until a request
# (`GD->thread.gc.requests`: the GCREQUEST_ bits) is posted by `signalGCThreadCond`, then unifies A1 with the action it asks for
# (`garbage_collect_atoms` or `garbage_collect_clauses`, or the stop request). The kernel has no GC thread, no request word and nothing that posts a request,
# so the call would block for ever: it is refused by name.
"`'\$gc_wait'(-Action)`: wait for the GC thread's next request (pl-thread.c); the kernel has no GC thread: a named refusal."
function pl_gc_wait(ld::PL_local_data{T}, A1::term_t)::foreign_t where {T}
    throw(
        NotPortedError{T}(
            mk_sym(T, Symbol("\$gc_wait")), "gc_wait/1: blocks for the GC thread (none)",
            "TH1"
        )
    )
end

# PORT: pl-thread.c gc_clear as pl_gc_clear
# (PRED_IMPL("$gc_clear", 1, gc_clear, 0), pl-thread.c:7327-7347 at the pin)
# DIVERGES (TH1): the C clears the request bit (`GD->thread.gc.requests &= ~mask`, under `GD->thread.gc.mutex`); the kernel has no GC
# thread and no request word, so there is no bit to clear: after the argument checks (an atom, `garbage_collect_atoms` or
# `garbage_collect_clauses`) the predicate succeeds.
"`'\$gc_clear'(+Action)`: clear the GC thread's pending request `Action` (pl-thread.c); no request exists here, so it only checks `Action`."
function pl_gc_clear(ld::PL_local_data{T}, A1::term_t)::foreign_t where {T}
    a = PL_get_atom_ex(ld, A1)
    a === nothing && return FFALSE
    act = _sym_of_text(sym_text(a))
    if act !== :garbage_collect_atoms && act !== :garbage_collect_clauses
        PL_domain_error(ld, "action", A1)
        return FFALSE
    end
    return FTRUE
end

# PORT: pl-thread.c gc_stop as pl_gc_stop
# (PRED_IMPL("$gc_stop", 0, gc_stop, 0), pl-thread.c:7359-7366 at the pin: `if ( (tid=gc_running()) ) return cancelGCThread(tid) != ...; return false;`)
# DIVERGES (TH1): `gc_running()` (pl-thread.c:7283-7292) is the id of a GC thread whose status is PL_THREAD_RUNNING; the kernel never starts
# one (`GCthread()`, :7227), so there is nothing to cancel: the predicate fails, as it does in swipl while no GC thread has been started.
"`'\$gc_stop'`: stop the GC thread if one runs (pl-thread.c); the kernel has none: fails."
function pl_gc_stop(ld::PL_local_data{T})::foreign_t where {T}
    return FFALSE
end

# ---- THREADS: thread_create/3, start_thread, join, detach, is_thread (THR-C1a, pl-thread.c at 18168e62) ----
# Not registered as built-ins yet: the Prolog flag `threads` stays false until THR-FLIP, and the entries of
# `PL_predicates_from_thread_create` (below) join `_PRED_TABLES` there. The rows (test/thread/test_thread_create.jl) call the
# functions directly. A Prolog thread runs on a Julia Task (`Threads.@spawn`), its local data is its own (`alloc_thread`).

# PORT: pl-thread.c alloc_thread
# DIVERGES (THR-C1a): no free list: the ids count up and are never reused, as `_create_engine`'s (upstream pops `GD->thread.free`,
# reuses the slot and lowers `highest_id` in `free_thread_info`; path: one allocator with the free stack under L_THREAD for threads
# and engines, then a row that joins a thread and checks the next id). `ATOMIC_INC(&GD->statistics.threads_created)` is made under
# L_THREAD (the counter is a plain field). The local data is `_bare_local_data` (upstream: a zeroed `PL_local_data_t`, the stacks
# made by `initialise_thread` in the child).
"A new thread record, status RESERVED, with a local data of its own (pl-thread.c `alloc_thread`)."
function alloc_thread(gd::PL_global_data{T})::PL_thread_info{T} where {T}
    ld = _bare_local_data(gd)
    PL_LOCK(gd, L_THREAD)
    gd.thread.highest_id += 1
    info = PL_thread_info{T}(
        gd.thread.highest_id, 0, false, true, false, false, 0, PL_THREAD_RESERVED,
        ld, nothing, :user, nothing, nothing, 0, 0, false, nothing
    )                                                   # info->status = PL_THREAD_RESERVED; info->debug = true
    push!(gd.thread.infos, info)                        # GD->thread.threads[i] = info (index = pl_tid)
    ld.thread_info = info                               # ld->thread.info = info
    gd.statistics_threads_created += 1
    ld.thread_seq_id = gd.statistics_threads_created    # ld->thread.seq_id = ATOMIC_INC(&GD->statistics.threads_created)
    PL_UNLOCK(gd, L_THREAD)
    return info
end

# PORT: pl-thread.c free_thread_info
# DIVERGES (THR-C1a): the slot becomes `nothing` (as `_destroy_engine!`; upstream: status UNUSED, pushed on the free list, and
# `highest_id` lowered: see `alloc_thread`). `free_prolog_thread` of a thread that never ran (an option error after `alloc_thread`)
# drops the local data without the exit events (path: read freePrologThread's guard, pl-thread.c:723-760, and call
# `freePrologThread!` there). No atom reference counts (no atom GC): `PL_unregister_atom` is left out.
"Release the thread record `info`: unalias its handle, drop its goal and result, free its slot (pl-thread.c `free_thread_info`)."
function free_thread_info(gd::PL_global_data{T}, info::PL_thread_info{T})::Nothing where {T}
    info.status = PL_THREAD_UNUSED
    info.thread_data = nothing                          # free_prolog_thread(info->thread_data)
    PL_LOCK(gd, L_THREAD)
    if info.symbol !== nothing
        th = symbol_thread_handle(gd, info.symbol)
        if th !== nothing
            th.info = nothing
            (th.alias !== nothing && !info.is_engine) && unalias_thread!(gd, th)
        end
    end
    info.return_value = nothing                         # (the records are dropped by the garbage collector: PL_erase)
    info.goal = nothing
    gd.thread.infos[info.pl_tid] = nothing
    PL_UNLOCK(gd, L_THREAD)
    return nothing
end

# PORT: pl-thread.c make_thread_options
const make_thread_options = (
    PL_option_t(:alias, OPT_ATOM),
    PL_option_t(:debug, OPT_BOOL),
    PL_option_t(:detached, OPT_BOOL),
    PL_option_t(:stack_limit, OPT_SIZE),
    PL_option_t(:c_stack, OPT_SIZE),
    PL_option_t(:at_exit, OPT_TERM),
    PL_option_t(:inherit_from, OPT_TERM),
    PL_option_t(:affinity, OPT_TERM),
    PL_option_t(:queue_max_size, OPT_SIZE),
    PL_option_t(:class, OPT_ATOM)
)

# PORT: pl-thread.c set_thread_completion
# DIVERGES: the exception is the term reference `ex` (0: none) in the thread's local data `ld`.
"Record how the thread `info` ended: SUCCEEDED, FAILED, EXCEPTION or EXITED with its result (pl-thread.c)."
function set_thread_completion(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::PL_thread_info{T}, rc::Bool, ex::term_t
)::Nothing where {T}
    PL_LOCK(gd, L_THREAD)
    if rc
        info.status = PL_THREAD_SUCCEEDED
    elseif ex != 0
        a = PL_new_term_ref(ld)
        b = PL_new_term_ref(ld)
        if info.detached
            info.return_value = nothing
            info.status = PL_THREAD_EXCEPTION
        elseif classify_exception(ld, ex) == EXCEPT_THREAD_EXIT &&
               _PL_get_arg(ld, 1, ex, a) &&             # get rid of unwind()
               _PL_get_arg(ld, 1, a, b)                 # get rid of thread_exit()
            info.return_value = PL_record(ld, b)
            info.status = PL_THREAD_EXITED
        else
            info.return_value = PL_record(ld, ex)
            info.status = PL_THREAD_EXCEPTION
        end
    else
        info.status = PL_THREAD_FAILED
    end
    PL_UNLOCK(gd, L_THREAD)
    return nothing
end

# PORT: pl-thread.c start_thread
# DIVERGES (THR-C1a): the body of a Julia Task, not a pthread: no `blockSignal(SIGINT)`, `CStackSize` or
# `set_system_thread_id` beyond its `has_tid = true` (THR-SIG1: thread_signal/2 wakes a waiting thread only when it is set), no
# `set_os_thread_name`; `initialise_thread` is `alloc_thread`'s `_bare_local_data` (the stacks exist). `update_debug_mode_from_class`
# is left out (no `GD->thread.debug_classes`). The cleanup handler (`pthread_cleanup_push(free_prolog_thread)`) is the `finally`:
# `freePrologThread!` (the exit events, the thread's queue, `threads_finished++`, `free_thread_info` of a detached or acknowledged
# thread; since THR-C2 all in freePrologThread!, as upstream). A Julia error escapes to the Task (thread_join
# rethrows it): a kernel fault is not turned into a Prolog status.
"Run the thread `info`: `\$thread_init`, the `thread_start` event, its goal; record the completion (pl-thread.c `start_thread`)."
function start_thread(gd::PL_global_data{T}, info::PL_thread_info{T})::Bool where {T}
    ld = info.thread_data::PL_local_data{T}
    info.has_tid = true                                 # set_system_thread_id(info): info->has_tid = true (THR-SIG1)
    try
        PL_LOCK(gd, L_THREAD)
        info.status = PL_THREAD_RUNNING
        PL_UNLOCK(gd, L_THREAD)

        fid = PL_open_foreign_frame(ld)
        goal = PL_new_term_ref(ld)
        PL_put_atom(ld, goal, mk_sym(T, Symbol("\$thread_init")))
        exr = Ref(0)
        rval = callProlog(gd, ld, MODULE_system(gd).index, goal, PL_Q_CATCH_EXCEPTION, exr)
        if rval
            rval = callEventHook(gd, ld, PLEV_THREAD_START, info)
        end
        if rval
            g = info.goal
            if g === nothing || !PL_recorded(ld, g, goal)
                rval = raiseStackOverflow(ld, GLOBAL_OVERFLOW)
                exr[] = ld.exception_term
            else
                rval = callProlog(
                    gd, ld, info.module_, goal, PL_Q_CATCH_EXCEPTION | PL_Q_EXCEPT_THREAD_EXIT, exr
                )
            end
        end
        ex = exr[]

        if !rval && info.detached
            fid2 = PL_open_foreign_frame(ld)
            if ex != 0
                doprint = true
                if ld.thread_exit_requested != 0
                    classify_exception(ld, ex) >= EXCEPT_ABORT && (doprint = false)
                end
                if doprint
                    msg = _message_term(
                        ld, :abnormal_thread_completion, goal, _message_term(ld, :exception, ex)
                    )
                    printMessage(ld, :warning, msg) || PL_clear_exception(ld)   # the thread is dead anyway
                end
            else
                f = PL_new_term_ref(ld)
                PL_put_atom(ld, f, mk_sym(T, :fail))
                msg = _message_term(ld, :abnormal_thread_completion, goal, f)
                printMessage(ld, :warning, msg) || PL_clear_exception(ld)
            end
            PL_close_foreign_frame(ld, fid2)
        end

        set_thread_completion(gd, ld, info, rval, ex)
        PL_close_foreign_frame(ld, fid)
    finally
        freePrologThread!(gd, ld, info)                 # pthread_cleanup_pop(1): free_prolog_thread
    end
    return true
end

# PORT: pl-thread.c pl_thread_create
# (FRG("thread_create", 3, pl_thread_create, META|ISO), pl-ext.c:183; pl-thread.c:2397-2562 at the pin)
# DIVERGES (THR-C1a): the thread is a Julia Task (`Threads.@spawn`; upstream: `pthread_create` under L_THREAD). Read and left out:
# `c_stack` (a Task's stack is Julia's), `affinity` (a Task cannot be pinned to a CPU), `queue_max_size` (the thread's queue is made on
# first use by src/pl-queue.jl: THR-C1 piece 3). `stack_limit` is in bytes and the limit in positions (words), as `$engine_create`.
# The goal's module is the context module of the calling frame (`PL_context()`); the goal is NOT qualified by the `0?+` meta
# specification (foreign built-ins get no S_MQUAL, src/pl-ext.jl). `inherit_from` the main thread from another thread uses the
# caller's local data (the main thread's is not kept in the database: `ld.thread_info === nothing` there); `PL_THREAD_CUR_STREAMS`
# has no flag: `copy_local_data!` always shares the creator's streams. The thread's local data is copied from `ldold` BEFORE the
# Task starts, so the child never reads the creator's local data.
"`thread_create(:Goal, -Id, +Options)`: run `Goal` in a new thread (pl-thread.c `pl_thread_create`)."
function pl_thread_create(
    ld::PL_local_data{T}, goal::term_t, id::term_t, options::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    ldold = ld
    PL_is_callable(ld, goal) ||
        return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :callable), goal) ? FTRUE : FFALSE
    if !gd.thread_enabled || gd.halt_cleaning != CLN_NORMAL
        return PL_error(
            ld, "", 0, "threading disabled", ERR_PERMISSION, mk_sym(T, :create),
            mk_sym(T, :thread), goal
        ) ? FTRUE : FFALSE
    end

    info = alloc_thread(gd)
    ldnew = info.thread_data::PL_local_data{T}
    vals = PL_scan_options(ld, options, 0, "thread_option", make_thread_options)
    if vals === nothing
        free_thread_info(gd, info)
        return FFALSE
    end
    alias = vals[1] === nothing ? nothing : vals[1]::T
    debug = vals[2] === nothing ? 2 : (vals[2]::Bool ? 1 : 0)
    info.detached = vals[3] === nothing ? false : vals[3]::Bool
    stack = vals[4] === nothing ? 0 : vals[4]::Int
    at_exit = vals[6] === nothing ? 0 : vals[6]::Int
    inherit_from = vals[7] === nothing ? 0 : vals[7]::Int
    class = vals[10] === nothing ? :user : Symbol(sym_text(vals[10]::T))

    if at_exit != 0 && !PL_is_callable(ld, at_exit)
        free_thread_info(gd, info)
        return PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :callable), at_exit) ? FTRUE : FFALSE
    end
    if inherit_from != 0
        tid = get_thread(gd, ld, inherit_from, true)
        if tid == 0
            free_thread_info(gd, info)
            return FFALSE
        end
        oinfo = tid == 1 ? nothing : gd.thread.infos[tid]
        if oinfo !== nothing && oinfo.thread_data !== nothing
            ldold = oinfo.thread_data::PL_local_data{T}     # ldold = oinfo->thread_data
        end
    end
    if debug < 2
        info.debug = debug == 1
    else
        oi = ldold.thread_info                          # ldold->thread.info->debug (the main thread: true, as alloc_thread sets it)
        info.debug = oi === nothing ? true : oi.debug
    end

    if !PL_is_variable(ld, id)
        idname = PL_get_atom(ld, id)
        if idname === nothing || alias === nothing || sym_key(idname) != sym_key(alias::T)
            free_thread_info(gd, info)
            return PL_error(ld, "thread_create", 3, "", ERR_UNINSTANTIATION, 2, id) ? FTRUE : FFALSE
        end
    end

    info.stack_limit = stack != 0 ? min(stack ÷ 8, typemax(Int) >> 8) : ldold.stacks_limit

    create_thread_handle(gd, info)
    if alias !== nothing
        if !aliasThread!(gd, ld, info, mk_sym(T, :thread), alias)
            free_thread_info(gd, info)
            return FFALSE
        end
    end
    if !unify_thread_id(gd, ld, id, info)
        free_thread_info(gd, info)
        PL_exception(ld, 0) == 0 &&
            return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, id) ? FTRUE : FFALSE
        return FFALSE
    end

    info.goal = PL_record(ld, goal)                     # info->goal = PL_record(goal)
    info.module_ = contextModule(gd, ld, ld.environment_frame)   # info->module = PL_context()
    copy_local_data!(ldnew, ldold, info)
    ldnew.thread_creator = ldold.thread_info            # ldnew->thread.creator = ldold->thread.info
    ldnew.thread_creator_seq_id = ldold.thread_seq_id
    if at_exit != 0                                     # register_event_hook(&ldnew->event.hook.onthreadexit, 0, false, at_exit, 0)
        r = PL_record(ld, at_exit)
        t = PL_new_term_ref(ldnew)
        PL_recorded(ldnew, r, t)
        register_event_hook(
            gd, ldnew, event_location{T}(PLEV_THIS_THREAD_EXIT, nothing), nothing, false, t, 0
        )
    end
    info.class = class

    PL_LOCK(gd, L_THREAD)
    info.status = PL_THREAD_CREATED
    info.task = Threads.@spawn start_thread(gd, info)   # pthread_create(&info->tid, &pattr, start_thread, info)
    PL_UNLOCK(gd, L_THREAD)
    info.open_count = 1
    return FTRUE
end

# PORT: pl-thread.c pthread_join_interruptible
# DIVERGES (THR-C1a): the thread is a Task: `timedwait` on `istaskdone` in 250 ms slices (upstream: `pthread_timedjoin_np`), the
# signals handled between slices; returns 0 (joined) or -1 for `EINTR` (a signal handler failed or raised).
"Wait for the Task `task` to end, handling signals every 250 ms; 0 when joined, -1 (EINTR) when interrupted (pl-thread.c)."
function pthread_join_interruptible(ld::PL_local_data{T}, task::Task)::Int where {T}
    while true
        if timedwait(() -> istaskdone(task), 0.25; pollint=0.01) === :timed_out
            PL_handle_signals(ld) < 0 && return -1          # EINTR
        else
            return 0
        end
    end
end

# PORT: pl-thread.c halt_grace_time
# (swipl-devel 18168e62, src/pl-thread.c:1142-1159) The database is an argument (`GET_LD`'s `GD`).
"The seconds a halt waits for the other threads to end: the flag `halt_grace_time`, else 1.0 (pl-thread.c `halt_grace_time`)."
function halt_grace_time(gd::PL_global_data{T}, ld::PL_local_data{T})::Float64 where {T}
    fid = PL_open_foreign_frame(ld)
    tmp = PL_new_term_ref(ld)
    t = nothing
    if PL_get_prolog_flag(gd, ld, mk_sym(T, :halt_grace_time), tmp)
        t = PL_get_float(ld, tmp)
    end
    PL_discard_foreign_frame(ld, fid)
    return t === nothing ? 1.0 : Float64(t)
end

# PORT: pl-thread.c exitPrologThreads
# (swipl-devel 18168e62, src/pl-thread.c:1161-1390; the Linux build's HAVE_SEM_TIMEDWAIT branch, 1297-1314) Ask every other running
# thread to end (`EXIT_REQ_PROCESS` and `SIG_PLHALT`), wait up to `halt_grace_time` for their acknowledgement (`sem_canceled`, posted by
# `freePrologThread!`) and report those still running (`threads_not_died`). THE SEMAPHORE (DIVERGES): `sem_init(0)` drains
# `gd.thread.sem_canceled`, `sem_timedwait` is a `timedwait` on `isready` up to the deadline and a `take!` (no EINTR: a Task gets no OS
# signal). No `info->cancel` (no foreign cancel hook: the field is left out), so a running thread is raised `SIG_PLHALT`. The join of a
# thread that has ended but not yet freed its record (`!COMPARE_AND_SWAP(&joining_by, 0, me) && pthread_join`, as upstream: only when
# another thread is joining it) waits on its Task, the CAS made under L_THREAD (as `pl_thread_join`); an engine has no Task and is not
# joined. The foreign frame is left open, as upstream (the process ends). `threads_ready = false` has no field (nothing reads it).
# What upstream writes to `Serror` is collected on the local data's `messages` (`_qlf_Sdprintf!`).
"Ask the other threads to end and wait `halt_grace_time` for them; false when some still run (pl-thread.c `exitPrologThreads`)."
function exitPrologThreads(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    rc = true
    me = PL_thread_self(ld)
    canceled = 0
    sem = gd.thread.sem_canceled

    while isready(sem)                                      # sem_init(sem_canceled_ptr, USYNC_THREAD, 0)
        take!(sem)
    end

    for i in 1:gd.thread.highest_id
        info = gd.thread.infos[i]
        if info !== nothing && info.thread_data !== nothing && i != me
            status = info.status
            if status == PL_THREAD_FAILED || status == PL_THREAD_EXITED || status == PL_THREAD_EXCEPTION
                PL_LOCK(gd, L_THREAD)
                swapped = info.joining_by == 0              # COMPARE_AND_SWAP_INT(&info->joining_by, 0, me)
                swapped && (info.joining_by = me)
                PL_UNLOCK(gd, L_THREAD)
                task = info.task
                if !swapped && task !== nothing             # pthread_join(info->tid, &r)
                    try
                        wait(task)
                    catch e
                        e isa TaskFailedException || rethrow()
                        _qlf_Sdprintf!(ld, "Failed to join thread $i: $(e.task.exception)\n")
                    end
                end
            elseif status == PL_THREAD_RUNNING
                if !info.is_engine
                    tld = info.thread_data
                    tld isa PL_local_data{T} && (tld.thread_exit_requested = EXIT_REQ_PROCESS)
                    if PL_thread_raise(gd, i, SIG_PLHALT)
                        canceled += 1
                    end
                end
            end
        end
    end

    if canceled > 0                                         # the HAVE_SEM_TIMEDWAIT branch
        deadline = WallTime() + halt_grace_time(gd, ld)     # get_current_timespec(&deadline); timespec_add_double(...)
        while canceled > 0
            remaining = deadline - WallTime()
            if isready(sem) || (remaining > 0.0 && timedwait(() -> isready(sem), remaining; pollint = 0.01) === :ok)
                take!(sem)                                  # sem_timedwait(sem_canceled_ptr, &deadline) == 0
                canceled -= 1
            else
                break                                       # ETIMEDOUT
            end
        end
    end

    if canceled != 0
        PL_open_foreign_frame(ld)                           # (left open, as upstream)
        head = PL_new_term_ref(ld)
        running = PL_new_term_ref(ld)
        tail = PL_copy_term_ref(ld, running)
        found = 0

        rc = true
        for i in 1:gd.thread.highest_id
            info = gd.thread.infos[i]
            if info !== nothing && info.thread_data !== nothing && i != me
                if info.status == PL_THREAD_RUNNING
                    found += 1
                    if !PL_unify_list(ld, tail, head, tail) || !unify_thread_id(gd, ld, head, info)
                        rc = false
                        break
                    end
                end
            end
        end

        if rc
            if found != 0
                rc = PL_unify_nil(ld, tail) &&
                    printMessage(ld, :informational, _message_term(ld, :threads_not_died, running))
            else
                canceled = 0
            end
        end

        if !rc
            _qlf_Sdprintf!(ld, "$canceled threads wouldn't die\n")
        end
        rc = canceled == 0
    else
        rc = true                                           # (sem_destroy: the Channel stays, drained by the next call)
    end

    return rc                                               # (threads_ready = false: no field)
end

# PORT: pl-thread.c alertThread
# (swipl-devel 18168e62, src/pl-thread.c:1832-1890; the O_PLMT branch, without STDC_CV_ALERT)
# THE BROADCAST AFTER L_ALERT (DIVERGES): Julia's `notify` needs the condition's lock, the queue's mutex. The waiter holds that mutex
# when it takes L_ALERT (the tail of `dispatch_cond_wait`), so taking it under L_ALERT would block forever by lock order: the condition
# is read under L_ALERT and broadcast after L_ALERT is released, holding the queue's mutex. A broadcast that reaches a waiter which has
# left (or a later waiter of the same queue) is a spurious wake: each rescans and waits again, as upstream's ALERT_LOCK_CV comment
# accepts for its own race. The tail has no `pthread_kill(SIG_ALERT)` (no OS signal reaches a Julia Task): -1, upstream's answer when
# no alert can be sent, which `PL_thread_raise` counts as success (`!= false`). `ld` is the record's local data (the caller checks it).
"Wake the thread of `info` from the queue wait it is in: 1 (`true`) when woken, -1 when it waits on nothing (pl-thread.c `alertThread`)."
function alertThread(gd::PL_global_data{T}, info::PL_thread_info{T})::Int where {T}
    ld = info.thread_data::PL_local_data{T}         # PL_local_data_t *ld = info->thread_data
    if ld.thread_alert_type != 0                    # if ( ld->thread.alert.type )
        done = false
        cond = nothing
        PL_LOCK(gd, L_ALERT)
        if ld.thread_alert_type == ALERT_QUEUE_RD   # case ALERT_QUEUE_RD: cv_broadcast(&ld->thread.alert.obj.queue->cond_var)
            cond = (ld.thread_alert_queue::message_queue{T}).cond_var
            done = true
        elseif ld.thread_alert_type == ALERT_QUEUE_WR   # case ALERT_QUEUE_WR: cv_broadcast(&...->drain_var)
            cond = (ld.thread_alert_queue::message_queue{T}).drain_var
            done = true
        end
        PL_UNLOCK(gd, L_ALERT)
        if cond !== nothing                         # the broadcast, after L_ALERT (see above)
            lock(cond)
            try
                notify(cond; all = true)
            finally
                unlock(cond)
            end
        end
        done && return 1                            # if ( done ) return true
    end
    return -1
end

# PORT: pl-thread.c PL_thread_raise
# (swipl-devel 18168e62, src/pl-thread.c:1907-1937)
# THE LOCAL DATA HOLD (DIVERGES): no `acquire_ldata`/`release_ldata` (upstream's (*) hack against the local data being freed meanwhile):
# the local data read once is kept alive by Julia's collector. No `ld->magic` (the kernel's local data has no magic word: the type test
# is the check). `raiseSignal` is `raiseGcSignal!` (src/pl-gc.jl: the pending bit and ALERT_SIGNAL, any signal). The main thread has
# no record here (`gd.thread.infos[1]` stays `nothing`): a signal to thread 1 answers false (left to THR-SIG1).
"Raise the signal `sig` in thread `tid` and wake it from a queue wait; false when `tid` names no live thread (pl-thread.c)."
function PL_thread_raise(gd::PL_global_data{T}, tid::Int, sig::Int)::Bool where {T}
    if tid >= 1 && tid <= gd.thread.highest_id
        info = gd.thread.infos[tid]                 # PL_thread_info_t *info = GD->thread.threads[tid]
        if info !== nothing && info.status != PL_THREAD_UNUSED && info.status != PL_THREAD_RESERVED
            ld = info.thread_data
            return ld isa PL_local_data{T} &&       # rc = ( ld && ld->magic == LD_MAGIC &&
                raiseGcSignal!(ld, sig) &&          #        raiseSignal(ld, sig) &&
                alertThread(gd, info) != 0          #        (alertThread(info) != false) )
        else
            return false
        end
    end
    return false
end

# ── THREAD SIGNALS (pl-thread.c:3619-4038 at the pin 18168e62, O_PLMT; THR-SIG1) ─────────────────────────────────────────────────
# The queue of `thread_signal/2` goals of a thread is `ld.thread_sig_head`/`thread_sig_tail` (`thread_sig`, src/pl-global.jl). Another
# thread appends under L_THREAD and raises `SIG_THREAD_SIGNAL`; the owner runs the goals at its next safe point (`handleSignals`,
# src/pl-setup.jl, dispatching to `executeThreadSignals`). THE MAIN THREAD (DIVERGES): the main thread has no record and its local data
# is kept nowhere (`gd.thread.infos[1]` is `nothing`), so a signal to it is delivered only when the caller IS the main thread (to the
# caller's local data); from another thread it is refused by name (NotPortedError), path: THR-FLIP (the main thread's record).

# PORT: pl-thread.c is_alive
# (swipl-devel 18168e62, src/pl-thread.c:3632-3641)
"Whether a thread of status `status` can still receive a signal: created or running (pl-thread.c `is_alive`)."
function is_alive(status::Int)::Bool
    if status == PL_THREAD_CREATED || status == PL_THREAD_RUNNING   # case PL_THREAD_CREATED: case PL_THREAD_RUNNING:
        return true
    else
        return false
    end
end

# ORIGINAL (THR-SIG1, THE MAIN THREAD above): the local data of the alive thread `tid` names, for `thread_signal/2`: the record's, or
# for the main thread (id 1, no record) the caller's own when the caller is the main thread. `nothing` when the thread is not alive
# (the caller raises the existence error); the refusal by name when another thread signals the main thread. Call under L_THREAD.
"The local data a signal to thread `tid` goes to, `nothing` when it is not alive (THR-SIG1; see THE MAIN THREAD)."
function _thread_signal_target(
    gd::PL_global_data{T}, ld::PL_local_data{T}, tid::Int
)::Union{Nothing, PL_local_data{T}} where {T}
    if tid == 1
        PL_thread_self(ld) == 1 && return ld
        PL_UNLOCK(gd, L_THREAD)
        throw(
            NotPortedError{T}(
                mk_sym(T, :thread_signal), "a signal to the main thread from another thread",
                "THR-FLIP (the main thread's record)"
            )
        )
    end
    info = gd.thread.infos[tid]
    info === nothing && return nothing
    is_alive(info.status) || return nothing
    return info.thread_data::PL_local_data{T}
end

# PORT: pl-thread.c thread_signal as pl_thread_signal
# (swipl-devel 18168e62, src/pl-thread.c:3643-3705; PRED_IMPL("thread_signal", 2, thread_signal, META|PL_FA_ISO))
# THE INTEGER SIGNAL: follows upstream as is (see the private register). An OS signal number has no bit in the kernel's one-word mask (`raiseGcSignal!` sets only
# `ALERT_SIGNAL` for it) and no handler runs: the OS signals are the signal owner's (`on_signal/4`, Q10/TH1) (DIVERGES). The record of
# the goal is made before L_THREAD and dropped when it is not queued (`PL_erase`: Julia's collector frees it). The main thread: see above.
"`thread_signal(+Thread, :Goal)`: make `Thread` run `Goal` at its next safe point (pl-thread.c)."
function pl_thread_signal(ld::PL_local_data{T}, A1::term_t, A2::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    thread = A1
    goal = A2

    ok, m = PL_strip_module(gd, ld, goal, 0, goal)       # if ( !PL_strip_module(goal, &m, goal) ) return false;
    ok || return FFALSE

    sig = PL_get_integer(ld, goal)
    if sig !== nothing                                  # if ( PL_get_integer(goal, &sig) )
        if sig >= 1 && sig < SIG_ATOM_GC
            PL_LOCK(gd, L_THREAD)
            tid = get_thread(gd, ld, thread, true)      # rc = get_thread(thread, &info, true);
            if tid != 0
                tld = _thread_signal_target(gd, ld, tid)
                if tld === nothing                      # if ( rc && !(rc=is_alive(info->status)) )
                    PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
                end
                if tid == 1
                    raiseGcSignal!(ld, sig)             # (the main thread, the caller: PL_thread_raise of its own local data)
                else
                    PL_thread_raise(gd, tid, sig)       # PL_thread_raise(info->pl_tid, sig);
                end
            end
            PL_UNLOCK(gd, L_THREAD)
            return FTRUE                                # return true;
        else
            return PL_domain_error(ld, "signal", goal) ? FTRUE : FFALSE
        end
    end

    sg = thread_sig{T}(nothing, m, PL_record(ld, goal), false)  # sg = allocHeapOrHalt(...); sg->goal = PL_record(goal)
    queued = false

    PL_LOCK(gd, L_THREAD)
    tid = get_thread(gd, ld, thread, true)              # rc = get_thread(thread, &info, true);
    rc = tid != 0
    tld = nothing
    if rc
        tld = _thread_signal_target(gd, ld, tid)
        if tld === nothing                              # if ( rc && !(rc=is_alive(info->status)) )
            rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
        end
    end

    if rc && tld !== nothing
        tail = tld.thread_sig_tail
        if tld.thread_sig_head === nothing || tail === nothing   # if ( !ld->thread.sig_head )
            tld.thread_sig_head = sg
            tld.thread_sig_tail = sg
        else
            tail.next = sg                              # ld->thread.sig_tail->next = sg;
            tld.thread_sig_tail = sg
        end
        queued = true                                   # sg = NULL;
        raiseGcSignal!(tld, SIG_THREAD_SIGNAL)          # raiseSignal(ld, SIG_THREAD_SIGNAL);
        if tid != 1
            info = gd.thread.infos[tid]::PL_thread_info{T}
            if info.has_tid && alertThread(gd, info) == 0   # if ( info->has_tid && !alertThread(info) )
                rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
            end
        end
    end

    if !queued                                          # if ( sg ) { PL_erase(sg->goal); freeHeap(sg, ...) }
        PL_erase(sg.goal::record{T})
    end
    PL_UNLOCK(gd, L_THREAD)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c updatePendingThreadSignals
# (swipl-devel 18168e62, src/pl-thread.c:3707-3717; called at the end of resumeAfterException, pl-wam.c:1984, src/pl-wam.jl)
"Raise `SIG_THREAD_SIGNAL` again when a queued signal is not blocked (pl-thread.c `updatePendingThreadSignals`)."
function updatePendingThreadSignals(ld::PL_local_data{T})::Nothing where {T}
    sg = ld.thread_sig_head
    while sg !== nothing                                # for(sg=LD->thread.sig_head; sg; sg=sg->next)
        if !sg.blocked
            raiseGcSignal!(ld, SIG_THREAD_SIGNAL)       # raiseSignal(LD, SIG_THREAD_SIGNAL);
            break
        end
        sg = sg.next
    end
    return nothing
end

# PORT: pl-thread.c siglist
# (swipl-devel 18168e62, src/pl-thread.c:3720-3727) The list `sig_pending/1` and `sig_remove/2` build: term references (0: not yet
# made) and the module of the list's context (0: none yet).
"The state of a list of signal goals being built (pl-thread.c `struct siglist`)."
mutable struct siglist
    list::Int                                           # term_t list
    tail::Int                                           # term_t tail
    head::Int                                           # term_t head
    goal::Int                                           # term_t goal
    m::Int                                              # Module m (an index; 0: NULL)
end

# PORT: pl-thread.c append_signal
# (swipl-devel 18168e62, src/pl-thread.c:3730-3755)
"Append the goal of `sg` to the list of `sl`, qualified when its module is not the list's (pl-thread.c `append_signal`)."
function append_signal(ld::PL_local_data{T}, sg::thread_sig{T}, sl::siglist)::Bool where {T}
    gd = _query_gd(ld)
    if sl.tail == 0
        sl.tail = PL_copy_term_ref(ld, sl.list)
        sl.tail == 0 && return false
        sl.head = PL_new_term_ref(ld)
        sl.head == 0 && return false
        sl.goal = PL_new_term_ref(ld)
        sl.goal == 0 && return false
        ok, m = PL_strip_module(gd, ld, sl.tail, sl.m, sl.tail)   # PL_strip_module(sl->tail, &sl->m, sl->tail)
        sl.m = m
        ok || return false
    end

    if sg.module_ == sl.m
        return PL_unify_list(ld, sl.tail, sl.head, sl.tail) &&
            PL_recorded(ld, sg.goal::record{T}, sl.goal) &&
            PL_unify(ld, sl.goal, sl.head)
    else
        return PL_put_atom(ld, sl.head, gd.modules[sg.module_].atom) &&    # PL_put_atom(sl->head, sg->module->name)
            PL_recorded(ld, sg.goal::record{T}, sl.goal) &&
            PL_cons_functor(ld, sl.goal, FUNCTOR_colon2, sl.head, sl.goal) &&
            PL_unify_list(ld, sl.tail, sl.head, sl.tail) &&
            PL_unify(ld, sl.goal, sl.head)
    end
end

# PORT: pl-thread.c close_signals
# (swipl-devel 18168e62, src/pl-thread.c:3758-3762)
"Close the list of `sl` with `[]` (pl-thread.c `close_signals`)."
function close_signals(ld::PL_local_data{T}, sl::siglist)::Bool where {T}
    return PL_unify_nil(ld, sl.tail != 0 ? sl.tail : sl.list)
end

# PORT: pl-thread.c sig_pending as pl_sig_pending
# (swipl-devel 18168e62, src/pl-thread.c:3764-3787; PRED_IMPL("sig_pending", 1, sig_pending, META))
"`sig_pending(-List)`: the goals of the signals queued for the calling thread and not yet run (pl-thread.c)."
function pl_sig_pending(ld::PL_local_data{T}, A1::term_t)::foreign_t where {T}
    if ld.thread_sig_head !== nothing
        sl = siglist(A1, 0, 0, 0, 0)                    # struct siglist sl = {0}; sl.list = A1;
        rc = true
        sg = ld.thread_sig_head
        while sg !== nothing
            if sg.goal !== nothing
                rc = append_signal(ld, sg, sl)
                rc || break
            end
            sg = sg.next
        end
        return rc && close_signals(ld, sl) ? FTRUE : FFALSE
    else
        return PL_unify_nil(ld, A1) ? FTRUE : FFALSE
    end
end

# PORT: pl-thread.c sig_remove as pl_sig_remove
# (swipl-devel 18168e62, src/pl-thread.c:3789-3831; PRED_IMPL("sig_remove", 2, sig_remove, META)) The term locations are `-(t + 1)`
# for a term reference (`valTermRef`, L1e e4).
"`sig_remove(:Pattern, -List)`: remove the queued signals whose goal unifies with `Pattern`; `List` holds them (pl-thread.c)."
function pl_sig_remove(ld::PL_local_data{T}, A1::term_t, A2::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    pattern = PL_new_term_ref(ld)
    ex = PL_new_term_ref(ld)
    tmp = 0
    rc = true
    sl = siglist(0, 0, 0, 0, 0)                         # struct siglist sl = {0};

    ok, m = PL_strip_module(gd, ld, A1, 0, pattern)     # if ( !PL_strip_module(A1, &m, pattern) ) return false;
    ok || return FFALSE
    sl.list = A2

    sg = ld.thread_sig_head
    while sg !== nothing
        rec = sg.goal
        if rec !== nothing && sg.module_ == m
            if tmp == 0
                tmp = PL_new_term_ref(ld)
                if tmp == 0
                    rc = false
                    break
                end
            end
            if PL_recorded(ld, rec, tmp) && can_unify_cells(ld, -(pattern + 1), -(tmp + 1), ex)
                rc = append_signal(ld, sg, sl)
                rc || break

                sg.goal = nothing
                PL_erase(rec)
            elseif PL_exception(ld, 0) != 0
                rc = false
                break
            elseif !PL_is_variable(ld, ex)
                rc = PL_raise_exception(ld, ex)
                break
            end
        end
        sg = sg.next
    end

    return rc && close_signals(ld, sl) ? FTRUE : FFALSE
end

# PORT: pl-thread.c unblock_signals
# (swipl-devel 18168e62, src/pl-thread.c:3836-3857; the DEBUG line left out)
"Mark every queued signal unblocked and raise `SIG_THREAD_SIGNAL` when one was blocked (pl-thread.c `unblock_signals`)."
function unblock_signals(ld::PL_local_data{T})::Nothing where {T}
    unblocked = 0
    sg = ld.thread_sig_head
    while sg !== nothing
        if sg.blocked
            sg.blocked = false
            unblocked += 1
        end
        sg = sg.next
    end
    unblocked != 0 && raiseGcSignal!(ld, SIG_THREAD_SIGNAL)  # if ( unblocked ) raiseSignal(LD, SIG_THREAD_SIGNAL);
    return nothing
end

# PORT: pl-thread.c signal_is_blocked
# (swipl-devel 18168e62, src/pl-thread.c:3860-3893; the DEBUG lines left out) THE PROCEDURE CACHE (DIVERGES): upstream keeps
# `$syspreds:signal_is_blocked/1` in `GD->procedures.signal_is_blocked1` (`_PL_predicate`); here it is looked up at each call
# (`lookupProcedure` in `lookupModule`, as src/pl-ext.jl's `procedures_tune_gc3`), no database field. The predicate is the booted
# boot/syspred.pl's (vendor/swipl-devel/boot/syspred.pl:1600-1603).
"Whether `sig_block/1` blocks the goal of `sg` (calls `\$syspreds:signal_is_blocked/1`); marks it blocked (pl-thread.c)."
function signal_is_blocked(gd::PL_global_data{T}, ld::PL_local_data{T}, sg::thread_sig{T})::Bool where {T}
    rc = false
    pred = lookupProcedure(                             # _PL_predicate("signal_is_blocked", 1, "$syspreds", ...)
        mk_sym(T, :signal_is_blocked), 1, lookupModule(gd, mk_sym(T, Symbol("\$syspreds")))
    )

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 1)
        m = PL_new_term_ref(ld)

        startCritical(ld)                               # do not handle signals
        rc = PL_put_atom(ld, m, gd.modules[sg.module_].atom) &&
            PL_recorded(ld, sg.goal::record{T}, av) &&
            PL_cons_functor(ld, av, FUNCTOR_colon2, m, av) &&
            PL_call_predicate(gd, ld, nothing, PL_Q_PASS_EXCEPTION | PL_Q_NODEBUG, pred, av)
        rc = endCritical(ld) && rc

        rc && (sg.blocked = true)
        PL_discard_foreign_frame(ld, fid)
    end
    return rc
end

# PORT: pl-thread.c sig_unblock as pl_sig_unblock
# (swipl-devel 18168e62, src/pl-thread.c:3895-3902; PRED_IMPL("$sig_unblock", 0, sig_unblock, 0))
"`\$sig_unblock`: unblock the queued signals (pl-thread.c; called by `sig_unblock/1`, boot/syspred.pl)."
function pl_sig_unblock(ld::PL_local_data{T})::foreign_t where {T}
    unblock_signals(ld)
    return FTRUE
end

# PORT: pl-thread.c cleanThreadSignals
# (swipl-devel 18168e62, src/pl-thread.c:3906-3928) An erased signal (goal `nothing`) is unlinked; Julia's collector frees it.
"Unlink the run or removed signals from the calling thread's queue, under L_THREAD (pl-thread.c `cleanThreadSignals`)."
function cleanThreadSignals(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    prev = nothing
    PL_LOCK(gd, L_THREAD)
    sg = ld.thread_sig_head
    while sg !== nothing
        next = sg.next
        if sg.goal === nothing
            if prev === nothing
                ld.thread_sig_head = sg.next            # if ( !(LD->thread.sig_head = sg->next) )
                sg.next === nothing && (ld.thread_sig_tail = nothing)   # LD->thread.sig_tail = NULL;
            else
                prev.next = sg.next                     # if ( !(prev->next = sg->next) )
                sg.next === nothing && (ld.thread_sig_tail = prev)      # LD->thread.sig_tail = prev;
            end
        else
            prev = sg
        end
        sg = next
    end
    PL_UNLOCK(gd, L_THREAD)
    return nothing
end

# PORT: pl-thread.c executeThreadSignals
# (swipl-devel 18168e62, src/pl-thread.c:3931-4018; the handler of `SIG_THREAD_SIGNAL`, pl-setup.c:937, called by `_dispatch_gc_signal`,
# src/pl-setup.jl; the DEBUG lines left out) It opens its own foreign frame first, as upstream: `callProlog` (src/pl-pro.jl) wants
# `lTop` at that frame's top. The main thread has no record: its local data is alive (THE MAIN THREAD above). A goal runs with the
# depth limit off and the signals blocked (`startCritical`); an exception it raises is raised again here and ends the loop.
"Run the calling thread's queued signal goals, up to the last one queued at entry (pl-thread.c `executeThreadSignals`)."
function executeThreadSignals(ld::PL_local_data{T}, sig::Int)::Nothing where {T}
    gd = _query_gd(ld)
    erased = 0

    info = ld.thread_info
    (info === nothing || is_alive(info.status)) || return nothing  # if ( !is_alive(LD->thread.info->status) ||
    sg = ld.thread_sig_head                                         #      !(sg=LD->thread.sig_head) ||
    sg === nothing && return nothing
    fid = PL_open_foreign_frame(ld)                                 #      !(fid=PL_open_foreign_frame()) ||
    fid == 0 && return nothing
    goal = PL_new_term_ref(ld)                                      #      !(goal=PL_new_term_ref()) ) return;
    goal == 0 && return nothing

    tail = ld.thread_sig_tail
    while sg !== nothing
        if sg.blocked ||
                sg.goal === nothing ||                              # erased
                signal_is_blocked(gd, ld, sg)
            sg === tail && break
            sg = sg.next
            continue
        end

        gm = sg.module_
        rec = sg.goal::record{T}
        sg.goal = nothing
        erased += 1
        rval = PL_recorded(ld, rec, goal)
        PL_erase(rec)

        rval || break                                   # No signal or no space to handle

        olimit = ld.depth_info_limit                    # size_t olimit = LD->depth_info.limit;
        ld.depth_info_limit = DEPTH_NO_LIMIT
        startCritical(ld)
        exr = Ref(0)
        rval = callProlog(gd, ld, gm, goal, PL_Q_CATCH_EXCEPTION, exr)
        rval = endCritical(ld) && rval
        ld.depth_info_limit = olimit
        ex = exr[]

        if !rval && ex != 0
            PL_raise_exception(ld, ex)
            break
        end

        sg === tail && break                            # do not process newly added signals
        sg = sg.next
    end

    PL_close_foreign_frame(ld, fid)
    erased != 0 && cleanThreadSignals(gd, ld)
    return nothing
end

# PORT: pl-thread.c freeThreadSignals
# (swipl-devel 18168e62, src/pl-thread.c:4020-4033; called by freePrologThread, pl-thread.c:806) THE FREEING (DIVERGES): `freeHeap` is
# dropping the queue (head and tail `nothing`): Julia's collector frees the nodes; `PL_erase` frees nothing (src/pl-fli.jl).
"Erase the queued signals of the local data `ld`, which is being freed (pl-thread.c `freeThreadSignals`)."
function freeThreadSignals(ld::PL_local_data{T})::Nothing where {T}
    sg = ld.thread_sig_head
    while sg !== nothing
        next = sg.next
        sg.goal === nothing || PL_erase(sg.goal::record{T})
        sg = next
    end
    ld.thread_sig_head = nothing
    ld.thread_sig_tail = nothing
    return nothing
end

# PORT: pl-thread.c thread_join as pl_thread_join
# (PRED_IMPL("thread_join", 2, thread_join, 0), pl-thread.c:2913-2986 at the pin)
# DIVERGES (THR-C1a): the CAS on `joining_by` and on `status` are made under L_THREAD (the fields are plain). The main thread has no
# record (`nothing`) and no Task: a join of it from another thread is the permission error (upstream waits for the main thread's end,
# that is the process's). `info->statistics` has no field: `joined_by_creator` adds nothing to `child_cputime`/`child_inferences`
# (path: THR-SIG1's thread statistics). A Task that ended by a Julia error rethrows it here (`wait`).
"`thread_join(+Id, -Status)`: wait for the thread `Id` and unify its status (pl-thread.c)."
function pl_thread_join(ld::PL_local_data{T}, A1::term_t, A2::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    tid = get_thread(gd, ld, A1, true)
    if tid == 0
        PL_UNLOCK(gd, L_THREAD)
        return FFALSE
    end
    info = tid == 1 ? nothing : gd.thread.infos[tid]
    self = PL_thread_self(ld)
    if info === nothing || info === ld.thread_info || info.detached || info.joining_by != 0
        PL_UNLOCK(gd, L_THREAD)
        msg = info !== nothing && info.joining_by != 0 ? "Already being joined" :
              info !== nothing && info.detached ? "Cannot join detached thread" :
              tid == self ? "Cannot join self" : ""
        return PL_error(
            ld, "thread_join", 2, msg, ERR_PERMISSION, mk_sym(T, :join), mk_sym(T, :thread), A1
        ) ? FTRUE : FFALSE
    end
    info.joining_by = self                              # COMPARE_AND_SWAP_INT(&info->joining_by, 0, PL_thread_self())
    PL_UNLOCK(gd, L_THREAD)

    task = info.task::Task
    rc = pthread_join_interruptible(ld, task)
    if rc != 0
        info.joining_by = 0
        return FFALSE                                   # case EINTR
    end
    wait(task)                                          # (a Julia error of the thread is rethrown)

    PL_LOCK(gd, L_THREAD)
    status = info.status
    ok = !THREAD_STATUS_INVALID(status)
    ok && (info.status = PL_THREAD_JOINED)              # COMPARE_AND_SWAP_INT(&info->status, status, PL_THREAD_JOINED)
    PL_UNLOCK(gd, L_THREAD)
    if ok
        rval = unify_thread_status(gd, ld, A2, info, status)
        info.joining_by = 0
        free_thread_info(gd, info)
    else
        info.joining_by = 0
        rval = PL_error(ld, "", 0, "already joined", ERR_EXISTENCE, mk_sym(T, :thread), A1)
    end
    return rval ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_detach as pl_thread_detach
# (PRED_IMPL("thread_detach", 1, thread_detach, PL_FA_ISO), pl-thread.c:2989-3025 at the pin)
# DIVERGES (THR-C1a): a Task needs no `pthread_detach`; the call always succeeds (upstream's ESRCH branch, a thread whose pthread is
# gone, cannot happen: a finished Task is still an object), so `release` stays empty. The main thread (no record) is not detached.
"`thread_detach(+Id)`: the thread's record is released when it ends; it can no longer be joined (pl-thread.c)."
function pl_thread_detach(ld::PL_local_data{T}, A1::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    tid = get_thread(gd, ld, A1, true)
    if tid == 0
        PL_UNLOCK(gd, L_THREAD)
        return FFALSE
    end
    info = tid == 1 ? nothing : gd.thread.infos[tid]
    if info !== nothing && !info.detached
        if info.joining_by != 0
            PL_UNLOCK(gd, L_THREAD)
            return PL_error(
                ld, "", 0, "Thread is being joined", ERR_PERMISSION, mk_sym(T, :detach),
                mk_sym(T, :thread), A1
            ) ? FTRUE : FFALSE
        end
        info.detached = true
    end
    PL_UNLOCK(gd, L_THREAD)
    return FTRUE
end

# PORT: pl-thread.c is_thread as pl_is_thread
"`is_thread(@Term)`: `Term` names a thread or engine that exists (pl-thread.c)."
function pl_is_thread(ld::PL_local_data{T}, A1::term_t)::foreign_t where {T}
    return get_thread(_query_gd(ld), ld, A1, false) != 0 ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_setconcurrency as pl_thread_setconcurrency
# DIVERGES (THR-C1a): the `#else` branch of `HAVE_PTHREAD_SETCONCURRENCY` (unify 0): Julia has no concurrency level to read or set
# (glibc's `pthread_getconcurrency` answers 0 until set; the set value is a hint glibc ignores).
"`thread_setconcurrency(-Old, +New)`: unify `Old` with 0 (pl-thread.c)."
function pl_thread_setconcurrency(ld::PL_local_data{T}, A1::term_t, A2::term_t)::foreign_t where {T}
    return PL_unify_integer(ld, A1, 0) ? FTRUE : FFALSE
end

# ---- THREAD-LOCAL PREDICATES (THR-TL1a, pl-thread.c:7983-8260 at 18168e629eab) ----
# The per-thread definitions of a `thread_local` predicate: `localiseDefinition` makes the calling thread's copy at its first use
# (`localDefinition`, src/pl-wam.jl), `registerLocalDefinition` lists the predicate in the thread's `thread_local_definitions`, and
# `cleanupLocalDefinitions` drops every copy at thread exit (`freePrologThread!`). The chain (`DefinitionChain`, a cell per predicate,
# the newest first) is a vector here, the newest LAST, as `autoload_nesting`: `cleanupLocalDefinitions` walks it from the end, the
# chain's order. The call path: src/pl-wam.jl `localDefinition`.

# PORT: pl-thread.c registerLocalDefinition
# DIVERGES: the local data `ld` is an argument (`DECL_LD`); the cell is a vector entry (see above).
"List the thread-local `def` among the predicates the thread of `ld` localised (pl-thread.c)."
function registerLocalDefinition(ld::PL_local_data{T}, def::Definition{T})::Nothing where {T}
    push!(ld.thread_local_definitions, def)                 # cell->next = LD->thread.local_definitions; LD->... = cell
    return nothing
end

# PORT: pl-thread.c unregisterLocalDefinition
"Empty the cell of `def` in the thread-local list of `ld`, the first one from the chain's head (pl-thread.c)."
function unregisterLocalDefinition(def::Definition{T}, ld::PL_local_data{T})::Nothing where {T}
    v = ld.thread_local_definitions
    for i in length(v):-1:1                                 # for(cell = ld->thread.local_definitions; cell; cell = cell->next)
        if v[i] === def
            v[i] = nothing                                  # cell->definition = NULL
            return nothing
        end
    end
    return nothing
end

# PORT: pl-thread.c new_ldef_vector
# DIVERGES: INIT_DYN_ARRAY's blocks 0-2 (`preallocated[7]`) are three vectors of 1, 2 and 4 slots (see `local_definitions`).
"A new, empty per-thread definition table (pl-thread.c)."
function new_ldef_vector(::Type{T})::local_definitions{Definition{T}} where {T}
    blocks = Vector{Union{Nothing, Vector{Union{Nothing, Definition{T}}}}}(nothing, MAX_BLOCKS)
    for b in 0:2                                            # INIT_DYN_ARRAY(f)
        blocks[b + 1] = Vector{Union{Nothing, Definition{T}}}(nothing, 1 << b)
    end
    return local_definitions{Definition{T}}(blocks, ReentrantLock())
end

# PORT: pl-thread.c destroyLocalDefinitions
# DIVERGES: the database `gd` is an argument (GET_LD's thread table); a thread's local data is its record's `thread_data` (the main
# thread, id 1, has no record: `ld` is its local data), read under `L_THREAD` where upstream's `acquire_ldata` pins it.
"Drop every thread's definition of the thread-local `def`, and its table: called when `def` is destroyed (pl-thread.c)."
function destroyLocalDefinitions(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Nothing where {T}
    ldefs = def.impl_local::local_definitions{Definition{T}}
    for b in 0:(MAX_BLOCKS - 1)
        d0 = ldefs.blocks[b + 1]
        d0 === nothing && continue
        bs = 1 << b
        for tid in bs:(2 * bs - 1)
            d0[tid - bs + 1] === nothing && continue
            if tid == PL_thread_self(ld)                    # ld = acquire_ldata(info), the calling thread's own
                tld = ld
            else
                info = tid <= length(gd.thread.infos) ? gd.thread.infos[tid] : nothing
                tld = info === nothing ? nothing : info.thread_data
            end
            tld isa PL_local_data{T} && unregisterLocalDefinition(def, tld)   # (the main thread has no record: its cell stays
                                                                                # unless it is the caller; path: a main-thread record)
            destroyLocalDefinition(def, tid)
        end
    end
    free_ldef_vector(ldefs)
    def.impl_local = nothing                                # def->impl.local.local = NULL
    return nothing
end

# PORT: pl-thread.c free_ldef_vector
# DIVERGES: the blocks are Julia's memory: emptied, not freed (blocks 0-2 are `preallocated` upstream and never freed).
"Release the blocks of the per-thread definition table `ldefs` (pl-thread.c)."
function free_ldef_vector(ldefs::local_definitions{D})::Nothing where {D}
    for i in 3:(MAX_BLOCKS - 1)                             # for(i=3; i<MAX_BLOCKS; i++)
        ldefs.blocks[i + 1] = nothing                       # freeHeap(d0+bs, bs*sizeof(Definition))
    end
    return nothing
end

# PORT: pl-thread.c localiseDefinition
# DIVERGES: the database `gd` and the local data `ld` are arguments (`DECL_LD`). `*local = *def` is a new `Definition` with every
# field of `def` (the clause list a copy with no clauses and no indexes, its `args` a copy of each `arg_info`, as the memcpy; the
# supervisor's side table a copy). `GD->statistics.predicates` and the module's `code_size` are not counted: the kernel keeps
# neither for a definition (src/pl-incl.jl `module_t`: `code_size` is not kept up to date).
"The calling thread's own definition of the thread-local `def`: a copy with no clauses, not thread-local, `P_LOCALISED` (pl-thread.c)."
function localiseDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Definition{T} where {T}
    cl = def.impl_clauses
    args = cl.args === nothing ? nothing :
        arg_info[arg_info(a.speedup, a.list, a.ln_buckets, a.assessed, a.meta) for a in cl.args]
    clauses = ClauseList{T}(
        args, nothing, cl.last_clause, nothing,             # first_clause = NULL, clause_indexes = NULL
        cl.number_of_clauses, cl.erased_clauses, cl.number_of_rules, cl.unindexed,
        cl.fixed_indexes, cl.pindex_verified, cl.jiti_tried, cl.primary_index
    )
    local_ = Definition{T}(                                 # *local = *def
        def.functor_name, def.arity, clauses, def.flags, def.name, def.codes,
        copy(def.codes_crefs), def.code_data, def.impl_foreign_function, def.module_, def.shared,
        def.events, def.tabling, def.impl_local
    )
    local_.flags &= ~(P_THREAD_LOCAL | P_DIRTYREG)          # remains P_DYNAMIC
    local_.flags |= P_LOCALISED
    setDefaultSupervisor(gd, local_)
    registerLocalDefinition(ld, def)
    return local_
end

# PORT: pl-thread.c cleanupLocalDefinitions
# DIVERGES: the cells are the vector's entries, walked from the end (the chain's order), and the vector is emptied (`freeHeap(ch)`).
"Drop the definitions the thread of `ld` made of thread-local predicates: at thread exit (pl-thread.c)."
function cleanupLocalDefinitions(ld::PL_local_data{T})::Nothing where {T}
    v = ld.thread_local_definitions
    id = PL_thread_self(ld)                                 # ld->thread.info->pl_tid
    for i in length(v):-1:1
        def = v[i]
        if def !== nothing
            @assert (def.flags & P_THREAD_LOCAL) != 0
            destroyLocalDefinition(def, id)
        end
    end
    empty!(v)
    return nothing
end

# PORT: pl-thread.c sizeof_local_definitions
"The bytes of the definitions the thread of `ld` made of thread-local predicates, as `sizeof_predicate` counts them (pl-thread.c)."
function sizeof_local_definitions(ld::PL_local_data{T})::Int where {T}
    size = 0
    tid = PL_thread_self(ld)
    v = ld.thread_local_definitions
    for i in length(v):-1:1
        def = v[i]
        def === nothing && continue                         # (upstream reads the cell's definition unguarded; an emptied cell
        @assert (def.flags & P_THREAD_LOCAL) != 0           #  only follows a destroyed predicate, see destroyLocalDefinitions)
        local_ = getProcDefinitionForThread(def, tid)
        local_ === nothing || (size += sizeof_predicate(local_))
    end
    return size
end

# PORT: pl-thread.c thread_local_clause_count as pl_thread_local_clause_count
# DIVERGES: the local data is an argument; `get_thread` answers the thread id (0: none), see there.
"`'\$thread_local_clause_count'(:Head, +Thread, -Count)`: the clauses of the thread-local `Head` in `Thread`; fails when it names no thread-local predicate or no thread, and answers 0 for a thread that never used it (pl-thread.c)."
function pl_thread_local_clause_count(
    ld::PL_local_data{T}, A1::term_t, A2::term_t, A3::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    number_of_clauses = 0
    proc = get_procedure(gd, ld, A1, GP_RESOLVE)
    proc === nothing && return FFALSE
    def = proc.definition
    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE
    tid = get_thread(gd, ld, A2, false)
    tid == 0 && return FFALSE
    PL_LOCK(gd, L_THREAD)
    def = getProcDefinitionForThread(proc.definition, tid)
    if def !== nothing
        number_of_clauses = Int(def.impl_clauses.number_of_clauses)
    end
    PL_UNLOCK(gd, L_THREAD)
    return PL_unify_integer(ld, A3, number_of_clauses) ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_local_predicate_size as pl_thread_local_predicate_size
# DIVERGES: the local data is an argument; `get_thread` answers the thread id (0: none); the size is `sizeof_predicate`'s count (see there).
"`'\$thread_local_predicate_size'(:Head, +Thread, -Bytes)`: the size of the copy of the thread-local `Head` in `Thread`; fails as `'\$thread_local_clause_count'/3` and when the thread never used it (pl-thread.c)."
function pl_thread_local_predicate_size(
    ld::PL_local_data{T}, A1::term_t, A2::term_t, A3::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    size = 0
    proc = get_procedure(gd, ld, A1, GP_RESOLVE)
    proc === nothing && return FFALSE
    def = proc.definition
    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE
    tid = get_thread(gd, ld, A2, false)
    tid == 0 && return FFALSE
    PL_LOCK(gd, L_THREAD)
    def = getProcDefinitionForThread(proc.definition, tid)
    found = def !== nothing
    found && (size = sizeof_predicate(def))
    PL_UNLOCK(gd, L_THREAD)
    return found && PL_unify_int64(ld, A3, size) ? FTRUE : FFALSE
end

# PORT: pl-thread.c BeginPredDefs as PL_predicates_from_thread_create
# DIVERGES (THR-C1a): the O_PLMT entries ported here, in a table of their own that `_PRED_TABLES` does NOT list until THR-FLIP (the
# flag `threads` stays false; `thread_create/3` is pl-ext.c's FRG entry, META|ISO, upstream).
const PL_predicates_from_thread_create = (
    PL_extension("thread_create", 3, pl_thread_create, PL_FA_TRANSPARENT | PL_FA_ISO),
    PL_extension("thread_detach", 1, pl_thread_detach, PL_FA_ISO),
    PL_extension("thread_join", 2, pl_thread_join, 0x00),
    PL_extension("is_thread", 1, pl_is_thread, 0x00),
    PL_extension("thread_setconcurrency", 2, pl_thread_setconcurrency, 0x00),
    PL_extension("thread_signal", 2, pl_thread_signal, PL_FA_TRANSPARENT | PL_FA_ISO),
    PL_extension("sig_pending", 1, pl_sig_pending, PL_FA_TRANSPARENT),
    PL_extension("sig_remove", 2, pl_sig_remove, PL_FA_TRANSPARENT),
    PL_extension("\$sig_unblock", 0, pl_sig_unblock, 0x00),
    PL_extension("\$thread_local_clause_count", 3, pl_thread_local_clause_count, 0x00),     # THR-TL1 (pl-thread.c:8857)
    PL_extension("\$thread_local_predicate_size", 3, pl_thread_local_predicate_size, 0x00)  # THR-TL1 (pl-thread.c:8858)
)
