# UPSTREAM: swipl-devel packages/clib/time.c @ 451560f033f4
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# S13CTIME (packages/clib/time.c): the event list of library(time), apart from time.jl because the database
# (src/pl-global.jl) holds the schedule.
# DIVERGES (the file): upstream's statics (`the_schedule`, `mutex`, `cond`, `scheduler_running`, `signal_function_set`,
# `sig_time`, `saved_sigaction`) are one record per database: the kernel keeps no module-level mutable state.

# PORT: time.c event as clib_event
# DIVERGES: `goal` is the record or `nothing` (C: 0); `module` is the module's index; `at` is one count of
# microseconds since the epoch (upstream: a `struct timeval`); no `thread_id` (the `pthread_t`): a Prolog thread is
# compared by `pl_thread_id`, and `PL_thread_raise` finds its local data in the thread's record; `serial` is what the blob holds (upstream: the address of the event).
"One alarm (time.c `event`)."
mutable struct clib_event{T}
    const serial::Int
    symbol::word                                        # <alarm>(%p): the blob's atom; 0: none yet
    goal::Union{Nothing, record{T}}                     # Thing to call
    module_::Int                                        # Module to call in
    next::Union{Nothing, clib_event{T}}                 # linked list for current
    previous::Union{Nothing, clib_event{T}}             # idem
    flags::Int                                          # misc flags
    magic::Int                                          # validate magic
    at::Int128                                          # Time to deliver: all of a `struct timeval`
    pl_thread_id::Int                                   # Prolog thread ID
end

# ORIGINAL (S13UP8): the C's `pthread_cond_t cond` and the mutex its sleeper holds, as libuv's (the same calls on every system). The lock of
# the schedule is `clib_schedule.cond`, which a task may hold while it moves to another Julia thread; a mutex of the system may not be held then,
# so this one guards `signalled` only. The memory is written by `_alarm_wake_init!` when the scheduler starts, never by the constructor: a
# schedule may be part of the boot image.
"What the scheduler thread of library(time) sleeps on (time.c `cond`)."
mutable struct alarm_wake
    const mutex::Memory{UInt8}                          # uv_mutex_t
    const cond::Memory{UInt8}                           # uv_cond_t
    signalled::Bool                                     # signalled since the last sleep ended
end
alarm_wake() = alarm_wake(
    fill!(Memory{UInt8}(undef, 128), 0x00), fill!(Memory{UInt8}(undef, 128), 0x00),
    false
)

# PORT: time.c schedule as clib_schedule
# DIVERGES: the statics named above are fields; `cond` is `mutex`, `wake` is `cond`; `events` finds an event by
# the number its blob holds and has a mutex of its own, under which no other is taken (each C event is an allocation; the
# release hook runs in the atom collector, so it must not wait for `cond`); `saved_handler` stands for `saved_sigaction` (the slot was free: `PL_sigaction(0, ..)`).
"The schedule of library(time) (time.c `schedule`)."
mutable struct clib_schedule{T}
    first::Union{Nothing, clib_event{T}}                # first in list
    scheduled::Union{Nothing, clib_event{T}}            # The one we scheduled for
    @atomic stop::Bool                                  # stop alarm-loop
    const cond::Threads.Condition
    @atomic scheduler_running::Bool                     # is scheduler running?
    scheduler::UInt                                     # thread id of scheduler (uv_thread_t)
    const wake::alarm_wake                              # cond
    signal_function_set::Bool                           # signal function is set
    sig_time::Int
    const events::Vector{Union{Nothing, clib_event{T}}}
    const events_lock::ReentrantLock                    # guards `events`: a place is added, emptied or read under it
    thread_exit_hooked::Bool                            # `PL_thread_at_exit(cleanup_thread, ..)` was made
    debuglevel::Int                                     # time.c's static `debuglevel` (time_debug/1)
end

# ORIGINAL (S13CTIME): C's static initialisers.
"An empty schedule."
function clib_schedule{T}() where {T}
    return clib_schedule{T}(
        nothing, nothing, false, Threads.Condition(), false, UInt(0), alarm_wake(), false,
        0,
        Union{Nothing, clib_event{T}}[], ReentrantLock(), false, 0
    )
end

# ORIGINAL (S13CTIME): a copy of a database (the boot template) gets a schedule of its own, as `trie_stripes`.
function Base.deepcopy_internal(s::clib_schedule{T}, stay::IdDict) where {T}
    haskey(stay, s) && return stay[s]::clib_schedule{T}
    y = clib_schedule{T}()
    stay[s] = y
    return y
end
