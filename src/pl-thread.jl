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
# calling thread, which statistics/2 reads; and the single-thread forms of thread_self/1 and
# thread_exit/1.
# Since TH1-B the lock table: the L_* mutexes of the database (`new_PL_mutexes`), `PL_LOCK`/`PL_UNLOCK` (pl-thread.h),
# `holdsLock` and `enableThreads`; no call site takes a lock yet (the sites are placed by TH1-C).
# Since THR-QTS the timespec helpers of the message-queue code (`timespec_*`, `get_current_timespec`,
# `carry_timespec_nanos`) and the message record of a queue (`thread_message`, `create_thread_message`,
# `free_thread_message`), the queue itself as upstream has it (`message_queue`, a linked list of `thread_message`s, with
# `init_message_queue!`, `queue_message!`, `wait_queue_message`, `get_message!`, `destroy_message_queue!`, `free_queue_symbol`) over a
# `ReentrantLock` and `Threads.Condition` (`cv_timedwait`, `dispatch_cond_wait`, `cv_signal`, `cv_broadcast`). The queue table, the
# thread struct, the alert channel and the predicates are written by the thread core (three stubs stand in for its fields).
# Since THR-T2 the thread table (`gd.thread`): the record of the main thread, the thread-id allocation and the alias table (`initPrologThreads!`, `alloc_thread`, `free_thread_info`, `aliasThread!`, `get_thread`).
# Since THR-T8 the thread's start (R5 (a): a task): `make_thread_options`, `set_thread_completion`, `destroy_thread_message_queue!`, `freePrologThread!`, `start_thread`, thread_create/3 (`pl_thread_create3_va`); the thread's own queue is made by `copy_local_data!`, the main thread's by `initPrologThreads!`.
# Since THR-T5 the deadline options (`timeout_options`, `DBL_MAX`, `process_deadline_options`).
# Since THR-T6 the message wrappers and predicates (`thread_send_message`, `thread_get_message`, `peek_message`, thread_send_message/2,3, thread_get_message/1,2,3, thread_peek_message/1,2, message_queue_create/1,2, message_queue_destroy/1) and `PL_predicates_from_thread` at the end of the file.
# Since THR-T4 the queue table (`gd.thread.queue_table`, `QueueFreeHook`, `unlocked_message_queue_create`, `get_message_queue_unlocked`, `get_message_queue`, `release_message_queue`, `unify_queue`, the message-queue blob) and the queue half of `aliasThread!`'s taken-name test.
# Since THR-T3 the current engine: the task-local slot (`GLOBAL_LD`, `TLD_set_LD`, `GET_LD`), `PL_thread_self()`, `PL_current_engine`, `PL_set_engine`, `_PL_switch_engine`, `_PL_reset_engine`, `PL_thread_attach_engine` and `PL_thread_destroy_engine`. `ld` stays an argument everywhere else; the slot is written only at attach, `PL_set_engine` and thread start, never by `PL_next_solution`.

# Since THR-T14 the per-thread definitions (R12, first half): `new_ldef_vector`, `registerLocalDefinition`, `unregisterLocalDefinition`, `free_ldef_vector`, `destroyLocalDefinitions`, `localiseDefinition`, `cleanupLocalDefinitions` (called by `freePrologThread!`).
# Since THR-T10 the thread signals (R6, first half): `PL_thread_raise`, thread_signal/2, sig_pending/1, sig_remove/2, `$sig_unblock/0` and the queue they work on (`is_alive`, `append_signal`, `unblock_signals`, `signal_is_blocked`, `cleanThreadSignals`, `executeThreadSignals`, `freeThreadSignals`, `updatePendingThreadSignals`).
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

# PORT: pl-thread.c initPrologThreads
# (pl-thread.c:990-1050 at the pin; the alias `main` is `PL_initialise`'s `aliasThread(PL_thread_self(), ATOM_thread, ATOM_main)`, pl-init.c:1606)
# DIVERGES: a function of the database (upstream: the global GD and the static `PL_local_data`). The record of thread 1 is made with
# the database and holds no local data (`thread_data` is `nothing`: see `PL_thread_info`); `ld.thread_info` names it. Since THR-T8 the
# message queue of the thread is made here and kept in `gd.thread.main_messages` (`PL_local_data.thread.messages` of upstream's main thread; the
# main thread's local data keeps `thread_messages` at `nothing`: `_thread_queue` reads the table). Since THR-T12 `initMutexes` makes the mutex table (src/pl-mutex.jl). `init_predicate_references`, `thread_cputime`, the index mutexes and `pthread_atfork` of upstream's body are the
# rows of later steps or are covered elsewhere (the lock table is `new_PL_mutexes`; `threads_created` starts at 1 in the
# constructor of the database). `has_tid` is true (`set_system_thread_id`). The alias is entered without the taken-name test: the table is empty.
"Make thread 1, the main thread: a record with status RUNNING in `gd.thread`, alias `main`; does nothing a second time (pl-thread.c)."
function initPrologThreads!(gd::PL_global_data{T})::Nothing where {T}
    PL_LOCK(gd, L_THREAD)
    ts = gd.thread
    if ts.infos[1] !== nothing                      # if ( threads_ready )
        PL_UNLOCK(gd, L_THREAD)
        return nothing
    end
    info = PL_thread_info{T}(
        1, 1, false, true, true, false, 0, PL_THREAD_RUNNING, nothing, nothing, nothing
    )                                               # pl_tid = 1; open_count = 1; debug = true; status = PL_THREAD_RUNNING; has_tid
    ts.infos[1] = info                              # GD->thread.threads[1] = info
    ts.highest_allocated = 1
    ts.highest_id = 1
    name = mk_sym(T, :main)
    info.alias = name                               # aliasThread(1, ATOM_thread, ATOM_main)
    ts.thread_table[sym_key(name)] = 1
    mq = message_queue{T}()
    init_message_queue!(mq, 0)                      # init_message_queue(&PL_local_data.thread.messages, 0) (THR-T8; see `_thread_queue`)
    ts.main_messages = mq
    initMutexes(gd)                                 # initMutexes() (THR-T12)
    PL_UNLOCK(gd, L_THREAD)
    return nothing
end

# PORT: pl-thread.c alloc_thread
# DIVERGES: (1) no free list: the ids count up and are never reused (upstream pops `GD->thread.free` and reuses the slot, and
# `resizeThreadMax` doubles the array; here `infos` grows by one). (2) the local data is `_bare_local_data`: upstream's is a zeroed
# `PL_local_data_t`, the stacks made by `initialise_thread` in the new thread. (3) `ld->thread.seq_id` has no field yet.
# `ATOMIC_INC(&GD->statistics.threads_created)` is made under L_THREAD (the counter is a plain field).
"A new thread record with status RESERVED and a local data of its own; its id is the next one never handed out (pl-thread.c)."
function alloc_thread(gd::PL_global_data{T})::PL_thread_info{T} where {T}
    ld = _bare_local_data(gd)
    PL_LOCK(gd, L_THREAD)
    ts = gd.thread
    ts.highest_allocated += 1
    i = ts.highest_allocated                        # i = info->pl_tid = ++GD->thread.highest_allocated
    i > ts.peak_id && (ts.peak_id = i)
    @assert length(ts.infos) == i - 1 "alloc_thread: slot $i is taken"
    info = PL_thread_info{T}(
        i, 0, false, true, false, false, 0, PL_THREAD_RESERVED, ld, nothing, nothing
    )                                               # info->status = PL_THREAD_RESERVED; info->debug = true; info->thread_data = ld
    push!(ts.infos, info)                           # GD->thread.threads[i] = info
    ld.thread_info = info                           # ld->thread.info = info
    i > ts.highest_id && (ts.highest_id = i)
    gd.statistics_threads_created += 1
    PL_UNLOCK(gd, L_THREAD)
    return info
end

# PORT: pl-thread.c free_thread_info
# DIVERGES: (1) the slot stays `nothing` and is never reused (no free list: see `alloc_thread`); `highest_id` is lowered as upstream's.
# (2) `free_prolog_thread(info->thread_data)` is the work of the step that ends threads: the local data is dropped here. (3) the thread
# handle and the atom reference counts are not made (THR-T8 added the records `return_value` and `goal`, dropped here as upstream erases them).
"Release the record `info`: its alias goes, its slot becomes `nothing` and `highest_id` falls to the highest id still in use (pl-thread.c)."
function free_thread_info(gd::PL_global_data{T}, info::PL_thread_info{T})::Nothing where {T}
    @assert info.status != PL_THREAD_UNUSED "free_thread_info: the thread is free"
    info.status = PL_THREAD_UNUSED
    if info.thread_data !== nothing
        info.detached = false                       # avoid recursion and we are dead anyway
        info.thread_data = nothing
    end
    PL_LOCK(gd, L_THREAD)
    ts = gd.thread
    (info.alias !== nothing && !info.is_engine) && unalias_thread!(gd, info)
    info.return_value = nothing                     # rec_rv: sync with unify_thread_status() (the record is dropped for Julia's GC)
    info.goal = nothing                             # rec_g
    info.class = nothing
    if info.pl_tid == ts.highest_id
        i = info.pl_tid - 1
        while i > 1
            ih = ts.infos[i]
            if ih !== nothing && ih.status != PL_THREAD_UNUSED
                break
            end
            i -= 1
        end
        ts.highest_id = i
    end
    ts.infos[info.pl_tid] = nothing
    PL_UNLOCK(gd, L_THREAD)
    return nothing
end

# PORT: pl-thread.c aliasThread
# DIVERGES: the database is the engine's (`_query_gd`); `threadTable` holds the thread's id where upstream's holds the handle's symbol;
# no atom reference counts (no atom GC). Upstream's second test, the name being a message queue (`queueTable`), is made since THR-T4
# (`lookupHTable` of `gd.thread.queue_table`, which holds a queue's key). A taken name raises `permission_error(create, Type, Name)` with the message
# "Alias name already taken".
"Give the thread `tid` the alias `name`; false with the error raised when `name` is taken (pl-thread.c)."
function aliasThread!(
    ld::PL_local_data{T}, tid::Int, type::T, name::T
)::Bool where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    ts = gd.thread
    qt = ts.queue_table
    if haskey(ts.thread_table, sym_key(name)) ||
        (qt !== nothing && lookupHTable(qt, sym_key(name)) != NULL_VALUE)   # queueTable && lookupHTableWP(queueTable, name)
        PL_UNLOCK(gd, L_THREAD)
        obj = PL_new_term_ref(ld)
        PL_put_atom(ld, obj, name)
        return PL_error(
            ld, "", 0, "Alias name already taken", ERR_PERMISSION, mk_sym(T, :create),
            type, obj
        )
    end
    info = ts.infos[tid]::PL_thread_info{T}
    info.alias = name                               # th->alias = name
    ts.thread_table[sym_key(name)] = tid            # addNewHTable(threadTable, name, info->symbol)
    PL_UNLOCK(gd, L_THREAD)
    return true
end

# PORT: pl-thread.c unalias_thread
# DIVERGES: the record `info` holds the alias (upstream: the handle `th`).
"Remove the alias of the thread `info` from the thread table (pl-thread.c)."
function unalias_thread!(gd::PL_global_data{T}, info::PL_thread_info{T})::Nothing where {T}
    name = info.alias
    if name !== nothing
        if pop!(gd.thread.thread_table, sym_key(name), 0) != 0   # deleteHTable(threadTable, th->alias)
            info.alias = nothing
        end
    end
    return nothing
end

# PORT: pl-thread.c get_thread
# (pl-thread.c:2580-2628 at the pin)
# DIVERGES: the record is the result (`nothing`: false, the error raised when `warn`), not an out parameter. A thread has no handle
# blob yet, so a thread is named by an integer or an alias; a blob atom raises `type_error(thread, T)`, as an atom that is no
# handle does upstream. The alias table gives the id, and the record's status is read as upstream reads the handle's.
"The record of the thread `t` names (an integer or an alias), `nothing` when there is none; raises the error when `warn` (pl-thread.c)."
function get_thread(
    ld::PL_local_data{T}, t::term_t, warn::Bool
)::Union{Nothing, PL_thread_info{T}} where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    i = -1
    a = PL_get_atom(ld, t)
    if a !== nothing
        if is_blob(a)                               # not isTextAtom(symbol): a handle is the only blob that names a thread
            warn && PL_type_error(ld, "thread", t)
            return nothing
        end
        i = get(ts.thread_table, sym_key(a), 0)     # lookupHTable(threadTable, symbol)
        if i == 0
            warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)   # no_thread
            return nothing
        end
    else
        n = PL_get_integer(ld, t)
        if n === nothing
            warn && PL_type_error(ld, "thread", t)
            return nothing
        end
        i = n
    end
    info = (i < 1 || i > ts.highest_id) ? nothing : ts.infos[i]
    if info === nothing || THREAD_STATUS_INVALID(info.status)
        warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)       # no_thread
        return nothing
    end
    return info
end

# PORT: pl-thread.c PL_thread_self
# DIVERGES: the local data is an argument (`GET_LD`). Every local data names a record (`ld.thread_info`), so upstream's `-1`, a
# thread with no Prolog thread, cannot be reached.
"The Prolog id of the calling thread, the `pl_tid` of its record (pl-thread.c)."
PL_thread_self(ld::PL_local_data)::Int = ld.thread_info.pl_tid

# PORT: pl-thread.c PL_unify_thread_id
# DIVERGES: the engine's database; the slot of an id that was freed is `nothing` (upstream: status UNUSED), which answers -1 too.
"Unify `t` with the identifier of thread `i`: 1 or 0 as the unification, -1 when `i` is no thread (pl-thread.c)."
function PL_unify_thread_id(ld::PL_local_data{T}, t::term_t, i::Int)::Int where {T}
    ts = _query_gd(ld).thread
    (i < 1 || i > ts.highest_id) && return -1
    info = ts.infos[i]
    if info === nothing || info.status == PL_THREAD_UNUSED ||
        info.status == PL_THREAD_RESERVED
        return -1
    end
    return unify_thread_id(ld, t, info) ? 1 : 0
end

# PORT: pl-thread.c PL_get_thread_alias
# DIVERGES: the alias is the result (`nothing`: false) and the record holds it (upstream reads the handle's `alias`).
"The alias atom of the thread `tid` (0: the calling thread), or `nothing` when it has none (pl-thread.c)."
function PL_get_thread_alias(ld::PL_local_data{T}, tid::Int)::Union{Nothing, T} where {T}
    ts = _query_gd(ld).thread
    tid == 0 && (tid = PL_thread_self(ld))
    (tid < 1 || tid > ts.highest_id) && return nothing
    info = ts.infos[tid]
    return info === nothing ? nothing : info.alias
end

# PORT: pl-thread.c unify_thread_id
# (pl-thread.c:2662-2672 at the pin)
# DIVERGES: the thread handle (a blob atom, `create_thread_handle`) is not made yet, so a thread without an alias is unified with its
# integer id, the answer upstream gives where no handle can be made (`PL_unify_integer(id, info->pl_tid)`). The two-argument form
# is `LD->thread.info`, the calling thread's.
"Unify `id` with the identifier of the thread `info`: its alias, else its id (pl-thread.c)."
function unify_thread_id(
    ld::PL_local_data{T}, id::term_t, info::PL_thread_info{T}
)::Bool where {T}
    info.alias !== nothing && return PL_unify_atom(ld, id, info.alias::T)
    return PL_unify_integer(ld, id, info.pl_tid)
end

"Unify `id` with the identifier of the calling thread, `LD->thread.info` (pl-thread.c)."
unify_thread_id(ld::PL_local_data, id::term_t)::Bool =
    unify_thread_id(ld, id, ld.thread_info)

# PORT: pl-thread.c pl_thread_self
# (FRG("thread_self", 1, pl_thread_self, ISO), pl-ext.c:186; 2759-2763 `pl_thread_self` at the pin:
# `return unify_thread_id(self, LD->thread.info);`)
"`thread_self(-Thread)`: the identifier of the calling thread; here always `main` (pl-thread.c)."
function pl_thread_self(ld::PL_local_data{T}, self::term_t)::foreign_t where {T}
    return unify_thread_id(ld, self) ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_exit as pl_thread_exit1_va
# (PRED_IMPL("thread_exit", 1, thread_exit, 0), pl-thread.c:3027-3046 at the pin; its PRED_DEF is under
# `#ifdef O_PLMT`, which the oracle's build has)
# DIVERGES: upstream's `handles_unwind(NULL, …)` is `handles_unwind(ld, 0, …)` (src/pl-wam.jl). The ball
# is built from term references, as `PL_unify_term(ex, PL_FUNCTOR, FUNCTOR_unwind1, PL_FUNCTOR,
# FUNCTOR_thread_exit1, PL_TERM, A1)` (see src/pl-error.jl). `PL_permission_error(op, type, culprit)` is
# its body, `PL_error(NULL, 0, NULL, ERR_PERMISSION, …)` (pl-error.c). Upstream opens a query with
# `PL_Q_EXCEPT_THREAD_EXIT` in `start_thread` only (pl-thread.c:2219-2221), which THR-T8 ports: the
# `unwind(thread_exit(Term))` arm is reached from the goal of a thread and from a query the host opens with
# the flag; the main thread's goals get the permission error.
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
            tid != 0 && unify_thread_id(ld, tid) &&
            PL_error(
                ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :exit), mk_sym(T, :thread), tid
            )
        return rc ? FTRUE : FFALSE
    end
end

# `PL_predicates_from_thread` (pl-thread.c `BeginPredDefs(thread)`) is at the end of this file since THR-T6: its entries name the
# message-queue predicates, which are defined after the queue code.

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

# PORT: pl-thread.c alertThread
# (pl-thread.c:1831-1893 at the pin; THR-T1)
# DIVERGES: the argument is the thread's local data (`info->thread_data`; the thread table is R1) and the database. The queue-read/-write
# alert broadcasts on `ld.thread_alert_cond`, the condition the waiter sleeps on, not on the queue's `cond_var`/`drain_var`. The broadcast
# is made after L_ALERT is released: Julia's `notify` needs the condition's lock, which the waiter holds when it takes L_ALERT. No
# `pthread_kill`/`PostThreadMessage` branch (the ALERT_LOCK_CV case and `signal.alert_cv` belong to thread_wait, R13). Returns 1 (true)
# when a waiter was alerted, -1 otherwise.
"""
    alertThread(gd, ld) -> Int

Wake the thread whose local data is `ld` when it waits on a message queue (pl-thread.c `alertThread`): 1 if it was alerted, -1 if it
waits on nothing.
"""
function alertThread(gd::PL_global_data, ld::PL_local_data)::Int
    if ld.thread_alert_type != 0                    # if ( ld->thread.alert.type )
        PL_LOCK(gd, L_ALERT)                        # PL_LOCK(L_ALERT);
        type = ld.thread_alert_type
        cond = ld.thread_alert_cond
        done = (type == ALERT_QUEUE_RD || type == ALERT_QUEUE_WR) && cond !== nothing  # case ALERT_QUEUE_RD / ALERT_QUEUE_WR
        PL_UNLOCK(gd, L_ALERT)                      # PL_UNLOCK(L_ALERT);
        if cond !== nothing && done
            lock(cond)
            try
                notify(cond; all=true)            # cv_broadcast(...)
            finally
                unlock(cond)
            end
        end
        done && return 1                            # if ( done ) return true;
    end
    return -1
end

# ---- THE CURRENT ENGINE: THE TASK-LOCAL SLOT, `PL_set_engine` AND ATTACH (THR-T3, pl-thread.c, pl-thread.h at 18168e62; design row R2 (c)) ----
# Upstream keeps the engine a thread runs in a thread-local slot (`TLD_KEY PL_ldata`, pl-thread.h:423-426) that `PL_set_engine` and `TLD_set_LD`
# write and every `GET_LD` reads. Here the slot is the calling Julia task's (task-local storage under `PL_ldata`). Decision R2 (c): the local
# data stays an ARGUMENT everywhere the kernel runs; the slot is written ONLY at attach (`PL_thread_attach_engine`, through `copy_local_data!`
# and `initialise_thread`), at `PL_set_engine` and when a thread starts, and read only by the entries that have no `ld` argument
# (`PL_thread_self()`, `PL_current_engine`, attach, destroy). `PL_next_solution` does NOT bind or restore it (no store on the query hot path).

"The task-local storage key of the current local data (pl-thread.h `TLD_KEY PL_ldata`)."
const PL_ldata = :LogicKernel_PL_ldata

"The concrete type of a Julia task's storage (`IdDict()`'s own: the type-discipline gate lets no source line name the top type)."
const _TaskStorage = typeof(IdDict())

# PORT: pl-thread.h GLOBAL_LD
# DIVERGES: a function of the calling Julia task (`TLD_get(PL_ldata)`): the task's storage is read without creating it, so a task that
# never wrote the slot reads `nothing` without allocating.
"The local data the calling Julia task is attached with, or `nothing` (pl-thread.h `GLOBAL_LD`)."
function GLOBAL_LD()::Union{Nothing, AbstractLocalData}
    s = current_task().storage
    s isa _TaskStorage || return nothing             # the storage's concrete type: `get` on an `AbstractDict` is a runtime dispatch
    ld = get(s, PL_ldata, nothing)
    return ld isa AbstractLocalData ? ld : nothing
end

# PORT: pl-thread.h TLD_set_LD
# DIVERGES: the slot is the calling Julia task's (see `GLOBAL_LD`); `nothing` clears it (upstream: NULL).
"Make `ld` the calling Julia task's current local data (pl-thread.h `TLD_set_LD`)."
function TLD_set_LD(ld::Union{Nothing, AbstractLocalData})::Nothing
    task_local_storage()[PL_ldata] = ld
    return nothing
end

# PORT: pl-builtin.h GET_LD
# DIVERGES: a function of the database `gd`: the slot counts only when its local data belongs to `gd` (a process may hold several
# databases, upstream one `GD`); otherwise it is `nothing`.
"The local data of `gd` the calling Julia task is attached with, or `nothing` (pl-builtin.h `GET_LD`)."
function GET_LD(gd::PL_global_data{T})::Union{Nothing, PL_local_data{T}} where {T}
    ld = GLOBAL_LD()
    ld isa PL_local_data{T} || return nothing
    ld.GD === gd || return nothing
    return ld
end

# PORT: pl-thread.c PL_thread_self
# (pl-thread.c:1745-1755 at the pin)
# DIVERGES: the form without an argument, over the slot (`GET_LD`); the form `PL_thread_self(ld)` of THR-T2 is the call with the engine in hand.
# The `-1` of upstream, "thread has no Prolog thread", is answered when the calling task is attached to no engine.
"The Prolog id of the calling task's engine, -1 when it is attached to none (pl-thread.c)."
function PL_thread_self()::Int
    ld = GLOBAL_LD()                                # GET_LD; PL_local_data_t *ld = LD;
    ld isa PL_local_data || return -1               # if ( ld && (info=ld->thread.info) )
    return ld.thread_info.pl_tid                    # return info->pl_tid
end

# PORT: pl-thread.c PL_current_engine
# (pl-thread.c:7034-7040 at the pin)
"The engine the calling task is attached to, or `nothing` (pl-thread.c)."
PL_current_engine()::Union{Nothing, AbstractLocalData} = GLOBAL_LD()

