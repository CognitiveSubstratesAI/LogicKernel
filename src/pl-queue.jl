# UPSTREAM: swipl-devel src/pl-thread.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2026, University of Amsterdam,
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: message queues
#
# PORTED FROM pl-thread.c, "USER MESSAGE QUEUES" (pl-thread.c:5540-6210 at the pin): the message queues and their predicates
# message_queue_create/1,2, message_queue_destroy/1, message_queue_property/2, message_queue_set/2, is_message_queue/1 and, in the second
# part of this file, thread_send_message/2,3, thread_get_message/1,2,3 and thread_peek_message/1,2, over the queue table of the database
# (`gd.message_queues`, upstream `queueTable`) and the queue every thread owns (`gd.thread_queues`).
#
# LOCKING AND WAITS (QUEUES): every queue has its `mutex` (a `ReentrantLock`) with two conditions, `cond_var` (readers) and `drain_var`
# (writers of a full queue); the tables (`gd.message_queues`, `gd.thread_queues`) are `Dict`s guarded by `L_THREAD`, taken BEFORE a queue's
# lock. `get_message_queue` returns the queue locked, `release_message_queue` unlocks it. A wait is `cv_timedwait`: a `Timer` broadcasts on
# the condition at the end of each slice, as `pthread_cond_timedwait` returns (named DIVERGES). No signal can interrupt a wait yet: a
# thread waiting with no deadline waits until a message arrives or the queue is destroyed.
# An anonymous queue is a blob of type `message_queue` (`PL_BLOB_UNIQUE`) whose payload is the queue's creation number (upstream: the
# pointer); it is never reclaimed by a garbage collector and leaves the table with message_queue_destroy/1. The queues are enumerated in
# creation order (upstream: hash order). The messages are records (`PL_record`), in arrival order, their `sequence_id`s in `sequence_ids`;
# upstream's `key` (a fast search) is left out.

# PORT: pl-thread.c message_queue_blob
# DIVERGES: no `release`, `write`, `acquire`, `save` or `load` slots (`PL_blob_t` has none): see the file header.
"The blob type of an anonymous message queue (pl-thread.c `message_queue_blob`): unique by payload, non-text, named `message_queue`."
const message_queue_blob = PL_blob_t(PL_BLOB_UNIQUE, "message_queue")

# DIVERGES: pl-thread.c `qprop_list`: the four properties of `message_queue_property/2` in upstream's order; the entry's number is what
# `qprop_enum.p` points at.
const _QUEUE_PROPERTIES = (:alias, :size, :max_size, :waiting)

# ORIGINAL (QUEUES): the payload of an anonymous queue's blob (upstream: the bytes of the `mqref`).
"The 8 bytes of a message queue blob: the queue's creation number, little-endian."
_queue_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))

# PORT: pl-thread.c unify_queue
"Unify `t` with the identifier of the queue `q`: its name or its blob (pl-thread.c)."
function unify_queue(ld::PL_local_data{T}, t::term_t, q::message_queue{T})::Bool where {T}
    return PL_unify_atom(ld, t, q.id::T)
end

# PORT: pl-thread.c init_message_queue
# DIVERGES: the queue is the record `message_queue{T}`; `id` is `nothing` until the caller gives it a name or a blob (upstream: 0).
"A new empty queue with the size limit `max_size` (0: none), of type `QTYPE_QUEUE` (pl-thread.c)."
function init_message_queue(::Type{T}, max_size::Int, serial::Int)::message_queue{T} where {T}
    mutex = ReentrantLock()                             # simpleMutexInit(&queue->mutex)
    return message_queue{T}(
        nothing, record{T}[], max_size, false, QTYPE_QUEUE, 0, serial, false,
        mutex, Threads.Condition(mutex), Threads.Condition(mutex),     # cond_init(&queue->cond_var), cond_init(&queue->drain_var)
        0, 0, 0, UInt64(0), UInt64[]
    )
end

# PORT: pl-thread.c unlocked_message_queue_create
# DIVERGES: the queue is `nothing` where upstream returns NULL; `gd.message_queue_serial` models `queueTable != NULL` (it is raised at the
# entry, as the table is made there) and numbers every queue; the entry is taken out of the table again when the final unify fails
# (upstream keeps the queue for the GC); `PL_register_atom` and `PL_unregister_atom` are dropped: the kernel has no atom GC. The caller
# holds `L_THREAD`, as upstream's does.
"Create the queue the term `queue` names (a variable: an anonymous one) and unify it with `queue`; `nothing` after an error (pl-thread.c)."
function unlocked_message_queue_create(
    ld::PL_local_data{T}, queue::term_t, max_size::Int
)::Union{Nothing, message_queue{T}} where {T}
    gd = _query_gd(ld)
    gd.message_queue_serial += 1                        # if ( !queueTable ) { ... newHTableWP(16) }
    serial = gd.message_queue_serial
    name = PL_get_atom(ld, queue)
    id::Union{Nothing, T} = nothing
    if name !== nothing
        if haskey(gd.message_queues, sym_key(name)) || haskey(gd.thread.thread_table, sym_key(name))
            PL_error(
                ld, "message_queue_create", 1, "", ERR_PERMISSION, mk_sym(T, :create),
                mk_sym(T, :message_queue), queue
            )
            return nothing
        end
        id = name
    elseif PL_is_variable(ld, queue)
        id = nothing
    else
        PL_error(ld, "message_queue_create", 1, "", ERR_TYPE, mk_sym(T, :message_queue), queue)
        return nothing
    end

    q = init_message_queue(T, max_size, serial)
    if id === nothing
        bytes = _queue_bytes(serial)
        w, _ = lookupBlob(gd.atoms, bytes, length(bytes), message_queue_blob)   # lookupBlob(&ref, sizeof(ref), &message_queue_blob, &new)
        q.id = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
        q.anonymous = true
    else
        q.id = id
    end
    gd.message_queues[sym_key(q.id::T)] = q             # addNewHTableWP(queueTable, q->id, q)

    if unify_queue(ld, queue, q)
        return q
    end
    delete!(gd.message_queues, sym_key(q.id::T))
    return nothing
