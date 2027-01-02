# ORIGINAL: S13HALT2's mutant list — a computing Prolog thread gives its Julia thread away (src/pl-wam.jl `thread_turn_due`), and the end of the process
# asks the threads to end and waits for them without halt/0 too (src/pl-thread.jl `_exit_note_threads!`, `_exit_await_threads`).
# Format: tools/mutate_drive.py's. Verdicts: the battery has not run.
TARGETS = ['test/core_lang/test_s13halt2_wb.jl', 'test/core_lang/test_s13haltw_wb.jl']
H2 = ['test/core_lang/test_s13halt2_wb.jl']
MUTANTS = [
    dict(id='S13HALT2-M1 a computing thread keeps its Julia thread (KILL: the process with eight computing threads does not end)',
         file='src/pl-wam.jl', targets=H2,
         old='    (alarms || thread_turn_due(ld)) && _scheduler_turn()\n',
         new='    alarms && _scheduler_turn()\n'),
    dict(id='S13HALT2-M2 an engine alone reads the clock too (KILL: the turn is due without a second thread)',
         file='src/pl-wam.jl', targets=H2,
         old='    _query_gd(ld).thread.highest_id > 1 || return false\n',
         new=''),
    dict(id='S13HALT2-M3 a turn at every cadence (KILL: a turn is due again within the 10 ms)',
         file='src/pl-wam.jl', targets=H2,
         old='    now - ld.last_turn >= THREAD_TURN_NS || return false\n',
         new=''),
    dict(id='S13HALT2-M4 thread_create/3 does not enter the database (KILL: six threads at work when the process ends without halt/0)',
         file='src/pl-thread.jl', targets=H2,
         old='    _exit_note_threads!(gd)                             # S13HALT2: the end of the process waits for the task\n',
         new=''),
    dict(id='S13HALT2-M5 the hook waits for nothing (KILL: six threads at work when the process ends without halt/0)',
         file='src/pl-thread.jl', targets=H2,
         old='    isempty(gds) || _await_thread_tasks(gds, EXIT_TASK_WAIT)\n',
         new=''),
    dict(id='S13HALT2-M6 only the first database is asked and waited for (KILL: the wait for three ends while the last is at work)',
         file='src/pl-thread.jl', targets=TARGETS,
         old='            busy |= _thread_tasks_at_work!(gd)::Bool\n',
         new='            busy |= gd === gds[1] && _thread_tasks_at_work!(gd)::Bool\n'),
]

# The targets start the kernel in processes of their own: without the precompile workload each compiles what it runs, past the
# tests' time limits, and the starting run ends red.
for row in MUTANTS:
    row["workload"] = "on"
