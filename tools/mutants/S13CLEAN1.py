# ORIGINAL: S13CLEAN1's mutant list (PL_cleanup and its reclaim block, src/pl-init.jl; freePrologLocalData!, src/pl-setup.jl) — no swipl-devel counterpart.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once in its file), `new`, `targets`. NOT RUN YET (edit-only).
# TARGETS (audit D-0238): the step's file and every test file that calls PL_cleanup or halts a database.
S = "test/core_lang/test_s13clean1_swipl.jl"
TARGETS = [
    S,
    "test/core_lang/test_halt_swipl.jl",
    "test/core_lang/test_lb7_swipl.jl",
    "test/core_lang/test_s13prof1_swipl.jl",
    "test/core_lang/test_s13gct8_swipl.jl",
    "test/core_lang/test_setup1_swipl.jl",
    "test/files/test_tmp_files_swipl.jl",
    "test/library/test_s13ctime_swipl.jl",
    "test/library/test_s13cproc_swipl.jl",
    "test/thread/test_s13gct7_swipl.jl",
    "test/thread/test_s13gct10_wb.jl",
    "test/core_lang/test_s13rows12_wb.jl",
]
IN = "src/pl-init.jl"
SU = "src/pl-setup.jl"


def m(name, file, old, new, targets=TARGETS):
    return dict(id="S13CLEAN1-" + name, file=file, old=old, new=new, targets=targets)


def gone(k, line, what):
    return m("%s the reclaim leaves %s" % (k, what), IN, "\n    " + line + "\n    ", "\n    ")


MUTANTS = [
    m("P1 the memory is never reclaimed", IN,
      "        reclaim_memory && _reclaim_memory!(gd, ld)\n", ""),
    m("P2 a halt without the wish reclaims too", IN,
      "        reclaim_memory && _reclaim_memory!(gd, ld)\n", "        _reclaim_memory!(gd, ld)\n"),
    m("P3 the global data is not zeroed", IN,
      "    reclaim_memory && _zero_global_data!(gd)", "    false && _zero_global_data!(gd)"),
    m("P4 success is reported as failure", IN,
      "return reclaim_memory == asked_reclaim_memory ? PL_CLEANUP_SUCCESS : PL_CLEANUP_FAILED",
      "return reclaim_memory != asked_reclaim_memory ? PL_CLEANUP_SUCCESS : PL_CLEANUP_FAILED"),
    m("P5 debug mode stays on", IN,
      "        debugmode(ld, false, nothing, UInt32(0))            # avoid recursive tracing\n", "", TARGETS[-1:]),
    m("P6 the streams stay open where the memory is reclaimed", IN,
      "        if ends\n            dieIO(ld) ", "        if false\n            dieIO(ld) "),
    m("P7 the streams are closed where the halt returns", IN,
      "        if ends\n            dieIO(ld) ", "        if true\n            dieIO(ld) "),
    m("P8 L_INIT is never released", IN,
      "        PL_UNLOCK(gd, L_INIT)                               # requires GD->thread.enabled\n", ""),
    m("P9 the stacks are emptied under a query that goes on", IN,
      "        ends && emptyStacks!(ld)                            # no need", "        emptyStacks!(ld)                            # no need"),
    gone("R1", "cleanupOs(ld)", "the directory cache"),
    gone("R2", "cleanupModules!(gd, ld)", "the modules"),
    gone("R3", "cleanupPrologFlags!(gd, ld)", "the Prolog flags"),
    gone("R4", "cleanupFlags(gd)", "the flags"),
    gone("R5", "cleanupRecords(gd)", "the records"),
    gone("R6", "freePrologLocalData!(ld)", "the local data"),
    gone("R7", "cleanupFunctors(gd.functors)", "the functors"),
    gone("R8", "cleanupSourceFiles!(gd)", "the source files"),
    m("R9 the reclaim leaves the threads' tables", IN, "    cleanupThreads!(gd)  ", "    nothing  "),
    m("R10 the reclaim leaves the locales", IN, "    cleanupLocale(gd)  ", "    nothing  "),
    m("R11 the reclaim leaves the atoms", IN,
      "    cleanupAtoms(gd.atoms, nothing, w -> _ask_agc_hook(atomValue(gd.atoms, w), may_free))\n", ""),
    m("R12 the reclaim leaves the stacks", IN, "        freeStacks!(ld)\n", ""),
    m("Z1 the database stays initialised with threads enabled", IN, "    gd.thread_enabled = false\n", ""),
    m("Z2 the clause references stay", IN, "    empty!(gd.clause_refs)\n", ""),
    m("L1 the global variables of an ended thread stay", SU, "    destroyGlobalVars!(ld)                                  # destroyHTable", "    nothing  # destroyHTable"),
    m("L2 the cells of the cycle stack stay", SU, "    empty!(ld.cycle_vstack)  ", "    nothing  "),
]