end

# PORT: pl-thread.c message_queue_create
# (PRED_IMPL("message_queue_create", 1, message_queue_create, 0))
"`message_queue_create(?Queue)`: create a queue named by `Queue`, or an anonymous one when it is unbound (pl-thread.c)."
function pl_message_queue_create1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    rval = unlocked_message_queue_create(ld, PL__t0, 0) !== nothing
    PL_UNLOCK(gd, L_THREAD)
    return rval ? FTRUE : FFALSE
end

# PORT: pl-thread.c message_queue_options
const _QUEUE_OPTIONS = (PL_option_t(:alias, OPT_ATOM), PL_option_t(:max_size, OPT_SIZE))

# PORT: pl-thread.c message_queue_create2
# (PRED_IMPL("message_queue_create", 2, message_queue_create2, 0))
"`message_queue_create(-Queue, +Options)`: as message_queue_create/1, `alias(Name)` giving the name, `max_size(Size)` the limit (pl-thread.c)."
function pl_message_queue_create2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    vals = PL_scan_options(ld, A2, 0, "queue_option", _QUEUE_OPTIONS)
    vals === nothing && return FFALSE
    alias = _opt_atom(T, vals[1])
    max_size = vals[2] isa Int ? vals[2] : 0

    if alias !== nothing
        if !PL_unify_atom(ld, A1, alias)
            return PL_error(ld, ERR_TYPE, mk_sym(T, :variable), A1) ? FTRUE : FFALSE
        end
    end

    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    q = unlocked_message_queue_create(ld, A1, max_size)
    PL_UNLOCK(gd, L_THREAD)
    return q === nothing ? FFALSE : FTRUE
end

# ORIGINAL (QUEUES): the queue every thread owns, made at its first use (upstream: `LD->thread.messages`, made with the local data).
# The caller holds `L_THREAD` (the table is a `Dict`).
"The queue of the thread `tid` (`QTYPE_THREAD`), made on first use; the caller holds `L_THREAD`."
function _thread_queue(gd::PL_global_data{T}, tid::Int)::message_queue{T} where {T}
    q = get(gd.thread_queues, tid, nothing)
    if q === nothing
        q = init_message_queue(T, 0, 0)                 # init_message_queue(&info->thread_data->thread.messages, -1)
        q.type = QTYPE_THREAD
        q.tid = tid
        gd.thread_queues[tid] = q
    end
    return q
end

# PORT: pl-thread.c get_message_queue_unlocked
# DIVERGES: the queue (or `nothing`, with the error raised) is the result where upstream writes `*queue`. The main thread has no record
# (`handle.info === nothing`, engine id 1). The queue of a thread is the one of `gd.thread_queues`, made at the first use (`_thread_queue`).
# The caller holds `L_THREAD`; the errors are raised under it, as upstream's are.
"The queue the term `t` names: a queue name, a thread's alias, handle or id; `nothing` after raising; the caller holds `L_THREAD` (pl-thread.c)."
function get_message_queue_unlocked(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, message_queue{T}} where {T}
    gd = _query_gd(ld)
    name = PL_get_atom(ld, t)
    tid = 0
    id::Union{Nothing, T} = nothing
    if name !== nothing
        th = symbol_thread_handle(gd, name)
        if th !== nothing
            if th.info !== nothing || th.engine_id == 1         # er->info (the main thread has none here)
                tid = th.engine_id
            else
                PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)
                return nothing
            end
        else
            id = name
        end
    else
        i = PL_get_integer(ld, t)
        if i === nothing
            PL_error(ld, ERR_TYPE, mk_sym(T, :message_queue), t)
            return nothing
        end
        tid = i
    end

    if tid <= 0 && id === nothing
        PL_error(ld, ERR_TYPE, mk_sym(T, :message_queue), t)
        return nothing
    end

    if id !== nothing
        q = get(gd.message_queues, sym_key(id), nothing)        # queueTable && lookupHTableWP(queueTable, id)
        q === nothing || return q
        serial = get(gd.thread.thread_table, sym_key(id), 0)    # threadTable && lookupHTable(threadTable, id)
        if serial == 0
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
            return nothing
        end
        tid = gd.thread.handles[serial].engine_id
    end

    if tid >= 1 && tid <= gd.thread.highest_id
        if !_thread_slot_valid(gd, tid)
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), t)
            return nothing
        end
        return _thread_queue(gd, tid)
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :thread), t)
    return nothing
end

# PORT: pl-thread.c get_message_queue
# DIVERGES: the queue (or `nothing`, with the error raised) is the result where upstream writes `*queue`. A queue blob's payload is the
# creation number, not a pointer: the queue is found in `gd.message_queues` under `L_THREAD` (a `Dict`), and a destroyed one is no longer
# there, which raises the existence error as upstream's `q->destroyed` does (after `L_THREAD` is released). Lock order: `L_THREAD`, then
# the queue's `mutex`. The queue is returned LOCKED; the caller ends with `release_message_queue`.
"The queue the term `t` names, LOCKED: a queue blob or name, a thread's alias, handle or id; `nothing` after raising (pl-thread.c)."
function get_message_queue(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, message_queue{T}} where {T}
    gd = _query_gd(ld)
    name = PL_get_atom(ld, t)
    if name !== nothing && is_blob(name) && atomValue(gd.atoms, blob_handle(name)).type === message_queue_blob
        PL_LOCK(gd, L_THREAD)
        q = get(gd.message_queues, sym_key(name), nothing)  # q = ref->queue
        q === nothing || lock(q.mutex)                      # simpleMutexLock(&q->mutex)
        PL_UNLOCK(gd, L_THREAD)
        if q !== nothing
            q.destroyed || return q
            unlock(q.mutex)
        end
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
        return nothing
    end

    PL_LOCK(gd, L_THREAD)
    q = get_message_queue_unlocked(ld, t)
    if q !== nothing
        lock(q.mutex)                                   # simpleMutexLock(&q->mutex)
        if q.destroyed
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), t)
            unlock(q.mutex)
            q = nothing
        end
    end
    PL_UNLOCK(gd, L_THREAD)
    return q
