# UPSTREAM: swipl-devel src/pl-mutex.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-thread.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2017-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# PORTED FROM pl-mutex.c (THR-T12, R4 (a)): the user mutexes, `with_mutex/2` in its `O_PLMT` form (pl-mutex.c:758-777: it
# creates and locks the mutex around the call), and the implementations of the mutex predicates (`mutex_create/1,2`, `mutex_destroy/1`,
# `mutex_lock/1`, `mutex_trylock/1`, `mutex_unlock/1`, `mutex_unlock_all/0`), written as Julia functions named as upstream's
# `PRED_IMPL`s (`mutex_lock(ld, A1)`, ...). Their `_va` wrappers and the `PRED_DEF` table `PL_predicates_from_mutex` are at the end of
# this file (THR-T13), with `mutex_property/2` and its helpers.
#
# LOCKING: a mutex is held by a thread: `owner` is the holder's id (`PL_thread_self(ld)`), `count` its lock count, and the system
# lock `mutex` (a `sys_mutex`, upstream's `pthread_mutex_t`) is held while `owner != 0`. A lock of a mutex another thread holds
# waits for it in slices of 250 ms, handling the signals between them (`pthread_mutex_timedlock`), as upstream. A thread that
# ends releases the mutexes it holds (`unlock_mutexes_of_thread`, SYNC: 10.1.21). The table (`gd.thread.mutex_table`, a `Table`) is changed under `L_UMUTEX`.
# An anonymous mutex is a blob of type `mutex` (`PL_BLOB_UNIQUE`) whose payload is the mutex's number in `gd.thread.mutex_refs`
# (upstream: the pointer). Atom references are counted (`PL_register_atom`/`PL_unregister_atom`); the atom GC
# frees the blob nothing holds, and the mutex with it: `release_mutexref`, the `release` slot of `PL_blob_t`
# (MUTEX1: `write_mutexref`, `release_mutexref`, `save_mutexref`, `load_mutexref` and `initMutexRef` are the blob type's slots and registration below).

# ORIGINAL (design R4 (a)): the `pthread_mutex_t` of `pl_mutex`: a flag `locked` guarded by the condition `cond` (its own lock), on which a waiter for the held lock waits: a pthread mutex
# has no owning task while a `ReentrantLock` does, and an engine may lock in one task and unlock in another (design R4 (a)).
"The system lock of a user mutex (upstream `pthread_mutex_t`): `locked`, guarded by `cond`, on which a waiter for it waits."
mutable struct sys_mutex
    const cond::Threads.Condition                   # guards `locked`; waiters of a held lock wait on it
    locked::Bool                                    # the lock is held
end
"A new, unlocked system lock (`pthread_mutex_init(&m->mutex, NULL)`)."
sys_mutex() = sys_mutex(Threads.Condition(), false)

# PORT: pl-thread.h pl_mutex
# (pl-thread.h:229-238 at the pin)
# DIVERGES: `mutex` is a `sys_mutex`. `id` is the atom (a term of type `T`) the mutex is known by: a name, or the `mutex` blob of an
# anonymous one; `serial` is the mutex's number in `gd.thread.mutex_refs` (the value of the table, the payload of the blob).
"A user mutex (pl-thread.h `struct pl_mutex`): its system lock, its lock count and owner, its identifier and its flags."
mutable struct pl_mutex{T} <: AbstractUserMutex
    const mutex::sys_mutex                          # the system mutex
    count::Int                                      # lock count
    users::Int                                      # # get_mutex() without put_mutex() (SYNC: 10.1.21 c6b1ae7d6)
    owner::Int                                      # integer id of the owner (0: none)
    id::T                                           # id of the mutex
    const serial::Int                               # number in gd.thread.mutex_refs
    const anonymous::Bool                           # <mutex>(0x...)
    destroyed::Bool                                 # mutex is destroyed
    auto_destroy::Bool                              # asked to destroy
    initialized::Bool                               # the system mutex is initialised
end

# ORIGINAL: the payload of an anonymous mutex's blob (upstream: the 8 bytes of a `mutexref`, the mutex pointer), as `_mqref_bytes`.
"The 8 bytes of a mutex blob: the mutex's number in `gd.thread.mutex_refs`, little-endian."
_mutexref_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))

# ORIGINAL: upstream's `PL_blob_data(aref, NULL, NULL)` of a mutex blob, read as the payload `_mutexref_bytes` made: the mutex's number
# in `gd.thread.mutex_refs`, which stands where `ref->mutex` (the pointer) is.
"The number in `gd.thread.mutex_refs` of the mutex the blob atom `aref` holds."
_mutexref_serial(gd::PL_global_data, aref::word)::Int =
    Int(reinterpret(Int64, atomValue(gd.atoms, aref).name[1:8])[1])

# ORIGINAL: the text of `%p` for the mutex of a blob: upstream prints the pointer, here the mutex's number as a pointer value
# (`0x` and lower-case hexadecimal, as glibc's `%p`).
"The text `%p` gives for the mutex number `serial`."
_mutexref_ptr(serial::Int)::String = "0x" * string(serial; base=16)

# PORT: pl-mutex.c write_mutexref
# (pl-mutex.c:60-67 at the pin; the `write` slot of `mutex_blob`, called by `writeAtom`, src/pl-write.jl)
# DIVERGES: the local data is an argument and the pointer printed by `%p` is the mutex's number (`_mutexref_ptr`). The text is raw
# (`Sfprintf`), with no token break before it, as upstream.
"The `write` hook of the mutex blob: `<mutex>(0x...)` on `s` (pl-mutex.c)."
function write_mutexref(ld::PL_local_data, s::IOSTREAM, aref::word, flags::Int)::Bool
    serial = _mutexref_serial(_query_gd(ld), aref)
    Sfputs("<mutex>(" * _mutexref_ptr(serial) * ")", s)     # Sfprintf(s, "<mutex>(%p)", ref->mutex)
    return true
end

