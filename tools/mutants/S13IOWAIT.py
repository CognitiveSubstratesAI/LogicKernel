# ORIGINAL: S13IOWAIT's mutant list - the timed waits that end by the clock thread (src/os/pl-os.jl) and not by Julia's event loop; no
# swipl-devel counterpart. tools/mutants/S13IOWAIT.py - format: tools/mutate_drive.py's. KILL names what is expected to fail.
W = "test/library/test_s13iowait_wb.jl"
R = "test/library/test_s13iothr_swipl.jl"
M = "test/thread/test_s13thrloc.jl"
TARGETS = [W, R, M]


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


T = "src/pl-thread.jl"
TIMER = "Timer(_ -> (lock({c}); try notify({c}) finally unlock({c}) end), {s})\n"
MUTANTS = [
    m("S13IOWAIT-message (KILL the message row and msg in mode c: a Timer ends the slice again)", T,
      "        id = _clock_arm(cond, timespec_diff(api_timeout, now))\n",
      "        id = _clock_arm(cond, 1.0e9)\n        "
      + TIMER.format(c="cond", s="min(timespec_diff(api_timeout, now), 1.0e12)"), [W, R]),
    m("S13IOWAIT-mutex (KILL the mutex row)", "src/pl-mutex.jl",
      "            id = _clock_arm(sm.cond, timespec_diff(deadline, now))\n",
      "            id = _clock_arm(sm.cond, 1.0e9)\n            "
      + TIMER.format(c="sm.cond", s="timespec_diff(deadline, now)"), [W]),
    m("S13IOWAIT-join (KILL the join row)", T,
      "            id = _clock_arm(ended, seconds)             # not a `Timer`: see src/os/pl-os.jl\n",
      "            id = _clock_arm(ended, 1.0e9)\n            "
      + "Timer(_ -> (lock(ended); try _clock_disarm(id); notify(ended) finally unlock(ended) end), seconds)\n", [W, M]),
    m("S13IOWAIT-pwait (KILL pwait in mode c: process_wait pauses with sleep again)", "src/os/pl-spawn.jl",
      "            _pause_wait(c, pause / 1000)\n", "            sleep(pause / 1000)\n", [R]),
    m("S13IOWAIT-held (KILL the held lock's row: the wait is dropped unnotified)", "src/os/pl-os.jl",
      "                next = min(next, now + 1_000_000)\n                i += 1\n",
      "                deleteat!(clock.waits, i)\n", [W]),
    m("S13IOWAIT-disarm (KILL one wait is armed, pending and dropped once)", "src/os/pl-os.jl",
      "                deleteat!(clock.waits, i)\n                pending = true\n",
      "                pending = true\n", [W]),
]

# The targets start the kernel in processes of their own: without the precompile workload each compiles what it runs, past the
# tests' time limits, and the starting run ends red.
for row in MUTANTS:
    row["workload"] = "on"