end

# PORT: pl-thread.c destroy_message_queue
# DIVERGES: the messages are records of the heap and are dropped with the vectors; the lock and the conditions need no delete.
"Delete the contents of the queue `q` (pl-thread.c)."
function destroy_message_queue!(q::message_queue)::Nothing
    empty!(q.messages)
    empty!(q.sequence_ids)
    return nothing
end

# PORT: pl-thread.c destroy_thread_message_queue
# DIVERGES: the queue is the thread's entry of `gd.thread_queues` (the caller, `freePrologThread!`, holds `L_THREAD` and deletes the entry;
# a thread that never used its queue has none: upstream's `!q->initialized`). A `yield()` between the rounds lets a woken waiter take the
# queue's lock (upstream's waiters run on other OS threads while it spins).
"Destroy the queue of an ending thread: flag it, wake its waiters until none is left, then delete its contents (pl-thread.c)."
function destroy_thread_message_queue(q::message_queue)::Nothing
    done = false
    while !done
        lock(q.mutex)                                   # simpleMutexLock(&q->mutex)
        q.destroyed = true
        if q.waiting > 0 || q.wait_for_drain > 0
            q.waiting > 0 && notify(q.cond_var; all = true)            # cv_broadcast(&q->cond_var)
            q.wait_for_drain > 0 && notify(q.drain_var; all = true)    # cv_broadcast(&q->drain_var)
        else
            done = true
        end
        unlock(q.mutex)
        done || yield()
    end
    destroy_message_queue!(q)
    return nothing
end

# PORT: pl-thread.c release_message_queue
# DIVERGES: the queue is not freed (`PL_free`): it is dropped with the last reference.
"Unlock the queue `queue`; delete its contents when it is destroyed, nobody waits on it and it is not a thread's (pl-thread.c)."
function release_message_queue(queue::message_queue)::Nothing
    del = queue.destroyed && !(queue.waiting > 0 || queue.wait_for_drain > 0) && queue.type != QTYPE_THREAD
    unlock(queue.mutex)                                 # simpleMutexUnlock(&queue->mutex)
    del && destroy_message_queue!(queue)
    return nothing
end

# PORT: pl-thread.c message_queue_destroy
# (PRED_IMPL("message_queue_destroy", 1, message_queue_destroy, 0); PRED_DEF flags `PL_FA_ISO`)
# DIVERGES: the table is guarded by `L_THREAD` (upstream: `queueTable_mutex`), which is taken BEFORE a queue's lock (`get_message_queue`):
# the queue is unlocked, its entry deleted under `L_THREAD` (only if the entry is still this queue), and the queue locked again; a
# second destroyer that won meanwhile has set `destroyed`: the existence error, as its `get_message_queue` would have raised.
"`message_queue_destroy(+Queue)`: destroy the queue and its messages (pl-thread.c)."
function pl_message_queue_destroy1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    q = get_message_queue(ld, A1)
    q === nothing && return FFALSE

    if q.type == QTYPE_THREAD
        release_message_queue(q)
        return PL_error(
            ld, "", 0, "is a thread-queue", ERR_PERMISSION, mk_sym(T, :destroy),
            mk_sym(T, :message_queue), A1
        ) ? FTRUE : FFALSE
    end

    gd = _query_gd(ld)
    key = sym_key(q.id::T)
    unlock(q.mutex)                                     # the lock order: L_THREAD before the queue's lock
    PL_LOCK(gd, L_THREAD)
    get(gd.message_queues, key, nothing) === q && delete!(gd.message_queues, key)  # deleteHTableWP(queueTable, q->id)
    PL_UNLOCK(gd, L_THREAD)
    lock(q.mutex)
    if q.destroyed                                      # a second destroyer won
        unlock(q.mutex)
        return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), A1) ? FTRUE : FFALSE
    end

    q.destroyed = true
    q.waiting > 0 && notify(q.cond_var; all = true)    # cv_broadcast(&q->cond_var)
    q.wait_for_drain > 0 && notify(q.drain_var; all = true)
    release_message_queue(q)
    return FTRUE
end

# PORT: pl-thread.c is_message_queue
# (PRED_IMPL("is_message_queue", 1, is_message_queue, 0))
"`is_message_queue(@Queue)`: whether `Queue` names a live queue (pl-thread.c)."
function pl_is_message_queue1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    id = PL_get_atom(ld, PL__t0)
    id === nothing && return FFALSE
    PL_LOCK(gd, L_THREAD)                                       # the table is a Dict (upstream: a lock-free table)
    q = get(gd.message_queues, sym_key(id), nothing)            # a blob: ref->queue, a name: queueTable
    live = q !== nothing && !q.destroyed
    PL_UNLOCK(gd, L_THREAD)
    return live ? FTRUE : FFALSE
end

# PORT: pl-thread.c message_queue_alias_property, message_queue_size_property, message_queue_max_size_property,
# message_queue_waiting_property
# DIVERGES: the four property functions are one function of the property's number (`qprop_list`, 1: alias, 2: size, 3: max_size,
# 4: waiting). QUIRK: a thread's queue has `id` 0 (not anonymous), so
# upstream's `PL_unify_atom(prop, 0)` succeeds and leaves the argument unbound: `message_queue_property(main, alias(_))` is true, and so
# here (`id === nothing` succeeds with nothing unified).
"Unify `prop` with the argument of property number `p` of the queue `q`: `alias(Name)`, `size(N)`, `max_size(N)` or `waiting(N)` (pl-thread.c)."
function message_queue_property_value(
    ld::PL_local_data{T}, q::message_queue{T}, p::Int, prop::term_t
)::Bool where {T}
    if p == 1                                           # message_queue_alias_property
        q.id === nothing && return true
        return !q.anonymous && PL_unify_atom(ld, prop, q.id)
    elseif p == 2                                       # message_queue_size_property
        return PL_unify_integer(ld, prop, length(q.messages))
    elseif p == 3                                       # message_queue_max_size_property
        return q.max_size > 0 && PL_unify_integer(ld, prop, q.max_size)
    end
    return q.waiting > 0 && PL_unify_integer(ld, prop, q.waiting)  # message_queue_waiting_property
