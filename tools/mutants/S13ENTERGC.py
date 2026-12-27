# ORIGINAL: the mutant list of S13ENTERGC (enterGC / leaveGC and the vectors that grow under the scan lock) — LK-ONLY.
# Format: tools/mutate_drive.py's `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. Written, not run.
GD = "src/pl-gcdriver.jl"
GC = "src/pl-gc.jl"
AL = "src/pl-alloc.jl"
RD = "src/pl-read.jl"
TH = "src/pl-thread.jl"
SE = "src/pl-setup.jl"
WB = "test/core_lang/test_s13entergc_wb.jl"
T6 = "test/core_lang/test_s13gct6_swipl.jl"
TA = "test/thread/test_s13gct10_wb.jl"
TD = "test/core_lang/test_gc_driver.jl"
TS = "test/core_lang/test_slot_words.jl"
TARGETS = [WB, T6, TA, TD, TS]


def m(i, file, old, new):
    return dict(id="S13ENTERGC-" + i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("M1 enterGC takes no lock, leaveGC releases none (KILL the nesting row)", GD,
      "    if ld.gc.active == 0                                # if ( !LD->gc.active )\n", "    if false\n"),
    m("M2 every enterGC takes the lock (KILL the nesting row: it stays locked after the last leaveGC)", GD,
      "    if ld.gc.active == 0                                # if ( !LD->gc.active )\n", "    if true\n"),
    m("M3 the first leaveGC releases (KILL the nesting row)", GD,
      "    if ld.gc.active == 0                                # if ( --LD->gc.active == 0 )\n", "    if islocked(ld.scan_lock)\n"),
    m("M4 a collection does not enter (KILL 'does not start: a collection')", GD,
      """    enterGC(ld)
    try
        blockSignals(ld, saved_sigmask)             # blockSignals(&LD->gc.saved_sigmask)
        try
            prof_node = _garbageCollect_entered!(
                ld, vm, safeLTop, prof_def, minor, vmi_state_of
            )
        finally
            unblockSignals(saved_sigmask)           # unblockSignals(&LD->gc.saved_sigmask)
        end
    finally
        leaveGC(ld)
    end
""", "    prof_node = _garbageCollect_entered!(ld, vm, safeLTop, prof_def, minor, vmi_state_of)\n"),
    m("M5 a collection that throws keeps the lock (KILL the error row)", GD,
      """    finally
        leaveGC(ld)
    end

    stats = gc_stat_end!""", """    catch
        rethrow()
    end
    leaveGC(ld)

    stats = gc_stat_end!"""),
    m("M6 the global stack grows without the lock (KILL 'the global stack's vector')", AL,
      """    enterGC(ld)                                                  # atom-gc synchronisation: the vector is replaced
    try
        resize!(ld.gstack, n)
    finally
        leaveGC(ld)
    end
""", "    resize!(ld.gstack, n)\n"),
    m("M8 grow_stacks does not enter (KILL 'grow_stacks')", GC,
      """    enterGC(ld)                                     # atom-gc synchronisation
    try
        blockSignals(ld, mask)
        try
            blockGC(ld, 0)                          # avoid recursion due to
            try
                clearGcSignal!(ld, SIG_GC)          # PL_clearsig(SIG_GC)
                return _shift_stacks!(
                    ld, lchanged ? lsize : -1, gchanged ? gsize : -1, tchanged ? tsize : -1
                )
            finally
                unblockGC(ld, 0)
            end
        finally
            unblockSignals(mask)
        end
    finally
        leaveGC(ld)
    end
""", "    return _shift_stacks!(ld, lchanged ? lsize : -1, gchanged ? gsize : -1, tchanged ? tsize : -1)\n"),
    m("M10 the local stack is replaced without the lock (KILL 'the local stack')", GC,
      """    enterGC(ld)
    try
        _resize_local_entered!(ld, size)
    finally
        leaveGC(ld)
    end
""", "    _resize_local_entered!(ld, size)\n"),
    m("M11 the stacks of an ending thread are freed without the lock (KILL 'the end of its thread')", TH,
      """        lock(ld.scan_lock)                              # simpleMutexLock(&ld->thread.scan_lock)
        try
            freeStacks!(ld)                             # WITH_LD(ld) freeStacks()
        finally
            unlock(ld.scan_lock)                        # simpleMutexUnlock(&ld->thread.scan_lock)
        end
""", "        freeStacks!(ld)\n"),
    m("M12 an ending thread keeps its stacks (KILL 'the end of its thread', 'leaves no stacks')", TH,
      "            freeStacks!(ld)                             # WITH_LD(ld) freeStacks()\n",
      "            nothing\n"),
    m("M13 the local stack goes only with a used global stack (KILL 'leaves no stacks')", SE,
      " || !isempty(ld.slots) || ld.gTop != 0    # if ( gBase ): the local stack is in that block\n",
      " || ld.gTop != 0\n"),
]
