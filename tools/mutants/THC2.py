# ORIGINAL: the THC2 mutant list (THR-C2: the exit and cancel half of pl-thread.c at 18168e62 in src/pl-thread.jl, src/pl-queue.jl,
# src/pl-setup.jl, src/pl-wam.jl) — LK-ONLY, written for the kernel's port of alertThread, PL_thread_raise, freePrologThread (its status,
# acknowledgement and free), halt_grace_time, exitPrologThreads, pl-setup.c halt_handler and its SIG_PLHALT arm in the signal dispatcher,
# and the alert fields of dispatch_cond_wait.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's: `id`, `file`, `old`
# (must occur EXACTLY once), `new`, `targets`, optional `equivalent` (a declared equivalent must SURVIVE). The "aimed by" lists name the
# rows of test/thread/test_thread_create.jl (tc13-tc19) each mutant is WRITTEN to be caught by (read, not run): the battery's verdict is
# the evidence. Every `old` was counted in its file with a throwaway `python3 -I` script (a text count, no Julia).
# TARGETS (audit D-0238): every test file that exercises the mutated code: the new rows (test_thread_create.jl), the queues' file
# (dispatch_cond_wait and the waits that alertThread wakes), the engines' file (freePrologThread! serves engines; the engine tail) and
# test_thread_exit_swipl.jl (the unwind a thread ends with, and the signal dispatcher).
# LEFT OUT of the list, with the reason (no row can tell them apart today; a survivor there would prove nothing):
#   * exitPrologThreads's join arm (a thread that has ended and not yet freed its record): no row calls it with such a thread present;
#   * halt_handler's `force` argument and the `Failed to raise` print (the raise cannot fail with force set);
#   * alertThread's `if ld.thread_alert_type != 0` test and the `all = true` of the broadcast (one waiter per row);
#   * freePrologThread!'s queue removal (no row sends to an ended thread's own queue).
TARGETS = [
    "test/thread/test_thread_create.jl",
    "test/core_lang/test_queues_swipl.jl",
    "test/core_lang/test_engines_swipl.jl",
    "test/core_lang/test_thread_exit_swipl.jl",
]
T = "src/pl-thread.jl"
Q = "src/pl-queue.jl"
S = "src/pl-setup.jl"
W = "src/pl-wam.jl"

_FP_LOCKED = (
    "    PL_LOCK(gd, L_THREAD)                                   # the !after_fork branch\n"
    "    if info.status == PL_THREAD_RUNNING\n"
    "        info.status = PL_THREAD_EXITED                      # foreign pthread_exit()\n"
    "    end\n"
    "    acknowledge = ld.thread_exit_requested == EXIT_REQ_PROCESS\n"
    "    PL_UNLOCK(gd, L_THREAD)\n"
)
_FP_UNLOCKED = _FP_LOCKED.replace("    PL_LOCK(gd, L_THREAD)                                   # the !after_fork branch\n", "", 1).replace(
    "    PL_UNLOCK(gd, L_THREAD)\n", "", 1
)
assert _FP_UNLOCKED.count("(gd, L_THREAD)") == 0 and _FP_LOCKED.count("(gd, L_THREAD)") == 2

_DR_LOOP = (
    "    while isready(sem)                                      # sem_init(sem_canceled_ptr, USYNC_THREAD, 0)\n"
    "        take!(sem)\n"
    "    end\n"
)

