# KILL5: THR-REST1 survivors recorded EQUIVALENT (audit D-1104 item 5)

Source: src/pl-thread.jl on wip/kill4-s04e. Battery: tools/mutants/THR-REST1.py, verdict row THR-REST1 of VERDICTS/s04e9.tsv.

## TR1-S2 (pl-thread.jl:7288-7289), `heapused` reads the target's data

Mutant diff (the `old` and `new` of the list):

    -    if key === :heapused                                # the same on all threads: our own
    -        tld = ld
    +    if key === :heapused                                # the same on all threads: our own

Argument. The line only chooses whose local data `pl_statistics_ld(ld, tld, k, v)` reads for the key `heapused`. The only reader of that key is
`swi_statistics` (src/pl-prims.jl:4925-4926), `v.i = programSpace(ld)`, and `programSpace(ld::PL_local_data{T}) where {T} = 0`
(src/pl-prims.jl:4680): a constant that does not look at its argument (a DIVERGES of that file, `heapUsed()` is the C heap, which Julia cannot tell; swipl's
own answer in the pin build is 0 as well, queried 2026-12-20 on 10.1.20: `thread_statistics(main, heapused, V)` gives `V = 0`). `qp_statistics` (the list form)
has no `heapused` key, so the list form raises the same `domain_error(statistics_key, heapused)` for either local data. The mutant also takes the other
branch of `if tld === ld` for a thread other than the caller (it holds L_THREAD during the read instead of releasing it first); nothing in `swi_statistics`,
`PL_unify_number` or `PL_error` takes L_THREAD (see TR1-M7). Value, error and lock state are the same on every input, so no test can tell the two programs
apart. Holds while `programSpace` stays a constant; if it comes to read per-thread data, the row to write is `thread_statistics(Worker, heapused, V)` against
the worker's own number.

## TR1-M7 (pl-thread.jl:7297), the self branch always takes the long way

Mutant diff:

    -    if tld === ld                                       # self: unlock first to avoid deadlock
    +    if false                                            # self: unlock first to avoid deadlock

Argument. The branch it skips calls `pl_statistics_ld(ld, A2, A3)` after `PL_UNLOCK(gd, L_THREAD)`; the method of two term references is
`pl_statistics_ld(ld, ld, k, value)` (src/pl-prims.jl:4939-4941), which is the call the mutant makes with `tld === ld`, the unlock coming after it. The two
programs therefore compute the same answer from the same data; the only difference is that L_THREAD is held for the length of `pl_statistics_ld` in the mutant.
Upstream unlocks first because its `threads` key counts under L_THREAD and would take the lock a second time. Here the call tree under `pl_statistics_ld`
(`swi_statistics`, `qp_statistics`, `_size_stack`, `_used_stack`, `atom_space`, `functor_space`, `_statistics_database`, `_statistics_erased`, `PL_unify_number`,
`PL_unify_int64`, `PL_error` of src/pl-error.jl) takes no L_* mutex: L_THREAD occurs in src/pl-prims.jl only in a comment, in src/pl-proc.jl only at
3569-3580 (a predicate that lists thread-local clause counts per thread, outside this call tree) and in src/pl-thread.jl in thread functions none of which is below it; the key
`threads` answers `v.i = 1` (src/pl-prims.jl:4927-4928, no count). The counting mutex raises on a second lock by the same task
(`countingMutexLock`, src/pl-thread.jl:441-452), so a second lock in that window would be seen as an error by the 20 reached rows; none was seen. Another task
could be seen to wait on L_THREAD for the length of one `pl_statistics_ld`, a window of microseconds with no point where a test can place a second task
deterministically. Holds while nothing below `pl_statistics_ld` takes L_THREAD; the first key that does (a `threads` count under the lock, as upstream's) turns
this mutant into a self-deadlock that the existing `thread_statistics(Self, threads, _)` row would show.
