# UPSTREAM: swipl-devel packages/clib/time.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# S13CTIME (packages/clib/time.c at swipl-devel packages/clib 1bf95202fc6b): the foreign half of library(time):
# alarm/3,4, alarm_at/3,4, remove_alarm/1, uninstall_alarm/1, install_alarm/1,2, remove_alarm_notrace/1,
# current_alarms/5, time_debug/1. Loaded by the static-extension route (src/pl-load.jl); time.pl is copied.
#
# DIVERGENCES (all of this file):
#   (1) upstream's POSIX branch only (the `__WINDOWS__` branches are not carried). No code: `gettimeofday` (`_MSC_VER`: the C library
#       has none; `time()` is Julia's on every system) and `print_trace` (`BACKTRACE`, called by a DEBUG message only);
#   (2) every predicate is varargs `(ld, t0, ac, ctx)`, as files.jl's; the database is reached from `ld`;
#   (3) the scheduler thread is a thread of the system, as in the C, made by `uv_thread_create`: Julia adopts it. A task would run only
#       when a Julia thread is free and a `Timer` only when the event loop turns, and a long walk over a term gives neither
#       (tests/signals/test_bomb.pl). `pthread_cond_timedwait` is `uv_cond_timedwait`, called so that the collector need not wait for it;
#   (4) `PL_on_halt` takes a C function: `install_time` registers nothing, `PL_cleanup` (src/pl-init.jl) calls
#       `cleanup` itself in its `CLN_FOREIGN` stage.

# PORT: time.c EV_MAGIC
const EV_MAGIC = 1920299187                             # Random magic number
# PORT: time.c EV_DONE
const EV_DONE = 0x0001                                  # Handled this one
# PORT: time.c EV_REMOVE
const EV_REMOVE = 0x0002                                # Automatically remove
# PORT: time.c EV_FIRED
const EV_FIRED = 0x0004                                 # Windows: got this one
# PORT: time.c EV_NOINSTALL
const EV_NOINSTALL = 0x0008                             # Only allocate; do not install
# PORT: time.c EV_REMOVED
const EV_REMOVED = 0x0010                               # Removed; waiting for AGC

# ORIGINAL (S13CTIME): the two answers of `insertEvent` and `installEvent` that are not TRUE (clib.h `ERR_*`).
"`ERR_PERMISSION`: already installed."
const CLIB_TIME_PERMISSION = 2
"`ERR_EXISTENCE`: the alarm was removed."
const CLIB_TIME_EXISTENCE = 3

# PORT: time.c acquire_alarm_symbol
# DIVERGES: the event is the argument (upstream: `PL_blob_data` of the atom is the event itself; here the blob holds its
# number and `lookupBlob`'s caller hands the event over).
"The `acquire` hook of the alarm blob: the event holds its symbol."
function acquire_alarm_symbol(ev::clib_event, symbol::word)::Nothing
    ev.symbol = symbol
    return nothing
end

# PORT: time.c release_alarm_symbol
# DIVERGES: `free(ev)` empties the event's place in the schedule's table; one that `allocEvent` gave up has none.
"The `release` hook of the alarm blob: the place of a removed alarm is emptied; true."
function release_alarm_symbol(ld::PL_local_data, aref::word)::Bool
    gd = _query_gd(ld)
    s = gd.time_schedule
    serial = _alarm_serial(gd, aref)
    @lock s.events_lock begin
        ev = s.events[serial]
        if ev !== nothing && (ev.flags & EV_REMOVED) != 0
            ev.magic = 0
            s.events[serial] = nothing                  # free(ev)
        end
    end
    return true
end

# ORIGINAL (S13CTIME): `PL_blob_data(symbol, NULL, NULL)` of an alarm blob, read as the number it holds.
"The number of the alarm the blob atom `aref` holds."
_alarm_serial(gd::PL_global_data, aref::word)::Int =
    Int(reinterpret(Int64, atomValue(gd.atoms, aref).name[1:8])[1])

# PORT: time.c compare_alarm_symbols
# DIVERGES: the order of the numbers, upstream's order of the addresses.
"The `compare` hook of the alarm blob."
function compare_alarm_symbols(ld::PL_local_data, a::word, b::word)::Int
    gd = _query_gd(ld)
    eva = _alarm_serial(gd, a)
    evb = _alarm_serial(gd, b)
    return if eva > evb
        1
    elseif eva < evb
        -1
    else
        0
    end
end

# PORT: time.c write_alarm_symbol
# DIVERGES: `%p` prints the alarm's number.
"The `write` hook of the alarm blob: `<alarm>(0x...)`."
function write_alarm_symbol(ld::PL_local_data, s::IOSTREAM, aref::word, flags::Int)::Bool
    serial = _alarm_serial(_query_gd(ld), aref)
    Sfputs("<alarm>(0x" * string(serial; base=16) * ")", s)
    return true
