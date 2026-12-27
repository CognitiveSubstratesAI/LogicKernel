# ORIGINAL: S13HALTW's mutant list — the exit after halt/1 waits for the thread tasks at work (src/pl-global.jl `_halt_exit!`, src/pl-thread.jl `_await_thread_tasks`).
# Format: tools/mutate_drive.py's. Verdicts: the battery has not run.
TARGETS = ['test/core_lang/test_s13haltw_wb.jl']
MUTANTS = [
    dict(id='S13HALTW-M1 the process ends without the wait (KILL: the child process has compiled fewer than its 60 functions when it ends)',
         file='src/pl-global.jl', targets=TARGETS,
         old='            _await_thread_tasks(gd, EXIT_TASK_WAIT)\n',
         new=''),
    dict(id='S13HALTW-M2 a thread that starts its goal during the wait is not asked to end (KILL: hw_loop runs to the limit)',
         file='src/pl-thread.jl', targets=TARGETS,
         old='                tld.thread_exit_requested = EXIT_REQ_PROCESS\n                PL_thread_raise(ld, i, SIG_PLHALT)\n            end\n',
         new='            end\n'),
    dict(id='S13HALTW-M3 the wait has no limit (KILL: the task at work ends it, after 2 seconds; the process held in a C call ends after a minute)',
         file='src/pl-thread.jl', targets=TARGETS,
         old='        (time_ns() - t0) / 1.0e9 >= limit && return false\n',
         new=''),
]