# PORT: pl-mutex.c release_mutexref
# (pl-mutex.c:70-101 at the pin; the `release` slot of `mutex_blob`)
# DIVERGES: the local data is an argument (`GET_LD`); `DEBUG(MSG_MUTEX_GC, ...)` is left out; `pthread_mutex_unlock` is
# `sys_mutex_unlock` and `pthread_mutex_destroy` marks the system lock uninitialised (`destroy_mutex`); the `Sdprintf` is collected on
# the local data's messages (`_qlf_Sdprintf!`), with the mutex's number for `%p` and the thread's number for `%d`. A slot of `mutex_refs`
# that is empty (the record was released) answers true: upstream reads freed memory there.
# Its only caller is the atom GC (`pl_garbage_collect_atoms`, `_agc_may_free`), for an atom nothing holds any more.
"The `release` hook of the mutex blob: delete the mutex from the table, unlock it when the calling thread holds it, free its record (pl-mutex.c)."
function release_mutexref(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    serial = _mutexref_serial(gd, aref)
    m = ts.mutex_refs[serial]::Union{Nothing, pl_mutex{T}}  # ref->mutex

    if m !== nothing                                        # if ( (m=ref->mutex) )
        if !m.destroyed
            deleteHTable(ts.mutex_table::MutexTable, sym_key(m.id))     # deleteHTableWP(GD->thread.mutexTable, m->id)
        end

        if m.owner != 0
            _qlf_Sdprintf!(                                 # Sdprintf("WARNING: <mutex>(%p) garbage collected while owned by thread %d\n", m, m->owner)
                ld,
                string(
                    "WARNING: <mutex>(", _mutexref_ptr(serial), ") garbage collected ",
                    "while owned by thread ", m.owner, "\n"
                )
            )

            if m.owner == PL_thread_self(ld)
                sys_mutex_unlock(m.mutex)                   # pthread_mutex_unlock(&m->mutex)
            else
                return true
            end
        end

        if m.initialized
            m.initialized = false                           # pthread_mutex_destroy(&m->mutex)
        end
        unalloc_mutex(gd, m)
    end

    return true
end

# PORT: pl-mutex.c save_mutexref
# (pl-mutex.c:104-110 at the pin; the `save` slot of `mutex_blob`)
# DIVERGES: the local data is an argument (`PL_warning` reports through `warning`, src/pl-init.jl, which needs the database and the
# local data) and the mutex's number stands for the `%p` pointer. No qlf writer calls it yet (no code yet).
"The `save` hook of the mutex blob: a warning that a reference to a mutex cannot be saved; false (pl-mutex.c)."
function save_mutexref(ld::PL_local_data, aref::word, fd::IOSTREAM)::Bool
    gd = _query_gd(ld)
    serial = _mutexref_serial(gd, aref)
    return warning(
        gd, ld, "Cannot save reference to <mutex>(" * _mutexref_ptr(serial) * ")"
    )   # PL_warning(...)
end

# PORT: pl-mutex.c load_mutexref
# (pl-mutex.c:113-118 at the pin; the `load` slot of `mutex_blob`)
# DIVERGES: the local data is an argument (`PL_new_atom` is `lookupAtom` of the database's atom table); the atom is its word. No qlf
# reader calls it yet (no code yet).
"The `load` hook of the mutex blob: the text atom `<saved-mutex-ref>` (pl-mutex.c)."
function load_mutexref(ld::PL_local_data, fd::IOSTREAM)::word
    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-mutex-ref>")))   # PL_new_atom("<saved-mutex-ref>")
end

# PORT: pl-mutex.c mutex_blob
# DIVERGES: the slots are `release`, `write`, `save` and `load` of `PL_blob_t` (src/SWI-Prolog.jl), `compare`, `acquire` and
# `write_ex` are `NULL` there as in upstream's initialiser; `PL_BLOB_MAGIC` is the Julia type.
"The blob type of an anonymous mutex (pl-mutex.c `mutex_blob`): unique by payload, named `mutex`, with its four hooks."
const mutex_blob = PL_blob_t(
    PL_BLOB_UNIQUE,
    "mutex",
    release_mutexref,
    nothing,
    write_mutexref,
    nothing,
    save_mutexref,
    load_mutexref
)

# PORT: pl-mutex.c initMutexRef
# (pl-mutex.c:134-138 at the pin; called by `initMutexes`)
# DIVERGES: the database's atom table is the argument; `mutex_blob.atom_name = ATOM_mutex` is the name atom given to the registration
# (`PL_register_blob_type`, whose registration lives in the database, `blob_registration`). Since MUTEX1 the type is registered when
# `initMutexes` runs (the database's construction, `initPrologThreads!`), where THR-T12 left it to `lookupBlob`'s first use at an
# anonymous mutex; `lookupBlob` finds it registered. Since MUTEX3 `setupProlog` calls it first, before `do_init_atoms!` and
# `initDBRef!` (upstream: initPrologThreads is the first call of do_init_atoms, pl-atom.c:2070), so the call of `initMutexes`
# later finds the type registered and does nothing.
"Register the blob type of the user mutexes in `atoms`, its name atom the built-in `mutex` (pl-mutex.c)."
function initMutexRef(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, mutex_blob, builtin_atom("mutex"))   # mutex_blob.atom_name = ATOM_mutex; PL_register_blob_type(&mutex_blob)
    return nothing
end

# PORT: pl-mutex.c unalloc_mutex
# DIVERGES: the memory is the garbage collector's; the slot of the mutex in `mutex_refs` is emptied (the table value and the blob payload
# find nothing there afterwards).
"Release the record of `m`: its slot in `gd.thread.mutex_refs` is emptied (pl-mutex.c)."
function unalloc_mutex(gd::PL_global_data, m::pl_mutex)::Nothing
    gd.thread.mutex_refs[m.serial] = nothing           # freeHeap(m, sizeof(*m))
    return nothing
end

# PORT: pl-mutex.c destroy_mutex
# DIVERGES: `pthread_mutex_destroy` has nothing to do.
"Mark the system mutex of `m` uninitialised and release a named mutex's record (pl-mutex.c)."
function destroy_mutex(gd::PL_global_data, m::pl_mutex)::Nothing
    if m.initialized
        m.initialized = false
    end
    if !m.anonymous
        unalloc_mutex(gd, m)
    end
    return nothing
end

# PORT: pl-mutex.c unalloc_mutex_symbol
# DIVERGES: the table passes the mutex's number; the mutex is found in `refs`, handed to `unalloc_mutex` (its slot emptied).
"The `free_symbol` hook of the mutex table: release the record of the mutex the number `value` names (pl-mutex.c `unalloc_mutex_symbol`)."
function unalloc_mutex_symbol(
    refs::module_blocks{Union{Nothing, AbstractUserMutex}}, value::UInt64
)::Nothing
    if refs[Int(value)] !== nothing
        refs[Int(value)] = nothing                   # unalloc_mutex(val2ptr(value))
    end
    return nothing
end

# The call method of `MutexFreeHook`: the table passes the mutex's number to `unalloc_mutex_symbol`.
function (h::MutexFreeHook{T})(name::UInt64, value::UInt64)::Nothing where {T}
    return unalloc_mutex_symbol(h.refs, value)
end

# PORT: pl-mutex.c initMutexes
# (pl-mutex.c:745-751 at the pin; called from `initPrologThreads`, pl-thread.c:1050)
# DIVERGES: the hook is fixed when the table is made (`newHTable(16, nothing, MutexFreeHook{T}(refs))`, see `Table`).
"Make the mutex table of the database `gd` (pl-mutex.c)."
function initMutexes(gd::PL_global_data{T})::Nothing where {T}
    ts = gd.thread
    ts.mutex_table = newHTable(16, nothing, MutexFreeHook{T}(ts.mutex_refs))   # GD->thread.mutexTable = newHTableWP(16); free_symbol = ...
    initMutexRef(gd.atoms)                              # initMutexRef()
    return nothing
end

# PORT: pl-mutex.c unify_mutex
"Unify `t` with the identifier of the mutex `m`: its name or its blob (pl-mutex.c)."
function unify_mutex(ld::PL_local_data{T}, t::term_t, m::pl_mutex{T})::Bool where {T}
    return PL_unify_atom(ld, t, m.id)
end

# PORT: pl-mutex.c mutexCreate
# DIVERGES: the mutex is the result (upstream's NULL for "no memory" cannot happen); the table value is the mutex's number in `mutex_refs`;
# an anonymous mutex's atom gives its lookup reference back (to be reclaimed), a name is registered when the built-in atoms exist.
"Make a mutex named `name` (`nothing`: an anonymous mutex, a blob) and enter it in the table (pl-mutex.c)."
function mutexCreate(ld::PL_local_data{T}, name::Union{Nothing, T})::pl_mutex{T} where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    serial = registry_add!(ts.mutex_refs, nothing)      # reserve the number (upstream: the pointer of `m`)
    anonymous = name === nothing                        # name == NULL_ATOM
    if anonymous
        bytes = _mutexref_bytes(serial)
        w, _ = lookupBlob(gd.atoms, bytes, length(bytes), mutex_blob, nothing, ld)   # lookupBlob(&ref, sizeof(ref), &mutex_blob, &new)
        id = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
    else
        id = name::T                                    # m->id = name
    end
    m = pl_mutex{T}(sys_mutex(), 0, 0, 0, id, serial, anonymous, false, false, true)   # pthread_mutex_init; m->initialized = true
    ts.mutex_refs[serial] = m
    addNewHTable(ld, ts.mutex_table::MutexTable{T}, sym_key(id), UInt64(serial))   # addNewHTableWP(GD->thread.mutexTable, m->id, m)
    if anonymous
        PL_unregister_atom(gd.atoms, blob_handle(id), ld)          # reclaim on GC
    elseif gd.atoms.builtin != 0
        _registered_atom_word!(gd.atoms, gd.atom_symbols, id, ld)  # PL_register_atom(m->id); try_really_destroy_mutex unregisters
    end
    return m
end

# PORT: pl-mutex.c unlocked_pl_mutex_create
# DIVERGES: the mutex is `nothing` where upstream returns NULL. The caller holds `L_UMUTEX`, as upstream's do. After a failed
# unification the mutex stays in the table with its record released, as upstream's `destroy_mutex` leaves it.
"Create the mutex the term `mutex` names (a variable: an anonymous one) and unify it with `mutex`; `nothing` after an error (pl-mutex.c)."
function unlocked_pl_mutex_create(
    ld::PL_local_data{T}, mutex::term_t
)::Union{Nothing, pl_mutex{T}} where {T}
    gd = _query_gd(ld)
    name = PL_get_atom(ld, mutex)
    id::Union{Nothing, T} = nothing
    if name !== nothing
        mt = gd.thread.mutex_table::MutexTable{T}
        if lookupHTable(mt, sym_key(name)) != NULL_VALUE                       # lookupHTableWP(GD->thread.mutexTable, name)
            PL_error(
                ld, "mutex_create", 1, "", ERR_PERMISSION, mk_sym(T, :create),
                mk_sym(T, :mutex), mutex
            )
            return nothing
        end
        id = name
    elseif PL_is_variable(ld, mutex)
        id = nothing
    else
        PL_error(ld, "mutex_create", 1, "", ERR_TYPE, mk_sym(T, :mutex), mutex)
        return nothing
    end

    m = mutexCreate(ld, id)
    if !unify_mutex(ld, mutex, m)
        destroy_mutex(gd, m)
        return nothing
    end
    return m
end

# PORT: pl-mutex.c mutex_create1 as mutex_create1
# (PRED_IMPL("mutex_create", 1, mutex_create1, 0); the body only: the `_va` wrapper and the PRED_DEF are THR-T13's)
"The body of `mutex_create(?MutexId)`: create a mutex named by `MutexId`, or an anonymous one when it is unbound (pl-mutex.c)."
function mutex_create1(ld::PL_local_data, A1::term_t)::Bool
    gd = _query_gd(ld)
    PL_LOCK(gd, L_UMUTEX)
    rval = try
        unlocked_pl_mutex_create(ld, A1) !== nothing
    finally
        PL_UNLOCK(gd, L_UMUTEX)
    end
    return rval
end

# PORT: pl-mutex.c mutex_options as mutex_options
"The option table of mutex_create/2: `alias(Atom)` (pl-mutex.c)."
const mutex_options = (PL_option_t(:alias, OPT_ATOM),)

# PORT: pl-mutex.c mutex_create2 as mutex_create2
# (PRED_IMPL("mutex_create", 2, mutex_create2, 0); the body only)
"The body of `mutex_create(-MutexId, +Options)`: as mutex_create/1, `alias(Name)` giving the name (pl-mutex.c)."
function mutex_create2(ld::PL_local_data{T}, A1::term_t, A2::term_t)::Bool where {T}
    vals = PL_scan_options(ld, A2, 0, "mutex_option", mutex_options)
    vals === nothing && return false
    alias = vals[1]::Union{Nothing, T}

    if alias !== nothing
        if !PL_unify_atom(ld, A1, alias)
            return PL_error(ld, "mutex_create", 2, "", ERR_UNINSTANTIATION, 1, A1)
        end
    end

    gd = _query_gd(ld)
    PL_LOCK(gd, L_UMUTEX)
    rval = try
        unlocked_pl_mutex_create(ld, A1) !== nothing
    finally
        PL_UNLOCK(gd, L_UMUTEX)
    end
    return rval
end

# PORT: pl-mutex.c get_mutex
# SYNC: 10.1.21 c6b1ae7d6
# DIVERGES: the mutex (or `nothing`, with the error raised) is the result where upstream writes `*mutex`; the blob's payload is the mutex's
# number in `mutex_refs` (upstream: the pointer); a record released by `unalloc_mutex` answers `nothing` without an error, as a freed
# pointer would be undefined. `isTextAtom` is `pl-incl.jl`'s.
"The mutex the term `t` names, creating it when `create`; `nothing` after raising `type_error` or `existence_error` (pl-mutex.c)."
function get_mutex(
    ld::PL_local_data{T}, t::term_t, create::Bool
)::Union{Nothing, pl_mutex{T}} where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    id::Union{Nothing, T} = nothing
    m::Union{Nothing, pl_mutex{T}} = nothing
    is_ref = false
    serial = 0
    missing_ = false

    name = PL_get_atom(ld, t)
    if name !== nothing
        if is_blob(name) && atomValue(gd.atoms, blob_handle(name)).type === mutex_blob
            at = atomValue(gd.atoms, blob_handle(name))
            serial = Int(reinterpret(Int64, at.name[1:8])[1])
            is_ref = true
        elseif isTextAtom(name)
            id = name
        end
    end

    if !is_ref && id === nothing
        PL_error(ld, ERR_TYPE, mk_sym(T, :mutex), t)
        return nothing
    end

    PL_LOCK(gd, L_UMUTEX)
    try
        if is_ref
            m = ts.mutex_refs[serial]::Union{Nothing, pl_mutex{T}}    # m = ref->mutex
        else
            mt = ts.mutex_table
            v = mt === nothing ? NULL_VALUE : lookupHTable(mt, sym_key(id::T))    # lookupHTableWP(GD->thread.mutexTable, id)
            if v != NULL_VALUE
                m = ts.mutex_refs[Int(v)]::Union{Nothing, pl_mutex{T}}
            elseif create
                m = unlocked_pl_mutex_create(ld, t)
            else
                missing_ = true
            end
        end

        # out:
        if m !== nothing && !m.destroyed
            m.users += 1                              # see put_mutex
            return m
        end
    finally
        PL_UNLOCK(gd, L_UMUTEX)
    end
    if missing_ || m !== nothing
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :mutex), t)
    end

    return nothing