end

# PORT: time.c alarm_blob
# DIVERGES: the blob holds the event's number (`PL_BLOB_UNIQUE`), upstream the struct itself (`PL_BLOB_NOCOPY`).
"The blob type of an alarm identifier."
const alarm_blob = PL_blob_t(
    PL_BLOB_UNIQUE, "alarm", release_alarm_symbol, compare_alarm_symbols,
    write_alarm_symbol,
    acquire_alarm_symbol, nothing, nothing
)

# PORT: time.c allocEvent
# DIVERGES: the memory is Julia's (no `ERR_ERRNO`); the atom is made, then unified.
"A new event, unified with the variable `id`, that holds a reference on its blob until it is removed; `nothing` after an error."
function allocEvent(
    ld::PL_local_data{T}, id::term_t
)::Union{Nothing, clib_event{T}} where {T}
    if !PL_is_variable(ld, id)
        PL_uninstantiation_error(ld, id)
        return nothing
    end
    s = _query_gd(ld).time_schedule
    lock(s.events_lock)
    ev = try
        serial = length(s.events) + 1
        e = clib_event{T}(serial, word(0), nothing, 0, nothing, nothing, 0, EV_MAGIC, 0, 0)
        push!(s.events, e)
        e
    finally
        unlock(s.events_lock)
    end
    bytes = collect(reinterpret(UInt8, Int64[ev.serial]))
    symbol = PL_new_blob(ld, bytes, length(bytes), alarm_blob, ev)     # PL_unify_blob: lookupBlob
    rc = PL_unify_atom(ld, id, symbol)
    PL_unregister_atom(ld, symbol)                      # PL_unify_blob: the reference of lookupBlob
    if !rc
        @lock s.events_lock (s.events[ev.serial] = nothing)     # free(ev)
        return nothing
    end
    PL_register_atom(ld, symbol)                        # PL_register_atom(ev->symbol)
    return ev
end

# ORIGINAL (S13CTIME): `gettimeofday` as one count of microseconds, and the parts of a time in seconds.
"Now in microseconds since the epoch."
_time_now_us()::Int64 = round(Int64, time() * 1.0e6)
"The seconds `t` (no NaN), which fit the C `long`, in whole microseconds."
function _time_us(t::Float64)::Int128
    t >= TIME_LONG_MAX && return Int128(typemax(Int64)) * 1_000_000     # no fraction: `t - floor(t)` of infinity is no number
    sec = trunc(Int64, t)                               # (long)t
    return Int128(sec) * 1_000_000 + trunc(Int64, (t - floor(t)) * 1000000)
end
# DIVERGES: `(double)(LONG_MAX-1)` is 2^63, which is no `long`: here it is the latest time, LONG_MAX seconds, where
# upstream's conversion is undefined.
"The seconds from which on a time is the latest one."
const TIME_LONG_MAX = 9.223372036854775807e18

# PORT: time.c setTimeEventAbs
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Set the event's time to the absolute time `t`; one before 1970 is 1970."
function setTimeEventAbs(ev::clib_event, t::Float64)::Nothing
    ev.at = _time_us(max(t, 0.0))
    return nothing
end

# PORT: time.c setTimeEvent
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: see `TIME_LONG_MAX`; the sum does not go beyond the latest time.
"Set the event's time to `t` seconds from now."
function setTimeEvent(ev::clib_event, t::Float64)::Nothing
    now = _time_now_us()
    s = max(t, -Float64(fld(now, 1_000_000)))           # -(double)tv.tv_sec
    ev.at = min(now + _time_us(s), Int128(typemax(Int64)) * 1_000_000)
    return nothing
end

# PORT: time.c is_scheduled
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: the schedule is an argument.
"Is `ev` in the schedule's list?"
function is_scheduled(sched::clib_schedule{T}, ev::clib_event{T})::Bool where {T}
    e = sched.first
    while e !== nothing
        e === ev && return true
        e = e.next
    end
    return false
end

# PORT: time.c insertEvent
# The list is sorted on time; an event goes after those of the same time.
"Link `ev` into the schedule: true, or `CLIB_TIME_PERMISSION` when it is linked already (as an `Int`: 1)."
function insertEvent(sched::clib_schedule{T}, ev::clib_event{T})::Int where {T}
    e = sched.first
    while e !== nothing
        e === ev && return CLIB_TIME_PERMISSION         # already scheduled
        if ev.at < e.at                                 # new must be before e
            ev.next = e
            ev.previous = e.previous
            prev = e.previous
            if prev !== nothing
                prev.next = ev
            else
                sched.first = ev
            end
            e.previous = ev
            return 1
        elseif e.next === nothing                       # end of the list
            ev.previous = e
            e.next = ev
            return 1
        end
        e = e.next
    end
    sched.first = ev                                    # the very first one
    return 1
