# ORIGINAL: S13THRLOC's mutant list - the end of a thread wakes the engine that joins it (src/pl-thread.jl `_task_timedjoin`,
# `pthread_join_interruptible`) and a new thread's state pools hold nothing before their first state (src/pl-incl.jl, src/pl-fli.jl); a
# test tool with no twin in swipl-devel.
# tools/mutants/S13THRLOC.py - format: tools/mutate_drive.py's. KILL names what is expected to fail; the verdicts are the battery's.
J = "test/core_lang/test_thr_t9_class_a_swipl.jl"
L = "test/thread/test_s13thrloc.jl"
TARGETS = [J, L]
H = "src/pl-thread.jl"
I = "src/pl-incl.jl"
F = "src/pl-fli.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


SLICE = "        _task_timedjoin(task, 0.25) && return 0\n"
MUTANTS = [
    m("S13THRLOC-polls (KILL a join wakes at the end of the task: the wait looks each 10 ms again)", H, SLICE,
      "        timedwait(() -> istaskdone(task), 0.25; pollint=0.01) === :ok && return 0\n"),
    m("S13THRLOC-slice-ends-joined (KILL r05: the failed signal handler ends the wait while the task runs)", H,
      "    return istaskdone(task)\nend\n\n# PORT: pl-thread.c pthread_join_interruptible\n",
      "    return true\nend\n\n# PORT: pl-thread.c pthread_join_interruptible\n"),
    m("S13THRLOC-never-over (KILL r05: the slice does not end, so no signal is handled before the task ends)", H,
      "                    _clock_pending(id) || break         # the slice is over\n", "", targets=[L, J]),
    m("S13THRLOC-pool-eager (KILL a pool of a new engine holds nothing)", I,
      "    foreign_state_pool{S}() where {S} = new{S}(0)\n",
      "    foreign_state_pool{S}() where {S} = new{S}(0, S[], Int[])\n"),
    m("S13THRLOC-pool-remade (KILL a pool of a new engine holds nothing: the freed record is handed out again)", F,
      "    if !isdefined(pool, :states)                        # the pool's first state\n",
      "    if pool.live == 1\n"),
]