MUTANTS = [
    # alertThread
    dict(id="THC2-AL1 alertThread does not broadcast: the blocked reader is never woken (aimed by tc15, tc16)",
         file=T, targets=TARGETS,
         old="                notify(cond; all = true)\n",
         new="                nothing\n"),
    dict(id="THC2-AL2 alertThread broadcasts the drain variable for a reader (aimed by tc15, tc16)",
         file=T, targets=TARGETS,
         old="            cond = (ld.thread_alert_queue::message_queue{T}).cond_var\n",
         new="            cond = (ld.thread_alert_queue::message_queue{T}).drain_var\n"),
    dict(id="THC2-AL3 alertThread answers -1 for a woken reader (aimed by tc15's `== 1`)",
         file=T, targets=TARGETS,
         old="        done && return 1                            # if ( done ) return true\n",
         new="        done || return 1\n"),
    dict(id="THC2-AL4 alertThread answers 0 where it can alert nothing: PL_thread_raise says false (aimed by tc17's `== -1`, the joiner)",
         file=T, targets=TARGETS,
         old="        done && return 1                            # if ( done ) return true\n    end\n    return -1\n",
         new="        done && return 1                            # if ( done ) return true\n    end\n    return 0\n"),
    # PL_thread_raise
    dict(id="THC2-PR1 PL_thread_raise tests the alert's answer the wrong way (aimed by tc15)",
         file=T, targets=TARGETS,
         old="                alertThread(gd, info) != 0          #        (alertThread(info) != false) )\n",
         new="                alertThread(gd, info) == 0          #        (alertThread(info) != false) )\n"),
    dict(id="THC2-PR2 PL_thread_raise raises no signal, only the wake (aimed by tc15, tc16: the thread waits again)",
         file=T, targets=TARGETS,
         old="                raiseGcSignal!(ld, sig) &&          #        raiseSignal(ld, sig) &&\n",
         new="                true &&\n"),
    dict(id="THC2-PR3 PL_thread_raise accepts a RESERVED record (aimed by tc15's alloc_thread record)",
         file=T, targets=TARGETS,
         old="        if info !== nothing && info.status != PL_THREAD_UNUSED && info.status != PL_THREAD_RESERVED\n",
         new="        if info !== nothing && info.status != PL_THREAD_UNUSED\n"),
    dict(id="THC2-PR4 PL_thread_raise reads one slot past the last thread (aimed by tc15's highest_id + 1)",
         file=T, targets=TARGETS,
         old="    if tid >= 1 && tid <= gd.thread.highest_id\n        info = gd.thread.infos[tid]                 # PL_thread_info_t *info",
         new="    if tid >= 1 && tid <= gd.thread.highest_id + 1\n        info = gd.thread.infos[tid]                 # PL_thread_info_t *info"),
    # halt_handler and its arm
    dict(id="THC2-HH1 halt_handler raises the status plus one (aimed by tc15, tc16: unwind(halt(3)))",
         file=S, targets=TARGETS,
         old="    if !raise_halt_exception(ld, gd.halt_status, true)  #",
         new="    if !raise_halt_exception(ld, gd.halt_status + 1, true)  #"),
    dict(id="THC2-HH2 the dispatcher's SIG_PLHALT arm does nothing (aimed by tc15, tc16)",
         file=S, targets=TARGETS,
         old="    elseif sig == SIG_PLHALT\n        halt_handler(ld, sig)\n",
         new="    elseif sig == SIG_PLHALT\n        nothing\n"),
    # dispatch_cond_wait's alert fields
    dict(id="THC2-DC1 dispatch_cond_wait leaves the alert type set after the wait (aimed by tc16's `thread_alert_type == 0`)",
         file=Q, targets=TARGETS,
         old="    ld.thread_alert_type = 0\n    ld.thread_alert_queue = nothing\n    PL_UNLOCK(gd, L_ALERT)\n",
         new="    ld.thread_alert_queue = nothing\n    PL_UNLOCK(gd, L_ALERT)\n"),
    dict(id="THC2-DC2 dispatch_cond_wait names a reader's wait as a writer's (aimed by tc15, tc16)",
         file=Q, targets=TARGETS,
         old="    ld.thread_alert_type = wait == QUEUE_WAIT_READ ? ALERT_QUEUE_RD : ALERT_QUEUE_WR\n",
         new="    ld.thread_alert_type = ALERT_QUEUE_WR\n"),
    dict(id="THC2-DC3 dispatch_cond_wait sets no alert type: nothing can wake the wait (aimed by tc14-tc16's _tc_wait_blocked)",
         file=Q, targets=TARGETS,
         old="    ld.thread_alert_type = wait == QUEUE_WAIT_READ ? ALERT_QUEUE_RD : ALERT_QUEUE_WR\n",
         new="    nothing\n"),
    # freePrologThread!
    dict(id="THC2-FP1 freePrologThread! takes no L_THREAD around the status and the acknowledgement test (a dropped lock needs its unlock too)",
         file=T, targets=TARGETS,
         old=_FP_LOCKED, new=_FP_UNLOCKED,
         equivalent="src/pl-thread.jl start_thread: set_thread_completion (under L_THREAD) runs on the same Task before freePrologThread!, so a lock "
                    "held by a row blocks the thread there first; the two reads are of the thread's own fields"),
    dict(id="THC2-FP2 freePrologThread! never acknowledges an exit request (aimed by tc16: the record stays, the wait times out)",
         file=T, targets=TARGETS,
         old="    acknowledge = ld.thread_exit_requested == EXIT_REQ_PROCESS\n",
         new="    acknowledge = false\n"),
    dict(id="THC2-FP3 freePrologThread! frees only a detached record, not an acknowledged one (aimed by tc16, tc17)",
         file=T, targets=TARGETS,
         old="        (info.detached || acknowledge) && free_thread_info(gd, info)\n",
         new="        info.detached && free_thread_info(gd, info)\n"),
    dict(id="THC2-FP4 freePrologThread! posts no acknowledgement (aimed by tc16: the grace time ends the wait)",
         file=T, targets=TARGETS,
         old="    acknowledge && put!(gd.thread.sem_canceled, 1)          # sem_post(sem_canceled_ptr)\n",
         new="    nothing\n"),
    dict(id="THC2-FP5 freePrologThread! counts the engines and not the threads (aimed by tc02's threads_finished, the engines' file)",
         file=T, targets=TARGETS,
         old="    if !info.is_engine                                      # THE ENGINE TAIL (DIVERGES), see above\n        gd.statistics_threads_finished += 1",
         new="    if info.is_engine                                      # THE ENGINE TAIL (DIVERGES), see above\n        gd.statistics_threads_finished += 1"),
    dict(id="THC2-FP6 freePrologThread! never marks joined_by_creator",
         file=T, targets=TARGETS,
         old="            info.joined_by_creator = true\n",
         new="            nothing\n",
         equivalent="src/pl-thread.jl: nothing reads joined_by_creator (the child statistics are left out, pl_thread_join), and the main "
                    "thread has no record (thread_creator is nothing for a thread created from main)"),
    # halt_grace_time
    dict(id="THC2-HG1 halt_grace_time ignores the flag (aimed by tc16's 2.5)",
         file=T, targets=TARGETS,
         old="    return t === nothing ? 1.0 : Float64(t)\n",
         new="    return 1.0\n"),
    # exitPrologThreads
    dict(id="THC2-EX1 exitPrologThreads has no grace time (aimed by tc16: the wait ends at once, the thread is not yet done)",
         file=T, targets=TARGETS,
         old="        deadline = WallTime() + halt_grace_time(gd, ld)     # get_current_timespec(&deadline); timespec_add_double(...)\n",
         new="        deadline = WallTime()\n"),
    dict(id="THC2-EX2 exitPrologThreads does not count an acknowledgement: it waits the whole grace time (aimed by tc16's `t < 0.9`)",
         file=T, targets=TARGETS,
         old="                canceled -= 1\n",
         new="                nothing\n"),
    dict(id="THC2-EX3 exitPrologThreads sets no EXIT_REQ_PROCESS (aimed by tc16)",
         file=T, targets=TARGETS,
         old="                    tld isa PL_local_data{T} && (tld.thread_exit_requested = EXIT_REQ_PROCESS)\n",
         new="                    nothing\n"),
    dict(id="THC2-EX4 exitPrologThreads asks an engine to end too (aimed by tc16's engine: no acknowledgement, the wait times out)",
         file=T, targets=TARGETS,
         old="                if !info.is_engine\n                    tld = info.thread_data\n",
         new="                if true\n                    tld = info.thread_data\n"),
    dict(id="THC2-EX5 exitPrologThreads skips the last thread (aimed by tc16, tc17)",
         file=T, targets=TARGETS,
         old="    for i in 1:gd.thread.highest_id\n        info = gd.thread.infos[i]\n        if info !== nothing && info.thread_data !== nothing && i != me\n            status = info.status\n",
         new="    for i in 1:(gd.thread.highest_id - 1)\n        info = gd.thread.infos[i]\n        if info !== nothing && info.thread_data !== nothing && i != me\n            status = info.status\n"),
    dict(id="THC2-EX6 exitPrologThreads raises the collector's signal, not SIG_PLHALT (aimed by tc16)",
         file=T, targets=TARGETS,
         old="                    if PL_thread_raise(gd, i, SIG_PLHALT)\n",
         new="                    if PL_thread_raise(gd, i, SIG_GC)\n"),
    dict(id="THC2-EX7 exitPrologThreads keeps a stale acknowledgement (aimed by tc16's put! before the call)",
         file=T, targets=TARGETS,
         old=_DR_LOOP, new=""),
    # updateAlerted
    dict(id="THC2-WA1 updateAlerted sets no ALERT_EXITREQ",
         file=W, targets=TARGETS,
         old="        ld.thread_exit_requested != 0 && (mask |= ALERT_EXITREQ)     # if ( ld->thread.exit_requested ) mask |= ALERT_EXITREQ;\n",
         new="",
         equivalent="src/pl-wam.jl: nothing reads ALERT_EXITREQ (at the pin pl-incl.h defines it and pl-wam.c updateAlerted sets it; no code tests it)"),
]