end

# PORT: time.c unlinkEvent
"Take `ev` out of the schedule's list."
function unlinkEvent(sched::clib_schedule{T}, ev::clib_event{T})::Nothing where {T}
    sched.scheduled === ev && (sched.scheduled = nothing)
    prev = ev.previous
    if prev !== nothing
        prev.next = ev.next
    elseif sched.first === ev
        sched.first = ev.next
    else
        return nothing                                  # not linked
    end
    nxt = ev.next
    nxt === nothing || (nxt.previous = ev.previous)
    ev.next = nothing                                   # in case it's reused
    ev.previous = nothing
    return nothing
end

# PORT: time.c freeEvent
# DIVERGES: the local data and the schedule are arguments; an event without a blob (a test's) has no reference to give back.
"Remove `ev`: unlink it, erase its goal, mark it removed and give back its reference on its blob."
function freeEvent(
    ld::PL_local_data{T}, sched::clib_schedule{T}, ev::clib_event{T}
)::Nothing where {T}
    (ev.flags & EV_REMOVED) != 0 && return nothing
    unlinkEvent(sched, ev)
    goal = ev.goal
    if goal !== nothing
        PL_erase(ld, goal)
        ev.goal = nothing
    end
    ev.flags |= EV_REMOVED
    symbol = ev.symbol
    symbol == 0 || PL_unregister_atom(ld.atoms, symbol, ld)
    return nothing
end

# PORT: time.c cleanupHandler
"Free the signal the alarms use."
function cleanupHandler(gd::PL_global_data{T})::Nothing where {T}
    s = gd.time_schedule
    if s.signal_function_set
        PL_sigaction(gd.signals_handlers, s.sig_time, pl_sigaction_t{T}(), nothing)
        s.signal_function_set = false
    end
    return nothing
end

