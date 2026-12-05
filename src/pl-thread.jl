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
# calling thread, which statistics/2 reads; and the single-thread forms of thread_self/1 and
# thread_exit/1.
# Since TH1-B the lock table: the L_* mutexes of the database (`new_PL_mutexes`), `PL_LOCK`/`PL_UNLOCK` (pl-thread.h),
# `holdsLock` and `enableThreads`; no call site takes a lock yet (the sites are placed by TH1-C).
# Since THR-QTS the timespec helpers of the message-queue code (`timespec_*`, `get_current_timespec`,
# `carry_timespec_nanos`) and the message record of a queue (`thread_message`, `create_thread_message`,
# `free_thread_message`); the queue itself, its table and its waits are written by the thread core.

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

# PORT: pl-thread.c unify_thread_id
# (pl-thread.c:2662-2672 at the pin)
# DIVERGES: the kernel runs one thread, the main thread, and has no thread table, so the thread is not
# an argument (upstream: `info`, here always `LD->thread.info`). Upstream unifies `th->alias`, which is
# `main` for the main thread (swipl 10.1.19: `thread_self(X)` gives `X = main`). NOT PORTED: the thread
# handle blob (`create_thread_handle`) of a thread without an alias, and
# `PL_unify_integer(id, info->pl_tid)`.
"Unify `id` with the identifier of the calling thread; here always `main` (pl-thread.c)."
function unify_thread_id(ld::PL_local_data{T}, id::term_t)::Bool where {T}
    return PL_unify_atom(ld, id, mk_sym(T, :main))
end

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
            tid != 0 && unify_thread_id(ld, tid) &&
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
    return t > 0.0 ? 1 : t < 0.0 ? -1 : 0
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