# PORT: pl-thread.c set_system_thread_id
# DIVERGES: `PL_thread_info` has no `tid`, `pid`, `w32id` or `mac_tid` (the OS thread of a Julia task is not named): only `has_tid` is
# set.
"Mark the record `info` as running on the calling thread: `has_tid` (pl-thread.c)."
function set_system_thread_id(info::PL_thread_info)::Nothing
    info.has_tid = true
    return nothing
end

# PORT: pl-thread.c detach_engine
# DIVERGES: the OS thread identity (`tid`, `pid`, `c_stack`) is not part of `PL_thread_info`: only `has_tid` is cleared.
"Mark the engine `e` as running on no thread (pl-thread.c)."
function detach_engine!(e::PL_local_data)::Nothing
    e.thread_info.has_tid = false                   # info->has_tid = false
    return nothing
end

# PORT: pl-thread.c PL_set_engine
# DIVERGES: (1) returns `(code, old)` (upstream: the code, and `*old` through the pointer). (2) `PL_ENGINE_MAIN` names the main
# engine, which the database does not hold (the record of thread 1 has no local data, `PL_thread_info`): the caller passes it as
# `ldmain`, and `PL_ENGINE_MAIN` without it answers `PL_ENGINE_INVAL`; `PL_ENGINE_NONE` as the argument is `PL_ENGINE_INVAL` (upstream
# reads through the pointer 0x3). (3) there is no `magic` (`LD_MAGIC`): an engine whose record has been freed (status UNUSED) is the
# invalid one, as is one with no database (`GD` not set). (4) `new->thread.info->tid = pthread_self()` is `set_system_thread_id`.
# The slot is the calling Julia task's. The main record's `has_tid` is true, so `PL_set_engine(PL_ENGINE_MAIN, ldmain)` answers
# `PL_ENGINE_INUSE`, as upstream does while the main thread runs.
"""
    PL_set_engine(new, ldmain=nothing) -> (code, old)

Attach the calling task to the engine `new` (a local data, `nothing` for none, `PL_ENGINE_MAIN` with `ldmain`, or `PL_ENGINE_CURRENT`
to change nothing); `code` is `PL_ENGINE_SET`, `PL_ENGINE_INVAL` or `PL_ENGINE_INUSE`, `old` the engine it was attached to (pl-thread.c).
"""
function PL_set_engine(
    new::Union{Nothing, AbstractLocalData, PL_engine_special},
    ldmain::Union{Nothing, AbstractLocalData}=nothing
)::Tuple{Int, Union{Nothing, AbstractLocalData}}
    current = PL_current_engine()
    if new !== current && new !== PL_ENGINE_CURRENT
        if new === PL_ENGINE_MAIN                   # if ( new == PL_ENGINE_MAIN ) new = &PL_local_data;
            new = ldmain === nothing ? PL_ENGINE_NONE : ldmain
        end
        new isa PL_engine_special && return (PL_ENGINE_INVAL, current)
        src = new === nothing ? current : new
        gd = (src::PL_local_data).GD
        if new !== nothing && gd === nothing
            return (PL_ENGINE_INVAL, current)
        end
        gd !== nothing && PL_LOCK(gd, L_THREAD)     # PL_LOCK(L_THREAD);
        if new !== nothing
            e = new::PL_local_data
            if e.thread_info.status == PL_THREAD_UNUSED         # if ( new->magic != LD_MAGIC )
                gd !== nothing && PL_UNLOCK(gd, L_THREAD)
                return (PL_ENGINE_INVAL, current)
            end
            if e.thread_info.has_tid                            # if ( new->thread.info->has_tid )
                gd !== nothing && PL_UNLOCK(gd, L_THREAD)
                return (PL_ENGINE_INUSE, current)
            end
        end
        current !== nothing && detach_engine!(current::PL_local_data)   # if ( current ) detach_engine(current);
        if new !== nothing
            TLD_set_LD(new)                                     # TLD_set_LD(new)
            set_system_thread_id((new::PL_local_data).thread_info)
        else
            TLD_set_LD(nothing)                                 # TLD_set_LD(NULL)
        end
        gd !== nothing && PL_UNLOCK(gd, L_THREAD)               # PL_UNLOCK(L_THREAD);
    end
    return (PL_ENGINE_SET, current)
end

# PORT: pl-thread.c _PL_switch_engine
# DIVERGES: `ldmain` as in `PL_set_engine`; returns the old engine, `PL_ENGINE_NONE` for none, `nothing` where upstream returns NULL.
"Attach the calling task to `e` and return the engine it was attached to, `PL_ENGINE_NONE` for none; `nothing` when `e` cannot be set (pl-thread.c)."
function _PL_switch_engine(
    e::Union{Nothing, AbstractLocalData, PL_engine_special},
    ldmain::Union{Nothing, AbstractLocalData}=nothing
)::Union{Nothing, AbstractLocalData, PL_engine_special}
    rc, old = PL_set_engine(e, ldmain)              # if ( PL_set_engine(e, &old) == PL_ENGINE_SET )
    if rc == PL_ENGINE_SET
        old === nothing && return PL_ENGINE_NONE    # if ( !old ) old = PL_ENGINE_NONE;
        return old
    end
    return nothing
end

# PORT: pl-thread.c _PL_reset_engine
"Undo `_PL_switch_engine`: attach the calling task to `old`, `PL_ENGINE_NONE` for none (pl-thread.c)."
function _PL_reset_engine(
    old::Union{Nothing, AbstractLocalData, PL_engine_special}
)::Nothing
    old === PL_ENGINE_NONE && (old = nothing)       # if ( old == PL_ENGINE_NONE ) old = NULL;
    PL_set_engine(old)
    return nothing
end

# PORT: pl-thread.c initialise_thread
# DIVERGES: `initPrologStacks`, `initPrologLocalData`, the `LD_MAGIC` and `initAltSignalStack` are done by `alloc_thread`'s
# `_bare_local_data` (the stacks exist when the record is made); only the slot is written, the start of the thread (`stack_limit` and
# `table_space` stay 0, the default, until the record keeps the options).
"Start the thread `info`: its local data becomes the calling task's current one (pl-thread.c)."
function initialise_thread(info::PL_thread_info{T})::Bool where {T}
    @assert info.thread_data !== nothing "initialise_thread: no local data"      # assert(info->thread_data)
    TLD_set_LD(info.thread_data::PL_local_data{T})  # TLD_set_LD(info->thread_data)
    return true
end

# PORT: pl-thread.c copy_local_data
# DIVERGES: only the members the kernel's `PL_local_data` has are copied: the prompts, the source and typein modules, the debug status
# (`debugging`, `tracing`, `skiplevel`, `showContext`, `styleCheck`; `retryFrame`, `suspendTrace` have no field), the Prolog flags
# `mask`, `occurs_check`, `access_level`, `unknown_option`, and `arith.f.flags`. The thread's own message queue is made last since THR-T8
# (`init_message_queue(&ldnew->thread.messages, attr->max_queue_size)`). The locale is the database's (`gd.locale.current`), so there is none
# to acquire. NOT COPIED, left to the file step: the standard streams (`copyStandardStreams` over `shareStandardStream` / `Sacquire`,
# pl-file.c:371), `encoding`, the flag table (`copyHTableWP`), the tabling pool and restraint, `table_flags`,
# `prolog_flag.incomparable_error`, `arith.rat`, `gmp.max_integer_size`, the string-buffer tripwire and the predicate references: none of
# these has a member of the local data yet. The first lines (`if ( !LD ) TLD_set_LD(ldnew)`) write the slot as upstream.
"Copy the settings a new thread inherits from `ldold` into `ldnew` (pl-thread.c)."
function copy_local_data!(
    ldnew::PL_local_data{T}, ldold::PL_local_data{T}, attr::PL_thread_attr
)::Nothing where {T}
    gd = _query_gd(ldold)
    GET_LD(gd) === nothing && TLD_set_LD(ldnew)     # if ( !LD ) TLD_set_LD(ldnew);
    ldnew.prompt_current = ldold.prompt_current     # ldnew->prompt = ldold->prompt;
    ldnew.prompt_first = ldold.prompt_first
    ldnew.prompt_first_used = ldold.prompt_first_used
    ldnew.prompt_next = ldold.prompt_next
    ldnew.modules_source = ldold.modules_source     # ldnew->modules = ldold->modules;
    ldnew.modules_typein = ldold.modules_typein
    ldnew.debugstatus_skiplevel = ldold.debugstatus_skiplevel   # ldnew->_debugstatus = ldold->_debugstatus;
    ldnew.debugstatus_tracing = ldold.debugstatus_tracing
    ldnew.debugstatus_debugging = ldold.debugstatus_debugging
    ldnew.debugstatus_showContext = ldold.debugstatus_showContext
    ldnew.debugstatus_styleCheck = ldold.debugstatus_styleCheck
    if ldold.debugstatus_skiplevel != SKIP_VERY_DEEP
        ldnew.debugstatus_debugging = false
        ldnew.debugstatus_tracing = false
        ldnew.debugstatus_skiplevel = SKIP_VERY_DEEP
    end
    ldnew.prolog_flag_mask = ldold.prolog_flag_mask
    ldnew.prolog_flag_occurs_check = ldold.prolog_flag_occurs_check
    ldnew.prolog_flag_access_level = ldold.prolog_flag_access_level
    ldnew.prolog_flag_unknown_option = ldold.prolog_flag_unknown_option
    ldnew.arith_f_flags = ldold.arith_f_flags       # ldnew->arith.f = ldold->arith.f;
    if !ldnew.thread_info.debug                     # if ( !ldnew->thread.info->debug )
        ldnew.debugstatus_tracing = false
        ldnew.debugstatus_debugging = false
        setPrologRunMode!(ldnew, RUN_MODE_NORMAL)
    end
    mq = message_queue{T}()
    init_message_queue!(mq, attr.max_queue_size)    # init_message_queue(&ldnew->thread.messages, attr->max_queue_size) (THR-T8)
    ldnew.thread_messages = mq
    return nothing
end

# PORT: pl-thread.c PL_thread_attach_engine
# DIVERGES: (1) `ldmain`, the engine the new one copies (`GD->thread.threads[1]->thread_data`), is an argument: the record of thread 1 holds
# no local data, and the database is `ldmain`'s. (2) `errno` is not set: the refusals (`EINVAL`, `EPERM`, `ENOMEM`) answer -1 only.
# (3) `alloc_thread` cannot fail (the table grows). (4) `info->cancel`, `info->goal` and `info->module` have no field in `PL_thread_info`
# yet; `attr.table_space` and `attr.max_queue_size` are not kept. (5) NOT CALLED, blocked on a `GD->procedures` slot for `$thread_init/0`
# (a struct change) and the boot text: `PL_call_predicate(MODULE_system, PL_Q_NORMAL, PROCEDURE_dthread_init0, 0)`. (6) the new
# local data has no standard streams until `copyStandardStreams` is ported (see `copy_local_data!`). (7) the exception the alias test raises
# stays on the new local data, which is freed. The slot is written by `copy_local_data!` and `initialise_thread`, as upstream.
"""
    PL_thread_attach_engine(ldmain, attr=nothing) -> Int

Attach the calling task to a Prolog engine of the database of `ldmain`: when it already is attached the open count is raised, else a thread record is
allocated and its local data made the current one. Returns the Prolog thread id, or -1 (pl-thread.c).
"""
function PL_thread_attach_engine(
    ldmain::PL_local_data{T}, attr::Union{Nothing, PL_thread_attr}=nothing
)::Int where {T}
    gd = _query_gd(ldmain)
    cur = GET_LD(gd)                                # GET_LD
    if cur !== nothing                              # if ( LD )
        if cur.thread_info.open_count + 1 == 0      # errno = EINVAL
            return -1
        end
        cur.thread_info.open_count += 1             # LD->thread.info->open_count++
        return cur.thread_info.pl_tid
    end
    if !gd.thread_enabled || gd.halt_cleaning != CLN_NORMAL     # if ( !GD->thread.enabled || GD->halt.cleaning != CLN_NORMAL )
        return -1                                   # errno = EPERM
    end
    info = alloc_thread(gd)                         # if ( !(info = alloc_thread()) ) return -1;
    ldnew = info.thread_data::PL_local_data{T}
    ldnew.GD = gd
    attr === nothing && (attr = PL_thread_attr())   # if ( !attr ) attr = &abuf;
    attr.stack_limit != 0 && (info.stack_limit = attr.stack_limit)
    info.detached = (attr.flags & PL_THREAD_NOT_DETACHED) == 0
    info.open_count = 1
    copy_local_data!(ldnew, ldmain, attr)
    if !initialise_thread(info)
        free_thread_info(gd, info)
        return -1                                   # errno = ENOMEM
    end
    set_system_thread_id(info)
    info.class = attr.thread_class === nothing ? :user : Symbol(attr.thread_class)   # info->class = ATOM_user
    PL_LOCK(gd, L_THREAD)
    info.status = PL_THREAD_RUNNING
    PL_UNLOCK(gd, L_THREAD)
    if attr.alias !== nothing                       # if ( attr->alias )
        if !aliasThread!(
            ldnew, info.pl_tid, mk_sym(T, :thread), mk_sym(T, Symbol(attr.alias))
        )
            free_thread_info(gd, info)
            TLD_set_LD(nothing)                     # errno = EPERM; TLD_set_LD(NULL)
            return -1
        end
    end
    if (attr.flags & PL_THREAD_NO_DEBUG) != 0       # if ( ison(attr, PL_THREAD_NO_DEBUG) )
        ldnew.debugstatus_tracing = false
        ldnew.debugstatus_debugging = false
        setPrologRunMode!(ldnew, RUN_MODE_NORMAL)
        info.debug = false
    end
    updateAlerted(ldnew)
    return info.pl_tid
end

# PORT: pl-thread.c PL_thread_destroy_engine
# DIVERGES: `free_prolog_thread(LD)` (exit hooks, `$thread_exit`, the thread's message queue, the completion status: the step that ends
# threads, R5) is `free_thread_info` here: the record is released and its local data dropped. A record that holds no local data (the main
# thread's, see `PL_thread_info`) is not freed: only the slot is cleared.
"Leave the engine the calling task is attached to: its open count falls, and at 0 the thread record is released and the slot cleared; false when attached to none (pl-thread.c)."
function PL_thread_destroy_engine()::Bool
    ld = GLOBAL_LD()                                # GET_LD
    ld isa PL_local_data || return false            # return false: we had no thread
    info = ld.thread_info
    info.open_count -= 1                            # if ( --LD->thread.info->open_count == 0 )
    if info.open_count == 0
        info.has_tid = false
        if info.thread_data !== nothing && ld.GD !== nothing    # free_prolog_thread(LD)
            free_thread_info(ld.GD, info)
        end
        TLD_set_LD(nothing)                         # TLD_set_LD(NULL)
    end
    return true
end

# ── the message of a queue (pl-thread.c:4542-4590 at the pin) ───────────────────────────────────────────────

# PORT: pl-thread.c thread_message
# DIVERGES: a mutable struct of the record `message` (`nothing` after `free_thread_message!`, upstream frees the struct) and `next`
# the next message of the queue (`nothing`: NULL); `key` is the word `getIndexOfTerm` gives, `sequence_id` is set by `queue_message`.
"A message in a queue (pl-thread.c `struct thread_message`): the recorded term, its index key and its sequence number."
mutable struct thread_message{T}
    next::Union{Nothing, thread_message{T}}                 # next in queue
    message::Union{Nothing, record{T}}                      # message in queue
    key::word                                               # Indexing key
    sequence_id::UInt64                                     # Numbered sequence
end

# PORT: pl-thread.c create_thread_message
# (pl-thread.c:4562-4579 at the pin: `compileTermToHeap(msg, R_NOLOCK)`, then `allocHeap`; `next = NULL`,
# `message = rec`, `key = getIndexOfTerm(msg)`)
# DIVERGES: the message is returned, never NULL: `compileTermToHeap` (src/pl-rec.jl) has no failing path and the
# allocation of the struct cannot fail; `R_NOLOCK` (no record lock) and `freeRecord` on a failed allocation are
# left out with them. `sequence_id` is 0 until `queue_message` numbers the message (upstream leaves it unset).
"Record the term `msg` and make the queue message of it, with the index key of the term (pl-thread.c)."
function create_thread_message(
    ld::PL_local_data{T}, msg::term_t
)::thread_message{T} where {T}
    rec = compileTermToHeap(ld, msg)
    return thread_message{T}(nothing, rec, getIndexOfTerm(ld, msg), UInt64(0))
end

# PORT: pl-thread.c free_thread_message
# DIVERGES: `freeRecord` and `freeHeap` are the garbage collector's: the message drops its record (upstream tests
# `msg->message` first and frees the struct, so the struct is not read again; here the field is the evidence).
"Release the record of the queue message `msg` (pl-thread.c)."
function free_thread_message!(msg::thread_message)::Nothing
    if msg.message !== nothing
        msg.message = nothing                               # freeRecord(msg->message)
    end
    return nothing
end

# ── timespec helpers (pl-thread.c:4690-4790 and 5268-5278 at the pin) ───────────────────────────────────────
#
# THE FLOAT64 FOLD (every DIVERGES below names it): upstream's `struct timespec` is the pair `tv_sec`, `tv_nsec` and
# its helpers mutate through a pointer. Here a timespec is the Float64 count of seconds, as `WallTime()` (src/os/pl-os.jl)
# gives the clock and as the deadlines of the queue code are held, and each helper returns the new value. The
# difference is the resolution: a Float64 near 1.7e9 s, the Epoch time of today, holds 2.4e-7 s, so a sum or difference
# of two stamps is rounded where the pair keeps every nanosecond; a duration below an hour keeps better than 1e-12 s.
# The normalisation of `tv_nsec` into [0, 10^9) has nothing to do on a single number.

"The whole seconds and the whole nanoseconds of the fraction of the seconds `x`, both cut towards zero (the casts of timespec_set_dbl)."
function _timespec_split(x::Float64)::Tuple{Int64, Int64}
    ip = trunc(x)                                           # fp = modf(x, &ip)
    fp = x - ip
    return (trunc(Int64, ip), trunc(Int64, fp * 1000000000.0))
end

# PORT: pl-thread.c carry_timespec_nanos
# (pl-thread.c:4767-4774 at the pin: `while ( time->tv_nsec >= 1000000000 ) { tv_nsec -= 1000000000; tv_sec += 1; }`)
# DIVERGES: the Float64 fold (see above): a number has no nanosecond field to overflow, so the carry is the value itself.
"The timespec `time` with its nanoseconds carried into the seconds (pl-thread.c): the value itself, in the Float64 fold."
carry_timespec_nanos(time::Float64)::Float64 = time

# PORT: pl-thread.c get_current_timespec
# (pl-thread.c:4744-4763 at the pin: the `HAVE_CLOCK_GETTIME` branch is `clock_gettime(CLOCK_REALTIME, time)`)
# DIVERGES: the Float64 fold (see above): the stamp is returned, `WallTime()` of src/os/pl-os.jl.
"The wall clock as a timespec (pl-thread.c)."
get_current_timespec()::Float64 = WallTime()

# PORT: pl-thread.c timespec_set_dbl
# (pl-thread.c:4697-4703 at the pin: `fp = modf(stamp, &ip); tv_sec = (time_t)ip; tv_nsec = (long)(fp*1000000000.0);`)
# DIVERGES: the Float64 fold (see above): the value is the whole seconds plus the whole nanoseconds, so a stamp keeps what
# upstream's two casts keep (a fraction below one nanosecond is cut, towards zero). A stamp that is not finite, or past the
# range of `time_t`, is returned as it is (the C cast is undefined there).
"The timespec of the seconds `stamp` (pl-thread.c)."
function timespec_set_dbl(stamp::Float64)::Float64
    (isfinite(stamp) && abs(stamp) < 9.0e18) || return stamp
    sec, nsec = _timespec_split(stamp)
    return Float64(sec) + Float64(nsec) / 1000000000.0
end

# PORT: pl-thread.c timespec_diff
# (pl-thread.c:4706-4714 at the pin: `diff = a - b` by fields, `tv_nsec` borrowed from `tv_sec` when negative)
# DIVERGES: the Float64 fold (see above): `a - b`; the borrow has nothing to do on a single number.
"The timespec `a - b` (pl-thread.c)."
timespec_diff(a::Float64, b::Float64)::Float64 = a - b

# PORT: pl-thread.c timespec_add
# (pl-thread.c:4717-4722 at the pin: both fields added, then `carry_timespec_nanos(spec)`)
# DIVERGES: the Float64 fold (see above): the sum is returned, `spec` is not mutated.
"The timespec `spec + add` (pl-thread.c)."
timespec_add(spec::Float64, add::Float64)::Float64 = carry_timespec_nanos(spec + add)

# PORT: pl-thread.c timespec_sign
# (pl-thread.c:4724-4730 at the pin: 1 for a positive `tv_sec`, -1 for a negative one, else 1 for a positive `tv_nsec`, else 0)
# DIVERGES: the Float64 fold (see above): the sign of the number (a normalised timespec has the sign of `tv_sec`, and of
# `tv_nsec` when `tv_sec` is 0, which is the sign of the value). `NaN` gives 0.
"The sign of the timespec `t`: 1, 0 or -1 (pl-thread.c)."
function timespec_sign(t::Float64)::Int
    return if t > 0.0
        1
    elseif t < 0.0
        -1
    else
        0
    end
end

# PORT: pl-thread.c timespec_cmp
# (pl-thread.c:4733-4741 at the pin: `timespec_diff(&diff, a, b); return timespec_sign(&diff);`)
# DIVERGES: the Float64 fold (see above): the difference of two Epoch stamps is rounded to the resolution of the stamps.
"Compare the timespecs `a` and `b`: -1, 0 or 1 as `a` is before, at or after `b` (pl-thread.c)."
timespec_cmp(a::Float64, b::Float64)::Int = timespec_sign(timespec_diff(a, b))

# PORT: pl-thread.c timespec_msecs
# (pl-thread.c:4781-4784 at the pin, inside the `__WINDOWS__` branch of the file: `DWORD`,
# `tv_sec*1000 + (tv_nsec + 1000000 - 1) / 1000000`)
# DIVERGES: the Float64 fold (see above): the seconds and the nanoseconds are those of `timespec_set_dbl`'s split; the DWORD is
# a `UInt32`, a negative timespec wraps as the C conversion does.
"The timespec `spec` in milliseconds, rounded up (pl-thread.c)."
function timespec_msecs(spec::Float64)::UInt32
    sec, nsec = _timespec_split(spec)
    return (sec * 1000 + (nsec + 1000000 - 1) ÷ 1000000) % UInt32
end

# PORT: pl-thread.c timespec_add_double
# (pl-thread.c:5268-5275 at the pin: `fp = modf(tmo, &ip); tv_sec += (time_t)ip; tv_nsec += (long)(fp*1000000000.0); carry`)
# DIVERGES: the Float64 fold (see above): `ts` plus the seconds and the whole nanoseconds of `tmo` (the same cut as
# `timespec_set_dbl`), returned; `ts` is not mutated. A `tmo` that is not finite, or past the range of `time_t`, is added as it is
# (the C cast is undefined there).
"The timespec `ts` plus the duration `tmo` in seconds (pl-thread.c)."
function timespec_add_double(ts::Float64, tmo::Float64)::Float64
    (isfinite(tmo) && abs(tmo) < 9.0e18) || return ts + tmo
    sec, nsec = _timespec_split(tmo)
    return carry_timespec_nanos(ts + (Float64(sec) + Float64(nsec) / 1000000000.0))
