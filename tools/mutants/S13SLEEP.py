# ORIGINAL: S13SLEEP's mutant list. tools/mutants/S13SLEEP.py - the wait of `Pause` (src/os/pl-os.jl), whose end comes from a thread of
# the system and not from Julia's event loop. Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once), `new`, `targets`.
# TARGETS (audit D-0238): the files that reach `Pause`.
TS = [
    "test/library/test_s13sleep_wb.jl",
]
TARGETS = TS
F = "src/os/pl-os.jl"
MUTANTS = [
    dict(id="S13SLEEP-1 the end of the wait is a Timer of the event loop again (KILL the three rows: each ends when thread 1 leaves C)",
         file=F, targets=TS,
         old="    id = _clock_arm(cond, seconds)\n",
         new="    Timer(_ -> (lock(cond); try notify(cond) finally unlock(cond) end), seconds)\n    wait(cond)\n    return nothing\n    id = _clock_arm(cond, seconds)\n"),
]