# PORT: time.c installHandler
"Take a free signal for `on_alarm`; false after a warning."
function installHandler(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    s = gd.time_schedule
    if !s.signal_function_set
        act = pl_sigaction_t{T}(SIGH_ALARM, nothing, PLSIG_SYNC)
        s.sig_time = PL_sigaction(gd.signals_handlers, 0, act, nothing)
        if s.sig_time > 0
            s.signal_function_set = true
        else
            return PL_warning(gd, ld, "Could not initialize alarm signal handler\n")
        end
    end
    return true
end

# PORT: time.c cleanup
# DIVERGES: the arguments of the kernel; `PL_cleanup` calls it (see (4)), as may an embedder.
"Stop the schedule of `gd`: every alarm is removed and the scheduler thread ends."
function cleanup(gd::PL_global_data{T}, ld::PL_local_data{T})::Int where {T}
    sched = gd.time_schedule
    @atomic sched.stop = true
    ev = sched.first
    while ev !== nothing
        removeEvent(ld, sched, ev)
        ev = sched.first
    end
    cleanupHandler(gd)
    if @atomic sched.scheduler_running
        _alarm_signal(sched.wake)
        tid = Ref{UInt}(sched.scheduler)
        @ccall gc_safe = true uv_thread_join(tid::Ptr{UInt})::Cint
        @atomic sched.scheduler_running = false
    end
    return 0
end

# PORT: time.c cleanup_thread
# DIVERGES: the arguments of a `PL_thread_at_exit` function of the kernel.
"Remove the alarms of the engine that ends."
function cleanup_thread(
    gd::PL_global_data{T}, ld::PL_local_data{T}, data
)::Nothing where {T}
    sched = gd.time_schedule
    if sched.first !== nothing
        self = ld.thread_info.pl_tid
        lock(sched.cond)
        try
            ev = sched.first
            while ev !== nothing
                nxt = ev.next
                if self == ev.pl_thread_id
                    sched.debuglevel >= 1 && Sdprintf(
                        Serror(ld)::IOSTREAM, "[%d] removing alarm %ld at exit\n", self,
                        ev.serial
                    )
                    sched.scheduled === ev && (ev.flags |= EV_DONE)
                    freeEvent(ld, sched, ev)
                end
                ev = nxt
            end
            _alarm_notify(sched)
        finally
            unlock(sched.cond)
        end
    end
    return nothing
end

# PORT: time.c nextEvent
"The first event that has not been handled."
function nextEvent(sched::clib_schedule{T})::Union{Nothing, clib_event{T}} where {T}
    ev = sched.first
    while ev !== nothing
        (ev.flags & (EV_DONE | EV_FIRED)) != 0 || return ev
        ev = ev.next
    end
    return nothing
end

# ORIGINAL (S13UP8): the calls of the C on `cond`, with libuv's names.
"Make the mutex and the condition of `w` (time.c: `PTHREAD_MUTEX_INITIALIZER`, `PTHREAD_COND_INITIALIZER`)."
function _alarm_wake_init!(w::alarm_wake)::Nothing
    GC.@preserve w begin
        @ccall uv_mutex_init(pointer(w.mutex)::Ptr{Cvoid})::Cint
        @ccall uv_cond_init(pointer(w.cond)::Ptr{Cvoid})::Cint
    end
    w.signalled = false
    return nothing
end

"`pthread_cond_signal(&cond)`: end the sleep on `w`, or the next one when nobody sleeps."
function _alarm_signal(w::alarm_wake)::Nothing
    GC.@preserve w begin
        @ccall gc_safe = true uv_mutex_lock(pointer(w.mutex)::Ptr{Cvoid})::Cvoid
        w.signalled = true
        @ccall uv_cond_signal(pointer(w.cond)::Ptr{Cvoid})::Cvoid
        @ccall uv_mutex_unlock(pointer(w.mutex)::Ptr{Cvoid})::Cvoid
    end
    return nothing
end

"`pthread_cond_timedwait` (`pthread_cond_wait` when `secs` is `Inf`): sleep until `w` is signalled or `secs` seconds have passed."
function _alarm_timedwait(w::alarm_wake, secs::Float64)::Nothing
    ns = isfinite(secs) ? round(UInt64, clamp(secs, 0.0, 1.0e9) * 1.0e9) : typemax(UInt64)
    GC.@preserve w begin
        @ccall gc_safe = true uv_mutex_lock(pointer(w.mutex)::Ptr{Cvoid})::Cvoid
        rc = Cint(0)
        while !w.signalled && rc == 0                   # a wait may end without a signal
            if ns == typemax(UInt64)
                @ccall gc_safe = true uv_cond_wait(
                    pointer(w.cond)::Ptr{Cvoid}, pointer(w.mutex)::Ptr{Cvoid}
                )::Cvoid
            else
                rc = @ccall gc_safe = true uv_cond_timedwait(
                    pointer(w.cond)::Ptr{Cvoid}, pointer(w.mutex)::Ptr{Cvoid}, ns::UInt64
                )::Cint
            end
        end
        w.signalled = false
        @ccall uv_mutex_unlock(pointer(w.mutex)::Ptr{Cvoid})::Cvoid
    end
    return nothing
end

"`pthread_cond_signal(&cond)` on the schedule: only a running scheduler sleeps."
function _alarm_notify(sched::clib_schedule)::Nothing
    (@atomic sched.scheduler_running) && _alarm_signal(sched.wake)
    return nothing
end

# PORT: time.c set_bit
# DIVERGES: a `BitSet` grows by itself, so there is no failure.
"Put `bit` into the set `v` (time.c)."
function set_bit(v::BitSet, bit::Int)::Bool
    push!(v, bit)
    return true
end

# PORT: time.c is_set
"Whether `bit` is in the set `v` (time.c)."
is_set(v::BitSet, bit::Int)::Bool = bit in v

# PORT: time.c alarm_loop
# DIVERGES: `signalled` (the bit vector) is a `BitSet`; `ld` (the installing engine that started the task) is where
# `PL_thread_raise` finds the database: the target's local data comes from its thread record (`_thread_ld`), and an
# ended thread is not signalled.
"The scheduler: raise the alarm signal in each thread that has an event due, then wait for the next event."
function alarm_loop(ld::PL_local_data{T}, sched::clib_schedule{T})::Nothing where {T}
    signalled = BitSet()
    lock(sched.cond)                                    # for condition variable
    try
        while !(@atomic sched.stop)
            ev = nextEvent(sched)
            sched.debuglevel >= 1 &&
                Sdprintf(Serror(ld)::IOSTREAM, "Iterating alarm_loop()\n")
            empty!(signalled)
            now = _time_now_us()
            while ev !== nothing
                if ev.at - now <= 0
                    if !is_set(signalled, ev.pl_thread_id)
                        sched.debuglevel >= 1 && Sdprintf(
                            Serror(ld)::IOSTREAM, "Signalling (left = %ld) %d ...\n",
                            Int(fld(ev.at - now, 1_000_000)), ev.pl_thread_id
                        )
                        set_bit(signalled, ev.pl_thread_id)
                        PL_thread_raise(ld, ev.pl_thread_id, sched.sig_time)
                    end
                else
                    break
                end
                ev = ev.next
            end
            if ev !== nothing
                sched.debuglevel >= 1 && Sdprintf(Serror(ld)::IOSTREAM, "Waiting ...\n")
                secs = (ev.at - now) / 1.0e6
            else
                sched.debuglevel >= 1 &&
                    Sdprintf(Serror(ld)::IOSTREAM, "No waiting events\n")
                secs = Inf
            end
            unlock(sched.cond)                          # pthread_cond_wait gives the mutex back while it sleeps
            _alarm_timedwait(sched.wake, secs)
            lock(sched.cond)
        end
    finally
        unlock(sched.cond)                              # SYNC: 11.1.3 38454c5 (every way out gives the mutex back)
    end
    return nothing
end

# ORIGINAL (S13UP8): the entry of the thread. A thread of the system that ends by an error of Julia ends the process, so the error is reported here.
"The scheduler thread of the schedule of `ld`'s database: tell the engine that waits in `_start_alarm_loop` that `ld` is held, then `alarm_loop`."
function _alarm_thread(ld::PL_local_data{T})::Cvoid where {T}
    sched = _query_gd(ld).time_schedule
    _alarm_signal(sched.wake)
    try
        alarm_loop(ld, sched)
    catch e
        @error "library(time): the alarm scheduler ended" exception = (e, catch_backtrace())
    end
    return nothing
end

# ORIGINAL (S13UP8): `pthread_create(&scheduler, NULL, alarm_loop, NULL)`; `ld` is held by this frame until the thread holds it.
"Start the scheduler thread: 0, or libuv's error number (negative)."
function _start_alarm_loop(ld::PL_local_data{T}, sched::clib_schedule{T})::Int where {T}
    _alarm_wake_init!(sched.wake)
    tid = Ref{UInt}(0)
    entry = @cfunction(_alarm_thread, Cvoid, (Ref{PL_local_data{T}},))
    GC.@preserve ld begin
        rc = @ccall uv_thread_create(
            tid::Ptr{UInt}, entry::Ptr{Cvoid}, pointer_from_objref(ld)::Ptr{Cvoid}
        )::Cint
        rc == 0 || return Int(rc)
        _alarm_timedwait(sched.wake, Inf)
    end
    sched.scheduler = tid[]
    return 0
end

# PORT: time.c on_alarm
# DIVERGES: the database and local data are arguments; `pthread_self` is the engine's Prolog thread id.
"The alarm signal's handler: call the goal of every due event of this thread."
function on_alarm(gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int)::Nothing where {T}
    sched = gd.time_schedule
    self = ld.thread_info.pl_tid
    sched.debuglevel >= 1 && Sdprintf(Serror(ld)::IOSTREAM, "Signal received in %d\n", self)
    while true
        goal = term_t(0)
        m::Union{Nothing, module_t{T}} = nothing
        now = _time_now_us()
        lock(sched.cond)
        try
            ev = sched.first
            while ev !== nothing
                @assert ev.magic == EV_MAGIC
                if (ev.flags & (EV_DONE | EV_FIRED)) == 0 && ev.pl_thread_id == self &&
                    ev.at - now <= 0
                    sched.debuglevel >= 1 &&
                        Sdprintf(Serror(ld)::IOSTREAM, "Calling event\n")
                    ev.flags |= EV_DONE
                    m = gd.modules[ev.module_]
                    goal = PL_new_term_ref(ld)
                    PL_recorded(ld, ev.goal::record{T}, goal)
                    (ev.flags & EV_REMOVE) != 0 && freeEvent(ld, sched, ev)
                    break
                end
                ev = ev.next
            end
        finally
            unlock(sched.cond)
        end
        goal != 0 || break
        call1 = PL_predicate(ld, "call", 1, "user")
        PL_call_predicate(gd, ld, m, UInt32(PL_Q_PASS_EXCEPTION), call1, goal)
    end
    sched.debuglevel >= 1 && Sdprintf(
        Serror(ld)::IOSTREAM, "Processed pending events; signalling scheduler\n"
    )
    lock(sched.cond)
    try
        _alarm_notify(sched)
    finally
        unlock(sched.cond)
    end
    return nothing
end

# PORT: time.c installEvent
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: when the thread cannot be made upstream's `pl_error` gets the error number alone; here it gets the action and the type as well.
"Schedule `ev` for the calling engine, at `t` seconds from now where it is not `nothing`: 1, the `CLIB_TIME_*` error, or 0 with an exception pending."
function installEvent(
    ld::PL_local_data{T}, ev::clib_event{T}, t::Union{Nothing, Float64}
)::Int where {T}
    gd = _query_gd(ld)
    sched = gd.time_schedule
    ev.pl_thread_id = ld.thread_info.pl_tid
    lock(sched.cond)
    try
        if !(@atomic sched.scheduler_running)
            @atomic sched.stop = false
            rc = _start_alarm_loop(ld, sched)
            if rc != 0                                  # "Failed to start schedule thread"
                pl_error(ld, CLIB_ERR_ERRNO, -rc, "create", "thread", term_t(0))
                return 0
            end
            sched.debuglevel >= 1 &&
                Sdprintf(Serror(ld)::IOSTREAM, "Started scheduler thread\n")
            @atomic sched.scheduler_running = true
        end
        if (ev.flags & EV_REMOVED) != 0
            return CLIB_TIME_EXISTENCE
        elseif is_scheduled(sched, ev)                  # must check before changing time
            return CLIB_TIME_PERMISSION
        end
        t === nothing || setTimeEvent(ev, t)
        sched.debuglevel >= 1 && Sdprintf(                    # insertEvent's own message
            Serror(ld)::IOSTREAM, "insertEvent(%ld.%06ld)\n",
            Int(fld(ev.at, 1_000_000)), Int(mod(ev.at, 1_000_000))
        )
        rc = insertEvent(sched, ev)
        rc != 0 && _alarm_notify(sched)
        return rc
    finally
        unlock(sched.cond)
    end
end

# PORT: time.c uninstallEvent
"Take `ev` out of the schedule; false when it was removed."
function uninstallEvent(sched::clib_schedule{T}, ev::clib_event{T})::Bool where {T}
    lock(sched.cond)
    try
        (ev.flags & EV_REMOVED) != 0 && return false
        sched.scheduled === ev && (ev.flags |= EV_DONE)
        unlinkEvent(sched, ev)
        ev.flags &= ~(EV_FIRED | EV_DONE)
        _alarm_notify(sched)
    finally
        unlock(sched.cond)
    end
    return true
end

# PORT: time.c removeEvent
"Remove `ev`."
function removeEvent(
    ld::PL_local_data{T}, sched::clib_schedule{T}, ev::clib_event{T}
)::Bool where {T}
    lock(sched.cond)
    try
        (ev.flags & EV_REMOVED) != 0 && return true     # e.g., remove(true) alarm fired
        sched.scheduled === ev && (ev.flags |= EV_DONE)
        freeEvent(ld, sched, ev)
        _alarm_notify(sched)
    finally
        unlock(sched.cond)
    end
    return true
end

# PORT: time.c alarm_error
# DIVERGES: `ERR_RESOURCE` is never answered by `installEvent`, as upstream's. 0 (the scheduler thread could not be made: the exception is
# pending) is upstream's `assert(0)`.
"Raise the error `installEvent` answered."
function alarm_error(ld::PL_local_data{T}, alarm::term_t, err::Int)::Bool where {T}
    if err == CLIB_TIME_PERMISSION
        return pl_error(
            ld, CLIB_ERR_PERMISSION, "already installed", alarm, "install", "alarm"
        )
    end
    err == 0 && return false
    @assert err == CLIB_TIME_EXISTENCE
    return existence_error_removed(ld, alarm)
end

# PORT: time.c get_timer
"The event of the alarm identifier `t`; `nothing` when the schedule stopped or after a type error."
function get_timer(ld::PL_local_data{T}, t::term_t)::Union{Nothing, clib_event{T}} where {T}
    gd = _query_gd(ld)
    sched = gd.time_schedule
    (@atomic sched.stop) && return nothing
    blob = PL_get_blob(ld, t)
    if blob !== nothing && blob[3] === alarm_blob
        serial = Int(reinterpret(Int64, blob[1][1:8])[1])
        e = (@lock sched.events_lock sched.events[serial])::clib_event{T}
        @assert e.magic == EV_MAGIC
        return e
    end
    pl_error(ld, CLIB_ERR_ARGTYPE, 1, t, "alarm"; pred="get_timer", arity=1)
    return nothing
end

# PORT: time.c existence_error_removed
"Raise `existence_error(alarm, t)` for a removed alarm."
existence_error_removed(ld::PL_local_data, t::term_t)::Bool =
    pl_error(ld, CLIB_ERR_EXISTENCE, "removed", "alarm", t)

# PORT: time.c alarm_options
const alarm_options = (PL_option_t(:remove, OPT_BOOL), PL_option_t(:install, OPT_BOOL))

# PORT: time.c alarm4_gen
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `abs_rel` is a Bool (true: `TIME_ABS`); `options` 0 is none.
"alarm/3,4 and alarm_at/3,4."
function alarm4_gen(
    ld::PL_local_data{T}, abs::Bool, time_::term_t, callable::term_t, id::term_t,
    options::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    flags = 0
    if options != 0
        values = PL_scan_options(ld, options, 0, "alarm_option", alarm_options)
        values === nothing && return false
        values[1] === true && (flags |= EV_REMOVE)
        values[2] === false && (flags |= EV_NOINSTALL)
    end
    t = get_float(ld, time_, false)                     # PL_get_float(time, &t)
    t === nothing && return PL_type_error(ld, "number", time_)
    isnan(t) && return PL_domain_error(ld, "time", time_)
    plain = PL_new_term_ref(ld)
    ok, m = PL_strip_module(gd, ld, callable, 0, plain)
    ok || return false
    ev = allocEvent(ld, id)
    ev === nothing && return false
    abs ? setTimeEventAbs(ev, t) : setTimeEvent(ev, t)
    ev.flags = flags
    ev.module_ = m
    ev.goal = PL_record(ld, plain)
    if (ev.flags & EV_NOINSTALL) == 0
        rc = installEvent(ld, ev, nothing)
        if rc != 1
            freeEvent(ld, gd.time_schedule, ev)             # not linked: no need to lock
            return alarm_error(ld, id, rc)
        end
    end
    return true
end

# PORT: time.c alarm4_abs as pl_alarm_at4_va
"`alarm_at(+At, :Goal, -Id, +Options)`."
pl_alarm_at4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} =
    foreign_t(alarm4_gen(ld, true, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3))
# PORT: time.c alarm4_rel as pl_alarm4_va
"`alarm(+Time, :Goal, -Id, +Options)`."
pl_alarm4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} =
    foreign_t(alarm4_gen(ld, false, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3))