end

# PORT: pl-thread.c advance_qstate
# DIVERGES: `state->p` is an index; the table enumerator `state->e` is the snapshot `queues` with its next index.
"Advance the enumeration of `message_queue_property/2` to the next property, then the next queue; false at the end (pl-thread.c)."
function advance_qstate!(state::qprop_enum)::Bool
    if state.enum_properties
        state.p += 1
        state.p <= length(_QUEUE_PROPERTIES) && return true
        state.p = 1                                     # state->p = qprop_list
    end
    state.enumerating && advance_qstate_table!(state) && return true    # state->e: the next queue
    return false
end

# ORIGINAL (QUEUES): `advanceTableEnum(state->e, NULL, &tv)`: the next queue of the snapshot as the current one; false at its end.
"Take the next queue of the enumeration's snapshot as the current one; false at its end."
function advance_qstate_table!(state::qprop_enum)::Bool
    state.next <= length(state.queues) || return false
    state.q = state.queues[state.next]
    state.next += 1
    return true
end

# PORT: pl-thread.c free_qstate
# DIVERGES: the record goes back to the pool (`freeForeignState`); it drops its references to the queues.
"Give the `message_queue_property/2` state at pool index `idx` back (pl-thread.c)."
function free_qstate!(pool::foreign_state_pool{qprop_enum{T}}, idx::Int)::Nothing where {T}
    state = pool.states[idx]
    empty!(state.queues)
    state.q = nothing
    free_foreign_state!(pool, idx)
    return nothing
end

# PORT: pl-thread.c message_property
# (PRED_IMPL("message_queue_property", 2, message_property, PL_FA_NONDETERMINISTIC), pl-thread.c:5964 at the pin; PRED_DEF flags `NDET|PL_FA_ISO`)
# DIVERGES: the state is a record of `ld.queue_enums` from the first call on, its pool index the
# `REDO_PTR` context; the table enumerator is a snapshot of the user queues in creation order (the thread queues are not in the table),
# taken under `L_THREAD` (the table is a Dict). With no queue ever made (`message_queue_serial == 0`: `queueTable` is NULL) an unbound
# `Queue` fails. A given queue is released at once, as upstream does (its FIXME: the properties are read unlocked).
"`message_queue_property(?Queue, ?Property)`: `alias(Name)`, `size(N)`, `max_size(N)` and `waiting(N)` of a queue, enumerating (pl-thread.c)."
function pl_message_queue_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    queue, property = PL__t0, PL__t0 + 1
    pool = ld.queue_enums
    idx = 0

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, queue)
            _query_gd(ld).message_queue_serial == 0 && return FFALSE    # !queueTable
            rc, p = get_prop_def(ld, property, :message_queue_property, _QUEUE_PROPERTIES)
            rc == -1 && return FFALSE
            idx = alloc_foreign_state!(pool)
            state = pool.states[idx]
            state.q = nothing
            state.next = 1
            state.enumerating = true                    # state->e = newTableEnumWP(queueTable)
            empty!(state.queues)
            gd = _query_gd(ld)
            PL_LOCK(gd, L_THREAD)
            append!(state.queues, values(gd.message_queues))
            PL_UNLOCK(gd, L_THREAD)
            sort!(state.queues; by = x -> x.serial)
            if rc == 1
                state.p = p
                state.enum_properties = false
            else
                state.p = 1                             # state->p = qprop_list
                state.enum_properties = true
            end
        else
            q = get_message_queue(ld, queue)
            q === nothing && return FFALSE
            release_message_queue(q)                    # FIXME upstream: we need some form of locking!
            rc, p = get_prop_def(ld, property, :message_queue_property, _QUEUE_PROPERTIES)
            rc == -1 && return FFALSE
            idx = alloc_foreign_state!(pool)
            state = pool.states[idx]
            state.q = q
            state.next = 1
            state.enumerating = false
            empty!(state.queues)
            if rc == 1
                state.p = p
                state.enum_properties = false
            else
                state.p = 1
                state.enum_properties = true
            end
        end
    elseif ctl == FRG_REDO
        idx = PL_foreign_context_address(PL__ctx)       # state = CTX_PTR
    else                                                # FRG_CUTTED
        free_qstate!(pool, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end
    state = pool.states[idx]

    if state.q === nothing                              # first time, enumerating queues
        if !advance_qstate_table!(state)
            free_qstate!(pool, idx)
            return FFALSE
        end
    end

    arg = PL_new_term_ref(ld)
    state.enum_properties || _PL_get_arg(ld, 1, property, arg)

    while true
        q = state.q::message_queue{T}
        if message_queue_property_value(ld, q, state.p, arg)
            if state.enum_properties
                tmp = _message_term(ld, _QUEUE_PROPERTIES[state.p], arg)
                if !PL_unify(ld, property, tmp)
                    free_qstate!(pool, idx)
                    return FFALSE
                end
            end
            if state.enumerating
                if !unify_queue(ld, queue, q)
                    free_qstate!(pool, idx)
                    return FFALSE
                end
            end

            advance_qstate!(state) && return PL_retry_address(idx)     # ForeignRedoPtr(state)

            free_qstate!(pool, idx)
            return FTRUE
        end

        if !advance_qstate!(state)
            free_qstate!(pool, idx)
            return FFALSE
        end
    end
end

# PORT: pl-thread.c message_queue_set
# (PRED_IMPL("message_queue_set", 2, message_queue_set, 0))
"`message_queue_set(+Queue, +Property)`: set `max_size(Size)` of a queue (pl-thread.c)."
function pl_message_queue_set2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    q = get_message_queue(ld, A1)
    q === nothing && return FFALSE

    rc = false
    na = PL_get_name_arity(ld, A2)
    if na !== nothing && na[2] == 1
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, A2, a)
        if sym_key(na[1]) == sym_key(mk_sym(T, :max_size))
            mx = PL_get_size_ex(ld, a)
            if mx !== nothing
                omax = q.max_size
                q.max_size = mx
                if mx > omax && q.wait_for_drain > 0     # Queue drained. wakeup writers
                    notify(q.drain_var)                 # cv_signal(&q->drain_var)
                end
                rc = true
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