end

# ── the message queue (pl-thread.h:187-210 and pl-thread.c:4515-5260, 5349-5385, 5559-5566 at the pin) ─────────
#
# THE SYNCHRONISATION FOLD (every DIVERGES below names it): upstream's `simpleMutex` (a `pthread_mutex_t`) is a `ReentrantLock`, and
# its `pthread_cond_t` / `CONDITION_VARIABLE` is a `Threads.Condition` over the queue's lock (`cond_var` for readers, `drain_var`
# for writers); `cv_init`, `cv_destroy` and `simpleMutexInit/Delete` have nothing to free (the garbage collector owns them).
# `pthread_cond_timedwait` has no Julia form: `cv_timedwait` starts a `Timer` that broadcasts on the condition at the end of the
# slice and waits; the wait timed out iff that `Timer` ran or the wall clock has reached the slice's end when it returns. The broadcast also wakes the
# other waiters of that condition (a spurious wake: each rescans its queue and waits again, as after upstream's `CV_MAYBE`). A
# timespec is the Float64 of seconds (see the timespec helpers above); `struct timespec *deadline` / `*retry` are
# `Union{Nothing, Float64}` (`nothing`: NULL); `RETRY_BLOCK`, upstream's `(struct timespec *)1`, is the Float64 sentinel -1.0 (a
# retry interval is never negative). A C `int` result that is `true`/`false` or a `MSG_WAIT_*` code is an `Int` (1, 0, -1 .. -3).
# The pieces of the thread core that main does not have are the named stubs `_set_thread_alert!`, `_clear_thread_alert!` and
# `is_signalled_unblocked` below (handoff "Blocked on the thread core").

# PORT: pl-thread.h QTYPE_THREAD as QTYPE_THREAD
"`message_queue.type`: the input queue of a thread (pl-thread.h)."
const QTYPE_THREAD = UInt8(0)
# PORT: pl-thread.h QTYPE_QUEUE as QTYPE_QUEUE
"`message_queue.type`: a message queue made by `message_queue_create/1,2` (pl-thread.h)."
const QTYPE_QUEUE = UInt8(1)

# PORT: pl-thread.c queue_wait_type as QUEUE_WAIT_READ
# DIVERGES: the enum `queue_wait_type` is the two `Int` constants (no `@enum`: nothing hashes a wait type).
"`dispatch_cond_wait`: wait for a message (pl-thread.c `QUEUE_WAIT_READ`)."
const QUEUE_WAIT_READ = 0
# PORT: pl-thread.c queue_wait_type as QUEUE_WAIT_DRAIN
"`dispatch_cond_wait`: wait for the queue to drain (pl-thread.c `QUEUE_WAIT_DRAIN`)."
const QUEUE_WAIT_DRAIN = 1

# PORT: pl-thread.c MSG_WAIT_INTR as MSG_WAIT_INTR
"`get_message`/`queue_message`: a thread-signal interrupted the wait (pl-thread.c)."
const MSG_WAIT_INTR = -1
# PORT: pl-thread.c MSG_WAIT_TIMEOUT as MSG_WAIT_TIMEOUT
"`get_message`/`queue_message`: the deadline passed while waiting (pl-thread.c)."
const MSG_WAIT_TIMEOUT = -2
# PORT: pl-thread.c MSG_WAIT_DESTROYED as MSG_WAIT_DESTROYED
"`get_message`/`queue_message`: the queue was destroyed while waiting (pl-thread.c)."
const MSG_WAIT_DESTROYED = -3

# PORT: pl-thread.h CV_READY as CV_READY
"`cv_timedwait`: was signalled (pl-thread.h)."
const CV_READY = 0
# PORT: pl-thread.h CV_MAYBE as CV_MAYBE
"`cv_timedwait`: might be signalled (pl-thread.h)."
const CV_MAYBE = 1
# PORT: pl-thread.h CV_TIMEDOUT as CV_TIMEDOUT
"`cv_timedwait`: timed out (pl-thread.h)."
const CV_TIMEDOUT = 2
# PORT: pl-thread.h CV_INTR as CV_INTR
"`cv_timedwait`: interrupted (pl-thread.h)."
const CV_INTR = 3

# PORT: pl-thread.c RETRY_BLOCK as RETRY_BLOCK
# DIVERGES: the synchronisation fold (above): upstream's `((struct timespec *)1)`, wait in slices of 60 s, is the sentinel -1.0.
"`retry_every` of `cv_timedwait`: wait in slices of 60 s (`signals(false)`) (pl-thread.c)."
const RETRY_BLOCK = -1.0

# PORT: pl-thread.h message_queue as message_queue
# (pl-thread.h:187-210 at the pin: head, tail, sequence_next, id, size, max_size, waiting, waiting_var, wait_for_drain, the bit
# fields anonymous / initialized / destroyed / type, mutex, cond_var, drain_var, gc_mutex)
# DIVERGES: the synchronisation fold (above). `id` is the queue's atom (`nothing`: NULL_ATOM); `head`/`tail` are `thread_message`s
# (`nothing`: NULL) of the linked list upstream has, NOT a vector of records; `size`, `max_size` and the three counts are `Int`
# (`size_t`, `int`); `type` is a `UInt8` (the 2-bit field); `drain_var` is `nothing` until `init_message_queue!` is given a
# `max_size` other than 0, as upstream. `gc_mutex` (`O_ATOMGC`) is kept: `get_message!` takes it around the unlink.
"A message queue (pl-thread.h `struct message_queue`): a linked list of `thread_message`s from `head` to `tail`, its counts, its lock and conditions."
mutable struct message_queue{T} <: AbstractMessageQueue
    head::Union{Nothing, thread_message{T}}             # Head of message queue
    tail::Union{Nothing, thread_message{T}}             # Tail of message queue
    sequence_next::UInt64                               # next for sequence id
    id::Union{Nothing, T}                               # Id of the queue
    size::Int                                           # # terms in queue
    max_size::Int                                       # Max # terms in queue
    waiting::Int                                        # # waiting threads
    waiting_var::Int                                    # # waiting with unbound
    wait_for_drain::Int                                 # # threads waiting for write
    anonymous::Bool                                     # <message_queue>(0x...)
    initialized::Bool                                   # Queue is initialised
    destroyed::Bool                                     # Thread is being destroyed
    type::UInt8                                         # QTYPE_*
    mutex::ReentrantLock                                # Message queue mutex
    cond_var::Threads.Condition                         # condvar for reading
    drain_var::Union{Nothing, Threads.Condition}        # condvar for writing
    gc_mutex::ReentrantLock                             # Atom GC scanning synchronization
end

# ORIGINAL: the zeroed struct `memset(queue, 0, sizeof(*queue))` leaves, before `init_message_queue!` (C allocates the memory
# apart from the initialisation; a Julia struct needs its lock and condition at construction).
function message_queue{T}() where {T}
    m = ReentrantLock()
    return message_queue{T}(
        nothing, nothing, UInt64(0), nothing, 0, 0, 0, 0, 0, false, false, false,
        QTYPE_THREAD, m, Threads.Condition(m), nothing, ReentrantLock()
    )
end

# PORT: pl-thread.c init_message_queue as init_message_queue!
# (pl-thread.c:5206-5218 at the pin: memset 0, `max_size`, the two mutexes, `cv_init(cond_var)`, `cv_init(drain_var)` when
# `max_size != 0`, `initialized = true`)
# DIVERGES: the synchronisation fold (above); the struct exists already (`message_queue{T}()`), so the memset is a reset of every
# field and the locks are new objects.
"Reset `queue` to an empty initialised queue of capacity `max_size` (0: unbounded) (pl-thread.c `init_message_queue`)."
function init_message_queue!(queue::message_queue, max_size::Int)::Nothing
    queue.head = nothing
    queue.tail = nothing
    queue.sequence_next = UInt64(0)
    queue.id = nothing
    queue.size = 0
    queue.max_size = max_size
    queue.waiting = 0
    queue.waiting_var = 0
    queue.wait_for_drain = 0
    queue.anonymous = false
    queue.destroyed = false
    queue.type = QTYPE_THREAD
    queue.mutex = ReentrantLock()                       # simpleMutexInit(&queue->mutex)
    queue.gc_mutex = ReentrantLock()                    # simpleMutexInit(&queue->gc_mutex)
    queue.cond_var = Threads.Condition(queue.mutex)     # cv_init(&queue->cond_var, NULL)
    queue.drain_var = max_size != 0 ? Threads.Condition(queue.mutex) : nothing
    queue.initialized = true
    return nothing
end

# PORT: pl-thread.h cv_signal as cv_signal
# DIVERGES: the synchronisation fold (above): `notify` wakes one waiter; the queue's lock must be held (as the mutex of a pthread
# condition is, by the callers).
"Wake one thread waiting on `cv` (pl-thread.h `cv_signal`)."
function cv_signal(cv::Threads.Condition)::Nothing
    notify(cv)
    return nothing
end

# PORT: pl-thread.h cv_broadcast as cv_broadcast
# DIVERGES: the synchronisation fold (above).
"Wake every thread waiting on `cv` (pl-thread.h `cv_broadcast`)."
function cv_broadcast(cv::Threads.Condition)::Nothing
    notify(cv; all=true)
    return nothing
end

# PORT: pl-thread.h cv_destroy as cv_destroy
# DIVERGES: the synchronisation fold (above): a `Threads.Condition` has nothing to destroy.
"Destroy the condition `cv` (pl-thread.h `cv_destroy`): nothing to do."
cv_destroy(cv::Threads.Condition)::Nothing = nothing

# `is_signalled_unblocked` (pl-inline.h) is defined in src/pl-inline.jl (THR-T1: `is_signalled() && !LD->critical`); THR-T10 removed the
# stub that stood here, which a later include would have made the definition.

# STUB (blocked on the thread core): `LD->thread.alert.obj.queue = queue; LD->thread.alert.type = ALERT_QUEUE_RD/WR` of
# `dispatch_cond_wait`: main has no `alert_channel` in `PL_local_data`, so no other thread can find the wait to wake it.
function _set_thread_alert!(
    ld::PL_local_data{T}, queue::message_queue{T}, wait::Int
)::Nothing where {T}
    return nothing
end

# STUB (blocked on the thread core): `LD->thread.alert.type = 0; LD->thread.alert.obj.queue = NULL` (see `_set_thread_alert!`).
function _clear_thread_alert!(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-thread.c cv_timedwait as cv_timedwait
# (the POSIX branch, pl-thread.c:4838-4888 at the pin; the `__WINDOWS__` branch differs only in the API it calls)
# DIVERGES: the synchronisation fold (above). Every path of upstream's `for(;;)` returns, so the loop runs once and is left out.
# A slice end already past returns at once, without releasing the lock (`pthread_cond_timedwait` with a past `abstime`). `queue`
# is read only by upstream's DEBUG output (`nothing`: thread_wait/2 passes NULL, THR-T16). The caller holds `cond`'s lock.
"Wait on `cond` (its lock held) until notified, `deadline` or the end of the next retry slice; a `CV_*` code (pl-thread.c `cv_timedwait`)."
function cv_timedwait(
    ld::PL_local_data{T}, queue::Union{Nothing, message_queue{T}}, cond::Threads.Condition,
    deadline::Union{Nothing, Float64}, retry_every::Union{Nothing, Float64}
)::Int where {T}
    retry = if retry_every === nothing
        0.25                                            # !retry_every: 0.25 s
    elseif retry_every == RETRY_BLOCK
        60.0                                            # TBD upstream: use pthread_cond_wait()
    else
        retry_every
    end

    now = get_current_timespec()
    api_timeout = timespec_add(now, retry)              # get_current_timespec(&tmp_timeout); timespec_add(&tmp_timeout, retry_every)
    final = false
    if deadline !== nothing && timespec_cmp(api_timeout, deadline) >= 0
        api_timeout = deadline
        final = true                                    # api_timeout == deadline
    end

    timedout = true                                     # rc = pthread_cond_timedwait(cond, mutex, api_timeout)
    if timespec_cmp(api_timeout, now) > 0
        fired = Ref(false)                              # the Timer ran: the slice is over
        timer = Timer(timespec_diff(api_timeout, now)) do _
            lock(cond)
            try
                fired[] = true
                notify(cond; all=true)
            finally
                unlock(cond)
            end
        end
        try
            wait(cond)
        finally
            close(timer)
        end
        timedout = fired[] || timespec_cmp(get_current_timespec(), api_timeout) >= 0
    end

    if timedout                                         # case ETIMEDOUT
        is_signalled_unblocked(ld) && return CV_INTR
        final && return CV_TIMEDOUT
        return CV_MAYBE
    end
    is_signalled_unblocked(ld) && return CV_INTR        # case 0
    return CV_READY
end

# PORT: pl-thread.c dispatch_cond_wait as dispatch_cond_wait
# (pl-thread.c:4895-4916 at the pin)
# DIVERGES: the synchronisation fold (above); the alert record is the stubs `_set_thread_alert!` and `_clear_thread_alert!`.
"Wait on the queue's `cond_var` (`QUEUE_WAIT_READ`) or `drain_var` (`QUEUE_WAIT_DRAIN`); a `CV_*` code (pl-thread.c)."
function dispatch_cond_wait(
    ld::PL_local_data{T}, queue::message_queue{T}, wait::Int,
    deadline::Union{Nothing, Float64}, retry_every::Union{Nothing, Float64}
)::Int where {T}
    gd = _query_gd(ld)
    _set_thread_alert!(ld, queue, wait)
    cond = wait == QUEUE_WAIT_READ ? queue.cond_var : queue.drain_var::Threads.Condition
    rc = cv_timedwait(ld, queue, cond, deadline, retry_every)
    PL_LOCK(gd, L_ALERT)
    _clear_thread_alert!(ld)
    PL_UNLOCK(gd, L_ALERT)
    return rc
end

# PORT: pl-thread.c queue_message as queue_message!
# (pl-thread.c:4600-4688 at the pin; the `#ifdef O_PLMT` branches only)
# DIVERGES: the synchronisation fold (above); returns an `Int` (1: queued, or a `MSG_WAIT_*` code). Left out: the
# `if ( !LD ) { Sdprintf("Forced exit ..."); exit(1); }` of the `CV_INTR` arm (an engine always exists here) and the DEBUG output.
"""
    queue_message!(ld, queue, msgp, deadline, retry) -> Int

Append the message `msgp` to `queue` (its lock held), first waiting for it to drain while it is full; 1, or `MSG_WAIT_INTR`,
`MSG_WAIT_TIMEOUT`, `MSG_WAIT_DESTROYED` (pl-thread.c `queue_message`).
"""
function queue_message!(
    ld::PL_local_data{T}, queue::message_queue{T}, msgp::thread_message{T},
    deadline::Union{Nothing, Float64}, retry::Union{Nothing, Float64}
)::Int where {T}
    if queue.max_size > 0 && queue.size >= queue.max_size
        queue.wait_for_drain += 1
        while queue.size >= queue.max_size
            rc = dispatch_cond_wait(ld, queue, QUEUE_WAIT_DRAIN, deadline, retry)
            if rc == CV_INTR
                if is_signalled_unblocked(ld)           # thread-signal
                    queue.wait_for_drain -= 1
                    return MSG_WAIT_INTR
                end
            elseif rc == CV_TIMEDOUT
                queue.wait_for_drain -= 1
                return MSG_WAIT_TIMEOUT
            else
                @assert rc == CV_READY || rc == CV_MAYBE
            end
            if queue.destroyed
                queue.wait_for_drain -= 1
                return MSG_WAIT_DESTROYED
            end
        end
        queue.wait_for_drain -= 1
    end

    queue.sequence_next += UInt64(1)
    msgp.sequence_id = queue.sequence_next              # msgp->sequence_id = ++queue->sequence_next
    if queue.head === nothing
        queue.head = msgp
        queue.tail = msgp
    else
        (queue.tail::thread_message{T}).next = msgp
        queue.tail = msgp
    end
    queue.size += 1

    if queue.waiting != 0
        if queue.waiting > queue.waiting_var && queue.waiting > 1
            cv_broadcast(queue.cond_var)
        else
            cv_signal(queue.cond_var)
        end
    end

    return 1
end

# PORT: pl-thread.c wait_queue_message as wait_queue_message
# (pl-thread.c:5349-5385 at the pin)
# DIVERGES: `qterm` is a term reference, 0 for upstream's NULL (it names the queue in the existence error); returns a `Bool`.
"Queue `msg` on `q` (its lock held), handling a thread-signal during the wait and a destroyed queue; true when queued (pl-thread.c)."
function wait_queue_message(
    ld::PL_local_data{T}, qterm::term_t, q::message_queue{T}, msg::thread_message{T},
    deadline::Union{Nothing, Float64}, retry::Union{Nothing, Float64}
)::Bool where {T}
    while true
        rc = queue_message!(ld, q, msg, deadline, retry)
        if rc == MSG_WAIT_INTR
            if PL_handle_signals(ld) >= 0
                continue
            end
            return false
        elseif rc == MSG_WAIT_DESTROYED
            if qterm != 0
                PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), qterm)
            end
            return false
        elseif rc == MSG_WAIT_TIMEOUT
            return false
        end
        @assert rc == 1
        return true
    end
end

# PORT: pl-thread.c get_message as get_message!
# (pl-thread.c:4980-5113 at the pin; the `#ifdef O_PLMT` branches only)
# DIVERGES: the synchronisation fold (above); returns an `Int` (1, 0 or a `MSG_WAIT_*` code). Left out: the QSTAT counters, the DEBUG
# output, `markAtomsRecord` of an active atom GC (the kernel has no atom GC) and the `!LD` forced exit of the `CV_INTR` arm.
# The queue's lock is held by the caller (it is released while the wait is in `cv_timedwait`).
"""
    get_message!(ld, queue, msg, deadline, retry) -> Int

Unify `msg` with the first message of `queue` that unifies, unlinking that node from the list wherever it is, waiting for one
while there is none; 1, 0 (failed, or an exception was raised), or `MSG_WAIT_INTR`, `MSG_WAIT_TIMEOUT`, `MSG_WAIT_DESTROYED`
(pl-thread.c `get_message`).
"""
function get_message!(
    ld::PL_local_data{T}, queue::message_queue{T}, msg::term_t,
    deadline::Union{Nothing, Float64}, retry::Union{Nothing, Float64}
)::Int where {T}
    isvar = PL_is_variable(ld, msg) ? 1 : 0
    key = isvar != 0 ? word(0) : getIndexOfTerm(ld, msg)
    fid = PL_open_foreign_frame(ld)
    seen = UInt64(0)

    while true
        msgp = queue.head
        prev = nothing

        queue.destroyed && return MSG_WAIT_DESTROYED

        while msgp !== nothing
            skip = false
            if msgp.sequence_id < seen                  # Already seen
                skip = true
            else
                seen = msgp.sequence_id
                if key != 0 && msgp.key != 0 && key != msgp.key
                    skip = true                         # fast search
                end
            end

            if !skip
                tmp = PL_new_term_ref(ld)
                if !PL_recorded(ld, msgp.message::record{T}, tmp)
                    PL_discard_foreign_frame(ld, fid)
                    return raiseStackOverflow(ld, GLOBAL_OVERFLOW) ? 1 : 0
                end

                rc = PL_unify(ld, msg, tmp)
                if rc
                    ex = PL_new_term_ref(ld)
                    rc = foreignWakeup(ld, ex)
                    if !rc && !PL_is_variable(ld, ex)
                        PL_raise_exception(ld, ex)
                    end
                end

                if rc
                    lock(queue.gc_mutex)                # see (*): AGC scanning
                    try
                        if prev !== nothing
                            prev.next = msgp.next
                            if prev.next === nothing
                                queue.tail = prev
                            end
                        else
                            queue.head = msgp.next
                            if queue.head === nothing
                                queue.tail = nothing
                            end
                        end
                    finally
                        unlock(queue.gc_mutex)
                    end

                    free_thread_message!(msgp)
                    queue.size -= 1
                    if queue.wait_for_drain != 0
                        cv_signal(queue.drain_var::Threads.Condition)
                    end

                    PL_close_foreign_frame(ld, fid)
                    return 1
                elseif ld.exception_term != 0
                    PL_close_foreign_frame(ld, fid)
                    return 0
                end

                PL_rewind_foreign_frame(ld, fid)
            end

            prev = msgp
            msgp = msgp.next
        end

        queue.waiting += 1
        queue.waiting_var += isvar
        rc = dispatch_cond_wait(ld, queue, QUEUE_WAIT_READ, deadline, retry)
        if rc == CV_INTR
            if is_signalled_unblocked(ld)               # thread-signal
                queue.waiting -= 1
                queue.waiting_var -= isvar
                PL_discard_foreign_frame(ld, fid)
                return MSG_WAIT_INTR
            end
        elseif rc == CV_TIMEDOUT
            queue.waiting -= 1
            queue.waiting_var -= isvar
            PL_discard_foreign_frame(ld, fid)
            return MSG_WAIT_TIMEOUT
        else
            @assert rc == CV_READY || rc == CV_MAYBE
        end
        queue.waiting -= 1
        queue.waiting_var -= isvar
    end
end

# PORT: pl-thread.c destroy_message_queue as destroy_message_queue!
# (pl-thread.c:5148-5171 at the pin)
# DIVERGES: the synchronisation fold (above): `simpleMutexDelete`, `cv_destroy` and the unlinking of the freed memory have nothing
# to do; the `assert` is `@assert`. `head`, `tail` and `size` are left as they are (the memory of the queue is freed next).
"Free the messages of `queue` and mark it uninitialised; the queue must have no waiting thread (pl-thread.c `destroy_message_queue`)."
function destroy_message_queue!(queue::message_queue)::Nothing
    if !queue.initialized
        return nothing                                  # deallocation is centralised
    end
    queue.initialized = false

    @assert queue.waiting == 0 && queue.wait_for_drain == 0

    msgp = queue.head
    while msgp !== nothing
        nxt = msgp.next
        free_thread_message!(msgp)
        msgp = nxt
    end

    cv_destroy(queue.cond_var)
    if queue.max_size > 0
        cv_destroy(queue.drain_var::Threads.Condition)
    end
    return nothing
end

# PORT: pl-thread.c free_queue_symbol as free_queue_symbol
# DIVERGES: the synchronisation fold (above); `PL_free(q)` is the garbage collector's; the key `name` is not read (upstream's
# `(void)name`).
"The `free_symbol` hook of the queue table: destroy the queue `q` its symbol held (pl-thread.c `free_queue_symbol`)."
function free_queue_symbol(name, q::message_queue)::Nothing
    destroy_message_queue!(q)                           # must this be synced?
    return nothing
end