# PORT: time.c alarm3_abs as pl_alarm_at3_va
"`alarm_at(+At, :Goal, -Id)`."
pl_alarm_at3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} =
    foreign_t(alarm4_gen(ld, true, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0)))
# PORT: time.c alarm3_rel as pl_alarm3_va
"`alarm(+Time, :Goal, -Id)`."
pl_alarm3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} =
    foreign_t(alarm4_gen(ld, false, PL__t0, PL__t0 + 1, PL__t0 + 2, term_t(0)))

# PORT: time.c install_alarm as pl_install_alarm1_va
"`install_alarm(+Id)`."
function pl_install_alarm1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ev = get_timer(ld, PL__t0)
    ev === nothing && return FFALSE
    rc = installEvent(ld, ev, nothing)
    rc != 1 && return foreign_t(alarm_error(ld, PL__t0, rc))
    return FTRUE
end

# PORT: time.c install_alarm2 as pl_install_alarm2_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"`install_alarm(+Id, +Time)`."
function pl_install_alarm2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ev = get_timer(ld, PL__t0)
    ev === nothing && return FFALSE
    t = get_float(ld, PL__t0 + 1, false)
    t === nothing && return foreign_t(PL_type_error(ld, "number", PL__t0 + 1))
    isnan(t) && return foreign_t(PL_domain_error(ld, "time", PL__t0 + 1))
    rc = installEvent(ld, ev, t)
    rc != 1 && return foreign_t(alarm_error(ld, PL__t0, rc))
    return FTRUE
