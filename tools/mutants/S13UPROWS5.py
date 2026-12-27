# ORIGINAL: S13UPROWS5's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
CG = "test/core_lang/test_cgc_consider_swipl.jl"
SY = "test/core_lang/test_sys_swipl.jl"
QM = "test/foreign/test_query_out_of_memory.jl"
TARGETS = [CG, SY, QM]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # CG "a new database has nothing erased by the boot in a thread-local predicate"
    m("BOOT-local-instances-stay", "src/pl-qlf.jl",
      "        cleanupLocalDefinitions(gd, ld)\n        pl_garbage_collect_clauses!(gd, ld) ",
      "        pl_garbage_collect_clauses!(gd, ld) ", [CG]),
    # CG "a clause erased in a thread-local predicate counts", SY "every erase path registers its definition"
    m("ERASED-retract-not-counted", "src/pl-proc.jl",
      "    ATOMIC_ADD(gd, Val(:clauses_erased), 1)             # ATOMIC_INC(&GD->clauses.erased)\n", "", [CG, SY]),
    m("ERASED-unlink-not-counted", "src/pl-proc.jl",
      "        ATOMIC_SUB(gd, Val(:clauses_erased), 1)         # ATOMIC_DEC(&GD->clauses.erased)\n", "", [CG, SY]),
    # SY row w3 (abolish/1) and w4
    m("ERASED-bulk-not-counted", "src/pl-proc.jl",
      "        ATOMIC_ADD(gd, Val(:clauses_erased), deleted)\n        ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)\n        (def.flags",
      "        ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)\n        (def.flags", [SY]),
    # QM "the query's goal is watched": the handler's PL_open_query refuses the environment above its foreign frame
    m("ABANDON-environment-stays-deep", "src/pl-wam.jl",
      "    ld.environment_frame = q.frame                  # as after an answer",
      "    # as after an answer", [QM]),
]