# ── SENDING AND READING (pl-thread.c:4580-5470 and :6130-6210 at the pin) ──────────────────────────────────────────────────

# PORT: pl-thread.c queue_wait_type
# DIVERGES: two constants where upstream has a C enum (no `_enum_hash` entry needed).
"`queue_wait_type`: wait for a message (pl-thread.c)."
const QUEUE_WAIT_READ = 0
"`queue_wait_type`: wait for the queue to drain (pl-thread.c)."
const QUEUE_WAIT_DRAIN = 1

# PORT: pl-thread.c MSG_WAIT_INTR, MSG_WAIT_TIMEOUT, MSG_WAIT_DESTROYED
"`get_message`/`queue_message`: got a signal while waiting (pl-thread.c)."
const MSG_WAIT_INTR = -1
"`get_message`/`queue_message`: got a timeout while waiting (pl-thread.c)."
const MSG_WAIT_TIMEOUT = -2
"`get_message`/`queue_message`: the queue was destroyed while waiting (pl-thread.c)."
const MSG_WAIT_DESTROYED = -3

# PORT: pl-thread.h CV_READY, CV_MAYBE, CV_TIMEDOUT, CV_INTR
"`cv_timedwait`: was signalled (pl-thread.h)."
const CV_READY = 0
"`cv_timedwait`: might be signalled (pl-thread.h)."
const CV_MAYBE = 1
"`cv_timedwait`: timed out (pl-thread.h)."
const CV_TIMEDOUT = 2
"`cv_timedwait`: interrupted (pl-thread.h)."
const CV_INTR = 3

# PORT: pl-thread.c RETRY_BLOCK
# DIVERGES: the retry interval is a `Float64` of seconds where upstream passes a `struct timespec *`: 0.0 is upstream's NULL (the
# default, 0.25 s), `RETRY_BLOCK` (-1.0) its `(struct timespec *)1` (60 s); a value above 0 is the interval of `signals(F)`.
"`retry_every` of `cv_timedwait`: wait in slices of 60 s (`signals(false)`) (pl-thread.c)."
const RETRY_BLOCK = -1.0

# PORT: pl-thread.c cv_timedwait
# (the POSIX branch, pl-thread.c:4838-4888 at the pin)
# DIVERGES: Julia's `wait(::Threads.Condition)` takes no timeout, so `pthread_cond_timedwait` is a `Timer` that broadcasts on `cond` at
# `api_timeout` and a `wait(cond)`: the wait timed out iff the wall clock has reached `api_timeout` when it ends. The broadcast also wakes
# the other waiters of `cond` (a spurious wake: each rescans and waits again, as after upstream's `CV_MAYBE`). An `api_timeout` already
# past returns at once, without releasing `cond` (`pthread_cond_timedwait` with a past `abstime`). `deadline` is a `WallTime` (`Inf`:
# NULL). `is_signalled_unblocked()` is `is_signalled(ld)`: no blocked-signal mask until the signals step. The caller holds `cond`'s lock.
"Wait on `cond` (its lock held) until notified, `deadline` (a `WallTime`, `Inf`: none) or the next retry slice; a `CV_*` code (pl-thread.c)."
function cv_timedwait(
    ld::PL_local_data{T}, queue::message_queue{T}, cond::Threads.Condition, deadline::Float64, retry_every::Float64
)::Int where {T}
    retry = retry_every
    if retry_every == 0.0                               # !retry_every
        retry = 0.25
    elseif retry_every == RETRY_BLOCK
        retry = 60.0
    end

    while true
        now = WallTime()
        api_timeout = now + retry                       # get_current_timespec(&tmp_timeout); timespec_add(&tmp_timeout, retry_every)
        final = false
        if api_timeout >= deadline                      # deadline && timespec_cmp(&tmp_timeout, deadline) >= 0
            api_timeout = deadline
            final = true
        end

        timedout = true                                 # rc = pthread_cond_timedwait(cond, mutex, api_timeout)
        if api_timeout > now
            timer = Timer(api_timeout - now) do _
                lock(cond)
                try
                    notify(cond; all = true)
                finally
                    unlock(cond)
                end
            end
            try
                wait(cond)
            finally
                close(timer)
            end
            timedout = WallTime() >= api_timeout
        end

        if timedout                                     # case ETIMEDOUT
            is_signalled(ld) && return CV_INTR
            final && return CV_TIMEDOUT
            return CV_MAYBE
        end
        is_signalled(ld) && return CV_INTR              # case 0
        return CV_READY
    end
end

# PORT: pl-thread.c dispatch_cond_wait
# (swipl-devel 18168e62, src/pl-thread.c:4895-4916) Since THR-C2 `LD->thread.alert` names the queue and the condition the thread waits
# on, so that `alertThread` (src/pl-thread.jl) can wake it; both are cleared under L_ALERT after the wait.
"Wait on the queue's `cond_var` (`QUEUE_WAIT_READ`) or `drain_var` (`QUEUE_WAIT_DRAIN`); a `CV_*` code (pl-thread.c)."
function dispatch_cond_wait(
    ld::PL_local_data{T}, queue::message_queue{T}, wait::Int, deadline::Float64, retry_every::Float64
)::Int where {T}
    gd = _query_gd(ld)
    ld.thread_alert_queue = queue                                       # LD->thread.alert.obj.queue = queue
    ld.thread_alert_type = wait == QUEUE_WAIT_READ ? ALERT_QUEUE_RD : ALERT_QUEUE_WR
    rc = cv_timedwait(
        ld, queue, wait == QUEUE_WAIT_READ ? queue.cond_var : queue.drain_var, deadline, retry_every
    )
    PL_LOCK(gd, L_ALERT)
    ld.thread_alert_type = 0
    ld.thread_alert_queue = nothing
    PL_UNLOCK(gd, L_ALERT)
    return rc