# ── THR-T4 (R9): the queue table and the lookup of a queue (pl-thread.c at swipl-devel 18168e62) ────────────────────────────────
# DIVERGES (for the block): `queueTable` is `gd.thread.queue_table` (src/pl-incl.jl), a `Table` made at the first queue as upstream makes it
# (`newHTableWP(16)`, then `free_symbol = free_queue_symbol`; here the hook is fixed at `newHTable(16, nothing, QueueFreeHook(refs))`).
# A table holds words, so its value is the queue's NUMBER in `gd.thread.queue_refs`, upstream's `message_queue*`; the key is the `sym_key` of
# the queue's id atom (upstream: the atom word). The payload of a queue blob (`mqref`, `ref->queue`) is the same number. `PL_register_atom` /
# `PL_unregister_atom` (reference counts for atom GC) are left out; atom GC (`release_message_queue_ref`) is blocked on it. The
# blob type is registered by `lookupBlob` at the first anonymous queue, so its rank among the blob types is that of its first use
# (upstream registers it in `initMessageQueues`, called from `initPrologThreads`).

# PORT: pl-thread.c message_queue_blob
# (pl-thread.c:5529-5539 at the pin: PL_BLOB_UNIQUE, name "message_queue"; the release, write, save and load hooks are not slots of `PL_blob_t`)
"The blob type of an anonymous message queue (pl-thread.c `message_queue_blob`): unique by payload, named `message_queue`."
const message_queue_blob = PL_blob_t(PL_BLOB_UNIQUE, "message_queue")

# ORIGINAL: the payload of a queue blob (upstream: the 8 bytes of an `mqref`, the queue pointer), as `_recref_bytes`.
"The 8 bytes of a queue blob: the queue's number in `gd.thread.queue_refs`, little-endian."
_mqref_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))

# ORIGINAL: upstream's `PL_get_blob(t, &data, NULL, &type) && type == &message_queue_blob` and `((mqref*)data)->queue`.
"The queue the message-queue blob `a` names, or `nothing` when `a` is no queue blob (or its queue was freed)."
function queue_of_blob(
    gd::PL_global_data{T}, a::T
)::Union{Nothing, message_queue{T}} where {T}
    is_blob(a) || return nothing
    at = atomValue(gd.atoms, blob_handle(a))
    at.type === message_queue_blob || return nothing
    serial = reinterpret(Int64, at.name[1:8])[1]
    return gd.thread.queue_refs[Int(serial)]::Union{Nothing, message_queue{T}}
end

# The call method of `QueueFreeHook` (pl-thread.c `free_queue_symbol`): the table passes the queue's number; the queue is found in `refs`, handed to `free_queue_symbol`, and its slot cleared
# (upstream: `PL_free(q)`).
"The `free_symbol` hook of the queue table: `free_queue_symbol` of the queue the number `value` names."
function (h::QueueFreeHook{T})(name::UInt64, value::UInt64)::Nothing where {T}
    q = h.refs[Int(value)]
    if q !== nothing
        free_queue_symbol(name, q::message_queue{T})
        h.refs[Int(value)] = nothing
    end
    return nothing
end

# PORT: pl-thread.c unify_queue
"Unify the term `t` with the id atom of the queue `q` (pl-thread.c)."
function unify_queue(ld::PL_local_data{T}, t::term_t, q::message_queue{T})::Bool where {T}
    return PL_unify_atomic(ld, t, q.id::T)               # PL_unify_atom(t, q->id)
end

# PORT: pl-thread.c unlocked_message_queue_create
# (pl-thread.c:5566-5618 at the pin; the caller holds L_THREAD)
# DIVERGES: see the block; the queue (`nothing`: NULL, the error raised) is the result; the thread table test is `thread_table`'s
# (alias --> id); the error contexts are `message_queue_create/1` as upstream's, whatever predicate called.
"Create a message queue of capacity `max_size` named by `queue` (an atom, or a variable that gets the queue's blob); `nothing` after the error (pl-thread.c)."
function unlocked_message_queue_create(
    ld::PL_local_data{T}, queue::term_t, max_size::Int
)::Union{Nothing, message_queue{T}} where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    if ts.queue_table === nothing                        # if ( !queueTable ): simpleMutexInit, newHTableWP(16), free_symbol
        ts.queue_table = newHTable(16, nothing, QueueFreeHook{T}(ts.queue_refs))
    end
    qt = ts.queue_table::QueueTable{T}
    name = PL_get_atom(ld, queue)
    if name !== nothing
        if lookupHTable(qt, sym_key(name)) != NULL_VALUE ||
            haskey(ts.thread_table, sym_key(name))
            PL_error(
                ld, "message_queue_create", 1, "", ERR_PERMISSION, mk_sym(T, :create),
                mk_sym(T, :message_queue), queue
            )
            return nothing
        end
    elseif !PL_is_variable(ld, queue)
        PL_error(
            ld, "message_queue_create", 1, "", ERR_TYPE, mk_sym(T, :message_queue), queue
        )
        return nothing
    end

    q = message_queue{T}()                               # q = PL_malloc(sizeof(*q))
    init_message_queue!(q, max_size)
    q.type = QTYPE_QUEUE
    push!(ts.queue_refs, q)
    serial = length(ts.queue_refs)
    if name === nothing                                  # !id
        bytes = _mqref_bytes(serial)
        w, _ = lookupBlob(gd.atoms, bytes, length(bytes), message_queue_blob)
        q.id = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
        q.anonymous = true
    else
        q.id = name
    end
    addNewHTable(ld, qt, sym_key(q.id::T), UInt64(serial))   # addNewHTableWP(queueTable, q->id, q)

    if unify_queue(ld, queue, q)
        return q                                         # PL_(un)register_atom: no atom GC
    end
    return nothing
end

# ORIGINAL: `PL_thread_info_t::thread_data->thread.messages` of the thread `tid`, with upstream's checks of `get_message_queue_unlocked`
# (the `have_tid:` block); `t` is the term the error names.
function _thread_message_queue(
    ld::PL_local_data{T}, t::term_t, tid::Int
)::Union{Nothing, message_queue{T}} where {T}
    ts = _query_gd(ld).thread
    if tid >= 1 && tid <= ts.highest_id
        info = ts.infos[tid]
        if info === nothing || info.status == PL_THREAD_UNUSED ||
            info.status == PL_THREAD_RESERVED || (info.thread_data === nothing && tid != 1)
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)       # PL_existence_error("thread", t)
            return nothing
        end
        # the main thread's record holds no local data: its queue is `gd.thread.main_messages` (THR-T8)
        msgs = if info.thread_data === nothing
            ts.main_messages
        else
            (info.thread_data::PL_local_data{T}).thread_messages
        end
        if msgs === nothing                              # no queue made for the thread (a thread of `alloc_thread` before `copy_local_data!`)
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)
            return nothing
        end
        return msgs::message_queue{T}                    # *queue = &info->thread_data->thread.messages
    end
    PL_type_error(ld, "thread", t)
    return nothing
end

# PORT: pl-thread.c get_message_queue_unlocked
# (pl-thread.c:5631-5694 at the pin; MT: the caller holds L_THREAD)
# DIVERGES: the queue is the result (`nothing`: false, the error raised). A thread has no handle blob yet, so `symbol_thread_handle(name)` is
# never true: an atom is a queue id first and a thread alias through `threadTable` second, as upstream does for an alias. The main
# thread's record holds no local data (src/pl-incl.jl), so thread 1 names no queue (existence_error(thread, 1)) until a queue is
# stored for it (`thread_messages`).
"The queue `t` names (a queue id, a thread alias or a thread id), without locking it; `nothing` after the error (pl-thread.c)."
function get_message_queue_unlocked(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, message_queue{T}} where {T}
    ts = _query_gd(ld).thread
    name = PL_get_atom(ld, t)
    tid = 0
    if name === nothing
        n = PL_get_integer(ld, t)
        if n === nothing
            PL_type_error(ld, "message_queue", t)
            return nothing
        end
        tid = n
    end

    if tid > 0
        return _thread_message_queue(ld, t, tid)         # have_tid:
    end

    if name === nothing                                  # !id
        PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :message_queue), t)
        return nothing
    end

    qt = ts.queue_table
    if qt !== nothing
        v = lookupHTable(qt, sym_key(name))              # lookupHTableWP(queueTable, id)
        if v != NULL_VALUE
            return ts.queue_refs[Int(v)]::message_queue{T}
        end
    end
    w = get(ts.thread_table, sym_key(name), 0)           # lookupHTable(threadTable, id)
    if w != 0
        return _thread_message_queue(ld, t, w)           # goto have_tid
    end

    PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
    return nothing
end

# PORT: pl-thread.c get_message_queue
# (pl-thread.c:5698-5733 at the pin)
# DIVERGES: the queue is the result (`nothing`: false, the error raised); on success the queue's mutex is held by the calling task (pair
# with `release_message_queue`). A queue blob is found through `queue_of_blob` (upstream: `PL_get_blob` and the type pointer).
"The queue `t` names, locked; `nothing` after the error (pl-thread.c)."
function get_message_queue(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, message_queue{T}} where {T}
    gd = _query_gd(ld)
    a = PL_get_atom(ld, t)
    if a !== nothing
        q = queue_of_blob(gd, a)
        if q !== nothing
            lock(q.mutex)
            if !q.destroyed
                return q
            end
            unlock(q.mutex)
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
            return nothing
        end
    end

    PL_LOCK(gd, L_THREAD)
    q = get_message_queue_unlocked(ld, t)
    if q !== nothing
        lock(q.mutex)
        if q.destroyed
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
            unlock(q.mutex)
            q = nothing
        end
    end
    PL_UNLOCK(gd, L_THREAD)
    return q
end

# PORT: pl-thread.c release_message_queue
# DIVERGES: `PL_free(queue)` is the garbage collector's.
"Unlock `queue`, destroying it when it was destroyed and nothing waits on it any more (pl-thread.c)."
function release_message_queue(queue::message_queue)::Nothing
    del =
        queue.destroyed &&
        !(queue.waiting != 0 || queue.wait_for_drain != 0) &&
        queue.type != QTYPE_THREAD

    unlock(queue.mutex)

    if del
        destroy_message_queue!(queue)
    end
    return nothing
end

# ── the deadline options (pl-thread.c:5236-5345 at the pin; design evidence/THREADS-SCOPE/core_design.md row R11 (b)) ──────────
#
# Since THR-T5: `OPT_DOUBLE` is read by `PL_scan_options` (src/os/pl-option.jl), so `process_deadline_options` has upstream's call shape. The
# callers of upstream (thread_send_message/3, thread_get_message/3, thread_wait/2) are later rows.

# PORT: pl-thread.c timeout_options
"The option table of thread_send_message/3 and thread_get_message/3: `timeout(Secs)` and `deadline(Time)` as floats, `signals(Bool or Secs)` as a term (pl-thread.c)."
const timeout_options = (
    PL_option_t(:timeout, OPT_DOUBLE),
    PL_option_t(:deadline, OPT_DOUBLE),
    PL_option_t(:signals, OPT_TERM)
)

# PORT: pl-thread.c DBL_MAX
# (pl-thread.c:5243-5245 at the pin: `#define DBL_MAX 1.7976931348623158e+308` when `<float.h>` has none)
"The largest finite double: the value of a `timeout` or `deadline` option that was not given (pl-thread.c)."
const DBL_MAX = floatmax(Float64)

# PORT: pl-thread.c process_deadline_options
# (pl-thread.c:5276-5345 at the pin)
# DIVERGES: the Float64 fold (see the timespec helpers) and the return of the answer: upstream returns a Boolean and writes `*pts` (the deadline,
# `NULL` for none) and `*prs` (the retry interval: `NULL`, `RETRY_BLOCK` or the timespec of `signals(F)`); here the answer is the tuple
# `(ok, deadline, retry)`, `ok` false to fail (or with an exception raised), `deadline` and `retry` a `Union{Nothing, Float64}` as
# `get_message!` and `queue_message!` take them (`nothing`: NULL, `RETRY_BLOCK`: -1.0). The tuple form is j1's; its `Inf` for none is `nothing` here,
# because the queue code of this chain takes `nothing`. The scratch timespecs `ts` and `rs` are not arguments. `want_retry` is `rs != NULL`:
# thread_wait/2 passes `NULL` and then the `signals` option is not read.
"""
    process_deadline_options(ld, options, want_retry = true) -> (ok, deadline, retry)

The `timeout`, `deadline` and `signals` options of thread_send_message/3 and thread_get_message/3 (pl-thread.c): the earlier of the deadline
and `now + timeout` (`nothing`: wait for ever; `timeout(0)` is the time of the call), the retry interval of `signals(Bool or Secs)`.
`ok` is false to fail: a deadline in the past, a negative timeout. A bad option or a bad `signals` value raises, `ok` false.
"""
function process_deadline_options(
    ld::PL_local_data{T}, options::term_t, want_retry::Bool=true
)::Tuple{Bool, Union{Nothing, Float64}, Union{Nothing, Float64}} where {T}
    vals = PL_scan_options(ld, options, 0, "timeout_option", timeout_options)
    vals === nothing && return (false, nothing, nothing)
    tmo::Float64 = vals[1] === nothing ? DBL_MAX : vals[1]::Float64
    dlo::Float64 = vals[2] === nothing ? DBL_MAX : vals[2]::Float64
    sigo::Int = vals[3] === nothing ? 0 : vals[3]::Int          # term_t sigo = 0

    prs::Union{Nothing, Float64} = nothing
    if want_retry                                               # if ( rs )
        if sigo == 0
            prs = nothing
        else
            sigb = PL_get_bool(ld, sigo)
            if sigb !== nothing
                prs = sigb ? nothing : RETRY_BLOCK
            else
                sigf = PL_get_float(ld, sigo)
                if sigf !== nothing && sigf > 0.0
                    prs = timespec_set_dbl(sigf)
                else
                    PL_domain_error(ld, "signal_option", sigo)
                    return (false, nothing, nothing)
                end
            end
        end
    end

    now = get_current_timespec()

    dlop::Union{Nothing, Float64} = nothing
    deadline = 0.0
    if dlo != DBL_MAX
        deadline = timespec_set_dbl(dlo)
        dlop = deadline

        if timespec_cmp(deadline, now) < 0                      # if deadline in the past...
            return (false, nothing, nothing)                    # ... then FAIL
        end
    end

    # timeout option is processed exactly as if the deadline was set to now + timeout.
    if tmo != DBL_MAX
        if tmo > 0.0
            timeout = timespec_add_double(now, tmo)
            if dlop === nothing || timespec_cmp(timeout, deadline) < 0
                dlop = timeout
            end
        elseif tmo == 0.0
            dlop = now                                          # scan once
        else                                                    # if timeout is negative ...
            return (false, nothing, nothing)                    # ... then FAIL
        end
    end

    return (true, dlop, prs)
end

# ── THR-T6 (R10, first half): the message wrappers and the predicates over the queue (pl-thread.c at swipl-devel 18168e62) ──────
#
# The wrappers are ported from upstream over the linked-list queue of THR-QTS (the decision R10 (a)); `message_queue_property/2`,
# `message_queue_set/2` and `is_message_queue/1` are the second half (THR-T7, below). `thread_get_message/1` and `thread_peek_message/1` read the
# calling thread's own queue, `ld.thread_messages`; it is made by thread creation (R5) and is `nothing` for the main thread until
# then (see `_own_queue`).

# PORT: pl-thread.c thread_send_message
# (pl-thread.c:5388-5408 at the pin)
# DIVERGES: `create_thread_message` never fails here (see there), so `PL_no_memory()` has no branch; the answer is a `Bool`.
"Send the term `msgterm` to the queue `queue` names, waiting while a bounded queue is full; false after a failed deadline or an error (pl-thread.c)."
function thread_send_message(
    ld::PL_local_data{T}, queue::term_t, msgterm::term_t,
    deadline::Union{Nothing, Float64}, retry::Union{Nothing, Float64}
)::Bool where {T}
    msg = create_thread_message(ld, msgterm)

    q = get_message_queue(ld, queue)
    if q === nothing
        free_thread_message!(msg)
        return false
    end

    rc = wait_queue_message(ld, queue, q, msg, deadline, retry)
    release_message_queue(q)

    if !rc
        free_thread_message!(msg)
    end

    return rc
end

# PORT: pl-thread.c thread_send_message as pl_thread_send_message2_va
# (PRED_IMPL("thread_send_message", 2, thread_send_message, PL_FA_ISO), pl-thread.c:5412)
"`thread_send_message(+QueueOrThread, +Term)` (pl-thread.c)."
function pl_thread_send_message2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    return thread_send_message(ld, A1, A2, nothing, nothing) ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_send_message as pl_thread_send_message3_va
# (PRED_IMPL("thread_send_message", 3, thread_send_message, 0), pl-thread.c:5419)
# DIVERGES: the deadline and the retry interval are the tuple `process_deadline_options` returns (see there), not the `struct timespec`s.
"`thread_send_message(+QueueOrThread, +Term, +Options)`: options `timeout(Secs)`, `deadline(Time)`, `signals(Bool or Secs)` (pl-thread.c)."
function pl_thread_send_message3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    ok, dlop, retry_every = process_deadline_options(ld, A3)
    return (ok && thread_send_message(ld, A1, A2, dlop, retry_every)) ? FTRUE : FFALSE
end

# ORIGINAL: `&LD->thread.messages` of the calling thread: `ld.thread_messages`, made by `copy_local_data!` (thread create, THR-T8); the main
# thread's is `gd.thread.main_messages`, made by `initPrologThreads!` (the main thread's local data keeps `thread_messages` at `nothing`).
# A thread without one (a record made by `alloc_thread` and not yet copied into) gives `nothing`.
function _thread_queue(ld::PL_local_data{T})::Union{Nothing, message_queue{T}} where {T}
    msgs = ld.thread_messages
    if msgs === nothing && ld.thread_info.pl_tid == 1
        msgs = _query_gd(ld).thread.main_messages
    end
    return msgs === nothing ? nothing : msgs::message_queue{T}
end

# ORIGINAL: `&LD->thread.messages` of the calling thread (`thread_get_message/1`, `thread_peek_message/1`), see `_thread_queue`. A caller
# whose thread has no queue finds `nothing` and raises the existence error naming the calling thread, instead of waiting on a queue
# that does not exist.
function _own_queue(ld::PL_local_data{T})::Union{Nothing, message_queue{T}} where {T}
    msgs = _thread_queue(ld)
    if msgs === nothing
        tid = PL_new_term_ref(ld)
        tid != 0 && unify_thread_id(ld, tid) &&
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), tid)
        return nothing
    end
    return msgs::message_queue{T}
end

# PORT: pl-thread.c thread_get_message
# (pl-thread.c:6144-6178 at the pin)
# DIVERGES: the deadline and the retry interval as `Union{Nothing, Float64}` (see `process_deadline_options`); the answer is a `Bool`.
"Get the first message of the queue `queue` names that unifies with `msg`, waiting for one; false after a timeout, a failed signal or an error (pl-thread.c)."
function thread_get_message(
    ld::PL_local_data{T}, queue::term_t, msg::term_t,
    deadline::Union{Nothing, Float64}, retry::Union{Nothing, Float64}
)::Bool where {T}
    rc = 0
    while true
        q = get_message_queue(ld, queue)
        q === nothing && return false

        rc = get_message!(ld, q, msg, deadline, retry)
        release_message_queue(q)

        if rc == MSG_WAIT_INTR
            if PL_handle_signals(ld) >= 0
                continue
            end
            rc = 0
        elseif rc == MSG_WAIT_DESTROYED
            rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), queue) ? 1 : 0
        elseif rc == MSG_WAIT_TIMEOUT
            rc = 0
        end

        break
    end

    return rc != 0
end

# PORT: pl-thread.c thread_get_message as pl_thread_get_message1_va
# (PRED_IMPL("thread_get_message", 1, thread_get_message, PL_FA_ISO), pl-thread.c:5431-5450)
# DIVERGES: the calling thread's own queue is `ld.thread_messages` (see `_own_queue`).
"`thread_get_message(?Term)`: get a message from the calling thread's own queue (pl-thread.c)."
function pl_thread_get_message1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    q = _own_queue(ld)
    q === nothing && return FFALSE
    rc = 0
    while true
        lock(q.mutex)                                   # simpleMutexLock(&LD->thread.messages.mutex)
        try
            rc = get_message!(ld, q, A1, nothing, nothing)
        finally
            unlock(q.mutex)
        end

        if rc == MSG_WAIT_INTR
            if PL_handle_signals(ld) >= 0
                continue
            end
            rc = 0
        end

        break
    end

    return rc != 0 ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_get_message as pl_thread_get_message2_va
# (PRED_IMPL("thread_get_message", 2, thread_get_message, 0), pl-thread.c:6181)
"`thread_get_message(+Queue, ?Term)` (pl-thread.c)."
function pl_thread_get_message2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    return thread_get_message(ld, A1, A2, nothing, nothing) ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_get_message as pl_thread_get_message3_va
# (PRED_IMPL("thread_get_message", 3, thread_get_message, 0), pl-thread.c:6189)
"`thread_get_message(+Queue, ?Term, +Options)`: options `timeout(Secs)`, `deadline(Time)`, `signals(Bool or Secs)` (pl-thread.c)."
function pl_thread_get_message3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    ok, dlop, retry_every = process_deadline_options(ld, A3)
    return (ok && thread_get_message(ld, A1, A2, dlop, retry_every)) ? FTRUE : FFALSE
end

# PORT: pl-thread.c peek_message
# (pl-thread.c:5114-5143 at the pin: the foreign frame is opened and, as upstream, not closed on the true path)
"Unify `msg` with the first message of `queue` that unifies, leaving it in the queue; false when there is none (pl-thread.c)."
function peek_message(
    ld::PL_local_data{T}, queue::message_queue{T}, msg::term_t
)::Bool where {T}
    tmp = PL_new_term_ref(ld)
    key = getIndexOfTerm(ld, msg)
    fid = PL_open_foreign_frame(ld)

    msgp = queue.head

    while msgp !== nothing
        if key != 0 && msgp.key != 0 && key != msgp.key
            msgp = msgp.next
            continue
        end

        if !PL_recorded(ld, msgp.message::record{T}, tmp)
            return raiseStackOverflow(ld, GLOBAL_OVERFLOW) ? true : false
        end

        if PL_unify(ld, msg, tmp)
            return true
        elseif ld.exception_term != 0
            return false
        end

        PL_rewind_foreign_frame(ld, fid)
        msgp = msgp.next
    end

    return false
end

# PORT: pl-thread.c thread_peek_message as pl_thread_peek_message1_va
# (PRED_IMPL("thread_peek_message", 1, thread_peek_message_1, PL_FA_ISO), pl-thread.c:5454-5464)
# DIVERGES: a thread whose own queue is not made (`_own_queue`: R5) has nothing to peek at, so the call fails; upstream's queue of such a
# thread is an empty one.
"`thread_peek_message(?Term)`: look at the first message of the calling thread's own queue that unifies, without removing it (pl-thread.c)."
function pl_thread_peek_message1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    q = _thread_queue(ld)
    q === nothing && return FFALSE
    rc = false
    lock(q.mutex)                                       # simpleMutexLock(&LD->thread.messages.mutex)
    try
        rc = peek_message(ld, q, A1)
    finally
        unlock(q.mutex)
    end

    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_peek_message as pl_thread_peek_message2_va
