# ORIGINAL: S13IOTHR's mutant list. tools/mutants/S13IOTHR2.py - the thread of Julia's event loop (src/pl-main.jl) and the turn of the loop
# taken by thread 1 (src/pl-setup.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once), `new`, `targets`.
# TARGETS (audit D-0238): the file that asks for the thread. The waits themselves do not change with a mutant here: they are Julia's.
TS = [
    "test/library/test_s13iothr_waits_swipl.jl",
]
TARGETS = TS
M = "src/pl-main.jl"
S = "src/pl-setup.jl"
CALL = "    gd.halt_exit && start_io_thread()"
MUTANTS = [
    dict(id="S13IOTHR2-1 no thread is made though one was asked for (KILL the eight waits on the loop: late)",
         file=M, targets=TS, old="    _make_io_thread_masked()\n    return io_loop_elsewhere(10.0)\n", new="    return true\n"),
    dict(id="S13IOTHR2-2 `main` does not ask for the thread (KILL row main)",
         file=M, targets=TS, old=CALL, new="    false && start_io_thread()"),
    dict(id="S13IOTHR2-3 an embedded kernel gets the thread from `main` too (KILL row embedded_main)",
         file=M, targets=TS, old=CALL, new="    start_io_thread()"),
    dict(id="S13IOTHR2-4 the new thread takes thread 1's mask as it is (KILL row mask: after 2)",
         file=M, targets=TS, old="map(sig -> _os_sigmask(0, sig), OS_SIGNALS_LISTENED)",
         new="map(sig -> true, OS_SIGNALS_LISTENED)"),
    dict(id="S13IOTHR2-5 thread 1 does not get its mask back (KILL row mask: first_still_open)",
         file=M, targets=TS, old="            blocked[i] || _os_sigmask(1, OS_SIGNALS_LISTENED[i])\n",
         new="            blocked[i]\n"),
    dict(id="S13IOTHR2-6 the turn of thread 1 is `jl_process_events` again, nothing with the loop elsewhere (KILL row order)",
         file=S, targets=TS, old="        uv_turn!()\n    end\n",
         new="        ccall(:jl_process_events, Cint, ())\n    end\n"),
]