end

# PORT: pl-thread.c timeout_options
# DIVERGES: `PL_scan_options` has no `OPT_DOUBLE` (src/os/pl-option.jl): `process_deadline_options` scans the list itself, for these three
# names. An option no name matches is ignored (the `unknown_option` flag is not read: swipl's default is `ignore`).
const _DEADLINE_OPTION_NAMES = (:timeout, :deadline, :signals)

# PORT: pl-thread.c process_deadline_options
# DIVERGES: returns `(ok, deadline, retry)` where upstream returns a Boolean and writes `*pts` and `*prs`: `deadline` is a `WallTime`
# (`Inf`: no deadline, upstream's NULL), `retry` the retry interval of `cv_timedwait` (0.0: NULL, `RETRY_BLOCK`, or the float of
# `signals(F)`). The wall clock is `WallTime`.
"Scan the options of thread_send_message/3 and thread_get_message/3: `(ok, deadline, retry)`, `ok` false to fail (pl-thread.c)."
function process_deadline_options(ld::PL_local_data{T}, options::term_t)::Tuple{Bool, Float64, Float64} where {T}
    tmo = Inf
    dlo = Inf
    sigo = 0
    av = PL_new_term_refs(ld, 4)
    head, tmp, val, list = av + 0, av + 1, av + 2, av + 3
    PL_put_term(ld, list, options)
    count = 0
    while PL_get_list(ld, list, head, list)
        if count == 1000
            if !is_acyclic_cells(ld, -(list + 1))
                PL_error(ld, ERR_TYPE, mk_sym(T, :list), options)
                return (false, Inf, 0.0)
            end
        end
        count += 1

        na = PL_get_name_arity(ld, head)
        name = mk_nil(T)
        itemerror = na === nothing
        if !itemerror
            name, arity = na
            if sym_key(name) == sym_key(mk_sym(T, :(=))) && arity == 2
                _PL_get_arg(ld, 1, head, tmp)
                a = PL_get_atom(ld, tmp)
                if a === nothing
                    itemerror = true
                else
                    name = a
                    _PL_get_arg(ld, 2, head, val)
                end
            elseif arity == 1
                _PL_get_arg(ld, 1, head, val)
            elseif arity == 0
                PL_put_atom(ld, val, mk_sym(T, :true))              # a bare name is `true`: a type error for the two floats
            else
                itemerror = true
            end
        end
        if itemerror
            PL_error(ld, ERR_TYPE, mk_sym(T, :option), head)
            return (false, Inf, 0.0)
        end

        k = sym_key(name)
        if k == sym_key(mk_sym(T, :timeout)) || k == sym_key(mk_sym(T, :deadline))
            d = PL_get_float_ex(ld, val)
            d === nothing && return (false, Inf, 0.0)
            if k == sym_key(mk_sym(T, :timeout))
                tmo = d
            else
                dlo = d
            end
        elseif k == sym_key(mk_sym(T, :signals))
            sigo = PL_copy_term_ref(ld, val)                # can't reuse anymore
        end
    end
    PL_get_nil_ex(ld, list) || return (false, Inf, 0.0)

    retry = 0.0                                         # *prs = NULL
    if sigo != 0
        sigb = PL_get_bool(ld, sigo)
        if sigb !== nothing
            retry = sigb ? 0.0 : RETRY_BLOCK
        else
            sigf = PL_get_float(ld, sigo)
            if !(sigf !== nothing && sigf > 0.0)
                PL_domain_error(ld, "signal_option", sigo)
                return (false, Inf, 0.0)
            end
            retry = sigf                                # timespec_set_dbl(rs, sigf)
        end
    end

    now = WallTime()                                    # get_current_timespec(&now)

    dlop = Inf
    if dlo != Inf
        dlo < now && return (false, Inf, 0.0)           # deadline in the past: FAIL
        dlop = dlo
    end

    if tmo != Inf                                       # as if the deadline was set to now + timeout
        if tmo > 0.0
            timeout = now + tmo
            if dlop == Inf || timeout < dlop
                dlop = timeout
            end
        elseif tmo == 0.0
            dlop = now                                  # scan once
        else
            return (false, Inf, 0.0)                    # negative timeout: FAIL
        end
    end
    return (true, dlop, retry)
end

# PORT: pl-thread.c queue_message
# DIVERGES: the message goes to the tail of `messages`, its sequence id to `sequence_ids` (upstream: the linked list); true is 1.
# `is_signalled_unblocked()` is `is_signalled(ld)`; the `!LD` exit is left out (a Julia task always has its local data).
"Add the record `msgp` to `queue` (its lock held), waiting while the queue is full: 1, or a `MSG_WAIT_*` code (pl-thread.c)."
function queue_message!(
    ld::PL_local_data{T}, queue::message_queue{T}, msgp::record{T}, deadline::Float64, retry::Float64
)::Int where {T}
    if queue.max_size > 0 && length(queue.messages) >= queue.max_size
        queue.wait_for_drain += 1
        while length(queue.messages) >= queue.max_size
            rc = dispatch_cond_wait(ld, queue, QUEUE_WAIT_DRAIN, deadline, retry)
            if rc == CV_INTR
                if is_signalled(ld)                     # thread-signal
                    queue.wait_for_drain -= 1
                    return MSG_WAIT_INTR
                end
            elseif rc == CV_TIMEDOUT
                queue.wait_for_drain -= 1
                return MSG_WAIT_TIMEOUT
            end                                         # CV_READY, CV_MAYBE
            if queue.destroyed
                queue.wait_for_drain -= 1
                return MSG_WAIT_DESTROYED
            end
        end
        queue.wait_for_drain -= 1
    end

    queue.sequence_next += UInt64(1)                    # msgp->sequence_id = ++queue->sequence_next
    push!(queue.messages, msgp)
    push!(queue.sequence_ids, queue.sequence_next)

    if queue.waiting > 0
        if queue.waiting > queue.waiting_var && queue.waiting > 1
            notify(queue.cond_var; all = true)          # cv_broadcast(&queue->cond_var)
        else
            notify(queue.cond_var)                      # cv_signal(&queue->cond_var)
        end
    end
    return 1
