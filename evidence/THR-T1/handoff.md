# THR-T1 handoff (piece 1 of the thread block's step 1; UNCOMMITTED, edit-only, nothing run)

Worktree ~/code/lk-thr-t1, branch wip/thr-t1 (off origin/main 6ef672048). Struct changed: yes (`PL_local_data`: five fields appended).
The previous agent reached the context cap before its first commit: the edits below are in the working tree, NOT committed.

## Done in the working tree (not committed)
- src/pl-incl.jl: `ALERT_QUEUE_RD = 1`, `ALERT_QUEUE_WR = 2` (`# PORT: pl-thread.h`, after `ALERT_UNDO`).
- src/pl-global.jl: `thread_sig{T}` (next, module_, goal::Union{Nothing,record{T}}, blocked) defined before `PL_local_data` (no PORT marker on purpose:
  the file's header names no pl-thread.c); five fields appended after `trail_size`: `critical::Int`, `thread_alert_type::Int`,
  `thread_alert_cond::Union{Nothing, Threads.Condition}` (DIVERGES: upstream holds the queue; the cond is the one alertThread broadcasts on),
  `thread_sig_head`, `thread_sig_tail`; the constructor tail gets `0, 0, nothing, nothing, nothing` (check the arg count = field count).

## Coded by THR-T1b (all edit-only, nothing run)
- Rows 1-6 of the earlier list are coded: `is_signalled_unblocked` (src/pl-inline.jl); `startCritical`/`endCritical` and the `critical` check in `handleSignals` (src/pl-setup.jl); the compiler's test in src/pl-comp.jl now reads `is_signalled_unblocked`; `alertThread(gd, ld)` (src/pl-thread.jl); test/core_lang/test_thr_t1_class_a_swipl.jl (7 testsets r01-r07, header `TERM TYPES PER CHUNK: ALL`); four manifest rows after the TH1-B group; a cost line in test/pkgtest_costs.tsv (estimate 2.0); a docs/architecture.md row.
- Line references in the markers are at the pin 18168e62 (not the earlier cbf4e189 numbers): pl-inline.h:625-634, pl-setup.c:1313-1325, pl-thread.c:1831-1893.
- `handleSignals`: upstream's `exception_term` test at :1236 is not changed here (the file's existing `-1` return stays); only the `critical` check was added.
- Struct changed: yes (`PL_local_data`: five fields; new type `thread_sig{T}`).
- Left for the first Julia step: `tools/port_check.jl --write-inventory` (docs/port_inventory.md drift), fmt, `warm.sh check`, the new file on all three term types, `tools/pkgtest_way.sh test/core_lang/test_thr_t1_class_a_swipl.jl`, test_type_discipline.jl, a unit_costs.tsv line if the cost check asks for one, mutants (tools/mutants/THR-T1.py not written).
- Not coded (needs more than a field plus accessor, or the thread table): sig_atomic/1 and cleanup-handler wiring of startCritical/endCritical (R6); `PL_thread_raise`, alertThread over `PL_thread_info` (R1).

## Rows found already on main
`gd.thread_enabled` and the `PL_LOCK`/`PL_UNLOCK` IF_MT gate exist (src/pl-thread.jl:177-249): the R3 policy needs no field in this struct change (not coded). `L_ALERT` exists.

## Blocked / for the audit
- alertThread over `PL_thread_info` (design R8 as written) needs the thread table (R1): coded here over the local data instead.
- `PL_thread_raise` (j1 e47e21f45) needs R1: not part of this step.
- qts (wip/thr-qts) defines a stub `is_signalled_unblocked` and `_set_thread_alert!`/`_clear_thread_alert!` over `message_queue{T}`: when qts lands, its stub is deleted and `_set_thread_alert!` stores `queue.cond_var`/`queue.drain_var` into `thread_alert_cond`.

## First-run risks
1. docs/port_inventory.md drift (above).
2. The 5 appended fields must match the constructor's argument list (positional constructor; count by hand).
3. `thread_sig{T}` refers to `record{T}` (pl-incl.jl, included before pl-global.jl): fine by include order.
4. handleSignals/pl-comp `critical` reads are dead until a writer exists; the test sets `ld.critical` by hand.
5. The L_ALERT lock-order row uses a yield count; on a multi-threaded scheduler it can pass vacuously, never fail wrongly.

REGISTER: none
