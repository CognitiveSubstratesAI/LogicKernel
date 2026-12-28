"""Mutants of S13GCT8 (the running totals of the clause collector): a total that is not moved, moved by the wrong amount, or a request made twice.

KILL names the testset of test/core_lang/test_s13gct8_swipl.jl expected to fail; nothing was run, the verdicts are the battery's. The totals are
also read by test_cgc_consider_swipl.jl; the clause-collector files run the unlinking and the registration (audit D-0238).
"""

T = "test/core_lang/test_s13gct8_swipl.jl"
TC = "test/core_lang/test_cgc_consider_swipl.jl"
TARGETS = [T, TC, "test/core_lang/test_proc1_swipl.jl", "test/core_lang/test_proc6_swipl.jl", "test/core_lang/test_pr1_swipl.jl",
           "test/core_lang/test_erased_clauses_swipl.jl", "test/core_lang/test_s13gct1_swipl.jl", "test/core_lang/test_s13gct6_swipl.jl",
           "test/db/test_update_view_gc.jl"]
P = "src/pl-proc.jl"
R = "src/pl-prims.jl"


def m(i, file, old, new):
    return dict(id="S13GCT8-" + i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("A1 compileClause does not count the clause's code words (KILL s8 assert)", "src/pl-comp.jl",
      "    ATOMIC_ADD(gd, Val(:statistics_codes), length(cl.codes))    # ATOMIC_ADD(&GD->statistics.codes, clause.code_size)\n", ""),
    m("A2 assertDefinition! does not count the clause of a registered predicate (KILL s8 assert)", P,
      "        (def.flags & P_DIRTYREG) != 0 && ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC", "        # ATOMIC_INC"),
    m("A3 assertDefinition! counts the clause of an unregistered predicate (KILL s8 assert)", P,
      "        (def.flags & P_DIRTYREG) != 0 && ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC",
      "        ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC"),
    m("R1 retract_clause! counts no erased bytes (KILL s8 retract)", P,
      "    ATOMIC_ADD(gd, Val(:clauses_erased_size), size)     # ATOMIC_ADD(&GD->clauses.erased_size, size)\n", ""),
    m("R2 retract_clause! leaves the clause in `dirty` (KILL s8 retract)", P,
      "    (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), 1)     # ATOMIC_DEC(&GD->clauses.dirty)\n", ""),
    m("C1 release_clause! keeps the bytes of an unlinked clause (KILL s8 load, s8 collect)", P,
      "        ATOMIC_SUB(gd, Val(:clauses_erased_size), size)\n        ATOMIC_SUB(gd, Val(:clauses_erased), 1)         # ATOMIC_DEC(&GD->clauses.erased)\n        freeClause!(gd, cl, ld)\n", "        ATOMIC_SUB(gd, Val(:clauses_erased), 1)         # ATOMIC_DEC(&GD->clauses.erased)\n        freeClause!(gd, cl, ld)\n"),
    m("C2 unallocClause! keeps the code words of a freed clause (KILL s8 collect)", P,
      "    ATOMIC_SUB(gd, Val(:statistics_codes), length(c.codes)) ", "    nothing "),
    m("U1 unregisterDirtyDefinition! leaves the clauses in `dirty` (KILL s8 load, s8 collect)", P,
      "            clear(def, P_DIRTYREG)\n            ATOMIC_SUB(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))\n",
      "            clear(def, P_DIRTYREG)\n"),
    m("Q1 registerDirtyDefinition! asks again for a collection already asked for (KILL s8 request)", P,
      "    if !isSignalledGCThread(ld, SIG_CLAUSE_GC) &&       # already asked for\n", "    if true &&\n"),
    m("Q2 registerDirtyDefinition! asks while a collection runs (KILL s8 request)", P,
      "        !(@atomic gd.clauses_cgc_active) &&             # currently running\n", ""),
    m("Q3 registerDirtyDefinition! goes on with an engine without a database (KILL s8 request, second testset: an error)", P,
      "    (ld === nothing || ld.GD === nothing) && return nothing\n    if !isSignalledGCThread(",
      "    ld === nothing && return nothing\n    if !isSignalledGCThread("),
    m("S1 statistics(codes) is 0 (KILL s8 statistics(codes))", R,
      "        v.i = _query_gd(ld).statistics_codes\n", "        v.i = 0\n"),
]

# removeClausesPredicate! and reconsultFinalizePredicate share the text of their updates: each anchor takes the lines around it.
_MEM = ("        ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)\n"
        "        (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), deleted)\n"
        "        registerErasedClauses(gd, ld, def, deleted)     # SYNC: 10.1.21\n    end\n    return deleted\n")
MUTANTS += [
    m("P1 removeClausesPredicate! counts no erased bytes (KILL s8 abolish)", P, _MEM, _MEM.split("\n", 1)[1]),
    m("P2 removeClausesPredicate! leaves the clauses in `dirty` (KILL s8 abolish)", P, _MEM,
      _MEM.replace("        (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), deleted)\n", "")),
    m("F1 reconsultFinalizePredicate counts no erased bytes (KILL s8 reload)", P,
      "            ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)\n            was_dirty", "            was_dirty"),
]