end

# PORT: pl-thread.c wait_queue_message
"Queue `msg` on `q` (its lock held), handling a signal and a destroyed queue; whether it was queued (pl-thread.c)."
function wait_queue_message(
    ld::PL_local_data{T}, qterm::term_t, q::message_queue{T}, msg::record{T}, deadline::Float64, retry::Float64
)::Bool where {T}
    while true
        rc = queue_message!(ld, q, msg, deadline, retry)
        if rc == MSG_WAIT_INTR
            PL_handle_signals(ld) >= 0 && continue
            return false
        elseif rc == MSG_WAIT_DESTROYED
            qterm != 0 && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), qterm)
            return false
        elseif rc == MSG_WAIT_TIMEOUT
            return false
        end
        return true
    end
end

# PORT: pl-thread.c thread_send_message
# DIVERGES: the queue is released in a `finally` (a Julia exception leaves through it too). The message is recorded before the queue is
# looked up, as upstream's `create_thread_message` is; a record that is not queued is dropped with its last reference.
"Send the term `msgterm` to the queue `queue` (a queue, thread name or id), waiting while it is full until `deadline` (pl-thread.c)."
function thread_send_message(
    ld::PL_local_data{T}, queue::term_t, msgterm::term_t, deadline::Float64, retry::Float64
)::Bool where {T}
    msg = PL_record(ld, msgterm)                        # create_thread_message
    q = get_message_queue(ld, queue)
    q === nothing && return false
    try
        return wait_queue_message(ld, queue, q, msg, deadline, retry)
    finally
        release_message_queue(q)
    end
end

# PORT: pl-thread.c thread_send_message
# (PRED_IMPL("thread_send_message", 2, thread_send_message, PL_FA_ISO))
"`thread_send_message(+QueueOrThreadId, +Term)`: add a copy of `Term` to the queue (pl-thread.c)."
function pl_thread_send_message2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return thread_send_message(ld, PL__t0, PL__t0 + 1, Inf, 0.0) ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_send_message
# (PRED_IMPL("thread_send_message", 3, thread_send_message, 0); PRED_DEF flags 0 too, pl-thread.c:8912; the boot image's foreign row has iso 0)
"`thread_send_message(+QueueOrThreadId, +Term, +Options)`: as thread_send_message/2 with `timeout`, `deadline` and `signals` options (pl-thread.c)."
function pl_thread_send_message3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ok, deadline, retry = process_deadline_options(ld, PL__t0 + 2)
    ok || return FFALSE
    return thread_send_message(ld, PL__t0, PL__t0 + 1, deadline, retry) ? FTRUE : FFALSE
end

# PORT: pl-thread.c get_message
# DIVERGES: the messages are scanned by index, in arrival order, their sequence ids in `sequence_ids`; no `key` fast search (the kernel
# keeps no index key of a record); no `gc_mutex` and no `markAtomsRecord` (no atom GC). The foreign frame is discarded on the
# `MSG_WAIT_DESTROYED` exit too (upstream leaves it to the caller's frame). True is 1, false 0. `is_signalled_unblocked()` is
# `is_signalled(ld)`; the `!LD` exit is left out.
"Take the first message of `queue` (its lock held) that unifies with `msg`, waiting until `deadline`: 1, 0 or a `MSG_WAIT_*` code (pl-thread.c)."
function get_message!(
    ld::PL_local_data{T}, queue::message_queue{T}, msg::term_t, deadline::Float64, retry::Float64
)::Int where {T}
    isvar = PL_is_variable(ld, msg) ? 1 : 0
    fid = PL_open_foreign_frame(ld)
    seen = UInt64(0)

    while true
        if queue.destroyed
            PL_discard_foreign_frame(ld, fid)
            return MSG_WAIT_DESTROYED
        end

        i = 1
        while i <= length(queue.messages)
            if queue.sequence_ids[i] < seen             # already seen
                i += 1
                continue
            end
            seen = queue.sequence_ids[i]

            tmp = PL_new_term_ref(ld)
            if !PL_recorded(ld, queue.messages[i], tmp)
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
                deleteat!(queue.messages, i)            # the message leaves the queue
                deleteat!(queue.sequence_ids, i)
                if queue.wait_for_drain > 0             # Queue drained. wakeup writers
                    notify(queue.drain_var)             # cv_signal(&queue->drain_var)
                end
                PL_close_foreign_frame(ld, fid)
                return 1
            elseif ld.exception_term != 0
                PL_close_foreign_frame(ld, fid)
                return 0
            end

            PL_rewind_foreign_frame(ld, fid)
            i += 1
        end

        queue.waiting += 1
        queue.waiting_var += isvar
        rc = dispatch_cond_wait(ld, queue, QUEUE_WAIT_READ, deadline, retry)
        if rc == CV_INTR
            if is_signalled(ld)                         # thread-signal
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
        end                                             # CV_READY, CV_MAYBE
        queue.waiting -= 1
        queue.waiting_var -= isvar
    end
end

# PORT: pl-thread.c thread_get_message
# DIVERGES: the queue is released in a `finally` (a Julia exception leaves through it too).
"Take the first message of the queue `queue` names that unifies with `msg`, waiting until `deadline` (pl-thread.c)."
function thread_get_message(
    ld::PL_local_data{T}, queue::term_t, msg::term_t, deadline::Float64, retry::Float64
)::Bool where {T}
    while true
        q = get_message_queue(ld, queue)
        q === nothing && return false

        rc = try
            get_message!(ld, q, msg, deadline, retry)
        finally
            release_message_queue(q)
        end

        if rc == MSG_WAIT_INTR
            PL_handle_signals(ld) >= 0 && continue
            return false
        elseif rc == MSG_WAIT_DESTROYED
            return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :message_queue), queue)
        elseif rc == MSG_WAIT_TIMEOUT
            return false
        end
        return rc != 0
    end
