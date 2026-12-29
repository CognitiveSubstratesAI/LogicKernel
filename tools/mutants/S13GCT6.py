"""Mutants of S13GCT6 (clause GC marks the frames and the predicate references of every running engine).

No row for the order of store and re-check in `setGenerationFrame` and `pushPredicateAccessObj!`, nor for `_membarrier`: they matter only
when a collection starts between two instructions of another thread, so no run kills them for certain.
"""

T = "test/core_lang/test_s13gct6_swipl.jl"
A = "test/core_lang/test_thr_a15_swipl.jl"
C = "test/db/test_clause_swipl.jl"
TARGETS = [T, A, C]
TH = "src/pl-thread.jl"
G = "src/pl-gc.jl"

MUTANTS = [
    dict(id="GCT6-M1 clause GC marks its own engine only (KILL g1-g3: nothing is pending during the enumeration)", file="src/pl-proc.jl",
         targets=TARGETS, old="    forThreadLocalDataUnsuspended(\n"
                              "        ld, (e, starts) -> markPredicatesInEnvironments!(e, gd, starts), tr_starts\n"
                              "    )\n", new=""),
    dict(id="GCT6-M2 the predicate references are not marked (KILL g2, g3)", file=G, targets=TARGETS,
         old="    markAccessedPredicates!(ld, gd)\n    return nothing", new="    return nothing"),
    dict(id="GCT6-M3 a transaction's start is not marked (KILL the transaction row)", file=G, targets=TARGETS,
         old="    if gen_start != 0  ", new="    if false  "),
    dict(id="GCT6-M4 the frame vector grows without the scan lock (KILL the lock row)", file=G, targets=TARGETS,
         old="""    enterGC(ld)
    try
        _resize_local_entered!(ld, size)
    finally
        leaveGC(ld)
    end
""", new="""    _resize_local_entered!(ld, size)
"""),
    dict(id="GCT6-M5 an out-of-order pop leaves the entries above it (KILL the block row)", file=TH, targets=TARGETS,
         old="                while top < last\n                    _set_def_ref!", new="                while false\n                    _set_def_ref!"),
    dict(id="GCT6-M6 a popped reference is not cleared (KILL the block row)", file=TH, targets=TARGETS,
         old="""    if def_ref(refs, top).predicate === def
        _set_def_ref!(refs, top, definition_ref{T}(nothing, gen_t(0)))
""", new="""    if def_ref(refs, top).predicate === def
"""),
]