end

# PORT: time.c uninstall_alarm as pl_uninstall_alarm1_va
"`uninstall_alarm(+Id)`."
function pl_uninstall_alarm1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ev = get_timer(ld, PL__t0)
    ev === nothing && return FFALSE
    uninstallEvent(_query_gd(ld).time_schedule, ev) ||
        return foreign_t(existence_error_removed(ld, PL__t0))
    return FTRUE
end

# PORT: time.c remove_alarm as pl_remove_alarm1_va
"`remove_alarm(+Id)` (also `remove_alarm_notrace/1`)."
function pl_remove_alarm1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    sched = _query_gd(ld).time_schedule
    if !(@atomic sched.stop)
        ev = get_timer(ld, PL__t0)
        ev === nothing && return FFALSE
        return foreign_t(removeEvent(ld, sched, ev))
    end
    return FTRUE
end

# PORT: time.c unify_event_goal
"Unify `goal` with `Module:Goal` of the event."
function unify_event_goal(
    ld::PL_local_data{T}, goal::term_t, ev::clib_event{T}
)::Bool where {T}
    rec = ev.goal
    rec === nothing && return false
    g = PL_new_term_ref(ld)
    PL_recorded(ld, rec, g) || return false
    mname = PL_new_term_ref(ld)
    PL_put_atom(ld, mname, PL_module_name(_query_gd(ld).modules[ev.module_]))
    qualified = PL_new_term_ref(ld)
    PL_cons_functor(ld, qualified, _err_functor(ld, Symbol(":"), 2), mname, g) ||
        return false
    return PL_unify(ld, goal, qualified)