# (PRED_IMPL("thread_peek_message", 2, thread_peek_message_2, 0), pl-thread.c:6200-6211)
"`thread_peek_message(+Queue, ?Term)` (pl-thread.c)."
function pl_thread_peek_message2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    q = get_message_queue(ld, A1)
    q === nothing && return FFALSE

    rc = false
    try
        rc = peek_message(ld, q, A2)
    finally
        release_message_queue(q)
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c message_queue_create as pl_message_queue_create1_va
# (PRED_IMPL("message_queue_create", 1, message_queue_create, 0), pl-thread.c:5753-5762)
"`message_queue_create(?Queue)`: make a message queue, named by the atom `Queue` or, when unbound, by a new blob (pl-thread.c)."
function pl_message_queue_create1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)

    PL_LOCK(gd, L_THREAD)
    rval = unlocked_message_queue_create(ld, A1, 0) !== nothing
    PL_UNLOCK(gd, L_THREAD)

    return rval ? FTRUE : FFALSE
end

# PORT: pl-thread.c message_queue_options
# (pl-thread.c:5764-5768 at the pin)
"The option table of message_queue_create/2: `alias(Atom)` and `max_size(Size)` (pl-thread.c)."
const message_queue_options = (
    PL_option_t(:alias, OPT_ATOM),
    PL_option_t(:max_size, OPT_SIZE)
)

# PORT: pl-thread.c message_queue_create as pl_message_queue_create2_va
# (PRED_IMPL("message_queue_create", 2, message_queue_create2, 0), pl-thread.c:5771-5793)
# DIVERGES: the options are the vector `PL_scan_options` returns (see there); `alias` is an atom or `nothing` (upstream: 0), `max_size` an
# `Int` or `nothing` (upstream: a `size_t`, 0).
"`message_queue_create(-Queue, +Options)`: options `alias(Atom)` and `max_size(Size)` (pl-thread.c)."
function pl_message_queue_create2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)

    vals = PL_scan_options(ld, A2, 0, "queue_option", message_queue_options)
    vals === nothing && return FFALSE
    alias = vals[1]
    max_size::Int = vals[2] === nothing ? 0 : vals[2]::Int

    if alias !== nothing
        if !PL_unify_atom(ld, A1, alias::T)
            return PL_error(ld, ERR_TYPE, mk_sym(T, :variable), A1) ? FTRUE : FFALSE
        end
    end

    PL_LOCK(gd, L_THREAD)
    q = unlocked_message_queue_create(ld, A1, max_size)
    PL_UNLOCK(gd, L_THREAD)

    return q !== nothing ? FTRUE : FFALSE
end

# PORT: pl-thread.c message_queue_destroy as pl_message_queue_destroy1_va
# (PRED_IMPL("message_queue_destroy", 1, message_queue_destroy, 0), pl-thread.c:5796-5832)
# DIVERGES: `PL_unregister_atom(q->id)` is left out (the kernel has no atom GC); the queue keeps its number in `gd.thread.queue_refs`
# (the payload of an anonymous queue's blob names it), so a destroyed anonymous queue is found, locked and refused as upstream's is.
"`message_queue_destroy(+Queue)`: delete the named or anonymous queue, waking its waiters, who find it destroyed (pl-thread.c)."
function pl_message_queue_destroy1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    ts = _query_gd(ld).thread

    q = get_message_queue(ld, A1)
    q === nothing && return FFALSE

    if q.type == QTYPE_THREAD
        release_message_queue(q)

        return if PL_error(
            ld, "", 0, "is a thread-queue", ERR_PERMISSION, mk_sym(T, :destroy),
            mk_sym(T, :message_queue), A1
        )
            FTRUE
        else
            FFALSE
        end
    end

    lock(ts.queueTable_mutex)                           # see markAtomsMessageQueues()
    try
        deleteHTable(ts.queue_table::QueueTable{T}, sym_key(q.id::T))
    finally
        unlock(ts.queueTable_mutex)
    end

    lock(q.gc_mutex)                                    # see markAtomsMessageQueues()
    try
        q.destroyed = true
    finally
        unlock(q.gc_mutex)
    end

    if q.waiting != 0
        cv_broadcast(q.cond_var)
    end
    if q.wait_for_drain != 0
        cv_broadcast(q.drain_var::Threads.Condition)
    end

    release_message_queue(q)

    return FTRUE
end

# ── THR-T7 (R10, second half): is_message_queue/1, message_queue_property/2, message_queue_set/2 (pl-thread.c at swipl-devel 18168e62) ──

# PORT: pl-thread.c is_message_queue as pl_is_message_queue1_va
# (PRED_IMPL("is_message_queue", 1, is_message_queue, 0), pl-thread.c:5835-5853)
# DIVERGES: a queue blob is found through `queue_of_blob` (upstream: `PL_get_blob` and `type == &message_queue_blob`, then `ref->queue`); a
# queue name is looked up in the queue table, its value the queue's number in `queue_refs`.
"`is_message_queue(@Term)`: true when `Term` names a message queue (a queue blob or the alias of a queue) that is not destroyed (pl-thread.c)."
function pl_is_message_queue1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    id = PL_get_atom(ld, PL__t0)
    id === nothing && return FFALSE

    q = queue_of_blob(gd, id)
    if q !== nothing
        return !q.destroyed ? FTRUE : FFALSE            # return (q && !q->destroyed)
    end

    qt = ts.queue_table
    if qt !== nothing                                    # queueTable && PL_get_atom(A1, &id)
        v = lookupHTable(qt, sym_key(id))                # lookupHTableWP(queueTable, id)
        if v != NULL_VALUE
            q2 = ts.queue_refs[Int(v)]::message_queue{T}
            return !q2.destroyed ? FTRUE : FFALSE
        end
    end

    return FFALSE
end

# ── message_queue_property/2 ─────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: pl-thread.c message_queue_alias_property
"`message_queue_property(Queue, alias(Name))`: the id of a named queue (pl-thread.c)."
function message_queue_alias_property(
    ld::PL_local_data{T}, q::message_queue{T}, prop::term_t
)::Bool where {T}
    if !q.anonymous
        return PL_unify_atomic(ld, prop, q.id::T)       # PL_unify_atom(prop, q->id)
    end
    return false
end

# PORT: pl-thread.c message_queue_size_property
"`message_queue_property(Queue, size(Size))`: the number of messages in the queue (pl-thread.c)."
function message_queue_size_property(
    ld::PL_local_data{T}, q::message_queue{T}, prop::term_t
)::Bool where {T}
    return PL_unify_integer(ld, prop, q.size)
end

# PORT: pl-thread.c message_queue_max_size_property
"`message_queue_property(Queue, max_size(Size))`: the capacity of a bounded queue (pl-thread.c)."
function message_queue_max_size_property(
    ld::PL_local_data{T}, q::message_queue{T}, prop::term_t
)::Bool where {T}
    ms = q.max_size
    if ms > 0
        return PL_unify_integer(ld, prop, ms)
    end
    return false
end

# PORT: pl-thread.c message_queue_waiting_property
"`message_queue_property(Queue, waiting(Count))`: the number of threads waiting on a queue that has some (pl-thread.c)."
function message_queue_waiting_property(
    ld::PL_local_data{T}, q::message_queue{T}, prop::term_t
)::Bool where {T}
    waiting = q.waiting
    if waiting > 0
        return PL_unify_integer(ld, prop, waiting)
    end
    return false
end

# PORT: pl-thread.c qprop_list
# DIVERGES: the functors' names only (arity 1 each, as upstream's FUNCTOR_alias1, FUNCTOR_size1, FUNCTOR_max_size1, FUNCTOR_waiting1); the
# function of entry `i` is the `i`-th of `message_queue_*_property`, called through `_queue_prop_call` (`tprop` is defined with the
# locale properties, after this file).
"The properties of a message queue, in upstream's order (pl-thread.c `qprop_list`)."
const qprop_list = (:alias, :size, :max_size, :waiting)

# ORIGINAL: the call `LDFUNCP(*state->p->function)(state->q, a1)` on the function number `fn` of `qprop_list`.
"Run the property function number `fn` of `qprop_list` on the queue `q` and the argument `arg`."
function _queue_prop_call(
    ld::PL_local_data{T}, fn::Int, q::message_queue{T}, arg::term_t
)::Bool where {T}
    fn == 1 && return message_queue_alias_property(ld, q, arg)
    fn == 2 && return message_queue_size_property(ld, q, arg)
    fn == 3 && return message_queue_max_size_property(ld, q, arg)
    return message_queue_waiting_property(ld, q, arg)
end

# PORT: pl-thread.c get_prop_def
# (pl-thread.c:8375-8397 at the pin)
# DIVERGES: returns `(status, index)`: status 1 (found, `index` the place of the property in `plist`), 0 (a variable) or -1 (the error is
# raised); upstream sets `*def` to the `tprop` entry. `plist` holds the names of the properties, each a functor of arity 1 (the lists of
# message queues and mutexes; upstream's `tprop` carries the function too, here `index` selects it). `expected` is the name of the property
# type for the error (`ATOM_mutex_property`, `ATOM_message_queue_property`). The locale properties have their twin in src/os/pl-locale.jl.
"Find the property `t` names in the list `plist`: `(1, index)`, `(0, 0)` for a variable, `(-1, 0)` after raising `domain_error` or `type_error` of `expected` (pl-thread.c `get_prop_def`)."
function get_prop_def(
    ld::PL_local_data{T}, t::term_t, expected::Symbol, plist::Tuple{Vararg{Symbol}}
)::Tuple{Int, Int} where {T}
    na = PL_get_name_arity(ld, t)                        # PL_get_functor(t, &f)
    if na !== nothing
        name, arity = na
        if arity == 1
            for i in 1:length(plist)
                if sym_key(name) == sym_key(mk_sym(T, plist[i]))
                    return (1, i)
                end
            end
        end
        PL_error(ld, ERR_DOMAIN, mk_sym(T, expected), t)
        return (-1, 0)
    end
    PL_is_variable(ld, t) && return (0, 0)
    PL_error(ld, ERR_TYPE, mk_sym(T, expected), t)
    return (-1, 0)
end

# ORIGINAL: `get_prop_def` on `qprop_list` and the type `message_queue_property`, the caller of message_queue_property/2 (the generic
# function above, since THR-T13; the name stays for this predicate's tests).
"Find the property `t` names in `qprop_list` (pl-thread.c `get_prop_def`)."
_queue_get_prop_def(ld::PL_local_data, t::term_t)::Tuple{Int, Int} =
    get_prop_def(ld, t, :message_queue_property, qprop_list)

# ORIGINAL: the state of `message_queue_property/2` (upstream `qprop_enum`) as one `Int`: `x` is the queue's number in `queue_refs`
# (0: none yet, or a queue that is not in `queue_refs`, found again through the first argument), `e` (the queues are enumerated) and
# `ep` (the properties are enumerated) are 0 or 1, `p` is the property index 1..4.
"Encode the state of `message_queue_property/2`."
_qpenc(x::Int, e::Int, ep::Int, p::Int)::Int = (((x * 2 + e) * 2 + ep) * 8) + p

# ORIGINAL: the inverse of `_qpenc`: `(x, e, ep, p)`.
"Decode the state of `message_queue_property/2`."
function _qpdec(c::Int)::NTuple{4, Int}
    p = c & 7
    c >>= 3
    ep = c & 1
    c >>= 1
    e = c & 1
    c >>= 1
    return (c, e, ep, p)
end

# ORIGINAL: `advanceTableEnum(state->e, NULL, &tv)` over the queue table: the number of the next live queue after `x`.
# DIVERGES: the queues come in the order of their creation (upstream: the order of the table's buckets, which no answer relies on);
# a queue is live when the table maps its id to its number (a destroyed queue was deleted from the table, a name made again has a new number).
"The number of the first queue after number `x` that is in the queue table, or 0."
function _next_queue(ts::thread_state{T}, x::Int)::Int where {T}
    qt = ts.queue_table
    qt === nothing && return 0
    refs = ts.queue_refs
    for s in (x + 1):length(refs)
        r = refs[s]
        if r !== nothing
            q = r::message_queue{T}
            if !q.destroyed && lookupHTable(qt, sym_key(q.id::T)) == UInt64(s)
                return s
            end
        end
    end
    return 0
end

# PORT: pl-thread.c advance_qstate
# DIVERGES: the state is `(x, e, ep, p)`, see `_qpenc`; returns `(more, x, p)`.
"Step the state of `message_queue_property/2` to the next property, then to the next queue (pl-thread.c)."
function advance_qstate(
    ts::thread_state{T}, x::Int, e::Int, ep::Int, p::Int
)::Tuple{Bool, Int, Int} where {T}
    if ep != 0
        p += 1
        if p <= length(qprop_list)
            return (true, x, p)
        end
        p = 1
    end
    if e != 0
        nx = _next_queue(ts, x)
        if nx != 0
            return (true, nx, p)
        end
    end
    return (false, x, p)
end

# PORT: pl-thread.c message_queue_property as pl_message_queue_property2_va
# (PRED_IMPL("message_queue_property", 2, message_property, PL_FA_NONDETERMINISTIC), pl-thread.c:5964-6085)
# DIVERGES: the retry state is an `Int` (`_qpenc`); there is no foreign state to free on a cut (`free_qstate`) and no table enumerator
# to free: the table is read by `_next_queue`. For a queue given as the first argument the state names it by its number in `queue_refs`
# (a queue that is not in `queue_refs`, a thread's own, is found again through the first argument on a redo). The control flow is
# upstream's.
"`message_queue_property(?Queue, ?Property)`, non-deterministic: `alias(Name)`, `size(N)`, `max_size(N)` and `waiting(N)` of one queue or of every queue (pl-thread.c)."
function pl_message_queue_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = _query_gd(ld).thread
    queue = PL__t0
    property = PL__t0 + 1
    ctl = PL_foreign_control(PL__ctx)
    x = 0
    e = 0
    ep = 0
    p = 1

    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, queue)
            ts.queue_table === nothing && return FFALSE          # if ( !queueTable ) return false
            st, pidx = _queue_get_prop_def(ld, property)
            if st == 1
                p = pidx
                e = 1
            elseif st == 0
                e = 1
                p = 1
                ep = 1
            else
                return FFALSE
            end
        else
            q0 = get_message_queue(ld, queue)
            q0 === nothing && return FFALSE
            release_message_queue(q0)                            # FIXME upstream: we need some form of locking!
            st, pidx = _queue_get_prop_def(ld, property)
            if st == 1
                p = pidx
            elseif st == 0
                p = 1
                ep = 1
            else
                return FFALSE
            end
            i = findfirst(r -> r === q0, ts.queue_refs)
            x = i === nothing ? 0 : i
        end
    elseif ctl == FRG_REDO
        x, e, ep, p = _qpdec(PL_foreign_context(PL__ctx))
    elseif ctl == FRG_CUTTED
        return FTRUE                                             # free_qstate(state): nothing is held
    else
        return FFALSE
    end

    # enumerate:
    if e != 0 && x == 0                                          # first time, enumerating queues
        x = _next_queue(ts, 0)
        x == 0 && return FFALSE
    end

    local q::message_queue{T}
    if x != 0
        r = ts.queue_refs[x]
        r === nothing && return FFALSE
        q = r::message_queue{T}
    else                                                         # a thread's queue: found again through `queue`
        qt = get_message_queue(ld, queue)
        qt === nothing && return FFALSE
        release_message_queue(qt)
        q = qt
    end

    a1 = PL_new_term_ref(ld)
    if ep == 0
        _PL_get_arg(ld, 1, property, a1)
    end

    while true
        if _queue_prop_call(ld, p, q, a1)
            if ep != 0
                PL_unify_functor(ld, property, mk_sym(T, qprop_list[p]), 1) || return FFALSE
                a = PL_new_term_ref(ld)
                _PL_get_arg(ld, 1, property, a)                  # PL_unify_term(property, PL_FUNCTOR, f, PL_TERM, a1)
                PL_unify(ld, a, a1) || return FFALSE
            end
            if e != 0
                unify_queue(ld, queue, q) || return FFALSE
            end

            more, x, p = advance_qstate(ts, x, e, ep, p)
            if more
                return PL_retry(_qpenc(x, e, ep, p))             # ForeignRedoPtr(state)
            end
            return FTRUE
        end

        more, x, p = advance_qstate(ts, x, e, ep, p)
        more || return FFALSE                                    # error:
        if e != 0
            q = ts.queue_refs[x]::message_queue{T}
        end
    end
end

# PORT: pl-thread.c message_queue_set as pl_message_queue_set2_va
# (PRED_IMPL("message_queue_set", 2, message_queue_set, 0), pl-thread.c:6088-6132)
# DIVERGES: a queue made without a bound has no drain condition (`init_message_queue!`); giving it a bound makes one, where upstream's
# zeroed `drain_var` already works as a condition variable for the writers that then wait for room.
"`message_queue_set(+Queue, +Property)`: `max_size(Size)` changes the capacity of the queue and wakes the writers waiting for room (pl-thread.c)."
function pl_message_queue_set2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    q = get_message_queue(ld, A1)
    q === nothing && return FFALSE

    na = PL_get_name_arity(ld, A2)
    if na !== nothing && na[2] == 1
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, A2, a)
        if sym_key(na[1]) == sym_key(mk_sym(T, :max_size))
            mx = PL_get_size_ex(ld, a)
            if mx !== nothing
                omax = q.max_size

                q.max_size = mx
                if mx != 0 && q.drain_var === nothing        # DIVERGES: upstream's zeroed `drain_var` is a usable condition
                    q.drain_var = Threads.Condition(q.mutex)
                end

                if mx > omax && q.wait_for_drain != 0
                    cv_signal(q.drain_var::Threads.Condition)    # Queue drained. wakeup writers
                end

                rc = true
            else
                rc = false
            end
        else
            rc = PL_domain_error(ld, "message_queue_property", A2)
        end
    else
        rc = PL_type_error(ld, "compound", A2)
    end

    release_message_queue(q)

    return rc ? FTRUE : FFALSE
end

# ── THR-T8 (R5, first half): thread creation and start (pl-thread.c at swipl-devel 18168e62) ─────────────────────────────────────
# DIVERGES (for the block; audit D-1271, decision R5 (a)): a Prolog thread is a `Threads.@spawn` task, not a `pthread_t`: the task may move
# between OS threads, so `tid`, the affinity and `ThreadCPUTime` of another thread are not the OS thread's. `affinity` and `c_stack` are read
# by `thread_create/3` and not applied (`set_affinity`, `pthread_attr_setstacksize` are not applied to a Julia task). Daemons and CI run
# with `-t >= 4`. A later change to an adopted pthread is behind `start_thread` only. Left out of the block, with what each waits for: the thread
# events (`PLEV_THREAD_START`, `PLEV_THREAD_EXIT`, `PLEV_THIS_THREAD_EXIT`, the `at_exit` hook: the kernel's event table has no thread
# events, src/pl-event.jl), `releaseReservedAtoms` (atom GC), `freeStacks`, the profiler,
# `blockSignal`, `CStackSize`, `set_os_thread_name`, `update_debug_mode_from_class`, and the creator link (`creator`, `creator_seq_id`,
# `joined_by_creator`: the members of the thread's local data are THR-T9's).

# PORT: pl-thread.c make_thread_options
# (pl-thread.c:2125-2136 at the pin)
"The option table of thread_create/3: alias, debug, detached, stack_limit, c_stack, at_exit, inherit_from, affinity, queue_max_size, class (pl-thread.c)."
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
# (pl-thread.c:2147-2174 at the pin)
# DIVERGES: the database and the thread's local data are arguments (`GET_LD`, `GD`); `ex` is 0 for upstream's `ex == 0` (no exception);
# `rc` is a `Bool`. A thread-exit ball is recorded without its `unwind(thread_exit(...))` wrapper, as upstream records it.
"Record how the thread `info` ended: SUCCEEDED, FAILED, EXCEPTION, or EXITED with the `thread_exit/1` term kept as its return value (pl-thread.c)."
function set_thread_completion(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::PL_thread_info{T}, rc::Bool, ex::Int
)::Nothing where {T}
    PL_LOCK(gd, L_THREAD)
    if rc
        info.status = PL_THREAD_SUCCEEDED
    elseif ex != 0
        if info.detached
            info.return_value = nothing
            info.status = PL_THREAD_EXCEPTION
        else
            inner = PL_new_term_ref(ld)
            if classify_exception(ld, ex) == EXCEPT_THREAD_EXIT &&
                _PL_get_arg(ld, 1, ex, inner) &&        # get rid of unwind()
                _PL_get_arg(ld, 1, inner, inner)        # get rid of thread_exit()
                info.return_value = PL_record(ld, inner)
                info.status = PL_THREAD_EXITED
            else
                info.return_value = PL_record(ld, ex)
                info.status = PL_THREAD_EXCEPTION
            end
        end
    else
        info.status = PL_THREAD_FAILED
    end
    PL_UNLOCK(gd, L_THREAD)
    return nothing
end

# PORT: pl-thread.c destroy_thread_message_queue
# (pl-thread.c:5180-5199 at the pin)
# DIVERGES: the synchronisation fold (see `init_message_queue!`); the loop yields to the task between rounds, so a waiter on the same
# OS thread can leave the queue.
"Destroy the input queue of a thread, waking every thread that waits on it until none is left (pl-thread.c)."
function destroy_thread_message_queue!(q::message_queue)::Nothing
    q.initialized || return nothing
    done = false
    while !done
        lock(q.mutex)                                   # simpleMutexLock(&q->mutex)
        try
            q.destroyed = true
            if q.waiting != 0 || q.wait_for_drain != 0
                q.waiting != 0 && cv_broadcast(q.cond_var)
                q.wait_for_drain != 0 && cv_broadcast(q.drain_var::Threads.Condition)
            else
                done = true
            end
        finally
            unlock(q.mutex)                             # simpleMutexUnlock(&q->mutex)
        end
        done || yield()
    end
    destroy_message_queue!(q)
    return nothing
end

