# UPSTREAM: swipl-devel src/pl-thread.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-thread.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-builtin.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-mutex.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2026, University of Amsterdam,
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-thread.c: no hunk of the diff touches the ported functions (hunks: freePrologThread, system_thread_id, detach_engine, `$thread_local_predicate_size`, the predicate table), the rest is the TH1 row (cfile:pl-thread.c).
# PREDICATE REFERENCES — the slice of SWI-Prolog's pl-thread.c that records which predicates an
# ongoing enumeration (retract/1, clause/2, a call) references and at which generation, so that
# clause garbage collection keeps every clause those enumerations can still see. The rest of
# pl-thread.c follows, step by step; since Y1 `ThreadCPUTime`, the CPU time of the
# calling thread, which statistics/2 reads.
# Since TH1-B the lock table: the L_* mutexes of the database (`new_PL_mutexes`), `PL_LOCK`/`PL_UNLOCK` (pl-thread.h),
# `holdsLock` and `enableThreads`; the call sites take them where upstream's do.
# Since THR-T2 the thread table (`gd.thread`): the record of the main thread, the thread-id allocation and the alias table (`initPrologThreads!`, `alloc_thread`, `free_thread_info`, `aliasThread!`, `get_thread`).
# Since THR-T3 the current engine: the task-local slot (`GLOBAL_LD`, `TLD_set_LD`, `GET_LD`), `PL_thread_self()`, `PL_current_engine`, `PL_set_engine`, `_PL_switch_engine`, `_PL_reset_engine`, `PL_thread_attach_engine` and `PL_thread_destroy_engine`. `ld` stays an argument everywhere else; the slot is written only at attach, `PL_set_engine` and thread start, never by `PL_next_solution`.
# Since THR-QTS the timespec helpers of the message-queue code (`timespec_*`, `get_current_timespec`,
# `carry_timespec_nanos`) and the message record of a queue (`thread_message`, `create_thread_message`,
# `free_thread_message`), the queue itself as upstream has it (`message_queue`, a linked list of `thread_message`s, with
# `init_message_queue!`, `queue_message!`, `wait_queue_message`, `get_message!`, `destroy_message_queue!`, `free_queue_symbol`) over a
# `ReentrantLock` and `Threads.Condition` (`cv_timedwait`, `dispatch_cond_wait`, `cv_signal`, `cv_broadcast`). The queue table, the
# thread struct, the alert channel and the predicates are written by the thread core (two stubs stand in for the alert record).
# Since THR-T4 the queue table (`gd.thread.queue_table`, `QueueFreeHook`, `unlocked_message_queue_create`, `get_message_queue_unlocked`, `get_message_queue`, `release_message_queue`, `unify_queue`, the message-queue blob) and the queue half of `aliasThread!`'s taken-name test.
# Since THR-T5 the deadline options (`timeout_options`, `DBL_MAX`, `process_deadline_options`).
# Since THR-T6 the message wrappers and predicates (`thread_send_message`, `thread_get_message`, `peek_message`, thread_send_message/2,3, thread_get_message/1,2,3, thread_peek_message/1,2, message_queue_create/1,2, message_queue_destroy/1) and `PL_predicates_from_thread` at the end of the file.
# Since THR-A3 the thread status and the property functions of thread_property/2: `is_alive`, `threadName`, `symbol_alias`, `unify_thread_status`, `unify_engine_status` and the `thread_*_property` functions (`PL_thread_info` holds `return_value`). Since THR-A4: `tid` and `system_thread_id`/`thread_tid_property`, `tprop_list`, `advance_state`, `thread_property/2` and `is_thread/1`.
# Since THR-T8 the thread's start (R5 (a): a task): `make_thread_options`, `set_thread_completion`, `freePrologThread!`, `start_thread`, thread_create/3 (`pl_thread_create3_va`); the thread's own queue is made by `copy_local_data!`, the main thread's by `initPrologThreads!` (`destroy_thread_message_queue!` is THR-A25's).

# Since THR-T14 the per-thread definitions (R12, first half): `new_ldef_vector`, `registerLocalDefinition`, `unregisterLocalDefinition`, `free_ldef_vector`, `destroyLocalDefinitions`, `localiseDefinition`, `cleanupLocalDefinitions` (called by `freePrologThread!`).
# Since THR-T10 the thread signals (R6, first half): `PL_thread_raise`, thread_signal/2, sig_pending/1, sig_remove/2, `$sig_unblock/0` and the queue they work on (`is_alive`, `append_signal`, `unblock_signals`, `signal_is_blocked`, `cleanThreadSignals`, `executeThreadSignals`, `freeThreadSignals`, `updatePendingThreadSignals`).
# PORT: pl-thread.c cgcActivatePredicate
"Record that `def` is accessed in generation `gen`, if it is dirty (pl-thread.c)."
function cgcActivatePredicate!(
    gd::PL_global_data{T}, def::Definition{T}, gen::gen_t
)::Nothing where {T}
    PL_LOCK(gd, L_TABLE)
    ddi = try
        get(gd.procedures_dirty, def, nothing)
    finally
        PL_UNLOCK(gd, L_TABLE)
    end
    if ddi !== nothing
        ddi_add_access_gen!(gd, ddi, gen)
    end
    return nothing
end

# PORT: pl-thread.c pushPredicateAccessObj
# DIVERGES: `enterDefinition()` is a no-op macro (pl-incl.h), so there is nothing to port. The NULL of a refused push is a cleared entry
# (`predicate === nothing`), so the answer has one type and is not boxed; every caller tests it. The new block needs no
# COMPARE_AND_SWAP: only the owner pushes. The entry is stored again BEFORE each re-check, as upstream's, so that a clause GC that
# did not see it started at its generation or before it.
"""
    pushPredicateAccessObj!(ld, gd, def) -> definition_ref

Push a reference to `def` at its current generation; the enumeration runs in that generation
(pl-thread.c). From 2^20 - 1000 references on (2^20 while an exception is processed) it raises
`representation_error('predicate references')` and answers an entry whose `predicate` is `nothing`.
"""
function pushPredicateAccessObj!(
    ld::PL_local_data{T}, gd::PL_global_data{T}, def::Definition{T}
)::definition_ref{T} where {T}
    refs = ld.predicate_references
    top = (@atomic :monotonic refs.top) + 1
    if top >= (1 << MAX_BLOCKS) - (ld.exception_processing ? 0 : 1000)
        PL_representation_error(ld, "predicate references")
        return definition_ref{T}(nothing, gen_t(0))     # NULL
    end
    idx = MSB(top)
    if refs.blocks[idx + 1] === nothing
        refs.blocks[idx + 1] = _definition_ref_block(T, idx)
    end
    dref = definition_ref{T}(def, current_generation(gd, ld, def))
    _set_def_ref!(refs, top, dref)
    @atomic :release refs.top = top
    while true                                          # do … while()
        dref = definition_ref{T}(def, current_generation(gd, ld, def))
        _set_def_ref!(refs, top, dref)
        dref.generation == current_generation(gd, ld, def) && break
    end
    return dref
end

# PORT: pl-thread.c findPredicateAccessObj
# SYNC: 11.1.0 2fbf7f01d
# DIVERGES: the index of the entry (0: NULL), as an entry is a value and not a place.
"The topmost access object of `def` in this thread (pl-thread.c)."
function findPredicateAccessObj(ld::PL_local_data{T}, def::Definition{T})::Int where {T}
    refs = ld.predicate_references
    top = @atomic :monotonic refs.top
    while top > 0
        def_ref(refs, top).predicate === def && return top
        top -= 1
    end
    return 0
end

# PORT: pl-thread.c popPredicateAccessOutOfOrder
# SYNC: 11.1.0
"""
Move the entries above the topmost reference to `def` one down (pl-thread.c). Clause GC reads the access objects of another thread under that thread's
`scan_lock` (`markAccessedPredicates!`), so the move holds it. The caller lowers the top.
"""
function popPredicateAccessOutOfOrder!(
    ld::PL_local_data{T}, refs::definition_refs{T}, def::Definition{T}
)::Nothing where {T}
    last = @atomic :monotonic refs.top
    top = last
    while top > 0                                   # Out of order!
        if def_ref(refs, top).predicate === def
            lock(ld.scan_lock)
            try
                while top < last
                    _set_def_ref!(refs, top, def_ref(refs, top + 1))
                    top += 1
                end
            finally
                unlock(ld.scan_lock)
            end
            return nothing
        end
        top -= 1
    end
    @assert false "popPredicateAccess!: predicate not referenced"
    return nothing
end

# PORT: pl-thread.c popPredicateAccess
# DIVERGES: `leaveDefinition()` is a no-op macro.
"Pop the reference to `def` — normally the top one; out of order is possible (pl-thread.c)."
function popPredicateAccess!(ld::PL_local_data{T}, def::Definition{T})::Nothing where {T}
    refs = ld.predicate_references
    top = @atomic :monotonic refs.top
    if def_ref(refs, top).predicate === def
        _set_def_ref!(refs, top, definition_ref{T}(nothing, gen_t(0)))
    else
        popPredicateAccessOutOfOrder!(ld, refs, def)
    end
    @atomic :release refs.top = top - 1
    return nothing
end

# PORT: pl-thread.c popNPredicateAccess
# DIVERGES: `leaveDefinition()` is a no-op macro (see `pushPredicateAccessObj!`).
"Pop the `n` top predicate references; the number left, upstream's `refs->top` (pl-thread.c)."
function popNPredicateAccess!(ld::PL_local_data{T}, n::Integer)::Int where {T}
    refs = ld.predicate_references
    while n > 0
        @assert !isempty(refs) "popNPredicateAccess!: no reference left"
        top = @atomic :monotonic refs.top
        _set_def_ref!(refs, top, definition_ref{T}(nothing, gen_t(0)))
        @atomic :release refs.top = top - 1
        n -= 1
    end
    return length(refs)
end

# PORT: pl-thread.c markAccessedPredicates
# The stack may be another, running engine's: the bound is read again at every step, as upstream's `refs->top`, and a cleared entry
# (popped meanwhile) is passed over by `is_pointer_like`.
"Record every referenced predicate's generation with clause GC (pl-thread.c)."
function markAccessedPredicates!(
    ld::PL_local_data{T}, gd::PL_global_data{T}
)::Nothing where {T}
    refs = ld.predicate_references
    i = 1
    while i <= (@atomic :acquire refs.top)
        block = refs.blocks[MSB(i) + 1]
        if block !== nothing                            # freed by `free_predicate_references!` meanwhile
            dref = block[i - (1 << MSB(i)) + 1]         # struct copy
            pred = dref.predicate
            if is_pointer_like(pred)
                cgcActivatePredicate!(gd, pred::Definition{T}, dref.generation)
            end
        end
        i += 1
    end
    return nothing
end

# PORT: pl-thread.c ThreadCPUTime
# DIVERGES: the pthread's clock is `CLOCK_THREAD_CPUTIME_ID`, the calling thread's: the kernel runs on
# the thread that calls it (`pthread_getcpuclockid(info->tid)` upstream); the system time of a
# thread is 0.0, as upstream's.
"""
    ThreadCPUTime(which) -> Float64

The CPU seconds the calling thread has used (pl-thread.c): the user time; the system time is 0.0 on Linux.
"""
function ThreadCPUTime(which::Int)::Float64
    @static if Sys.iswindows()
        return thread_cpu_time_nt(Int(gettid()), which)
    elseif Sys.isapple()
        th_info = _mac_thread_basic_info(_mac_thread_port())
        return th_info === nothing ? 0.0 : _mach_cpu_seconds(th_info, which)
    end
    which == CPU_SYSTEM && return 0.0
    t = _clock_gettime(CLOCK_THREAD_CPUTIME_ID)
    return t === nothing ? 0.0 : t
end

# PORT: pl-thread.c initPrologThreads
# (pl-thread.c:990-1061 at the pin; the alias `main` is `PL_initialise`'s `aliasThread(PL_thread_self(), ATOM_thread, ATOM_main)`, pl-init.c:1607: the end of `setupProlog`)
# DIVERGES: a function of the database (upstream: the global GD and the static `PL_local_data`). The record of thread 1 is made with
# the database, before an engine exists: its local data is entered later (`_set_main_engine!`); `ld.thread_info` names the record. Since THR-T8 the
# message queue of the thread is made here and kept in `gd.thread.main_messages` (`PL_local_data.thread.messages` of upstream's main thread; the
# main thread's local data keeps `thread_messages` at `nothing`: `_thread_queue` reads the table). Since THR-T12 `initMutexes` makes the mutex table (src/pl-mutex.jl). `init_predicate_references(&PL_local_data)` has no local data to work on yet: the constructor of
# the local data makes the references empty. The index mutexes are made with `thread_state`, the lock table is
# `new_PL_mutexes`. `pthread_atfork(...)` is `(void)0` upstream too: `O_ATFORK` (pl-thread.c:910, "Not yet default") is defined by no build. `has_tid` and `tid` are set by `set_system_thread_id` (the thread that makes the database).
"Make thread 1, the main thread: a record with status RUNNING in `gd.thread`; does nothing a second time (pl-thread.c)."
function initPrologThreads!(gd::PL_global_data{T})::Nothing where {T}
    PL_LOCK(gd, L_THREAD)
    try
        ts = gd.thread
        if ts.infos[1] !== nothing                      # if ( threads_ready )
            return nothing
        end
        info = PL_thread_info{T}(
            1, 1, false, true, false, false, 0, PL_THREAD_RUNNING, 0, nothing, nothing,
            nothing
        )                                               # pl_tid = 1; open_count = 1; debug = true; status = PL_THREAD_RUNNING
        set_system_thread_id(info)                      # set_system_thread_id(info): has_tid and the OS thread id
        ts.infos[1] = info                              # GD->thread.threads[1] = info
        ts.highest_allocated = 1
        ts.highest_id = 1
        ts.thread_max = 4                               # GD->thread.thread_max = 4; /* see resizeThreadMax() */
        gd.statistics_thread_cputime = 0.0              # GD->statistics.thread_cputime = 0.0
        gd.statistics_threads_created = 1               # GD->statistics.threads_created = 1
        empty!(ts.debug_classes)                        # GD->thread.debug_classes = newHTable(2)
        mq = message_queue{T}()
        init_message_queue!(mq, 0)                      # init_message_queue(&PL_local_data.thread.messages, 0) (THR-T8; see `_thread_queue`)
        ts.main_messages = mq
        initMutexes(gd)                                 # initMutexes() (THR-T12)
        link_mutexes(gd)                                # link_mutexes(): the L_* table is the chain (pl-thread.c:1051)
        initMessageQueues(gd.atoms)                     # initMessageQueues() (MUTEX4)
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    return nothing
end

# ORIGINAL: `info->thread_data = &PL_local_data` of upstream's `initPrologThreads` (pl-thread.c): the record of thread 1 is made with the
# database, before an engine exists, so the main engine is entered when it is first named: by `PL_initialise!` (src/pl-init.jl), and by the
# calls that make another thread from it (`thread_create/3`, `PL_thread_attach_engine`), before which no other thread can read it. A record
# that holds data keeps it; an engine that is not thread 1 is not entered. Written under L_THREAD. The record and the main thread's slot
# name one engine (`&PL_local_data`): when the calling task's slot holds another engine of thread 1 (one made after `ld`), it is given
# `ld` too. No other slot is written: `PL_thread_attach_engine` comes here from a task that is not the main thread. A record that is
# entered is seen without the lock: `signalGCThread` comes here for each request, from places that hold locks of their own (an atom that
# is dropped).
"Enter `ld` as the engine of the main thread's record when it is thread 1's and the record holds none."
function _set_main_engine!(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    main = gd.thread.infos[1]
    (main === nothing || main.thread_data !== nothing) && return nothing
    PL_LOCK(gd, L_THREAD)
    try
        if main.thread_data === nothing && ld.thread_info === main
            main.thread_data = ld
            me = GET_LD(gd)
            me !== nothing && me !== ld && me.thread_info === main && TLD_set_LD(ld)
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    return nothing
end

# PORT: pl-thread.c highest_thread_id
# SYNC 11.0.4: aedc66dad
# DIVERGES: the thread table is an argument (upstream reads `GD`). `highest_id` is a plain field, so this is upstream's branch without
# `__GNUC__`: a read and an acquire fence.
"""
The highest thread id, for code that reads the table of threads without holding `L_THREAD` (pl-thread.c). `alloc_thread` enlarges the table before
it raises the highest id. If the highest id is read later than the size of the table, we may combine a new id with an old table that is too small.
So this is an acquire load, the counterpart of `STORE_RELEASE` in `alloc_thread`, and `ts.infos` must be read after calling this.
"""
@inline function highest_thread_id(ts::thread_state)::Int
    high = ts.highest_id

    MEMORY_ACQUIRE()
    return high
end

# PORT: pl-thread.c alloc_thread
# DIVERGES (representation only): (1) a reused slot gets a new record (upstream clears the old one; see `thread_state`), taken from the free
# list under L_THREAD; `infos` grows by one and `resizeThreadMax!` doubles the count `thread_max` (upstream doubles the array). (2) the local data is `_bare_local_data`: upstream's is a zeroed
# `PL_local_data_t`, the stacks made by `initialise_thread` in the new thread. (3) `ld->thread.seq_id` is not kept: its one
# reader compares it with `creator_seq_id` to see whether the creator's data was reused, and here a record is never reused (`freePrologThread!`).
# `ATOMIC_INC(&GD->statistics.threads_created)` is made under L_THREAD (the counter is a plain field).
# SYNC 11.0.4: aedc66dad: we store the new entry in `infos` before we raise `highest_id`, with `STORE_RELEASE`. Code that reads these without
# holding `L_THREAD` must read the highest id first, using `highest_thread_id`.
"A new thread record with status RESERVED and a local data of its own; its id is the one freed last, else the next one never handed out (pl-thread.c)."
function alloc_thread(gd::PL_global_data{T})::PL_thread_info{T} where {T}
    ld = _bare_local_data(gd)
    PL_LOCK(gd, L_THREAD)
    try
        ts = gd.thread
        if !isempty(ts.free)                            # info = GD->thread.free
            i = pop!(ts.free)                           # GD->thread.free = info->next_free; i = info->pl_tid
        else
            ts.highest_allocated += 1
            i = ts.highest_allocated                    # i = info->pl_tid = ++GD->thread.highest_allocated
            i == ts.thread_max && resizeThreadMax!(gd)  # if ( i == GD->thread.thread_max ) resizeThreadMax();
            i > ts.peak_id && (ts.peak_id = i)
            @assert length(ts.infos) == i - 1 "alloc_thread: slot $i is taken"
            push!(ts.infos, nothing)
        end
        @assert ts.infos[i] === nothing                 # assert(info->status == PL_THREAD_UNUSED)
        info = PL_thread_info{T}(
            i, 0, false, true, false, false, 0, PL_THREAD_RESERVED, 0, ld, nothing, nothing
        )                                               # info->status = PL_THREAD_RESERVED; info->debug = true; info->thread_data = ld
        @atomic ld.magic = UInt64(0)                    # memset(ld, 0, sizeof(PL_local_data_t)): valid from `initialise_thread` on
        ts.infos[i] = info                              # GD->thread.threads[i] = info
        ld.thread_info = info                           # ld->thread.info = info
        i > ts.highest_id && STORE_RELEASE(ts, Val(:highest_id), i)     # SYNC 11.0.4: aedc66dad
        gd.statistics_threads_created += 1
        return info
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
end

# PORT: pl-thread.c free_thread_info
# DIVERGES: (1) (representation only) the slot becomes `nothing` and its id enters the free list under L_THREAD (upstream: the record itself,
# after the lock; see `thread_state`).
# (2) the handle of the symbol is read under `handle_mutex`, as upstream; no term is made of the symbol.
# `return_value` is cleared under L_THREAD; the records `return_value` and `goal` are erased after the lock.
"Release the record `info`: its alias goes, its slot becomes `nothing` and `highest_id` falls to the highest id still in use (pl-thread.c)."
function free_thread_info(
    gd::PL_global_data{T}, info::PL_thread_info{T}
)::Nothing where {T}
    @assert info.status != PL_THREAD_UNUSED "free_thread_info: the thread is free"
    info.status = PL_THREAD_UNUSED
    data = info.thread_data
    if data !== nothing
        info.detached = false                       # avoid recursion and we are dead anyway
        free_prolog_thread(gd, data::PL_local_data{T})   # free_prolog_thread(info->thread_data)
    end
    rec_rv = nothing
    rec_g = nothing
    PL_LOCK(gd, L_THREAD)
    try
        ts = gd.thread
        # SYNC: 10.1.21
        symbol = UInt64(0)
        registered = false
        lock(ts.handle_mutex)                           # see release_thread_handle()
        try
            d = info.discarded
            if d !== nothing
                (d::thread_handle{T}).info = nothing
                info.discarded = nothing
            end
            symbol = info.symbol                            # may be reclaimed by atom-GC unless we hold handle_mutex
            if symbol != 0
                th = symbol_thread_handle(gd, symbol)
                if th !== nothing
                    th.info = nothing
                    (th.alias !== nothing && !info.is_engine) && unalias_thread!(gd, th)
                end
                # atom-GC destroys it: no references
                ref = @atomic fetchAtomArray(gd.atoms, indexAtom(symbol)).references
                registered = ref & ATOM_DESTROY_REFERENCE == 0    # !ATOM_IS_DESTROYED(ref)
                info.symbol = 0
            end
        finally
            unlock(ts.handle_mutex)
        end
        if registered && info.detached && !info.is_engine
            PL_unregister_atom(gd.atoms, symbol)        # see create_thread_handle()
        end
        rec_rv = info.return_value
        info.return_value = nothing                     # rec_rv = info->return_value; info->return_value = NULL (sync with unify_thread_status)
        rec_g = info.goal
        info.goal = nothing                             # rec_g
        if info.class !== nothing
            _unregister_class!(gd, info.class::T)  # PL_unregister_atom(info->class)
            info.class = nothing
        end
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
        push!(ts.free, info.pl_tid)                     # info->next_free = GD->thread.free; GD->thread.free = info
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    rec_rv === nothing || PL_erase(gd, rec_rv)      # if ( rec_rv ) PL_erase(rec_rv)
    rec_g === nothing || PL_erase(gd, rec_g)        # if ( rec_g )  PL_erase(rec_g)
    return nothing
end

# PORT: pl-thread.c aliasThread
# DIVERGES: the database is the engine's (`_query_gd`); `threadTable` is made with the database. Upstream's second test, the name being a message queue (`queueTable`), is made since THR-T4
# (`lookupHTable` of `gd.thread.queue_table`, which holds a queue's key). A taken name raises `permission_error(create, Type, Name)` with the message
# "Alias name already taken".
"Give the thread `tid` the alias `name`; false with the error raised when `name` is taken (pl-thread.c)."
function aliasThread!(
    ld::PL_local_data{T}, tid::Int, type::T, name::T
)::Bool where {T}
    gd = _query_gd(ld)
    taken = false
    PL_LOCK(gd, L_THREAD)
    try
        ts = gd.thread
        qt = ts.queue_table
        taken =
            haskey(ts.thread_table, sym_key(name)) ||
            (qt !== nothing && lookupHTable(qt, sym_key(name)) != NULL_VALUE)   # queueTable && lookupHTableWP(queueTable, name)
        if !taken
            info = ts.infos[tid]::PL_thread_info{T}
            th = create_thread_handle(gd, info)
            if th !== nothing
                th.alias = name
                _registered_atom_word!(gd.atoms, gd.atom_symbols, name, ld) # PL_register_atom(name)
                ts.thread_table[sym_key(name)] = blob_handle(th.symbol::T)  # addNewHTable(threadTable, name, th->symbol): the alias keeps the registration (SYNC: 10.1.21)
                return true
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    taken || return PL_no_memory(ld)
    obj = PL_new_term_ref(ld)
    PL_put_atom(ld, obj, name)
    return PL_error(
        ld, "", 0, "Alias name already taken", ERR_PERMISSION, mk_sym(T, :create), type, obj
    )
end

# PORT: pl-thread.c get_thread
# (pl-thread.c:2580-2628 at the pin)
# DIVERGES: the record is the result (`nothing`: false, the error raised when `warn`), not an out parameter.
# The alias of an engine that has ended stays in the table; its handle has no `info` then.
"The record of the thread `t` names (an integer or an alias), `nothing` when there is none; raises the error when `warn` (pl-thread.c)."
function get_thread(
    ld::PL_local_data{T}, t::term_t, warn::Bool
)::Union{Nothing, PL_thread_info{T}} where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    i = -1
    a = PL_get_atom(ld, t)
    if a !== nothing
        er = symbol_thread_handle(gd, a)            # from_symbol:
        if er === nothing
            if !isTextAtom(a)                       # alias name?
                warn && PL_type_error(ld, "thread", t)
                return nothing
            end
            w = get(ts.thread_table, sym_key(a), UInt64(0))     # lookupHTable(threadTable, symbol)
            w == 0 || (er = symbol_thread_handle(gd, w))        # symbol = word2atom(w); goto from_symbol
        end
        oinfo = er === nothing ? nothing : er.info
        if er !== nothing && oinfo !== nothing && !THREAD_STATUS_INVALID(oinfo.status)
            i = er.engine_id
        else                                        # no_thread:
            warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)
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
    info = (i < 1 || i > highest_thread_id(ts)) ? nothing : ts.infos[i]
    if info === nothing || THREAD_STATUS_INVALID(info.status)
        warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)       # no_thread
        return nothing
    end
    return info
end

# PORT: pl-thread.c PL_get_thread_id_ex
# (pl-thread.c at the pin: `get_thread(t, &info, true)`, then `*idp = info->pl_tid`)
# DIVERGES: the local data is an argument; the id is the result (`nothing`: false, the error raised by `get_thread`), not an out parameter.
"The Prolog id of the thread `t` names (an integer or an alias), `nothing` with the error raised when there is none (pl-thread.c)."
function PL_get_thread_id_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    info = get_thread(ld, t, true)
    return info === nothing ? nothing : info.pl_tid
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
    (i < 1 || i > highest_thread_id(ts)) && return -1
    info = ts.infos[i]
    if info === nothing || info.status == PL_THREAD_UNUSED ||
        info.status == PL_THREAD_RESERVED
        return -1
    end
    return unify_thread_id(ld, t, info) ? 1 : 0
end

# PORT: pl-thread.c PL_get_thread_alias
# DIVERGES: the alias is the result (`nothing`: false).
"The alias atom of the thread `tid` (0: the calling thread), or `nothing` when it has none (pl-thread.c)."
function PL_get_thread_alias(ld::PL_local_data{T}, tid::Int)::Union{Nothing, T} where {T}
    ts = _query_gd(ld).thread
    tid == 0 && (tid = PL_thread_self(ld))
    (tid < 1 || tid > highest_thread_id(ts)) && return nothing
    info = ts.infos[tid]
    return info === nothing ? nothing : info_alias(_query_gd(ld), info)
end

# PORT: pl-thread.c unify_thread_id
# (pl-thread.c:2662-2672 at the pin)
# DIVERGES: the two-argument form is `LD->thread.info`, the calling thread's.
"Unify `id` with the identifier of the thread `info`: its alias, else its id (pl-thread.c)."
function unify_thread_id(
    ld::PL_local_data{T}, id::term_t, info::PL_thread_info{T}
)::Bool where {T}
    alias = info_alias(_query_gd(ld), info)         # if ( (alias = info_alias(info)) ): one read, another thread may take the alias away
    alias !== nothing && return PL_unify_atom(ld, id, alias)
    th = create_thread_handle_(_query_gd(ld), info, false)  # if ( (th = create_thread_handle_(info, false)) )
    if th !== nothing
        rc = PL_unify_atom(ld, id, th.symbol::T)
        PL_unregister_atom(_query_gd(ld).atoms, blob_handle(th.symbol::T), ld)  # see create_thread_handle() (SYNC: 10.1.21)
        return rc
    end
    return PL_unify_integer(ld, id, info.pl_tid)    # during destruction?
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
# ORIGINAL: `lookupBlob` has the atom table and not the database, so the table holds the one object that is L_REHASH_ATOMS.
"The lock table of a new database whose atom table is `atoms`: L_REHASH_ATOMS and L_MISC are the table's own `rehash_lock` and `misc_lock`."
function new_PL_mutexes(atoms::atoms_t)::Vector{counting_mutex}
    mutexes = new_PL_mutexes()
    mutexes[L_REHASH_ATOMS + 1] = atoms.rehash_lock
    mutexes[L_MISC + 1] = atoms.misc_lock
    return mutexes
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

# PORT: pl-thread.h countingMutexTryLock
# SYNC: 10.1.21
# DIVERGES: the C mutex is not recursive and a `ReentrantLock` is, so a task that holds `cm` gets the false of a busy mutex from the `owner` test.
"Take `cm` if it is free and count the lock (pl-thread.h): false when it is held, by this task too."
function countingMutexTryLock(cm::counting_mutex)::Bool
    (@atomic cm.owner) === current_task() && return false
    trylock(cm.mutex) || return false
    cm.count += one(UInt64)
    cm.lock_count += one(UInt32)
    @atomic cm.owner = current_task()
    return true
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
# DIVERGES (S13PKLOCK7), forced: a region that calls a function which may raise is a `try`/`finally` with the unlock in its `finally`, and an
# error that upstream raises after an early `PL_UNLOCK` is raised after the `end`. The C cannot raise between the two (its assert ends the
# process); a Julia error can, and the mutex would stay taken. A region of plain field reads and writes has no `try`.
"`PL_LOCK(id)`: take the L_* mutex `id` while threads are enabled; L_THREAD is always taken (pl-thread.h)."
function PL_LOCK(gd::PL_global_data, id::Int)::Nothing
    (id == L_THREAD || gd.thread_enabled) && countingMutexLock(gd.mutexes[id + 1])
    return nothing
end

# PORT: pl-thread.h PL_TRYLOCK
# SYNC: 10.1.21
"`PL_TRYLOCK(id)`: take the L_* mutex `id` under the same condition as `PL_LOCK`; false when it is held (pl-thread.h)."
function PL_TRYLOCK(gd::PL_global_data, id::Int)::Bool
    (id == L_THREAD || gd.thread_enabled) || return true
    return countingMutexTryLock(gd.mutexes[id + 1])
end

# PORT: pl-thread.h PL_UNLOCK
# (pl-thread.h:326 at the pin)
"`PL_UNLOCK(id)`: release the L_* mutex `id` under the same condition as `PL_LOCK` (pl-thread.h)."
function PL_UNLOCK(gd::PL_global_data, id::Int)::Nothing
    (id == L_THREAD || gd.thread_enabled) && countingMutexUnlock(gd.mutexes[id + 1])
    return nothing
end

# PORT: pl-thread.h LOCKMODULE
# (pl-thread.h:332 at the pin: `countingMutexLock((module)->mutex)`, whether threads are enabled or not)
# LOCK ORDER (S13MODLK), as upstream's: `L_MODULE` before the mutex of a module (`fixExport`), never two modules' mutexes at once
# (`import`: the "delay to avoid a deadlock"); under a module's mutex only L_THREAD (`autoImport`) and the locks of `unregisterDirtyDefinition` and of the tables are taken.
"`LOCKMODULE(m)`: take the mutex of module `m`, which guards the definitions of its procedures against a second import (pl-thread.h)."
LOCKMODULE(m::module_t)::Nothing = countingMutexLock(m.mutex)

# PORT: pl-thread.h UNLOCKMODULE
# (pl-thread.h:333 at the pin)
"`UNLOCKMODULE(m)`: release the mutex of module `m` (pl-thread.h)."
UNLOCKMODULE(m::module_t)::Nothing = countingMutexUnlock(m.mutex)

# PORT: pl-thread.h holdsLock
# (pl-thread.h:336-340 at the pin)
# The table is the database's (see `new_PL_mutexes`); as upstream, the answer is true when any owner holds it (`lock_count > 0`).
"Is the L_* mutex `id` held, by any owner? (pl-thread.h `holdsLock`, meant for assertions)"
function holdsLock(gd::PL_global_data, id::Int)::Bool
    return gd.mutexes[id + 1].lock_count > 0
end

# ORIGINAL (S13DICTLK): a reader that upstream lets walk a lock-free table without the lock, or with a lock it may already hold.
# Upstream's mutexes are not recursive and neither is `countingMutexLock`; the kernel's tables are `Dict`s, so such a reader takes
# the mutex itself unless this task holds it.
"`PL_LOCK(id)` unless the running task holds it; true if it was taken here (release with `PL_UNLOCK_taken`)."
function PL_LOCK_unheld(gd::PL_global_data, id::Int)::Bool
    cm = gd.mutexes[id + 1]
    (gd.thread_enabled && (@atomic cm.owner) !== current_task()) || return false
    countingMutexLock(cm)
    return true
end

# ORIGINAL (S13DICTLK): the other half of `PL_LOCK_unheld`.
"Release the L_* mutex `id` if `PL_LOCK_unheld` took it."
function PL_UNLOCK_taken(gd::PL_global_data, id::Int, taken::Bool)::Nothing
    taken && countingMutexUnlock(gd.mutexes[id + 1])
    return nothing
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
        alone = false
        key::term_t = 0
        PL_LOCK(gd, L_THREAD)
        try
            alone = gd.statistics_threads_created - gd.statistics_threads_finished == 1 # I am alone :-(
            if alone
                gd.thread_enabled = false
            else
                key = PL_new_term_ref(ld)
                PL_put_atom(ld, key, mk_sym(T, :threads))
            end
        finally
            PL_UNLOCK(gd, L_THREAD)
        end
        alone || return PL_error(
            ld, "", 0, "Active threads", ERR_PERMISSION, mk_sym(T, :modify),
            mk_sym(T, :flag), key
        )
    end
    return true
end

# PORT: pl-thread.c alertThread
# (pl-thread.c:1831-1893 at the pin; THR-T1)
# DIVERGES: the argument is the thread's local data (`info->thread_data`; the thread table is R1) and the database. The queue-read/-write
# alert broadcasts on `ld.thread_alert_cond`, the condition the waiter sleeps on, not on the queue's `cond_var`/`drain_var`. The broadcast
# is made after L_ALERT is released: Julia's `notify` needs the condition's lock, which the waiter holds when it takes L_ALERT. C
# broadcasts on a queue's condition without the queue's mutex, which another thread may hold while it runs a signal's goal and waits for
# L_THREAD, held by our caller: the broadcast on a queue never waits for that lock, a task makes it when the lock is not free. The
# ALERT_LOCK_CV case (`thread_wait_signal`) broadcasts on the same field, the waiter's `signal.alert_cv` and `alert_mtx` being one
# `Threads.Condition` here; the order is C's (L_ALERT released, then the condition's lock, as `alert_mtx` before L_ALERT). The fence
# before the type test stands for C's `ATOMIC_OR` on the pending mask (a full barrier): the raiser's write of the mask must not be
# ordered after its read of the type. The unconditional `cnd_broadcast(&ld->signal.alert_cv)` after the switch is not made
# (the condition exists only while the waiter waits). No `pthread_kill` branch. On Windows
# the message `WM_SIGNALLED` is posted to the OS thread the engine started on: it ends the wait of `Pause` there. Returns 1 (true)
# when a waiter was alerted or a message was posted, -1 otherwise.
"""
    alertThread(gd, ld) -> Int

Wake the thread whose local data is `ld` when it waits on a message queue (pl-thread.c `alertThread`): 1 if it was alerted, -1 if it
waits on nothing.
"""
function alertThread(gd::PL_global_data, ld::PL_local_data)::Int
    Threads.atomic_fence()                          # (ATOMIC_OR on the mask is a full barrier in C; see above)
    if ld.thread_alert_type != 0                    # if ( ld->thread.alert.type )
        PL_LOCK(gd, L_ALERT)                        # PL_LOCK(L_ALERT);
        type = ld.thread_alert_type
        cond = ld.thread_alert_cond
        done =
            (type == ALERT_QUEUE_RD || type == ALERT_QUEUE_WR || type == ALERT_LOCK_CV) &&
            cond !== nothing  # case ALERT_QUEUE_RD / ALERT_QUEUE_WR / ALERT_LOCK_CV
        PL_UNLOCK(gd, L_ALERT)                      # PL_UNLOCK(L_ALERT);
        if cond !== nothing && done
            if type == ALERT_LOCK_CV || trylock(cond)
                type == ALERT_LOCK_CV && lock(cond) # mtx_lock(&ld->signal.alert_mtx)
                try
                    notify(cond; all=true)          # cv_broadcast(...)
                finally
                    unlock(cond)
                end
            else
                Threads.@spawn _alert_broadcast(cond)
            end
        end
        done && return 1                            # if ( done ) return true;
    end
    @static if Sys.iswindows()
        info = ld.thread_info
        if info !== nothing && info.has_tid         # if ( info->w32id )
            win32_post_thread_message(info.tid, WM_SIGNALLED)   # it can fail if the thread is being created
            return 1
        end
    end
    return -1
end

# ORIGINAL: `cv_broadcast` on a queue's condition whose lock is not free (`alertThread`): made by a task of its own, once it has the lock.
"Wake every thread waiting on `cond` (one of them when `every` is false), waiting for its lock first (the task `alertThread` starts)."
function _alert_broadcast(cond::Threads.Condition, every::Bool=true)::Nothing
    lock(cond)
    try
        notify(cond; all=every)
    finally
        unlock(cond)
    end
    return nothing
end

# ORIGINAL: `cv_broadcast` and `cv_signal` where the caller may not hold the condition's lock: `pthread_cond_broadcast` needs none, `notify`
# of a Julia condition does. Upstream does not wait for the lock at such a place, and neither does this: a lock that is not free is waited for
# by a task of its own.
"Wake every thread waiting on `cond` (one of them when `every` is false) without waiting for its lock."
function _cv_wake(cond::Threads.Condition, every::Bool)::Nothing
    if trylock(cond)
        try
            notify(cond; all=every)
        finally
            unlock(cond)
        end
    else
        Threads.@spawn _alert_broadcast(cond, every)
    end
    return nothing
end

# ---- THE CURRENT ENGINE: THE TASK-LOCAL SLOT, `PL_set_engine` AND ATTACH (THR-T3, pl-thread.c, pl-thread.h at 18168e62; design row R2 (c)) ----
# Upstream keeps the engine a thread runs in a thread-local slot (`TLD_KEY PL_ldata`, pl-thread.h:423-426) that `PL_set_engine` and `TLD_set_LD`
# write and every `GET_LD` reads. Here the slot is the calling Julia task's (task-local storage under `PL_ldata`). Decision R2 (c): the local
# data stays an ARGUMENT everywhere the kernel runs; the slot is written ONLY where the engine of thread 1 is made (`_TLD_set_main!`, S13MAINLD), at
# attach (`PL_thread_attach_engine`, through `copy_local_data!` and `initialise_thread`), at `PL_set_engine` and when a thread starts, and read
# only by the entries that have no `ld` argument (`PL_thread_self()`, `PL_current_engine`, attach, destroy, and those that have the database
# only: `_database_ld`). `PL_next_solution` does NOT bind or restore it (no store on the query hot path).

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
# DIVERGES: the slot is the calling Julia task's (see `GLOBAL_LD`); `nothing` clears it (upstream: NULL). `ld` is `@nospecialize`: the C stores
# a pointer, whatever it points at, and the callers that put back what `GLOBAL_LD` gave them (`freePrologThread!`, `suspend_interactor`,
# `boot_global_data`) know no more of it than its declared type: one body for all of them, so that call is no runtime dispatch.
"Make `ld` the calling Julia task's current local data (pl-thread.h `TLD_set_LD`)."
function TLD_set_LD(@nospecialize(ld::Union{Nothing, AbstractLocalData}))::Nothing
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

# ORIGINAL (S13MAINLD): `TLD_set_LD(&PL_local_data)` and `set_system_thread_id(info)` of `initPrologThreads` (pl-thread.c:1022, :1040 at the
# pin). Upstream's main engine is a static the function fills in; here the thread table is made with the database and the engine of
# thread 1 after it, so its maker writes the slot (`PL_local_data{T}(gd)`, src/pl-global.jl), and `PL_initialise!`, which makes its caller the
# main thread, writes it again. A task attached to another thread of `gd` keeps the engine it has.
# The C has one main engine: `PL_ENGINE_MAIN`, `threads[1]->thread_data` and the main thread's slot are all `&PL_local_data`. The host may make
# several with `PL_local_data{T}(gd)`, which share the record of thread 1 (`thread_state.host_engines`). Which one is the main engine:
# (1) the record holds one: `threads_ready` is true, and `initPrologThreads` returns before it writes anything. The slot stays.
# (2) it holds none: nothing named the main engine yet, and the one made last is it, as `PL_cleanup` clears `PL_local_data` and the next
# `PL_initialise` fills it in anew; so the open count is 1 again. `_set_main_engine!` then enters the engine that is named first and gives it
# the slot of the calling task. So `PL_set_engine`, attach and destroy find in the slot the engine the record holds, as in the C.
"Make `ld`, an engine of thread 1 of `gd`, the calling task's current one, as pl-thread.c `initPrologThreads` does for the main thread."
function _TLD_set_main!(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    info = ld.thread_info
    data = info.thread_data
    (data === nothing || data === ld) || return nothing         # if ( threads_ready ) return;
    me = GET_LD(gd)
    (me === nothing || me.thread_info === info) || return nothing
    TLD_set_LD(ld)                                  # TLD_set_LD(&PL_local_data)
    me === ld || (info.open_count = 1)              # info->open_count = 1
    set_system_thread_id(info)
    return nothing
end

# ORIGINAL (S13MAINLD): upstream's `LD` where the kernel's caller has the database only and reads. A task attached to nothing has no engine, as
# there. A process may hold several databases, upstream one: a task whose slot names the engine of ANOTHER database works for both,
# and the slot holds one, so for `gd` it is the engine of thread 1, if the record holds one (`_set_main_engine!`).
"The engine of the calling task for the database `gd`: the one it is attached with, or the main engine when it is attached to another database; `nothing` for a task attached to none."
function _database_ld(gd::PL_global_data{T})::Union{Nothing, PL_local_data{T}} where {T}
    me = GET_LD(gd)
    me === nothing || return me
    GLOBAL_LD() === nothing && return nothing       # !HAS_LD
    info = gd.thread.infos[1]
    info === nothing && return nothing
    main = info.thread_data
    return main isa PL_local_data{T} ? main : nothing
end

# ORIGINAL (S13DIVHTTP2): the `GET_LD` of a stream's callbacks. They run in the engine of the calling thread, not in the one
# that opened the stream: a CGI stream is passed from thread to thread (cgi_stream.c, the note on the work-flow), and the
# chunk extensions are a term reference of the caller. A task attached to no engine of `gd` (upstream reads a null `LD` there) runs that of
# the first thread record, else the opener's.
"The engine of the calling thread in the database `gd`, for a callback of a stream the engine `ld` opened."
function _callback_ld(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::PL_local_data{T} where {T}
    me = GET_LD(gd)
    me === nothing || return me
    info = gd.thread.infos[1]
    (info === nothing || ld.thread_info === info) && return ld
    main = info.thread_data
    main === nothing && return ld
    return main isa PL_local_data{T} ? main : ld
end

# ORIGINAL (S13ARCH): `_callback_ld` from the engine alone, for `_closing_ld` (src/os/pl-stream.jl).
_callback_ld_of(ld::PL_local_data{T}) where {T} =
    _callback_ld(_query_gd(ld), ld)::PL_local_data{T}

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
# DIVERGES: `PL_thread_info` holds one `tid`, upstream's `pid`, `w32id` or `mac_tid` (`gettid`); of `info->tid = pthread_self()` only
# macOS keeps something, the thread's Mach port, which `ThreadCPUTime` asks for. A Julia task is not tied to one OS thread: the id is that of the thread the call runs on.
"Mark the record `info` as running on the calling OS thread: `has_tid` and its OS thread id `tid` (pl-thread.c)."
function set_system_thread_id(info::PL_thread_info)::Nothing
    info.has_tid = true
    info.tid = Int(gettid())                        # info->pid = gettid()
    info.made_tid = 0
    @static if Sys.isapple()
        info.mach_port = _mac_thread_port()         # info->tid = pthread_self()
    end
    return nothing
end

# PORT: pl-thread.c system_thread_id
# (pl-thread.c:2040-2064 at the pin; the `O_PLMT` build: the `PID_IDENTIFIES_THREAD` branch)
# DIVERGES: the NULL `info` of upstream (`LD->thread.info`) is the method on the engine `ld`; no `LD` gives -1 upstream (not reachable
# here: an engine names its record).
"The OS id of the thread of the record `info`, upstream's `info->pid` (pl-thread.c)."
system_thread_id(info::PL_thread_info)::Int = info.tid

"The OS id of the thread of the calling engine's record, `system_thread_id(NULL)` (pl-thread.c)."
system_thread_id(ld::PL_local_data)::Int = ld.thread_info.tid

"The first number above every OS thread id of Linux and Windows (32 bits): see `_distinct_os_id!`."
const SHARED_OS_ID_BASE = Int(typemax(UInt32)) + 1

# ORIGINAL (S13UDP1104): the reader of `made_tid`.
"What thread_property/2 reports as the `system_thread_id` of `info` (`_distinct_os_id!`)."
_reported_tid(info::PL_thread_info)::Int = info.made_tid == 0 ? info.tid : info.made_tid

# ORIGINAL (S13UDP1104): upstream's threads are pthreads, so two live ones never have one OS id; `library(udp_broadcast)`'s test compares the
# id of the proxy that restarts with the id of the one that starts it, which still runs.
# DIVERGES: R5 (a): the task of a new Prolog thread may start on the OS thread another live Prolog thread started on. It then reports
# `SHARED_OS_ID_BASE + pl_tid` (`made_tid`), no OS id, for as long as it lives. `info.tid` stays the OS thread's (CPU time, affinity).
"Keep what thread_property/2 reports as the `system_thread_id` of `info` different from what it reports for every other live thread."
function _distinct_os_id!(gd::PL_global_data{T}, info::PL_thread_info{T})::Nothing where {T}
    PL_LOCK(gd, L_THREAD)
    ts = gd.thread
    for i in 1:highest_thread_id(ts)
        other = ts.infos[i]
        if other !== nothing && other !== info && other.has_tid &&
            _reported_tid(other) == info.tid
            info.made_tid = SHARED_OS_ID_BASE + info.pl_tid
            break
        end
    end
    PL_UNLOCK(gd, L_THREAD)
    return nothing
end

# PORT: pl-thread.c detach_engine
# DIVERGES: `tid` is upstream's `pid`, `w32id` or `mac_tid`; the `pthread_t` and `c_stack` are not part of `PL_thread_info`.
"Mark the engine `e` as running on no thread (pl-thread.c)."
function detach_engine!(e::PL_local_data)::Nothing
    e.thread_info.has_tid = false                   # info->has_tid = false
    e.thread_info.tid = Sys.islinux() ? -1 : 0      # info->pid = -1; info->w32id = 0; info->mac_tid = 0
    return nothing
end

# PORT: pl-thread.c PL_set_engine
# DIVERGES: (1) returns `(code, old)` (upstream: the code, and `*old` through the pointer). (2) `PL_ENGINE_MAIN` names the main
# engine, which the database does not hold (the record of thread 1 has no local data, `PL_thread_info`): the caller passes it as
# `ldmain`, and `PL_ENGINE_MAIN` without it answers `PL_ENGINE_INVAL`; `PL_ENGINE_NONE` as the argument is `PL_ENGINE_INVAL` (upstream
# reads through the pointer 0x3). (3) an engine whose record is UNUSED or that has no database (`GD` not set)
# is invalid too: `free_thread_info` frees the data of a thread that never ran and leaves its record UNUSED. (4) `new->thread.info->tid = pthread_self()` is `set_system_thread_id`.
# The slot is the calling Julia task's. The main record's `has_tid` is true, so `PL_set_engine(PL_ENGINE_MAIN, ldmain)` answers
# `PL_ENGINE_INUSE`, as upstream does while the main thread runs, in the main thread too (the name `PL_ENGINE_MAIN` is not `current`);
# once the main thread left its engine (`PL_set_engine(nothing)`) any task can take it.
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
        if current !== nothing                      # SYNC: 10.1.21
            cur = current::PL_local_data
            # the engine goes idle; a dynamic call: the slot of the task does not know the term type of its engine
            (@atomic cur.magic) == LD_MAGIC && cur.query == 0 &&
                Base.invokelatest(idleLocalSweep, cur)
        end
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
        try
            if new !== nothing
                e = new::PL_local_data
                if (@atomic e.magic) != LD_MAGIC || e.thread_info.status == PL_THREAD_UNUSED   # if ( new->magic != LD_MAGIC )
                    return (PL_ENGINE_INVAL, current)
                end
                if e.thread_info.has_tid                            # if ( new->thread.info->has_tid )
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
        finally
            gd !== nothing && PL_UNLOCK(gd, L_THREAD)               # PL_UNLOCK(L_THREAD);
        end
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

# ORIGINAL: the engine in hand (`current`, `me`, `e`) is `Union{Nothing, AbstractLocalData}`, its term type is not known where it is put back: `invoke` names the one method of
# `PL_set_engine`, so the call is no runtime dispatch (JET). `PL_set_engine(e, NULL)`.
# `@nospecialize(e)`: a helper whose declared parameter is a Union holding an abstract type is not specialised, so its call sites stayed runtime dispatch
# (JET, measured 2026-12-18 with `report_opt` on a probe: helper with the Union 1 report, `@nospecialize` helper 0, `invoke` written at the site 0).
"Attach the calling task to the engine `e`, whose term type is not known (`PL_set_engine(e, NULL)`); answers `(code, old)` as `PL_set_engine` does."
function _set_engine(
    @nospecialize(e::Union{Nothing, AbstractLocalData, PL_engine_special})
)::Tuple{Int, Union{Nothing, AbstractLocalData}}
    return invoke(
        PL_set_engine,
        Tuple{
            Union{Nothing, AbstractLocalData, PL_engine_special},
            Union{Nothing, AbstractLocalData}
        },
        e, nothing
    )
end

# PORT: pl-thread.c initialise_thread
# (pl-thread.c:641-662 at the pin)
# DIVERGES: `initPrologStacks`, `initPrologLocalData` and `initAltSignalStack` are done by `alloc_thread`'s
# `_bare_local_data` (the stacks exist when the record is made); the slot, the limit of the stacks and the magic are written here. The record's
# limit is in bytes, the local data's in positions (words); a database without options (`stackLimit` 0) keeps the default of the new local
# data. The record holds no `table_space`: its reader takes `gd.options.tableSpace` (src/pl-tabling.jl).
"Start the thread `info`: its local data becomes the calling task's current one (pl-thread.c)."
function initialise_thread(info::PL_thread_info{T})::Bool where {T}
    @assert info.thread_data !== nothing "initialise_thread: no local data"      # assert(info->thread_data)
    ld = info.thread_data::PL_local_data{T}
    TLD_set_LD(ld)                                  # TLD_set_LD(info->thread_data)
    if info.stack_limit == 0                        # if ( !info->stack_limit ) info->stack_limit = GD->options.stackLimit
        info.stack_limit = _query_gd(ld).options.stackLimit
    end
    if info.stack_limit != 0                        # initPrologStacks(info->stack_limit), in positions
        ld.stacks_limit = min(info.stack_limit ÷ 8, typemax(Int) >> 8)
    end
    @atomic ld.magic = LD_MAGIC                     # info->thread_data->magic = LD_MAGIC
    return true
end

# ORIGINAL: the assignment of the `restraint` struct, which is a mutable record here.
"Copy the tabling restraints `from` into `to`."
function copy_restraint!(to::tbl_restraint{T}, from::tbl_restraint{T})::Nothing where {T}
    to.max_table_subgoal_size_action = from.max_table_subgoal_size_action
    to.max_table_subgoal_size = from.max_table_subgoal_size
    to.max_table_answer_size_action = from.max_table_answer_size_action
    to.max_table_answer_size = from.max_table_answer_size
    to.max_answers_for_subgoal_action = from.max_answers_for_subgoal_action
    to.max_answers_for_subgoal = from.max_answers_for_subgoal
    to.max_incomplete_subgoals_action = from.max_incomplete_subgoals_action
    to.max_incomplete_subgoals = from.max_incomplete_subgoals
    to.max_scc_subgoals_action = from.max_scc_subgoals_action
    to.max_scc_subgoals = from.max_scc_subgoals
    return nothing
end

# PORT: pl-thread.c copy_local_data
# DIVERGES: only the members the kernel's `PL_local_data` has are copied: the prompts, the source and typein modules, `encoding`, the debug status
# (`debugging`, `tracing`, `skiplevel`, `showContext`, `leashing`, `visible`, `styleCheck`; `suspendTrace` and `retryFrame` are 0 in a new local data, as upstream sets them after the copy), the Prolog flags
# `mask`, `occurs_check`, `incomparable_error`, `access_level`, `unknown_option`, `arith.rat`, `gmp.max_integer_size` and `arith.f.flags`,
# the tripwire of the string buffers, the tabling pool (a pool of its own, with the name and the limit), the restraints and `table_flags`
# (S13RESATOM3). `in_assert_propagation`, `waiting_for` and `predicate_references` are those of a new local data. The thread's own message queue is made last since THR-T8
# (`init_message_queue(&ldnew->thread.messages, attr->max_queue_size)`). The new thread acquires the
# current locale of its creator. The standard streams are `copyStandardStreams`' (pl-file.c). `caller` is upstream's `LD`: the slot's local data, except in thread_create/3, which has its
# engine as an argument (the main thread's need not be in the slot).
# The first lines (`if ( !LD ) TLD_set_LD(ldnew)`) write the slot as upstream.
"Copy the settings a new thread inherits from `ldold` into `ldnew` (pl-thread.c)."
function copy_local_data!(
    ldnew::PL_local_data{T}, ldold::PL_local_data{T}, attr::PL_thread_attr,
    caller::Union{Nothing, PL_local_data{T}}=GET_LD(_query_gd(ldold))
)::Nothing where {T}
    gd = _query_gd(ldold)
    if caller === nothing                           # if ( !LD ) TLD_set_LD(ldnew);
        TLD_set_LD(ldnew)
        caller = ldnew
    end
    PL_register_atom(ldold, ldold.prompt_current)   # PL_register_atom(ldold->prompt.current)
    ldnew.prompt_current = ldold.prompt_current     # ldnew->prompt = ldold->prompt;
    ldnew.prompt_first = ldold.prompt_first
    if ldold.prompt_first !== nothing
        PL_register_atom(ldold, ldnew.prompt_first::T)  # PL_register_atom(ldnew->prompt.first)
    end
    ldnew.prompt_first_used = ldold.prompt_first_used
    ldnew.prompt_next = ldold.prompt_next
    copyStandardStreams(caller, ldnew, ldold, attr.flags)   # copyStandardStreams(ldnew, ldold, attr->flags);
    ldnew.modules_source = ldold.modules_source     # ldnew->modules = ldold->modules;
    ldnew.modules_typein = ldold.modules_typein
    ldnew.encoding = ldold.encoding                 # ldnew->encoding = ldold->encoding;
    ldnew.debugstatus_skiplevel = ldold.debugstatus_skiplevel   # ldnew->_debugstatus = ldold->_debugstatus;
    ldnew.debugstatus_tracing = ldold.debugstatus_tracing
    ldnew.debugstatus_debugging = ldold.debugstatus_debugging
    ldnew.debugstatus_showContext = ldold.debugstatus_showContext
    ldnew.debugstatus_leashing = ldold.debugstatus_leashing
    ldnew.debugstatus_visible = ldold.debugstatus_visible
    ldnew.debugstatus_styleCheck = ldold.debugstatus_styleCheck
    if ldold.debugstatus_skiplevel != SKIP_VERY_DEEP
        ldnew.debugstatus_debugging = false
        ldnew.debugstatus_tracing = false
        ldnew.debugstatus_skiplevel = SKIP_VERY_DEEP
    end
    pool = ldold.tabling.node_pool                  # alloc_pool *pool = ldold->tabling.node_pool
    if pool !== nothing
        ldnew.tabling.node_pool = new_alloc_pool(pool.name, pool.limit)
    end
    ldnew.fli.string_buffers.tripwire = ldold.fli.string_buffers.tripwire
    locale = ldold.locale_current                   # ldnew->locale.current = acquireLocale(ldold->locale.current)
    ldnew.locale_current = locale === nothing ? nothing : acquireLocale(locale)
    ldnew.prolog_flag_mask = ldold.prolog_flag_mask
    ldnew.prolog_flag_occurs_check = ldold.prolog_flag_occurs_check
    ldnew.prolog_flag_incomparable_error = ldold.prolog_flag_incomparable_error
    ldnew.prolog_flag_access_level = ldold.prolog_flag_access_level
    ldnew.prolog_flag_unknown_option = ldold.prolog_flag_unknown_option
    ldnew.arith_max_rational_size = ldold.arith_max_rational_size   # ldnew->arith.rat = ldold->arith.rat;
    ldnew.arith_max_rational_size_action = ldold.arith_max_rational_size_action
    ldnew.gmp_max_integer_size = ldold.gmp_max_integer_size         # ldnew->gmp.max_integer_size = ldold->gmp.max_integer_size;
    ldnew.arith_f_flags = ldold.arith_f_flags       # ldnew->arith.f = ldold->arith.f;
    ldnew.prolog_flag_table = copyPrologFlagTable(gd, ldold)    # copyHTableWP(ldold->prolog_flag.table), under L_PLFLAG
    copy_restraint!(ldnew.tabling.restraint, ldold.tabling.restraint)   # ldnew->tabling.restraint = ldold->tabling.restraint;
    ldnew.table_flags_compile_threshold = ldold.table_flags_compile_threshold
    ldnew.table_flags_drop_intermediate = ldold.table_flags_drop_intermediate
    ldnew.tabling.in_assert_propagation = false
    if !ldnew.thread_info.debug                     # if ( !ldnew->thread.info->debug )
        ldnew.debugstatus_tracing = false
        ldnew.debugstatus_debugging = false
        setPrologRunMode!(ldnew, RUN_MODE_NORMAL)
    end
    mq = message_queue{T}()
    init_message_queue!(mq, attr.max_queue_size)    # init_message_queue(&ldnew->thread.messages, attr->max_queue_size) (THR-T8)
    ldnew.thread_messages = mq
    init_predicate_references!(ldnew)
    cov = ldold.coverage.data
    if cov !== nothing && (cov.flags & COV_TRACK_THREADS) != 0      # ison(ldold->coverage.data, COV_TRACK_THREADS)
        share_coverage_data(cov)
        ldnew.coverage.data = cov
        ldnew.coverage.active = ldold.coverage.active
    end
    return nothing
end

# PORT: pl-thread.c PL_thread_attach_engine
# DIVERGES: (1) `ldmain` is an argument: it names the database, and it is the engine the new one copies only while the record of thread 1 holds
# no local data; else that record's is copied, as upstream (`GD->thread.threads[1]->thread_data`). (2) `errno` is set right before the
# return, after the slot is cleared (`Libc.errno`). (3) `alloc_thread` cannot fail (the table grows). (4) `info.task` (ORIGINAL) is the calling task when the
# thread can be joined: upstream's `info->tid` is then the calling pthread. `attr.table_space` is read by neither (the record's zero becomes
# the option's in `initialise_thread`; see there). (5) `$thread_init/0` is called when the system module has a visible procedure of that name, as in
# `start_thread` (`GD->procedures` has no slot for it). (6) the exception the alias test raises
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
        if cur.thread_info.open_count + 1 == 0      # the count is an Int (upstream: `unsigned short`): it does not get there
            Libc.errno(EINVAL)
            return -1
        end
        cur.thread_info.open_count += 1             # LD->thread.info->open_count++
        return cur.thread_info.pl_tid
    end
    if !gd.thread_enabled || gd.halt_cleaning != CLN_NORMAL     # if ( !GD->thread.enabled || GD->halt.cleaning != CLN_NORMAL )
        Libc.errno(EPERM)
        return -1
    end
    _set_main_engine!(gd, ldmain)                   # threads[1]->thread_data, set upstream at initPrologThreads
    info = alloc_thread(gd)                         # if ( !(info = alloc_thread()) ) return -1;
    main = gd.thread.infos[1]                       # ldmain = GD->thread.threads[1]->thread_data
    if main !== nothing && main.thread_data !== nothing
        ldmain = main.thread_data::PL_local_data{T}
    end
    ldnew = info.thread_data::PL_local_data{T}
    ldnew.GD = gd
    attr === nothing && (attr = PL_thread_attr())   # if ( !attr ) attr = &abuf;
    attr.stack_limit != 0 && (info.stack_limit = attr.stack_limit)
    info.cancel = attr.cancel                       # info->cancel = attr->cancel
    info.goal = nothing
    info.module_ = MODULE_user(gd).index            # info->module = MODULE_user
    info.detached = (attr.flags & PL_THREAD_NOT_DETACHED) == 0
    info.open_count = 1
    copy_local_data!(ldnew, ldmain, attr)
    if !initialise_thread(info)
        free_thread_info(gd, info)
        Libc.errno(ENOMEM)
        return -1
    end
    set_system_thread_id(info)
    _distinct_os_id!(gd, info)
    _keep_cputime_base!(gd, info)
    info.detached || (info.task = current_task())   # what pthread_join(info->tid) waits for
    info.class = mk_sym(
        T, attr.thread_class === nothing ? :user : Symbol(attr.thread_class)
    )   # info->class = ATOM_user
    _register_class!(gd, info.class::T)             # PL_new_atom(attr->thread_class): the record's reference
    PL_LOCK(gd, L_THREAD)
    info.status = PL_THREAD_RUNNING
    PL_UNLOCK(gd, L_THREAD)
    alias = attr.alias
    if alias !== nothing                            # if ( attr->alias )
        if !aliasThread!(
            ldnew, info.pl_tid, mk_sym(T, :thread),
            mk_sym(T, _sym_of_text(alias))
        )
            free_thread_info(gd, info)
            TLD_set_LD(nothing)                     # TLD_set_LD(NULL)
            Libc.errno(EPERM)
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
    init0 = visibleProcedure(gd, mk_sym(T, Symbol("\$thread_init")), 0, MODULE_system(gd))
    if init0 !== nothing                            # (void)PL_call_predicate(MODULE_system, PL_Q_NORMAL, PROCEDURE_dthread_init0, 0)
        PL_call_predicate(gd, ldnew, MODULE_system(gd), PL_Q_NORMAL, init0, 0)
    end
    return info.pl_tid
end

# PORT: pl-thread.c PL_thread_at_exit
# DIVERGES: the database and the local data are arguments (`GET_LD`); `func` is a Julia callable called as `func(gd, ld, closure)` (upstream:
# `void (*function)(void *)` called with the closure, `LD` implicit), kept for the database's life (see `register_event_function`). The
# `global` flag is `is_global`. A global function is registered on the list of `thread_exit` (`GD->event.hook.onthreadexit`) and runs for
# every engine that is destroyed, a local one on the list of `this_thread_exit` (`LD->event.hook.onthreadexit`: the list of `ld`, the
# thread that registers), at the head of its list (`last` false, as upstream), before the Prolog listeners that are registered later.
"Run `func(gd, ld, closure)` when this thread (`is_global` false) or any thread (true) exits, while Prolog queries still work (pl-thread.c)."
function PL_thread_at_exit(
    gd::PL_global_data{T}, ld::PL_local_data{T}, func, closure, is_global::Bool
)::Bool where {T}
    loc = event_location{T}(is_global ? PLEV_THREAD_EXIT : PLEV_THIS_THREAD_EXIT, nothing)
    return register_event_function(
        gd, ld, loc, nothing, false, func, closure, 0, EV_CALLBACK_VOID
    )
end

# PORT: pl-thread.c free_prolog_thread
# DIVERGES: the database is read from the local data; a local data with no database has no thread to free.
"Free the thread whose local data is `ld`: `freePrologThread!` with `after_fork` false (pl-thread.c)."
function free_prolog_thread(ld::PL_local_data{T})::Nothing where {T}
    gd = ld.GD
    gd === nothing || freePrologThread!(gd, ld, false)
    return nothing
end

# PORT: pl-thread.c PL_thread_destroy_engine
# DIVERGES: a record that does not hold this engine (the main thread's before `_set_main_engine!`, or one the host made beside the main
# engine; upstream's always holds it) is not freed: only the slot is cleared. The main thread's own, once it holds the engine, is freed as any other: upstream's assertion in
# `freePrologThread` (one thread is left) then fails when no other thread runs. `free_prolog_thread` is called through `Base.invokelatest`, an inference barrier: a call on the abstract
# engine makes inference go through all it reaches (the listeners, so the whole engine) with the term type free (JET, measured 2026-12-23).
"Leave the engine the calling task is attached to: its open count falls, and at 0 the thread is freed (`free_prolog_thread`) and the slot cleared; false when attached to none (pl-thread.c)."
function PL_thread_destroy_engine()::Bool
    ld = GLOBAL_LD()                                # GET_LD
    ld isa PL_local_data || return false            # return false: we had no thread
    info = ld.thread_info
    info.open_count -= 1                            # if ( --LD->thread.info->open_count == 0 )
    if info.open_count == 0
        info.has_tid = false
        if info.thread_data === ld                  # the engine's term type is not known here: see DIVERGES
            Base.invokelatest(free_prolog_thread, ld)               # free_prolog_thread(LD)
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
    claimed::Bool                                           # Being taken; see get_message!() (SYNC: 10.1.21)
end

# PORT: pl-thread.c create_thread_message
# (pl-thread.c:4562-4579 at the pin: `compileTermToHeap(msg, R_NOLOCK)`, then `allocHeap`; `next = NULL`,
# `message = rec`, `key = getIndexOfTerm(msg)`)
# DIVERGES: the message is returned, never NULL: `compileTermToHeap` (src/pl-rec.jl) has no failing path and the
# allocation of the struct cannot fail; `freeRecord` on a failed allocation is
# left out with it. `sequence_id` is 0 until `queue_message` numbers the message (upstream leaves it unset). The key takes no
# reference: its atom is one of the record's, which `markAtomsMessageQueue` marks.
"Record the term `msg` and make the queue message of it, with the index key of the term (pl-thread.c)."
function create_thread_message(
    ld::PL_local_data{T}, msg::term_t
)::thread_message{T} where {T}
    rec = compileTermToHeap(ld, msg, R_NOLOCK)
    if ld.atoms_local.live != 0                         # SYNC: 10.1.21. atom-GC marks, the local sweep does not: promote
        atoms = ld.atoms
        markAtomsRecord(ld, rec, a -> promoteAtomIfLocal(atoms, a, ld))
    end
    return thread_message{T}(nothing, rec, getIndexOfTerm(ld, msg), UInt64(0), false)
end

# PORT: pl-thread.c free_thread_message
# DIVERGES: the memory is the garbage collector's, and `freeRecord` of an `R_NOLOCK` record gives no atom back: the message drops it (upstream tests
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

# ── gettid and the shutdown timer's handler (pl-thread.c:129-133, :1126-1140 at the pin) ────────────────────────

"The number of the `gettid` system call: Linux x86-64 186, aarch64 178 (`<asm/unistd.h>` `__NR_gettid`)."
const SYS_gettid =
    if Sys.ARCH === :x86_64
        186
    elseif Sys.ARCH === :aarch64
        178
    else
        error("no __NR_gettid for $(Sys.ARCH)")
    end

# PORT: pl-thread.c _syscall0 as gettid
# DIVERGES: `_syscall0(pid_t, gettid)` is the macro of `<syscall.h>` (a libc without a `gettid` function: `HAVE_GETTID_MACRO`) that makes
# `pid_t gettid(void)` as `syscall(__NR_gettid)`; this is that function, the number per architecture (`SYS_gettid`), the result an `Int32`
# (`pid_t`).
"The kernel's thread id of the calling thread: the `gettid` system call (pl-thread.c `_syscall0(pid_t, gettid)`)."
gettid()::(Sys.isapple() ? Int : Int32) = @static if Sys.iswindows()
    (@ccall "kernel32".GetCurrentThreadId()::UInt32) % Int32    # info->w32id = GetCurrentThreadId()
elseif Sys.isapple()
    _mac_threadid() % Int                                       # uint64_t mac_tid
else
    ccall(:syscall, Clong, (Clong,), SYS_gettid) % Int32
end

# ORIGINAL (S13PLAT2): `pthread_threadid_np(NULL, &info->mac_tid)` of `set_system_thread_id`.
@static if Sys.isapple()
    function _mac_threadid()::UInt64
        tid = Ref{UInt64}(0)
        @ccall pthread_threadid_np(C_NULL::Ptr{Cvoid}, tid::Ref{UInt64})::Cint
        return tid[]
    end

    "The Mach port of the calling thread: `pthread_mach_thread_np(pthread_self())`."
    _mac_thread_port()::UInt32 = @ccall pthread_mach_thread_np(
        (@ccall pthread_self()::Ptr{Cvoid})::Ptr{Cvoid}
    )::UInt32

    "`thread_info(port, THREAD_BASIC_INFO, info, count)`: the ten integers of `struct thread_basic_info`, or `nothing`."
    function _mac_thread_basic_info(port::UInt32)::Union{Nothing, Vector{Int32}}
        info = zeros(Int32, 10)                             # THREAD_BASIC_INFO_COUNT
        count = Ref{UInt32}(length(info))
        rc = @ccall thread_info(
            port::UInt32, 3::Cint, info::Ptr{Int32}, count::Ref{UInt32}     # THREAD_BASIC_INFO
        )::Cint
        return rc == 0 ? info : nothing                     # KERN_SUCCESS
    end
end

# ORIGINAL (S13PLAT3): the arithmetic of the `HAVE_MACH_THREAD_ACT_H` form of `ThreadCPUTime` (pl-thread.c:7954-7982): `user_time` and
# `system_time` are the first two members of `struct thread_basic_info` (<mach/thread_info.h>), each (seconds, microseconds).
"The user or system seconds (`which`) in the `struct thread_basic_info` integers `info`."
_mach_cpu_seconds(info::Vector{Int32}, which::Int)::Float64 =
    which == CPU_SYSTEM ? info[3] + info[4] / 1.0e6 : info[1] + info[2] / 1.0e6

"The flag of a shutdown wait: pl-thread.c's file static `exit_wait_timeout`, caller-owned."
mutable struct exit_wait_state
    exit_wait_timeout::Bool
end

exit_wait_state() = exit_wait_state(false)

# PORT: pl-thread.c dummy_handler
# DIVERGES: the handler of the SIGALRM that the shutdown wait arms with `setitimer` where the C build has no `sem_timedwait`
# (`USE_TIMER_WAIT`: not the Linux build, which waits with `sem_timedwait`); no signal is installed here. The static
# `exit_wait_timeout` is the caller-owned `st`; no debug message.
"The handler of the shutdown wait's alarm: the grace period is over, set `st.exit_wait_timeout` (pl-thread.c `dummy_handler`)."
function dummy_handler(st::exit_wait_state, sig::Int)::Nothing
    st.exit_wait_timeout = true                         # exit_wait_timeout = true
    return nothing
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
# `is_signalled_unblocked` is THR-T1's (src/pl-inline.jl).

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
# fields anonymous / initialized / destroyed / type, mutex, cond_var, drain_var, gc_mutex; SYNC: 10.1.21: pins)
# DIVERGES: the synchronisation fold (above). `id` is the queue's atom (`nothing`: NULL_ATOM); `head`/`tail` are `thread_message`s
# (`nothing`: NULL) of the linked list upstream has, NOT a vector of records; `size`, `max_size` and the three counts are `Int`
# (`size_t`, `int`); `type` is a `UInt8` (the 2-bit field); `drain_var` is made for every queue
# (SYNC: 10.1.21: `max_size` may be changed). `gc_mutex` (`O_ATOMGC`) is kept: `get_message!` takes it around the unlink.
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
    pins::Int                                           # # pin_message_queue() (SYNC: 10.1.21)
    anonymous::Bool                                     # <message_queue>(0x...)
    initialized::Bool                                   # Queue is initialised
    destroyed::Bool                                     # Thread is being destroyed
    type::UInt8                                         # QTYPE_*
    mutex::ReentrantLock                                # Message queue mutex
    cond_var::Threads.Condition                         # condvar for reading
    drain_var::Threads.Condition                        # condvar for writing
    gc_mutex::ReentrantLock                             # Atom GC scanning synchronization
end

# ORIGINAL: the zeroed struct `memset(queue, 0, sizeof(*queue))` leaves, before `init_message_queue!` (C allocates the memory
# apart from the initialisation; a Julia struct needs its lock and condition at construction).
function message_queue{T}() where {T}
    m = ReentrantLock()
    return message_queue{T}(
        nothing, nothing, UInt64(0), nothing, 0, 0, 0, 0, 0, 0, false, false, false,
        QTYPE_THREAD, m, Threads.Condition(m), Threads.Condition(m), ReentrantLock()
    )
end

# PORT: pl-thread.c init_message_queue as init_message_queue!
# (pl-thread.c:5206-5218 at the pin: memset 0, `max_size`, the two mutexes, `cv_init(cond_var)`, `cv_init(drain_var)`
# (SYNC: 10.1.21: always, `max_size` may be changed), `initialized = true`)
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
    queue.pins = 0
    queue.anonymous = false
    queue.destroyed = false
    queue.type = QTYPE_THREAD
    queue.mutex = ReentrantLock()                       # simpleMutexInit(&queue->mutex)
    queue.gc_mutex = ReentrantLock()                    # simpleMutexInit(&queue->gc_mutex)
    queue.cond_var = Threads.Condition(queue.mutex)     # cv_init(&queue->cond_var, NULL)
    queue.drain_var = Threads.Condition(queue.mutex)    # cv_init(&queue->drain_var, NULL)
    queue.initialized = true
    return nothing
end

# PORT: pl-thread.h cv_signal as cv_signal
# DIVERGES: the synchronisation fold (above): `notify` with `all=false` wakes one waiter (Julia's default wakes every one); the queue's
# lock must be held (as the mutex of a pthread condition is, by the callers).
"Wake one thread waiting on `cv` (pl-thread.h `cv_signal`)."
function cv_signal(cv::Threads.Condition)::Nothing
    notify(cv; all=false)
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

# ORIGINAL (S13CIFIX17): the end of a wait that a `Timer` bounds. `close(::Timer)` (Julia's base/asyncevent.jl) starts the close and then
# WAITS until the event loop has run the handle's close callback, and outside a threaded region only thread 1 runs that loop. A thread that
# had its message would so stand still, the queue's lock held, for as long as thread 1 is inside a C call or runs Prolog; it is for ever when
# thread 1 waits for that thread's answer (an HTTP client on the main thread, the worker of its server beside it). `pthread_cond_timedwait`
# waits for no other thread. This is the first half of `close` alone: the callback, and then the timer's task, end at the loop's next
# turn. The timer has a callback task, which keeps it alive until then.
"Stop the timer `t`, made with a callback, without waiting for the event loop."
function _timer_stop(t::Timer)::Nothing
    Base.iolock_begin()
    try
        if t.handle != C_NULL && t.isopen
            @atomic :release t.isopen = false
            ccall(:jl_close_uv, Cvoid, (Ptr{Cvoid},), t)
        end
    finally
        Base.iolock_end()
    end
    return nothing
end

# PORT: pl-thread.c cv_timedwait as cv_timedwait
# (the POSIX branch, pl-thread.c:4838-4888 at the pin; the `__WINDOWS__` branch differs only in the API it calls)
# DIVERGES: the synchronisation fold (above). Every path of upstream's `for(;;)` returns, so the loop runs once and is left out.
# A slice end already past returns at once, without releasing the lock (`pthread_cond_timedwait` with a past `abstime`). `queue`
# is read only by upstream's DEBUG output and is `nothing` (NULL) for `thread_wait/2` (THR-A26). The caller holds `cond`'s lock.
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
        # a `retry_every` or `signals` of any size: a Timer counts milliseconds in a UInt64
        timer = Timer(min(timespec_diff(api_timeout, now), 1.0e12)) do _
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
            _timer_stop(timer)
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

# PORT: pl-thread.h cv_wait as cv_wait
# (the macro `cv_wait(cv, m)` is `cv_timedwait(NULL, cv, m, NULL, NULL)`, pl-thread.h:379 at the pin)
# DIVERGES: the synchronisation fold (above): the mutex `m` is the lock of the condition `cv`; `queue` is `nothing` (NULL).
"Wait on `cv` (its lock held) until notified or the end of a 0.25 s slice; a `CV_*` code (pl-thread.h `cv_wait`)."
function cv_wait(ld::PL_local_data, cv::Threads.Condition)::Int
    return cv_timedwait(ld, nothing, cv, nothing, nothing)
end

# PORT: pl-thread.c dispatch_cond_wait as dispatch_cond_wait
# (pl-thread.c:4895-4916 at the pin)
# DIVERGES: the synchronisation fold (above); the alert record holds the condition waited on, not the queue (`ld.thread_alert_cond`, see
# `alertThread`), and is written under L_ALERT, as `thread_wait_signal`'s is.
"Wait on the queue's `cond_var` (`QUEUE_WAIT_READ`) or `drain_var` (`QUEUE_WAIT_DRAIN`); a `CV_*` code (pl-thread.c)."
function dispatch_cond_wait(
    ld::PL_local_data{T}, queue::message_queue{T}, wait::Int,
    deadline::Union{Nothing, Float64}, retry_every::Union{Nothing, Float64}
)::Int where {T}
    gd = _query_gd(ld)
    cond = wait == QUEUE_WAIT_READ ? queue.cond_var : queue.drain_var
    PL_LOCK(gd, L_ALERT)
    ld.thread_alert_cond = cond                     # LD->thread.alert.obj.queue = queue
    ld.thread_alert_type = wait == QUEUE_WAIT_READ ? ALERT_QUEUE_RD : ALERT_QUEUE_WR
    PL_UNLOCK(gd, L_ALERT)
    rc = cv_timedwait(ld, queue, cond, deadline, retry_every)
    PL_LOCK(gd, L_ALERT)
    ld.thread_alert_type = 0                        # LD->thread.alert.type = 0
    ld.thread_alert_cond = nothing                  # LD->thread.alert.obj.queue = NULL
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
    if queue.max_size != 0 && queue.size % UInt >= queue.max_size % UInt    # size_t
        queue.wait_for_drain += 1
        # SYNC: 10.1.21: max_size may have been set to 0
        while queue.max_size != 0 && queue.size % UInt >= queue.max_size % UInt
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
    # DIVERGES: a message queued while an atom GC runs is marked here (more atoms are kept): the GC may be past this queue already.
    (@atomic ld.atoms.gc_active) && markAtomsRecord(ld, msgp.message::record{T})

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
# output and the `!LD` forced exit of the `CV_INTR` arm.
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
        skipped_claimed = false

        queue.destroyed && return MSG_WAIT_DESTROYED

        while msgp !== nothing
            skip = false
            if msgp.claimed                             # another thread is taking it (SYNC: 10.1.21)
                skipped_claimed = true
                skip = true
            elseif msgp.sequence_id < seen              # Already seen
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
                    # SYNC: 10.1.21
                    unlocked = false
                    if (@atomic :monotonic ld.alerted) & ALERT_WAKEUP != 0
                        msgp.claimed = true             # Woken goals may use this queue:
                        pin_message_queue(queue)        # run them without holding its lock
                        unlock(queue.mutex)
                        unlocked = true
                    end
                    try
                        rc = foreignWakeup(ld, ex)
                        if !rc && !PL_is_variable(ld, ex)
                            PL_raise_exception(ld, ex)
                        end
                    finally                             # the caller unlocks the queue, also after a Julia error
                        if unlocked
                            lock(queue.mutex)
                            queue.pins -= 1             # the caller releases the queue
                            msgp.claimed = false
                        end
                    end
                    if unlocked
                        if queue.destroyed
                            PL_discard_foreign_frame(ld, fid)
                            return MSG_WAIT_DESTROYED
                        end
                        if rc                           # the list may have changed
                            prev = nothing
                            m = queue.head
                            while m !== msgp
                                @assert m !== nothing
                                prev = m
                                m = m.next
                            end
                        elseif queue.waiting != 0       # others may have skipped it
                            cv_broadcast(queue.cond_var)
                        end
                    end
                end

                if rc
                    if @atomic ld.atoms.gc_active       # if (GD->atoms.gc_active)
                        markAtomsRecord(ld, msgp.message::record{T})
                    end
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
                        cv_signal(queue.drain_var)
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

        skipped_claimed && (seen = UInt64(0))           # reconsider it if the claim fails (SYNC: 10.1.21)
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
    cv_destroy(queue.drain_var)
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
# the queue's id atom (upstream: the atom word). The payload of a queue blob (`mqref`, `ref->queue`) is the same number. The reference
# counts on the id atom are upstream's; the atom GC frees a queue nothing holds (`release_message_queue_ref!`). The
# blob type is registered by `initMessageQueues`, as upstream's `initPrologThreads` does (MUTEX4): right after the mutex type, before the
# record type, so its rank is upstream's.

# PORT: pl-thread.c initMessageQueues
# (pl-thread.c:5543-5548 at the pin; called at the end of `initPrologThreads`, pl-thread.c:1058)
# DIVERGES: the database's atom table is the argument; `message_queue_blob.atom_name = ATOM_message_queue` and `thread_blob.atom_name = ATOM_thread`
# are the name atoms given to the registrations (`PL_register_blob_type`, whose registration lives in the database, `blob_registration`).
# `setupProlog` calls it right after `initMutexRef`, where upstream's `do_init_atoms` reaches it (pl-atom.c:2070), so the later call of
# `initPrologThreads!` finds both types registered and does nothing. `thread_blob` is the one of THR-A23 (with `thread_handle`, below).
"Register the blob types of the message queues and of the threads in `atoms`: `message_queue`, then `thread` (pl-thread.c)."
function initMessageQueues(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, message_queue_blob, builtin_atom("message_queue"))   # message_queue_blob.atom_name = ATOM_message_queue
    PL_register_blob_type(atoms, thread_blob, builtin_atom("thread"))                 # thread_blob.atom_name = ATOM_thread
    return nothing
end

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
# (alias --> id); the error contexts are `message_queue_create/1` as upstream's, whatever predicate called. The push on
# `queue_refs` is added to under `queueTable_mutex`, as upstream links the queue there; it is read without it (`module_blocks`, whose
# blocks never move: upstream's table value is the pointer itself).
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
    serial = 0
    lock(ts.queueTable_mutex)                            # markAtomsMessageQueues() reads queue_refs under it
    try
        serial = registry_add!(ts.queue_refs, q)         # its own number, not the length: others add too
    finally
        unlock(ts.queueTable_mutex)
    end
    if name === nothing                                  # !id
        bytes = _mqref_bytes(serial)
        w, _ = lookupBlob(gd.atoms, bytes, length(bytes), message_queue_blob, nothing, ld)
        q.id = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
        q.anonymous = true
    else
        q.id = name
    end
    addNewHTable(ld, qt, sym_key(q.id::T), UInt64(serial))   # addNewHTableWP(queueTable, q->id, q)

    if unify_queue(ld, queue, q)
        if q.anonymous
            PL_unregister_atom(gd.atoms, blob_handle(q.id::T), ld)  # reclaim on GC
        else
            _registered_atom_word!(gd.atoms, gd.atom_symbols, q.id::T, ld)  # protect against reclaim
        end
        return q
    end
    return nothing
end

# ORIGINAL: `PL_thread_info_t::thread_data->thread.messages` of the thread `tid`, with upstream's checks of `get_message_queue_unlocked`
# (the `have_tid:` block); `t` is the term the error names.
function _thread_message_queue(
    ld::PL_local_data{T}, t::term_t, tid::Int
)::Union{Nothing, message_queue{T}} where {T}
    ts = _query_gd(ld).thread
    if tid >= 1 && tid <= highest_thread_id(ts)
        info = ts.infos[tid]
        if info === nothing || info.status == PL_THREAD_UNUSED ||
            info.status == PL_THREAD_RESERVED || (info.thread_data === nothing && tid != 1)
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)       # PL_existence_error("thread", t)
            return nothing
        end
        # the main thread's queue is `gd.thread.main_messages`, not in its local data (THR-T8)
        msgs = if tid == 1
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
# DIVERGES: the queue is the result (`nothing`: false, the error raised). The main
# thread's queue is not in its local data, so thread 1 answers `gd.thread.main_messages` (`_thread_message_queue`, THR-T8),
# as upstream answers `&info->thread_data->thread.messages`.
"The queue `t` names (a queue id, a thread alias or a thread id), without locking it; `nothing` after the error (pl-thread.c)."
function get_message_queue_unlocked(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, message_queue{T}} where {T}
    ts = _query_gd(ld).thread
    name = PL_get_atom(ld, t)
    tid = 0
    if name !== nothing
        er = symbol_thread_handle(_query_gd(ld), name)
        if er !== nothing
            if er.info === nothing
                PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)      # PL_existence_error("thread", t)
                return nothing
            end
            tid = er.engine_id
        end
    else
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
            q = ts.queue_refs[Int(v)]
            q === nothing || return q::message_queue{T}
        end
    end
    w = get(ts.thread_table, sym_key(name), UInt64(0))   # lookupHTable(threadTable, id)
    if w != 0
        th = symbol_thread_handle(_query_gd(ld), w)
        if th !== nothing
            return _thread_message_queue(ld, t, th.engine_id)    # tid = th->engine_id; goto have_tid
        end
    end

    PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
    return nothing
end

# PORT: pl-thread.c get_message_queue_locked
# SYNC: 10.1.21
# DIVERGES: the queue is the result (`nothing`: false, the error raised). A queue blob is found through `queue_of_blob` (upstream:
# `PL_get_blob` and the type pointer).
"As `get_message_queue`, but the caller holds `L_THREAD` (pl-thread.c)."
function get_message_queue_locked(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, message_queue{T}} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        q = queue_of_blob(_query_gd(ld), a)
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

    q = get_message_queue_unlocked(ld, t)
    if q !== nothing
        lock(q.mutex)
        if q.destroyed
            try
                PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
            finally
                unlock(q.mutex)
            end
            q = nothing
        end
    end
    return q
end

# PORT: pl-thread.c get_message_queue
# SYNC: 10.1.21
# (for a named queue L_THREAD is held until the queue is locked; message_queue_destroy/1 does the same and removes the queue from the table, so
# no thread can have found a named queue without having it locked when it is destroyed)
# DIVERGES: the queue is the result (`nothing`: false, the error raised); on success the queue's mutex is held by the calling task (pair
# with `release_message_queue`).
"The queue `t` names, locked; `nothing` after the error (pl-thread.c)."
function get_message_queue(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, message_queue{T}} where {T}
    gd = _query_gd(ld)
    a = PL_get_atom(ld, t)
    if a !== nothing && queue_of_blob(gd, a) !== nothing
        return get_message_queue_locked(ld, t)          # anonymous queue
    end

    PL_LOCK(gd, L_THREAD)
    q = try
        get_message_queue_locked(ld, t)
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    return q
end

# PORT: pl-thread.c release_message_queue
# DIVERGES: `PL_free(queue)` is the garbage collector's.
"Unlock `queue`, destroying it when it was destroyed and nothing waits on it any more (pl-thread.c)."
function release_message_queue(queue::message_queue)::Nothing
    del =
        queue.destroyed &&
        !(queue.waiting != 0 || queue.wait_for_drain != 0 || queue.pins != 0) &&
        queue.type != QTYPE_THREAD

    unlock(queue.mutex)

    if del
        destroy_message_queue!(queue)
    end
    return nothing
end

# PORT: pl-thread.c pin_message_queue
# SYNC: 10.1.21
"Pin the locked `queue`: it is not freed if it is destroyed, so it can be read without holding its lock (pl-thread.c)."
function pin_message_queue(queue::message_queue)::Nothing
    queue.pins += 1
    return nothing
end

# PORT: pl-thread.c unpin_message_queue
# SYNC: 10.1.21
"Undo one `pin_message_queue`, destroying the queue if it was destroyed meanwhile and nothing else uses it (pl-thread.c)."
function unpin_message_queue(queue::message_queue)::Nothing
    lock(queue.mutex)
    queue.pins -= 1
    release_message_queue(queue)                        # may free the queue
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
# calling thread's own queue, `ld.thread_messages`; it is made by thread creation (R5), the main thread's by
# `initPrologThreads!` (see `_thread_queue`).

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
        if msgp.claimed ||                              # being taken; see get_message!() (SYNC: 10.1.21)
            (key != 0 && msgp.key != 0 && key != msgp.key)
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
# Every thread that runs a goal has a queue of its own (`initPrologThreads!`, `copy_local_data!`); without one (a bare record) the call fails as on
# upstream's empty queue.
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
    rval = try
        unlocked_message_queue_create(ld, A1, 0) !== nothing
    finally
        PL_UNLOCK(gd, L_THREAD)
    end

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
    q = try
        unlocked_message_queue_create(ld, A1, max_size)
    finally
        PL_UNLOCK(gd, L_THREAD)
    end

    return q !== nothing ? FTRUE : FFALSE
end

# PORT: pl-thread.c message_queue_destroy as pl_message_queue_destroy1_va
# (PRED_IMPL("message_queue_destroy", 1, message_queue_destroy, 0), pl-thread.c:5796-5832)
# DIVERGES: an anonymous queue keeps its number in `gd.thread.queue_refs`
# (the payload of its blob names it), so a destroyed anonymous queue is found, locked and refused as upstream's is. A named queue's slot is
# cleared with its table entry: that is the `PL_free` of `release_message_queue`, a thread that still waits on the queue holds it itself.
"`message_queue_destroy(+Queue)`: delete the named or anonymous queue, waking its waiters, who find it destroyed (pl-thread.c)."
function pl_message_queue_destroy1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)
    ts = gd.thread

    # SYNC: 10.1.21
    q = nothing
    thread_queue = false
    PL_LOCK(gd, L_THREAD)                               # other threads find named queues holding L_THREAD until they locked the queue
    try
        q = get_message_queue_locked(ld, A1)
        thread_queue = q !== nothing && q.type == QTYPE_THREAD
        if q !== nothing && !thread_queue
            lock(ts.queueTable_mutex)                   # see markAtomsMessageQueues()
            try
                v = deleteHTable(ts.queue_table::QueueTable{T}, sym_key(q.id::T))
                if v != NULL_VALUE && !q.anonymous
                    ts.queue_refs[Int(v)] = nothing
                end
            finally
                unlock(ts.queueTable_mutex)
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    q === nothing && return FFALSE

    if thread_queue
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

    if !q.anonymous
        w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, q.id::T)
        PL_unregister_atom(gd.atoms, w, ld)             # PL_unregister_atom(q->id)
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
        cv_broadcast(q.drain_var)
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
        rc = false
        PL_LOCK(gd, L_THREAD)                            # see get_message_queue() (SYNC: 10.1.21)
        try
            v = lookupHTable(qt, sym_key(id))                # lookupHTableWP(queueTable, id)
            if v != NULL_VALUE
                q2 = ts.queue_refs[Int(v)]
                rc = q2 !== nothing && !(q2::message_queue{T}).destroyed
            end
        finally
            PL_UNLOCK(gd, L_THREAD)
        end
        return rc ? FTRUE : FFALSE
    end

    return FFALSE
end

# ── message_queue_property/2 ─────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: pl-thread.c message_queue_alias_property
# DIVERGES: the queue of a thread has no id (`nothing`; upstream 0): `PL_unify_atom(prop, 0)` leaves an unbound argument unbound and
# fails for any other.
"`message_queue_property(Queue, alias(Name))`: the id of a named queue; the queue of a thread leaves `Name` unbound (pl-thread.c)."
function message_queue_alias_property(
    ld::PL_local_data{T}, q::message_queue{T}, prop::term_t
)::Bool where {T}
    if !q.anonymous
        id = q.id                                       # PL_unify_atom(prop, q->id)
        return id === nothing ? PL_is_variable(ld, prop) : PL_unify_atomic(ld, prop, id)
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
    if ms != 0                                          # queue->max_size > 0 (size_t)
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
# raised); upstream sets `*def` to the `tprop` entry. `plist` holds the names of the properties, each a functor of arity 1 (upstream's
# `tprop` carries the function too, here `index` selects it). `expected` is the name of the property type for the error
# (`ATOM_thread_property`, `ATOM_message_queue_property`, `ATOM_mutex_property`, `ATOM_locale_property`): the one function for the
# callers of pl-thread.c, pl-mutex.c and pl-locale.c, as upstream.
"Find the property `t` names in the list `plist`: `(1, index)`, `(0, 0)` for a variable, `(-1, 0)` after raising `domain_error` or `type_error` of `expected` (pl-thread.c `get_prop_def`)."
function get_prop_def(
    ld::PL_local_data{T}, t::term_t, expected::Symbol, plist::Tuple{Vararg{Symbol}}
)::Tuple{Int, Int} where {T}
    na = PL_get_functor(ld, t)                           # a reserved symbol (`[]`) has a functor too: domain_error, not type_error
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

# PORT: pl-thread.c release_enum_queue
# SYNC: 10.1.21
"Unpin the queue of `state` and give the reference on its handle back (pl-thread.c)."
function release_enum_queue(ld::PL_local_data{T}, state::qprop_enum)::Nothing where {T}
    q = state.q
    if q !== nothing
        unpin_message_queue(q::message_queue{T})
        state.q = nothing
    end
    if state.id != 0
        PL_unregister_atom(_query_gd(ld).atoms, state.id, ld)
        state.id = UInt64(0)
    end
    return nothing
end

# PORT: pl-thread.c next_enum_queue
# SYNC: 10.1.21
# (the queue is pinned, so that its properties can be read while it may be destroyed; it is only valid if it is still in the table under
# L_THREAD, see `get_message_queue`; the reference to its handle, which may be reclaimed: see `release_message_queue_ref!`)
# DIVERGES: the queues come in the order of their creation (upstream: the order of the table's buckets, which no answer relies on): the
# enumerator is the number `state.x` of the last queue looked at in `queue_refs`, and the table must still map the queue's id to it.
# Pinned in test/core_lang/test_s13ruled2_wb.jl.
"Get the next queue from the queue table into `state`, pinned and with a reference to its handle; false when there is none (pl-thread.c)."
function next_enum_queue(ld::PL_local_data{T}, state::qprop_enum)::Bool where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    release_enum_queue(ld, state)

    qt = ts.queue_table
    qt === nothing && return false
    while state.x < length(ts.queue_refs)               # advanceTableEnum(state->e, &k, &tv)
        state.x += 1
        found = nothing
        PL_LOCK(gd, L_THREAD)
        lock(ts.queueTable_mutex)
        try
            r = ts.queue_refs[state.x]
            if r !== nothing
                q = r::message_queue{T}
                if lookupHTable(qt, sym_key(q.id::T)) == UInt64(state.x)    # lookupHTableWP(queueTable, k) == q
                    lock(q.mutex)
                    try
                        if !q.destroyed
                            found = q
                            pin_message_queue(q)
                            if !q.anonymous             # registered by the queue
                                state.id = _registered_atom_word!(
                                    gd.atoms, gd.atom_symbols, q.id::T
                                )
                            end
                        end
                    finally
                        unlock(q.mutex)
                    end
                end
            end
        finally
            unlock(ts.queueTable_mutex)
            PL_UNLOCK(gd, L_THREAD)
        end

        if found !== nothing
            state.q = found
            if found.anonymous
                bytes = _mqref_bytes(state.x)
                w, new = lookupBlob(
                    gd.atoms, bytes, length(bytes), message_queue_blob, nothing, ld
                )
                state.id = w
                @assert !new
            end
            return true
        end
    end
    return false
end

# PORT: pl-thread.c advance_qstate
# SYNC: 10.1.21
"Step `state` to the next property, then to the next queue; false at the end (pl-thread.c)."
function advance_qstate(ld::PL_local_data, state::qprop_enum)::Bool
    if state.enum_properties
        state.p += 1
        if state.p <= length(qprop_list)
            return true
        end
        state.p = 1
    end
    if state.enum_queues
        return next_enum_queue(ld, state)
    end
    return false
end

# PORT: pl-thread.c done_qstate
# SYNC: 10.1.21
# DIVERGES: the state is named by its index `k` in `ld.queue_enums`, where it is from the first call on (upstream: `allocated`).
"End the enumeration `k` of `message_queue_property/2`: release its queue and give the state back (pl-thread.c `done_qstate`, `free_qstate`)."
function done_qstate(ld::PL_local_data, k::Int)::Nothing
    release_enum_queue(ld, ld.queue_enums.states[k])
    free_foreign_state!(ld.queue_enums, k)
    return nothing
end

# PORT: pl-thread.c message_queue_property as pl_message_queue_property2_va
# (PRED_IMPL("message_queue_property", 2, message_property, PL_FA_NONDETERMINISTIC))
# SYNC: 10.1.21
# DIVERGES: the retry state is a record of `ld.queue_enums` from the first call on, where upstream copies it from the C stack at the first
# retry; an error of Julia's own ends the enumeration too. The control flow is upstream's, the `case -1` after the pin included.
"`message_queue_property(?Queue, ?Property)`, non-deterministic: `alias(Name)`, `size(N)`, `max_size(N)` and `waiting(N)` of one queue or of every queue (pl-thread.c)."
function pl_message_queue_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = _query_gd(ld).thread
    queue = PL__t0
    property = PL__t0 + 1
    ctl = PL_foreign_control(PL__ctx)
    pool = ld.queue_enums
    k = 0

    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, queue)
            ts.queue_table === nothing && return FFALSE          # if ( !queueTable ) return false
            st, pidx = _queue_get_prop_def(ld, property)
            st == -1 && return FFALSE
            q0 = nothing
        else
            q0 = get_message_queue(ld, queue)
            q0 === nothing && return FFALSE
            pin_message_queue(q0)                                # the queue may be destroyed
            release_message_queue(q0)
            st, pidx = _queue_get_prop_def(ld, property)
            st == -1 && return FFALSE                            # case -1: fail
        end
        k = alloc_foreign_state!(pool)
        state = pool.states[k]                                   # memset(&statebuf, 0, sizeof(statebuf))
        state.enum_queues = q0 === nothing                       # state->e = newTableEnumWP(queueTable)
        state.x = 0
        state.q = q0
        state.id = UInt64(0)
        state.p = st == 1 ? pidx : 1
        state.enum_properties = st == 0
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
        state = pool.states[k]
    elseif ctl == FRG_CUTTED
        done_qstate(ld, PL_foreign_context_address(PL__ctx))     # free_qstate(state)
        return FTRUE
    else
        return FFALSE
    end

    try
        # enumerate:
        if state.q === nothing                                   # first time, enumerating queues
            @assert state.enum_queues
            if !next_enum_queue(ld, state)
                done_qstate(ld, k)
                return FFALSE
            end
        end

        a1 = PL_new_term_ref(ld)
        if !state.enum_properties
            _PL_get_arg(ld, 1, property, a1)
        end

        while true
            q = state.q::message_queue{T}
            if _queue_prop_call(ld, state.p, q, a1)
                ok = true
                if state.enum_properties
                    ok = PL_unify_functor(ld, property, mk_sym(T, qprop_list[state.p]), 1)
                    if ok
                        a = PL_new_term_ref(ld)
                        _PL_get_arg(ld, 1, property, a)          # PL_unify_term(property, PL_FUNCTOR, f, PL_TERM, a1)
                        ok = PL_unify(ld, a, a1)
                    end
                end
                if ok && state.enum_queues
                    ok = unify_queue(ld, queue, q)               # PL_unify_atom(queue, state->id): the queue's id
                end
                if !ok                                           # goto error
                    done_qstate(ld, k)
                    return FFALSE
                end

                if advance_qstate(ld, state)
                    return PL_retry_address(k)                   # ForeignRedoPtr(state)
                end
                done_qstate(ld, k)
                return FTRUE
            end

            if !advance_qstate(ld, state)                        # error:
                done_qstate(ld, k)
                return FFALSE
            end
        end
    catch
        k in pool.free || done_qstate(ld, k)
        rethrow()
    end
end

# PORT: pl-thread.c message_queue_set as pl_message_queue_set2_va
# (PRED_IMPL("message_queue_set", 2, message_queue_set, 0), pl-thread.c:6088-6132)
# SYNC: 10.1.21: every writer is woken (`cv_broadcast`), and a bound that is taken away (0) wakes them too.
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
            mx = _get_size_bits(ld, a)
            if mx !== nothing
                omax = q.max_size

                q.max_size = mx
                if (mx == 0 || mx % UInt > omax % UInt) && q.wait_for_drain != 0
                    cv_broadcast(q.drain_var)                    # Queue drained. wakeup writers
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

# ── thread status and the properties of a thread (thread_property/2's helpers, pl-thread.c; THR-A3) ──────────────────────────────

# PORT: pl-thread.c is_alive
"Whether the thread status `status` is that of a thread that is created or running (pl-thread.c)."
function is_alive(status::Int)::Bool
    return status == PL_THREAD_CREATED || status == PL_THREAD_RUNNING
end

# PORT: pl-thread.c threadName
# (pl-thread.c:2018-2036 at the pin)
# DIVERGES: the engine is an argument (`PL_thread_self` and `GD`); the answer is a `String` (upstream: `PL_atom_chars` or a string in a stack buffer). An id that names no record
# (upstream indexes `GD->thread.threads` unchecked) is named by its number.
"The name of the thread `id` (0: the calling thread) for messages: its alias, else its number; `[Not a prolog thread]` for a negative id (pl-thread.c)."
function threadName(ld::PL_local_data{T}, id::Int)::String where {T}
    id == 0 && (id = PL_thread_self(ld))            # if ( id == 0 ) id = PL_thread_self()
    id < 0 && return "[Not a prolog thread]"

    gd = _query_gd(ld)
    ts = gd.thread
    info = id <= length(ts.infos) ? ts.infos[id] : nothing   # info = GD->thread.threads[id]
    alias = info === nothing ? nothing : info_alias(gd, info)  # one read, another thread may take it away
    alias !== nothing && return _message_text(alias)    # PL_atom_chars(alias)
    return string(id)                               # snprintf(tmp, sizeof tmp, "%d", id)
end

# PORT: pl-thread.c symbol_alias
# DIVERGES: the database is an argument; the symbol is its atom word; `nothing` is upstream's NULL_ATOM.
"The alias of the thread the thread blob of word `symbol` names, `nothing` if it has none (pl-thread.c)."
function symbol_alias(gd::PL_global_data{T}, symbol::UInt64)::Union{Nothing, T} where {T}
    th = symbol_thread_handle(gd, symbol)
    return th === nothing ? nothing : th.alias
end

# PORT: pl-thread.c info_alias
# SYNC: 11.1.0
# DIVERGES: the database is an argument; `nothing` is upstream's NULL_ATOM.
"""
The alias of the thread `info`, `nothing` if it has none (pl-thread.c). Atom-GC may reclaim `info.symbol` at any moment. `release_thread_handle` clears
`info.symbol` holding `handle_mutex`, so we must hold it while using the symbol. The alias itself is registered.
"""
function info_alias(
    gd::PL_global_data{T}, info::PL_thread_info{T}
)::Union{Nothing, T} where {T}
    alias::Union{Nothing, T} = nothing
    handle_mutex = gd.thread.handle_mutex

    lock(handle_mutex)
    symbol = info.symbol
    if symbol != 0
        th = symbol_thread_handle(gd, symbol)
        th === nothing || (alias = th.alias)
    end
    unlock(handle_mutex)

    return alias
end

# PORT: pl-thread.c unify_engine_status
# DIVERGES: `LD` is the argument `ld`; the unused `info` is kept.
"Unify `status` with `suspended`, the status of an engine that runs on no thread (pl-thread.c)."
function unify_engine_status(
    ld::PL_local_data{T}, status::term_t, info::PL_thread_info{T}
)::Bool where {T}
    return PL_unify_atom(ld, status, mk_sym(T, :suspended))
end

# PORT: pl-thread.c unify_thread_status
# (pl-thread.c:2700-2765 at the pin)
# DIVERGES: `GET_LD` is the argument `ld`; `PL_unify_term(status, PL_FUNCTOR, F, PL_TERM, tmp)` is `PL_unify_functor` then `PL_unify_arg`
# (as `$input_context`, src/os/pl-file.jl); `FUNCTOR_error2` holding `resource_error(memory)` and `PL_VARIABLE` is the one `PL_unify_functor`
# of `exception/1`, the `error/2` and the `resource_error/1` below it, read with `_PL_get_arg`; `info->return_value` is a `record`
# (`PL_recorded`), `nothing` for NULL. The `DEBUG(MSG_THREAD, ...)` of the default arm prints nothing.
"Unify `status` with the answer `thread_property/2` and `thread_join/2` give for the thread status `stat` of `info`: `running`, `true`, `false`, `exited(Term)`, `exception(Ball)` (pl-thread.c)."
function unify_thread_status(
    ld::PL_local_data{T}, status::term_t, info::PL_thread_info{T}, stat::Int, lock::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    if stat == PL_THREAD_CREATED || stat == PL_THREAD_RUNNING
        rc = false
        if info.is_engine
            lock && PL_LOCK(gd, L_THREAD)
            try
                if !info.has_tid
                    rc = unify_engine_status(ld, status, info)
                end
            finally
                lock && PL_UNLOCK(gd, L_THREAD)
            end
        end
        return rc || PL_unify_atom(ld, status, mk_sym(T, :running))
    elseif stat == PL_THREAD_EXITED
        tmp = PL_new_term_ref(ld)
        rc = true

        if info.return_value !== nothing
            lock && PL_LOCK(gd, L_THREAD)
            try
                rv = info.return_value
                if rv !== nothing                       # if ( info->return_value ), again under the lock
                    rc = PL_recorded(ld, rv, tmp)
                end
            finally
                lock && PL_UNLOCK(gd, L_THREAD)
            end
        end

        if !rc
            return raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        else
            return PL_unify_functor(ld, status, mk_sym(T, :exited), 1) &&
                   PL_unify_arg(ld, 1, status, tmp)
        end
    elseif stat == PL_THREAD_SUCCEEDED
        return PL_unify_atom(ld, status, mk_sym(T, Symbol("true")))
    elseif stat == PL_THREAD_FAILED
        return PL_unify_atom(ld, status, mk_sym(T, Symbol("false")))
    elseif stat == PL_THREAD_EXCEPTION
        tmp = PL_new_term_ref(ld)
        rc = true

        lock && PL_LOCK(gd, L_THREAD)
        try
            rv = info.return_value
            if rv !== nothing                           # if ( info->return_value )
                rc = PL_recorded(ld, rv, tmp)
            end
        finally
            lock && PL_UNLOCK(gd, L_THREAD)
        end

        if !rc
            return raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        else
            return PL_unify_functor(ld, status, mk_sym(T, :exception), 1) &&
                   PL_unify_arg(ld, 1, status, tmp)
        end
    elseif stat == PL_THREAD_NOMEM
        err = PL_new_term_ref(ld)
        res = PL_new_term_ref(ld)
        a = PL_new_term_ref(ld)
        return PL_unify_functor(ld, status, mk_sym(T, :exception), 1) &&
               _PL_get_arg(ld, 1, status, err) &&
               PL_unify_functor(ld, err, mk_sym(T, :error), 2) &&
               _PL_get_arg(ld, 1, err, res) &&
               PL_unify_functor(ld, res, mk_sym(T, :resource_error), 1) &&
               _PL_get_arg(ld, 1, res, a) &&
               PL_unify_atom(ld, a, mk_sym(T, :memory))
    else
        return false                                # can happen in current_thread/2
    end
end

# PORT: pl-thread.c thread_id_property
# (the property functions of thread_property/2, pl-thread.c:3197-3360: each takes the thread's record as `ctx` and the argument of the property)
"`thread_property(Thread, id(Id))`: the Prolog id of the thread (pl-thread.c)."
function thread_id_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    return PL_unify_integer(ld, prop, info.pl_tid)
end

# PORT: pl-thread.c thread_alias_property
"`thread_property(Thread, alias(Alias))`: the alias of a thread that has one (pl-thread.c)."
function thread_alias_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    alias = info_alias(_query_gd(ld), info)
    if alias !== nothing
        return PL_unify_atom(ld, prop, alias::T)
    end
    return false
end

# PORT: pl-thread.c thread_status_property
"`thread_property(Thread, status(Status))`: the status of the thread, taking `L_THREAD` where it reads the return value (pl-thread.c)."
function thread_status_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    return unify_thread_status(ld, prop, info, info.status, true)
end

# PORT: pl-thread.c thread_detached_property
"`thread_property(Thread, detached(Bool))` (pl-thread.c)."
function thread_detached_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, prop, info.detached)
end

# PORT: pl-thread.c thread_debug_property
"`thread_property(Thread, debug(Bool))`: whether the thread can be debugged (pl-thread.c)."
function thread_debug_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, prop, info.debug)
end

# PORT: pl-thread.c thread_debug_mode_property
# DIVERGES: the record of thread 1 holds no local data until `_set_main_engine!` enters it: until then, when the record is the
# calling engine's own, `ld` is its local data.
"`thread_property(Thread, debug_mode(Bool))`: the debug mode (`debugstatus.debugging`) of a thread that has local data (pl-thread.c)."
function thread_debug_mode_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    dbgmode = -1

    PL_LOCK(gd, L_THREAD)
    try
        tld = info.thread_data
        if tld === nothing && ld.thread_info === info
            tld = ld
        end
        if tld !== nothing                              # if ( info->thread_data ) WITH_LD(info->thread_data)
            dbgmode = (tld::PL_local_data{T}).debugstatus_debugging ? 1 : 0   # dbgmode = debugstatus.debugging
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end

    if dbgmode != -1
        return PL_unify_bool_ex(ld, prop, dbgmode == 1)
    end
    return false
end

# PORT: pl-thread.c thread_engine_property
"`thread_property(Thread, engine(Bool))`: whether the thread is an engine (pl-thread.c)."
function thread_engine_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, prop, info.is_engine)
end

# PORT: pl-thread.c thread_thread_property
# SYNC: 11.1.0: the handle is read under `handle_mutex` and the symbol of the thread is registered while it is unified.
# DIVERGES: an alias is a symbol, not an `atom_t`: it
# needs no registration.
"`thread_property(Thread, thread(Thread))`: the thread an engine runs in; fails for a thread that is no engine (pl-thread.c)."
function thread_thread_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    thread::Union{Nothing, T} = nothing             # atom_t thread = NULL_ATOM;
    alias::Union{Nothing, T} = nothing

    if info.is_engine                               # if ( info->is_engine )
        handle_mutex = gd.thread.handle_mutex
        lock(handle_mutex)                          # see info_alias()
        try
            symbol = info.symbol
            th = symbol == 0 ? nothing : symbol_thread_handle(gd, symbol)
            th === nothing || (thread = th.interactor_thread)   # (thread=th->interactor.thread)
            if thread !== nothing
                alias = symbol_alias(gd, blob_handle(thread::T))
                if alias === nothing &&
                    !registerAtomIfLive(gd.atoms, blob_handle(thread::T), ld)
                    thread = nothing
                end
            end
        finally
            unlock(handle_mutex)
        end
    end

    alias === nothing || return PL_unify_atom(ld, prop, alias::T)
    thread === nothing && return false
    rc = PL_unify_atom(ld, prop, thread::T)
    PL_unregister_atom(gd.atoms, blob_handle(thread::T), ld)
    return rc
end

# PORT: pl-thread.c thread_class_property
"`thread_property(Thread, class(Class))`: the class of the thread when it has one (pl-thread.c)."
function thread_class_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    if info.class !== nothing
        return PL_unify_atom(ld, prop, info.class::T)
    end
    return false
end

# PORT: pl-thread.c thread_tid_property
# (pl-thread.c:3305-3320 at the pin)
"`thread_property(Thread, system_thread_id(Tid))`: the OS thread id of a thread that runs on an OS thread (pl-thread.c)."
function thread_tid_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    if info.has_tid
        tid = system_thread_id(info)
        info.made_tid == 0 || (tid = info.made_tid) # see `_distinct_os_id!`
        if tid != -1
            return PL_unify_integer(ld, prop, tid)
        end
    end
    return false
end

# PORT: pl-thread.c sync_local_definitions
# SYNC: 10.1.21
"""
Wait for the threads that walk the clauses or the clause indexes of our thread-local definitions (pl-thread.c). Other threads may access them:

  - the definitions of a thread are destroyed after its status left `PL_THREAD_RUNNING` under `L_THREAD`. So, look them up and use them under
    `L_THREAD` after checking the status;
  - walking the clauses and clause indexes requires `local_defs_mutex`. `localClauseGC` and `cleanDefinition!` call this function before what they
    unlinked is released.
"""
function sync_local_definitions(gd::PL_global_data)::Nothing
    lock(gd.thread.local_defs_mutex)                    # simpleMutexLock(&local_defs_mutex)
    unlock(gd.thread.local_defs_mutex)
    return nothing
end

# PORT: pl-thread.c sizeof_local_definitions
# (pl-thread.c:8182-8196 at the pin)
# DIVERGES: the cells' definitions are `definition{T}` (`nothing`: an unregistered cell, skipped); the `assert(ison(def, P_THREAD_LOCAL))` is not made.
"The summed `sizeof_predicate` of the thread-local definitions the thread of `ld` has localised (pl-thread.c)."
function sizeof_local_definitions(ld::PL_local_data{T})::Int where {T}
    ch = ld.thread_local_definitions
    size = 0
    while ch !== nothing
        def = ch.definition
        if def !== nothing
            local_ = getProcDefinitionForThread(def, ld.thread_info.pl_tid)
            local_ === nothing || (size += sizeof_predicate(local_))
        end
        ch = ch.next
    end
    return size
end

# PORT: pl-thread.c sizeof_thread
# (pl-thread.c:3156-3183 at the pin)
# DIVERGES: the kernel's own count in bytes, not upstream's: `sizeof(*info)` and `sizeof(*ld)` are the sizes of the Julia records, and
# `sizeStackP` of a stack is `_size_stack` (8 bytes a word) plus the stack's spare as `ld.global_spare`, `ld.local_spare` and
# `ld.trail_spare` hold it. NOT counted, named: upstream's `sizeStackP(&ld->stacks.argument)` (the kernel has no argument stack). The message queue is the
# thread's `_thread_queue` (the main thread's is the database's). For a record of the main thread that holds no
# local data yet (`_set_main_engine!`), `ld` counts when it is the main thread's own (`ld.thread_info === info`), else
# only the record counts.
"The bytes the thread `info` uses, 0 when it is not running (pl-thread.c)."
function sizeof_thread(
    ld::PL_local_data{T}, info::PL_thread_info{T}
)::Int where {T}
    size = sizeof(PL_thread_info{T})
    tld = info.thread_data
    if info.status != PL_THREAD_RUNNING
        return 0
    end
    if tld === nothing && ld.thread_info === info
        tld = ld
    end
    if tld !== nothing
        eld = tld::PL_local_data{T}
        size += sizeof(PL_local_data{T})
        size += _size_stack(eld, :global) + 8 * eld.global_spare
        size += _size_stack(eld, :local) + 8 * eld.local_spare
        size += _size_stack(eld, :trail) + 8 * eld.trail_spare
        q = _thread_queue(eld)
        q === nothing || (size += sizeof_message_queue(q))
        lock(_query_gd(ld).thread.local_defs_mutex)     # simpleMutexLock(&local_defs_mutex) (SYNC: 10.1.21)
        try
            size += sizeof_local_definitions(eld)
        finally
            unlock(_query_gd(ld).thread.local_defs_mutex)
        end
        pool = eld.tabling.node_pool
        pool === nothing || (size += pool.size)     # size += ld->tabling.node_pool->size
    end
    return size
end

# PORT: pl-thread.c thread_size_property
# (pl-thread.c:3326-3338 at the pin)
"`thread_property(Thread, size(Bytes))`: the memory the thread uses, when it is running (pl-thread.c)."
function thread_size_property(
    ld::PL_local_data{T}, info::PL_thread_info{T}, prop::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    size = try
        sizeof_thread(ld, info)
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    if size != 0
        return PL_unify_int64(ld, prop, size)
    end
    return false
end

# PORT: pl-thread.c tprop_list
# (pl-thread.c:3356-3369 at the pin)
# DIVERGES: the functors' names only (arity 1 each, upstream's `FUNCTOR_id1` ... `FUNCTOR_class1`); the function of entry `i` is the
# `i`-th of the property functions, called through `_thread_prop_call`. Entry 10, `size`, answers `thread_size_property` (the sizes it
# leaves out are named at `sizeof_thread`).
"The properties of a thread, in upstream's order (pl-thread.c `tprop_list`)."
const tprop_list = (
    :id, :alias, :status, :detached, :debug, :debug_mode, :engine, :thread,
    :system_thread_id, :size, :class
)

# ORIGINAL: the call `LDFUNCP(*state->p->function)(info, arg)` on the function number `fn` of `tprop_list`.
"Run the property function number `fn` of `tprop_list` on the thread `info` and the argument `arg`."
function _thread_prop_call(
    ld::PL_local_data{T}, fn::Int, info::PL_thread_info{T}, arg::term_t
)::Bool where {T}
    fn == 1 && return thread_id_property(ld, info, arg)
    fn == 2 && return thread_alias_property(ld, info, arg)
    fn == 3 && return thread_status_property(ld, info, arg)
    fn == 4 && return thread_detached_property(ld, info, arg)
    fn == 5 && return thread_debug_property(ld, info, arg)
    fn == 6 && return thread_debug_mode_property(ld, info, arg)
    fn == 7 && return thread_engine_property(ld, info, arg)
    fn == 8 && return thread_thread_property(ld, info, arg)
    fn == 9 && return thread_tid_property(ld, info, arg)
    fn == 10 && return thread_size_property(ld, info, arg)
    return thread_class_property(ld, info, arg)
end

# ORIGINAL: the state of `thread_property/2` (upstream `tprop_enum`) as one `Int`: `tid` is the thread being answered, `et`
# (`enum_threads`) and `ep` (`enum_properties`) are 0 or 1, `p` is the property index 1..11.
"Encode the state of `thread_property/2`."
_tpenc(tid::Int, et::Int, ep::Int, p::Int)::Int = (((tid * 2 + et) * 2 + ep) * 16) + p

# ORIGINAL: the inverse of `_tpenc`: `(tid, et, ep, p)`.
"Decode the state of `thread_property/2`."
function _tpdec(c::Int)::NTuple{4, Int}
    p = c & 15
    c >>= 4
    ep = c & 1
    c >>= 1
    et = c & 1
    c >>= 1
    return (c, et, ep, p)
end

# PORT: pl-thread.c advance_state
# (pl-thread.c:3380-3402 at the pin)
# DIVERGES: the state is `(tid, et, ep, p)`, see `_tpenc`; returns `(more, tid, p)`. A slot that is `nothing` (a freed record) is
# upstream's status UNUSED. (The method of pl-rec.jl's `advance_state` is another C function of the same name, on a `recorded_state`.)
"Step the state of `thread_property/2` to the next property, then to the next thread that is in use (pl-thread.c)."
function advance_state(
    ts::thread_state{T}, tid::Int, et::Int, ep::Int, p::Int
)::Tuple{Bool, Int, Int} where {T}
    if ep != 0
        p += 1
        if p <= length(tprop_list)                      # state->p->functor
            return (true, tid, p)
        end
        p = 1                                           # state->p = tprop_list
    end
    if et != 0
        while true
            tid += 1
            tid > highest_thread_id(ts) && return (false, tid, p)
            info = ts.infos[tid]
            if info !== nothing && info.status != PL_THREAD_UNUSED &&
                info.status != PL_THREAD_RESERVED
                return (true, tid, p)
            end
        end
    end
    return (false, tid, p)
end

# PORT: pl-thread.c thread_property as pl_thread_property2_va
# (PRED_IMPL("thread_property", 2, thread_property, PL_FA_NONDETERMINISTIC), pl-thread.c:3405-3512)
# DIVERGES: the retry state is an `Int` (`_tpenc`); there is no foreign state to free on a cut (`freeForeignState`): the state is the
# `Int`. Thread 1 starts the enumeration as upstream does, whatever its slot holds (`nothing` is skipped, as a NULL `info`). The
# control flow is upstream's.
"`thread_property(?Thread, ?Property)`, non-deterministic: `id`, `alias`, `status`, `detached`, `debug`, `debug_mode`, `engine`, `thread`, `system_thread_id` and `class` of one thread or of every thread (pl-thread.c)."
function pl_thread_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = _query_gd(ld).thread
    thread = PL__t0
    property = PL__t0 + 1
    ctl = PL_foreign_control(PL__ctx)
    tid = 0
    et = 0
    ep = 0
    p = 1

    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, thread)
            st, pidx = get_prop_def(ld, property, :thread_property, tprop_list)
            if st == 1
                p = pidx
                tid = 1
                et = 1
            elseif st == 0
                p = 1
                tid = 1
                et = 1
                ep = 1
            else
                return FFALSE
            end
        else
            info0 = get_thread(ld, thread, true)
            info0 === nothing && return FFALSE
            tid = info0.pl_tid                                   # state->tid = info->pl_tid
            st, pidx = get_prop_def(ld, property, :thread_property, tprop_list)
            if st == 1
                p = pidx
            elseif st == 0
                p = 1
                ep = 1
            else
                return FFALSE
            end
        end
    elseif ctl == FRG_REDO
        tid, et, ep, p = _tpdec(PL_foreign_context(PL__ctx))
    elseif ctl == FRG_CUTTED
        return FTRUE                                             # freeForeignState(state): nothing is held
    else
        return FFALSE
    end

    # enumerate:
    arg = PL_new_term_ref(ld)
    if ep == 0
        _PL_get_arg(ld, 1, property, arg)
    end

    while true
        info = ts.infos[tid]
        if info !== nothing && _thread_prop_call(ld, p, info, arg)
            if ep != 0
                PL_unify_functor(ld, property, mk_sym(T, tprop_list[p]), 1) || return FFALSE
                a = PL_new_term_ref(ld)
                _PL_get_arg(ld, 1, property, a)                  # PL_unify_term(property, PL_FUNCTOR, f, PL_TERM, arg)
                PL_unify(ld, a, arg) || return FFALSE
            end
            if et != 0
                unify_thread_id(ld, thread, info) || return FFALSE
            end

            more, tid, p = advance_state(ts, tid, et, ep, p)
            if more
                return PL_retry(_tpenc(tid, et, ep, p))          # ForeignRedoPtr(state)
            end
            return FTRUE
        end

        more, tid, p = advance_state(ts, tid, et, ep, p)
        more || return FFALSE                                    # error:
    end
end

# PORT: pl-thread.c is_thread as pl_is_thread1_va
# (PRED_IMPL("is_thread", 1, is_thread, 0), pl-thread.c:3514-3519)
"`is_thread(@Term)`: true when `Term` names a thread that exists (an id or an alias; pl-thread.c)."
function pl_is_thread1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_thread(ld, PL__t0, false) !== nothing ? FTRUE : FFALSE   # return get_thread(A1, &info, false)
end

# ── debug classes, set_thread/2, thread_setconcurrency/2 (pl-thread.c; THR-A5) ──────────────────────────────────────────────────

# ORIGINAL: the local data of the thread `info` as upstream's `info->thread_data` reads it: the record's own, or, for the record of
# the calling engine that holds none (the main thread's before `_set_main_engine!`), the calling engine `ld`; `nothing` for any other record
# without local data (upstream: always set while the thread runs).
"The local data of the thread `info`, the calling engine's `ld` for its own record, `nothing` if there is none."
function _thread_ld(
    ld::PL_local_data{T}, info::PL_thread_info{T}
)::Union{Nothing, PL_local_data{T}} where {T}
    tld = info.thread_data
    if tld === nothing
        return ld.thread_info === info ? ld : nothing
    end
    return tld::PL_local_data{T}
end

# PORT: pl-thread.c debug_thread_class
# (pl-thread.c:2852-2859 at the pin)
# DIVERGES: `GD` is the engine's database; the table maps a class atom's `sym_key` to a Bool (see `thread_state`), a class not in it is false.
"Whether the threads of class `class` run in debug mode, as `'\$debug_thread_class'/4` set it (pl-thread.c)."
function debug_thread_class(ld::PL_local_data{T}, class::T)::Bool where {T}
    return get(_query_gd(ld).thread.debug_classes, sym_key(class), false)   # lookupHTable(GD->thread.debug_classes, class) == ATOM_true
end

# PORT: pl-thread.c update_debug_mode_from_class
# (pl-thread.c:2861-2873 at the pin)
# DIVERGES: `old` is a `Ref{Bool}` or `nothing`, as `debugmode`'s; `WITH_LD(ld)` is the argument, the calling engine is `me` (`debugmode`).
"Set the debug mode of the engine `ld` from the debug flag of its thread's class; false when the thread has no class (pl-thread.c)."
function update_debug_mode_from_class(
    ld::PL_local_data{T}, old::Union{Nothing, Base.RefValue{Bool}},
    me::PL_local_data{T}=ld
)::Bool where {T}
    class = ld.thread_info.class                    # atom_t class = ld->thread.info->class
    rc = false

    if class !== nothing
        rc = debugmode(ld, debug_thread_class(ld, class), old, UInt32(0), me)
    end

    return rc
end

# ORIGINAL: `info->class` is an `atom_t` upstream; here the atom's term, whose word carries the record's reference.
"Take the reference a thread record holds on the atom of its class `class`."
function _register_class!(gd::PL_global_data{T}, class::T)::Nothing where {T}
    _registered_atom_word!(gd.atoms, gd.atom_symbols, class)
    return nothing
end

# ORIGINAL: the release of `_register_class!`'s reference.
"Drop the reference a thread record holds on the atom of its class `class`."
function _unregister_class!(gd::PL_global_data{T}, class::T)::Nothing where {T}
    w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, class)
    PL_unregister_atom(gd.atoms, w)
    return nothing
end

# PORT: pl-thread.c set_thread_class
# (pl-thread.c:2875-2887 at the pin)
# SYNC: 10.1.21: the thread's local data `tld` is an argument (upstream's `ld`).
# DIVERGES: the calling engine `ld` is an argument. `class` is an atom or `nothing` (upstream: 0).
"Give the thread `info` the class `class` and update its debug mode from it (pl-thread.c)."
function set_thread_class(
    ld::PL_local_data{T}, info::PL_thread_info{T}, tld::PL_local_data{T},
    class::Union{Nothing, T}
)::Bool where {T}
    old = info.class
    if old === nothing || class === nothing ? old !== class : sym_key(old) != sym_key(class)     # info->class != class
        info.class = class
        gd = _query_gd(ld)
        old === nothing || _unregister_class!(gd, old)          # PL_unregister_atom(old)
        class === nothing || _register_class!(gd, class)        # PL_register_atom(class)
        update_debug_mode_from_class(tld, nothing, ld)
    end

    return true
end

# PORT: pl-thread.c $debug_thread_class as pl_debug_thread_class4_va
# (PRED_IMPL("$debug_thread_class", 4, debug_thread_class, 0), pl-thread.c:3099-3140)
# DIVERGES: `info->thread_data` is `_thread_ld` (the main thread's record may hold none yet), `acquire_ldata(info)` is `_acquire_ldata`.
"`'\$debug_thread_class'(+Class, +Debug, -Matching, -Set)`: set the debug flag of the thread class and apply it to the running threads of that class (pl-thread.c)."
function pl_debug_thread_class4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = _query_gd(ld).thread
    cls = PL_get_atom_ex(ld, PL__t0)
    cls === nothing && return FFALSE
    dbg = PL_get_stdbool_ex(ld, PL__t0 + 1)
    dbg === nothing && return FFALSE
    class = cls::T                                  # any atom, compared by its handle

    if debug_thread_class(ld, class) != dbg
        matching = 0
        set = 0

        ts.debug_classes[sym_key(class)] = dbg::Bool    # updateHTable(GD->thread.debug_classes, class, dbg ? ATOM_true : ATOM_false)

        for i in 1:highest_thread_id(ts)
            info = ts.infos[i]
            if info !== nothing &&
                info.class !== nothing && sym_key(info.class::T) == sym_key(class) &&      # info->class == class
                _thread_ld(ld, info) !== nothing &&         # info->thread_data
                (info.status == PL_THREAD_RUNNING || info.in_exit_hooks)
                matching += 1
                tld = _acquire_ldata(ld, info)
                if tld !== nothing
                    old = Ref(false)
                    update_debug_mode_from_class(tld, old, ld)
                    old[] != dbg && (set += 1)
                end
            end
        end
        return if (
            PL_unify_integer(ld, PL__t0 + 2, matching) &&
            PL_unify_integer(ld, PL__t0 + 3, set)
        )
            FTRUE
        else
            FFALSE
        end
    end

    return FTRUE
end

# PORT: pl-thread.c debug_reset_from_class as pl_debug_reset_from_class0_va
# (PRED_IMPL("debug_reset_from_class", 0, debug_reset_from_class, 0), pl-thread.c:3143-3151; the `O_PLMT` build)
"`debug_reset_from_class`: set the debug mode of the calling thread from its class (pl-thread.c)."
function pl_debug_reset_from_class0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    update_debug_mode_from_class(ld, nothing)
    return FTRUE
end

# PORT: pl-thread.c unalias_self
# SYNC 11.0.4: 29054255c
"""
`set_thread(self, alias([]))`: the calling thread gives up its alias, e.g., in an at_exit goal, so it can create its replacement under the
same alias. Only the thread itself may do so, as other code may address a running thread by its alias, and not the main thread (pl-thread.c).
"""
function unalias_self(
    ld::PL_local_data{T}, info::PL_thread_info{T}, id::term_t
)::Bool where {T}
    if info !== ld.thread_info || info.pl_tid == 1      # not `main`
        return PL_permission_error(ld, "unalias", "thread", id)
    end
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    try
        lock(gd.thread.handle_mutex)                    # see free_thread_info()
        try
            if info.symbol != 0
                th = symbol_thread_handle(gd, info.symbol)
                th === nothing || unalias_thread!(gd, th)
            end
        finally
            unlock(gd.thread.handle_mutex)
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    return true
end

# PORT: pl-thread.c set_thread as pl_set_thread2_va
# (PRED_IMPL("set_thread", 2, set_thread, 0), pl-thread.c:3050-3097)
# SYNC 11.0.4: 29054255c: `alias([])` gives up the alias.
# SYNC: 10.1.21: the alias is entered for the thread `A1` names; `debug_mode` and `class` of a thread that ended raise an existence error.
# DIVERGES: `acquire_ldata(info)` is `_acquire_ldata`, `release_ldata` has nothing to release.
"`set_thread(+Thread, +Property)`: set `alias(Alias)`, `debug(Bool)`, `debug_mode(Bool)` or `class(Class)` of a thread; `Thread` may be `self` (pl-thread.c)."
function pl_set_thread2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    a = PL_get_atom(ld, A1)
    local info::PL_thread_info{T}
    if a !== nothing && sym_key(a::T) == sym_key(mk_sym(T, :self))   # name == ATOM_self
        info = ld.thread_info                       # info = LD->thread.info
    else
        i = get_thread(ld, A1, true)
        i === nothing && return FFALSE
        info = i
    end

    na = PL_get_name_arity(ld, A2)
    if na !== nothing && na[2] == 1
        name = na[1]
        arg = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, A2, arg)
        key = sym_key(name)

        if key == sym_key(mk_sym(T, :alias))
            if PL_get_nil(ld, arg)
                return unalias_self(ld, info, A1) ? FTRUE : FFALSE
            end
            alias = PL_get_atom_ex(ld, arg)
            if alias !== nothing
                if info_alias(_query_gd(ld), info) !== nothing
                    return if PL_error(
                        ld, "", 0, "", ERR_PERMISSION, mk_sym(T, Symbol("re-alias")),
                        mk_sym(T, :thread), A1
                    )
                        FTRUE
                    else
                        FFALSE
                    end
                end
                return if aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias::T)
                    FTRUE
                else
                    FFALSE
                end
            end
            return FFALSE
        elseif key == sym_key(mk_sym(T, :debug))
            val = PL_get_bool_ex(ld, arg)
            if val !== nothing
                info.debug = val::Bool              # info->debug = (val == true)
                return FTRUE
            end
            return FFALSE
        elseif key == sym_key(mk_sym(T, :debug_mode))
            val = PL_get_stdbool_ex(ld, arg)
            if val !== nothing
                tld = info === ld.thread_info ? ld : _acquire_ldata(ld, info)
                if tld === nothing                  # the thread may exit
                    return if PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), A1)
                        FTRUE
                    else
                        FFALSE
                    end
                end
                return debugmode(tld, val::Bool, nothing, UInt32(0), ld) ? FTRUE : FFALSE
            end
            return FFALSE
        elseif key == sym_key(mk_sym(T, :class))
            class = PL_get_atom_ex(ld, arg)
            if class !== nothing
                tld = info === ld.thread_info ? ld : _acquire_ldata(ld, info)
                if tld === nothing                  # the thread may exit
                    return if PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), A1)
                        FTRUE
                    else
                        FFALSE
                    end
                end
                return if set_thread_class(ld, info, tld, class::T)
                    FTRUE
                else
                    FFALSE
                end
            end
            return FFALSE
        else
            return PL_domain_error(ld, "thread_property", A2) ? FTRUE : FFALSE
        end
    else
        return PL_type_error(ld, "property", A2) ? FTRUE : FFALSE
    end
end

# ORIGINAL (S13PLAT6): on Windows upstream links winpthreads, whose two functions keep a number that nothing reads (mingw-w64 v12.0.0,
# winpthreads/src/thread.c:1842-1855); Julia's C library there has neither.
@static if Sys.iswindows()
    "The concurrency level of a Windows build."
    const WINPTHREADS_CONCURRENCY = Threads.Atomic{Int}(0)
end

"`pthread_getconcurrency()`."
_pthread_getconcurrency()::Int = @static if Sys.iswindows()
    WINPTHREADS_CONCURRENCY[]
else
    Int(ccall((:pthread_getconcurrency, LIBC), Cint, ()))
end

"`pthread_setconcurrency(level)`: 0, or the error number."
_pthread_setconcurrency(level::Cint)::Int = @static if Sys.iswindows()
    WINPTHREADS_CONCURRENCY[] = level
    0
else
    Int(ccall((:pthread_setconcurrency, LIBC), Cint, (Cint,), level))
end

# PORT: pl-thread.c thread_setconcurrency as pl_thread_setconcurrency2_va
# (PRED_IMPL("thread_setconcurrency", 2, thread_setconcurrency, 0), pl-thread.c:3523-3544; the `HAVE_PTHREAD_SETCONCURRENCY` branch)
# DIVERGES: `ThError(rc)` is `strerror(rc)` (`MSG_ERRNO` of `PL_error` with the code `rc`). As upstream, the predicate succeeds
# when `A1` does not unify with the current level (the first argument is the old value).
"`thread_setconcurrency(-Old, +New)`: the C library's concurrency level, set to `New` when `Old` and `New` differ (pl-thread.c)."
function pl_thread_setconcurrency2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    val = _pthread_getconcurrency()                 # pthread_getconcurrency()

    if PL_unify_integer(ld, PL__t0, val)
        if PL_compare(ld, PL__t0, PL__t0 + 1) != 0
            v = PL_get_integer_ex(ld, PL__t0 + 1)
            if v !== nothing
                rc = _pthread_setconcurrency(Cint(v))
                if rc != 0
                    return if PL_error(
                        ld, "", 0, MSG_ERRNO, ERR_SYSCALL, "pthread_setconcurrency", rc
                    )
                        FTRUE
                    else
                        FFALSE
                    end
                end
            end
        end
    end

    return FTRUE                                    # succeed
end

# ── THR-A7: naming the OS thread (pl-thread.c:2088-2124 at the pin 18168e62; the `HAVE_PTHREAD_SETNAME_NP` branch, glibc's two-argument form) ──

# PORT: pl-thread.c set_os_thread_name_from_charp
# DIVERGES: the text is a Julia string; `strncpy(name, s, 15)` is the first 15 BYTES of `s` up to its first NUL, then a NUL; the glibc
# form `pthread_setname_np(pthread_self(), name)` is the one built (`HAVE_PTHREAD_SETNAME_NP_WITH_TID`), on macOS the form without a
# thread. The thread's name is what `/proc/self/task/<tid>/comm` reads. On Windows, where upstream calls the winpthreads library's
# function, it is `SetThreadDescription`, the system's own.
"Name the calling OS thread `s` (cut to 15 bytes); whether the C library accepted it (pl-thread.c)."
function set_os_thread_name_from_charp(s::AbstractString)::Bool
    bytes = Vector{UInt8}(codeunits(s))
    nul = findfirst(==(0x00), bytes)                    # strncpy stops at the first NUL
    nul === nothing || resize!(bytes, nul - 1)
    length(bytes) > 15 && resize!(bytes, 15)            # name[15] = EOS
    @static if Sys.iswindows()
        return win32_set_thread_description(bytes)
    end
    push!(bytes, 0x00)
    @static if Sys.isapple()
        return ccall((:pthread_setname_np, LIBC), Cint, (Ptr{UInt8},), bytes) == 0
    end
    self = ccall((:pthread_self, LIBC), Culong, ())
    return ccall((:pthread_setname_np, LIBC), Cint, (Culong, Ptr{UInt8}), self, bytes) == 0
end

# PORT: pl-thread.c set_os_thread_name
# DIVERGES: `PL_atom_mbchars(alias, &len, &s, REP_MB)` is `PL_mb_text` of the atom's text (`sym_text`, held as UTF-8); no string
# mark (`PL_STRINGS_MARK`).
"Name the calling OS thread after the atom `alias`; whether the C library accepted it (pl-thread.c)."
function set_os_thread_name(alias::T)::Bool where {T}
    isTextAtom(alias) || return false                   # get_atom_text(alias, &text) fails: no blob, not `[]`
    b = Vector{UInt8}(codeunits(sym_text(alias)))
    text = PL_chars_t(b, length(b), ENC_UTF8, false)
    PL_mb_text(text, REP_MB) || return false            # PL_atom_mbchars(alias, &len, &s, REP_MB)
    return set_os_thread_name_from_charp(String(text.text))
end

# ORIGINAL: upstream's threads are OS threads of their own. A task may run on the first thread of the process, whose name is the name of
# the process (`/proc/self/comm`, ps): that one is not renamed.
# On macOS and Windows a thread's name is not the name of the process, so there every thread is named, as upstream does.
"Whether the calling OS thread is the first thread of the process and has the process's name."
_on_process_thread()::Bool = Sys.islinux() && Int(gettid()) == Int(Libc.getpid())

# ── THR-A15: the thread table scans, the page rounding, the predicate-reference vector and the message-queue blob hooks ────────────
# (pl-thread.c at swipl-devel 18168e62). The functions of the thread block that other lines of the port (create, join, signals,
# the thread handle blob) carry are left to those lines; these are the ones that exist on none of them.

# PORT: pl-thread.c ThError
# DIVERGES: the error number is an `Int`; `strerror(e)` is `Libc.strerror`.
"The text of the system error number `e` (pl-thread.c `ThError`)."
function ThError(e::Integer)::String
    return Libc.strerror(Int(e))
end

# PORT: pl-thread.c round_pages
# (pl-thread.c:488-499 at the pin: `ROUND(n, psize)` = `((n + psize - 1) & ~(psize - 1))`, pl-incl.h:621)
# DIVERGES: `sysconf(_SC_PAGESIZE)` is `pgsize()` (src/pl-alloc.jl), which knows macOS's number; Windows has no sysconf (`#else`: 8192).
"Round the stack size `n` up to a multiple of the page size, which the pthread stack size must be (pl-thread.c)."
function round_pages(n::Integer)::Int
    psize = @static Sys.iswindows() ? 8192 : pgsize()
    psize < 1 && (psize = 8192)
    return (Int(n) + psize - 1) & ~(psize - 1)
end

# PORT: pl-thread.c ldata_in_use
# DIVERGES: the database is an argument; upstream reads `info->access.ldata`, the local data another thread is reading, so that it is not
# freed meanwhile. Here the garbage collector keeps it (see `_acquire_ldata`): the local data a record owns (`thread_data`) is read.
"Whether some thread record owns the local data `ld` (pl-thread.c)."
function ldata_in_use(gd::PL_global_data{T}, ld::AbstractLocalData)::Bool where {T}
    ts = gd.thread
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing && info.thread_data === ld
            return true
        end
    end
    return false
end

# PORT: pl-thread.c forThreadLocalDataUnsuspended
# DIVERGES: (1) the calling engine `ld` is an argument (`GET_LD`) and the callback is called as `func(ld_i, ctx)`. (2)
# `acquire_ldata(info)` is `_acquire_ldata` (the data of another thread is its record's `thread_data`; the record of the main thread
# holds none, see `PL_thread_info`, so the main thread is passed over when another thread scans). (3) The owner holds
# `scan_lock` from `enterGC` to `leaveGC` (src/pl-gcdriver.jl), upstream's rule; `enterGC` names the extra places.
"Call `func(ld_i, ctx)` for the local data of every running thread but the caller's, or one in its exit hooks (pl-thread.c)."
function forThreadLocalDataUnsuspended(
    ld::PL_local_data{T}, func::F, ctx::C
)::Nothing where {T, F, C}
    ts = _query_gd(ld).thread
    me = PL_thread_self(ld)
    for i in 1:highest_thread_id(ts)
        if i != me
            info = ts.infos[i]
            if info !== nothing &&
                (info.status == PL_THREAD_RUNNING || info.in_exit_hooks)
                tld = _acquire_ldata(ld, info)
                if tld !== nothing
                    lock(tld.scan_lock)                     # simpleMutexLock(&ld->thread.scan_lock)
                    try
                        func(tld, ctx)
                    finally
                        unlock(tld.scan_lock)
                    end
                end
            end
        end
    end
    return nothing
end

# ORIGINAL: `forThreadLocalDataUnsuspended` passes over a thread that is created and not running yet, but a message can be sent to it.
# DIVERGES: the atom GC marks the queue of such a thread too: more atoms are kept. Called before `forThreadLocalDataUnsuspended`: a thread
# that starts to run after its status was read here is met there or takes its messages while `gc_active` is set, and marks what it takes.
"Mark the messages queued for every thread that is created and does not run yet."
function markAtomsCreatedThreads(ld::PL_local_data{T})::Nothing where {T}
    ts = _query_gd(ld).thread
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        (info === nothing || info.status != PL_THREAD_CREATED) && continue
        tld = info.thread_data
        tld === nothing || markAtomsThreadMessageQueue(tld::PL_local_data{T})
    end
    return nothing
end

# ORIGINAL: the engines the host made with `PL_local_data{T}(gd)` share the main thread's record, which names one of them or none, so
# `forThreadLocalDataUnsuspended` does not find them all. The list is read after `unmarkAtoms`: an engine made later marks the atoms it puts on
# its stacks itself (`pushVolatileAtom`), as a thread that starts during the collection does.
# One that runs a query in another task needs no more than `scan_lock` for this: the rules of `markAtomsOnStacks` are kept by the code that
# changes the stacks (`enterGC`), whatever record the engine has. What two such engines share is the record's word for the atom bucket in
# use; the sweep asks for that (`_host_engines_share_bucket`). The engine that `forThreadLocalDataUnsuspended` visits is left to it.
"Mark every atom the engines made by the host can reach, but for the caller `ld`."
function markAtomsHostEngines(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    for e in _host_engines(gd)
        info = e.thread_info
        e === ld && continue
        info !== ld.thread_info && info.thread_data === e &&
            info.status == PL_THREAD_RUNNING && continue
        lock(e.scan_lock)                                   # simpleMutexLock(&ld->thread.scan_lock)
        try
            markAtomsOnStacks(e)
        finally
            unlock(e.scan_lock)
        end
    end
    return nothing
end

# ORIGINAL: upstream needs no such walk. Its `PL_create_engine` gives every engine a thread record (`PL_thread_attach_engine`), whose status stays
# `PL_THREAD_RUNNING` while the engine is attached to no thread, so `forThreadLocalDataUnsuspended` marks it at rest too. The engines the host
# made here with `PL_local_data{T}(gd)` share the main thread's record: the ones that walk passes over are marked here, by the rule of
# `markAtomsHostEngines`, and as `acquire_ldata` only while they are valid. An engine made after the list was read runs at the start generation
# of the collection or later, as a thread that starts meanwhile.
"Record the generations of the predicates the engines made by the host run or access, but for the caller `ld`, for clause GC."
function markPredicatesHostEngines(
    gd::PL_global_data{T}, ld::PL_local_data{T},
    tr_starts::Union{Nothing, Vector{gen_t}}=nothing
)::Nothing where {T}
    for eld in _host_engines(gd)
        (eld === ld || (@atomic eld.magic) != LD_MAGIC) && continue
        info = eld.thread_info
        visited =
            info.thread_data === eld && info !== ld.thread_info &&
            info.status == PL_THREAD_RUNNING
        visited && continue                                 # by `forThreadLocalDataUnsuspended`
        lock(eld.scan_lock)                                 # simpleMutexLock(&ld->thread.scan_lock)
        try
            markPredicatesInEnvironments!(eld, gd, tr_starts)
        finally
            unlock(eld.scan_lock)
        end
    end
    return nothing
end

# PORT: pl-thread.c init_predicate_references
# DIVERGES: the record keeps its three first blocks (`INIT_DYN_ARRAY`), cleared; the others are given up.
"Make the predicate-reference stack of the engine `ld` empty (pl-thread.c)."
function init_predicate_references!(ld::PL_local_data{T})::Nothing where {T}
    refs = ld.predicate_references
    @atomic :release refs.top = 0
    for k in 0:2
        refs.blocks[k + 1] = _definition_ref_block(T, k)
    end
    return free_predicate_references!(ld)
end

# PORT: pl-thread.c free_predicate_references
# DIVERGES: the blocks are the garbage collector's: their slots are cleared. `top` goes to 0 (upstream leaves it: the local data is
# freed next), so that no entry is read through a cleared slot.
"Release the predicate-reference stack of the engine `ld` (pl-thread.c)."
function free_predicate_references!(ld::PL_local_data)::Nothing
    refs = ld.predicate_references
    @atomic :release refs.top = 0
    for i in 3:(MAX_BLOCKS - 1)
        refs.blocks[i + 1] = nothing
    end
    return nothing
end

# PORT: pl-thread.c def_ref
# DIVERGES: the entry itself, not its address; a position whose block is not made, or below 1, is a `BoundsError`.
"The reference at position `top` (1 is the first pushed) of the predicate-reference stack `refs` (pl-thread.c)."
function def_ref(refs::definition_refs{T}, top::Int)::definition_ref{T} where {T}
    top > 0 || throw(BoundsError(refs, top))
    idx = MSB(top)
    block = refs.blocks[idx + 1]
    block === nothing && throw(BoundsError(refs, top))
    return block[top - (1 << idx) + 1]
end

# ORIGINAL: the assignment through upstream's `def_ref(refs, top)` address.
"Store `dref` at position `top` of the predicate-reference stack `refs`; its block is made."
function _set_def_ref!(
    refs::definition_refs{T}, top::Int, dref::definition_ref{T}
)::Nothing where {T}
    idx = MSB(top)
    block = refs.blocks[idx + 1]::Vector{definition_ref{T}}
    block[top - (1 << idx) + 1] = dref
    return nothing
end

# ORIGINAL: the 8-byte payload of a queue blob as `_mqref_bytes` makes it, read back: the queue's number in `gd.thread.queue_refs`
# (upstream: `((mqref*)PL_blob_data(aref, NULL, NULL))->queue`); 0 when `a` is no queue blob (upstream's NULL queue).
"The number of the queue the message-queue blob `a` holds, 0 when `a` is no queue blob."
function _mqref_serial(gd::PL_global_data{T}, a::T)::Int where {T}
    is_blob(a) || return 0
    at = atomValue(gd.atoms, blob_handle(a))
    at.type === message_queue_blob || return 0
    return Int(reinterpret(Int64, at.name[1:8])[1])
end

# ORIGINAL: upstream's `msgp->message->size`, the byte size of the record (its header and its code); the record of this port keeps its
# code bytes and its indirect values: the code length plus 8 bytes for each value.
"The byte size of the record `r` (the code, and a word for each indirect value)."
function _record_size(r::record)::Int
    return length(r.code) + 8 * length(r.values)
end

# PORT: pl-thread.c sizeof_message_queue
# (pl-thread.c:5221-5234 at the pin: `sizeof(*msgp)` is 32 bytes, four 8-byte members: `next`, `message`, `key`, `sequence_id`)
# DIVERGES: the size of a record is `_record_size`; `gc_mutex` is a `ReentrantLock`.
"The summed size of the messages in `queue`: 32 bytes for the message struct and the size of its record (pl-thread.c)."
function sizeof_message_queue(queue::message_queue)::Int
    size = 0
    lock(queue.gc_mutex)
    try
        msgp = queue.head
        while msgp !== nothing
            size += 32                                  # sizeof(*msgp)
            message = msgp.message
            message === nothing || (size += _record_size(message))
            msgp = msgp.next
        end
    finally
        unlock(queue.gc_mutex)
    end
    return size
end

# PORT: pl-thread.c write_message_queue_ref
# DIVERGES: this method takes the blob TERM (the `write` slot is the method on the atom word, below); `%p` of the queue pointer is the queue's number, in hex. `flags` is unused, as upstream's `(void)flags`.
"Write the message-queue blob `aref` to the stream `s` as `<message_queue>(0x...)` (pl-thread.c)."
function write_message_queue_ref(
    ld::PL_local_data{T}, s::IOSTREAM, aref::T, flags::Integer
)::Bool where {T}
    serial = _mqref_serial(_query_gd(ld), aref)
    Sfputs("<message_queue>(0x" * string(serial; base=16) * ")", s)
    return true
end

# PORT: pl-thread.c release_message_queue_ref as release_message_queue_ref!
# DIVERGES: this method takes the blob TERM (the `release` slot is the method on the atom word, below). The queue is the slot of `gd.thread.queue_refs` the blob names; `simpleMutexDelete` and `PL_free(q)`
# are the slot being cleared.
"Destroy the queue the message-queue blob `aref` holds and drop it from the queue table when it is not yet destroyed (pl-thread.c)."
function release_message_queue_ref!(ld::PL_local_data{T}, aref::T)::Bool where {T}
    ts = _query_gd(ld).thread
    serial = _mqref_serial(_query_gd(ld), aref)
    q = serial == 0 ? nothing : ts.queue_refs[serial]
    if q !== nothing
        qq = q::message_queue{T}
        # SYNC: 10.1.21
        lock(ts.queueTable_mutex)
        try
            qq.pins != 0 && return false                # see next_enum_queue()
            if !qq.destroyed
                deleteHTable(ts.queue_table::QueueTable{T}, sym_key(qq.id::T))
            end
        finally
            unlock(ts.queueTable_mutex)
        end
        destroy_message_queue!(qq)                      # can be called twice
        ts.queue_refs[serial] = nothing                 # simpleMutexDelete(&q->mutex); PL_free(q)
    end
    return true
end

# PORT: pl-thread.c save_message_queue
# DIVERGES: this method takes the blob TERM (the `save` slot is the method on the atom word, below); `%p` is the queue's number in hex; `fd` is unused, as upstream's `(void)fd`.
"Refuse to save the message-queue blob `aref` to a saved state: warn and answer false (pl-thread.c)."
function save_message_queue(ld::PL_local_data{T}, aref::T, fd)::Bool where {T}
    gd = _query_gd(ld)
    serial = _mqref_serial(gd, aref)
    msg = "Cannot save reference to <message_queue>(0x" * string(serial; base=16) * ")"
    return PL_warningX(gd, ld, msg)
end

# PORT: pl-thread.c load_message_queue
# DIVERGES: the local data is an argument; `fd` is unused, as upstream's `(void)fd`.
"The atom a saved state gets for a message-queue blob it holds: `<saved-message-queue-ref>` (pl-thread.c)."
function load_message_queue(ld::PL_local_data, fd)::word
    return lookupAtom(
        _query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-message-queue-ref>"))
    )   # PL_new_atom
end

# ORIGINAL: `write_message_queue_ref` and `save_message_queue` in the form of the `write` and `save` slots of `PL_blob_t`
# (`aref` the atom word): upstream's C functions have that signature themselves.
"The `release` slot of `message_queue_blob`."
function release_message_queue_ref!(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    return release_message_queue_ref!(ld, _blob_term!(gd.atoms, gd.atom_symbols, T, aref))
end

"The `write` slot of `message_queue_blob`."
function write_message_queue_ref(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    return write_message_queue_ref(
        ld, s, _blob_term!(gd.atoms, gd.atom_symbols, T, aref), flags
    )
end

"The `save` slot of `message_queue_blob`."
function save_message_queue(ld::PL_local_data{T}, aref::word, fd::IOSTREAM)::Bool where {T}
    gd = _query_gd(ld)
    return save_message_queue(ld, _blob_term!(gd.atoms, gd.atom_symbols, T, aref), fd)
end

# PORT: pl-thread.c message_queue_blob
# (pl-thread.c:5529-5539 at the pin)
# `compare` and `acquire` are NULL upstream.
"The blob type of an anonymous message queue (pl-thread.c `message_queue_blob`): unique by payload, named `message_queue`."
const message_queue_blob = PL_blob_t(
    PL_BLOB_UNIQUE,
    "message_queue",
    release_message_queue_ref!,
    nothing,
    write_message_queue_ref,
    nothing,
    save_message_queue,
    load_message_queue
)

# ── THR-A17: the free list of local data and the `access` block's "in use" scans (pl-thread.c at swipl-devel 18168e62) ──────────────

# ORIGINAL: the identity word of an object that the `access` block of a thread record holds in place of a pointer
# (`PL_thread_info.access_functor_table`): `objectid`, never 0 (0 is NULL). An atom table has a method of its own (src/pl-atom.jl).
"The identity word of `x`, which the `access_*` members of a thread record hold for a pointer (ORIGINAL)."
_access_word(x)::UInt64 = UInt64(objectid(x))

# PORT: pl-thread.c free_local_data
# DIVERGES: `simpleMutexDelete(&ld->thread.scan_lock)`, `cnd_destroy`, `mtx_destroy` and `freeHeap(ld, sizeof(*ld))` have nothing to
# release (the synchronisation fold above, and the memory is the garbage collector's): the local data is dropped by the caller.
"Free the local data `ld` of an ended thread (pl-thread.c): nothing to release here."
function free_local_data(ld::AbstractLocalData)::Nothing
    return nothing
end

# PORT: pl-thread.c clean_ld_free_list
# DIVERGES: the chain `ld_free_list` / `ld->next_free` is `gd.thread.ld_free_list`, a `Vector` in the chain's order; the walk with
# the `prev` pointer is the in-place removal of an entry.
"Free the local data on the free list that no thread accesses any more (pl-thread.c)."
function clean_ld_free_list!(gd::PL_global_data)::Nothing
    list = gd.thread.ld_free_list
    i = 1
    while i <= length(list)
        ld = list[i]
        if !ldata_in_use(gd, ld)
            deleteat!(list, i)                  # *prev = ld->next_free
            free_local_data(ld)
        else
            i += 1                              # prev = &ld->next_free
        end
    end
    return nothing
end

# PORT: pl-thread.c maybe_free_local_data
# DIVERGES: the database is an argument (upstream reads GD); the local data that is still in use goes to the FRONT of the list.
"Free the local data `ld` of an ended thread now, or put it on the free list when a thread may still access it (pl-thread.c)."
function maybe_free_local_data!(gd::PL_global_data, ld::AbstractLocalData)::Nothing
    if !ldata_in_use(gd, ld)
        free_local_data(ld)
    else
        PL_LOCK(gd, L_THREAD)
        try
            clean_ld_free_list!(gd)
            pushfirst!(gd.thread.ld_free_list, ld)  # ld->next_free = ld_free_list
        finally
            PL_UNLOCK(gd, L_THREAD)
        end
    end
    return nothing
end

# PORT: pl-thread.c pl_kvs_in_use
# DIVERGES: the database is an argument; `info->access.kvs` is `info.access_kvs` (see `PL_thread_info`).
"Whether some thread reads the hash-table map `kvs` (pl-thread.c)."
function pl_kvs_in_use(gd::PL_global_data, kvs::KVS)::Bool
    ts = gd.thread
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing && info.access_kvs === kvs
            return true
        end
    end
    return false
end

# PORT: pl-thread.c pl_atom_table_in_use
# DIVERGES: the database is an argument; `info->access.atom_table` is the identity word `info.access_atom_table`.
"Whether some thread reads the atom table `tbl` (pl-thread.c)."
function pl_atom_table_in_use(gd::PL_global_data, tbl::atom_table)::Bool
    ts = gd.thread
    w = _access_word(tbl)
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing && (@atomic info.access_atom_table) == w
            return true
        end
    end
    return false
end

# PORT: pl-thread.c pl_atom_bucket_in_use
# DIVERGES: the database is an argument; a bucket is its identity word (`info.access_atom_bucket`; a bucket is a pointer upstream).
"Whether some thread reads the atom bucket whose identity word is `bucket` (pl-thread.c)."
function pl_atom_bucket_in_use(gd::PL_global_data, bucket::UInt64)::Bool
    ts = gd.thread
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing && (@atomic info.access_atom_bucket) == bucket
            return true
        end
    end
    return false
end

# PORT: pl-thread.c pl_atom_buckets_in_use
# DIVERGES: the database is an argument; the answer is a `Vector` of identity words of the buckets in use, in thread order, without the
# NULL that ends upstream's array (its 32-entry blocks that double are the vector's growth).
"The atom buckets that threads read, by thread id (pl-thread.c)."
function pl_atom_buckets_in_use(gd::PL_global_data)::Vector{UInt64}
    ts = gd.thread
    buckets = UInt64[]
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing
            bucket = @atomic info.access_atom_bucket    # read once: it may be released meanwhile
            bucket != 0 && push!(buckets, bucket)
        end
    end
    return buckets
end

# ORIGINAL: `info->access.atom_bucket` has one reader upstream, the thread. Engines the host made share the main thread's record: when two of them run
# in two tasks, one clears the word while the other still walks its bucket, so `pl_atom_buckets_in_use` may miss that bucket. The collector
# counts as running (`atoms_gc_active`): a `release` it calls may look an atom up. Two engines in one task, one called from a query
# of the other, are counted too: an engine does not know its task. An engine used outside a query is not seen.
"Whether two or more engines the host made run at this moment with one thread record."
function _host_engines_share_bucket(gd::PL_global_data)::Bool
    engines = _host_engines(gd)
    running = e -> e.query != 0 || e.atoms_gc_active
    for i in 2:length(engines), j in 1:(i - 1)
        a, b = engines[i], engines[j]
        a.thread_info === b.thread_info && running(a) && running(b) && return true
    end
    return false
end

# PORT: pl-thread.c predicates_in_use
# DIVERGES: the database is an argument; the answer is a `Vector` of the predicates without the NULL that ends upstream's array;
# `nothing` is upstream's NULL, answered while the data is being cleaned (`GD->halt.cleaning == CLN_DATA`).
"The predicates that threads access, by thread id; `nothing` while the data is cleaned up (pl-thread.c)."
function predicates_in_use(
    gd::PL_global_data{T}
)::Union{Nothing, Vector{Definition{T}}} where {T}
    gd.halt_cleaning == CLN_DATA && return nothing
    ts = gd.thread
    preds = Definition{T}[]
    Threads.atomic_fence()                          # MEMORY_BARRIER(): see acquire_def(). SYNC 11.0.4: 6e18e3242
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing
            def = @atomic info.access_predicate
            if def !== nothing
                push!(preds, def)
            end
        end
    end
    return preds
end

# PORT: pl-thread.c pl_functor_table_in_use
# DIVERGES: the engine `ld` is an argument (`PL_thread_self()` is `PL_thread_self(ld)`); `info->access.functor_table` is the identity
# word `info.access_functor_table`.
"Whether a thread other than the caller reads the functor table `ft` (pl-thread.c)."
function pl_functor_table_in_use(ld::PL_local_data, ft::functor_table)::Bool
    ts = _query_gd(ld).thread
    me = PL_thread_self(ld)
    w = _access_word(ft)
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if i != me && info !== nothing && info.access_functor_table == w
            return true
        end
    end
    return false
end

# ── THR-A18: the collector thread's request word and calls, the thread table's cleanup, `PL_cleanup_fork` and the C stack guard (pl-thread.c at swipl-devel 18168e62) ──
# The thread block's pieces that exist on no other line of the port. `signalGCThread` and
# `isSignalledGCThread` are in the THR-A19 block below, `GCmain` (S13GCT7) after `initPrologThreads!`. `free_prolog_thread` is in the THR-A25 block below (S13PROCPS).

# PORT: pl-thread.h GCREQUEST_AGC
# (pl-thread.h:71-73 at the pin: the bits of `GD->thread.gc.requests`)
const GCREQUEST_AGC = 1                 # an atom collection was requested (0x01)
const GCREQUEST_CGC = 2                 # a clause collection was requested (0x02)
const GCREQUEST_ABORT = 4               # the collector thread must stop (0x04)

# PORT: SWI-Prolog.h rc_cancel as PL_THREAD_CANCEL_FAILED
# (SWI-Prolog.h:1407-1410 at the pin: the answer of a thread's `cancel` function)
# DIVERGES: the three values of the enum as `Int` constants (`PL_THREAD_CANCEL_FAILED` is `false`, `PL_THREAD_CANCEL_JOINED` is `true`).
const PL_THREAD_CANCEL_FAILED = 0       # failed to cancel; try stop
const PL_THREAD_CANCEL_JOINED = 1       # cancelled and joined
const PL_THREAD_CANCEL_MUST_JOIN = 2    # cancelled, must join

# PORT: pl-thread.h C_STACK_MIN
# (pl-thread.h:617 at the pin: the C stack that must be free again before `c_stack_low` is cleared)
const C_STACK_MIN = 32 * 1024

# PORT: pl-thread.h NEW_C_STACK_MIN
# (pl-thread.h:638 at 11.1.0: the least C stack thread_create/3 gives a thread)
const NEW_C_STACK_MIN = C_STACK_MIN * 2

# ORIGINAL: the part of a task's stack `stack_avail` does not count. Upstream needs `C_STACK_MIN` (32 KiB) for all that runs before the next
# check. Here the same stretch needs more: (1) the lowest 32 KiB of a task's stack are the guard pages (JuliaLang/julia v1.13.5,
# src/gc-stacks.c:23, `jl_guard_size`); (2) the first call of a method compiles it on the stack of the task that calls it, and type
# inference and LLVM's passes recurse there (LLVM itself gives its threads 8 MiB where the system's default is 512 KiB); (3) a frame of the
# virtual machine's loop is larger than upstream's. An overflow is no Prolog error, so the reserve is chosen large: 1 MiB of the 8 MiB a
# task has (src/options.h:113, `JL_STACK_SIZE`). The number is not measured. A thread with the option c_stack(Size) gets it on top of Size.
const C_STACK_RESERVE = UInt(1024 * 1024)

# PORT: pl-thread.c gc_sig_request
# DIVERGES: a signal that is none of the three is an assertion error (upstream's `assert(0)` and then 0).
"The `GCREQUEST_*` bit that the signal `sig` stands for (pl-thread.c)."
function gc_sig_request(sig::Int)::Int
    if sig == SIG_ATOM_GC
        return GCREQUEST_AGC
    elseif sig == SIG_CLAUSE_GC
        return GCREQUEST_CGC
    elseif sig == SIG_PLABORT
        return GCREQUEST_ABORT
    end
    @assert false "gc_sig_request: $sig is no collector signal"
    return 0
end

# PORT: pl-thread.c signalGCThreadCond
# DIVERGES: the database is an argument; `pthread_mutex_lock`, `pthread_cond_signal` and `pthread_mutex_unlock` on `GD->thread.gc` are
# `lock`, `notify` (one waiter) and `unlock` on `gc_mutex` and `gc_cond`; the thread id is not read, as upstream's `(void)tid`.
"Add the request of the signal `sig` to the collector thread's request word and wake it (pl-thread.c)."
function signalGCThreadCond(gd::PL_global_data, tid::Int, sig::Int)::Bool
    ts = gd.thread
    lock(ts.gc_mutex)
    try
        ts.gc_requests |= gc_sig_request(sig)
        notify(ts.gc_cond; all=false)
    finally
        unlock(ts.gc_mutex)
    end
    return true
end

# PORT: pl-thread.c gc_running
# DIVERGES: the database is an argument; `GC_id` is `gd.thread.gc_id`; an id beyond the thread table reads as no thread (upstream indexes
# the array unchecked).
"The id of the collector thread when it is running, else 0 (pl-thread.c)."
function gc_running(gd::PL_global_data)::Int
    ts = gd.thread
    tid = ts.gc_id
    if tid > 0 && tid <= length(ts.infos)
        info = ts.infos[tid]
        if info !== nothing && info.status == PL_THREAD_RUNNING
            return tid
        end
    end
    return 0
end

# PORT: pl-thread.c cancelGCThread
# DIVERGES: the database is an argument; the answer is one of the `PL_THREAD_CANCEL_*` integers.
"Ask the collector thread to stop; it must then be joined (pl-thread.c)."
function cancelGCThread(gd::PL_global_data, tid::Int)::Int
    signalGCThreadCond(gd, tid, SIG_PLABORT)
    return PL_THREAD_CANCEL_MUST_JOIN
end

# PORT: pl-thread.c GCthread
# DIVERGES: (1) the database is an argument; `GC_id`, `GC_starting` and `GD->thread.gc.initialized` are fields of `gd.thread`, the
# compare-and-swap on `GC_starting` is made under `gc_mutex`; the mutex and the condition exist from the start, so the first start
# only sets `gc_initialized`. (2) the thread is `Threads.@spawn GCmain(gd)`, which cannot fail. With one Julia thread the branch of
# upstream's `rc != 0` is taken instead: tasks are cooperative, so a collector task would run only when the engine yields, which the VM
# does not do for it; `GC_starting` is reset, `GC_id` stays what it was and `signalGCThread` raises the signal in the calling engine.
"Start the collector thread unless one runs; the id it answers (pl-thread.c)."
function GCthread(gd::PL_global_data)::Int
    ts = gd.thread
    if ts.gc_id <= 0
        won = false
        lock(ts.gc_mutex)
        try
            if !ts.gc_starting                      # COMPARE_AND_SWAP_INT(&GC_starting, false, true)
                ts.gc_starting = true
                won = true
            end
        finally
            unlock(ts.gc_mutex)
        end
        if won
            if !ts.gc_initialized
                ts.gc_initialized = true            # pthread_mutex_init, pthread_cond_init
            else
                ts.gc_requests = 0
            end
            if Threads.nthreads() > 1
                # (inference barrier, docs/architecture.md "The recursive group")
                Threads.@spawn Base.invokelatest(GCmain, gd)::Nothing   # rc = pthread_create(&thr, &attr, GCmain, NULL)
            else
                ts.gc_starting = false              # pthread_create failed: GC_starting = false
            end
        end
    end
    return ts.gc_id
end

# PORT: pl-thread.c $gc_wait as pl_gc_wait1_va
# (PRED_IMPL("$gc_wait", 1, gc_wait, 0), pl-thread.c:7312-7336)
# DIVERGES: `pthread_cond_wait` is `wait` on `gc_cond` (a task that waits is not interrupted by a signal).
"`\$gc_wait(-Action)`: block until a collector request is pending; `Action` is the atom of the stop request (the quoted atom of that name), `garbage_collect_atoms` or `garbage_collect_clauses` (pl-thread.c)."
function pl_gc_wait1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    ts = _query_gd(ld).thread
    while true
        lock(ts.gc_mutex)
        req = try
            pending = ts.gc_requests
            if pending == 0
                wait(ts.gc_cond)
            end
            pending
        finally
            unlock(ts.gc_mutex)
        end
        local action::T
        if (req & GCREQUEST_ABORT) != 0
            action = mk_sym(T, Symbol("abort"))
        elseif (req & GCREQUEST_AGC) != 0
            action = mk_sym(T, :garbage_collect_atoms)
        elseif (req & GCREQUEST_CGC) != 0
            action = mk_sym(T, :garbage_collect_clauses)
        else
            continue
        end
        return PL_unify_atom(ld, A1, action) ? FTRUE : FFALSE
    end
end

# PORT: pl-thread.c $gc_clear as pl_gc_clear1_va
# (PRED_IMPL("$gc_clear", 1, gc_clear, 0), pl-thread.c:7338-7360)
"`\$gc_clear(+Action)`: clear the request for `garbage_collect_atoms` or `garbage_collect_clauses` (pl-thread.c)."
function pl_gc_clear1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    action = PL_get_atom_ex(ld, A1)
    action === nothing && return FFALSE
    local mask::Int
    if sym_key(action) == sym_key(mk_sym(T, :garbage_collect_atoms))
        mask = GCREQUEST_AGC
    elseif sym_key(action) == sym_key(mk_sym(T, :garbage_collect_clauses))
        mask = GCREQUEST_CGC
    else
        return PL_domain_error(ld, "action", A1) ? FTRUE : FFALSE
    end
    ts = _query_gd(ld).thread
    lock(ts.gc_mutex)
    try
        ts.gc_requests &= ~mask
    finally
        unlock(ts.gc_mutex)
    end
    return FTRUE
end

# PORT: pl-thread.c $gc_stop as pl_gc_stop0_va
# (PRED_IMPL("$gc_stop", 0, gc_stop, 0), pl-thread.c:7362-7370)
"`\$gc_stop`: ask a running collector thread to stop; false when none runs (pl-thread.c)."
function pl_gc_stop0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    tid = gc_running(gd)
    if tid != 0
        return cancelGCThread(gd, tid) != PL_THREAD_CANCEL_FAILED ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-thread.c cleanupThreads
# (pl-thread.c:1065-1100 at the pin)
# DIVERGES: a function of the database. (1) `destroyHTableWP(queueTable)` is `destroyHTable` on the queue table (its `free_symbol` hook
# runs on every queue), `queueTable = NULL` is `nothing` and `simpleMutexDelete(&queueTable_mutex)` has nothing to delete. (2) the free list,
# whose records upstream leaves dangling, is emptied. (3) `threadTable` is emptied. (4) `freeHeap(info)`
# for each record is the record dropped: `infos` is cut to the slot of thread 1, which is `nothing`, so `initPrologThreads!` makes a main
# thread again (`threads_ready = false`); `free_lingering` and `PL_free(GD->thread.threads)` have nothing to release.
"Release the thread table: the queues, the user mutexes, the alias table and every thread record (pl-thread.c)."
function cleanupThreads!(gd::PL_global_data)::Nothing
    ts = gd.thread
    qt = ts.queue_table
    if qt !== nothing
        destroyHTable(qt)
        ts.queue_table = nothing
    end
    mt = ts.mutex_table
    if mt !== nothing
        destroyHTable(mt)                           # destroyHTableWP(GD->thread.mutexTable)
        ts.mutex_table = nothing
    end
    empty!(ts.thread_table)
    empty!(ts.infos)                                # PL_free(GD->thread.threads)
    push!(ts.infos, nothing)
    empty!(ts.free)
    return nothing
end

# PORT: pl-thread.c PL_cleanup_fork
# DIVERGES: `will_exec = true` is under `O_ATFORK`, which no build defines; `stopItimer()` (under `O_PROFILE`, which the pin's build has)
# is not called: an interval timer made with `setitimer` survives an exec, the profiler's timer here (`timer_create`) belongs to its process: a
# forked child has none and an exec deletes it. The mask is the one of the OS thread the calling task runs on: the thread that execs.
"Remove the traces of Prolog that must not leak into a process that is about to exec: the signal mask (pl-thread.c)."
function PL_cleanup_fork()::Nothing
    resetSignalMask()
    return nothing
end

# PORT: pl-thread.c stack_avail
# DIVERGES: upstream takes the base of the stack from `CStackSize()`. The engine runs on the stack of a Julia task, whose base the runtime
# tells (`_task_stack_room`, src/os/pl-cstack.jl); `CStackSize` answers for the OS thread. `C_STACK_RESERVE` of the room is not counted.
# Without information the answer is `(size_t)-1`, as upstream's.
"The room left on the C stack of the calling thread, the reserve not counted; the largest `UInt` when it is not known (pl-thread.c)."
function stack_avail(ld::PL_local_data)::UInt
    avail = _task_stack_room()
    avail == typemax(UInt) && return avail
    return avail > C_STACK_RESERVE ? avail - C_STACK_RESERVE : UInt(0)
end

# PORT: pl-thread.c require_c_stack
# DIVERGES: the engine's record is `ld.thread_info`; the error is `PL_resource_error(ld, "c_stack")`.
"Whether `needed` bytes of C stack are free; when they are not, `resource_error(c_stack)` is raised once until the stack is free again (pl-thread.c)."
function require_c_stack(ld::PL_local_data{T}, needed::Integer)::Bool where {T}
    info = ld.thread_info
    if !info.c_stack_low && needed > stack_avail(ld)
        info.c_stack_low = true
        return PL_resource_error(ld, "c_stack")
    end
    return true
end

# PORT: pl-thread.c clear_low_c_stack
# DIVERGES: the engine's record is `ld.thread_info`.
"Clear the low C stack mark once more than `C_STACK_MIN` bytes are free again (pl-thread.c)."
function clear_low_c_stack(ld::PL_local_data)::Nothing
    info = ld.thread_info
    if info.c_stack_low && stack_avail(ld) > C_STACK_MIN
        info.c_stack_low = false
    end
    return nothing
end

# ── THR-A19: the signals to the collector thread, the clause collector's thread statistics and the CPU affinity list (pl-thread.c at swipl-devel 18168e62) ──
# What this block left for later is written since: the `thread_handle` group and its collector (THR-A23), `resizeThreadMax`,
# `PL_destroy_engine`, `activate_interactor` and `suspend_interactor` (THR-A24), the procps cache and `Sync*CPU` (S13PROCPS; the calling
# thread's `ThreadCPUTime` is `CLOCK_THREAD_CPUTIME_ID`), the simple-mutex wrappers and `markAtoms*MessageQueue*` (THR-A20, below), and the
# collector thread the signals below go to (`GCmain`, S13GCT7).

# PORT: pl-incl.h cgc_stats
# (pl-incl.h:1585-1590 at the pin: what `cgc_thread_stats` sums over the threads for the clause collector's cost estimate)
# DIVERGES: the members are `Int`; `dirty_pred_clauses` is filled by `pl-cgc.c`'s code, not by `cgc_thread_stats`.
"The clause collector's statistics of the threads (pl-incl.h `cgc_stats`): thread count, summed local stack size, dirty clauses, skipped erased clauses."
mutable struct cgc_stats
    threads::Int                                        # threads: # threads to scan
    local_size::Int                                     # local_size: summed size of local stacks
    dirty_pred_clauses::Int                             # dirty_pred_clauses: # clauses in dirty predicates
    erased_skipped::Int                                 # erased_skipped: # skipped clauses that are erased
end
cgc_stats() = cgc_stats(0, 0, 0, 0)

# PORT: pl-thread.c signalGCThread
# DIVERGES: the database is `_query_gd(ld)`; `raiseSignal` (src/pl-wam.jl) sets the signal's pending bit
# and `ALERT_SIGNAL`. The flag `gc_thread` is writable (!nothreads && PLFLAG_GCTHREAD, pl-prologflag.c:2621-2623),
# so the collector branch is taken while it is true. The main engine is entered first (`_set_main_engine!`): the collector's engine is made
# from it, and upstream's record of thread 1 holds it from the start. As upstream, the signal that starts the thread is raised in this
# engine unless the new thread has set `GC_id` by then.
"Signal the collector thread, or raise the signal in this engine when no collector thread takes it (pl-thread.c)."
function signalGCThread(ld::PL_local_data{T}, sig::Int)::Bool where {T}
    gd = _query_gd(ld)
    if truePrologFlag(ld, PLFLAG_GCTHREAD) && !gd.bootsession
        _set_main_engine!(gd, ld)                   # threads[1]->thread_data, set upstream at initPrologThreads
        tid = GCthread(gd)                          # (tid = GCthread()) > 0
        if tid > 0 && signalGCThreadCond(gd, tid, sig)
            return true
        end
    end
    return raiseSignal(ld, sig)                  # raiseSignal(LD, sig)
end

# PORT: pl-thread.c gcByGCThread
# SYNC: 10.1.21
"""
True if global atom and clause GC are done by the gc thread (pl-thread.c), so a `SIG_ATOM_GC` or `SIG_CLAUSE_GC` raised in another thread only asks
for its local sweep or local clause GC (see `agc_handler` and `cgc_handler`).
"""
function gcByGCThread(ld::PL_local_data)::Bool
    gd = _query_gd(ld)
    return truePrologFlag(ld, PLFLAG_GCTHREAD) && !gd.bootsession && gc_running(gd) > 0
end

# PORT: pl-thread.c isSignalledGCThread
# DIVERGES: the database is `_query_gd(ld)`; `PL_pending(sig)` is `pendingGcSignal` (src/pl-gc.jl).
"Whether the collector thread was signalled `sig` (its request word), or this engine has `sig` pending when no collector thread runs (pl-thread.c)."
function isSignalledGCThread(ld::PL_local_data{T}, sig::Int)::Bool where {T}
    gd = _query_gd(ld)
    if gc_running(gd) != 0
        return (gd.thread.gc_requests & gc_sig_request(sig)) != 0
    end
    return pendingGcSignal(ld, sig)                 # PL_pending(sig) == true
end

# ORIGINAL: `acquire_ldata(info)` (pl-inline.h:817-826). DIVERGES (forced): the mark `LD->thread.info->access.ldata` is not set: it makes another thread put off `free()`
# of the data, and there is no `free()` here: the collector keeps what this thread refers to (row in test/core_lang/test_s13rule1i_wb.jl). A record of the main thread that holds none yet (`_set_main_engine!`): the caller's own engine is its local data.
"The local data of the thread whose record is `info`, or `nothing`: the record's own while it is valid (`LD_MAGIC`), else `ld` when `info` is `ld`'s record."
function _acquire_ldata(
    ld::PL_local_data{T}, info::PL_thread_info{T}
)::Union{Nothing, PL_local_data{T}} where {T}
    tld = info.thread_data
    if tld !== nothing
        e = tld::PL_local_data{T}
        return (@atomic e.magic) == LD_MAGIC ? e : nothing  # ld && ld->magic == LD_MAGIC
    end
    return ld.thread_info === info && (@atomic ld.magic) == LD_MAGIC ? ld : nothing
end

# PORT: pl-thread.c cgc_thread_stats
# DIVERGES: (1) a slot that is `nothing` (a record that was freed; upstream's array keeps a record) is skipped; the local data of each record is
# `_acquire_ldata`, and `release_ldata` has nothing to release. (2) the size of a local stack is `_used_stack(tld, :local)` (`ltop - lbase`, in
# bytes); `ld->clauses.erased_skipped` is `tld.clauses_erased_skipped` (counted by `visibleClauseCNT`, src/pl-inline.jl; S99-CGC), added for a thread whose stack is not empty, as upstream. (3) the non-`O_PLMT` branch is not compiled.
# (4) Upstream's `PL_create_engine` gives every engine a thread record; the engines the host made with `PL_local_data{T}(gd)` share the main
# thread's, so those no record names are added after the records, from the list and under the locks of `markPredicatesHostEngines`.
"Add up the local stack sizes of the threads that run (pl-thread.c); false when clause GC is active, which already knows."
function cgc_thread_stats(ld::PL_local_data{T}, stats::cgc_stats)::Bool where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing
            tld = _acquire_ldata(ld, info)
            if tld !== nothing
                size = _used_stack(tld, :local)     # ltop - lbase
                if size > 0                         # if ( ltop > lbase )
                    stats.local_size += size
                    stats.threads += 1
                    stats.erased_skipped += tld.clauses_erased_skipped   # stats->erased_skipped += ld->clauses.erased_skipped
                end
            end
        end
        if @atomic gd.clauses_cgc_active            # if ( GD->clauses.cgc_active ) return false
            return false
        end
    end
    for eld in _host_engines(gd)                    # DIVERGES (4)
        (@atomic eld.magic) == LD_MAGIC || continue
        info = eld.thread_info
        counted = info.thread_data === eld || (info.thread_data === nothing && eld === ld)
        counted && continue                         # by the loop over the records
        lock(eld.scan_lock)
        try
            size = _used_stack(eld, :local)
            if size > 0
                stats.local_size += size
                stats.threads += 1
                stats.erased_skipped += eld.clauses_erased_skipped
            end
        finally
            unlock(eld.scan_lock)
        end
        if @atomic gd.clauses_cgc_active
            return false
        end
    end
    return true
end

# PORT: pl-thread.c get_cpuset
# DIVERGES: the set is returned (a `BitSet` of the CPU numbers; `nothing` is upstream's false, an error is pending) instead of filled into a
# `cpu_set_t`; the existence test is `PL_error(ERR_EXISTENCE, cpu, head)` (`PL_existence_error("cpu", head)`).
"The CPUs an affinity list names, as a `BitSet`; `nothing` after raising an error for an element that is no CPU, an empty list or a non-list (pl-thread.c)."
function get_cpuset(
    ld::PL_local_data{T}, affinity::term_t
)::Union{Nothing, BitSet} where {T}
    cpu_count = CpuCount()
    tail = PL_copy_term_ref(ld, affinity)
    head = PL_new_term_ref(ld)
    set = BitSet()
    n = 0
    while PL_get_list_ex(ld, tail, head, tail)
        i = PL_get_integer_ex(ld, head)
        i === nothing && return nothing
        if i < 0
            PL_domain_error(ld, "not_less_than_zero", head)
            return nothing
        end
        if i >= cpu_count
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :cpu), head)
            return nothing
        end
        push!(set, i)                               # CPU_SET(i, set)
        n += 1
        if n - 1 == 100 && !is_acyclic_cells(ld, -(tail + 1))   # n++ == 100 && !PL_is_acyclic(tail)
            PL_type_error(ld, "list", tail)
            return nothing
        end
    end
    PL_get_nil_ex(ld, tail) || return nothing
    if n == 0
        PL_domain_error(ld, "cpu_affinity", affinity)
        return nothing
    end
    return set
end

# PORT: pl-thread.c set_affinity
# DIVERGES: there is no `pthread_attr_t` (a thread is a Julia task, which has no CPU set to give): the list is validated by `get_cpuset`
# and the answer is 0 for a valid one, as `pthread_attr_setaffinity_np` answers upstream; `EINVAL` (22) is the answer when `get_cpuset`
# failed, as upstream's.
"Check the affinity list of `thread_create/3`: 0 when it names CPUs, `EINVAL` when it does not (an error is pending; pl-thread.c)."
function set_affinity(ld::PL_local_data, affinity::term_t)::Int
    get_cpuset(ld, affinity) === nothing && return EINVAL
    return 0
end

# ── THR-A20: the counted-mutex chain, the recursive mutex and the message queues' atom marking (pl-thread.c at swipl-devel 18168e62) ──
# The `thread_handle` group is THR-A23, `resizeThreadMax` and the interactor functions are THR-A24 (both below); the procps cache and
# `Sync*CPU` (under `LINUX_PROCFS`, which a build with `PTHREAD_CPUCLOCKS` does not compile) came with `reinit_threads_after_fork` (S13PROCPS).
# No code: `W32initMutexes`, `deleteMutexes` and `DllMain` (`USE_CRITICAL_SECTIONS`, a Windows DLL): they make and delete the critical sections of
# `_PL_mutexes` when the DLL is loaded and unloaded. The locks here are fields that the constructor of the database makes, and the collector
# takes them with it. `DllMain` also stores the DLL's handle in `GD->thread.instance`, which nothing reads.
# Two more of them: `win_thread_initialize` (`PTW32_STATIC_LIB`: it attaches a statically linked pthreads-win32) and `pl_dispatch_sem_init`
# (`USE_DISPATCH_SEM`, macOS: a semaphore of libdispatch in the shape of `sem_init`).

# PORT: pl-thread.c markAtomsMessageQueue
# DIVERGES: the record of each message is handed to `mark`: a queue does not name its atom table, so the two callers below pass
# `markAtomsRecord` of theirs; without the argument nothing is marked.
"Hand the record of every message of `queue`, head first, to `mark` (pl-thread.c; `mark` stands for `markAtomsRecord`)."
function markAtomsMessageQueue(
    queue::message_queue{T}, mark::F=_mark_record_nothing
)::Nothing where {T, F}
    msg = queue.head
    while msg !== nothing
        mark(msg.message::record{T})                # markAtomsRecord(msg->message): a message in the queue has its record
        msg = msg.next
    end
    return nothing
end

# ORIGINAL: the `mark` of the function above when a caller gives none.
"The default `mark` of `markAtomsMessageQueue`: nothing is marked."
_mark_record_nothing(_)::Nothing = nothing

# PORT: pl-thread.c markAtomsThreadMessageQueue
# DIVERGES: `&ld->thread.messages` is `_thread_queue`: the main thread's queue is `gd.thread.main_messages`, not in its local data. An engine
# attached to no database (`ld.GD === nothing`) has only `ld.thread_messages`. A thread whose queue is not made yet has nothing to mark.
# `mark` is `markAtomsRecord` unless a caller passes its own.
"Mark the messages in the thread queue of the thread of `ld`, holding the queue's `gc_mutex` (pl-thread.c)."
function markAtomsThreadMessageQueue(
    ld::PL_local_data{T}, mark::F=r -> markAtomsRecord(ld, r)
)::Nothing where {T, F}
    q = ld.GD === nothing ? ld.thread_messages : _thread_queue(ld)      # q = &ld->thread.messages
    q === nothing && return nothing
    lock((q::message_queue{T}).gc_mutex)            # simpleMutexLock(&q->gc_mutex)
    try
        markAtomsMessageQueue(q::message_queue{T}, mark)
    finally
        unlock((q::message_queue{T}).gc_mutex)      # simpleMutexUnlock(&q->gc_mutex)
    end
    return nothing
end

# PORT: pl-thread.c markAtomsMessageQueues
# DIVERGES: a function of the database (upstream reads `queueTable`); the enumerator is `newTableEnum` (no weak-pointer table); a table
# value is the number of the queue in `queue_refs` (a slot that is `nothing` was freed and is skipped); the queue table's mutex is
# `ts.queueTable_mutex`. `mark` as `markAtomsThreadMessageQueue`.
"Mark the messages of every queue of the queue table: the table's mutex is held while the next queue is taken and its `gc_mutex` locked, so a concurrent `message_queue_destroy/1` cannot free it (pl-thread.c)."
function markAtomsMessageQueues(
    gd::PL_global_data{T}, mark::F=r -> markAtomsRecord(gd, r)
)::Nothing where {T, F}
    ts = gd.thread
    qt = ts.queue_table
    if qt !== nothing                               # if ( queueTable )
        e = newTableEnum(qt::QueueTable{T})
        try
            while true
                found = false
                q::Union{Nothing, message_queue{T}} = nothing
                lock(ts.queueTable_mutex)           # simpleMutexLock(&queueTable_mutex)
                try
                    found, _, v = advanceTableEnum(e)
                    found && (q = ts.queue_refs[Int(v)])    # message_queue *q = val2ptr(tv)
                    q === nothing || lock(q.gc_mutex)       # simpleMutexLock(&q->gc_mutex)
                finally
                    unlock(ts.queueTable_mutex)
                end
                found || break
                q === nothing && continue
                try
                    markAtomsMessageQueue(q, mark)
                finally
                    unlock(q.gc_mutex)              # simpleMutexUnlock(&q->gc_mutex)
                end
            end
        finally
            freeTableEnum(e)
        end
    end
    return nothing
end

# PORT: pl-thread.c initSimpleMutex
# DIVERGES: (1) the database is an argument (upstream reads GD); `name` is not an argument: the name of a `counting_mutex` is a constant
# field, given when it is made (`allocSimpleMutex`). (2) `simpleMutexInit` has nothing to initialise: the lock is a constant field (the
# counters and the owner are reset). (3) `store_string` has nothing to copy. (4) the chain is `gd.thread.mutexes`, newest first.
"Reset the counters of the counted mutex `m` and put it first on the chain of the database's counted mutexes (pl-thread.c)."
function initSimpleMutex(gd::PL_global_data, m::counting_mutex)::Nothing
    m.count = 0
    m.lock_count = 0
    m.collisions = 0                                # O_CONTENTION_STATISTICS
    @atomic m.owner = nothing
    PL_LOCK(gd, L_MUTEX)
    try
        pushfirst!(gd.thread.mutexes, m)            # m->next = GD->thread.mutexes; GD->thread.mutexes = m
    finally
        PL_UNLOCK(gd, L_MUTEX)
    end
    return nothing
end

# PORT: pl-thread.c allocSimpleMutex
# DIVERGES: the database is an argument; `allocHeapOrHalt` is the construction of the struct.
"A new counted mutex called `name`, on the chain of the database's counted mutexes (pl-thread.c)."
function allocSimpleMutex(gd::PL_global_data, name::AbstractString)::counting_mutex
    m = counting_mutex(name)
    initSimpleMutex(gd, m)
    return m
end

# PORT: pl-thread.c deleteSimpleMutex
# DIVERGES: the database is an argument; a mutex that is not on the chain is left alone (upstream's unlink would cut the chain at
# its head); `simpleMutexDelete` and `remove_string` have nothing to release.
"Take the counted mutex `m` off the chain of the database's counted mutexes (pl-thread.c)."
function deleteSimpleMutex(gd::PL_global_data, m::counting_mutex)::Nothing
    PL_LOCK(gd, L_MUTEX)
    try
        chain = gd.thread.mutexes
        for i in eachindex(chain)
            if chain[i] === m
                deleteat!(chain, i)                 # m->next->prev = m->prev; m->prev->next = m->next
                break
            end
        end
    finally
        PL_UNLOCK(gd, L_MUTEX)
    end
    return nothing
end

# PORT: pl-thread.c freeSimpleMutex
# DIVERGES: the database is an argument; `freeHeap` is Julia's GC.
"Delete the counted mutex `m` (pl-thread.c `deleteSimpleMutex`) and release it."
function freeSimpleMutex(gd::PL_global_data, m::counting_mutex)::Nothing
    deleteSimpleMutex(gd, m)
    return nothing
end

# DIVERGES: Linux's values (errno.h), as `EINVAL` of src/os/pl-stream.jl and `EPERM` of src/pl-error.jl; `PTHREAD_MUTEX_RECURSIVE` is
# glibc's `PTHREAD_MUTEX_RECURSIVE_NP` (pthread.h).
const EBUSY = 16
const PTHREAD_MUTEX_RECURSIVE = 1

# PORT: pl-thread.c recursive_attr
# DIVERGES: the attribute is the constant it is set to (upstream makes the static `attr` once, under L_THREAD, so `*ap` points at it): the
# answer is the pair (return code, attribute), the return code 0 as the successful path's.
"The attribute of a recursive mutex: `(0, PTHREAD_MUTEX_RECURSIVE)` (pl-thread.c)."
function recursive_attr()::Tuple{Int, Int}
    return (0, PTHREAD_MUTEX_RECURSIVE)
end

# PORT: pl-thread.c recursiveMutexInit
# DIVERGES: `pthread_mutex_init` with the recursive attribute is a new `ReentrantLock` (a lock that was held is dropped, as a re-initialised
# one is); an attribute other than the recursive one cannot be made (a `ReentrantLock` is always recursive), so the answer 0 is the only one.
"Initialise the recursive mutex `m`: 0 on success, an errno otherwise (pl-thread.c)."
function recursiveMutexInit(m::recursiveMutex)::Int
    rc, _ = recursive_attr()
    rc != 0 && return rc
    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)
    return 0
end

# PORT: pl-mutex.h recursiveMutexDelete
# DIVERGES: `pthread_mutex_destroy(&(p->lock))` answers 0, or `EBUSY` for a mutex that is locked (glibc).
"Destroy the recursive mutex `m`: 0, or `EBUSY` when it is locked (pl-mutex.h, the `RECURSIVE_MUTEXES` form)."
function recursiveMutexDelete(m::recursiveMutex)::Int
    return islocked(m.lock) ? EBUSY : 0
end

# PORT: pl-mutex.h recursiveMutexLock
# DIVERGES: `pthread_mutex_lock` of a recursive mutex: the owner can lock it again; the answer is 0.
"Lock the recursive mutex `m`, waiting for it; 0 (pl-mutex.h, the `RECURSIVE_MUTEXES` form)."
function recursiveMutexLock(m::recursiveMutex)::Int
    lock(m.lock)
    return 0
end

# PORT: pl-mutex.h recursiveMutexTryLock
# DIVERGES: `pthread_mutex_trylock`: 0 when the lock was taken (also by its owner), `EBUSY` when another task holds it.
"Lock the recursive mutex `m` when it is free or ours: 0, else `EBUSY` (pl-mutex.h, the `RECURSIVE_MUTEXES` form)."
function recursiveMutexTryLock(m::recursiveMutex)::Int
    return trylock(m.lock) ? 0 : EBUSY
end

# PORT: pl-mutex.h recursiveMutexUnlock
# DIVERGES: `pthread_mutex_unlock` of a recursive mutex: 0, or `EPERM` when the calling task does not hold it (Julia's `unlock` raises an
# `ErrorException` there, which is the answer's source).
"Release one level of the recursive mutex `m`: 0, or `EPERM` when this task does not hold it (pl-mutex.h, the `RECURSIVE_MUTEXES` form)."
function recursiveMutexUnlock(m::recursiveMutex)::Int
    try
        unlock(m.lock)
    catch err
        err isa ErrorException || rethrow()
        return EPERM
    end
    return 0
end

# ── THR-A22: the owner/count recursive mutex, link_mutexes, msg_statistics (pl-thread.c at swipl-devel 18168e62) ──
# LEFT FOR LATER PIECES, with the reason: `write_thread_handle`, `release_thread_handle`, `save_thread`, `load_thread` need the
# `thread_handle` struct (wip/threads-j1, src/pl-global.jl: the blob's payload with `info`, `alias`, `symbol`); `resizeThreadMax` needs the
# thread table's doubling array (this line grows `infos` by one: that lane's representation); `activate_interactor`, `suspend_interactor` and
# `PL_destroy_engine` belong to the engine lane (wip/thr-q1: the `has_tid` flag of the engine's record); `attachConsole` calls the Prolog
# predicate `user:attach_console/0` and is written against a booted database; `deleteMutexes` is compiled for `USE_CRITICAL_SECTIONS` only.

# ORIGINAL: the `#ifndef RECURSIVE_MUTEXES` form of pl-mutex.h's `recursiveMutex`: the lock, the owner and the nesting count. The pl-thread.c
# functions below work on it (a Linux build defines RECURSIVE_MUTEXES and uses pl-mutex.h's macros over the recursive pthread mutex, which
# `recursiveMutex` above is); the owner is the `Task` (`pthread_t`; `nothing` is upstream's 0).
"A recursive mutex made of a plain lock, its owner and a count (pl-mutex.h `recursiveMutex` without RECURSIVE_MUTEXES)."
mutable struct recursiveMutexOwned
    lock::ReentrantLock
    owner::Union{Nothing, Task}
    count::UInt32
end
recursiveMutexOwned() = recursiveMutexOwned(ReentrantLock(), nothing, UInt32(0))

# ORIGINAL: the `#else /*RECURSIVE_MUTEXES*/` branch of `recursiveMutexInit` (pl-thread.c): `m->owner = 0; m->count = 0;` and a new lock.
"Initialise the owner/count recursive mutex `m`: no owner, count 0, a new lock; 0."
function recursiveMutexInit(m::recursiveMutexOwned)::Int
    m.owner = nothing                               # m->owner = 0
    m.count = UInt32(0)                             # m->count = 0
    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)
    return 0
end

# PORT: pl-thread.c recursiveMutexDelete
# DIVERGES: `pthread_mutex_destroy` answers 0, or `EBUSY` for a lock that is held (glibc); the lock itself is left to Julia's GC.
"Destroy the owner/count recursive mutex `m`: `EBUSY` while it has an owner, else 0 (pl-thread.c)."
function recursiveMutexDelete(m::recursiveMutexOwned)::Int
    m.owner !== nothing && return EBUSY             # if ( m->owner != 0 ) return EBUSY
    return islocked(m.lock) ? EBUSY : 0             # pthread_mutex_destroy(&(m->lock))
end

# PORT: pl-thread.c recursiveMutexLock
# DIVERGES: the owner is the calling `Task`, `pthread_equal(self, m->owner)` is `===`.
"Lock the owner/count recursive mutex `m`: the owner counts up, any other task waits for the lock and becomes the owner with count 1; 0 (pl-thread.c)."
function recursiveMutexLock(m::recursiveMutexOwned)::Int
    result = 0
    self = current_task()
    if m.owner === self                             # pthread_equal(self, m->owner)
        m.count += UInt32(1)
    else
        lock(m.lock)                                # result = pthread_mutex_lock(&(m->lock))
        m.owner = self
        m.count = UInt32(1)
    end
    return result
end

# PORT: pl-thread.c recursiveMutexTryLock
# DIVERGES: as `recursiveMutexLock`; `pthread_mutex_trylock` answers `EBUSY` for a lock another task holds.
"Try to lock the owner/count recursive mutex `m` without waiting: 0 for the owner (count up) or a free lock, else `EBUSY` (pl-thread.c)."
function recursiveMutexTryLock(m::recursiveMutexOwned)::Int
    result = 0
    self = current_task()
    if m.owner === self                             # pthread_equal(self, m->owner)
        m.count += UInt32(1)
    else
        result = trylock(m.lock) ? 0 : EBUSY        # result = pthread_mutex_trylock(&(m->lock))
        if result == 0
            m.owner = self
            m.count = UInt32(1)
        end
    end
    return result
end

# PORT: pl-thread.c recursiveMutexUnlock
# DIVERGES: `report` receives the two texts `Sdprintf` writes for a mutex of another owner (the pointer and the thread numbers are the
# `objectid`s of the mutex and the tasks); the default tells nobody. The count is an unsigned int that wraps, as upstream's.
"Release one level of the owner/count recursive mutex `m`: the lock goes at count 0; -1 (and two report texts) when another task owns it; 0 (pl-thread.c)."
function recursiveMutexUnlock(
    m::recursiveMutexOwned, report::F=_mark_record_nothing
)::Int where {F}
    result = 0
    self = current_task()
    if m.owner === self                             # pthread_equal(self, m->owner)
        m.count -= UInt32(1)                        # --m->count
        if m.count < 1
            m.owner = nothing                       # m->owner = 0
            unlock(m.lock)                          # result = pthread_mutex_unlock(&(m->lock))
        end
    elseif m.owner !== nothing                      # !pthread_equal(m->owner, 0)
        report("unlocking unowned mutex $(string(objectid(m), base = 16)),not done!!\n")
        report(
            "\tlocking thread was $(objectid(m.owner)) , unlocking is $(objectid(self))\n"
        )
        result = -1
    end
    return result
end

# PORT: pl-thread.c link_mutexes
# DIVERGES: the database is an argument; the chain `GD->thread.mutexes` is `gd.thread.mutexes`, the L_* table in its order (upstream chains
# `_PL_mutexes[i].next`, the head is `_PL_mutexes[0]`); a chain that was there is dropped, as the head pointer is overwritten.
# `initSimpleMutex` puts later mutexes before these.
"Make the chain of the counted mutexes the L_* table, `L_MISC` first (pl-thread.c)."
function link_mutexes(gd::PL_global_data)::Nothing
    chain = gd.thread.mutexes
    empty!(chain)                                   # GD->thread.mutexes = _PL_mutexes
    append!(chain, gd.mutexes)                      # m->next = m+1 for every entry but the last
    return nothing
end

# PORT: pl-thread.c msg_statistics
# DIVERGES: `O_QUEUE_STATS` (no Linux build defines it): the three counters (upstream's statics `getmsg`, `unified` and `skipped`) are
# arguments; `Sdprintf` goes to the local data's collected messages (`_qlf_Sdprintf!`, src/pl-qlf.jl), severity `:error`.
"Report the message-queue counters (pl-thread.c `msg_statistics`, `O_QUEUE_STATS`): `get_message: N, unified: N, skipped: N`."
function msg_statistics(
    ld::PL_local_data, getmsg::Integer, unified::Integer, skipped::Integer
)::Nothing
    _qlf_Sdprintf!(ld, "get_message: $getmsg, unified: $unified, skipped: $skipped\n")
    return nothing
end

# ── THR-A23: the thread handle blob and the collector of finished threads' handles (pl-thread.c at swipl-devel 18168e62) ──
# DIVERGES (for the block): (1) the hooks in the slots' form are `release_thread_handle`, `write_thread_handle`, `save_thread` and
# `load_thread` (below). (2) the payload of a thread blob is the handle's
# NUMBER in `gd.thread.handles` (upstream: the 8 bytes of the `thread_handle *`); a freed handle's slot is `nothing` (`PL_free`).
# (3) `info.symbol` of this port's record is the blob's atom word (`lookupBlob`'s `w`), 0 for none. (4) `thread_handle` keeps `info`,
# `symbol`, `alias`, `engine_id`, `flags` and `next_free` of upstream and flattens `interactor` as `interactor_*`. (5) `GD->thread` statics `gced_threads` and
# `thread_gc_running` are fields of `gd.thread`. (6) `destroy_interactor` is an argument: the last of `discard_thread`, the optional second of
# `thread_gc_loop`; the default raises. `start_thread_gc_thread` hands over `destroy_interactor!`, which upstream calls directly.

# PORT: pl-thread.h TH_IS_INTERACTOR
"The handle is an interactor (engine) (pl-thread.h `TH_IS_INTERACTOR`)."
const TH_IS_INTERACTOR = UInt32(0x0001)

# PORT: pl-thread.h TH_INTERACTOR_NOMORE
"An interactor has no more answers (pl-thread.h `TH_INTERACTOR_NOMORE`)."
const TH_INTERACTOR_NOMORE = UInt32(0x0002)

# PORT: pl-thread.h TH_INTERACTOR_DONE
"An interactor has answered its last answer (pl-thread.h `TH_INTERACTOR_DONE`)."
const TH_INTERACTOR_DONE = UInt32(0x0004)

# PORT: pl-thread.h thread_handle
# (pl-thread.h:161-177 at the pin; DIVERGES (4) above). `serial` is ORIGINAL: the number of the handle in `gd.thread.handles`.
"The handle of a thread or engine, what its blob names (pl-thread.h `thread_handle`)."
mutable struct thread_handle{T} <: AbstractThreadHandle
    info::Union{Nothing, PL_thread_info{T}}             # info: represented engine
    symbol::Union{Nothing, T}                           # symbol: associated symbol
    alias::Union{Nothing, T}                            # alias: alias name of the thread
    engine_id::Int                                      # engine_id: numeric engine id
    flags::UInt32                                       # flags: symbol flags (TH_*)
    serial::Int                                         # ORIGINAL: the number in gd.thread.handles (the blob's payload)
    interactor_query::Int                               # interactor.query: query handle (0: none)
    interactor_argv::Int                                # interactor.argv: the arguments (0: none)
    interactor_package::Union{Nothing, record{T}}       # interactor.package: exchanged term
    interactor_mutex::Union{Nothing, ReentrantLock}     # interactor.mutex: sync access (an engine's handle only)
    interactor_thread::Union{Nothing, T}                # interactor.thread: associated thread
    next_free::Union{Nothing, thread_handle{T}}         # next_free: free for GC
end

# ORIGINAL: the payload of a thread blob (upstream: the 8 bytes of a `thread_handle *`), as `_mqref_bytes`.
"The 8 bytes of a thread blob: the handle's number in `gd.thread.handles`, little-endian."
_thread_handle_bytes(serial::Int)::Vector{UInt8} =
    collect(reinterpret(UInt8, Int64[serial]))

# PORT: pl-thread.c symbol_thread_handle
# DIVERGES: the database is an argument; the handle is found by the number in the blob's payload; a handle that was freed reads as NULL.
"The handle the thread blob `a` names, or `nothing` when `a` is no thread blob (pl-thread.c)."
function symbol_thread_handle(
    gd::PL_global_data{T}, a::T
)::Union{Nothing, thread_handle{T}} where {T}
    is_blob(a) || return nothing                    # a && (data=PL_blob_data(a, &len, &type))
    return symbol_thread_handle(gd, blob_handle(a))
end

"`symbol_thread_handle` of an atom word (pl-thread.c); it makes no term and takes no lock, so it may be used under `handle_mutex`."
function symbol_thread_handle(
    gd::PL_global_data{T}, w::UInt64
)::Union{Nothing, thread_handle{T}} where {T}
    w == 0 && return nothing                        # a && ...: NULL_ATOM
    at = fetchAtomArray(gd.atoms, indexAtom(w))
    (at.type === thread_blob && length(at.name) >= 8) || return nothing     # type == &thread_blob
    serial = Int(reinterpret(Int64, at.name[1:8])[1])
    (1 <= serial <= length(gd.thread.handles)) || return nothing
    return gd.thread.handles[serial]::Union{Nothing, thread_handle{T}}
end

# PORT: pl-thread.c current_thread_handle
# SYNC: 10.1.21
"""
The handle of `info` with its symbol registered, or `nothing` if there is none (pl-thread.c). The caller holds `handle_mutex`. `free_thread_info`
sets the status to `PL_THREAD_UNUSED` before it takes `handle_mutex`, so we never give a handle to a freed thread. If atom-GC is destroying the
handle, its `release_thread_handle` waits for `handle_mutex`. We detach the handle from `info`, so the release merely frees it, and the caller can
create a new one.
"""
function current_thread_handle(
    gd::PL_global_data{T}, info::PL_thread_info{T}
)::Union{Nothing, thread_handle{T}} where {T}
    symbol = info.symbol
    (info.status == PL_THREAD_UNUSED || symbol == 0) && return nothing
    th = symbol_thread_handle(gd, symbol)
    registerAtomIfLive(gd.atoms, symbol) && return th

    th === nothing || (th.info = nothing)
    info.symbol = 0
    return nothing
end

# PORT: pl-thread.c init_interactor_mutex
# SYNC: 11.1.0
# DIVERGES: the mutex is a `ReentrantLock` of its own (`simpleMutexInit`), not the room behind the handle, which is therefore not made larger.
"""
Give the handle `th` of an engine its mutex, if it has none (pl-thread.c). `thread_property/2` may create the handle of an engine before
`\$engine_create/3` sets `info.is_engine`.
"""
function init_interactor_mutex(th::thread_handle)::Nothing
    th.interactor_mutex === nothing && (th.interactor_mutex = ReentrantLock())
    return nothing
end

# PORT: pl-thread.c create_thread_handle_
# SYNC: 10.1.21: the symbol of the handle is registered and the caller must unregister it. A detached thread holds a registration of its symbol, which
# is dropped by `free_thread_info`. `nothing`: the thread is gone. 11.1.0: `owner`.
# DIVERGES: the database is an argument; `PL_malloc` does not fail (the NULL result is not made); `info->symbol` is the blob's atom word
# (DIVERGES (3)).
"""
The handle of the thread `info`: the one it has, else a new one with its blob (pl-thread.c). Only the `owner`, the code that creates the thread, may
create the handle of a thread that is still `PL_THREAD_RESERVED`. `thread_property/2` may hold the `info` of a thread that terminated, after it was
reused for a new thread. If it created the handle before `thread_create/3` set `info.detached`, the detached registration would be missing.
"""
function create_thread_handle_(
    gd::PL_global_data{T}, info::PL_thread_info{T}, owner::Bool
)::Union{Nothing, thread_handle{T}} where {T}
    handle_mutex = gd.thread.handle_mutex

    lock(handle_mutex)
    th = try
        current_thread_handle(gd, info)
    finally
        unlock(handle_mutex)
    end
    th === nothing || return th

    ref = thread_handle{T}(                         # memset(ref, 0, sizeof(*ref))
        nothing, nothing, nothing, info.pl_tid, UInt32(0), 0, 0, 0, nothing, nothing,
        nothing,
        nothing
    )
    info.is_engine && init_interactor_mutex(ref)
    ref.serial = registry_add!(gd.thread.handles, ref)   # its own number: other threads make handles too
    bytes = _thread_handle_bytes(ref.serial)
    w, new = lookupBlob(gd.atoms, bytes, length(bytes), thread_blob)
    @assert new                                     # registered
    ref.symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)

    late = false
    lock(handle_mutex)
    try
        th = current_thread_handle(gd, info)
        late =
            th !== nothing || info.status == PL_THREAD_UNUSED ||
            (!owner && info.status == PL_THREAD_RESERVED)
        if !late
            ref.info = info
            info.symbol = w                         # info->symbol = ref->symbol
            if info.detached && !info.is_engine
                PL_register_atom(gd.atoms, w)       # see free_thread_info()
            end
        end
    finally
        unlock(handle_mutex)
    end
    if late                                         # another thread was faster or the thread is gone
        PL_unregister_atom(gd.atoms, w)             # ref.info is nothing: release frees ref
        return th
    end
    return ref
end

# PORT: pl-thread.c create_thread_handle
"`create_thread_handle_` for the code that creates the thread (pl-thread.c)."
create_thread_handle(
    gd::PL_global_data{T}, info::PL_thread_info{T}
) where {T} = create_thread_handle_(gd, info, true)::Union{Nothing, thread_handle{T}}

# ORIGINAL: `PL_free(ref)` of a handle: its slot in `gd.thread.handles` is cleared.
"Free the handle `ref`: its slot in `gd.thread.handles` becomes `nothing`."
function _free_thread_handle!(gd::PL_global_data, ref::thread_handle)::Nothing
    if 1 <= ref.serial <= length(gd.thread.handles) && gd.thread.handles[ref.serial] === ref
        gd.thread.handles[ref.serial] = nothing
    end
    return nothing
end

# PORT: pl-thread.c write_thread_handle
# DIVERGES: the database is an argument and the stream is a Julia `IO` (`Sfprintf`); `%p` of the handle is `0x` and the handle's number
# in hex. `flags` is unused, as upstream's.
"Write the thread blob `eref` as `<thread>(Id,Ptr)` or `<engine>(Id,Ptr)` (pl-thread.c)."
function write_thread_handle(
    gd::PL_global_data{T}, s::IO, eref::T, flags::Integer
)::Bool where {T}
    ref = symbol_thread_handle(gd, eref)::thread_handle{T}
    kind = (ref.flags & TH_IS_INTERACTOR) != 0 ? "engine" : "thread"
    print(s, "<", kind, ">(", ref.engine_id, ",0x", string(ref.serial; base=16), ")")
    return true
end

# PORT: pl-thread.c gc_thread
# DIVERGES: the `O_PLMT` branch only (the `#else` makes `destroy_interactor` of the handle); `free_released_handle` frees the handle;
# the compare-and-swap loop is made under `gced_lock`.
"Hand the handle `ref` of a finished thread to the collector of handles, or free it when the system is terminating (pl-thread.c)."
function gc_thread(gd::PL_global_data{T}, ref::thread_handle{T})::Nothing where {T}
    ts = gd.thread
    if gd.halt_cleaning == CLN_NORMAL               # otherwise we are terminating
        lock(ts.gced_lock)
        try
            ref.next_free = ts.gced_threads::Union{Nothing, thread_handle{T}}   # do { h = gced_threads; ref->next_free = h; } while CAS
            ts.gced_threads = ref
        finally
            unlock(ts.gced_lock)
        end
        start_thread_gc_thread(gd)
    else
        free_released_handle(gd, ref)               # SYNC 11.0.4: 821c07e15
    end
    return nothing
end

# PORT: pl-thread.c release_thread_handle
# DIVERGES: the database is an argument; the handle is the blob `aref`'s (a blob without a handle is released as no thread: true).
# Who counts the atom, as upstream: its `lookupBlob` one, which the creator gives back at once (`thread_create/3` of a thread that is not
# detached, `engine_create/4`), else `free_thread_info`; the alias one (`aliasThread!`), `thread_detach/1` one. `info.symbol`, `th.symbol` and
# `interactor_thread` count none: `info.symbol` is cleared here, the handle leaves `gd.thread.handles` when it is freed, and
# `interactor_thread` names a thread that is running the engine.
"The thread blob `aref` is released: its handle goes to the collector, or is freed when it names no thread (pl-thread.c)."
function release_thread_handle(gd::PL_global_data{T}, aref::T)::Bool where {T}
    ref = symbol_thread_handle(gd, aref)
    ref === nothing && return true
    # SYNC: 10.1.21
    lock(gd.thread.handle_mutex)                    # We are called from atom-GC, so we cannot use L_THREAD
    info = ref.info
    if info !== nothing                             # if ( (info=ref->info) )
        info.symbol = 0                             # free_thread_info() clears ref.info
        if info.discarded !== nothing               # a re-created handle: an older one is already queued
            ref.info = nothing
            info = nothing
        else
            info.discarded = ref
        end
    end
    unlock(gd.thread.handle_mutex)
    if info !== nothing
        gc_thread(gd, ref)
    else
        _free_thread_handle!(gd, ref)               # PL_free(ref)
    end
    return true
end

# PORT: pl-thread.c save_thread
# DIVERGES: the database and the local data are arguments; `fd` (unused, as upstream's) is kept; the text goes through `PL_warningX`; `%p`
# is `0x` and the handle's number in hex.
"Saving a thread handle (to qlf) is refused with a warning: `Cannot save reference to <thread>(Id,Ptr)`; false (pl-thread.c)."
function save_thread(
    gd::PL_global_data{T}, ld::PL_local_data{T}, aref::T, fd
)::Bool where {T}
    ref = symbol_thread_handle(gd, aref)::thread_handle{T}
    kind = (ref.flags & TH_IS_INTERACTOR) != 0 ? "engine" : "thread"
    return PL_warningX(
        gd, ld,
        string(
            "Cannot save reference to <", kind, ">(", ref.engine_id, ",0x",
            string(ref.serial; base=16), ")"
        )
    )
end

# PORT: pl-thread.c load_thread
# DIVERGES: the local data is an argument (`PL_new_atom` needs the table); `fd` is unused, as upstream's.
"Loading a saved thread handle gives the atom `<saved-thread-handle>` (pl-thread.c)."
function load_thread(ld::PL_local_data, fd)::word
    return lookupAtom(
        _query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-thread-handle>"))
    )   # PL_new_atom
end

# ORIGINAL: `release_thread_handle`, `write_thread_handle` and `save_thread` in the form of the slots of `PL_blob_t`.
"The `release` slot of `thread_blob`: `release_thread_handle` of the atom word `aref`."
function release_thread_handle(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    return release_thread_handle(gd, _blob_term!(gd.atoms, gd.atom_symbols, T, aref))
end

"The `write` slot of `thread_blob`."
function write_thread_handle(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    io = IOBuffer()
    rc = write_thread_handle(gd, io, _blob_term!(gd.atoms, gd.atom_symbols, T, aref), flags)
    Sfputs(take!(io), s)
    return rc
end

"The `save` slot of `thread_blob`."
function save_thread(ld::PL_local_data{T}, aref::word, fd::IOSTREAM)::Bool where {T}
    gd = _query_gd(ld)
    return save_thread(gd, ld, _blob_term!(gd.atoms, gd.atom_symbols, T, aref), fd)
end

# PORT: pl-thread.c thread_blob
# (pl-thread.c:1650-1659 at the pin)
# `compare` and `acquire` are NULL upstream.
"The blob type of a thread handle (pl-thread.c `thread_blob`): unique by payload, named `thread`."
const thread_blob = PL_blob_t(
    PL_BLOB_UNIQUE,
    "thread",
    release_thread_handle,
    nothing,
    write_thread_handle,
    nothing,
    save_thread,
    load_thread
)

# PORT: pl-thread.c discard_thread
# DIVERGES: (1) `pthread_detach` of a thread with a task marks it detached, `pthread_join` is `wait(info.task)` (a failed task is joined all
# the same); the compare-and-swap on `joining_by` is made under `L_THREAD`. (2) `destroy_interactor` is the last argument (DIVERGES (6)
# of the block).
# SYNC 11.0.4: 96e0943d3: a detached thread reclaims itself, also if it has completed and is not yet reclaimed. A detached thread registers
# its handle, but thread_property/2 may create the handle while the thread is being detached, after which atom-GC may reclaim it.
"Release what is left of the finished thread of the handle `h`: detach or join it, wait for its data to go, free its record (pl-thread.c)."
function discard_thread(
    gd::PL_global_data{T}, h::thread_handle{T}, destroy_interactor::F=_no_destroy_interactor
)::Nothing where {T, F}
    if (h.flags & TH_IS_INTERACTOR) != 0
        destroy_interactor(h, true, false)          # cannot be running
        return nothing
    end
    # SYNC: 10.1.21
    alive = false
    join = false
    info = nothing
    handle_mutex = gd.thread.handle_mutex
    PL_LOCK(gd, L_THREAD)
    try                                             # an error gives the lock back (DIVERGES, forced: the C cannot raise here)
        lock(handle_mutex)
        info = h.info
        info === nothing || (info.discarded = nothing)  # h is freed when we are done
        unlock(handle_mutex)
        if info === nothing                             # already reclaimed
            return nothing
        end
        alive = is_alive(info.status)
        if alive && !info.detached
            if info.has_tid
                lock(handle_mutex)                      # the handle may have been re-created: register it
                try
                    info.detached = true                    # pthread_detach(info->tid) == 0
                    info.symbol != 0 && registerAtomIfLive(gd.atoms, info.symbol)   # see free_thread_info()
                finally
                    unlock(handle_mutex)
                end
            end
        elseif !alive && !info.detached
            join = info.joining_by == 0                 # COMPARE_AND_SWAP_INT(&info->joining_by, 0, -1)
            if join
                info.joining_by = -1
            else                                        # thread_join/2 is joining and reclaims the thread
                lock(handle_mutex)
                h.info = nothing
                info.discarded = nothing
                unlock(handle_mutex)
                return nothing
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    info = info::PL_thread_info{T}

    if join                                         # SYNC 11.0.4: 96e0943d3 (upstream's comment (*))
        delay = 0.0001
        if info.task !== nothing
            try
                wait(info.task::Task)               # pthread_join
            catch err
                err isa TaskFailedException || rethrow()
            end
        end
        while info.thread_data !== nothing
            Pause(nothing, delay)
            if delay < 0.01
                delay *= 2
            end
        end
        free_thread_info(gd, info)
    end
    return nothing
end

# ORIGINAL: the default of `discard_thread`'s `destroy_interactor` (DIVERGES (6) of the block).
function _no_destroy_interactor(h, gc::Bool, unlock::Bool)
    error("destroy_interactor: the caller did not supply it")
end

# PORT: pl-thread.c free_released_handle
# SYNC 11.0.4: 821c07e15: free a handle that was released by atom-GC without discarding its thread, which is what we do while the system
# is terminating. release_thread_handle() made it info.discarded, where free_thread_info() finds it.
"Free the handle `h` that atom-GC released; its thread first forgets it (pl-thread.c)."
function free_released_handle(gd::PL_global_data{T}, h::thread_handle{T})::Nothing where {T}
    lock(gd.thread.handle_mutex)
    info = h.info
    if info !== nothing && info.discarded === h
        info.discarded = nothing
    end
    unlock(gd.thread.handle_mutex)
    _free_thread_handle!(gd, h)                     # PL_free(h)
    return nothing
end

# PORT: pl-thread.c thread_gc_loop
# DIVERGES: the database is an argument and the function runs as a `Task` (`start_thread_gc_thread`): the signal mask is not set (forced: it
# belongs to an OS thread, which runs other tasks too; rows in test/core_lang/test_s13rule1i_wb.jl);
# `destroy_interactor` is the optional argument handed to `discard_thread`; the pop of `gced_threads` is made under `gced_lock`.
"Discard and free every handle on the chain of handles awaiting collection, then clear `thread_gc_running` (pl-thread.c)."
function thread_gc_loop(
    gd::PL_global_data{T}, destroy_interactor::F=_no_destroy_interactor
)::Nothing where {T, F}
    ts = gd.thread
    while true
        local h::Union{Nothing, thread_handle{T}}
        lock(ts.gced_lock)
        try
            h = ts.gced_threads::Union{Nothing, thread_handle{T}}   # do { h = gced_threads; } while ( h && !CAS(..., h->next_free) )
            h === nothing || (ts.gced_threads = h.next_free)
        finally
            unlock(ts.gced_lock)
        end
        if h !== nothing
            if gd.halt_cleaning == CLN_NORMAL
                discard_thread(gd, h, destroy_interactor)
                _free_thread_handle!(gd, h)         # PL_free(h)
            else
                free_released_handle(gd, h)         # SYNC 11.0.4: 821c07e15
            end
        else
            break
        end
    end
    ts.thread_gc_running = false
    return nothing
end

# PORT: pl-thread.c start_thread_gc_thread
# DIVERGES: the detached pthread running `thread_gc_loop` is a scheduled `Task`, which is the result (upstream: void; `nothing` when
# the loop runs already); the `rc != 0` branch (`Failed to start thread gc thread`) cannot be taken.
"Start the task that collects the handles of finished threads, unless it runs (pl-thread.c)."
function start_thread_gc_thread(gd::PL_global_data)::Union{Nothing, Task}
    ts = gd.thread
    if !ts.thread_gc_running
        ts.thread_gc_running = true
        destroy = (h, gc::Bool, unlock::Bool) -> destroy_interactor!(gd, h, gc, unlock)
        t = Task(() -> thread_gc_loop(gd, destroy)) # pthread_create(&thr, &attr, thread_gc_loop, NULL)
        schedule(t)
        return t
    end
    return nothing
end

# ── THR-A24: engines as interactors, the thread array's capacity and the console (pl-thread.c at swipl-devel 18168e62) ──
# DIVERGES (for the block): (1) the database and the engine's local data are arguments (`GET_LD`, `GD`); the current engine is the calling task's
# slot (THR-T3), which `activate_interactor`, `suspend_interactor`, `PL_create_engine` and `PL_destroy_engine` read and write as upstream does.
# (2) LEFT TO OTHER LINES OR BUILDS:
# (the engine predicates `$engine_create`/3, `engine_destroy/1`, `engine_post/2,3`, `engine_fetch/1`, `engine_next/2` and `interactor_post_answer*` are
# the block "S02-ENG" below), `dummy_handler` (compiled only on other builds:
# the `HAVE_SEM_TIMEDWAIT` branch; `reinit_threads_after_fork`, the procps cache and `Sync*CPU` are written since, S13PROCPS), `deleteMutexes`, `W32initMutexes`, `DllMain` and the other Windows functions.

# PORT: pl-thread.c resizeThreadMax
# (pl-thread.c:1675-1687 at the pin)
# DIVERGES: `infos` grows by `push!` (see `alloc_thread`), so there is no new array to copy into and no old one to `linger`: only the capacity
# count `thread_max` doubles, which is what `alloc_thread` tests.
"Double the capacity count of the thread array, `thread_max` (pl-thread.c)."
function resizeThreadMax!(gd::PL_global_data)::Nothing
    ts = gd.thread
    newmax = ts.thread_max * 2                      # int newmax = GD->thread.thread_max*2;
    ts.thread_max = newmax                          # GD->thread.thread_max = newmax;
    return nothing
end

# ORIGINAL: the engine's local data the handle `th` names; `nothing` when the engine has ended.
"The local data of the engine the handle `th` names, or `nothing` when it has none (`th->info->thread_data`)."
function _handle_engine(th::thread_handle{T})::Union{Nothing, PL_local_data{T}} where {T}
    info = th.info
    info === nothing && return nothing
    ld = info.thread_data
    return ld isa PL_local_data{T} ? ld : nothing
end

# PORT: pl-thread.c get_interactor
# (pl-thread.c:4048-4093 at the pin)
# DIVERGES: the result is the handle or `nothing` (upstream: a Bool and `*thp`); the database and the local data are arguments.
"The handle of the engine `t` names (its blob, or its alias), else `nothing`; the error is raised when `warn` (pl-thread.c)."
function get_interactor(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, warn::Bool
)::Union{Nothing, thread_handle{T}} where {T}
    a = PL_get_atom(ld, t)
    if a === nothing
        warn && PL_type_error(ld, "engine", t)      # PL_type_error("engine", t)
        return nothing
    end
    symbol::T = a
    while true                                      # from_symbol:
        th = symbol_thread_handle(gd, symbol)
        if th !== nothing && (th.flags & TH_IS_INTERACTOR) != 0
            if th.info !== nothing ||
                (th.flags & (TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)) != 0
                return th
            end
            warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), t)
            return nothing
        elseif isTextAtom(symbol)
            w = get(gd.thread.thread_table, sym_key(symbol), UInt64(0))     # lookupHTable(threadTable, symbol)
            if w != 0
                symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)       # symbol = word2atom(w); goto from_symbol
                continue
            end
            warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), t)
            return nothing
        else
            warn && PL_type_error(ld, "engine", t)
            return nothing
        end
    end
end

# PORT: pl-thread.c is_engine as pl_is_engine1_va
# (PRED_IMPL("is_engine", 1, is_engine, 0), pl-thread.c:4504-4510 at the pin)
# DIVERGES: registered in `PL_predicates_from_thread` with the engine predicates (S02-ENG).
"`is_engine(@Term)`: true when `Term` is a live engine, or one whose last answer is still to be taken (pl-thread.c)."
function pl_is_engine1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_interactor(_query_gd(ld), ld, PL__t0, false) !== nothing ? FTRUE : FFALSE   # return get_interactor(A1, &th, false)
end

# PORT: pl-thread.c make_engine_options
# DIVERGES: a tuple of `PL_option_t` rows without the `NULL_ATOM` terminator; `pl_engine_create3_va` scans it.
"The option table of `engine_create/4`: `stack_limit(Size)`, `alias(Atom)`, `inherit_from(Term)` (pl-thread.c)."
const make_engine_options = (
    PL_option_t(:stack_limit, OPT_SIZE | OPT_INF),
    PL_option_t(:alias, OPT_ATOM),
    PL_option_t(:inherit_from, OPT_TERM)
)

# PORT: pl-thread.c YIELD_ENGINE_YIELD
# (#define YIELD_ENGINE_YIELD 256, pl-thread.c:4290: the code `engine_yield/1` makes `PL_next_solution` return)
"The result code with which `engine_yield/1` leaves `PL_next_solution` (pl-thread.c)."
const YIELD_ENGINE_YIELD = 256

# PORT: pl-thread.c thread_symbol
# (pl-thread.c:4391-4398 at the pin)
# DIVERGES: the database is read from `ld`; the symbol is the atom (`T`), `nothing` where the C returns NULL_ATOM (a thread
# without an alias that nothing asked for its handle).
"The symbol the thread of `ld` is known by: inside an engine its caller thread, else its own handle's symbol (pl-thread.c)."
function thread_symbol(ld::PL_local_data{T})::Union{Nothing, T} where {T}
    gd = _query_gd(ld)
    info = ld.thread_info
    info.symbol == 0 && return nothing
    a = _blob_term!(gd.atoms, gd.atom_symbols, T, info.symbol)
    if info.is_engine                               # ld->thread.info->is_engine
        th = symbol_thread_handle(gd, a)::thread_handle{T}      # symbol_thread_handle(ld->thread.info->symbol)
        return th.interactor_thread                 # th->interactor.thread
    end
    return a                                        # ld->thread.info->symbol
end

# PORT: pl-thread.c activate_interactor
# (pl-thread.c:4266-4278 at the pin)
# DIVERGES: the OS thread is the calling task: `set_system_thread_id` writes `has_tid` and the id (upstream sets `tid = pthread_self()` and
# `has_tid` first, then calls it).
"Make the engine of the handle `th` the calling task's current one and mark it as running on this thread; returns its local data (pl-thread.c)."
function activate_interactor(th::thread_handle{T})::PL_local_data{T} where {T}
    ld = (th.info::PL_thread_info{T}).thread_data::PL_local_data{T}     # PL_local_data_t *ld = th->info->thread_data;
    TLD_set_LD(ld)                                  # TLD_set_LD(ld);
    set_system_thread_id(ld.thread_info)            # ld->thread.info->tid = pthread_self(); has_tid = true; set_system_thread_id(...)
    return ld
end

# PORT: pl-thread.c suspend_interactor
# (pl-thread.c:4281-4290 at the pin)
"Leave the engine of the handle `th`, if it still has one, and make `me` the calling task's current engine again; returns `me` (pl-thread.c)."
function suspend_interactor(
    me::Union{Nothing, AbstractLocalData}, th::thread_handle
)::Union{Nothing, AbstractLocalData}
    info = th.info
    if info !== nothing
        detach_engine!(info.thread_data::PL_local_data)         # detach_engine(th->info->thread_data)
    end
    TLD_set_LD(me)                                  # TLD_set_LD(me);
    return me
end

# PORT: pl-thread.c PL_create_engine
# (pl-thread.c:7118-7132 at the pin)
# DIVERGES: the main engine `ldmain` is an argument (`PL_thread_attach_engine`'s source of the copied state); the result is the engine's local data
# or `nothing` (NULL). `PL_set_engine` answers `(code, old)`.
"Make a new engine and leave the calling task attached to the engine it had; `nothing` when none can be made (pl-thread.c)."
function PL_create_engine(
    ldmain::PL_local_data{T}, attributes::Union{Nothing, PL_thread_attr}=nothing
)::Union{Nothing, PL_local_data{T}} where {T}
    _set_main_engine!(_query_gd(ldmain), ldmain)    # threads[1]->thread_data, before `current` is read: it is the engine put back
    _, current = PL_set_engine(nothing)             # PL_set_engine(NULL, &current);
    e = nothing
    if PL_thread_attach_engine(ldmain, attributes) >= 0
        e = PL_current_engine()                     # e = PL_current_engine();
    end
    _set_engine(current)                            # PL_set_engine(current, NULL);
    return e isa PL_local_data{T} ? e : nothing
end

# PORT: pl-thread.c PL_destroy_engine
# (pl-thread.c:7134-7155 at the pin)
# DIVERGES: `ldmain` is not an argument: `PL_ENGINE_MAIN` as `e` answers false (`PL_set_engine` cannot name the main engine without it).
"Destroy the engine `e`: attach to it, let go of it as `PL_thread_destroy_engine` does, and attach again to the engine the task had (pl-thread.c)."
function PL_destroy_engine(
    e::Union{Nothing, AbstractLocalData, PL_engine_special}
)::Bool
    if e === PL_current_engine()
        return PL_thread_destroy_engine()           # rc = PL_thread_destroy_engine();
    end
    code, current = _set_engine(e)                  # if ( PL_set_engine(e, &current) == PL_ENGINE_SET )
    if code == PL_ENGINE_SET
        rc = PL_thread_destroy_engine()
        _set_engine(current)                        # PL_set_engine(current, NULL);
        return rc
    end
    return false
end

# PORT: pl-thread.c unalias_thread
# DIVERGES: the database is an argument.
"Remove the alias of the handle `th` from the thread table (pl-thread.c)."
function unalias_thread!(gd::PL_global_data{T}, th::thread_handle{T})::Nothing where {T}
    name = th.alias
    if name !== nothing
        symbol = pop!(gd.thread.thread_table, sym_key(name), UInt64(0))     # deleteHTable(threadTable, th->alias)
        if symbol != 0
            th.alias = nothing                      # th->alias = NULL_ATOM;
            w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name::T)
            PL_unregister_atom(gd.atoms, w)                         # PL_unregister_atom(name)
            PL_unregister_atom(gd.atoms, symbol)
        end
    end
    return nothing
end

# PORT: pl-thread.c destroy_interactor
# (pl-thread.c:4179-4206 at the pin)
# DIVERGES: `th.info` is cleared here. The query
# is closed in the engine's own local data (`PL_set_engine` to it and back). the mutex is a
# `ReentrantLock` (`simpleMutexUnlock`, `simpleMutexDelete`: unlock, then drop it); the `O_PLMT` branch only.
"End the interactor `th`: its query is closed, its engine destroyed, its package and mutex dropped and its alias removed (pl-thread.c)."
function destroy_interactor!(
    gd::PL_global_data{T}, th::thread_handle{T}, gc::Bool, unlock::Bool
)::Nothing where {T}
    if th.interactor_query != 0
        eld = _handle_engine(th)::PL_local_data{T}
        _, me = PL_set_engine(eld)                  # PL_set_engine(th->info->thread_data, &me);
        PL_close_query(eld, th.interactor_query)    # PL_close_query(th->interactor.query);
        _set_engine(me)                             # PL_set_engine(me, NULL);
        th.interactor_query = 0
    end
    info = th.info
    if info !== nothing
        PL_destroy_engine(info.thread_data::Union{Nothing, PL_local_data{T}})   # PL_destroy_engine(th->info->thread_data);
        @atomic gd.thread.engines_finished += 1     # ATOMIC_INC(&GD->statistics.engines_finished);
        th.info = nothing                           # assert(th->info == NULL || gc): free_thread_info does it upstream
    end
    package = th.interactor_package
    package === nothing || PL_erase(gd, package)
    th.interactor_package = nothing                 # PL_erase(th->interactor.package); th->interactor.package = 0;
    clear(th, TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)    # clear(th, (TH_INTERACTOR_NOMORE|TH_INTERACTOR_DONE));
    mutex = th.interactor_mutex
    if unlock && mutex !== nothing
        Base.unlock(mutex)                          # simpleMutexUnlock(th->interactor.mutex); (`engine_destroy` locked it)
    end
    # SYNC: 10.1.21
    if gc                                           # otherwise other threads may use it;
        th.interactor_mutex = nothing               # it is deleted by release_thread_handle()
    end
    unalias_thread!(gd, th)                         # unalias_thread(th);
    return nothing
end

# PORT: pl-thread.c done_interactor
# (pl-thread.c:4216-4230 at the pin)
# DIVERGES: the asserts of the `#ifndef NDEBUG` branch are `@assert`s over the engine's record.
"The engine of the handle `th` computed its last result: destroy the engine, keep the handle and its alias valid for the last `engine_next/2` (pl-thread.c)."
function done_interactor!(gd::PL_global_data{T}, th::thread_handle{T})::Nothing where {T}
    info = th.info::PL_thread_info{T}
    @assert info.open_count == 1                    # assert(e->thread.info->open_count == 1);
    @assert info.thread_data === PL_current_engine()    # assert(e == LD);
    set(th, TH_INTERACTOR_DONE)                  # set(th, TH_INTERACTOR_DONE);
    PL_thread_destroy_engine()                      # PL_thread_destroy_engine();
    @atomic gd.thread.engines_finished += 1         # ATOMIC_INC(&GD->statistics.engines_finished);
    th.info = nothing                               # assert(th->info == NULL): free_thread_info does it upstream
    return nothing
end

# PORT: pl-thread.c copy_debug_mode
# (pl-thread.c:4252-4264 at the pin)
# DIVERGES: the engine's local data is an argument of `debugmode` and `tracemode` (upstream: `WITH_LD(to)`).
"Give the engine `to` the debug mode and the trace mode of the engine `from` (pl-thread.c)."
function copy_debug_mode!(to::PL_local_data{T}, from::PL_local_data{T})::Nothing where {T}
    if to.debugstatus_debugging != from.debugstatus_debugging
        debugmode(to, from.debugstatus_debugging, nothing, UInt32(0))   # debugmode(to, from->_debugstatus.debugging, NULL, 0)
    end
    if to.debugstatus_tracing != from.debugstatus_tracing
        tracemode(to, from.debugstatus_tracing, nothing)                # tracemode(from->_debugstatus.tracing, NULL)
    end
    return nothing
end

# ── S02-ENG: the engine predicates (pl-thread.c:4097-4502 at swipl-devel 18168e62) ──
# DIVERGES (for the block): (1) the database and the calling engine are arguments (`PRED_LD`, `GD`); the new engine is a copy of the main
# thread's, as upstream, whatever engine calls (swipl 10.1.20 asked: a flag and the source module set in a thread are not seen in its engine).
# (2) TH1, the interactor's mutex: upstream's `simpleMutexLock(th->interactor.mutex)` waits when another thread runs the engine, and this block
# waits likewise (`lock` of the handle's `ReentrantLock`); when the CALLING task holds it (the engine calls itself, or the engine that called
# it: upstream waits for a mutex it holds) `_lock_interactor!` raises `permission_error(destroy|post_to|resume, engine, E)` instead.
# (3) records hold their own values: a term recorded in one engine is read in another
# (`PL_record`/`PL_recorded` take the local data), so the answer and the package need no `duplicate_term`.

# ORIGINAL: upstream's `LD->stacks.limit`, which is in bytes; the local data keeps positions (words).
"The limit of the stacks of `ld` in bytes."
_stack_limit_bytes(ld::PL_local_data)::Int =
    Int(min(widen(ld.stacks_limit) * 8, typemax(Int)))

# ORIGINAL: `simpleMutexLock(th->interactor.mutex)` of the engine predicates, with the named TH1 divergence of the block (2).
"Take the mutex of the engine `th`; false, `permission_error(Op, engine, Ref)` raised, when this task holds it already (pl-thread.c `simpleMutexLock`)."
function _lock_interactor!(
    ld::PL_local_data{T}, th::thread_handle{T}, op::String, ref::term_t
)::Bool where {T}
    m = th.interactor_mutex::ReentrantLock
    if islocked(m) && m.locked_by === current_task()    # DIVERGES (TH1): upstream waits for a mutex this thread holds
        PL_permission_error(ld, op, "engine", ref)
        return false
    end
    lock(m)                                         # simpleMutexLock(th->interactor.mutex)
    return true
end

# PORT: pl-thread.c $engine_create as pl_engine_create3_va
# (PRED_IMPL("$engine_create", 3, engine_create, 0), pl-thread.c:4097-4170 at the pin)
# DIVERGES: see the block. `stack_limit` is in bytes, the engine's local data keeps positions (`initialise_thread`); with none the engine takes
# the creator's limit. The
# `inherit_from` option is scanned and not used, as upstream. `PL_no_memory()` is `resource_error(memory)`.
# The `assert(0)` of upstream (TBD: copy exception) is an assertion; the creator's engine is made current again first.
"`\$engine_create(-Handle, +GoalAndTemplate, +Options)`: make an engine that runs `Goal` and answers `Template` (pl-thread.c)."
function pl_engine_create3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)
    vals = PL_scan_options(ld, A3, 0, "engine_option", make_engine_options)
    vals === nothing && return FFALSE               # if ( !PL_scan_options(...) ) return false;
    stack = vals[1] === nothing ? 0 : vals[1]::Int
    alias = vals[2] === nothing ? nothing : vals[2]::T
    attrs = PL_thread_attr()                        # PL_thread_attr_t attrs = {0};
    if stack != 0
        attrs.stack_limit = stack < 0 ? typemax(Int) : stack    # attrs.stack_limit = stack (a size_t past 2^63-1, `inf` included)
    else
        attrs.stack_limit = _stack_limit_bytes(ld)  # attrs.stack_limit = LD->stacks.limit
    end

    new = PL_create_engine(ld, attrs)               # if ( (new = PL_create_engine(&attrs)) )
    new === nothing && return PL_resource_error(ld, "memory") ? FTRUE : FFALSE      # return PL_no_memory()
    info = new.thread_info::PL_thread_info{T}
    info.is_engine = true                           # new->thread.info->is_engine = true
    th = create_thread_handle(gd, info)::thread_handle{T}   # th = create_thread_handle(new->thread.info)
    init_interactor_mutex(th)                       # may be created without (SYNC: 11.1.0)
    set(th, TH_IS_INTERACTOR)                    # set(th, TH_IS_INTERACTOR)
    @atomic gd.thread.engines_created += 1          # ATOMIC_INC(&GD->statistics.engines_created)

    if alias !== nothing
        if !aliasThread!(ld, info.pl_tid, mk_sym(T, :engine), alias)
            destroy_interactor!(gd, th, false, false)
            return FFALSE
        end
    end

    if !unify_thread_id(ld, A1, info)               # unify_thread_id(A1, new->thread.info)
        destroy_interactor!(gd, th, false, false)
        if PL_exception(ld, 0) == 0
            return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, A1) ? FTRUE : FFALSE
        end
        return FFALSE
    end
    PL_unregister_atom(gd.atoms, info.symbol, ld)       # PL_unregister_atom(th->symbol)

    pred = lookupProcedure(mk_sym(T, :call), 1, MODULE_system(gd))     # _PL_predicate("call", 1, "system", ...)
    r = PL_record(ld, A2)
    rc, me = PL_set_engine(new)                     # rc = PL_set_engine(new, &me)
    @assert rc == PL_ENGINE_SET
    t = PL_new_term_ref(new)                        # WITH_LD(new)
    argv = PL_new_term_refs(new, 2)
    th.interactor_argv = argv
    if t != 0 && argv != 0 && PL_recorded(new, r, t) && _PL_get_arg(new, 1, t, argv) &&
        _PL_get_arg(new, 2, t, argv + 1)
        th.interactor_query = PL_open_query(
            gd, new, nothing, PL_Q_CATCH_EXCEPTION | PL_Q_ALLOW_YIELD | PL_Q_EXT_STATUS,
            pred, argv + 1
        )
        _set_engine(me)                             # PL_set_engine(me, NULL)
    else
        _set_engine(me)
        @assert false "\$engine_create/3: the goal could not be copied into the engine"  # assert(0); /* TBD: copy exception */
    end
    PL_erase(ld, r)                                     # PL_erase(r)
    return FTRUE
end

# PORT: pl-thread.c engine_destroy as pl_engine_destroy1_va
# (PRED_IMPL("engine_destroy", 1, engine_destroy, 0), pl-thread.c:4233-4247 at the pin)
# DIVERGES: see the block (2): `_lock_interactor!` refuses when the calling task holds the engine's mutex (`permission_error(destroy, engine, E)`).
"`engine_destroy(+Engine)`: destroy the engine (pl-thread.c)."
function pl_engine_destroy1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)
    th = get_interactor(gd, ld, A1, true)
    th === nothing && return FFALSE                 # if ( get_interactor(A1, &th, true) )
    if th.info === ld.thread_info                   # if ( th->info == LD->thread.info )
        return PL_permission_error(ld, "destroy", "engine", A1) ? FTRUE : FFALSE
    end

    _lock_interactor!(ld, th, "destroy", A1) || return FFALSE      # simpleMutexLock(th->interactor.mutex)
    destroy_interactor!(gd, th, false, true)        # destroy_interactor(th, false, true): it unlocks
    return FTRUE
end

# PORT: pl-thread.c interactor_post_answer_nolock
# (pl-thread.c:4293-4389 at the pin; the `#define YIELD_ENGINE_YIELD` is above)
# DIVERGES: the database and the calling engine `me` are arguments (`LD`); `WITH_LD(activate_interactor(th))` is `activate_interactor` and the
# engine's local data `eld` passed on; `WITH_LD(suspend_interactor(me, th))` is `suspend_interactor(me, th)` and `ld` (`me`). The default case
# (an unknown code) leaves the engine first and raises in the caller's local data (upstream raises with the engine still current). A Julia
# error from the engine's query leaves the engine and is raised again. `r`, the answer, is a record of the engine's local data, read in the caller's.
"Run the engine `th` to its next answer and unify it with `term`; `package` is the term handed to it, if any (pl-thread.c)."
function interactor_post_answer_nolock(
    gd::PL_global_data{T}, ld::PL_local_data{T}, th::thread_handle{T}, ref::term_t,
    package::Union{Nothing, term_t}, term::term_t
)::Bool where {T}
    me = ld                                         # PL_engine_t me = LD;

    if package !== nothing && th.interactor_package !== nothing
        return PL_permission_error(ld, "post_to", "engine", ref)
    end

    if th.interactor_query == 0
        if (th.flags & TH_INTERACTOR_NOMORE) != 0
            clear(th, TH_INTERACTOR_NOMORE)       # clear(th, TH_INTERACTOR_NOMORE)
            set(th, TH_INTERACTOR_DONE)          # set(th, TH_INTERACTOR_DONE)
            return false
        end
        return PL_existence_error(ld, "engine", ref)
    end

    if package !== nothing
        th.interactor_package = PL_record(ld, package)
    end

    eld = activate_interactor(th)                   # WITH_LD ( activate_interactor(th) )
    local r::record{T}

    copy_debug_mode!(eld, me)                       # copy_debug_mode(LD, me)
    q = th.interactor_query
    rc = try
        PL_next_solution(gd, eld, q)                # int rc = PL_next_solution(th->interactor.query)
    catch
        suspend_interactor(me, th)
        rethrow()
    end

    if rc == PL_S_TRUE
        r = PL_record(eld, th.interactor_argv)
    elseif rc == PL_S_LAST
        r = PL_record(eld, th.interactor_argv)
        PL_close_query(eld, q)
        th.interactor_query = 0
        done_interactor!(gd, th)
        set(th, TH_INTERACTOR_NOMORE)            # set(th, TH_INTERACTOR_NOMORE)
    elseif rc == PL_S_FALSE
        PL_close_query(eld, q)
        th.interactor_query = 0
        done_interactor!(gd, th)
        suspend_interactor(me, th)
        return false
    elseif rc == PL_S_EXCEPTION
        er = PL_record(eld, PL_exception(eld, q))   # record_t r = PL_record(PL_exception(th->interactor.query))
        PL_close_query(eld, q)
        th.interactor_query = 0
        done_interactor!(gd, th)
        suspend_interactor(me, th)                  # WITH_LD(suspend_interactor(me, th))
        ex = PL_new_term_ref(ld)
        ok = ex != 0 && PL_recorded(ld, er, ex) && PL_raise_exception(ld, ex)
        PL_erase(ld, er)
        return ok
    elseif rc == YIELD_ENGINE_YIELD                 # engine_yield/1
        r = PL_record(eld, PL_yielded(eld, q))      # r = PL_record(PL_yielded(th->interactor.query))
    else
        suspend_interactor(me, th)                  # DIVERGES: see above
        ex = PL_new_term_ref(ld)
        return ex != 0 && PL_put_integer(ld, ex, rc) &&
               PL_domain_error(ld, "engine_yield_code", ex)
    end

    suspend_interactor(me, th)                      # WITH_LD(suspend_interactor(me, th))
    t = PL_new_term_ref(ld)
    ok = t != 0 && PL_recorded(ld, r, t) && PL_unify(ld, term, t)
    PL_erase(ld, r)
    return ok
end

# PORT: pl-thread.c interactor_post_answer
# (pl-thread.c:4402-4423 at the pin)
# DIVERGES: see the block (2): the mutex is refused when this task holds it (`permission_error(resume, engine, Ref)`), and released by `finally`.
"Post `package` (if any) to the engine `ref` names and unify its next answer with `term` (pl-thread.c)."
function interactor_post_answer(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ref::term_t,
    package::Union{Nothing, term_t}, term::term_t
)::Bool where {T}
    th = get_interactor(gd, ld, ref, true)
    th === nothing && return false                  # if ( get_interactor(ref, &th, true) )
    _lock_interactor!(ld, th, "resume", ref) || return false    # simpleMutexLock(th->interactor.mutex)
    mutex = th.interactor_mutex::ReentrantLock
    try
        th.interactor_thread = thread_symbol(ld)    # th->interactor.thread = thread_symbol(LD)
        rc = interactor_post_answer_nolock(gd, ld, th, ref, package, term)
        th.interactor_thread = nothing              # th->interactor.thread = NULL_ATOM
        return rc
    finally
        unlock(mutex)                               # simpleMutexUnlock(th->interactor.mutex)
    end
end

# PORT: pl-thread.c engine_next as pl_engine_next2_va
# (PRED_IMPL("engine_next", 2, engine_next, 0), pl-thread.c:4428-4433 at the pin)
"`engine_next(+Engine, -Next)`: run the engine to its next answer (pl-thread.c)."
function pl_engine_next2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return interactor_post_answer(_query_gd(ld), ld, A1, nothing, A2) ? FTRUE : FFALSE
end

# PORT: pl-thread.c engine_post as pl_engine_post2_va
# (PRED_IMPL("engine_post", 2, engine_post, 0), pl-thread.c:4437-4461 at the pin)
# DIVERGES: see the block (2): `permission_error(post_to, engine, E)` also when this task holds the engine's mutex. The record is made in the
# calling engine's local data and read by `engine_fetch/1` in the engine's.
"`engine_post(+Engine, +Term)`: make `Term` available to `engine_fetch/1` of the engine (pl-thread.c)."
function pl_engine_post2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    th = get_interactor(gd, ld, A1, true)
    th === nothing && return FFALSE                 # if ( get_interactor(A1, &th, true) )
    _lock_interactor!(ld, th, "post_to", A1) || return FFALSE   # simpleMutexLock(th->interactor.mutex)
    mutex = th.interactor_mutex::ReentrantLock
    try
        if th.interactor_query == 0                 # destroyed while we waited (SYNC: 10.1.21)
            return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), A1) ? FTRUE : FFALSE
        end
        if th.interactor_package === nothing        # if ( !th->interactor.package )
            th.interactor_package = PL_record(ld, A2)
            return FTRUE
        end
        return PL_permission_error(ld, "post_to", "engine", A1) ? FTRUE : FFALSE
    finally
        unlock(mutex)                               # simpleMutexUnlock(th->interactor.mutex)
    end
end

# PORT: pl-thread.c engine_post as pl_engine_post3_va
# (PRED_IMPL("engine_post", 3, engine_post, 0), pl-thread.c:4465-4470 at the pin)
"`engine_post(+Engine, +Term, -Next)`: `engine_post/2` and `engine_next/2` in one (pl-thread.c)."
function pl_engine_post3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return interactor_post_answer(_query_gd(ld), ld, A1, A2, A3) ? FTRUE : FFALSE
end

# PORT: pl-thread.c engine_fetch as pl_engine_fetch1_va
# (PRED_IMPL("engine_fetch", 1, engine_fetch, 0), pl-thread.c:4473-4502 at the pin)
"`engine_fetch(-Term)`: the term `engine_post/2,3` delivered to the running engine (pl-thread.c)."
function pl_engine_fetch1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)
    info = ld.thread_info                           # PL_thread_info_t *info = LD->thread.info
    if info.is_engine
        a = _blob_term!(gd.atoms, gd.atom_symbols, T, info.symbol)
        th = symbol_thread_handle(gd, a)::thread_handle{T}      # symbol_thread_handle(info->symbol)
        if th.interactor_package !== nothing        # if ( th->interactor.package )
            tmp = PL_new_term_ref(ld)
            rc =
                tmp != 0 && PL_recorded(ld, th.interactor_package::record{T}, tmp) &&
                PL_unify(ld, A1, tmp)
            PL_erase(ld, th.interactor_package::record{T})
            th.interactor_package = nothing         # th->interactor.package = 0
            return rc ? FTRUE : FFALSE
        end
    end

    exv = PL_new_term_refs(ld, 2)
    return if (
        exv != 0 && PL_unify_atom(ld, exv, mk_sym(T, :delivery)) &&
        unify_thread_id(ld, exv + 1, info) &&
        PL_existence_error3(
            ld, mk_sym(T, :term), exv, exv + 1, "engine_fetch", 1, "Use engine_post/2,3"
        )
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-thread.c attachConsole
# (pl-thread.c:7026-7040 at the pin)
# DIVERGES: the database and the local data are arguments; `PL_predicate("attach_console", 0, "user")` is `lookupProcedure` in module `user`
# (it makes the procedure when there is none, as `PL_predicate` does).
"Call `user:attach_console/0` without debugging in a foreign frame that is discarded after; its answer (pl-thread.c)."
function attachConsole(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    fid = PL_open_foreign_frame(ld)                 # fid_t fid = PL_open_foreign_frame();
    pred = lookupProcedure(mk_sym(T, :attach_console), 0, MODULE_user(gd))
    rval = PL_call_predicate(gd, ld, nothing, PL_Q_NODEBUG, pred, 0)    # PL_call_predicate(NULL, PL_Q_NODEBUG, pred, 0)
    PL_discard_foreign_frame(ld, fid)               # PL_discard_foreign_frame(fid);
    return rval
end

# ── THR-A25: the PRED_IMPLs and helpers left, and the named refusals (pl-thread.c at swipl-devel 18168e62) ──
# DIVERGES (for the block): (1) a function that needs a kernel piece this line does not have is written as a NAMED REFUSAL: it raises
# `NotPortedError` (culprit `thread`, what = the function and its C line, step = the piece that is missing) and does nothing else. (2) Every
# PRED_IMPL of this block is in `PL_predicates_from_thread` only where that table lists it; its marker names the PREDICATE (`$name`), as the progress tool reads it.

# PORT: pl-thread.c is_pointer_like as _thread_is_pointer_like
# (pl-thread.c:8761-8771 at the pin; a static inline copy of the one in pl-gc.c)
# DIVERGES: the work is `is_pointer_like` of src/pl-gc.jl (a Julia reference has no alignment: only the NULL arm remains); this forwards.
"Is `ptr` a non-NULL, pointer-aligned reference (pl-thread.c; the work is pl-gc.jl's `is_pointer_like`)?"
_thread_is_pointer_like(ptr::Union{Nothing, Definition})::Bool = is_pointer_like(ptr)

# PORT: pl-thread.c mutex_statistics
# (PRED_IMPL("mutex_statistics", 0, mutex_statistics, 0), pl-thread.c:413-447; the O_CONTENTION_STATISTICS form, pl-mutex.h:143)
# DIVERGES: the work is `mutex_statistics(gd, s::IO)`, the predicate writes it to `Scurout`. `SfprintfX("%-56Us %8ld")` is `rpad` of the
# name (in characters) and `lpad` of the count; the `LOCKS:` column compares with the lock's own count (`_PL_mutexes[L_MUTEX]` is
# `gd.mutexes[L_MUTEX + 1]`, whose count includes the lock this call holds).
"Print the table of the counted mutexes that were locked, with their contention counts (pl-thread.c `mutex_statistics/0`)."
function mutex_statistics(gd::PL_global_data, s::IO)::Bool
    print(
        s,
        "Name                                                       locked collisions\n",
        "----------------------------------------------------------------------------\n"
    )
    PL_LOCK(gd, L_MUTEX)
    try
        lmutex = gd.mutexes[L_MUTEX + 1]
        for cm in gd.thread.mutexes                 # for(cm = GD->thread.mutexes; cm; cm = cm->next)
            cm.count == 0 && continue
            print(s, rpad(cm.name, 56), " ", lpad(string(cm.count), 8))
            print(s, " ", lpad(string(cm.collisions), 8))
            lc = (cm === lmutex ? 1 : 0)
            if cm.lock_count > lc
                print(s, " LOCKS: ", Int(cm.lock_count) - lc, "\n")
            else
                print(s, "\n")
            end
        end
    finally
        PL_UNLOCK(gd, L_MUTEX)
    end
    return true
end

# PORT: pl-thread.c mutex_statistics as pl_mutex_statistics0_va
# DIVERGES: see `mutex_statistics`; registered in `PL_predicates_from_thread` since THR-T13.
"`mutex_statistics/0`: print the mutex statistics on the current output (pl-thread.c)."
function pl_mutex_statistics0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    io = IOBuffer()
    mutex_statistics(_query_gd(ld), io)
    Sfputs(take!(io), Scurout(ld)::IOSTREAM)
    return FTRUE
end

# PORT: pl-thread.c free_prolog_thread
# (pl-thread.c:872-877 at the pin)
# DIVERGES: a function of the database `gd`; `data` is the thread's local data, as upstream's `void *`.
"The pthread-key destructor of a Prolog thread: `freePrologThread(ld, false)` (pl-thread.c)."
function free_prolog_thread(
    gd::PL_global_data{T}, data::PL_local_data{T}
)::Nothing where {T}
    freePrologThread!(gd, data, false)              # freePrologThread(ld, false)
    return nothing
end

# PORT: pl-thread.c reinit_threads_after_fork
# (pl-thread.c:910-962 at the pin, `#ifdef O_ATFORK`, "Not yet default")
# DIVERGES: a function of the database `gd`; the calling engine is `GET_LD(gd)`. Nothing registers it, as upstream, where `pthread_atfork` is `(void)0` without `O_ATFORK`.
# `will_exec` is a field of `gd` (upstream's static is set by `PL_cleanup_fork`, which here has no database, so nothing sets it).
# `*GD->thread.threads[1] = *info` moves the record object to slot 1 and leaves the old slot free (`nothing`) instead of copying its
# members and marking the old one `PL_THREAD_UNUSED` (neither puts it in the free list). A record with no local data (a thread that has ended and is not joined) is only
# marked unused. `simpleMutexInit` makes a new lock.
"Restore the thread table in a forked child: new mutexes, the calling thread becomes thread 1, the others are freed (pl-thread.c)."
function reinit_threads_after_fork(gd::PL_global_data{T})::Nothing where {T}
    ld = GET_LD(gd)::PL_local_data{T}               # GET_LD
    if gd.will_exec ||
        (gd.statistics_threads_created - gd.statistics_threads_finished) == 1
        return nothing                              # no point
    end

    info = ld.thread_info                           # info = LD->thread.info

    for m in gd.thread.mutexes                      # for(m = GD->thread.mutexes; m; m = m->next)
        m.mutex = ReentrantLock()                   # simpleMutexInit(&m->mutex): "Dubious"
        @atomic m.owner = nothing                   # (part of the lock here)
        m.count = 0
        m.lock_count = 0
        m.collisions = 0
    end

    ts = gd.thread
    if info.pl_tid != 1
        ts.infos[info.pl_tid] = nothing             # info->status = PL_THREAD_UNUSED
        ts.infos[1] = info                          # *GD->thread.threads[1] = *info
        info.pl_tid = 1
    end
    set_system_thread_id(info)

    i = 2
    while i <= ts.highest_id
        other = ts.infos[i]
        if other !== nothing && other.status != PL_THREAD_UNUSED
            data = other.thread_data
            if data !== nothing
                freePrologThread!(gd, data::PL_local_data{T}, true)
            end
            other.status = PL_THREAD_UNUSED
        end
        i += 1
    end
    ts.highest_id = 1

    gd.statistics_thread_cputime = 0.0
    gd.statistics_threads_created = 1
    gd.statistics_threads_finished = 0

    @assert PL_thread_self() == 1
    return nothing
end

# PORT: pl-thread.c GCmain
# (pl-thread.c:7187-7226 at the pin)
# DIVERGES: the body of the task `GCthread` spawns, a function of the database. (1) No signal mask: it belongs to an OS thread and a task
# has none of its own (row in test/core_lang/test_s13rule1i_wb.jl); the name is given to the OS thread the task starts on (`_on_process_thread`). (2) The engine is made from the record of thread 1 (`PL_thread_attach_engine`'s argument); a record
# that holds no engine yet is a failed attach. (3) `_PL_predicate`'s cached `GD->procedures.dgc0` is a `PL_predicate` each start. (4) The
# query runs in a foreign frame of its own, as `start_thread`'s. (5) The resets are in `finally` blocks: a Julia error in the collector
# leaves no `GC_id` of a dead thread and no start under way. `GC_starting` is reset under `gc_mutex`, where `GCthread` tests it.
"The collector thread's body: attach the engine `gc`, run `system:'\$gc'/0` until it is told to stop, record the completion (pl-thread.c)."
function GCmain(gd::PL_global_data{T})::Nothing where {T}
    ts = gd.thread
    attrs = PL_thread_attr()                            # PL_thread_attr_t attrs = {0};
    attrs.alias = "gc"
    attrs.flags = PL_THREAD_NO_DEBUG | PL_THREAD_NOT_DETACHED
    attrs.thread_class = "system"
    _on_process_thread() || set_os_thread_name_from_charp("gc")
    main = ts.infos[1]
    ldmain = main === nothing ? nothing : main.thread_data

    try
        if ldmain !== nothing &&
            PL_thread_attach_engine(ldmain::PL_local_data{T}, attrs) > 0
            ld = GET_LD(gd)::PL_local_data{T}
            info = ld.thread_info::PL_thread_info{T}
            try
                PL_open_foreign_frame(ld)
                pred = PL_predicate(ld, "\$gc", 0, "system")

                ts.gc_id = PL_thread_self(ld)           # GC_id = PL_thread_self()
                info.cancel = cancelGCThread
                rc = try
                    PL_call_predicate(gd, ld, nothing, PL_Q_PASS_EXCEPTION, pred, 0)
                finally
                    ts.gc_id = 0                        # GC_id = 0
                end

                set_thread_completion(gd, ld, info, rc, ld.exception_term)
            finally
                PL_thread_destroy_engine()
            end
        end
    finally
        lock(ts.gc_mutex)
        ts.gc_starting = false                          # GC_starting = false
        unlock(ts.gc_mutex)
    end
    return nothing
end

# PORT: pl-thread.c close_procps_entry
# (pl-thread.c:7600-7608 at the pin, `#ifndef PTHREAD_CPUCLOCKS`, `LINUX_PROCFS`)
# The /proc cache of the thread CPU times (this function and the next three) is compiled only where `PTHREAD_CPUCLOCKS` is not
# defined (cmake/Config.cmake:434 defines it on Linux): there `ThreadCPUTime` reads the CPU clock of the thread, here too.
"Close a /proc entry of the CPU-time cache that is in use, and clear it (pl-thread.c)."
function close_procps_entry(e::procps_entry)::Nothing
    if e.tid != 0
        _c_close(e.fd)
        e.tid = 0                                   # memset(e, 0, sizeof(*e))
        e.fd = 0
        e.offset = 0
        e.usecoount = 0
    end
    return nothing
end

# PORT: pl-thread.c reclaim_procps_entry
# (pl-thread.c:7609-7632 at the pin)
# DIVERGES: the static array `procps_entries` is a field of the database `gd`.
"Close the least used entry of the /proc cache (the first of the equals), reset all use counts and answer the entry (pl-thread.c)."
function reclaim_procps_entry(gd::PL_global_data)::procps_entry
    entries = gd.procps_entries
    low = entries[1]
    lowc = low.usecoount
    for i in 2:CACHED_PROCPS_ENTRIES
        e = entries[i]
        if e.usecoount < lowc
            lowc = e.usecoount
            low = e
        end
    end
    for e in entries
        e.usecoount = 0
    end
    close_procps_entry(low)
    return low
end

# PORT: pl-thread.c open_procps_entry
# (pl-thread.c:7633-7662 at the pin)
# DIVERGES: `offset` is the 0-based file offset, as upstream's; `NULL` is `nothing`.
"Open `/proc/self/task/<tid>/stat` into the entry `e`, noting where the numbers start; `nothing` when it cannot be read (pl-thread.c)."
function open_procps_entry(e::procps_entry, tid::Int)::Union{Nothing, procps_entry}
    fname = string("/proc/self/task/", tid, "/stat")
    fd = _c_open(fname, Cint(0))                    # O_RDONLY
    if fd >= 0
        buffer = Vector{UInt8}(undef, 1000)
        pos = _procps_read(fd, buffer)
        if pos > 0
            bp = findlast(==(UInt8(')')), view(buffer, 1:pos))  # strrchr(buffer, ')')
            if bp !== nothing
                e.tid = tid
                e.fd = fd
                e.offset = (bp - 1) + 4
                e.usecoount = 1
                return e
            end
        end
    end
    return nothing
end

# ORIGINAL: `read(fd, buffer, sizeof(buffer)-1)` of the two /proc readers.
"Read at most `length(buffer) - 1` bytes of `fd` into `buffer`; the count, negative on an error."
_procps_read(fd::Int, buffer::Vector{UInt8})::Int = Int(
    ccall(
        (:read, LIBC), Cssize_t, (Cint, Ptr{UInt8}, Csize_t), fd, buffer,
        length(buffer) - 1
    )
)

# PORT: pl-thread.c get_procps_entry
# (pl-thread.c:7663-7685 at the pin)
# DIVERGES: the static array `procps_entries` is a field of the database `gd`.
"The /proc entry of thread `tid`: the cached one, else one opened in a free or reclaimed slot; `nothing` when it cannot be read (pl-thread.c)."
function get_procps_entry(
    gd::PL_global_data, tid::Int
)::Union{Nothing, procps_entry}
    entries = gd.procps_entries
    for e in entries
        if e.tid == tid
            e.usecoount += 1
            return e
        end
    end
    for e in entries
        if e.tid == 0
            return open_procps_entry(e, tid)
        end
    end
    e = reclaim_procps_entry(gd)
    return open_procps_entry(e, tid)
end

# PORT: pl-thread.c ThreadCPUTime
# (pl-thread.c:7928-7950 at af9e2e7e, the `PTHREAD_CPUCLOCKS` form, which a Linux build has: cmake/Config.cmake:434)
# SYNC: 11.1.0
# DIVERGES: the form for a given thread's record (upstream: `LD->thread.info`), beside the calling thread's clock above. A Julia task is
# not an OS thread: the clock is that of the OS thread `info.tid` the task started on, which counts every task that thread runs and is
# not zero when the Prolog thread starts. A record with no id (`tid` 0, which would name the calling thread) answers 0.0, as `!info->has_tid`.
"The CPU seconds of the OS thread of the record `info`, by its CPU clock; the system time is 0.0 on Linux; 0.0 when there is no clock (pl-thread.c)."
function ThreadCPUTime(gd::PL_global_data, info::PL_thread_info, which::Int)::Float64
    info.tid == 0 && return 0.0
    @static if Sys.iswindows()
        return thread_cpu_time_nt(info.tid, which)
    elseif Sys.isapple()                                        # the HAVE_MACH_THREAD_ACT_H form (pl-thread.c:7954-7982)
        th_info = _mac_thread_basic_info(info.mach_port)
        return th_info === nothing ? 0.0 : _mach_cpu_seconds(th_info, which)
    elseif Sys.islinux()
        which == CPU_SYSTEM && return 0.0                       # NO_THREAD_SYSTEM_TIME
        t = _clock_gettime(_thread_cpuclockid(info.tid))        # pthread_getcpuclockid(info->tid, &clock_id), clock_gettime(clock_id, &ts)
        return t === nothing ? 0.0 : t
    else
        return _procfs_cpu_time(gd, info, which)
    end
end

# ORIGINAL: `pthread_getcpuclockid` for the thread id `gettid()` answers: a record keeps that id, not a `pthread_t`. It is what glibc computes
# (`MAKE_THREAD_CPUCLOCK(tid, CPUCLOCK_SCHED)` of the Linux ABI).
"The id of the CPU clock of the OS thread `tid` of this process (Linux)."
_thread_cpuclockid(tid::Int)::Cint = ((~tid << 3) | 6) % Cint

# PORT: pl-thread.c ThreadCPUTime as _procfs_cpu_time
# (pl-thread.c:7686-7718 at the pin, the `LINUX_PROCFS` form: a system without CPU clocks of threads)
# DIVERGES: as `ThreadCPUTime` above. The count is in ticks of 1/100 second, as upstream reads it.
"The CPU seconds of the OS thread of the record `info`, user or system by `which`, read from `/proc`; 0.0 when it cannot be read (pl-thread.c)."
function _procfs_cpu_time(gd::PL_global_data, info::PL_thread_info, which::Int)::Float64
    e = get_procps_entry(gd, info.tid)
    e === nothing && return 0.0
    buffer = Vector{UInt8}(undef, 1000)
    nth = which == CPU_SYSTEM ? 11 : 10                         # user time: 10
    ccall((:lseek, LIBC), Clong, (Cint, Clong, Cint), e.fd, e.offset, 0)  # lseek(e->fd, e->offset, SEEK_SET);
    n = max(_procps_read(e.fd, buffer), 0)                      # n = read(e->fd, buffer, sizeof(buffer)-1);
    info.status != PL_THREAD_RUNNING && close_procps_entry(e)   # most likely does not need reuse
    spaces = 0
    ticks = 0
    for i in 1:n
        c = buffer[i]
        if spaces < nth
            c == UInt8(' ') && (spaces += 1)
        elseif UInt8('0') <= c <= UInt8('9')                    # atoll(s)
            ticks = 10 * ticks + Int(c - UInt8('0'))
        else
            break
        end
    end
    return ticks / 100.0
end

# ORIGINAL: a pthread's clock starts at 0 with the thread; the OS thread of a Julia task ran other tasks before (see `ThreadCPUTime` above).
# Under L_THREAD: the threads that start and end share the /proc cache.
"Keep the user clock of the OS thread `info.tid`: what it ran before the Prolog thread of the record `info` started."
function _keep_cputime_base!(gd::PL_global_data, info::PL_thread_info)::Nothing
    PL_LOCK(gd, L_THREAD)
    try
        info.cputime_tid = info.tid
        info.cputime_base = ThreadCPUTime(gd, info, CPU_USER)
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    return nothing
end

# ORIGINAL: `ThreadCPUTime(CPU_USER)` of `freePrologThread`, less the base. 0.0 when the OS thread is not the one of the base: the record
# names another one (`PL_set_engine`), or the task that ends its own thread was moved.
"The user CPU seconds of the OS thread of `info` since its Prolog thread started; 0.0 when it did not stay on that OS thread."
function _cputime_since_start(
    gd::PL_global_data, info::PL_thread_info, after_fork::Bool
)::Float64
    info.tid == info.cputime_tid || return 0.0
    info.task === current_task() && Int(gettid()) != info.tid && return 0.0
    after_fork || PL_LOCK(gd, L_THREAD)
    now = try
        ThreadCPUTime(gd, info, CPU_USER)
    finally
        after_fork || PL_UNLOCK(gd, L_THREAD)
    end
    return max(now - info.cputime_base, 0.0)
end

# PORT: pl-thread.c SyncUserCPU
# (pl-thread.c:7746-7764 at the pin, the `LINUX_CPUCLOCKS` form; 7773-7783 is the other)
# DIVERGES: the pinned Linux build compiles neither (`PTHREAD_CPUCLOCKS`), and a Julia task takes no signal: a function of the database
# `gd` whose `LD` is `GET_LD(gd)`; `sem_post(sem_synctime_ptr)` adds one to the count `gd.sem_synctime`, which nothing waits on.
"The `SIG_SYNCTIME` handler that posts the user CPU time of the calling engine (pl-thread.c)."
function SyncUserCPU(gd::PL_global_data, sig::Int)::Nothing
    ld = GET_LD(gd)
    if ld !== nothing
        ts = _clock_gettime(CLOCK_THREAD_CPUTIME_ID)
        if ts !== nothing
            ld.statistics.user_cputime = ts
        else
            ccall((:perror, LIBC), Cvoid, (Cstring,), "clock_gettime")
        end
    end
    sig != 0 && (gd.sem_synctime += 1)              # sem_post(sem_synctime_ptr)
    return nothing
end

# PORT: pl-thread.c SyncSystemCPU
# (pl-thread.c:7765-7772 at the pin, the `LINUX_CPUCLOCKS` form; 7784-7794 is the other)
# DIVERGES: as `SyncUserCPU`.
"The `SIG_SYNCTIME` handler of the system CPU time, which that form never installs: an assertion (pl-thread.c)."
function SyncSystemCPU(gd::PL_global_data, sig::Int)::Nothing
    @assert false "SyncSystemCPU: no thread system time"
    return nothing
end

# PORT: pl-thread.c thread_wait_signal
# (pl-thread.c:1944-2003 at the pin)
# DIVERGES: the pending signals are the bits of `ld.gc.sig_pending` (as `handleSignals`). The BLOCKING arm
# is the `STDC_CV_ALERT` one: `LD->signal.alert_mtx` and `alert_cv` are ONE `Threads.Condition`, made per wait and published in
# `ld.thread_alert_cond` (`alertThread` notifies it, on Windows too, before it posts a message). The `__WINDOWS__` and `SIG_ALERT` (`sigwait`) arms are not taken (no OS
# signal reaches a Task) and nor is the `Pause(0.001)` fallback. The type is set under L_ALERT, after the condition's lock is held
# (C sets it before `mtx_lock`, unlocked); the lock is held from the `is_signalled` test to the `wait`, so a raise cannot fall between.
"Wait for a signal and answer its number; -1 when the signal queue ran or an exception is pending (pl-thread.c)."
function thread_wait_signal(ld::PL_local_data{T})::Int where {T}
    gd = _query_gd(ld)
    while !is_signalled(ld)                         # while( !is_signalled() )
        cond = Threads.Condition()                  # (alert_mtx + alert_cv)
        lock(cond)                                  # mtx_lock(&LD->signal.alert_mtx);
        try
            PL_LOCK(gd, L_ALERT)
            ld.thread_alert_cond = cond
            ld.thread_alert_type = ALERT_LOCK_CV    # LD->thread.alert.type = ALERT_LOCK_CV;
            PL_UNLOCK(gd, L_ALERT)
            Threads.atomic_fence()                  # (the type is visible before the mask is read)
            if !is_signalled(ld)                    # if (!is_signalled())
                wait(cond)                          # cnd_wait(&LD->signal.alert_cv, &LD->signal.alert_mtx);
            end
        finally
            PL_LOCK(gd, L_ALERT)
            ld.thread_alert_type = 0                # LD->thread.alert.type = 0;
            ld.thread_alert_cond = nothing
            PL_UNLOCK(gd, L_ALERT)
            unlock(cond)                            # mtx_unlock(&LD->signal.alert_mtx);
        end
    end
    while (@atomic :monotonic ld.gc.sig_pending) != 0  # while( LD->signal.pending[i] )
        sig = MINSIGNAL                             # int sig = MINSIGNAL+SIGMASK_WIDTH*i;
        mask = UInt64(1)
        while mask != 0
            if ((@atomic :monotonic ld.gc.sig_pending) & mask) != 0
                @atomic ld.gc.sig_pending &= ~mask  # ATOMIC_AND(&LD->signal.pending[i], ~mask);
                if sig == SIG_THREAD_SIGNAL
                    # (inference barrier, docs/architecture.md "The recursive group")
                    Base.invokelatest(dispatch_signal, ld, sig, true)::Nothing  # dispatch_signal(sig, true);
                    ld.exception_term != 0 && return -1
                else
                    return sig
                end
            end
            mask <<= 1
            sig += 1
        end
    end
    return -1                                       # cannot happen
end

# PORT: pl-thread.c $thread_sigwait as pl_thread_sigwait1_va
# (PRED_IMPL("$thread_sigwait", 1, thread_sigwait, 0), pl-thread.c:2005-2015).
"`'\$thread_sigwait'(-Signal)`: wait for a signal and unify its name (pl-thread.c)."
function pl_thread_sigwait1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    sig = thread_wait_signal(ld)
    sig >= 0 &&
        return PL_unify_atom(ld, A1, mk_sym(T, Symbol(signal_name(sig)))) ? FTRUE : FFALSE
    return FFALSE
end


# PORT: pl-thread.c thread_affinity as pl_thread_affinity3_va
# (PRED_IMPL("thread_affinity", 3, thread_affinity, 0), pl-thread.c:3548-3606; `HAVE_SCHED_SETAFFINITY && PID_IDENTIFIES_THREAD`, Linux)
# DIVERGES: `cpu_set_t` is a 128-byte buffer (1024 CPUs, glibc's `CPU_SETSIZE`) filled by `sched_getaffinity` through `ccall`; `CPU_COUNT`
# and `CPU_ISSET` are bit tests on it; `info->pid` is `info.tid` (the OS thread id, 0 until the thread has run). The failures of the two
# system calls are `PL_error(ERR_SYSCALL, op)` with the C `errno` (`ThError(rc)` is the error number upstream reads). `get_cpuset` answers
# a `BitSet` (see there), written back into the buffer by `CPU_SET`.
"`thread_affinity(+Thread, -Old, +New)`: unify `Old` with the CPUs `Thread` may run on and, when `New` differs, set them (pl-thread.c)."
function pl_thread_affinity3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    A3 = PL__t0 + 2
    gd = _query_gd(ld)
    rc = false
    PL_LOCK(gd, L_THREAD)
    try
        info = get_thread(ld, A1, true)
        if info !== nothing
            rc = true
            buf = zeros(UInt8, 128)                 # cpu_set_t
            r = Int(
                ccall(
                    (:sched_getaffinity, LIBC), Cint, (Cint, Csize_t, Ptr{UInt8}),
                    Cint(info.tid),
                    Csize_t(128), buf
                )
            )
            if r == 0
                count = sum(count_ones, buf)        # CPU_COUNT(&cpuset)
                tail = PL_copy_term_ref(ld, A2)
                head = PL_new_term_ref(ld)
                i = 0
                n = 0
                while n < count
                    if (buf[(i >> 3) + 1] >> (i & 7)) & 0x01 != 0       # CPU_ISSET(i, &cpuset)
                        n += 1
                        if !PL_unify_list_ex(ld, tail, head, tail) ||
                            !PL_unify_integer(ld, head, i)
                            return FFALSE           # goto error; rc == 0 (false)
                        end
                    end
                    i += 1
                end
                PL_unify_nil_ex(ld, tail) || return FFALSE
            else
                PL_error(ld, "", 0, "", ERR_SYSCALL, "sched_getaffinity", Int(Libc.errno()))
                return FFALSE
            end

            if PL_compare(ld, A2, A3) != 0
                set = get_cpuset(ld, A3)
                if set !== nothing
                    fill!(buf, 0x00)
                    for c in set                    # CPU_SET(c, &cpuset), done by get_cpuset upstream
                        buf[(c >> 3) + 1] |= UInt8(1) << (c & 7)
                    end
                    r = Int(
                        ccall(
                            (:sched_setaffinity, LIBC), Cint, (Cint, Csize_t, Ptr{UInt8}),
                            Cint(info.tid), Csize_t(128), buf
                        )
                    )
                    if r != 0
                        PL_error(
                            ld,
                            "",
                            0,
                            "",
                            ERR_SYSCALL,
                            "sched_setaffinity",
                            Int(Libc.errno())
                        )
                        rc = false
                    end
                else
                    rc = false
                end
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)                     # error: PL_UNLOCK(L_THREAD);
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c destroy_thread_message_queue as destroy_thread_message_queue!
# (pl-thread.c:5180-5204 at the pin)
# DIVERGES: the loop waits for the waiters to leave as upstream's does; `yield()` is added to it (a Julia task that spins on a lock it
# gives up at once would keep the waiter it waits for from running on a single thread). The C function returns `fail` from a `void`
# function: the answer is nothing.
"Mark a thread's own message queue destroyed, wake every waiter, wait until none is left and release it (pl-thread.c)."
function destroy_thread_message_queue!(q::message_queue)::Nothing
    q.initialized || return nothing                 # if (!q->initialized ) return;
    done = false
    while !done
        lock(q.mutex)                               # simpleMutexLock(&q->mutex);
        try
            q.destroyed = true
            if q.waiting != 0 || q.wait_for_drain != 0 || q.pins != 0  # pins: SYNC: 10.1.21
                q.waiting != 0 && cv_broadcast(q.cond_var)
                q.wait_for_drain != 0 && cv_broadcast(q.drain_var)
            else
                done = true
            end
        finally
            unlock(q.mutex)                         # simpleMutexUnlock(&q->mutex);
        end
        done || yield()
    end
    destroy_message_queue!(q)
    return nothing
end

# ── THR-T8 (R5, first half): thread creation and start (pl-thread.c at swipl-devel 18168e62) ─────────────────────────────────────
# DIVERGES (for the block; audit D-1271, decision R5 (a)): a Prolog thread is a `Threads.@spawn` task, not a `pthread_t`: the task may move
# between OS threads, so `tid`, the affinity and `ThreadCPUTime` of another thread are not the OS thread's. `affinity` is checked
# (`set_affinity`) and not applied (a Julia task has no CPU set). `c_stack` sizes the task's own stack (`_create_thread_task`). Daemons
# and CI run with `-t >= 4`. A later change to an adopted pthread is behind `start_thread` only. The alias names the OS thread the
# task STARTS on (`set_os_thread_name`, S13RESATOM3): a task that moves leaves the name behind, the pool's thread keeps it after the end
# of the Prolog thread, and a thread without an alias does not take the name of its creator's OS thread as a pthread does; the first thread
# of the process is never renamed (`_on_process_thread`). `blockSignal(SIGINT)` is not called (src/pl-setup.jl, INIT18). The
# thread events, `at_exit` and the creator link are `freePrologThread!`'s and `start_thread`'s (S13THX).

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
# SYNC 11.0.4: 70c967359: a detached thread records its ball as well, for its at_exit goals; `free_thread_info` erases the record.
# DIVERGES: the database and the thread's local data are arguments (`GET_LD`, `GD`); `ex` is 0 for upstream's `ex == 0` (no exception);
# `rc` is a `Bool`. A thread-exit ball is recorded without its `unwind(thread_exit(...))` wrapper, as upstream records it.
"Record how the thread `info` ended: SUCCEEDED, FAILED, EXCEPTION, or EXITED with the `thread_exit/1` term kept as its return value (pl-thread.c)."
function set_thread_completion(
    gd::PL_global_data{T}, ld::PL_local_data{T}, info::PL_thread_info{T}, rc::Bool, ex::Int
)::Nothing where {T}
    PL_LOCK(gd, L_THREAD)
    try
        if rc
            info.status = PL_THREAD_SUCCEEDED
        elseif ex != 0
            inner = PL_new_term_ref(ld)
            if classify_exception(ld, ex) == EXCEPT_THREAD_EXIT &&
                _PL_get_arg(ld, 1, ex, inner) &&            # get rid of unwind()
                _PL_get_arg(ld, 1, inner, inner)            # get rid of thread_exit()
                info.return_value = PL_record(ld, inner)
                info.status = PL_THREAD_EXITED
            else
                info.return_value = PL_record(ld, ex)
                info.status = PL_THREAD_EXCEPTION
            end
        else
            info.status = PL_THREAD_FAILED
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    return nothing
end

# PORT: pl-thread.c $thread_local_clause_count as pl_thread_local_clause_count3_va
# (PRED_IMPL("$thread_local_clause_count", 3, thread_local_clause_count, 0), pl-thread.c:8189-8216)
# DIVERGES: THREAD: the clause count of a thread's copy is read under L_THREAD while that thread may assert into it (the count is a plain word,
# the value read is one of before or after); the clauses are not pinned (the Julia GC keeps the copy while it is read).
"`'\$thread_local_clause_count'(:Head, +Thread, -Count)`: the number of clauses of the thread-local `Head` in `Thread`; fails when the thread never localised it (pl-thread.c)."
function pl_thread_local_clause_count3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)

    proc = get_procedure(gd, ld, A1, GP_RESOLVE)
    proc === nothing && return FFALSE
    def = proc.definition
    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE         # isoff(def, P_THREAD_LOCAL)
    info = get_thread(ld, A2, false)
    info === nothing && return FFALSE

    number_of_clauses = 0
    PL_LOCK(gd, L_THREAD)                               # see sync_local_definitions() (SYNC: 10.1.21)
    try
        if info.status == PL_THREAD_RUNNING
            ldef = getProcDefinitionForThread(def, info.pl_tid)
            ldef === nothing ||
                (number_of_clauses = Int(ldef.impl_clauses.number_of_clauses))
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end

    return PL_unify_integer(ld, A3, number_of_clauses) ? FTRUE : FFALSE
end

# PORT: pl-thread.c $thread_local_predicate_size as pl_thread_local_predicate_size3_va
# (PRED_IMPL("$thread_local_predicate_size", 3, thread_local_predicate_size, 0), pl-thread.c:8229-8260)
# DIVERGES: the size is `sizeof_predicate`'s (src/pl-proc.jl: the kernel's own byte count, not the C structs'); THREAD: as
# `pl_thread_local_clause_count3_va`, the size is that of the moment it is read.
"`'\$thread_local_predicate_size'(:Head, +Thread, -Bytes)`: the memory the thread-local `Head` uses in `Thread`; fails as `\$thread_local_clause_count`/3 (pl-thread.c)."
function pl_thread_local_predicate_size3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)

    proc = get_procedure(gd, ld, A1, GP_RESOLVE)
    proc === nothing && return FFALSE
    def = proc.definition
    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE
    info = get_thread(ld, A2, false)
    info === nothing && return FFALSE

    size = 0
    found = false
    PL_LOCK(gd, L_THREAD)                               # see sync_local_definitions() (SYNC: 10.1.21)
    try
        if info.status == PL_THREAD_RUNNING
            ldef = getProcDefinitionForThread(def, info.pl_tid)
            if ldef !== nothing
                found = true
                lock(gd.thread.local_defs_mutex)            # simpleMutexLock(&local_defs_mutex)
                try
                    size = sizeof_predicate(ldef)
                finally
                    unlock(gd.thread.local_defs_mutex)
                end
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end

    return found && PL_unify_int64(ld, A3, size) ? FTRUE : FFALSE
end

# ── THR-A26: thread_wait/2 and thread_update/2, the wait-area group (pl-thread.c:6224-6725 at swipl-devel 18168e62; the data is src/pl-incl.jl) ──
#
# A thread waits on a MODULE (`module.wait`, a `thread_wait_area` with a lock, a condition and the chain of the waiting threads); what it waits for
# is its list of channels (`ld.thread_waiting_for.channels`: the module, or predicates of it, with the generation seen). A writer that changes a
# predicate or module wakes the waiters through `signal_waiting_threads`; `thread_update/2` does it by hand. The wait is the real one:
# `cv_timedwait` over the area's `Threads.Condition` (the synchronisation fold at the top of this file).

# PORT: pl-thread.c new_wait_area
# (pl-thread.c:6224-6234 at the pin)
# DIVERGES (the synchronisation fold): `simpleMutexInit` and `cv_init` are the `ReentrantLock` and the `Threads.Condition` of the constructor; there is
# no allocation failure to return NULL for.
"A new, empty wait area: its lock and condition, no waiting thread (pl-thread.c `new_wait_area`)."
new_wait_area()::thread_wait_area = thread_wait_area()

# PORT: pl-thread.c free_wait_area
# (pl-thread.c:6237-6242 at the pin)
# DIVERGES: `simpleMutexDelete` has nothing to delete (a `ReentrantLock` is garbage collected); `free(wa)` is the garbage collector's.
"Free the wait area `wa`: its condition is destroyed (pl-thread.c `free_wait_area`)."
function free_wait_area(wa::thread_wait_area)::Nothing
    cv_destroy(wa.cond)
    return nothing
end

# PORT: pl-thread.c free_thread_wait
# (pl-thread.c:6244-6253 at the pin)
# DIVERGES: `discardBuffer` is `empty!`; `free(twf)` is the garbage collector's.
"Drop the thread's `thread_wait/2` data when the thread ends (pl-thread.c `free_thread_wait`)."
function free_thread_wait(ld::PL_local_data)::Nothing
    twf = ld.thread_waiting_for
    if twf !== nothing
        ld.thread_waiting_for = nothing
        empty!(twf.channels)
    end
    return nothing
end

# PORT: pl-thread.c ensure_wait_area_module
# (pl-thread.c:6254-6269 at the pin)
# DIVERGES: `COMPARE_AND_SWAP_PTR(&module->wait, NULL, wa)` is a check and set under `L_MISC`: an `@atomic` field of `module_t` would break the
# deep copy of the database (src/gd_template.jl); the thread that loses the race frees its area, as upstream. `PL_no_memory()` has no branch.
"Make `m`'s wait area when it has none; true (pl-thread.c `ensure_wait_area_module`)."
function ensure_wait_area_module(gd::PL_global_data, m::module_t)::Bool
    if m.wait === nothing
        wa = new_wait_area()
        PL_LOCK(gd, L_MISC)
        won = false
        if m.wait === nothing
            m.wait = wa
            won = true
        end
        PL_UNLOCK(gd, L_MISC)
        won || free_wait_area(wa)
    end
    return true
end

# PORT: pl-thread.c ensure_waiting_for
# (pl-thread.c:6271-6283 at the pin)
# DIVERGES: `initBuffer` is the empty vector of the constructor; `PL_no_memory()` has no branch.
"Make the thread's `thread_wait_for` record when it has none; true (pl-thread.c `ensure_waiting_for`)."
function ensure_waiting_for(ld::PL_local_data{T})::Bool where {T}
    if ld.thread_waiting_for === nothing
        ld.thread_waiting_for = thread_wait_for{T}()
    end
    return true
end

# PORT: pl-thread.c register_waiting
# (pl-thread.c:6285-6313 at the pin)
# DIVERGES: the cell is a `thread_dcell` (the garbage collector frees it; `malloc` cannot fail, so the NULL return is never made); `m.wait` is made.
"Link the thread's cell at the tail of `m`'s waiting chain unless it is there; the cell (pl-thread.c `register_waiting`)."
function register_waiting(
    gd::PL_global_data{T}, m::module_t{T}, ld::PL_local_data{T}
)::thread_dcell where {T}
    twf = ld.thread_waiting_for::thread_wait_for{T}
    c = twf.registered
    if c === nothing
        c = thread_dcell(ld, nothing, nothing)                  # c->ld = ld
        wa = m.wait::thread_wait_area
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
# (pl-thread.c:6315-6335 at the pin)
# DIVERGES: `free(c)` is the garbage collector's.
"Unlink the thread's cell from `m`'s waiting chain, if it is registered (pl-thread.c `unregister_waiting`)."
function unregister_waiting(
    gd::PL_global_data{T}, m::module_t{T}, ld::PL_local_data{T}
)::Nothing where {T}
    twf = ld.thread_waiting_for::thread_wait_for{T}
    c = twf.registered
    if c !== nothing
        twf.registered = nothing
        wa = m.wait::thread_wait_area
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
# (pl-thread.c:6338-6345 at the pin)
# DIVERGES (representation only): `addBuffer` copies the struct; the channel pushed is a copy, so a later change of `wch` is not seen.
"Add a copy of the channel `wch` (not signalled) to the thread's channels; true (pl-thread.c `add_wch`)."
function add_wch(ld::PL_local_data{T}, wch::thread_wait_channel{T})::Bool where {T}
    wch.signalled = false
    twf = ld.thread_waiting_for::thread_wait_for{T}
    push!(
        twf.channels,
        thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, wch.obj)
    )
    return true
end

# PORT: pl-thread.c add_wait_for_module
# (pl-thread.c:6347-6358 at the pin)
"Wait for any change of the module `m`: a TWF_MODULE channel with the module's generation; flags `m` M_WAITED_FOR (pl-thread.c)."
function add_wait_for_module(ld::PL_local_data{T}, m::module_t{T})::Bool where {T}
    wch = thread_wait_channel{T}()
    wch.type = TWF_MODULE
    wch.obj = m
    wch.generation = m.last_modified
    set(m, M_WAITED_FOR)
    return add_wch(ld, wch)
end

# ORIGINAL: the generation of a predicate for `thread_wait/2`: upstream reads `def->last_modified` (pl-thread.c:6387, :6416).
# Since THR-A29 the definition has that field (src/pl-incl.jl), written by `setLastModifiedPredicate!` (src/pl-proc.jl); this function is kept as the one
# place `thread_wait/2` reads it, `gd` is unused.
"The generation `thread_wait/2` compares for the predicate `def`: `def.last_modified`."
_wait_def_last_modified(::PL_global_data{T}, def::definition{T}) where {T} =
    def.last_modified

# PORT: pl-thread.c thread_wait_preds
# (pl-thread.c:6360-6399 at the pin)
# DIVERGES: `PL_permission_error` is `PL_error(ERR_PERMISSION)` with no predicate context;
# `lookupBodyProcedure` makes the procedure and answers a procedure every time, so upstream's second arm of that test cannot be reached. As upstream, a `wait_preds` that is no
# list raises the type error out of `PL_get_list_ex` and the loop ends with the answer true (the exception stays pending).
"Add a channel for each of the predicates `Name/Arity`, `+Name/Arity`, `-Name/Arity` in the list `preds` of module `m` (pl-thread.c `thread_wait_preds`)."
function thread_wait_preds(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, preds::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, preds)
    head = PL_new_term_ref(ld)

    while PL_get_list_ex(ld, tail, head, tail)
        wch = thread_wait_channel{T}()
        wch.flags = TWF_ASSERT | TWF_RETRACT

        if PL_is_functor(ld, head, mk_sym(T, :-), 1)
            wch.flags &= ~TWF_ASSERT
            _PL_get_arg(ld, 1, head, head)
        elseif PL_is_functor(ld, head, mk_sym(T, :+), 1)
            wch.flags &= ~TWF_RETRACT
            _PL_get_arg(ld, 1, head, head)
        end

        name, arity, mi2 = get_functor(gd, ld, head, m.index, 0, GF_NAMEARITY)
        arity < 0 && return false
        if m.index != mi2
            PL_error(
                ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :thread_wait),
                mk_sym(T, :external_procedure), head
            )
            return false
        end
        proc = lookupBodyProcedure(gd, name, arity, m)
        def = proc.definition                                   # getProcDefinition(proc)
        wch.type = TWF_PREDICATE
        wch.obj = def
        wch.generation = _wait_def_last_modified(gd, def)
        if (def.flags & P_THREAD_LOCAL) != 0
            PL_error(
                ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :thread_wait),
                mk_sym(T, :thread_local), head
            )
            return false
        end
        set(def, P_WAITED_FOR)
        add_wch(ld, wch)
    end

    return true
end

# PORT: pl-thread.c unify_modified
# (pl-thread.c:6402-6425 at the pin)
# DIVERGES: `contextModule(environment_frame)` is the module of the environment frame as `gd.modules` holds it.
"Unify `t` with the list of the predicates waited for whose generation has changed; `[]` without a record (pl-thread.c `unify_modified`)."
function unify_modified(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Bool where {T}
    twf = ld.thread_waiting_for
    if twf !== nothing
        head = PL_new_term_ref(ld)
        tail = PL_copy_term_ref(ld, t)
        m = gd.modules[contextModule(gd, ld, ld.environment_frame)]

        for ch in twf.channels
            if ch.type == TWF_PREDICATE
                def = ch.obj::definition{T}
                if ch.generation != _wait_def_last_modified(gd, def)
                    if !PL_unify_list_ex(ld, tail, head, tail) ||
                        !unify_definition(
                        gd, ld, m, head, def, 0, GP_HIDESYSTEM | GP_NAMEARITY
                    )
                        return false
                    end
                end
            end
        end
        return PL_unify_nil(ld, tail)
    end

    return PL_unify_nil(ld, t)
end

# PORT: pl-thread.c wait_filter_satisfied
# (pl-thread.c:6541-6550 at the pin)
"Was the thread signalled since the last test? Clears the flag (pl-thread.c `wait_filter_satisfied`)."
function wait_filter_satisfied(ld::PL_local_data{T})::Bool where {T}
    twf = ld.thread_waiting_for::thread_wait_for{T}
    signalled = twf.signalled
    twf.signalled = false
    return signalled
end

# PORT: pl-thread.c signal_waiting_thread
# (pl-thread.c:6552-6612 at the pin)
# DIVERGES: `gd` is an argument (the module of a predicate channel is `gd.modules[def.module_]`); the DEBUG output is left out; the `default:
# assert(0)` arms are `error`s; the `ld` of a chain cell is held as an `AbstractLocalData` and asserted here.
"Mark the channels of the thread `ld` that the channel `wch` of a change hits as signalled; the number hit (pl-thread.c `signal_waiting_thread`)."
function signal_waiting_thread(
    gd::PL_global_data{T}, ld::PL_local_data{T}, wch::thread_wait_channel{T}
)::Int where {T}
    done = 0
    twf = ld.thread_waiting_for

    if twf !== nothing && !twf.signalled && ld.transaction.generation == 0
        if wch.type == TWF_PREDICATE || wch.type == TWF_MODULE
            def = nothing
            m = nothing
            if wch.type == TWF_PREDICATE
                def = wch.obj::definition{T}
                m = gd.modules[def.module_]
            else
                m = wch.obj::module_t{T}
            end

            for ch in twf.channels
                if ch.type == TWF_DB
                    ch.signalled = true
                    done += 1
                elseif ch.type == TWF_MODULE
                    if ch.obj === m
                        ch.signalled = true
                        done += 1
                    end
                elseif ch.type == TWF_PREDICATE
                    if ch.obj === def && (ch.flags & wch.flags) != 0
                        ch.signalled = true
                        done += 1
                    end
                else
                    error("signal_waiting_thread: unknown channel type")    # default: assert(0)
                end
            end
        else
            error("signal_waiting_thread: unused channel type")             # assert(0); not yet used
        end

        done != 0 && (twf.signalled = true)
    end

    return done
end

# PORT: pl-thread.c updating
# (pl-thread.c:6622-6634 at the pin)
"Is this thread inside `thread_update/2` of the module `m`? (pl-thread.c `updating`)"
function updating(ld::PL_local_data{T}, m::module_t{T})::Bool where {T}
    twf = ld.thread_waiting_for
    if twf !== nothing
        mc = twf.updating
        while mc !== nothing
            mc.module_ === m && return true
            mc = mc.prev
        end
    end
    return false
end

# PORT: pl-thread.c signal_waiting_threads
# (pl-thread.c:6637-6659 at the pin)
# DIVERGES: the lock is released in a `finally` (upstream has no unwind); the broadcast is `_cv_wake`, as a caller that waits on another module
# does not hold the lock of `m`'s area; `m.wait` is made by the callers (`wakeupThreads*` test it first).
"Signal the threads waiting on `m` that `wch` changed, and wake them; the number signalled (pl-thread.c `signal_waiting_threads`)."
function signal_waiting_threads(
    ld::PL_local_data{T}, m::module_t{T}, wch::thread_wait_channel{T}
)::Int where {T}
    gd = _query_gd(ld)
    twf = ld.thread_waiting_for
    lock_ = twf === nothing || twf.locked !== m         # do we already hold it? (SYNC: 10.1.21)

    updating(ld, m) && return 0
    wa = m.wait::thread_wait_area
    done = 0
    lock_ && lock(wa.mutex)
    try
        c = wa.w_head
        while c !== nothing
            done += signal_waiting_thread(gd, c.ld::PL_local_data{T}, wch)
            c = c.next
        end
        done != 0 && _cv_wake(wa.cond, true)        # cv_broadcast(&m->wait->cond)
    finally
        lock_ && unlock(wa.mutex)
    end
    return done
end

# PORT: pl-thread.h wakeupThreadsModule
# (pl-thread.h:489-500 at the pin; a macro there)
# DIVERGES: a function of the thread's local data `ld` (the macro reaches LD through `signal_waiting_threads`). Its caller upstream is
# `thread_update/2` (pl-thread.c:6698) here too; the predicate channel's producer is `wakeupThreads` below (THR-A29).
"Wake the threads waiting on the module `m` when there are any (pl-thread.h `wakeupThreadsModule`)."
function wakeupThreadsModule(
    ld::PL_local_data{T}, m::module_t{T}, wflags::UInt32=UInt32(0)
)::Nothing where {T}
    wa = m.wait
    if wa !== nothing && wa.w_head !== nothing
        wch = thread_wait_channel{T}()
        wch.type = TWF_MODULE
        wch.obj = m
        wch.flags = wflags
        signal_waiting_threads(ld, m, wch)
    end
    return nothing
end

# PORT: pl-thread.h wakeupThreads
# (pl-thread.h:477-487 at the pin; a macro there)
# DIVERGES: as `wakeupThreadsModule`; the module of `def` is `gd.modules[def.module_]`. Called by `setLastModifiedPredicate!` (src/pl-proc.jl, the form
# with `ld`) for a dynamic predicate, as upstream's pl-proc.c:1350 (THR-A29).
"Wake the threads waiting on the predicate `def` or its module when there are any (pl-thread.h `wakeupThreads`)."
function wakeupThreads(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::definition{T}, wflags::UInt32
)::Nothing where {T}
    m = gd.modules[def.module_]
    wa = m.wait
    if wa !== nothing && wa.w_head !== nothing
        wch = thread_wait_channel{T}()
        wch.type = TWF_PREDICATE
        wch.obj = def
        wch.flags = wflags
        signal_waiting_threads(ld, m, wch)
    end
    return nothing
end

# PORT: pl-thread.c thread_wait_options
"The option table of thread_wait/2: `db(Bool)`, `wait_preds(List)`, `modified(Var)`, `retry_every(Secs)`, `module(Atom)` (pl-thread.c)."
const thread_wait_options = (
    PL_option_t(:db, OPT_BOOL),
    PL_option_t(:wait_preds, OPT_TERM),
    PL_option_t(:modified, OPT_TERM),
    PL_option_t(:retry_every, OPT_DOUBLE),
    PL_option_t(:module, OPT_ATOM)
)

# PORT: pl-thread.c thread_wait as pl_thread_wait2_va
# (PRED_IMPL("thread_wait", 2, thread_wait, 0), pl-thread.c:6445-6540; registered as `META`, i.e. transparent)
# DIVERGES: the DEBUG output is left out; `Mark`/`Undo` of `fli_context->mark` are a local mark (as src/pl-tabling.jl); the options are the vector
# `PL_scan_options` returns (`db`: `nothing` for upstream's -1, `true` for `db == true`); `process_deadline_options` is asked for no retry
# (upstream's NULL `rs`); the lock is the area's `ReentrantLock`, taken and released in a `try`/`finally`, and so is the unregistering with the
# emptying of the channels (upstream's `goto out`: it also runs when the Julia code throws); `goto out_for_loop` is a `break`. A `wait_preds`
# that is no list leaves the pending type error and goes on, as upstream. The producer's wakeup is `wakeupThreads`, called by
# `setLastModifiedPredicate!` (THR-A29): an assert or retract on a dynamic predicate waked for wakes the waiter, as does `thread_update/2`.
"`thread_wait(:Goal, +Options)`: wait until `Goal` is true, re-trying it when the database (or a predicate waited for) changes (pl-thread.c)."
function pl_thread_wait2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    rc = false
    options = PL_new_term_ref(ld)

    ok, mi = PL_strip_module(gd, ld, A2, 0, options)
    ok || return FFALSE
    module_ = gd.modules[mi]
    ok, dlop, _ = process_deadline_options(ld, options, false)
    ok || return FFALSE
    vals = PL_scan_options(ld, options, 0, "thread_wait_options", thread_wait_options)
    vals === nothing && return FFALSE
    db = vals[1] === true                                       # db == true
    wait_preds::Int = vals[2] === nothing ? 0 : vals[2]::Int
    modified::Int = vals[3] === nothing ? 0 : vals[3]::Int
    retry_every::Float64 = vals[4] === nothing ? 1.0 : vals[4]::Float64
    mname = vals[5]

    if mname !== nothing
        module_ = lookupModule(gd, mname::T)
    end

    mk = nothing
    if modified != 0
        if !PL_is_variable(ld, modified)
            PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, modified)
            return FFALSE
        end
        mk = Mark(ld)                                           # Mark(fli_context->mark)
    end

    if ld.transaction.generation != 0
        PL_error(
            ld, "thread_wait", 2, "in transaction", ERR_PERMISSION, mk_sym(T, :thread),
            mk_sym(T, :wait), A1
        )
        return FFALSE
    end

    (ensure_waiting_for(ld) && ensure_wait_area_module(gd, module_)) || return FFALSE
    twf = ld.thread_waiting_for::thread_wait_for{T}
    wa = module_.wait::thread_wait_area

    if twf.registered !== nothing
        PL_error(
            ld, "thread_wait", 2, "recursive call", ERR_PERMISSION, mk_sym(T, :thread),
            mk_sym(T, :wait), A1
        )
        return FFALSE
    end

    try
        proceed = wait_preds == 0 || thread_wait_preds(gd, ld, module_, wait_preds)
        if proceed
            if db || isempty(twf.channels)
                add_wait_for_module(ld, module_)
            end

            retry = timespec_set_dbl(retry_every)

            twf.signalled = false
            ign_filter = true
            olocked = twf.locked                                # SYNC: 10.1.21
            lock(wa.mutex)
            twf.locked = module_
            try
                while true
                    if ign_filter || wait_filter_satisfied(ld)
                        rc =
                            (modified == 0 || unify_modified(gd, ld, modified)) &&
                            callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION)
                        (rc || PL_exception(ld, 0) != 0) && break
                    end

                    if modified != 0
                        Undo!(ld, mk::mark)                     # Undo(fli_context->mark)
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
                    elseif wrc != CV_READY
                        error("thread_wait: unknown cv_timedwait code")     # default: assert(0)
                    end
                end
            finally
                unregister_waiting(gd, module_, ld)             # signal_waiting_threads() walks
                twf.locked = olocked                            # the list holding the mutex
                unlock(wa.mutex)
            end
        end
    finally
        unregister_waiting(gd, module_, ld)
        empty!(twf.channels)                                    # emptyBuffer(.., 1024)
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_update_options
"The option table of thread_update/2: `notify(Atom)` and `module(Atom)` (pl-thread.c)."
const thread_update_options = (
    PL_option_t(:notify, OPT_ATOM), PL_option_t(:module, OPT_ATOM)
)

# PORT: pl-thread.c thread_update as pl_thread_update2_va
# (PRED_IMPL("thread_update", 2, thread_update, PL_FA_TRANSPARENT), pl-thread.c:6667-6725)
# DIVERGES: the DEBUG output is left out; the updating cell is popped in a `finally` (upstream has no unwind, a Julia exception must not leave
# the cell in the chain), and so is the lock. the wakeup is `_cv_wake`, as in
# `signal_waiting_threads`.
"`thread_update(:Goal, +Options)`: run `Goal`, then wake the threads waiting on the module (`notify(broadcast|signal)`, `module(M)`) (pl-thread.c)."
function pl_thread_update2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    options = PL_new_term_ref(ld)

    ok, mi = PL_strip_module(gd, ld, A2, 0, options)
    ok || return FFALSE
    module_ = gd.modules[mi]
    vals = PL_scan_options(ld, options, 0, "thread_update_options", thread_update_options)
    vals === nothing && return FFALSE
    broadcast = mk_sym(T, :broadcast)
    notify::T = vals[1] === nothing ? broadcast : vals[1]::T
    is_broadcast = sym_key(notify) == sym_key(broadcast)
    if !is_broadcast && sym_key(notify) != sym_key(mk_sym(T, :signal))
        ex = PL_new_term_ref(ld)
        PL_put_atom(ld, ex, notify)
        PL_domain_error(ld, "notify_option", ex)
        return FFALSE
    end
    if vals[2] !== nothing
        module_ = lookupModule(gd, vals[2]::T)
    end

    (ensure_waiting_for(ld) && ensure_wait_area_module(gd, module_)) || return FFALSE
    twf = ld.thread_waiting_for::thread_wait_for{T}
    wa = module_.wait::thread_wait_area

    wakeupThreadsModule(ld, module_, UInt32(0))

    rc = false
    olocked = twf.locked                                # SYNC: 10.1.21
    lock_ = olocked !== module_
    if lock_
        lock(wa.mutex)
        twf.locked = module_
    end
    try
        mc = module_cell{T}(module_, twf.updating)
        twf.updating = mc
        try
            rc = callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION)
        finally
            twf.updating = mc.prev
        end

        if rc
            _cv_wake(wa.cond, is_broadcast)         # cv_broadcast(&module->wait->cond), cv_signal(&module->wait->cond)
        end
    finally
        if lock_
            twf.locked = olocked
            unlock(wa.mutex)
        end
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c freePrologThread
# (pl-thread.c:723-868 at the pin)
# DIVERGES: a function of the database `gd` and the thread's local data `ld`; `threads_ready` is the main thread's record being in
# the table. An acknowledged cancel only frees the record: there is no `pthread_detach` and no `sem_post` (`exitPrologThreads!` polls).
# The stacks exist from `alloc_thread` on: `ld->stacks.argument.base`,
# set by the thread's start, is a magic that is not 0. The CPU time kept in the record is its OS thread's
# since the thread started (`_cputime_since_start`): tasks that share an OS thread at the same time are each charged the whole of it, so
# `statistics.thread_cputime` counts that time twice, and a thread whose task moved to another OS thread is charged 0.0. `creator_seq_id`
# is not kept: a reused slot gets a new record, so the creator's record names no other thread. The hooks' warning
# goes to `Serror(ld)`. The main thread has no task, so its mutexes are not released here: the database ends with it. `ld.thread_info` has a record type. The slot of the calling task is restored last.
"End the thread whose local data is `ld`: status EXITED when still RUNNING, its own queue destroyed, the record freed when detached (pl-thread.c)."
function freePrologThread!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, after_fork::Bool=false
)::Nothing where {T}
    old_ld = GLOBAL_LD()                                # GET_LD; old_ld = LD: whatever database it is of
    gd.thread.infos[1] === nothing && return nothing    # if ( !threads_ready ) return; /* Post-mortem */
    TLD_set_LD(ld)
    info = ld.thread_info

    acknowledge = false
    if !after_fork
        PL_LOCK(gd, L_THREAD)
        if info.status == PL_THREAD_RUNNING
            info.status = PL_THREAD_EXITED              # foreign pthread_exit()
        end
        acknowledge = ld.thread_exit_requested == EXIT_REQ_PROCESS
        PL_UNLOCK(gd, L_THREAD)

        if (@atomic ld.magic) != 0                      # if ( ld->stacks.argument.base ): are stacks initialized?
            startCritical(ld)
            info.in_exit_hooks = true
            rc1 = GET_LD(gd) === ld ? callEventHook(gd, ld, PLEV_THIS_THREAD_EXIT) : true
            rc2 = callEventHook(gd, ld, PLEV_THREAD_EXIT, info)
            if (!rc1 || !rc2) && ld.exception_term != 0
                _init_Serror!(ld, "Event hook \"thread_finished\" left an exception\n")
                s = Serror(ld)
                if s !== nothing
                    PL_write_term(
                        gd, ld, s, ld.exception_term, 1200, PL_WRT_QUOTED | PL_WRT_NEWLINE
                    )
                    Sflush(s)
                end
                PL_clear_exception(ld)
            end
            info.in_exit_hooks = false
            endCritical(ld)                             # TBD: exception?
        end
        # SYNC: 10.1.21: release mutexes we hold
        if !info.is_engine && info.has_tid && info.task === current_task()  # pthread_equal(info->tid, pthread_self())
            unlock_mutexes_of_thread(ld)
        end
    else
        info.detached = true                            # cleanup
    end

    # SYNC: 10.1.21: wait for thread_create/3 using inherit_from(Me)
    delay = 0.0001
    while (@atomic info.inheriting) > 0
        Pause(nothing, delay)
        delay < 0.01 && (delay *= 2)
    end

    if ld.profile.active != PROF_INACTIVE               # #ifdef O_PROFILE (pl-thread.c:783-790)
        if after_fork                                   # timer is stopped by the fork
            activateProfiler(ld, PROF_INACTIVE)
        else
            stopProfiler(ld)
        end
    end
    freeProfileData(ld)                                 # WITH_LD(ld) freeProfileData() (SYNC 11.0.4: 79a3eb92a)

    cleanupLocalDefinitions(gd, ld)                     # cleanupLocalDefinitions(ld) (THR-T14)
    releaseReservedAtoms(ld)                            # releaseReservedAtoms(ld)
    releaseLocalAtoms(ld)                               # releaseLocalAtoms(ld) (SYNC: 10.1.21)
    @atomic ld.magic = UInt64(0)                        # ld->magic = 0
    if !isempty(ld.slots)                               # if ( ld->stacks.global.base ): otherwise not initialised
        lock(ld.scan_lock)                              # simpleMutexLock(&ld->thread.scan_lock)
        try
            freeStacks!(ld)                             # WITH_LD(ld) freeStacks()
        finally
            unlock(ld.scan_lock)                        # simpleMutexUnlock(&ld->thread.scan_lock)
        end
    end
    freePrologLocalData!(ld)                            # freePrologLocalData(ld)
    freeThreadSignals(ld)                               # freeThreadSignals(ld)
    info.statistics.cputime =
        info.is_engine ? 0.0 : _cputime_since_start(gd, info, after_fork)
    info.statistics.inferences = UInt64(ld.statistics.inferences)

    creator = ld.thread_creator                         # ld->thread.creator && (ldcreator = acquire_ldata(ld->thread.creator))
    if creator !== nothing && _acquire_ldata(ld, creator) !== nothing
        info.joined_by_creator = true
    end

    detached = false
    after_fork || PL_LOCK(gd, L_THREAD)
    try                                                 # an error gives the lock back (DIVERGES, forced: the C's assert ends the process)
        if !after_fork
            gd.statistics_threads_finished += 1             # GD->statistics.threads_finished++
            @assert gd.statistics_threads_created - gd.statistics_threads_finished >= 1
            gd.statistics_thread_cputime += info.statistics.cputime     # GD->statistics.thread_cputime += time
        end
        q = ld.thread_messages
        q === nothing || destroy_thread_message_queue!(q::message_queue{T})
        info.thread_data = nothing                      # avoid a loop
        info.has_tid = false                            # needed?
        detached = info.detached                        # see thread_detach/1 (SYNC: 10.1.21)
    finally
        after_fork || PL_UNLOCK(gd, L_THREAD)
    end

    (detached || acknowledge) && free_thread_info(gd, info)    # if ( info->detached || acknowledge )

    TLD_set_LD(old_ld)
    return nothing
end

# PORT: pl-thread.c start_thread
# (pl-thread.c:2176-2260 at the pin)
# DIVERGES: the body of the task `pl_thread_create3_va` spawns, a function of the database `gd` and the record `info` (upstream: the start
# routine of the pthread, `pthread_cleanup_push(free_prolog_thread, ...)` is the `finally`). `$thread_init/0` is called when the system module
# has a visible procedure of that name (upstream calls it always: its boot text defines it; the kernel's boot text may not be loaded, and
# `callProlog` resolves by name, so no `GD->procedures` slot is needed). The query runs with a foreign frame of its own. The member names of the message are the atoms
# upstream's `PL_FUNCTOR_CHARS` makes.
"The start routine of a thread: attach, run `\$thread_init/0` and the goal, record the completion, free the thread (pl-thread.c)."
function start_thread(gd::PL_global_data{T}, info::PL_thread_info{T})::Bool where {T}
    @assert info.goal !== nothing                       # assert(info->goal)
    set_system_thread_id(info)                          # early to get exit code ok
    _keep_cputime_base!(gd, info)
    _distinct_os_id!(gd, info)
    initialise_thread(info) || return false
    ld = info.thread_data::PL_local_data{T}
    try
        CStackSize(ld)                                  # cache this thread's C stack figures (pl-thread.c:2195)
        PL_LOCK(gd, L_THREAD)
        info.status = PL_THREAD_RUNNING
        PL_UNLOCK(gd, L_THREAD)

        alias = info_alias(gd, info)
        if alias !== nothing && !_on_process_thread()
            set_os_thread_name(alias::T)
        end
        update_debug_mode_from_class(ld, nothing)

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

        rval && (rval = callEventHook(gd, ld, PLEV_THREAD_START, info))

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
            report = true
            if ex[] != 0 && ld.thread_exit_requested != 0   # LD->thread.exit_requested
                report = classify_exception(ld, ex[]) < EXCEPT_ABORT
            end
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
            if report && !printMessage(ld, :warning, msg)
                PL_clear_exception(ld)              # The thread is dead anyway
            end
            PL_close_foreign_frame(ld, fid2)
        end

        set_thread_completion(gd, ld, info, rval, ex[])
    finally
        freePrologThread!(gd, ld)                       # pthread_cleanup_pop(1)
    end
    return true
end

# PORT: pl-thread.c end_inherit
# SYNC: 10.1.21
# DIVERGES: `release_ldata` has nothing to release (see `_acquire_ldata`).
"Release the target of thread_create/3's `inherit_from` option (pl-thread.c). See `freePrologThread!`, which waits for `inheriting` to drop to 0."
function end_inherit(ld::PL_local_data{T}, ldold::PL_local_data{T})::Nothing where {T}
    if ldold !== ld
        @atomic ldold.thread_info.inheriting -= 1       # ATOMIC_DEC(&ldold->thread.info->inheriting)
    end
    return nothing
end

# ORIGINAL: `pthread_attr_setstacksize(&pattr, c_stack)` and `pthread_create(&info->tid, &pattr, start_thread, info)` (pl-thread.c:2620-2639).
# Without the option (`c_stack` is `(size_t)-1`) the task is `Threads.@spawn`'s, whose stack is the runtime's 8 MiB (`JL_STACK_SIZE`); glibc
# gives a thread the soft `RLIMIT_STACK`, 8 MiB by default. With it the task gets a stack of `c_stack` bytes plus `C_STACK_RESERVE`, which
# `stack_avail` does not count, and the record `CStackSize` reads (`info->c_stack->size = c_stack`). The three lines after `Task` are
# `Threads.@spawn`'s own (base/threadingconstructs.jl:529-546). The runtime takes the next size of its pools (src/gc-stacks.c:93-111), so the
# stack may be larger than asked. `nothing`: the system has no room for the stack.
"Make the task that runs `start_thread`, with a stack for `c_stack` bytes (`typemax(UInt)`: the default size), and schedule it."
function _create_thread_task(
    gd::PL_global_data{T}, info::PL_thread_info{T}, c_stack::UInt
)::Union{Nothing, Task} where {T}
    c_stack == typemax(UInt) && return Threads.@spawn start_thread(gd, info)
    c_stack > UInt(typemax(Int)) - C_STACK_RESERVE && return nothing
    run_thread =
        () -> (thread_c_stack_info(c_stack_info(false, 0, c_stack)); start_thread(gd, info))
    task = try
        Task(run_thread, Int(c_stack + C_STACK_RESERVE))
    catch e
        e isa OutOfMemoryError || rethrow()
        return nothing
    end
    task.sticky = false
    Threads._spawn_set_thrpool(task, :default)
    return schedule(task)
end

# PORT: pl-thread.c pl_thread_create as pl_thread_create3_va
# (pl-thread.c:2396-2570 at the pin; the table line is `FRG("thread_create", 3, pl_thread_create, META|ISO)`, pl-ext.c:183, with the meta spec `0?+`, pl-ext.c:409)
# DIVERGES: R5 (a) (see the header of the block): the thread is a task (`_create_thread_task`), and `pthread_create` fails only for want
# of memory for its stack (upstream: `EAGAIN` as the answer, `ENOMEM` in `errno`). The values of `PL_scan_options` are a vector (`nothing`: the option is not given; upstream's defaults
# are applied here: `debug` 2, `detached` false, `class` `user`). `at_exit` is registered on the new thread's `this_thread_exit` list. The
# main thread's local data is not in the record (`PL_thread_info`): `inherit_from(main)` from the main thread inherits from the calling local
# data, and from another thread it does too (upstream: the main thread's `PL_local_data`). `stack_limit(Size)` is kept in the record, in
# bytes; with none the record gets the limit of the engine inherited from. The context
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

    _set_main_engine!(gd, ld)                           # threads[1]->thread_data, set upstream at initPrologThreads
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
    c_stack = vals[5] === nothing ? typemax(UInt) : (vals[5]::Int) % UInt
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
        # SYNC: 10.1.21. DIVERGES: the record of the main thread may hold no local data yet: the caller's is used
        found::Union{Nothing, PL_local_data{T}} = nothing
        PL_LOCK(gd, L_THREAD)                           # the thread must be alive
        try
            oinfo = get_thread(ld, inherit_from::Int, true)
            if oinfo !== nothing
                od = oinfo.thread_data
                if oinfo.status == PL_THREAD_CREATED && od !== nothing
                    found = od::PL_local_data{T}            # not yet started: magic is not set
                elseif oinfo.status == PL_THREAD_RUNNING
                    found = od === nothing ? ld : _acquire_ldata(ld, oinfo)
                end
                if found !== nothing
                    ldold = found                           # released by end_inherit()
                    found === ld || (@atomic oinfo.inheriting += 1)     # see freePrologThread!()
                else
                    PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), inherit_from::Int)  # PL_existence_error("thread", inherit_from)
                end
            end
        finally
            PL_UNLOCK(gd, L_THREAD)
        end
        if found === nothing
            free_thread_info(gd, info)
            return FFALSE
        end
    else
        attr.flags |= PL_THREAD_CUR_STREAMS
    end
    info.debug = debug === nothing ? ldold.thread_info.debug : debug::Bool

    if !PL_is_variable(ld, A2)
        idname = PL_get_atom(ld, A2)
        if !(
            idname !== nothing && alias !== nothing && sym_key(idname) == sym_key(alias::T)
        )
            end_inherit(ld, ldold)
            free_thread_info(gd, info)
            return if PL_error(ld, "thread_create", 3, "", ERR_UNINSTANTIATION, 2, A2)
                FTRUE
            else
                FFALSE
            end
        end
    end

    if stack != 0
        info.stack_limit = stack < 0 ? typemax(Int) : stack     # (a size_t past 2^63-1)
    else
        info.stack_limit = _stack_limit_bytes(ldold)    # info->stack_limit = ldold->stacks.limit
    end
    ldnew.stacks_limit = min(info.stack_limit ÷ 8, typemax(Int) >> 8)   # as `initialise_thread`, which runs in the thread

    th = create_thread_handle(gd, info)::thread_handle{T}   # th = create_thread_handle(info)
    if alias !== nothing
        if !aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias::T)
            end_inherit(ld, ldold)
            free_thread_info(gd, info)
            return FFALSE
        end
    end
    if !unify_thread_id(ld, A2, info)
        end_inherit(ld, ldold)
        free_thread_info(gd, info)
        if PL_exception(ld, 0) == 0
            return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, A2) ? FTRUE : FFALSE   # PL_uninstantiation_error(id)
        end
        return FFALSE
    end
    PL_unregister_atom(gd.atoms, blob_handle(th.symbol::T), ld)     # see create_thread_handle() (SYNC: 10.1.21)

    info.goal = PL_record(ld, A1)
    # the pin keeps the module until the new thread runs the goal in it (SYNC: 11.1.0 77c3148da)
    info.module_ = PL_context(ld).index                 # PL_context()
    copy_local_data!(ldnew, ldold, attr, ld)
    ldnew.thread_creator = ldold.thread_info            # creator (creator_seq_id: see `freePrologThread!`)
    end_inherit(ld, ldold)
    ldnew.child_cputime = 0.0                           # ldnew->thread.child_cputime = 0.0 (pl-thread.c:2327)
    ldnew.child_inferences = 0                          # ldnew->thread.child_inferences = 0 (pl-thread.c:2327)
    if at_exit !== nothing                              # register_event_hook(&ldnew->event.hook.onthreadexit, ...)
        loc = event_location{T}(PLEV_THIS_THREAD_EXIT, nothing)
        add_event_hook(
            gd, ld, get_event_list!(gd, ldnew, loc), nothing, false, at_exit::Int, 0
        )
    end
    info.class = class === nothing ? mk_sym(T, :user) : class::T
    _register_class!(gd, info.class::T)                 # PL_register_atom(info->class)

    affinity = vals[8]
    if affinity !== nothing && set_affinity(ld, affinity::Int) != 0     # rc = set_affinity(affinity, &pattr)
        free_thread_info(gd, info)
        return FFALSE                                   # the error of `get_cpuset` is pending
    end
    if c_stack != typemax(UInt)
        c_stack = _cstack_round_pages(max(c_stack, UInt(NEW_C_STACK_MIN)))
    end

    PL_LOCK(gd, L_THREAD)
    task = try
        info.status = PL_THREAD_CREATED
        # (`errormonitor`: a Julia exception no frame of the engine catches ends the task alone, and who waits for the thread's answer waits for ever;
        # upstream a fault of a thread ends the process. It is at least written to the standard error of the process.)
        t = _create_thread_task(gd, info, c_stack)      # rc = pthread_create(&info->tid, &pattr, start_thread, info)
        t === nothing || (info.task = errormonitor(t))
        t
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    if task === nothing
        free_thread_info(gd, info)
        return if PL_error(
            ld, "", 0, Libc.strerror(EAGAIN), ERR_SYSCALL, "pthread_create", ENOMEM
        )
            FTRUE
        else
            FFALSE
        end
    end
    info.open_count = 1

    return FTRUE
end

# ── THR-T9 (R5, second half): join, detach, exit and the end of the threads (pl-thread.c at swipl-devel 18168e62) ──────────────────
# DIVERGES (for the block; audit D-1271, decision R5 (a)): the thread is a Julia task (`info.task`), so a join waits for the task to end
# (`pthread_join_interruptible`) and a detach marks the record: a task has no `pthread_detach`. `creator_seq_id` is not kept
# (see `freePrologThread!`). `unify_thread_status` is THR-A3's. `thread_exit/1` is `pl_thread_exit1_va` (above): THR-T8's `start_thread` opens the goal with
# `PL_Q_EXCEPT_THREAD_EXIT`, so the ball reaches `set_thread_completion` and the join answers `exited(Term)`.

# PORT: pl-thread.c pthread_join_interruptible
# (pl-thread.c:2888-2910 at the pin)
# DIVERGES: the thread is a `Task`: the wait is `timedwait` on `istaskdone` in slices of 250 ms (upstream: `pthread_timedjoin_np` in
# slices), the signals handled between slices. Returns 0 (joined) or `EINTR` where a signal handler failed or raised. A task that ended with
# a Julia error counts as joined: the status is the one `freePrologThread!` left.
"Wait for the task `task` of a thread to end, handling the signals every 250 ms; 0 when it ended, `EINTR` when a signal handler failed (pl-thread.c)."
function pthread_join_interruptible(ld::PL_local_data{T}, task::Task)::Int where {T}
    while true
        rc = timedwait(() -> istaskdone(task), 0.25; pollint=0.01)
        if rc === :timed_out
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
# process). The `ESRCH` and system-call branches of `pthread_join` cannot occur.
"`thread_join(+Id, -Status)`: wait for the thread `Id` to end, unify its status and free it; thread_join/1's C part (pl-thread.c)."
function pl_thread_join2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)

    info = nothing
    refused = false
    PL_LOCK(gd, L_THREAD)
    try                                                 # an error gives the lock back (DIVERGES, forced: the C cannot raise here)
        info = get_thread(ld, A1, true)
        info === nothing && return FFALSE
        refused =
            info === ld.thread_info || info.detached || info.joining_by != 0 ||
            info.task === nothing
        refused || (info.joining_by = PL_thread_self(ld))   # COMPARE_AND_SWAP_INT(&info->joining_by, 0, PL_thread_self())
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    info = info::PL_thread_info{T}

    if refused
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

    rc = pthread_join_interruptible(ld, info.task::Task)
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
        # keep joining_by: see discard_thread() (SYNC: 10.1.21)
        if info.joined_by_creator                       # that was (thus) me
            ld.child_cputime += info.statistics.cputime
            ld.child_inferences += Int64(info.statistics.inferences)
        end
        free_thread_info(gd, info)
    else
        info.joining_by = 0                             # Cannot happen anymore (I think)
        rval = PL_error(
            ld, "", 0, "already joined", ERR_EXISTENCE, mk_sym(T, :thread), A1
        )
    end
    return rval ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_detach as pl_thread_detach1_va
# (PRED_IMPL("thread_detach", 1, thread_detach, PL_FA_ISO), pl-thread.c:2989-3025 at the pin)
# DIVERGES: a task needs no `pthread_detach`: it never fails, so upstream's `ESRCH` branch (`release`, the record of a thread whose pthread is
# gone) is not taken. The detached record is freed by `freePrologThread!` when the thread ends, as upstream's.
"`thread_detach(+Id)`: the record of the thread is freed when it ends; it can no longer be joined (pl-thread.c)."
function pl_thread_detach1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    gd = _query_gd(ld)

    release = false
    joining = false
    info = nothing
    PL_LOCK(gd, L_THREAD)
    try
        info = get_thread(ld, A1, true)
        joining = info !== nothing && !info.detached && info.joining_by != 0
        if info !== nothing && !info.detached && !joining
            # SYNC: 10.1.21. DIVERGES: the status is tested too, the record of the main thread may have no local data yet (`_set_main_engine!`)
            if info.thread_data === nothing && !is_alive(info.status)
                release = true                          # exited without being detached, see freePrologThread!()
            else
                lock(gd.thread.handle_mutex)            # see create_thread_handle()
                try
                    info.detached = true                # pthread_detach(info->tid) succeeded
                    if info.symbol != 0                 # atom-GC may be destroying it: release_thread_handle() clears it
                        registerAtomIfLive(gd.atoms, info.symbol, ld)
                    end
                finally
                    unlock(gd.thread.handle_mutex)
                end
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    info === nothing && return FFALSE
    if joining
        return if PL_error(
            ld, "", 0, "Thread is being joined", ERR_PERMISSION, mk_sym(T, :detach),
            mk_sym(T, :thread), A1
        )
            FTRUE
        else
            FFALSE
        end
    end
    release && free_thread_info(gd, info)
    return FTRUE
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
# (pl-thread.c:1161-1380 at the pin)
# DIVERGES: a function of the database and the calling thread's local data. `info->cancel` is called as
# `cancel(gd, id)`. The acknowledgements are awaited by polling the statuses every 0.05 seconds, the branch upstream takes when its
# dispatch semaphore cannot be made: a task posts no `sem_canceled`. `threads_ready` has no member: the main thread's record marks
# the table as made (`initPrologThreads!`). The join of a thread waits for its task, whose
# Julia error is not rethrown; `pthread_join` cannot fail. A thread busy on the caller's Julia thread answers only when it yields.
"Ask the running threads to end with `unwind(halt(Status))`, wait `halt_grace_time` for them, join the finished ones; false when one is left running (pl-thread.c)."
function exitPrologThreads!(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    rc = true
    ts = gd.thread
    me = PL_thread_self(ld)
    canceled = 0

    for i in 1:highest_thread_id(ts)
        info = ts.infos[i]
        if info !== nothing && info.thread_data !== nothing && i != me
            st = info.status
            # SYNC: 10.1.21
            if st == PL_THREAD_SUCCEEDED || st == PL_THREAD_FAILED ||
                st == PL_THREAD_EXITED ||
                st == PL_THREAD_EXCEPTION
                PL_LOCK(gd, L_THREAD)
                swapped =
                    !info.is_engine && info.has_tid && !info.detached &&
                    info.joining_by == 0
                swapped && (info.joining_by = me)       # COMPARE_AND_SWAP_INT(&info->joining_by, 0, me)
                PL_UNLOCK(gd, L_THREAD)
                if swapped && info.task !== nothing
                    try
                        wait(info.task::Task)            # pthread_join(info->tid, &r)
                    catch
                    end
                end
            elseif st == PL_THREAD_RUNNING && !info.is_engine
                tld = _acquire_ldata(ld, info)          # the thread may exit (SYNC: 10.1.21)
                tld === nothing && continue
                tld.thread_exit_requested = EXIT_REQ_PROCESS
                cancel = info.cancel
                if cancel !== nothing
                    how = Base.invokelatest(cancel, gd, i)::Int     # switch( (*info->cancel)(i) )
                    if how == PL_THREAD_CANCEL_MUST_JOIN
                        canceled += 1
                        continue
                    elseif how == PL_THREAD_CANCEL_JOINED
                        continue
                    end                                 # PL_THREAD_CANCEL_FAILED: try the signal
                end
                PL_thread_raise(ld, i, SIG_PLHALT) && (canceled += 1)
            end
        end
    end

    if canceled > 0                                     # see (*) above
        grace_time = halt_grace_time(gd, ld)
        waited = 0.0
        while true
            running = 0
            for i in 1:highest_thread_id(ts)
                info = ts.infos[i]
                if info !== nothing && info.thread_data !== nothing && i != me &&
                    !info.is_engine && info.status == PL_THREAD_RUNNING
                    running += 1
                end
            end
            if running == 0 || waited >= grace_time
                canceled = running
                break
            end
            Pause(ld, 0.05)
            waited += 0.05
        end
    end

    if canceled > 0
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            head = PL_new_term_ref(ld)
            running_list = PL_new_term_ref(ld)
            tail = PL_copy_term_ref(ld, running_list)
            found = 0

            rc = true
            for i in 1:highest_thread_id(ts)
                info = ts.infos[i]
                if info !== nothing && info.thread_data !== nothing && i != me
                    if info.status == PL_THREAD_RUNNING
                        found += 1
                        if !PL_unify_list(ld, tail, head, tail) ||
                            !unify_thread_id(ld, head, info)
                            rc = false
                            break
                        end
                    end
                end
            end

            if rc
                if found > 0
                    rc =
                        PL_unify_nil(ld, tail) && printMessage(
                            ld, :informational,
                            _message_term(ld, :threads_not_died, running_list)
                        )
                else
                    canceled = 0
                end
            end
            PL_close_foreign_frame(ld, fid)
        else
            rc = false
        end

        if !rc
            _init_Serror!(ld, "$canceled threads wouldn't die\n")
        end
        rc = canceled == 0
    else
        rc = true
    end

    return rc
end

# ORIGINAL (S13HALTW): forced by Julia. A C thread is compiled code, so upstream's `exit` may leave one at work. A Julia thread may still be
# compiling what it runs; `exit` stops the other threads at a safepoint, which the code generator does not reach, and then destroys the
# generator's tables under it. `exitPrologThreads!` stays as the C, which passes over a thread that is `PL_THREAD_CREATED` and goes on
# after the grace time; the wait for the task is made here, at the exit itself.
# The number: a cold `start_thread` compiles for seconds, so the 1 second of `halt_grace_time` is too short; upstream's own limit on a
# clean-up that hangs is 30 seconds (`set_cleanup_timeout`, pl-init.c). A task in a C call that never returns costs the whole limit.
"The seconds the exit of the process waits at most for thread tasks at work (`_await_thread_tasks`)."
const EXIT_TASK_WAIT = 10.0

# ORIGINAL (S13HALTW): Julia does not say from outside whether a task compiles, so every task that is neither done nor parked counts. A task
# that waits is in the queue of what it waits for (`queue`); one that has not started may be in the queue of its thread, and starts any moment.
"Whether the exit of the process has to wait for `task`: another task than the caller's that is neither done nor parked."
function _task_at_work(task::Task)::Bool
    (task === current_task() || istaskdone(task)) && return false
    return !istaskstarted(task) || task.queue === nothing
end

# ORIGINAL (S13HALTW): see `EXIT_TASK_WAIT`. A thread that was `PL_THREAD_CREATED` when `exitPrologThreads!` asked the others to end is asked here once
# it runs, else its goal would run to the limit. The collector's thread has no record until it is attached: `gc_starting` stands for it.
# Not seen: a task that holds no record (a detached thread after `free_thread_info`, when all it runs is compiled).
"Wait until no thread of `gd` has a task at work, at most `limit` seconds; false when the limit passed first."
function _await_thread_tasks(gd::PL_global_data{T}, limit::Float64)::Bool where {T}
    ts = gd.thread
    Threads.maxthreadid() == 1 && return true           # no other task runs while this one does
    ld = _database_ld(gd)
    t0 = time_ns()
    while true
        busy = ts.gc_starting && ts.gc_id <= 0
        for i in 1:ts.highest_id
            info = ts.infos[i]
            info === nothing && continue
            task = info.task
            (task === nothing || !_task_at_work(task::Task)) && continue
            busy = true
            tld = info.thread_data
            if ld !== nothing && tld isa PL_local_data{T} &&
                info.status == PL_THREAD_RUNNING &&
                !info.is_engine && info.cancel === nothing &&
                tld.thread_exit_requested != EXIT_REQ_PROCESS
                tld.thread_exit_requested = EXIT_REQ_PROCESS
                PL_thread_raise(ld, i, SIG_PLHALT)
            end
        end
        busy || return true
        (time_ns() - t0) / 1.0e9 >= limit && return false
        sleep(0.001)
    end
end

# ── THR-T10 (R6, first half): thread_signal/2 and the thread-signal queue (pl-thread.c at swipl-devel 18168e62) ─────────────────────
# DIVERGES (for the block; audit D-1271, decision R6 (b)): a signal is a bit of `ld.gc.sig_pending` (see
# `handleSignals`) raised by `raiseSignal` (pl-wam.c), and no OS signal reaches a Task: the `pthread_kill`
# branch of `alertThread` is not taken; a raised OS signal number is served by the target's next `handleSignals`, as every other.
# The mask is an `@atomic` word, set and cleared by one atomic operation as upstream's (`ATOMIC_OR`, `ATOMIC_AND`). The polls that call `handleSignals` between inferences are src/pl-wam.jl's (`depart_alerted`, `I_FREDO`, the clause
# retry; THR-T11 adds the inference counter's safepoint, `inference_safepoint`). The local data of a target is the
# record's (the main thread's is entered by `_set_main_engine!`), or the caller's when the target is the caller itself (`_thread_ld`).


# PORT: pl-thread.c PL_thread_raise
# (pl-thread.c:1896-1938 at the pin)
# DIVERGES: the caller's local data is an argument; `acquire_ldata` and the `LD_MAGIC` test are `_acquire_ldata`, `release_ldata` has nothing to
# release (the Julia GC keeps the target's data).
# `alertThread` answers -1 (C's `true`) when no waiter was alerted, so `!= 0` is upstream's `!= false`.
"Raise the signal `sig` in the thread `tid` and wake it when it waits; false when there is no such thread or signal (pl-thread.c)."
function PL_thread_raise(ld::PL_local_data{T}, tid::Int, sig::Int)::Bool where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    if tid >= 1 && tid <= highest_thread_id(ts)    # if ( tid >= 1 && tid <= highest_thread_id() )
        info = ts.infos[tid]
        if info !== nothing && info.status != PL_THREAD_UNUSED &&
            info.status != PL_THREAD_RESERVED
            tld = _acquire_ldata(ld, info)
            tld === nothing && return false            # ld && ld->magic == LD_MAGIC && ...
            return raiseSignal(tld, sig) &&
                   alertThread(gd, tld) != 0
        else
            return false
        end
    end
    return false
end

# PORT: pl-thread.c thread_signal as pl_thread_signal2_va
# (PRED_IMPL("thread_signal", 2, thread_signal, META|PL_FA_ISO), pl-thread.c:3644-3731 at the pin)
# DIVERGES: the integer branch answers true after an existence error, as upstream (the caller of a foreign predicate then drops the
# error: `PL_clear_foreign_exception`); when `get_thread` found no thread nothing is raised (upstream reads the unset `info`).
# A record with no local data (`_thread_ld`: upstream reads a NULL pointer) answers the existence error.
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
            rc = false
            PL_LOCK(gd, L_THREAD)
            try
                info = get_thread(ld, thread, true)
                rc = info !== nothing
                if rc && !is_alive((info::PL_thread_info{T}).status)
                    rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
                end
                rc && PL_thread_raise(ld, (info::PL_thread_info{T}).pl_tid, sig)    # SYNC: 10.1.21
            finally
                PL_UNLOCK(gd, L_THREAD)
            end
            return rc ? FTRUE : FFALSE
        else
            return PL_domain_error(ld, "signal", goal) ? FTRUE : FFALSE
        end
    end

    sg = thread_sig{T}(nothing, m, PL_record(ld, goal), false)  # allocHeapOrHalt; sg->goal = PL_record(goal)

    rc = true
    PL_LOCK(gd, L_THREAD)
    try
        info = get_thread(ld, thread, true)
        if info === nothing
            rc = false
        elseif !is_alive(info.status)
            rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
        end

        tld = nothing
        if rc
            tld = _thread_ld(ld, info::PL_thread_info{T})   # ld = info->thread_data
            if tld === nothing                              # a record without an engine is not alive
                rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
            end
        end

        if rc && tld !== nothing
            if tld.thread_sig_head === nothing              # if ( !ld->thread.sig_head )
                tld.thread_sig_head = sg
                tld.thread_sig_tail = sg
            else
                (tld.thread_sig_tail::thread_sig{T}).next = sg
                tld.thread_sig_tail = sg
            end
            sg = nothing
            raiseSignal(tld, SIG_THREAD_SIGNAL)          # raiseSignal(ld, SIG_THREAD_SIGNAL)
            if (info::PL_thread_info{T}).has_tid && alertThread(gd, tld) == 0
                rc = PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), thread)
            end
        end

        if sg !== nothing
            PL_erase(ld, sg.goal::record{T})                    # PL_erase(sg->goal); freeHeap(sg)
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end

    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c updatePendingThreadSignals
# DIVERGES: the local data is an argument. Called by `resumeAfterException` (pl-wam.c:1984).
"Raise `SIG_THREAD_SIGNAL` again when the queue holds a signal that is not blocked (pl-thread.c)."
function updatePendingThreadSignals(ld::PL_local_data)::Nothing
    sg = ld.thread_sig_head
    while sg !== nothing                                # for(sg=LD->thread.sig_head; sg; sg=sg->next)
        if !sg.blocked
            raiseSignal(ld, SIG_THREAD_SIGNAL)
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
                PL_erase(ld, rec)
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
# DIVERGES: the debug message is not written.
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

    unblocked != 0 && raiseSignal(ld, SIG_THREAD_SIGNAL)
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

# PORT: pl-thread.c $sig_unblock as pl_sig_unblock0_va
# (PRED_IMPL("$sig_unblock", 0, sig_unblock, 0), pl-thread.c:3897-3903 at the pin)
"`\$sig_unblock`: unblock the queued thread signals (pl-thread.c)."
function pl_sig_unblock0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    unblock_signals(ld)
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
# (pl-thread.c:3944-4012 at the pin; the handler of `SIG_THREAD_SIGNAL`, registered at pl-setup.c:937 and called from `dispatch_signal`)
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
        PL_erase(ld, rec)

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
function freeThreadSignals(ld::PL_local_data{T})::Nothing where {T}
    sg = ld.thread_sig_head
    while sg !== nothing                                # for( sg = ld->thread.sig_head; sg; sg = next )
        goal = sg.goal
        if goal !== nothing
            PL_erase(ld, goal::record{T})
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
# garbage collector's: `destroyLocalDefinition` (src/pl-wam.jl) drops the references. `acquire_ldata`/`release_ldata` (the pin on another thread's local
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
# DIVERGES: the database `gd` and the calling engine `ld` (`GET_LD`) are arguments. The thread's local data is `_acquire_ldata` (nothing to
# release): the record of thread 1 holds none until `_set_main_engine!`, and then it is `ld`'s when `ld` is the main engine (an instance can
# be localised before that: `localDefinition` needs only the record's id). A thread that has ended (`nothing`) has no chain to unregister from.
"Destroy every thread's instance of the thread-local predicate `def` and drop its vector, as the predicate is destroyed (pl-thread.c)."
function destroyLocalDefinitions(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::definition{T}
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
            tld = info === nothing ? nothing : _acquire_ldata(ld, info)
            tld === nothing || unregisterLocalDefinition(def, tld)
            destroyLocalDefinition(gd, def, tid, ld)
        end
    end
    free_ldef_vector(ldefs)
    def.local_ = nothing
    return nothing
end

# PORT: pl-thread.c onlyOwnLocalDefinition
# SYNC 11.0.4: 029dff8fd
"""
True if no thread or engine other than `tid` has a local definition for the thread-local predicate `def` (pl-thread.c). Called holding the
lock of `def`, which serialises with creating a local definition (see `localDefinition`). See `abolishThreadLocalProcedure`.
"""
function onlyOwnLocalDefinition(def::definition{T}, tid::Int)::Bool where {T}
    ldefs = def.local_::local_definitions{definition{T}}
    for b in 0:(MAX_BLOCKS - 1)
        d0 = @atomic :acquire ldefs.blocks[b + 1].v
        if d0 !== nothing
            bs = 1 << b
            for t in bs:(2 * bs - 1)
                d0[t - bs + 1] !== nothing && t != tid && return false
            end
        end
    end
    return true
end

# PORT: pl-thread.c destroyOwnLocalDefinition
# SYNC 11.0.4: 029dff8fd
# DIVERGES: the database `gd` and the local data `ld` are arguments; `lingerLocalDefinitions` is not needed: a thread that still reads the vector
# of local definitions keeps it (it is the garbage collector's).
"""
Destroy `local_def`, our local definition of `def`, after `abolishThreadLocalProcedure` removed it from the vector of `def` (pl-thread.c). As
when our thread exits, clause GC reclaims its clauses.
"""
function destroyOwnLocalDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::definition{T},
    local_def::definition{T}
)::Nothing where {T}
    unregisterLocalDefinition(def, ld)
    local_def.shared = 0                                # local->local_tid = 0: see isOwnLocalDefinition()
    destroyDefinition!(gd, local_def, ld)
    return nothing
end

# PORT: pl-thread.c isOwnLocalDefinition
# SYNC 11.0.4: 3e6d374f2: destroyLocalDefinition() clears the owner, so a new thread that gets the thread id of the owner does not match.
# DIVERGES: `local_tid`, a union with `shared` upstream, is the field `shared`.
"Whether `local_def` is a local definition of the calling thread (pl-thread.c)."
isOwnLocalDefinition(ld::PL_local_data{T}, local_def::definition{T}) where {T} =
    local_def.shared == ld.thread_info.pl_tid

# PORT: pl-thread.c localiseDefinition
# (pl-thread.c:8105-8128 at the pin)
# DIVERGES: the database `gd` and the local data `ld` are arguments; the copy is made field by field (upstream: `*local = *def`) with an empty clause
# list holding a copy of the argument masks, `events` and `tabling` of `def`; no `local_` vector (the union member is overwritten by the clause list upstream);
# SYNC: 11.1.0: `filling`, `last_erased` and `erased_args` of the copy start empty (the constructor's values).
# `lingering` stays empty (upstream's copy shares the cells of `def`, which one of the two would release twice);
# the copy has a virgin supervisor, its own lingering list and no functor reference, as upstream's since 11.0.4: 1afc5c213.
# This function is called from localDefinition() if the procedure is not yet `localised', holding the L_PREDICATE mutex. As this mutex is not
# recursive, the caller sets the supervisor after releasing it (029dff8fd).
"Create a thread-local definition for the predicate `def`: dynamic, P_THREAD_LOCAL cleared, P_LOCALISED set, no clauses (pl-thread.c)."
function localiseDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::definition{T}
)::definition{T} where {T}
    cl = ClauseList{T}()
    src = @atomic :acquire def.impl_clauses.args
    if src !== nothing                                  # memcpy(local->impl.any.args, def->impl.any.args, bytes)
        @atomic :release cl.args = arg_info[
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
        def.code_data, def.impl_foreign_function, def.module_,
        ld.thread_info.pl_tid                           # local_tid: see isOwnLocalDefinition() (SYNC 11.0.4: 3e6d374f2)
    )                                                   # clause_refs is 1: see releaseDefinition!()
    local_def.functor = def.functor                     # (`functor_ref` stays false: the instance took no reference, `def` keeps the functor)
    local_def.last_modified = def.last_modified
    local_def.events = def.events
    local_def.tabling = def.tabling
    local_def.module_ == 0 ||
        ATOMIC_ADD(gd.modules[local_def.module_], Val(:code_size), SIZEOF_DEFINITION)   # ATOMIC_ADD
    @atomic gd.modules.gc_sync.statistics_predicates += 1       # ATOMIC_INC(&GD->statistics.predicates)
    registerLocalDefinition(ld, def)                    # caller sets the supervisor (SYNC 11.0.4: 029dff8fd)
    return local_def
end

# PORT: pl-thread.c cleanupLocalDefinitions
# (pl-thread.c:8131-8155 at the pin)
# DIVERGES: the database `gd` is an argument; the chain is dropped at the end (upstream frees the cells and leaves the head to the local data's
# destruction). `ld` is the running engine too: `freePrologThread` makes the engine that ends the current one (`TLD_set_LD(ld)`).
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
            def.local_ === nothing || destroyLocalDefinition(gd, def, id, ld)   # DIVERGES: a predicate whose vector `destroyLocalDefinitions` dropped while the cell stayed (called by another engine while thread 1 holds no `thread_data`)
        end
        ch = next
    end
    ld.thread_local_definitions = nothing
    return nothing
end

# ── THR-REST1 (pl-thread.c at swipl-devel 18168e62): thread_statistics/3, the one predicate of the lane's REST1 that THR-A had no code for ──────────
# DIVERGES (for the block): a thread is a task (R5 (a)).

# PORT: pl-thread.c thread_statistics as pl_thread_statistics3_va
# (PRED_IMPL("thread_statistics", 3, thread_statistics, 0), pl-thread.c:7416-7460 at the pin)
# DIVERGES: (1) THREAD: the statistics are read from the target's local data while its task may run (see `pl_statistics_ld`); a second
# thread that ends meanwhile keeps its data reachable here, a collection of the target moves its stacks and the size read is one of
# before or after. (2) `cputime` and `runtime` are recomputed from the calling thread's clock for itself, and for another
# thread from the clock of its OS thread (`ThreadCPUTime` of a record), 0.0 for an engine that is on no thread (`has_tid`,
# pl-thread.c:7520); the system time of any thread is 0.0, as in the build of the pin (`NO_THREAD_SYSTEM_TIME`). (3) a
# thread that has ended has no data: the permission error.
"`thread_statistics(+Thread, +Key, -Value)`: `statistics/2` of another thread (pl-thread.c)."
function pl_thread_statistics3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)

    ended = false
    counted = false
    n = 0
    PL_LOCK(gd, L_THREAD)
    try
        info = get_thread(ld, A1, true)
        info === nothing && return FFALSE

        tld0 = _thread_ld(ld, info)
        if tld0 === nothing
            ended = true
        else
            k = PL_get_atom(ld, A2)                     # if ( !PL_get_atom(A2, &k) ) k = 0
            key = k === nothing || is_blob(k) ? :_ : _sym_of_text(sym_text(k))  # a blob has no text and is no key
            tld = tld0::PL_local_data{T}
            if key === :heapused                        # the same on all threads: our own
                tld = ld
            elseif key === :cputime || key === :runtime
                tld.statistics.user_cputime = if tld === ld
                    ThreadCPUTime(CPU_USER)
                elseif info.has_tid                     # if ( info->has_tid )
                    ThreadCPUTime(gd, info, CPU_USER)
                else
                    0.0
                end
            elseif key === :system_time
                tld.statistics.system_cputime = ThreadCPUTime(CPU_SYSTEM)
            elseif key === :warnings || key === :errors
                counted = true
                n = key === :warnings ? tld.statistics.warnings : tld.statistics.errors
            end

            if !counted && tld !== ld                   # self: unlock first to avoid deadlock
                return pl_statistics_ld(ld, tld, A2, A3) ? FTRUE : FFALSE
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end

    if ended
        return if PL_error(
            ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :statistics), mk_sym(T, :thread), A1
        )
            FTRUE
        else
            FFALSE
        end
    end
    counted && return PL_unify_integer(ld, A3, n) ? FTRUE : FFALSE

    return pl_statistics_ld(ld, A2, A3) ? FTRUE : FFALSE
end

# PORT: pl-thread.c BeginPredDefs as PL_predicates_from_thread
# DIVERGES: the ported entries only (upstream's table is under `O_ENGINES` and `O_PLMT`, pl-thread.c): `thread_exit/1` and, since THR-T6,
# the message predicates (the flags of upstream's `PRED_DEF` lines; THR-T7 adds message_queue_property/2, message_queue_set/2 and is_message_queue/1; THR-T8 adds thread_create/3; THR-T9 adds thread_join/2 and thread_detach/1; THR-T10 adds thread_signal/2, sig_pending/1, sig_remove/2 and $sig_unblock/0; THR-T13 adds mutex_statistics/0; THR-REST1 adds thread_statistics/3).
# Since THR-A26: thread_wait/2 and thread_update/2 (`META`, i.e. PL_FA_TRANSPARENT, pl-thread.c:8893-8894).
# Since THR-REST1: is_thread/1, set_thread/2, thread_setconcurrency/2, thread_affinity/3, `\$thread_sigwait/1`, `\$debug_thread_class/4`, debug_reset_from_class/0,
# `\$thread_local_clause_count/3` and `\$thread_local_predicate_size/3` (their functions are above; the two thread-local ones read the per-thread definition, THR-T14).
# Since S02-ENG: `\$engine_create/3`, engine_destroy/1, engine_next/2, engine_post/2,3, engine_fetch/1 and is_engine/1 (`PL_FA_VARARGS` as the rows above).
"pl-thread.c's registration table (`BeginPredDefs(thread)`): thread_exit/1, \$engine_create/3, engine_destroy/1, engine_next/2, engine_post/2,3, engine_fetch/1, is_engine/1, message_queue_create/1,2, thread_send_message/2,3, thread_get_message/1,2,3, thread_peek_message/1,2, message_queue_destroy/1, message_queue_property/2, message_queue_set/2, is_message_queue/1, thread_create/3, thread_join/2, thread_detach/1, thread_signal/2, sig_pending/1, sig_remove/2, \$sig_unblock/0, thread_wait/2, thread_update/2, mutex_statistics/0, thread_statistics/3, is_thread/1, set_thread/2, thread_setconcurrency/2, thread_affinity/3, \$thread_sigwait/1, \$debug_thread_class/4, debug_reset_from_class/0, \$thread_local_clause_count/3, \$thread_local_predicate_size/3, thread_property/2, \$gc_wait/1, \$gc_clear/1, \$gc_stop/0."
const PL_predicates_from_thread = (
    PL_extension(                                   # (pl-thread.c:8849, NDET|PL_FA_ISO)
        "thread_property", 2, pl_thread_property2_va,
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC | PL_FA_ISO
    ),
    PL_extension("thread_exit", 1, pl_thread_exit1_va, PL_FA_VARARGS),
    PL_extension("\$engine_create", 3, pl_engine_create3_va, PL_FA_VARARGS),
    PL_extension("engine_destroy", 1, pl_engine_destroy1_va, PL_FA_VARARGS),
    PL_extension("engine_next", 2, pl_engine_next2_va, PL_FA_VARARGS),
    PL_extension("engine_post", 2, pl_engine_post2_va, PL_FA_VARARGS),
    PL_extension("engine_post", 3, pl_engine_post3_va, PL_FA_VARARGS),
    PL_extension("engine_fetch", 1, pl_engine_fetch1_va, PL_FA_VARARGS),
    PL_extension("is_engine", 1, pl_is_engine1_va, PL_FA_VARARGS),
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
        "thread_create", 3, pl_thread_create3_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT | PL_FA_ISO
    ),
    PL_extension("thread_join", 2, pl_thread_join2_va, PL_FA_VARARGS),
    PL_extension("thread_detach", 1, pl_thread_detach1_va, PL_FA_VARARGS | PL_FA_ISO),
    PL_extension("thread_wait", 2, pl_thread_wait2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension(
        "thread_update", 2, pl_thread_update2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT
    ),
    PL_extension(
        "thread_signal", 2, pl_thread_signal2_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT | PL_FA_ISO
    ),
    PL_extension("sig_pending", 1, pl_sig_pending1_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("sig_remove", 2, pl_sig_remove2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("\$sig_unblock", 0, pl_sig_unblock0_va, PL_FA_VARARGS),
    PL_extension("mutex_statistics", 0, pl_mutex_statistics0_va, PL_FA_VARARGS),
    PL_extension("\$gc_wait", 1, pl_gc_wait1_va, PL_FA_VARARGS),        # (pl-thread.c:8899)
    PL_extension("\$gc_clear", 1, pl_gc_clear1_va, PL_FA_VARARGS),      # (pl-thread.c:8900)
    PL_extension("\$gc_stop", 0, pl_gc_stop0_va, PL_FA_VARARGS),        # (pl-thread.c:8901)
    PL_extension("thread_statistics", 3, pl_thread_statistics3_va, PL_FA_VARARGS),
    PL_extension("is_thread", 1, pl_is_thread1_va, PL_FA_VARARGS),
    PL_extension("set_thread", 2, pl_set_thread2_va, PL_FA_VARARGS),
    PL_extension("thread_setconcurrency", 2, pl_thread_setconcurrency2_va, PL_FA_VARARGS),
    # #ifdef HAVE_PRED_THREAD_AFFINITY: HAVE_SCHED_SETAFFINITY and PID_IDENTIFIES_THREAD (pl-thread.h:63: __linux__)
    (
        if Sys.islinux()
            (PL_extension("thread_affinity", 3, pl_thread_affinity3_va, PL_FA_VARARGS),)
        else
            ()
        end
    )...,
    PL_extension("\$thread_sigwait", 1, pl_thread_sigwait1_va, PL_FA_VARARGS),
    PL_extension("\$debug_thread_class", 4, pl_debug_thread_class4_va, PL_FA_VARARGS),
    PL_extension("debug_reset_from_class", 0, pl_debug_reset_from_class0_va, PL_FA_VARARGS),
    PL_extension(
        "\$thread_local_clause_count", 3, pl_thread_local_clause_count3_va, PL_FA_VARARGS
    ),
    PL_extension(
        "\$thread_local_predicate_size", 3, pl_thread_local_predicate_size3_va,
        PL_FA_VARARGS
    )
)