end

# PORT: pl-mutex.c put_mutex
# SYNC: 10.1.21 c6b1ae7d6
# DIVERGES: the local data is an argument.
"""
Give back the mutex `m` of a successful `get_mutex` (pl-mutex.c): called once for each. A mutex is only destroyed when no thread
is using it; `mutex_destroy/1` on a mutex in use sets `auto_destroy`, and the last user destroys it.
"""
function put_mutex(ld::PL_local_data{T}, m::pl_mutex{T})::Nothing where {T}
    gd = _query_gd(ld)
    PL_LOCK(gd, L_UMUTEX)
    try
        m.users -= 1
        if m.users == 0 && m.auto_destroy
            try_really_destroy_mutex(ld, m)
        end
    finally
        PL_UNLOCK(gd, L_UMUTEX)
    end
    return nothing
end

# ORIGINAL (design R4 (a)):
# (the call `pthread_mutex_timedlock(&m->mutex, &deadline)` of `PL_mutex_lock`)
# Wait on the condition while the lock is held, until `deadline` (a `get_current_timespec()` value). Julia's `wait(::Threads.Condition)`
# takes no timeout, so a `Timer` notifies the condition at the deadline, as `cv_timedwait` does.
"Take the system lock `sm`, waiting for it until `deadline`; true when taken, false at the deadline (`ETIMEDOUT`)."
function sys_mutex_timedlock(sm::sys_mutex, deadline::Float64)::Bool
    taken = true
    lock(sm.cond)
    try
        while sm.locked
            now = get_current_timespec()
            if timespec_cmp(now, deadline) >= 0                  # ETIMEDOUT
                taken = false
                break
            end
            timer = Timer(timespec_diff(deadline, now)) do _
                lock(sm.cond)
                try
                    notify(sm.cond; all=true)
                finally
                    unlock(sm.cond)
                end
            end
            try
                wait(sm.cond)
            finally
                _timer_stop(timer)
            end
        end
        taken && (sm.locked = true)
    finally
        unlock(sm.cond)
    end
    return taken                                            # one exit after the `finally` (an early `return` inside it drew JET's convert(Bool, Nothing))