# PORT: pl-thread.c freePrologThread
# (pl-thread.c:723-868 at the pin)
# DIVERGES: a function of the database `gd` and the thread's local data `ld`; `after_fork` and the `acknowledge` branch (exit requested by
# `exitPrologThreads`, THR-T9) are left out, as are `threads_ready`, the exit hooks (`in_exit_hooks` is set around nothing: the thread
# events are not in the kernel), `releaseReservedAtoms`, `freeStacks`, `freePrologLocalData`,
# the CPU time (`ThreadCPUTime`: R5 (a)) and the `joined_by_creator` test; the user mutexes the thread holds stay locked by it, as at the pin (no `mutex_unlock_all` here; THR-T12); the local data is dropped by the record. `ld.thread.info = NULL`
# stays: `ld.thread_info` has a record type. The slot of the calling task is restored last.
"End the thread whose local data is `ld`: status EXITED when still RUNNING, its own queue destroyed, the record freed when detached (pl-thread.c)."
function freePrologThread!(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    old_ld = GET_LD(gd)                                 # GET_LD; old_ld = LD
    TLD_set_LD(ld)
    info = ld.thread_info

    PL_LOCK(gd, L_THREAD)
    if info.status == PL_THREAD_RUNNING
        info.status = PL_THREAD_EXITED                  # foreign pthread_exit()
    end
    PL_UNLOCK(gd, L_THREAD)

    info.in_exit_hooks = true                           # callEventHook(PLEV_THIS_THREAD_EXIT / PLEV_THREAD_EXIT): none in the kernel
    info.in_exit_hooks = false

    cleanupLocalDefinitions(gd, ld)                     # cleanupLocalDefinitions(ld) (THR-T14)
    freeThreadSignals(ld)                               # freeThreadSignals(ld)
    free_thread_wait(ld)                                # free_thread_wait(ld) (upstream: freePrologLocalData; THR-T16)

    PL_LOCK(gd, L_THREAD)
    gd.statistics_threads_finished += 1                 # GD->statistics.threads_finished++
    @assert gd.statistics_threads_created - gd.statistics_threads_finished >= 1
    q = ld.thread_messages
    q === nothing || destroy_thread_message_queue!(q::message_queue{T})
    info.thread_data = nothing                          # avoid a loop
    info.has_tid = false                                # needed?
    PL_UNLOCK(gd, L_THREAD)

    info.detached && free_thread_info(gd, info)         # if ( info->detached || acknowledge ) free_thread_info(info)

    TLD_set_LD(old_ld)
    return nothing
end

# PORT: pl-thread.c start_thread
# (pl-thread.c:2176-2260 at the pin)
# DIVERGES: the body of the task `pl_thread_create3_va` spawns, a function of the database `gd` and the record `info` (upstream: the start
# routine of the pthread, `pthread_cleanup_push(free_prolog_thread, ...)` is the `finally`). `$thread_init/0` is called when the system module
# has a visible procedure of that name (upstream calls it always: its boot text defines it; the kernel's boot text may not be loaded, and
# `callProlog` resolves by name, so no `GD->procedures` slot is needed). The query runs with a foreign frame of its own. With no `exit_requested`
# member the abnormal-completion message of a detached thread is always printed. The member names of the message are the atoms
# upstream's `PL_FUNCTOR_CHARS` makes.
"The start routine of a thread: attach, run `\$thread_init/0` and the goal, record the completion, free the thread (pl-thread.c)."
function start_thread(gd::PL_global_data{T}, info::PL_thread_info{T})::Bool where {T}
    @assert info.goal !== nothing                       # assert(info->goal)
    set_system_thread_id(info)                          # early to get exit code ok
    initialise_thread(info) || return false
    ld = info.thread_data::PL_local_data{T}
    try
        PL_LOCK(gd, L_THREAD)
        info.status = PL_THREAD_RUNNING
        PL_UNLOCK(gd, L_THREAD)

        PL_open_foreign_frame(ld)
        goal = PL_new_term_ref(ld)
        ex = Ref(0)
        rval = true
        initname = mk_sym(T, Symbol("\$thread_init"))
        if visibleProcedure(gd, initname, 0, MODULE_system(gd)) !== nothing
            PL_put_atom(ld, goal, initname)
            rval = callProlog(
                gd, ld, MODULE_system(gd).index, goal, PL_Q_CATCH_EXCEPTION, ex
            )
        end

        if rval
            if !PL_recorded(ld, info.goal::record{T}, goal)
                rval = raiseStackOverflow(ld, GLOBAL_OVERFLOW)
                ex[] = ld.exception_term
            else
                rval = callProlog(
                    gd, ld, info.module_, goal,
                    PL_Q_CATCH_EXCEPTION | PL_Q_EXCEPT_THREAD_EXIT, ex
                )
            end
        end

        if !rval && info.detached
            fid2 = PL_open_foreign_frame(ld)
            if ex[] != 0
                msg = _message_term(
                    ld, :abnormal_thread_completion, goal,
                    _message_term(ld, :exception, ex[])
                )
            else
                msg = _message_term(
                    ld, :abnormal_thread_completion, goal, _err_atom(ld, mk_sym(T, :fail))
                )
            end
            printMessage(ld, :warning, msg)             # the thread is dead anyway: a failure is cleared
            PL_close_foreign_frame(ld, fid2)
        end

        set_thread_completion(gd, ld, info, rval, ex[])
    finally
        freePrologThread!(gd, ld)                       # pthread_cleanup_pop(1)
    end
    return true
end

# PORT: pl-thread.c pl_thread_create as pl_thread_create3_va
# (pl-thread.c:2396-2570 at the pin; the table line is `FRG("thread_create", 3, pl_thread_create, META|ISO)`, pl-ext.c:183, with the meta spec `0?+`, pl-ext.c:409)
# DIVERGES: R5 (a) (see the header of the block): the thread is `Threads.@spawn start_thread(gd, info)` and `pthread_create`'s failure
# branch (`ERR_SYSCALL`) cannot occur. The values of `PL_scan_options` are a vector (`nothing`: the option is not given; upstream's defaults
# are applied here: `debug` 2, `detached` false, `class` `user`). `at_exit` must be callable but is not registered (the thread events). The
# main thread's local data is not in the record (`PL_thread_info`): `inherit_from(main)` from the main thread inherits from the calling local
# data, and from another thread it does too (upstream: the main thread's `PL_local_data`). `stack_limit(Size)` is kept in the record; with none
# the new local data copies the calling thread's `stacks_limit` (upstream sets `info->stack_limit` to it: the record's unit is bytes, the local
# data's positions). The thread handle blob (`create_thread_handle`) is not made: `unify_thread_id` gives the alias, else the id. The context
# module is `PL_context()`, an index (see `PL_strip_module`).
"`thread_create(:Goal, -Id, +Options)`: create a thread running `Goal` in a task of its own; options alias, debug, detached, stack_limit, c_stack, at_exit, inherit_from, affinity, queue_max_size, class (pl-thread.c)."
function pl_thread_create3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)
    ldold = ld

    if !PL_is_callable(ld, A1)
        return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), A1) ? FTRUE : FFALSE
    end

    if !gd.thread_enabled || gd.halt_cleaning != CLN_NORMAL
        return if PL_error(
            ld, "", 0, "threading disabled", ERR_PERMISSION, mk_sym(T, :create),
            mk_sym(T, :thread), A1
        )
            FTRUE
        else
            FFALSE
        end
    end

    info = alloc_thread(gd)                             # alloc_thread cannot fail: the table grows
    ldnew = info.thread_data::PL_local_data{T}
    ldnew.GD = gd

    vals = PL_scan_options(ld, A3, 0, "thread_option", make_thread_options)
    if vals === nothing
        free_thread_info(gd, info)
        return FFALSE
    end
    alias = vals[1]
    debug = vals[2]                                     # nothing: upstream's 2
    detached = vals[3] === true
    stack = vals[4] === nothing ? 0 : vals[4]::Int
    at_exit = vals[6]
    inherit_from = vals[7]
    queue_max = vals[9] === nothing ? 0 : vals[9]::Int
    class = vals[10]

    info.detached = detached
    if at_exit !== nothing && !PL_is_callable(ld, at_exit::Int)
        free_thread_info(gd, info)
        return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), at_exit::Int) ? FTRUE : FFALSE
    end
    attr = PL_thread_attr()
    attr.max_queue_size = queue_max
    if inherit_from !== nothing
        oinfo = get_thread(ld, inherit_from::Int, true)
        if oinfo === nothing
            free_thread_info(gd, info)
            return FFALSE
        end
        od = oinfo.thread_data
        od === nothing || (ldold = od::PL_local_data{T})  # the main thread holds no local data: the caller's is used
    else
        attr.flags |= PL_THREAD_CUR_STREAMS
    end
    info.debug = debug === nothing ? ldold.thread_info.debug : debug::Bool

    if !PL_is_variable(ld, A2)
        idname = PL_get_atom(ld, A2)
        if !(
            idname !== nothing && alias !== nothing && sym_key(idname) == sym_key(alias::T)
        )
            free_thread_info(gd, info)
            return if PL_error(ld, "thread_create", 3, "", ERR_UNINSTANTIATION, 2, A2)
                FTRUE
            else
                FFALSE
            end
        end
    end

    if stack != 0
        info.stack_limit = stack
    else
        ldnew.stacks_limit = ldold.stacks_limit
    end

    if alias !== nothing
        if !aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias::T)
            free_thread_info(gd, info)
            return FFALSE
        end
    end
    if !unify_thread_id(ld, A2, info)
        free_thread_info(gd, info)
        if PL_exception(ld, 0) == 0
            return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, A2) ? FTRUE : FFALSE   # PL_uninstantiation_error(id)
        end
        return FFALSE
    end

    info.goal = PL_record(ld, A1)
    info.module_ = if ld.environment_frame != 0
        contextModule(gd, ld, ld.environment_frame)    # PL_context()
    else
        MODULE_user(gd).index    # PL_context()
    end    # PL_context()
    copy_local_data!(ldnew, ldold, attr)
    info.class = class === nothing ? :user : Symbol(sym_text(class::T))

    PL_LOCK(gd, L_THREAD)
    info.status = PL_THREAD_CREATED
    info.tid = Threads.@spawn start_thread(gd, info)    # pthread_create(&info->tid, &pattr, start_thread, info)
    PL_UNLOCK(gd, L_THREAD)
    info.open_count = 1

    return FTRUE
end

# ── THR-T9 (R5, second half): join, detach, exit and the end of the threads (pl-thread.c at swipl-devel 18168e62) ──────────────────
# DIVERGES (for the block; audit D-1271, decision R5 (a)): the thread is a Julia task (`info.tid`), so a join waits for the task to end
# (`pthread_join_interruptible`) and a detach marks the record: a task has no `pthread_detach`. The creator link (`creator`,
# `creator_seq_id`, `joined_by_creator`) and the thread statistics are not members of the record or the local data: a join adds nothing to
# `child_cputime` and `child_inferences`. `thread_exit/1` is `pl_thread_exit1_va` (above): THR-T8's `start_thread` opens the goal with
# `PL_Q_EXCEPT_THREAD_EXIT`, so the ball reaches `set_thread_completion` and the join answers `exited(Term)`.

# PORT: pl-thread.c unify_thread_status
# (pl-thread.c:2698-2765 at the pin; `unify_engine_status` :2690-2696)
# DIVERGES: the database is the engine's; the terms are built from term references (`_message_term`) where upstream uses `PL_unify_term`. The
# records `return_value` are read as `PL_recorded` does.
"Unify `status` with the status `stat` of the thread `info`: `running`, `suspended` (an engine not entered), `exited(T)`, `true`, `false`, `exception(T)` (pl-thread.c)."
function unify_thread_status(
    ld::PL_local_data{T}, status::term_t, info::PL_thread_info{T}, stat::Int, lock::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    if stat == PL_THREAD_CREATED || stat == PL_THREAD_RUNNING
        rc = false
        if info.is_engine
            lock && PL_LOCK(gd, L_THREAD)
            if !info.has_tid
                rc = PL_unify_atom(ld, status, mk_sym(T, :suspended))   # unify_engine_status
            end
            lock && PL_UNLOCK(gd, L_THREAD)
        end
        return rc || PL_unify_atom(ld, status, mk_sym(T, :running))
    elseif stat == PL_THREAD_EXITED || stat == PL_THREAD_EXCEPTION
        tmp = PL_new_term_ref(ld)
        rc = true
        lock && PL_LOCK(gd, L_THREAD)
        rv = info.return_value
        if rv !== nothing
            rc = PL_recorded(ld, rv, tmp)
        end
        lock && PL_UNLOCK(gd, L_THREAD)
        rc || return raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        m = _message_term(ld, stat == PL_THREAD_EXITED ? :exited : :exception, tmp)
        return PL_unify(ld, status, m)
    elseif stat == PL_THREAD_SUCCEEDED
        return PL_unify_atom(ld, status, mk_sym(T, Symbol("true")))
    elseif stat == PL_THREAD_FAILED
        return PL_unify_atom(ld, status, mk_sym(T, Symbol("false")))
    elseif stat == PL_THREAD_NOMEM
        v = PL_new_term_ref(ld)
        m = _message_term(
            ld, :exception,
            _message_term(
                ld, :error,
                _message_term(ld, :resource_error, _err_atom(ld, mk_sym(T, :memory))), v
            )
        )
        return PL_unify(ld, status, m)
    end
    return false                                        # default: can happen in current_thread/2
end

# PORT: pl-thread.c pthread_join_interruptible
# (pl-thread.c:2888-2910 at the pin)
# DIVERGES: the thread is a `Task`: the wait is `timedwait` on `istaskdone` in slices of 250 ms (upstream: `pthread_timedjoin_np` in
# slices), the signals handled between slices. Returns 0 (joined) or `EINTR` where a signal handler failed or raised. A task that ended with
# a Julia error counts as joined: the status is the one `freePrologThread!` left.
"Wait for the task `task` of a thread to end, handling the signals every 250 ms; 0 when it ended, `EINTR` when a signal handler failed (pl-thread.c)."
function pthread_join_interruptible(ld::PL_local_data{T}, task::Task)::Int where {T}
    while true
        if timedwait(() -> istaskdone(task), 0.25; pollint=0.01) === :timed_out
            PL_handle_signals(ld) < 0 && return Int(Libc.EINTR)
        else
            return 0
        end
    end
end

# PORT: pl-thread.c thread_join as pl_thread_join2_va
# (PRED_IMPL("thread_join", 2, thread_join, 0), pl-thread.c:2913-2986 at the pin)
# DIVERGES: the `COMPARE_AND_SWAP_INT`s on `joining_by` and `status` are made under L_THREAD (the members are plain). The main thread has
# no task (`tid` is `nothing`): a join of it raises the permission error "Cannot join the main thread" (upstream waits for the end of the
# process). The `ESRCH` and system-call branches of `pthread_join` cannot occur. `joined_by_creator` adds nothing to `child_cputime` and
# `child_inferences` (see the header of the block). "already joined" is an existence error without the message text.
"`thread_join(+Id, -Status)`: wait for the thread `Id` to end, unify its status and free it; thread_join/1's C part (pl-thread.c)."
function pl_thread_join2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)

    PL_LOCK(gd, L_THREAD)
    info = get_thread(ld, A1, true)
    if info === nothing
        PL_UNLOCK(gd, L_THREAD)
        return FFALSE
    end

    if info === ld.thread_info || info.detached || info.joining_by != 0 ||
        info.tid === nothing
        PL_UNLOCK(gd, L_THREAD)
        msg = if info.joining_by != 0
            "Already being joined"
        elseif info.detached
            "Cannot join detached thread"
        elseif info === ld.thread_info
            "Cannot join self"
        else
            "Cannot join the main thread"
        end
        return if PL_error(
            ld, "thread_join", 2, msg, ERR_PERMISSION, mk_sym(T, :join), mk_sym(T, :thread),
            A1
        )
            FTRUE
        else
            FFALSE
        end
    end
    info.joining_by = PL_thread_self(ld)                # COMPARE_AND_SWAP_INT(&info->joining_by, 0, PL_thread_self())
    PL_UNLOCK(gd, L_THREAD)

    rc = pthread_join_interruptible(ld, info.tid::Task)
    if rc != 0
        info.joining_by = 0
        return FFALSE                                   # case EINTR
    end

    status = info.status
    PL_LOCK(gd, L_THREAD)
    ok = !THREAD_STATUS_INVALID(status) && info.status == status
    ok && (info.status = PL_THREAD_JOINED)              # COMPARE_AND_SWAP_INT(&info->status, status, PL_THREAD_JOINED)
    PL_UNLOCK(gd, L_THREAD)
    if ok
        rval = unify_thread_status(ld, A2, info, status, false)
        info.joining_by = 0
        free_thread_info(gd, info)
    else
        info.joining_by = 0                             # Cannot happen anymore (I think)
        rval = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), A1)
    end
    return rval ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_detach as pl_thread_detach1_va
# (PRED_IMPL("thread_detach", 1, thread_detach, PL_FA_ISO), pl-thread.c:2989-3025 at the pin)
# DIVERGES: a task needs no `pthread_detach`: it never fails, so upstream's `ESRCH` branch (`release`, the record of a thread whose pthread is
# gone) is not taken. The detached record is freed by `freePrologThread!` when the thread ends, as upstream's. The atom reference
# (`PL_register_atom`) is not made.
"`thread_detach(+Id)`: the record of the thread is freed when it ends; it can no longer be joined (pl-thread.c)."
function pl_thread_detach1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)

    PL_LOCK(gd, L_THREAD)
    info = get_thread(ld, A1, true)
    if info === nothing
        PL_UNLOCK(gd, L_THREAD)
        return FFALSE
    end

    if !info.detached
        if info.joining_by != 0
            PL_UNLOCK(gd, L_THREAD)
            return if PL_error(
                ld, "", 0, "Thread is being joined", ERR_PERMISSION, mk_sym(T, :detach),
                mk_sym(T, :thread), A1
            )
                FTRUE
            else
                FFALSE
            end
        end
        info.detached = true                            # pthread_detach(info->tid) succeeded
    end
    PL_UNLOCK(gd, L_THREAD)
    return FTRUE
end

# PORT: pl-thread.c exitPrologThreads
# (pl-thread.c:1161-1380 at the pin)
# DIVERGES: a function of the database and the calling thread's local data. Only the first loop's finished-thread arm is ported: a thread
# that is still RUNNING cannot be asked to end (`exit_requested`, `info->cancel` and `PL_thread_raise(i, SIG_PLHALT)` are the signal
# rows of R6), so `canceled` stays 0 and neither the wait for the acknowledgements (`sem_canceled`, `halt_grace_time`) nor the report
# `threads_not_died` is written: they follow the signal rows. `threads_ready` has no member: the main thread's record marks the table as
# made (`initPrologThreads!`). The join of a thread with `joining_by` set by someone else waits for its task, whose Julia error
# is not rethrown; `pthread_join` cannot fail. The main thread holds no local data in its record and is not visited.
"Wait for the threads that have set their completion status and are not yet freed; the running ones are not asked to end (pl-thread.c)."
function exitPrologThreads!(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    ts = gd.thread
    me = PL_thread_self(ld)

    for i in 1:ts.highest_id
        info = ts.infos[i]
        if info !== nothing && info.thread_data !== nothing && i != me
            st = info.status
            if st == PL_THREAD_FAILED || st == PL_THREAD_EXITED || st == PL_THREAD_EXCEPTION
                PL_LOCK(gd, L_THREAD)
                cas_failed = info.joining_by != 0
                cas_failed || (info.joining_by = me)    # COMPARE_AND_SWAP_INT(&info->joining_by, 0, me)
                PL_UNLOCK(gd, L_THREAD)
                if cas_failed && info.tid !== nothing
                    try
                        wait(info.tid::Task)            # pthread_join(info->tid, &r)
                    catch
                    end
                end
            end
        end
    end
    return true
end

# ── THR-T10 (R6, first half): thread_signal/2 and the thread-signal queue (pl-thread.c at swipl-devel 18168e62) ─────────────────────
# DIVERGES (for the block; audit D-1271, decision R6 (b)): a signal is a bit of `ld.gc.sig_pending` (bit `sig - SIG_PROLOG_OFFSET`, see
# `handleSignals`) raised by `raiseGcSignal!` (upstream `raiseSignal`, pl-wam.c), and no OS signal reaches a Task: the `pthread_kill`
# branch of `alertThread` and the OS signals (numbers below `SIG_PROLOG_OFFSET`) are not delivered, `PL_thread_raise` answers false for them.
# The mask is a plain word (upstream: `ATOMIC_OR`/`ATOMIC_AND`); an owner clearing a bit while another task raises one can lose the raise
# until the mask is an atomic field. The polls that call `handleSignals` between inferences are src/pl-wam.jl's (`depart_alerted`, `I_FREDO`, the clause
# retry; THR-T11 adds the inference counter's safepoint, `inference_safepoint`). The main thread's record holds no local data (`PL_thread_info` DIVERGES (2)), so the local data of
# a target is the record's, or the caller's when the target is the caller itself (`_thread_ld`).

# PORT: pl-thread.c is_alive
"Is the thread status one of a thread that is created or running (pl-thread.c `is_alive`)?"
is_alive(status::Int)::Bool = status == PL_THREAD_CREATED || status == PL_THREAD_RUNNING

# ORIGINAL: the local data of the thread of `info` (upstream: `info->thread_data`): the record's, else `ld` when `info` is the record of
# the caller's own thread (the main thread's record holds none); `nothing` otherwise.
function _thread_ld(
    ld::PL_local_data{T}, info::PL_thread_info{T}
)::Union{Nothing, PL_local_data{T}} where {T}
    tld = info.thread_data
    tld isa PL_local_data{T} && return tld
    return info.pl_tid == PL_thread_self(ld) ? ld : nothing
end

# PORT: pl-thread.c PL_thread_raise
# (pl-thread.c:1896-1938 at the pin)
# DIVERGES: the caller's local data is an argument; no `acquire_ldata`/`release_ldata` (the Julia GC keeps the target's data), no
# `LD_MAGIC` test (a freed record has no `thread_data`). The signal is `raiseGcSignal!`'s (see the block's header): a number outside
# `SIG_PROLOG_OFFSET`..`MAXSIGNAL` is refused with false, where upstream's `raiseSignal` takes every number from 1 to `MAXSIGNAL`.
# `alertThread` answers -1 (C's `true`) when no waiter was alerted, so `!= 0` is upstream's `!= false`.
"Raise the signal `sig` in the thread `tid` and wake it when it waits; false when there is no such thread or signal (pl-thread.c)."
function PL_thread_raise(ld::PL_local_data{T}, tid::Int, sig::Int)::Bool where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    if tid >= 1 && tid <= ts.highest_id                 # if ( tid >= 1 && tid <= GD->thread.highest_id )
        info = ts.infos[tid]
        if info !== nothing && info.status != PL_THREAD_UNUSED &&
            info.status != PL_THREAD_RESERVED
            tld = _thread_ld(ld, info)
            tld === nothing && return false            # ld = info->thread_data; ld && ...
            return sig >= SIG_PROLOG_OFFSET && sig <= MAXSIGNAL &&
                   raiseGcSignal!(tld, sig) &&
                   alertThread(gd, tld) != 0
        else
            return false
        end
    end
    return false
end

# PORT: pl-thread.c thread_signal as pl_thread_signal2_va
# (PRED_IMPL("thread_signal", 2, thread_signal, META|PL_FA_ISO), pl-thread.c:3644-3731 at the pin)
# DIVERGES: the integer branch (an OS signal number below `SIG_ATOM_GC`) reaches `PL_thread_raise`, which refuses it (block header); upstream
# goes on with `info` unset when `get_thread` failed and answers true after an existence error: here both return false with the error
# raised. A target that is the main thread, signalled from another thread, has no reachable local data (`_thread_ld`): a named refusal.
"`thread_signal(+Thread, :Goal)`: queue `Goal` to run in `Thread` at its next signal check (pl-thread.c)."
function pl_thread_signal2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)

    thread = A1
    goal = PL_new_term_ref(ld)
    ok, m = PL_strip_module(gd, ld, A2, 0, goal)        # PL_strip_module(goal, &m, goal)
    ok || return FFALSE

    sig = PL_get_integer(ld, goal)
    if sig !== nothing                                  # if ( PL_get_integer(goal, &sig) )
        if sig >= 1 && sig < SIG_ATOM_GC
            PL_LOCK(gd, L_THREAD)
            info = get_thread(ld, thread, true)
            if info === nothing
                PL_UNLOCK(gd, L_THREAD)
                return FFALSE
            end
            if !is_alive(info.status)
                PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
                PL_UNLOCK(gd, L_THREAD)
                return FFALSE
            end
            PL_thread_raise(ld, info.pl_tid, sig)
            PL_UNLOCK(gd, L_THREAD)
            return FTRUE
        else
            return PL_domain_error(ld, "signal", goal) ? FTRUE : FFALSE
        end
    end

    sg = thread_sig{T}(nothing, m, PL_record(ld, goal), false)  # allocHeapOrHalt; sg->goal = PL_record(goal)

    PL_LOCK(gd, L_THREAD)
    rc = true
    info = get_thread(ld, thread, true)
    if info === nothing
        rc = false
    elseif !is_alive(info.status)
        rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
    end

    if rc
        tld = _thread_ld(ld, info::PL_thread_info{T})   # ld = info->thread_data
        if tld === nothing
            PL_UNLOCK(gd, L_THREAD)
            throw(
                NotPortedError{T}(
                    mk_sym(T, :thread_signal),
                    "thread_signal/2 to the main thread from another thread (its record holds no local data)",
                    "THR-T11 (the engine of the main thread in its record)"
                )
            )
        end
        if tld.thread_sig_head === nothing              # if ( !ld->thread.sig_head )
            tld.thread_sig_head = sg
            tld.thread_sig_tail = sg
        else
            (tld.thread_sig_tail::thread_sig{T}).next = sg
            tld.thread_sig_tail = sg
        end
        sg = nothing
        raiseGcSignal!(tld, SIG_THREAD_SIGNAL)          # raiseSignal(ld, SIG_THREAD_SIGNAL)
        if (info::PL_thread_info{T}).has_tid && alertThread(gd, tld) == 0
            rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
        end
    end

    if sg !== nothing
        PL_erase(sg.goal::record{T})                    # PL_erase(sg->goal); freeHeap(sg)
    end
    PL_UNLOCK(gd, L_THREAD)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c updatePendingThreadSignals