end

# PORT: time.c current_alarms as pl_current_alarms5_va
"`current_alarms(?Time, :Goal, ?Id, ?Status, -Matching)`."
function pl_current_alarms5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    time_, goal, id, status, matching = PL__t0,
    PL__t0 + 1, PL__t0 + 2, PL__t0 + 3,
    PL__t0 + 4
    sched = _query_gd(ld).time_schedule
    next_ = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, matching)
    head = PL_new_term_ref(ld)
    av = PL_new_term_refs(ld, 4)
    lock(sched.cond)
    try
        ev::Union{Nothing, clib_event{T}} = nothing
        iterate_ = false
        if !PL_is_variable(ld, id)
            ev = get_timer(ld, id)
            ev === nothing && return FFALSE
            if ev.pl_thread_id != ld.thread_info.pl_tid || (ev.flags & EV_REMOVED) != 0
                ev = nothing
            end
        else
            ev = sched.first
            iterate_ = true
        end
        while ev !== nothing
            if ev.pl_thread_id == ld.thread_info.pl_tid
                fid = PL_open_foreign_frame(ld)
                s = if (ev.flags & EV_DONE) != 0
                    :done
                elseif ev === sched.scheduled
                    :next
                else
                    :scheduled
                end
                at =                                    # tv_sec + tv_usec/1000000.0
                    Float64(fld(ev.at, 1_000_000)) + mod(ev.at, 1_000_000) / 1000000.0
                ok =
                    PL_unify_atom(ld, status, mk_sym(T, s)) &&
                    unify_event_goal(ld, goal, ev) &&
                    PL_unify_float(ld, time_, at)
                PL_discard_foreign_frame(ld, fid)
                if ok
                    if !(
                        PL_put_float(ld, av + 0, at) &&
                        PL_put_variable(ld, av + 1) &&
                        unify_event_goal(ld, av + 1, ev) &&
                        PL_put_atom(ld, av + 2, _fli_blob_symbol!(ld, ev.symbol)) &&
                        PL_put_atom(ld, av + 3, mk_sym(T, s)) &&
                        PL_cons_functor_v(ld, next_, _err_functor(ld, :alarm, 4), av) &&
                        PL_unify_list(ld, tail, head, tail) &&
                        PL_unify(ld, head, next_)
                    )
                        return FFALSE
                    end
                else
                    ld.exception_term == 0 || return FFALSE
                end
                iterate_ || break
            end
            ev = ev.next
        end
    finally
        unlock(sched.cond)
    end
    return foreign_t(PL_unify_nil(ld, tail))