end

# ORIGINAL (design R4 (a)): `simpleMutexLock(&z->lock)` of a lock one task may take and another give back (pl-zip.c `zown`).
"Take the system lock `sm`, waiting for it as long as it is held."
function sys_mutex_lock(sm::sys_mutex)::Nothing
    lock(sm.cond)
    try
        while sm.locked
            wait(sm.cond)
        end
        sm.locked = true
    finally
        unlock(sm.cond)
    end
    return nothing
end

# ORIGINAL (design R4 (a)):
# (the call `pthread_mutex_trylock(&m->mutex)` of `PL_mutex_trylock`: 0 when taken, EBUSY when held)
"Take the system lock `sm` when it is free; whether it was taken."
function sys_mutex_trylock(sm::sys_mutex)::Bool
    lock(sm.cond)
    try
        sm.locked && return false                       # EBUSY
        sm.locked = true
        return true
    finally
        unlock(sm.cond)
    end
end

# ORIGINAL (design R4 (a)):
# (the call `pthread_mutex_unlock(&m->mutex)`)
"Release the system lock `sm` and wake one thread waiting for it."
function sys_mutex_unlock(sm::sys_mutex)::Nothing
    lock(sm.cond)
    try
        sm.locked = false
        notify(sm.cond; all=false)
    finally
        unlock(sm.cond)
    end
    return nothing
end

