"""Mutants of S13GCT12: the collections the engine asks for by itself, and the signal under the predicate lock.

KILL names the testset expected to fail; nothing was run, the verdicts are the battery's. B1 is a race: r03 meets it in some rounds, not in all.
"""

T8 = "test/core_lang/test_s13gct8_swipl.jl"
WB = "test/thread/test_s13gct12_wb.jl"
TARGETS = [T8, WB, "test/core_lang/test_cgc_consider_swipl.jl", "test/core_lang/test_thr_a19_swipl.jl",
           "test/thread/test_s13gct7_swipl.jl", "test/thread/test_s13gct10_wb.jl", "test/core_lang/test_s13gct1_swipl.jl",
           "test/core_lang/test_s13gct6_swipl.jl"]
P = "src/pl-proc.jl"
H = "src/pl-thread.jl"


def m(i, file, old, new):
    return dict(id="S13GCT12-" + i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("C1 considerClauseGC! runs the space test with factor 0 (KILL s8 churn, space factor 0 and no second test)", P,
      "    if gd.clauses_cgc_space_factor > 0\n", "    if gd.clauses_cgc_space_factor >= 0\n"),
    m("C2 considerClauseGC! never asks on the space test (KILL s8 churn, no collector thread)", P,
      "        if pending > codesize ÷ UInt(gd.clauses_cgc_space_factor) &&\n",
      "        if false && pending > codesize ÷ UInt(gd.clauses_cgc_space_factor) &&\n"),
    m("C3 considerClauseGC! never asks on the skipped clauses (KILL s8 churn, space factor 0, the second test)", P,
      "        return rgc && gd.halt_cleaning == CLN_NORMAL\n", "        return false\n"),
    m("Q1 registerDirtyDefinition! considers and does not signal (KILL s8 churn, r01)", P,
      "        considerClauseGC!(gd, ld)\n        signalGCThread(ld, SIG_CLAUSE_GC)\n", "        considerClauseGC!(gd, ld)\n"),
    m("A1 abolishProcedure! removes the clauses, and so signals, outside L_PREDICATE (KILL r01)", P,
      "            removeClausesPredicate!(gd, ld, def, 0, false)\n            _setDynamicDefinition!(gd, def, false, ld)",
      "            PL_UNLOCK(gd, L_PREDICATE)\n            removeClausesPredicate!(gd, ld, def, 0, false)\n"
      "            PL_LOCK(gd, L_PREDICATE)\n            _setDynamicDefinition!(gd, def, false, ld)"),
    m("T1 signalGCThread does not enter the main engine, so its record names none (KILL r01)", H,
      "        _set_main_engine!(gd, ld)                   # threads[1]->thread_data, set upstream at initPrologThreads\n", ""),
    m("B1 GCthread starts a collector while a start is under way (KILL r03)", H,
      "            if !ts.gc_starting                      # COMPARE_AND_SWAP_INT", "            if true                                 # COMPARE_AND_SWAP_INT"),
]