# DIVERGES: the local data is an argument. Its caller (pl-wam.c:1984, the run loop) is not in this lineage's loop yet: THR-T11.
"Raise `SIG_THREAD_SIGNAL` again when the queue holds a signal that is not blocked (pl-thread.c)."
function updatePendingThreadSignals(ld::PL_local_data)::Nothing
    sg = ld.thread_sig_head
    while sg !== nothing                                # for(sg=LD->thread.sig_head; sg; sg=sg->next)
        if !sg.blocked
            raiseGcSignal!(ld, SIG_THREAD_SIGNAL)
            break
        end
        sg = sg.next
    end
    return nothing
end

# PORT: pl-thread.c siglist
"The list `sig_pending/1` and `sig_remove/2` build: the list, its tail, a head and a goal reference, and the module of the list (pl-thread.c `struct siglist`)."
mutable struct siglist
    list::term_t
    tail::term_t
    head::term_t
    goal::term_t
    m::Int                                              # Module m (0: none yet)
end
siglist() = siglist(0, 0, 0, 0, 0)

# PORT: pl-thread.c append_signal
# DIVERGES: the database and the local data are arguments; the module is an index.
"Append the goal of the queued signal `sg` to the list `sl` builds, `Module:Goal` when its module is not the list's (pl-thread.c)."
function append_signal(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sg::thread_sig{T}, sl::siglist
)::Bool where {T}
    if sl.tail == 0                                     # if ( !sl->tail )
        sl.tail = PL_copy_term_ref(ld, sl.list)
        sl.head = PL_new_term_ref(ld)
        sl.goal = PL_new_term_ref(ld)
        ok, m = PL_strip_module(gd, ld, sl.tail, sl.m, sl.tail)
        ok || return false
        sl.m = m
    end

    if sg.module_ == sl.m
        return PL_unify_list(ld, sl.tail, sl.head, sl.tail) &&
               PL_recorded(ld, sg.goal::record{T}, sl.goal) &&
               PL_unify(ld, sl.goal, sl.head)
    else
        return PL_put_atom(ld, sl.head, gd.modules[sg.module_].atom) &&
               PL_recorded(ld, sg.goal::record{T}, sl.goal) &&
               PL_cons_functor(ld, sl.goal, FUNCTOR_colon2, sl.head, sl.goal) &&
               PL_unify_list(ld, sl.tail, sl.head, sl.tail) &&
               PL_unify(ld, sl.goal, sl.head)
    end
end

# PORT: pl-thread.c close_signals
"Close the list `sl` builds with `[]` (pl-thread.c)."
close_signals(ld::PL_local_data, sl::siglist)::Bool =
    PL_unify_nil(ld, sl.tail != 0 ? sl.tail : sl.list)

# PORT: pl-thread.c sig_pending as pl_sig_pending1_va
# (PRED_IMPL("sig_pending", 1, sig_pending, META), pl-thread.c:3765-3785 at the pin)
"`sig_pending(-List)`: the goals queued for this thread by `thread_signal/2` that did not run yet (pl-thread.c)."
function pl_sig_pending1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)

    if ld.thread_sig_head !== nothing                   # if ( LD->thread.sig_head )
        sl = siglist()
        rc = true
        sl.list = A1

        sg = ld.thread_sig_head
        while sg !== nothing
            if sg.goal !== nothing                      # if ( sg->goal )
                rc = append_signal(gd, ld, sg, sl)
                rc || break
            end
            sg = sg.next
        end

        return (rc && close_signals(ld, sl)) ? FTRUE : FFALSE
    else
        return PL_unify_nil(ld, A1) ? FTRUE : FFALSE
    end
end

# PORT: pl-thread.c sig_remove as pl_sig_remove2_va
# (PRED_IMPL("sig_remove", 2, sig_remove, META), pl-thread.c:3791-3832 at the pin)
# DIVERGES: `can_unify` is `can_unify_cells` on the locations of the two references.
"`sig_remove(+Pattern, -List)`: remove the queued signals that unify with `Pattern` and return them (pl-thread.c)."
function pl_sig_remove2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    pattern = PL_new_term_ref(ld)
    ex = PL_new_term_ref(ld)
    tmp = 0
    rc = true
    sl = siglist()

    ok, m = PL_strip_module(gd, ld, A1, 0, pattern)     # PL_strip_module(A1, &m, pattern)
    ok || return FFALSE
    sl.list = A2

    sg = ld.thread_sig_head
    while sg !== nothing
        rec = sg.goal
        if rec !== nothing && sg.module_ == m           # if ( (rec=sg->goal) && sg->module == m )
            if tmp == 0
                tmp = PL_new_term_ref(ld)
            end
            if PL_recorded(ld, rec, tmp) &&
                can_unify_cells(ld, -(pattern + 1), -(tmp + 1), ex)
                rc = append_signal(gd, ld, sg, sl)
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

    return (rc && close_signals(ld, sl)) ? FTRUE : FFALSE
end

# PORT: pl-thread.c unblock_signals
# DIVERGES: `raiseGcSignal!` for `raiseSignal`; the debug message is not written.
"Unblock every queued signal and raise `SIG_THREAD_SIGNAL` when one was blocked (pl-thread.c)."
function unblock_signals(ld::PL_local_data)::Nothing
    unblocked = 0
    sg = ld.thread_sig_head
    while sg !== nothing
        if sg.blocked
            sg.blocked = false
            unblocked += 1
        end
        sg = sg.next
    end

    unblocked != 0 && raiseGcSignal!(ld, SIG_THREAD_SIGNAL)
    return nothing
end

# PORT: pl-thread.c signal_is_blocked
# DIVERGES: the procedure is looked up at each call (`GD->procedures.signal_is_blocked1` is not a member of the database); the
# debug message is not written.
"Ask `'\$syspreds':signal_is_blocked/1` whether the queued signal `sg` is blocked, and mark it when it is (pl-thread.c)."
function signal_is_blocked(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sg::thread_sig{T}
)::Bool where {T}
    pred = lookupProcedure(
        mk_sym(T, :signal_is_blocked), 1, lookupModule(gd, mk_sym(T, Symbol("\$syspreds")))
    )
    rc = false

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 1)
        m = PL_new_term_ref(ld)

        startCritical(ld)                               # do not handle signals
        rc =
            PL_put_atom(ld, m, gd.modules[sg.module_].atom) &&
            PL_recorded(ld, sg.goal::record{T}, av) &&
            PL_cons_functor(ld, av, FUNCTOR_colon2, m, av) &&
            PL_call_predicate(gd, ld, nothing, PL_Q_PASS_EXCEPTION | PL_Q_NODEBUG, pred, av)
        rc = endCritical(ld) && rc

        if rc
            sg.blocked = true
        end

        PL_discard_foreign_frame(ld, fid)
    end

    return rc
end

# PORT: pl-thread.c sig_unblock as pl_sig_unblock0_va
# (PRED_IMPL("$sig_unblock", 0, sig_unblock, 0), pl-thread.c:3897-3903 at the pin)
"`\$sig_unblock`: unblock the queued thread signals (pl-thread.c)."
function pl_sig_unblock0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    unblock_signals(ld)
    return FTRUE
end

# PORT: pl-thread.c mutex_statistics as pl_mutex_statistics0_va
# (PRED_IMPL("mutex_statistics", 0, mutex_statistics, 0), pl-thread.c:413-445 at the pin: the `O_CONTENTION_STATISTICS` branch, the one
# the kernel's `counting_mutex` counts for)
# DIVERGES: the chain `GD->thread.mutexes` is not kept (`counting_mutex`, src/pl-incl.jl), so the mutexes come in the order of the
# table `gd.mutexes` (upstream's order of the chain is that of `initPrologThreads`); the text is built as a `String` and written with
# `Sfputs` (`SfprintfX(s, "%-56Us %8ld", ...)`: the name padded to 56 characters, the count to 8).
"`mutex_statistics`: print, for every system mutex that was locked, its name, how often it was locked and collided, to the current output (pl-thread.c)."
function pl_mutex_statistics0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    s = Scurout(ld)::IOSTREAM
    Sfputs("Name" * " "^55 * "locked collisions\n", s)
    Sfputs("-"^76 * "\n", s)
    PL_LOCK(gd, L_MUTEX)
    for cm in gd.mutexes
        cm.count == 0 && continue

        line =
            rpad(cm.name, 56) * " " * lpad(string(cm.count), 8) * " " *
            lpad(string(cm.collisions), 8)
        lc = (cm === gd.mutexes[L_MUTEX + 1] ? 1 : 0)
        if cm.lock_count > lc
            line *= " LOCKS: " * string(Int(cm.lock_count) - lc)
        end
        Sfputs(line * "\n", s)
    end
    PL_UNLOCK(gd, L_MUTEX)

    return FTRUE
end

# PORT: pl-thread.c cleanThreadSignals
"Remove the queue entries whose goal has been erased (pl-thread.c)."
function cleanThreadSignals(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    prev = nothing
    PL_LOCK(gd, L_THREAD)
    sg = ld.thread_sig_head
    while sg !== nothing                                # for(sg=LD->thread.sig_head; sg; sg=next)
        next = sg.next

        if sg.goal === nothing
            if prev === nothing
                ld.thread_sig_head = sg.next
                sg.next === nothing && (ld.thread_sig_tail = nothing)
            else
                prev.next = sg.next
                sg.next === nothing && (ld.thread_sig_tail = prev)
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
# (pl-thread.c:3944-4012 at the pin; the handler of `SIG_THREAD_SIGNAL`, registered at pl-setup.c:937 and called from `_dispatch_gc_signal`)
# DIVERGES: the local data is an argument (`GET_LD`), and the database is taken from it. The goal's exception is handed back by
# `callProlog`'s `ex` reference. The debug messages are not written. `LD->depth_info.limit` is `ld.depth_info_limit`.
"Run the signals queued for this thread, in order, stopping at an exception (pl-thread.c)."
function executeThreadSignals(ld::PL_local_data{T}, sig::Int)::Nothing where {T}
    gd = _query_gd(ld)
    erased = 0

    sg = ld.thread_sig_head
    if !is_alive(ld.thread_info.status) || sg === nothing
        return nothing
    end
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return nothing
    goal = PL_new_term_ref(ld)

    tail = ld.thread_sig_tail
    while sg !== nothing
        if sg.blocked || sg.goal === nothing || signal_is_blocked(gd, ld, sg)    # blocked, erased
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

        olimit = ld.depth_info_limit                    # O_LIMIT_DEPTH
        ld.depth_info_limit = DEPTH_NO_LIMIT
        startCritical(ld)
        ex = Ref(0)
        rval = callProlog(gd, ld, gm, goal, PL_Q_CATCH_EXCEPTION, ex)
        rval = endCritical(ld) && rval
        ld.depth_info_limit = olimit

        if !rval && ex[] != 0
            PL_raise_exception(ld, ex[])
            break
        end

        sg === tail && break                            # do not process newly added signals
        sg = sg.next                                    # may lead to out-of-order handling
    end

    PL_close_foreign_frame(ld, fid)
    erased != 0 && cleanThreadSignals(gd, ld)
    return nothing
end

# PORT: pl-thread.c freeThreadSignals
# DIVERGES: the queue is also emptied (upstream frees the local data after it).
"Erase the goals of the queue and drop it, as a thread ends (pl-thread.c)."
function freeThreadSignals(ld::PL_local_data)::Nothing
    sg = ld.thread_sig_head
    while sg !== nothing                                # for( sg = ld->thread.sig_head; sg; sg = next )
        goal = sg.goal
        if goal !== nothing
            PL_erase(goal)
        end
        sg = sg.next
    end
    ld.thread_sig_head = nothing
    ld.thread_sig_tail = nothing
    return nothing
end

# ── THR-T14 (R12, first half): per-thread definitions (pl-thread.c at swipl-devel 18168e62; audit D-1271, decision R12 (a)) ─────────
# DIVERGES (for the block): the functions exist and are tested directly; since THR-T15 `setThreadLocalDefinition!` (src/pl-proc.jl) is the
# `O_ENGINES` branch, so every thread-local predicate has a `local_` vector. The memory of a destroyed local definition is the
# garbage collector's: `destroyLocalDefinition` (src/pl-wam.jl) drops the references. `statistics.predicates` and `module->code_size` are not
# kept (the kernel keeps neither: src/pl-modul.jl `module_code_size`). `acquire_ldata`/`release_ldata` (the pin on another thread's local
# data while it is read) are not needed: a local data stays reachable through `info.thread_data` until the record drops it.

# PORT: pl-thread.c new_ldef_vector
# (pl-thread.c:8021-8030 at the pin)
# DIVERGES: a function of the term type; the three preallocated blocks (thread ids 1 to 7) are made here, as `INIT_DYN_ARRAY` points the
# first three blocks at `preallocated[7]`.
"A new, empty vector of thread-local instances for a predicate: blocks 0 to 2 made, the others made when a thread of that range localises (pl-thread.c)."
function new_ldef_vector(::Type{T})::local_definitions{definition{T}} where {T}
    D = definition{T}
    blocks = ldef_block{D}[ldef_block{D}(nothing) for _ in 1:MAX_BLOCKS]
    for b in 0:2                                        # INIT_DYN_ARRAY(f): blocks[0..2] = preallocated
        @atomic blocks[b + 1].v = Union{Nothing, D}[nothing for _ in 1:(1 << b)]
    end
    return local_definitions{D}(blocks)
end

# PORT: pl-thread.c registerLocalDefinition
# (pl-thread.c:7996-8003 at the pin)
# DIVERGES: the local data `ld` is an argument (`DECL_LD`); the cell is pushed on `ld.thread_local_definitions`.
"Record `def` in the chain of the thread-local definitions the thread `ld` has localised (pl-thread.c)."
function registerLocalDefinition(
    ld::PL_local_data{T}, def::definition{T}
)::Nothing where {T}
    ld.thread_local_definitions = definition_chain{definition{T}}(
        def, ld.thread_local_definitions
    )
    return nothing
end

# PORT: pl-thread.c unregisterLocalDefinition
# (pl-thread.c:8006-8016 at the pin)
"Clear the cell of `def` in the chain of the thread `ld`, so that `cleanupLocalDefinitions` skips it (pl-thread.c)."
function unregisterLocalDefinition(
    def::definition{T}, ld::PL_local_data{T}
)::Nothing where {T}
    cell = ld.thread_local_definitions
    while cell !== nothing                              # for(cell = ld->thread.local_definitions; cell; cell = cell->next)
        if cell.definition === def
            cell.definition = nothing
            return nothing
        end
        cell = cell.next
    end
    return nothing
end

# PORT: pl-thread.c free_ldef_vector
# (pl-thread.c:8088-8101 at the pin)
# DIVERGES: the blocks are dropped (the memory is the garbage collector's).
"Drop the blocks of the vector `ldefs` (pl-thread.c)."
function free_ldef_vector(ldefs::local_definitions)::Nothing
    for blk in ldefs.blocks                             # for(i=3; i<MAX_BLOCKS; i++) freeHeap(blocks[i])
        @atomic blk.v = nothing
    end
    return nothing
end

# PORT: pl-thread.c destroyLocalDefinitions
# (pl-thread.c:8045-8086 at the pin)
# DIVERGES: the database `gd` is an argument; `acquire_ldata` is not needed (see the block comment): the
# thread's local data is `info.thread_data`, and a thread that has ended (`nothing`) has no chain left to unregister from.
"Destroy every thread's instance of the thread-local predicate `def` and drop its vector, as the predicate is destroyed (pl-thread.c)."
function destroyLocalDefinitions(
    gd::PL_global_data{T}, def::definition{T}
)::Nothing where {T}
    ldefs = def.local_
    ldefs === nothing && return nothing
    for b in 0:(MAX_BLOCKS - 1)
        d0 = @atomic :acquire ldefs.blocks[b + 1].v
        d0 === nothing && continue
        bs = 1 << b
        for tid in bs:(2 * bs - 1)
            d0[tid - bs + 1] === nothing && continue
            info = tid <= length(gd.thread.infos) ? gd.thread.infos[tid] : nothing
            tld = info === nothing ? nothing : info.thread_data
            tld === nothing || unregisterLocalDefinition(def, tld::PL_local_data{T})
            destroyLocalDefinition(gd, def, tid)
        end
    end
    free_ldef_vector(ldefs)
    def.local_ = nothing
    return nothing
end

# PORT: pl-thread.c localiseDefinition
# (pl-thread.c:8105-8128 at the pin)
# DIVERGES: the database `gd` and the local data `ld` are arguments; the copy is made field by field (upstream: `*local = *def`) with an empty clause
# list holding a copy of the argument masks, `events` and `tabling` of `def`; no `local_` vector (the union member is overwritten by the clause list upstream);
# `statistics.predicates` and `module->code_size` are not kept; the supervisor starts as the virgin one and `setDefaultSupervisor` chooses
# the definition's own, as upstream's call does.
"Create a thread-local definition for the predicate `def`: dynamic, P_THREAD_LOCAL cleared, P_LOCALISED set, no clauses (pl-thread.c)."
function localiseDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::definition{T}
)::definition{T} where {T}
    cl = ClauseList{T}()
    src = def.impl_clauses.args
    if src !== nothing                                  # memcpy(local->impl.any.args, def->impl.any.args, bytes)
        cl.args = arg_info[
            arg_info(a.speedup, a.list, a.ln_buckets, a.assessed, a.meta) for a in src
        ]
    end
    cl.unindexed = def.impl_clauses.unindexed
    cl.fixed_indexes = def.impl_clauses.fixed_indexes
    cl.pindex_verified = def.impl_clauses.pindex_verified
    cl.jiti_tried = def.impl_clauses.jiti_tried
    cl.primary_index = def.impl_clauses.primary_index
    flags = (def.flags & ~(P_THREAD_LOCAL | P_DIRTYREG)) | P_LOCALISED     # clear(local, P_THREAD_LOCAL|P_DIRTYREG); set(local, P_LOCALISED)
    local_def = definition{T}(
        def.functor_name, def.arity, cl, flags, def.name, def.code_data.virgin,
        ClauseRef{T}[],
        def.code_data, def.impl_foreign_function, def.module_, def.shared
    )
    local_def.events = def.events
    local_def.tabling = def.tabling
    setDefaultSupervisor(gd, local_def)
    registerLocalDefinition(ld, def)
    return local_def
end