# PORT: pl-mutex.c PL_mutex_lock
# (pl-mutex.c:346-377 at the pin, the `HAVE_PTHREAD_MUTEX_TIMEDLOCK` branch)
# DIVERGES: the local data is an argument (`PL_thread_self()` and `PL_handle_signals()` read `GET_LD`); the system lock is a `sys_mutex`
# (`sys_mutex_timedlock`); the `assert(rc == 0)` has no return code to check.
"Lock `m` for the calling thread: one more for its owner, else wait for the system lock in 250 ms slices, handling signals (pl-mutex.c)."
function PL_mutex_lock(ld::PL_local_data, m::pl_mutex)::Bool
    self = PL_thread_self(ld)

    if self == m.owner
        m.count += 1
    else
        while true
            deadline = timespec_add(get_current_timespec(), 0.25)   # get_current_timespec(&deadline); deadline.tv_nsec += 250000000; carry
            if !sys_mutex_timedlock(m.mutex, deadline)              # rc == ETIMEDOUT
                if PL_handle_signals(ld) < 0
                    return false
                end
            else
                break
            end
        end
        m.count = 1
        m.owner = self
    end

    return true
end

# PORT: pl-mutex.c mutex_lock as mutex_lock
# SYNC: 10.1.21 c6b1ae7d6
# (PRED_IMPL("mutex_lock", 1, mutex_lock, 0); the body only)
"The body of `mutex_lock(+MutexId)`: lock the mutex, creating it when it is not yet made (pl-mutex.c)."
function mutex_lock(ld::PL_local_data, A1::term_t)::Bool
    m = get_mutex(ld, A1, true)
    m === nothing && return false
    rc = PL_mutex_lock(ld, m)
    put_mutex(ld, m)
    return rc
end

# PORT: pl-mutex.c PL_mutex_trylock
# (pl-mutex.c:392-408 at the pin)
# DIVERGES: the local data is an argument (`PL_thread_self()`); the system lock is a `sys_mutex` (`sys_mutex_trylock`).
"Lock `m` for the calling thread when no other thread holds it; whether it did (pl-mutex.c)."
function PL_mutex_trylock(ld::PL_local_data, m::pl_mutex)::Bool
    self = PL_thread_self(ld)

    if self == m.owner
        m.count += 1
    elseif sys_mutex_trylock(m.mutex)                   # (rc = pthread_mutex_trylock(&m->mutex)) == 0
        m.count = 1
        m.owner = self
    else
        return false                                    # rc == EBUSY
    end

    return true
end

# PORT: pl-mutex.c mutex_trylock as mutex_trylock
# SYNC: 10.1.21 c6b1ae7d6
# (PRED_IMPL("mutex_trylock", 1, mutex_trylock, 0); the body only)
"The body of `mutex_trylock(+MutexId)`: lock the mutex when no other thread holds it (pl-mutex.c)."
function mutex_trylock(ld::PL_local_data, A1::term_t)::Bool
    m = get_mutex(ld, A1, true)
    m === nothing && return false
    rc = PL_mutex_trylock(ld, m)
    put_mutex(ld, m)
    return rc
end

# PORT: pl-mutex.c PL_mutex_unlock
# (pl-mutex.c:422-435 at the pin)
# DIVERGES: the local data is an argument (`PL_thread_self()`); the system lock is a `sys_mutex` (`sys_mutex_unlock`).
"Unlock `m` once for its owner, the calling thread; false when the calling thread is not the owner (pl-mutex.c)."
function PL_mutex_unlock(ld::PL_local_data, m::pl_mutex)::Bool
    self = PL_thread_self(ld)

    if self == m.owner
        m.count -= 1
        if m.count == 0
            m.owner = 0
            sys_mutex_unlock(m.mutex)
        end
        return true
    end

    return false
end

# PORT: pl-mutex.c mutex_unlock as mutex_unlock
# SYNC: 10.1.21 c6b1ae7d6
# (PRED_IMPL("mutex_unlock", 1, mutex_unlock, 0); the body only. Upstream's note: the error message is not thread-safe, the owner may
# change between the failed unlock and the test)
"The body of `mutex_unlock(+MutexId)`: unlock the mutex once; a `permission_error` when the calling thread does not hold it (pl-mutex.c)."
function mutex_unlock(ld::PL_local_data{T}, A1::term_t)::Bool where {T}
    m = get_mutex(ld, A1, false)
    m === nothing && return false

    if PL_mutex_unlock(ld, m)
        put_mutex(ld, m)                              # may destroy if auto_destroy
        return true
    else
        msg = m.owner != 0 ? "not owner" : "not locked"

        put_mutex(ld, m)
        return PL_error(
            ld, "mutex_unlock", 1, msg, ERR_PERMISSION, mk_sym(T, :unlock),
            mk_sym(T, :mutex), A1
        )
    end
end

# PORT: pl-mutex.c unlock_mutexes_of_thread
# SYNC: 10.1.21 99eec999d
# DIVERGES: the local data is an argument; `e` walks the table in the order of its map, the enumerator is `newTableEnum`'s.
"""
Release every mutex the calling thread holds, whatever its count (pl-mutex.c). Upstream calls it on thread exit too, such that a
mutex held by a terminated thread is not considered to be owned by a new thread that reuses its id.
"""
function unlock_mutexes_of_thread(ld::PL_local_data{T})::Nothing where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    tid = PL_thread_self(ld)

    mt = ts.mutex_table
    mt === nothing && return nothing

    PL_LOCK(gd, L_UMUTEX)                             # mutexes cannot be destroyed
    try
        e = newTableEnum(mt)
        while true
            found, _, tv = advanceTableEnum(e)
            found || break
            m = ts.mutex_refs[Int(tv)]::Union{Nothing, pl_mutex{T}}
            m === nothing && continue

            if m.owner == tid
                m.count = 0
                m.owner = 0
                sys_mutex_unlock(m.mutex)
            end
        end
        freeTableEnum(e)
    finally
        PL_UNLOCK(gd, L_UMUTEX)
    end
    return nothing
end

# PORT: pl-mutex.c mutex_unlock_all as mutex_unlock_all
# SYNC: 10.1.21 99eec999d
# (PRED_IMPL("mutex_unlock_all", 0, mutex_unlock_all, 0); the body only)
"The body of `mutex_unlock_all/0`: release every mutex the calling thread holds (pl-mutex.c)."
function mutex_unlock_all(ld::PL_local_data{T})::Bool where {T}
    unlock_mutexes_of_thread(ld)
    return true
end