end

# PORT: pl-thread.c thread_get_message
# (PRED_IMPL("thread_get_message", 1, thread_get_message, PL_FA_ISO))
# DIVERGES: the thread's queue is found in `gd.thread_queues` under `L_THREAD` (upstream: `LD->thread.messages`); its lock is released in a
# `finally`. Upstream returns `rc`, so a nonzero code succeeds (a thread's own queue is destroyed only when the thread is freed).
"`thread_get_message(?Term)`: take the first message of the calling thread's queue that unifies with `Term` (pl-thread.c)."
function pl_thread_get_message1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    q = _thread_queue(gd, PL_thread_self(ld))           # LD->thread.messages
    PL_UNLOCK(gd, L_THREAD)
    rc = 0
    while true
        lock(q.mutex)                                   # simpleMutexLock(&LD->thread.messages.mutex)
        rc = try
            get_message!(ld, q, PL__t0, Inf, 0.0)
        finally
            unlock(q.mutex)
        end

        if rc == MSG_WAIT_INTR
            PL_handle_signals(ld) >= 0 && continue
            rc = 0
        end
        break
    end
    return rc != 0 ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_get_message
# (PRED_IMPL("thread_get_message", 2, thread_get_message, 0); PRED_DEF flags `PL_FA_ISO`)
"`thread_get_message(+Queue, ?Term)`: take the first message of `Queue` that unifies with `Term` (pl-thread.c)."
function pl_thread_get_message2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return thread_get_message(ld, PL__t0, PL__t0 + 1, Inf, 0.0) ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_get_message
# (PRED_IMPL("thread_get_message", 3, thread_get_message, 0); PRED_DEF flags `PL_FA_ISO`)
"`thread_get_message(+Queue, ?Term, +Options)`: as thread_get_message/2 with `timeout`, `deadline` and `signals` options (pl-thread.c)."
function pl_thread_get_message3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ok, deadline, retry = process_deadline_options(ld, PL__t0 + 2)
    ok || return FFALSE
    return thread_get_message(ld, PL__t0, PL__t0 + 1, deadline, retry) ? FTRUE : FFALSE
end

# PORT: pl-thread.c peek_message
# DIVERGES: the foreign frame is closed or discarded on every exit; no `key` (see the file header).
"Whether a message of `queue` unifies with `msg`, which stays in the queue (pl-thread.c)."
function peek_message(
    ld::PL_local_data{T}, queue::message_queue{T}, msg::term_t
)::Bool where {T}
    tmp = PL_new_term_ref(ld)
    fid = PL_open_foreign_frame(ld)
    for rec in queue.messages
        if !PL_recorded(ld, rec, tmp)
            PL_discard_foreign_frame(ld, fid)
            return raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        end
        if PL_unify(ld, msg, tmp)
            PL_close_foreign_frame(ld, fid)
            return true
        elseif ld.exception_term != 0
            PL_close_foreign_frame(ld, fid)
            return false
        end
        PL_rewind_foreign_frame(ld, fid)
    end
    PL_discard_foreign_frame(ld, fid)
    return false
end

# PORT: pl-thread.c thread_peek_message_1
# (PRED_IMPL("thread_peek_message", 1, thread_peek_message_1, PL_FA_ISO))
"`thread_peek_message(?Term)`: whether a message of the calling thread's queue unifies with `Term`, which stays (pl-thread.c)."
function pl_thread_peek_message1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_THREAD)
    q = _thread_queue(gd, PL_thread_self(ld))           # LD->thread.messages
    PL_UNLOCK(gd, L_THREAD)
    lock(q.mutex)                                       # simpleMutexLock(&LD->thread.messages.mutex)
    rc = peek_message(ld, q, PL__t0)
    unlock(q.mutex)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c thread_peek_message_2
# (PRED_IMPL("thread_peek_message", 2, thread_peek_message_2, 0); PRED_DEF flags `PL_FA_ISO`)
"`thread_peek_message(+Queue, ?Term)`: whether a message of `Queue` unifies with `Term`, which stays (pl-thread.c)."
function pl_thread_peek_message2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    q = get_message_queue(ld, PL__t0)
    q === nothing && return FFALSE
    rc = peek_message(ld, q, PL__t0 + 1)
    release_message_queue(q)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-thread.c BeginPredDefs as PL_predicates_from_queue (the message queue entries of pl-thread.c's table, pl-thread.c:8870-8893)
# (message_queue_create/1, message_queue_set/2, is_message_queue/1 and thread_send_message/3 flags 0, the others `PL_FA_ISO`, message_queue_property/2
# `NDET|PL_FA_ISO`)
# DIVERGES: the entries sit in a table of this file, between mutex and wrap, not in `PL_predicates_from_thread`.
"The registration table of the message queue predicates."
const PL_predicates_from_queue = (
    PL_extension("message_queue_create", 1, pl_message_queue_create1_va, PL_FA_VARARGS),
    PL_extension("message_queue_create", 2, pl_message_queue_create2_va, PL_FA_VARARGS),
    PL_extension("message_queue_destroy", 1, pl_message_queue_destroy1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension(
        "message_queue_property", 2, pl_message_queue_property2_va,
        PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension("message_queue_set", 2, pl_message_queue_set2_va, PL_FA_VARARGS),
    PL_extension("is_message_queue", 1, pl_is_message_queue1_va, PL_FA_VARARGS),
    PL_extension("thread_send_message", 2, pl_thread_send_message2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("thread_send_message", 3, pl_thread_send_message3_va, PL_FA_VARARGS),
    PL_extension("thread_get_message", 1, pl_thread_get_message1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("thread_get_message", 2, pl_thread_get_message2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("thread_get_message", 3, pl_thread_get_message3_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("thread_peek_message", 1, pl_thread_peek_message1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("thread_peek_message", 2, pl_thread_peek_message2_va, PL_FA_ISO | PL_FA_VARARGS)
)