# PORT: pl-thread.c cleanupLocalDefinitions
# (pl-thread.c:8131-8155 at the pin)
# DIVERGES: the database `gd` is an argument; the chain is dropped at the end (upstream frees the cells and leaves the head to the local data's
# destruction).
"Destroy the instances of thread-local predicates the thread `ld` localised and empty its chain, at the end of the thread (pl-thread.c)."
function cleanupLocalDefinitions(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    ch = ld.thread_local_definitions
    id = ld.thread_info.pl_tid
    while ch !== nothing                                # for( ; ch; ch = next)
        def = ch.definition
        next = ch.next
        if def !== nothing
            @assert (def.flags & P_THREAD_LOCAL) != 0   # assert(ison(def, P_THREAD_LOCAL))
            def.local_ === nothing || destroyLocalDefinition(gd, def, id)   # DIVERGES: a predicate whose vector `destroyLocalDefinitions` dropped while the cell stayed (thread 1 has no `thread_data`, so its cell is not found there)
        end
        ch = next
    end
    ld.thread_local_definitions = nothing
    return nothing
end

# ── THR-T16 (R13 (a), rows 1-2): the wait area of a module and thread_wait/2 (pl-thread.c:6205-6520 at swipl-devel 18168e62) ──────────
#
# The record a module keeps is `thread_wait_area` (src/pl-incl.jl: a lock, the condition over it and the list of the threads registered), the
# record a thread keeps is `ld.waiting_for` (`thread_wait_for`). A database change signals the waiting threads (`signal_waiting_threads`,
# `wakeupThreads`: THR-T16 rows 3-4). `DEBUG(MSG_THREAD_WAIT, ...)` output is not written.

# PORT: pl-thread.c new_wait_area
# DIVERGES: the synchronisation fold (above): the mutex is a `ReentrantLock` and the condition a `Threads.Condition` over it; `malloc` cannot fail here.
"A new wait area: a lock, its condition and an empty list of waiting threads (pl-thread.c `new_wait_area`)."
function new_wait_area()::thread_wait_area
    l = ReentrantLock()
    return thread_wait_area(l, Threads.Condition(l), nothing, nothing)
end

# PORT: pl-thread.c free_wait_area
# DIVERGES: the lock and the condition are garbage collected: `simpleMutexDelete`, `cv_destroy` and `free` have nothing to do.
"Free a wait area (pl-thread.c `free_wait_area`)."
function free_wait_area(wa::thread_wait_area)::Nothing
    return nothing
end

# PORT: pl-thread.c free_thread_wait
# DIVERGES: upstream calls it from `freePrologLocalData` (pl-setup.c), which `freePrologThread!` stands for; the channels are garbage collected.
"Forget what the thread `ld` waits for (pl-thread.c `free_thread_wait`)."
function free_thread_wait(ld::PL_local_data)::Nothing
    ld.waiting_for = nothing
    return nothing
end

# PORT: pl-thread.c ensure_wait_area_module
"Make the wait area of the module `m` when it has none; the area is set once, by a compare-and-swap (pl-thread.c)."
function ensure_wait_area_module(m::module_t)::Bool
    if (@atomic :acquire m.wait) === nothing
        wa = new_wait_area()
        r = @atomicreplace m.wait nothing => wa            # COMPARE_AND_SWAP_PTR(&module->wait, NULL, wa)
        r.success || free_wait_area(wa)
    end
    return true
end

# PORT: pl-thread.c ensure_waiting_for
"Make the `thread_wait_for` record of the calling thread when it has none (pl-thread.c)."
function ensure_waiting_for(ld::PL_local_data{T})::Bool where {T}
    if ld.waiting_for === nothing
        ld.waiting_for = thread_wait_for{T}()
    end
    return true
end

# PORT: pl-thread.c register_waiting
# DIVERGES: a function of the database `gd` (for `PL_LOCK`); the cell is the Julia object `thread_dcell`.
"Add the thread `ld` to the list of threads waiting in the wait area of `m`, once (pl-thread.c)."
function register_waiting(
    gd::PL_global_data{T}, m::module_t{T}, ld::PL_local_data{T}
)::thread_dcell where {T}
    twf = ld.waiting_for::thread_wait_for{T}
    c = twf.registered
    if c === nothing
        c = thread_dcell(ld, nothing, nothing)
        wa = (@atomic :acquire m.wait)::thread_wait_area
        PL_LOCK(gd, L_MISC)
        t = wa.w_tail
        if t !== nothing
            c.prev = t
            c.next = nothing
            t.next = c
            wa.w_tail = c
        else
            wa.w_tail = c
            wa.w_head = c
            c.next = nothing
            c.prev = nothing
        end
        PL_UNLOCK(gd, L_MISC)
        twf.registered = c
    end
    return c
end

# PORT: pl-thread.c unregister_waiting
"Remove the thread `ld` from the list of threads waiting in the wait area of `m` (pl-thread.c)."
function unregister_waiting(
    gd::PL_global_data{T}, m::module_t{T}, ld::PL_local_data{T}
)::Nothing where {T}
    twf = ld.waiting_for::thread_wait_for{T}
    c = twf.registered
    if c !== nothing
        twf.registered = nothing
        wa = (@atomic :acquire m.wait)::thread_wait_area
        PL_LOCK(gd, L_MISC)
        if c.next !== nothing
            c.next.prev = c.prev
        else
            wa.w_tail = c.prev
        end
        if c.prev !== nothing
            c.prev.next = c.next
        else
            wa.w_head = c.next
        end
        PL_UNLOCK(gd, L_MISC)
    end
    return nothing
end

# PORT: pl-thread.c add_wch
# DIVERGES: the channel is pushed as the object (upstream copies the structure into the buffer); every caller makes a new one.
"Add the channel `wch` to what the calling thread waits for, not yet signalled (pl-thread.c)."
function add_wch(ld::PL_local_data{T}, wch::thread_wait_channel{T})::Bool where {T}
    wch.signalled = false
    push!((ld.waiting_for::thread_wait_for{T}).channels, wch)
    return true
end

# PORT: pl-thread.c add_wait_for_module
"Wait for any change of the module `m`: a TWF_MODULE channel with the module's generation, and M_WAITED_FOR set (pl-thread.c)."
function add_wait_for_module(ld::PL_local_data{T}, m::module_t{T})::Bool where {T}
    wch = thread_wait_channel{T}(TWF_MODULE, 0)
    wch.module_ = m
    wch.generation = m.last_modified
    m.flags |= M_WAITED_FOR                             # set(m, M_WAITED_FOR)
    return add_wch(ld, wch)
end

# PORT: pl-thread.c thread_wait_preds
# DIVERGES: `lookupBodyProcedure` always answers a procedure (it creates one), so upstream's `else return false` has no branch; the module is
# its index; `PL_get_list_ex` leaves the loop with its error raised and the function then answers true, as upstream's `while` does.
"Add a TWF_PREDICATE channel for each `Name/Arity`, `+Name/Arity` or `-Name/Arity` of the list `preds`, in the module `m` (pl-thread.c)."
function thread_wait_preds(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, preds::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, preds)
    head = PL_new_term_ref(ld)

    while PL_get_list_ex(ld, tail, head, tail)
        wch = thread_wait_channel{T}(0, TWF_ASSERT | TWF_RETRACT)

        if PL_is_functor(ld, head, mk_sym(T, :(-)), 1)
            wch.flags &= ~TWF_ASSERT
            _PL_get_arg(ld, 1, head, head)
        elseif PL_is_functor(ld, head, mk_sym(T, :(+)), 1)
            wch.flags &= ~TWF_RETRACT
            _PL_get_arg(ld, 1, head, head)
        end

        name, arity, m2 = get_functor(gd, ld, head, m.index, 0, GF_NAMEARITY)
        if arity >= 0
            if m.index != m2
                PL_error(
                    ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :thread_wait),
                    mk_sym(T, :external_procedure), head
                )
                return false
            end

            proc = lookupBodyProcedure(gd, name, arity, m)
            def = getProcDefinition(gd, ld, proc)
            wch.type = TWF_PREDICATE
            wch.predicate = def
            wch.generation = def.last_modified
            if (def.flags & P_THREAD_LOCAL) != 0
                PL_error(
                    ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :thread_wait),
                    mk_sym(T, :thread_local), head
                )
                return false
            end
            def.flags |= P_WAITED_FOR                   # set(wch.obj.predicate, P_WAITED_FOR)
            add_wch(ld, wch)
        else
            return false
        end
    end

    return true
end

# PORT: pl-thread.c unify_modified
# DIVERGES: a function of the database `gd` (the context module is `gd.modules[contextModule(...)]`).
"Unify `t` with the list of the predicates (as `Name/Arity`) of the TWF_PREDICATE channels whose generation changed (pl-thread.c)."
function unify_modified(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Bool where {T}
    twf = ld.waiting_for
    if twf !== nothing
        head = PL_new_term_ref(ld)
        tail = PL_copy_term_ref(ld, t)
        m = gd.modules[contextModule(gd, ld, ld.environment_frame)]

        for ch in twf.channels
            if ch.type == TWF_PREDICATE &&
                ch.generation != (ch.predicate::definition{T}).last_modified
                if !PL_unify_list_ex(ld, tail, head, tail) ||
                    !unify_definition(
                    gd, ld, m, head, ch.predicate::definition{T}, 0,
                    GP_HIDESYSTEM | GP_NAMEARITY
                )
                    return false
                end
            end
        end
        return PL_unify_nil(ld, tail)
    end

    return PL_unify_nil(ld, t)
end

# PORT: pl-thread.c thread_wait_options
"The option table of thread_wait/2: `db(Bool)`, `wait_preds(List)`, `modified(List)`, `retry_every(Secs)`, `module(Atom)` (pl-thread.c)."
const thread_wait_options = (
    PL_option_t(:db, OPT_BOOL),
    PL_option_t(:wait_preds, OPT_TERM),
    PL_option_t(:modified, OPT_TERM),
    PL_option_t(:retry_every, OPT_DOUBLE),
    PL_option_t(:module, OPT_ATOM)
)

# PORT: pl-thread.c wait_filter_satisfied
"True when a database change signalled the calling thread since the last call; clears the signal (pl-thread.c)."
function wait_filter_satisfied(ld::PL_local_data{T})::Bool where {T}
    twf = ld.waiting_for::thread_wait_for{T}
    signalled = twf.signalled
    twf.signalled = false
    return signalled
end

# PORT: pl-thread.c thread_wait as pl_thread_wait2_va
# (PRED_IMPL("thread_wait", 2, thread_wait, 0), pl-thread.c:6441-6546; upstream's boot declares it `meta_predicate thread_wait(0, :)`, src/pl-ext.jl)
# DIVERGES: `Mark(fli_context->mark)` is a local `mark` (the foreign frame holds no mark member); the `goto`s are the `try`/`finally` and the `break`s
# (`out` runs `unregister_waiting` and empties the channels in the `finally`, `out_for_loop` unlocks); `process_deadline_options` takes `want_retry = false`
# for upstream's NULL `retry`; the retry interval is a `Float64` (`timespec_set_dbl`); `cv_timedwait` gets `nothing` for the NULL queue.
"`thread_wait(:Goal, +Options)`: wait until `Goal` is true, re-testing it when the database changes; options db, wait_preds, modified, retry_every, module, timeout, deadline (pl-thread.c)."
function pl_thread_wait2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    rc = false
    ign_filter = true
    options = PL_new_term_ref(ld)

    ok, midx = PL_strip_module(gd, ld, A2, 0, options)
    ok || return FFALSE
    ok, dlop, _ = process_deadline_options(ld, options, false)
    ok || return FFALSE
    vals = PL_scan_options(ld, options, 0, "thread_wait_options", thread_wait_options)
    vals === nothing && return FFALSE
    db = vals[1]                                        # nothing: upstream's -1
    wait_preds = vals[2] === nothing ? 0 : vals[2]::Int
    modified = vals[3] === nothing ? 0 : vals[3]::Int
    retry_every = vals[4] === nothing ? 1.0 : vals[4]::Float64
    mname = vals[5]

    module_ = mname === nothing ? gd.modules[midx] : lookupModule(gd, mname::T)

    mk = nothing
    if modified != 0
        if !PL_is_variable(ld, modified)
            return if PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, modified)
                FTRUE
            else
                FFALSE
            end
        end
        mk = Mark(ld)                                   # Mark(fli_context->mark)
    end

    if ld.transaction.generation != 0
        PL_error(
            ld, "thread_wait", 2, "in transaction", ERR_PERMISSION, mk_sym(T, :thread),
            mk_sym(T, :wait), A1
        )
        return FFALSE
    end

    if !ensure_waiting_for(ld) || !ensure_wait_area_module(module_)
        return FFALSE
    end

    twf = ld.waiting_for::thread_wait_for{T}
    if twf.registered !== nothing
        PL_error(
            ld, "thread_wait", 2, "recursive call", ERR_PERMISSION, mk_sym(T, :thread),
            mk_sym(T, :wait), A1
        )
        return FFALSE
    end

    wa = (@atomic :acquire module_.wait)::thread_wait_area
    try
        if wait_preds != 0 && !thread_wait_preds(gd, ld, module_, wait_preds)
            rc = false                                  # goto out
        else
            if db === true || isempty(twf.channels)
                add_wait_for_module(ld, module_)
            end

            retry = timespec_set_dbl(retry_every)

            twf.signalled = false
            lock(wa.mutex)                              # simpleMutexLock(&module->wait->mutex)
            try
                while true
                    if ign_filter || wait_filter_satisfied(ld)
                        rc =
                            (modified == 0 || unify_modified(gd, ld, modified)) &&
                            callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION)
                        (rc || PL_exception(ld, 0) != 0) && break
                    end

                    if modified != 0
                        Undo!(ld, mk::mark)
                    end

                    register_waiting(gd, module_, ld)
                    ign_filter = false
                    wrc = cv_timedwait(ld, nothing, wa.cond, dlop, retry)
                    if wrc == CV_INTR
                        PL_handle_signals(ld) >= 0 && continue
                        rc = false
                        break
                    elseif wrc == CV_TIMEDOUT
                        rc = false
                        break
                    elseif wrc == CV_MAYBE
                        ign_filter = true
                    end                                 # CV_READY: continue
                end
            finally
                unlock(wa.mutex)                        # simpleMutexUnlock(&module->wait->mutex)
            end
        end
    finally
        unregister_waiting(gd, module_, ld)
        empty!(twf.channels)                            # emptyBuffer(&LD->thread.waiting_for->channels, 1024)
    end
    return rc ? FTRUE : FFALSE
end

# ── THR-T16c (R13 (a), rows 3-4): signalling the waiting threads, thread_update/2 and the notify macro (pl-thread.c:6554-6740, pl-thread.h:478-500) ──

# PORT: pl-thread.c signal_waiting_thread
# DIVERGES: a channel of another thread is read while that thread may empty its channel vector (`unregister_waiting` runs after the waiter left
# the lock, as upstream's `out_for_loop` before `out`): the loop reads by index and stops at the end it sees, where upstream reads a buffer that is
# emptied (a size reset); the modules compare by `index` (a definition holds its module as an index). `DEBUG` output is not written.
"Signal the thread `ld` when one of its channels matches `wch` (a TWF_PREDICATE or TWF_MODULE channel of a database change); the number of channels signalled (pl-thread.c)."
function signal_waiting_thread(
    ld::PL_local_data{T}, wch::thread_wait_channel{T}
)::Int where {T}
    done = 0
    twf = ld.waiting_for
    if twf !== nothing && !twf.signalled && ld.transaction.generation == 0
        if wch.type == TWF_PREDICATE || wch.type == TWF_MODULE
            chs = twf.channels
            if wch.type == TWF_PREDICATE
                def = wch.predicate::definition{T}
                mi = def.module_                        # m = def->module
            else
                def = nothing
                mi = (wch.module_::module_t{T}).index   # m = wch->obj.module
            end

            n = length(chs)
            for i in 1:n
                ch = get(chs, i, nothing)
                ch === nothing && break
                if ch.type == TWF_DB
                    ch.signalled = true
                    done += 1
                elseif ch.type == TWF_MODULE
                    if (ch.module_::module_t{T}).index == mi
                        ch.signalled = true
                        done += 1
                    end
                elseif ch.type == TWF_PREDICATE
                    if ch.predicate === def && (ch.flags & wch.flags) != 0
                        ch.signalled = true
                        done += 1
                    end
                else
                    @assert false                       # assert(0)
                end
            end
        else
            @assert false                               # assert(0): not yet used
        end

        if done != 0
            twf.signalled = true
        end
    end

    return done
end

# PORT: pl-thread.c updating
"True when the calling thread is inside a `thread_update/2` of the module `m` (pl-thread.c)."
function updating(ld::PL_local_data{T}, m::module_t{T})::Bool where {T}
    twf = ld.waiting_for
    if twf !== nothing
        mc = twf.updating
        while mc !== nothing                            # for(mc=...; mc; mc = mc->prev)
            mc.module_ === m && return true
            mc = mc.prev
        end
    end
    return false
end

# PORT: pl-thread.c signal_waiting_threads
# DIVERGES: `ld` is an argument (`GET_LD`) and is `nothing` for the form of `setLastModifiedPredicate!` without local data: then no thread of the
# caller is registered or updating (upstream's `lock` is true and `updating(m)` false for a thread without `waiting_for`). The lock is taken in every
# case: `notify` of a `Threads.Condition` needs its lock held by the caller, where `cv_broadcast` of a pthread condition does not; a `ReentrantLock`
# the caller holds already (a thread inside `thread_wait/2` or `thread_update/2` of this module, upstream's `lock == 0`) is taken again.
"Signal every thread registered in the wait area of the module `m` that waits on `wch`; wake them all when one was signalled; the number signalled (pl-thread.c)."
function signal_waiting_threads(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, m::module_t{T},
    wch::thread_wait_channel{T}
)::Int where {T}
    done = 0
    if ld !== nothing && updating(ld, m)
        return 0
    end
    wa = (@atomic :acquire m.wait)::thread_wait_area
    lock(wa.mutex)                                      # if ( lock ) simpleMutexLock(&m->wait->mutex)
    try
        c = wa.w_head
        while c !== nothing                             # for(c=m->wait->w_head; c; c = c->next)
            done += signal_waiting_thread(c.ld::PL_local_data{T}, wch)
            c = c.next
        end
        if done != 0
            cv_broadcast(wa.cond)
        end
    finally
        unlock(wa.mutex)
    end
    return done
end

# PORT: pl-thread.h wakeupThreads
# DIVERGES: the C macro is a function of the database `gd` (the definition holds its module as an index), `ld` is `nothing` for the form without local data.
"Wake the threads waiting on the predicate `def` (the macro `wakeupThreads`, pl-thread.h): when its module has a wait area with registered threads, signal a TWF_PREDICATE channel with `flags`."
function wakeupThreads(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::definition{T},
    flags::UInt32
)::Nothing where {T}
    m = gd.modules[def.module_]
    wa = @atomic :acquire m.wait
    if wa !== nothing && wa.w_head !== nothing
        wch = thread_wait_channel{T}(TWF_PREDICATE, flags)
        wch.predicate = def
        signal_waiting_threads(gd, ld, m, wch)
    end
    return nothing
end

# PORT: pl-thread.h wakeupThreadsModule
# DIVERGES: a function of the database `gd` and the thread's local data (the macro reaches `GET_LD`).
"Wake the threads waiting on the module `m` (the macro `wakeupThreadsModule`, pl-thread.h): when it has a wait area with registered threads, signal a TWF_MODULE channel with `flags`."
function wakeupThreadsModule(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, m::module_t{T},
    flags::UInt32
)::Nothing where {T}
    wa = @atomic :acquire m.wait
    if wa !== nothing && wa.w_head !== nothing
        wch = thread_wait_channel{T}(TWF_MODULE, flags)
        wch.module_ = m
        signal_waiting_threads(gd, ld, m, wch)
    end
    return nothing
end

# PORT: pl-thread.c thread_update_options
"The option table of thread_update/2: `notify(broadcast|signal)`, `module(Atom)` (pl-thread.c)."
const thread_update_options = (
    PL_option_t(:notify, OPT_ATOM),
    PL_option_t(:module, OPT_ATOM)
)

# PORT: pl-thread.c thread_update as pl_thread_update2_va
# (PRED_IMPL("thread_update", 2, thread_update, PL_FA_TRANSPARENT), pl-thread.c:6695-6735; upstream's boot declares it `meta_predicate thread_update(0, :)`, src/pl-ext.jl)
# DIVERGES: the `goto out` is the `try`/`finally`; the wait area's lock is taken in every case (`signal_waiting_threads`); the `module_cell` chain is
# restored in a `finally`, where upstream restores it after `callProlog` returns.
"`thread_update(:Goal, +Options)`: call `Goal` once, then wake the threads of `thread_wait/2` on the module: `notify(broadcast)` all, `notify(signal)` one; options notify, module (pl-thread.c)."
function pl_thread_update2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    options = PL_new_term_ref(ld)

    ok, midx = PL_strip_module(gd, ld, A2, 0, options)
    ok || return FFALSE
    vals = PL_scan_options(ld, options, 0, "thread_update_options", thread_update_options)
    vals === nothing && return FFALSE
    bcast = mk_sym(T, :broadcast)
    notify = vals[1] === nothing ? bcast : vals[1]::T
    mname = vals[2]
    isbcast = sym_key(notify) == sym_key(bcast)          # `notify == ATOM_broadcast`: a symbol is compared by its key (`==` on terms is not defined for every term type)
    if !isbcast && sym_key(notify) != sym_key(mk_sym(T, :signal))
        ex = PL_new_term_ref(ld)
        PL_put_atom(ld, ex, notify)
        return PL_domain_error(ld, "notify_option", ex) ? FTRUE : FFALSE
    end
    module_ = mname === nothing ? gd.modules[midx] : lookupModule(gd, mname::T)

    if !ensure_waiting_for(ld) || !ensure_wait_area_module(module_)
        return FFALSE
    end

    wakeupThreadsModule(gd, ld, module_, UInt32(0))

    twf = ld.waiting_for::thread_wait_for{T}
    wa = (@atomic :acquire module_.wait)::thread_wait_area
    rc = false
    lock(wa.mutex)                                      # if ( lock ) simpleMutexLock(&module->wait->mutex)
    try
        mc = module_cell{T}(module_, twf.updating)
        twf.updating = mc
        try
            rc = callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION)
        finally
            twf.updating = mc.prev
        end

        if rc
            if isbcast
                cv_broadcast(wa.cond)
            else
                cv_signal(wa.cond)
            end
        end
    finally
        unlock(wa.mutex)
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c BeginPredDefs as PL_predicates_from_thread
# DIVERGES: the ported entries only (upstream's table is under `O_ENGINES` and `O_PLMT`, pl-thread.c): `thread_exit/1` and, since THR-T6,
# the message predicates (the flags of upstream's `PRED_DEF` lines; THR-T7 adds message_queue_property/2, message_queue_set/2 and is_message_queue/1; THR-T8 adds thread_create/3; THR-T9 adds thread_join/2 and thread_detach/1; THR-T10 adds thread_signal/2, sig_pending/1, sig_remove/2 and $sig_unblock/0; THR-T13 adds mutex_statistics/0; THR-T16 adds thread_wait/2 and thread_update/2).
"pl-thread.c's registration table (`BeginPredDefs(thread)`): thread_exit/1, message_queue_create/1,2, thread_send_message/2,3, thread_get_message/1,2,3, thread_peek_message/1,2, message_queue_destroy/1, message_queue_property/2, message_queue_set/2, is_message_queue/1, thread_create/3, thread_join/2, thread_detach/1, thread_signal/2, sig_pending/1, sig_remove/2, \$sig_unblock/0, mutex_statistics/0, thread_wait/2, thread_update/2."
const PL_predicates_from_thread = (
    PL_extension("thread_exit", 1, pl_thread_exit1_va, PL_FA_VARARGS),
    PL_extension("message_queue_create", 1, pl_message_queue_create1_va, PL_FA_VARARGS),
    PL_extension(
        "message_queue_create", 2, pl_message_queue_create2_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension(
        "thread_send_message", 2, pl_thread_send_message2_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension("thread_send_message", 3, pl_thread_send_message3_va, PL_FA_VARARGS),
    PL_extension(
        "thread_get_message", 1, pl_thread_get_message1_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension(
        "thread_get_message", 2, pl_thread_get_message2_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension(
        "thread_get_message", 3, pl_thread_get_message3_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension(
        "thread_peek_message", 1, pl_thread_peek_message1_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension(
        "thread_peek_message", 2, pl_thread_peek_message2_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension(
        "message_queue_destroy", 1, pl_message_queue_destroy1_va, PL_FA_VARARGS | PL_FA_ISO
    ),
    PL_extension(
        "message_queue_property",
        2,
        pl_message_queue_property2_va,
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC | PL_FA_ISO
    ),
    PL_extension("message_queue_set", 2, pl_message_queue_set2_va, PL_FA_VARARGS),
    PL_extension("is_message_queue", 1, pl_is_message_queue1_va, PL_FA_VARARGS),
    PL_extension(
        "thread_create",
        3,
        pl_thread_create3_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT | PL_FA_ISO
    ),
    PL_extension("thread_join", 2, pl_thread_join2_va, PL_FA_VARARGS),
    PL_extension("thread_detach", 1, pl_thread_detach1_va, PL_FA_VARARGS | PL_FA_ISO),
    PL_extension(
        "thread_signal",
        2,
        pl_thread_signal2_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT | PL_FA_ISO
    ),
    PL_extension("sig_pending", 1, pl_sig_pending1_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("sig_remove", 2, pl_sig_remove2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("\$sig_unblock", 0, pl_sig_unblock0_va, PL_FA_VARARGS),
    PL_extension("mutex_statistics", 0, pl_mutex_statistics0_va, PL_FA_VARARGS),
    PL_extension("thread_wait", 2, pl_thread_wait2_va, PL_FA_VARARGS),
    PL_extension(
        "thread_update", 2, pl_thread_update2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT
    )
)