# PORT: pl-mutex.c try_really_destroy_mutex
# SYNC: 10.1.21 c6b1ae7d6
# (pl-mutex.c:495-515 at the pin; the caller holds `L_UMUTEX`)
# DIVERGES: the local data is an argument.
"Destroy `m` when the calling thread can lock it and holds it once; whether it was destroyed (pl-mutex.c)."
function try_really_destroy_mutex(ld::PL_local_data{T}, m::pl_mutex{T})::Bool where {T}
    if m.destroyed || m.users > 0
        return false                                  # see put_mutex
    end
    if PL_mutex_trylock(ld, m)
        if m.count == 1
            gd = _query_gd(ld)

            m.destroyed = true
            deleteHTable(gd.thread.mutex_table::MutexTable{T}, sym_key(m.id))   # deleteHTableWP(GD->thread.mutexTable, m->id)
            if !m.anonymous
                PL_unregister_atom(
                    gd.atoms, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, m.id), ld
                )
            end
            m.count = 0
            m.owner = 0
            sys_mutex_unlock(m.mutex)
            destroy_mutex(gd, m)
            return true
        else
            PL_mutex_unlock(ld, m)
        end
    end

    return false
end

# PORT: pl-mutex.c mutex_destroy as mutex_destroy
# SYNC: 10.1.21 c6b1ae7d6
# (PRED_IMPL("mutex_destroy", 1, mutex_destroy, 0); the body only)
"The body of `mutex_destroy(+MutexId)`: destroy the mutex now, or at its last unlock when it is held (pl-mutex.c)."
function mutex_destroy(ld::PL_local_data, A1::term_t)::Bool
    m = get_mutex(ld, A1, false)
    m === nothing && return false

    gd = _query_gd(ld)
    PL_LOCK(gd, L_UMUTEX)
    try
        m.users -= 1                                      # our get_mutex
        if !try_really_destroy_mutex(ld, m)
            m.auto_destroy = true
        end
    finally
        PL_UNLOCK(gd, L_UMUTEX)
    end

    return true
end

# PORT: pl-mutex.c pl_with_mutex
# SYNC: 10.1.21 c6b1ae7d6
# (FRG("with_mutex", 2, pl_with_mutex, META|ISO), pl-ext.c:187; pl-mutex.c:758-777 at the pin: the `O_PLMT` branch)
# DIVERGES: `NULL` for the module is `0`, as pl-pro.jl's `sig_atomic/1`; the local data is an argument.
"`with_mutex(+Mutex, :Goal)`: run `Goal` as once/1 while holding `Mutex`, creating it when it is not yet made (pl-mutex.c)."
function pl_with_mutex(
    ld::PL_local_data{T}, mutex::term_t, goal::term_t
)::foreign_t where {T}
    m = get_mutex(ld, mutex, true)
    m === nothing && return FFALSE
    if !PL_mutex_lock(ld, m)
        put_mutex(ld, m)
        return FFALSE
    end
    rval = callProlog(_query_gd(ld), ld, 0, goal, PL_Q_PASS_EXCEPTION)
    PL_mutex_unlock(ld, m)
    put_mutex(ld, m)                                  # may destroy if auto_destroy

    return rval ? FTRUE : FFALSE
end

# ── THR-T13 (R4 (a), second half): the `_va` wrappers and the registration table of pl-mutex.c ──

