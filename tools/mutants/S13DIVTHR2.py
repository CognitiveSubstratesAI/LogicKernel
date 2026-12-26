# ORIGINAL: S13DIVTHR2's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DIVTHR2.py: the pending-signal mask, then src/pl-thread.jl from thread_property on, src/pl-mutex.jl and src/pl-atom.jl
# against the C, function by function: the repairs it made. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once),
# `new`, `targets`. NOT RUN (edit-only).
GENL = "test/thread/test_s13genl.jl"
T1 = "test/core_lang/test_thr_t1_class_a_swipl.jl"
T10 = "test/core_lang/test_thr_t10_class_a_swipl.jl"
A24 = "test/core_lang/test_thra24_swipl.jl"
TARGETS = [GENL, T1, T10, A24]
T = "src/pl-thread.jl"
W = "src/pl-wam.jl"
GC = "src/pl-gc.jl"

MUTANTS = [
    dict(id="S13DIVTHR2-1 a raise is a read and a write (KILL ls19b with more than one Julia thread)", file=W, targets=[GENL],
         old="        @atomic ld.gc.sig_pending |= SIGMASK_MASK(sig) ",
         new="        @atomic ld.gc.sig_pending = (@atomic ld.gc.sig_pending) | SIGMASK_MASK(sig) "),
    dict(id="S13DIVTHR2-2 a clear drops every pending signal (KILL ls19, ls19b)", file=GC, targets=[GENL],
         old="    @atomic ld.gc.sig_pending &= ~SIGMASK_MASK(sig) ", new="    @atomic ld.gc.sig_pending &= UInt64(0) "),
    dict(id="S13DIVTHR2-3 a queue wait does not say what it waits on (KILL T1 r09)", file=T, targets=[T1],
         old="    ld.thread_alert_type = wait == QUEUE_WAIT_READ ? ALERT_QUEUE_RD : ALERT_QUEUE_WR\n", new=""),
    dict(id="S13DIVTHR2-4 the end of a queue wait keeps its alert (KILL T1 r09)", file=T, targets=[T1],
         old="    ld.thread_alert_type = 0                        # LD->thread.alert.type = 0\n", new=""),
    dict(id="S13DIVTHR2-5 the alert of a queue wait waits for the queue's lock (KILL T1 r08)", file=T, targets=[T1],
         old="            if type == ALERT_LOCK_CV || trylock(cond)\n                type == ALERT_LOCK_CV && lock(cond) ",
         new="            if true\n                lock(cond) "),
    dict(id="S13DIVTHR2-6 the alert is dropped when the queue's lock is not free (KILL T1 r08)", file=T, targets=[T1],
         old="                Threads.@spawn _alert_broadcast(cond)\n", new="                nothing\n"),
    dict(id="S13DIVTHR2-7 an exception leaves the queued signals unraised (KILL T10 r05)", file=W, targets=[T10],
         old="    updatePendingThreadSignals(ld)                  # O_PLMT\n", new=""),
    dict(id="S13DIVTHR2-8 a signal number for a thread that ended fails (KILL T10 r03)", file=T, targets=[T10],
         old="                PL_thread_raise(ld, info.pl_tid, sig)\n            end\n            PL_UNLOCK(gd, L_THREAD)\n            return FTRUE\n",
         new="                PL_thread_raise(ld, info.pl_tid, sig)\n            end\n            PL_UNLOCK(gd, L_THREAD)\n            return FFALSE\n"),
    dict(id="S13DIVTHR2-9 the empty list is an alias (KILL T10 r03)", file=T, targets=[T10],
         old="        elseif isTextAtom(a)                        # alias name?\n", new="        elseif !is_blob(a)\n"),
    dict(id="S13DIVTHR2-10 the empty list is an engine's alias (KILL A24 r05)", file=T, targets=[A24],
         old="        elseif isTextAtom(symbol)\n", new="        elseif !is_blob(symbol)\n"),
]