end

# PORT: time.c pl_time_debug as pl_time_debug1_va
# DIVERGES: the level is the schedule's, upstream's a static of the process; what level 10 adds (the C stack at a signal)
# is not carried.
"`time_debug(+Level)`: from level 1 the schedule prints what it does on the standard error."
function pl_time_debug1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = PL_get_integer(ld, PL__t0)
    (n === nothing || !(typemin(Cint) <= n <= typemax(Cint))) && return FFALSE
    _query_gd(ld).time_schedule.debuglevel = n
    return FTRUE
end

# PORT: time.c install_time as clib_time_extension
# (the registration table, in upstream's order)
"time.c's registration table (`install_time`'s `PL_register_foreign` calls)."
const clib_time_extension = (
    PL_extension("alarm_at", 4, pl_alarm_at4_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("alarm", 4, pl_alarm4_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("alarm_at", 3, pl_alarm_at3_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("alarm", 3, pl_alarm3_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("remove_alarm", 1, pl_remove_alarm1_va, PL_FA_VARARGS),
    PL_extension("uninstall_alarm", 1, pl_uninstall_alarm1_va, PL_FA_VARARGS),
    PL_extension("install_alarm", 1, pl_install_alarm1_va, PL_FA_VARARGS),
    PL_extension("install_alarm", 2, pl_install_alarm2_va, PL_FA_VARARGS),
    PL_extension(
        "remove_alarm_notrace", 1, pl_remove_alarm1_va, PL_FA_VARARGS | PL_FA_NOTRACE
    ),
    PL_extension("current_alarms", 5, pl_current_alarms5_va, PL_FA_VARARGS),
    PL_extension("time_debug", 1, pl_time_debug1_va, PL_FA_VARARGS)
)

# PORT: time.c install_time
# DIVERGES: as `install_files`; `PL_thread_at_exit(cleanup_thread, NULL, TRUE)` is made once per database.
"Register the predicates of library(time) in the module `m` (time.c `install_time`)."
function install_time(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_time_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_TIME_FIRST + k, e.flags)
    end
    installHandler(gd, ld)                              # its `PL_on_halt(cleanup)`: see (4)
    if !gd.time_schedule.thread_exit_hooked
        PL_thread_at_exit(gd, ld, cleanup_thread, nothing, true)
        gd.time_schedule.thread_exit_hooked = true
    end
    return nothing
end

# PORT: time.c uninstall_time
# DIVERGES: the arguments of the kernel, as `cleanup`'s.
"End the schedule of `gd` (time.c)."
function uninstall_time(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    cleanup(gd, ld)
    return nothing
end