# PORT: pl-mutex.c mutex_create as pl_mutex_create1_va
# (PRED_DEF("mutex_create", 1, mutex_create1, 0))
# DIVERGES: the variable-argument wrapper (`PL_FA_VARARGS`) of the kernel's convention: the first argument term is `PL__t0`, the body is
# `mutex_create1` above, the answer is `FTRUE` or `FFALSE`.
"`mutex_create(?MutexId)`: the wrapper of `mutex_create1` (pl-mutex.c)."
function pl_mutex_create1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return mutex_create1(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-mutex.c mutex_create as pl_mutex_create2_va
# (PRED_DEF("mutex_create", 2, mutex_create2, PL_FA_ISO))
"`mutex_create(-MutexId, +Options)`: the wrapper of `mutex_create2` (pl-mutex.c)."
function pl_mutex_create2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return mutex_create2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-mutex.c mutex_destroy as pl_mutex_destroy1_va
# (PRED_DEF("mutex_destroy", 1, mutex_destroy, PL_FA_ISO))
"`mutex_destroy(+MutexId)`: the wrapper of `mutex_destroy` (pl-mutex.c)."
function pl_mutex_destroy1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return mutex_destroy(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-mutex.c mutex_lock as pl_mutex_lock1_va
# (PRED_DEF("mutex_lock", 1, mutex_lock, PL_FA_ISO))
"`mutex_lock(+MutexId)`: the wrapper of `mutex_lock` (pl-mutex.c)."
function pl_mutex_lock1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return mutex_lock(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-mutex.c mutex_trylock as pl_mutex_trylock1_va
# (PRED_DEF("mutex_trylock", 1, mutex_trylock, PL_FA_ISO))
"`mutex_trylock(+MutexId)`: the wrapper of `mutex_trylock` (pl-mutex.c)."
function pl_mutex_trylock1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return mutex_trylock(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-mutex.c mutex_unlock as pl_mutex_unlock1_va
# (PRED_DEF("mutex_unlock", 1, mutex_unlock, PL_FA_ISO))
"`mutex_unlock(+MutexId)`: the wrapper of `mutex_unlock` (pl-mutex.c)."
function pl_mutex_unlock1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return mutex_unlock(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-mutex.c mutex_unlock_all as pl_mutex_unlock_all0_va
# (PRED_DEF("mutex_unlock_all", 0, mutex_unlock_all, 0))
"`mutex_unlock_all`: the wrapper of `mutex_unlock_all` (pl-mutex.c)."
function pl_mutex_unlock_all0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return mutex_unlock_all(ld) ? FTRUE : FFALSE
end

# ── mutex_property/2 (pl-mutex.c:538-745) ──

# PORT: pl-mutex.c unify_mutex_owner
# DIVERGES: a thread whose record was freed (a slot of `infos` that is `nothing`) is unified with its integer id, the answer
# `unify_thread_id` gives where no alias is known; upstream reads `GD->thread.threads[owner]`, whose record stays.
"Unify `t` with the identifier of the thread `owner`, or `[]` for 0 (pl-mutex.c)."
function unify_mutex_owner(ld::PL_local_data{T}, t::term_t, owner::Int)::Bool where {T}
    if owner != 0
        ts = _query_gd(ld).thread
        info = (owner >= 1 && owner <= length(ts.infos)) ? ts.infos[owner] : nothing
        info === nothing && return PL_unify_integer(ld, t, owner)
        return unify_thread_id(ld, t, info)
    end
    return PL_unify_nil(ld, t)
end

# PORT: pl-mutex.c mutex_alias_property
"`mutex_property(Mutex, alias(Name))`: the name of a mutex that is not anonymous (pl-mutex.c)."
function mutex_alias_property(
    ld::PL_local_data{T}, m::pl_mutex{T}, prop::term_t
)::Bool where {T}
    if !m.anonymous
        return PL_unify_atom(ld, prop, m.id)
    end
    return false
end

# PORT: pl-mutex.c mutex_status_property
# DIVERGES: the owner and the count are read first, as upstream; `PL_unify_term(prop, PL_FUNCTOR, FUNCTOR_locked2, PL_TERM, owner_term,
# PL_INT, count)` is `PL_unify_functor` and the two arguments; `owner_term` is the first of them.
"`mutex_property(Mutex, status(Status))`: `unlocked`, or `locked(Owner, Count)` (pl-mutex.c)."
function mutex_status_property(
    ld::PL_local_data{T}, m::pl_mutex{T}, prop::term_t
)::Bool where {T}
    if m.owner != 0
        owner = m.owner
        count = m.count
        PL_unify_functor(ld, prop, mk_sym(T, :locked), 2) || return false
        owner_term = PL_new_term_ref(ld)
        count_term = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, prop, owner_term)
        _PL_get_arg(ld, 2, prop, count_term)
        return PL_unify_integer(ld, count_term, count) &&
               unify_mutex_owner(ld, owner_term, owner)
    else
        return PL_unify_atom(ld, prop, mk_sym(T, :unlocked))
    end
end

# PORT: pl-mutex.c mprop_list
# DIVERGES: the names of the functors (arity 1 each, FUNCTOR_alias1 and FUNCTOR_status1); the function of entry `i` is called
# through `_mprop_call`.
"The properties of a mutex, in upstream's order (pl-mutex.c `mprop_list`)."
const mprop_list = (:alias, :status)

# ORIGINAL: the call `LDFUNCP(*state->p->function)(state->m, arg)` on the function number `fn` of `mprop_list`.
"Run the property function number `fn` of `mprop_list` on the mutex `m` and the argument `arg`."
function _mprop_call(
    ld::PL_local_data{T}, fn::Int, m::pl_mutex{T}, arg::term_t
)::Bool where {T}
    fn == 1 && return mutex_alias_property(ld, m, arg)
    return mutex_status_property(ld, m, arg)
end

# ORIGINAL: the state of `mutex_property/2` (upstream `mprop_enum`) as one `Int`: `x` is the number of the mutex
# in `mutex_refs` (0: none yet), `e` (the mutexes are enumerated) and `ep` (the properties are enumerated) are 0 or 1, `p` is the
# property index 1..2.
"Encode the state of `mutex_property/2`."
_mpenc(x::Int, e::Int, ep::Int, p::Int)::Int = (((x * 2 + e) * 2 + ep) * 8) + p

# ORIGINAL: the inverse of `_mpenc`: `(x, e, ep, p)`.
"Decode the state of `mutex_property/2`."
function _mpdec(c::Int)::NTuple{4, Int}
    p = c & 7
    c >>= 3
    ep = c & 1
    c >>= 1
    e = c & 1
    c >>= 1
    return (c, e, ep, p)
end

# ORIGINAL: `advanceTableEnum(state->e, NULL, &tv)` over the mutex table: the number of the next live mutex after `x`.
# DIVERGES: the mutexes come in the order of their creation (upstream: the order of the table's buckets, which no answer relies on); a
# mutex is live when the table maps its id to its number (a destroyed one was deleted from the table, a name made again has a new number).
# Pinned in test/core_lang/test_s13ruled2_wb.jl.
"The number of the first mutex after number `x` that is in the mutex table, or 0."
function _next_mutex(ts::thread_state{T}, x::Int)::Int where {T}
    mt = ts.mutex_table
    mt === nothing && return 0
    refs = ts.mutex_refs
    for s in (x + 1):length(refs)
        r = refs[s]
        if r !== nothing
            m = r::pl_mutex{T}
            if !m.destroyed && lookupHTable(mt, sym_key(m.id)) == UInt64(s)
                return s
            end
        end
    end
    return 0
end

# PORT: pl-mutex.c next_enum_mutex
# SYNC: 10.1.21 c6b1ae7d6
# DIVERGES: `x` is `state->m` as its number (0: none) and the result the next one's, 0 where upstream answers false with
# `state->m` NULL; the table walk is `_next_mutex`.
"""
The next mutex after number `x` of the mutex table, claimed as `get_mutex` does, such that it is not destroyed while its
properties are read; the claim on `x` is given back (pl-mutex.c).
"""
function next_enum_mutex(ld::PL_local_data{T}, x::Int)::Int where {T}
    gd = _query_gd(ld)
    ts = gd.thread
    x == 0 || put_mutex(ld, ts.mutex_refs[x]::pl_mutex{T})

    while true
        x = _next_mutex(ts, x)
        x == 0 && return 0
        found = false

        PL_LOCK(gd, L_UMUTEX)
        try
            r = ts.mutex_refs[x]
            if r !== nothing
                m = r::pl_mutex{T}
                mt = ts.mutex_table::MutexTable{T}
                if lookupHTable(mt, sym_key(m.id)) == UInt64(x) && !m.destroyed
                    m.users += 1
                    found = true
                end
            end
        finally
            PL_UNLOCK(gd, L_UMUTEX)
        end

        found && return x
    end
end

# PORT: pl-mutex.c advance_mstate
# SYNC: 10.1.21 c6b1ae7d6
# DIVERGES: the state is `(x, e, ep, p)`, see `_mpenc`; returns `(more, x, p)`, `x` 0 when the last mutex was given back.
"Step the state of `mutex_property/2` to the next property, then to the next mutex (pl-mutex.c)."
function advance_mstate(
    ld::PL_local_data{T}, x::Int, e::Int, ep::Int, p::Int
)::Tuple{Bool, Int, Int} where {T}
    if ep != 0
        p += 1
        if p <= length(mprop_list)
            return (true, x, p)
        end
        p = 1
    end
    if e != 0
        x = next_enum_mutex(ld, x)
        return (x != 0, x, p)
    end
    return (false, x, p)
end

# PORT: pl-mutex.c done_mstate
# SYNC: 10.1.21 c6b1ae7d6
# DIVERGES: the state is the `Int` of `_mpenc` (a value held by the foreign context, not a record): `x` is `state->m` as its number, there
# is no enumerator for `freeTableEnum(state->e)` (`e` is a flag, see `_next_mutex`) and no memory for `freeForeignState`, so upstream's
# argument `allocated` is not taken.
"Release the state of `mutex_property/2`: the claim on its mutex number `x` (0: none) is given back (pl-mutex.c)."
function done_mstate(ld::PL_local_data{T}, x::Int)::Nothing where {T}
    if x != 0
        put_mutex(ld, _query_gd(ld).thread.mutex_refs[x]::pl_mutex{T})
    end
    return nothing
end

# PORT: pl-mutex.c free_mstate
# (`#define free_mstate(state) done_mstate(state, true)`)
"Release the state `state` (`_mpenc`) the choice point of `mutex_property/2` holds (pl-mutex.c)."
free_mstate(ld::PL_local_data, state::Int)::Nothing = done_mstate(ld, _mpdec(state)[1])

# PORT: pl-mutex.c mutex_property as pl_mutex_property2_va
# SYNC: 10.1.21 c6b1ae7d6
# (PRED_IMPL("mutex_property", 2, mutex_property, PL_FA_NONDETERMINISTIC), pl-mutex.c:622-735)
# DIVERGES: the retry state is an `Int` (`_mpenc`), as message_queue_property/2's (src/pl-thread.jl): there is no foreign state to free
# and no table enumerator; the claim on the mutex of the state is given back as upstream does. For a mutex given as the first argument the state names it by its number in
# `mutex_refs`; `get_mutex(..., false)` raises `existence_error(mutex, M)` for an unknown mutex, as upstream. The control flow is upstream's.
"`mutex_property(?Mutex, ?Property)`, non-deterministic: `alias(Name)` and `status(Status)` of one mutex or of every mutex (pl-mutex.c)."
function pl_mutex_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = _query_gd(ld).thread
    mutex = PL__t0
    property = PL__t0 + 1
    ctl = PL_foreign_control(PL__ctx)
    x = 0
    e = 0
    ep = 0
    p = 1

    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, mutex)
            st, pidx = get_prop_def(ld, property, :mutex_property, mprop_list)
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
            m0 = get_mutex(ld, mutex, false)
            m0 === nothing && return FFALSE
            st, pidx = get_prop_def(ld, property, :mutex_property, mprop_list)
            if st == 1
                p = pidx
            elseif st == 0
                p = 1
                ep = 1
            else
                return FFALSE
            end
            x = m0.serial
        end
    elseif ctl == FRG_REDO
        x, e, ep, p = _mpdec(PL_foreign_context(PL__ctx))
    elseif ctl == FRG_CUTTED
        free_mstate(ld, PL_foreign_context(PL__ctx))     # state = CTX_PTR; free_mstate(state)
        return FTRUE
    else
        return FFALSE
    end

    # enumerate:
    if x == 0                                                    # first time, enumerating mutexes
        x = next_enum_mutex(ld, 0)
        x == 0 && return FFALSE                                  # done_mstate(state, ...)
    end

    m = ts.mutex_refs[x]::pl_mutex{T}                            # claimed: its record stays

    a1 = PL_new_term_ref(ld)
    if ep == 0
        _PL_get_arg(ld, 1, property, a1)
    end

    while true
        if _mprop_call(ld, p, m, a1)
            if ep != 0
                if !PL_unify_functor(ld, property, mk_sym(T, mprop_list[p]), 1)
                    done_mstate(ld, x)                           # error:
                    return FFALSE
                end
                a = PL_new_term_ref(ld)
                _PL_get_arg(ld, 1, property, a)                  # PL_unify_term(property, PL_FUNCTOR, f, PL_TERM, arg)
                if !PL_unify(ld, a, a1)
                    done_mstate(ld, x)                           # error:
                    return FFALSE
                end
            end
            if e != 0 && !unify_mutex(ld, mutex, m)
                done_mstate(ld, x)                               # error:
                return FFALSE
            end

            more, x, p = advance_mstate(ld, x, e, ep, p)
            if more
                return PL_retry(_mpenc(x, e, ep, p))             # ForeignRedoPtr(state)
            end
            done_mstate(ld, x)
            return FTRUE
        end

        more, x, p = advance_mstate(ld, x, e, ep, p)
        if !more                                                 # error:
            done_mstate(ld, x)
            return FFALSE
        end
        m = ts.mutex_refs[x]::pl_mutex{T}
    end
end

# PORT: pl-mutex.c BeginPredDefs as PL_predicates_from_mutex
# (pl-mutex.c:780-800 at the pin: the `O_PLMT` entries; `mutex_property/2` is `NDET|PL_FA_ISO`)
# DIVERGES: every entry takes the variable-argument convention (`PL_FA_VARARGS`), as `PL_predicates_from_thread`; registered after
# tabling and before zip, upstream's place in `initBuildIns` (pl-ext.c:481-483).
"pl-mutex.c's registration table (`BeginPredDefs(mutex)`): mutex_create/1,2, mutex_destroy/1, mutex_lock/1, mutex_trylock/1, mutex_unlock/1, mutex_unlock_all/0, mutex_property/2."
const PL_predicates_from_mutex = (
    PL_extension("mutex_create", 1, pl_mutex_create1_va, PL_FA_VARARGS),
    PL_extension("mutex_create", 2, pl_mutex_create2_va, PL_FA_VARARGS | PL_FA_ISO),
    PL_extension("mutex_destroy", 1, pl_mutex_destroy1_va, PL_FA_VARARGS | PL_FA_ISO),
    PL_extension("mutex_lock", 1, pl_mutex_lock1_va, PL_FA_VARARGS | PL_FA_ISO),
    PL_extension("mutex_trylock", 1, pl_mutex_trylock1_va, PL_FA_VARARGS | PL_FA_ISO),
    PL_extension("mutex_unlock", 1, pl_mutex_unlock1_va, PL_FA_VARARGS | PL_FA_ISO),
    PL_extension("mutex_unlock_all", 0, pl_mutex_unlock_all0_va, PL_FA_VARARGS),
    PL_extension(
        "mutex_property",
        2,
        pl_mutex_property2_va,
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC | PL_FA_ISO
    )
)
