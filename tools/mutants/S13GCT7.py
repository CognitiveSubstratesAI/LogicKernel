# ORIGINAL: the mutant list of S13GCT7 (GCmain, GCthread's start, info.cancel, the clean-up with a live collector) — LK-ONLY.
# Format: tools/mutate_drive.py's `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. Written, not run.
TH = "src/pl-thread.jl"
T7 = "test/thread/test_s13gct7_swipl.jl"
TARGETS = [T7, "test/core_lang/test_thr_a18_swipl.jl", "test/core_lang/test_thr_a19_swipl.jl"]


def m(i, old, new):
    return dict(id="S13GCT7-" + i, file=TH, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("M1 one Julia thread starts a collector task (KILL r06)", "if Threads.nthreads() > 1\n", "if Threads.nthreads() > 0\n"),
    m("M2 no thread is ever started (KILL r01)", "if Threads.nthreads() > 1\n", "if Threads.nthreads() > typemax(Int) - 1\n"),
    m("M3 the collector has no alias (KILL r01 props)", '    attrs.alias = "gc"\n', ""),
    m("M4 the collector is detached (KILL r01 props, stop)", "attrs.flags = PL_THREAD_NO_DEBUG | PL_THREAD_NOT_DETACHED", "attrs.flags = PL_THREAD_NO_DEBUG"),
    m("M5 the collector can be debugged (KILL r01 props)", "attrs.flags = PL_THREAD_NO_DEBUG | PL_THREAD_NOT_DETACHED", "attrs.flags = PL_THREAD_NOT_DETACHED"),
    m("M6 the collector's class is user (KILL r01 props)", '    attrs.thread_class = "system"\n', ""),
    m("M7 GC_id is not set (KILL r01)", "                ts.gc_id = PL_thread_self(ld)           # GC_id = PL_thread_self()\n", ""),
    m("M8 GC_id stays after the end (KILL r01, r03)", "                    ts.gc_id = 0                        # GC_id = 0\n", "                    nothing\n"),
    m("M9 no cancel function (KILL r01, r03)", "                info.cancel = cancelGCThread\n", ""),
    m("M10 the completion is not recorded (KILL r01 join)", "                set_thread_completion(gd, ld, info, rc, ld.exception_term)\n            finally", "            finally"),
    m("M11 the engine is not destroyed (KILL r03: the record is not freed)", "            finally\n                PL_thread_destroy_engine()\n", "            finally\n"),
    m("M12 a joinable attached thread has no task (KILL r01 stop)", "    info.detached || (info.task = current_task())   # what pthread_join(info->tid) waits for\n", ""),
    m("M13 a cancelled thread gets the signal too (KILL r05)", "                        canceled += 1\n                        continue\n", "                        canceled += 1\n"),
    m("M14 a cancelled and joined thread gets the signal too (KILL r05)", "                    elseif how == PL_THREAD_CANCEL_JOINED\n                        continue\n", ""),
    m("M15 the cancel function is not called (KILL r03, r05)", "                if cancel !== nothing\n                    how", "                if false\n                    how"),
    m("M16 the main engine is not entered by the signal (KILL r04)", "        _set_main_engine!(gd, ld)                   # threads[1]->thread_data, set upstream at initPrologThreads\n        tid", "        tid"),
]
