# ORIGINAL: S13CLAG's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13CLAG.py - one mutant per place the running engine `ld` is passed towards `unregister_atom` when a clause is freed.
# Format: tools/mutate_drive.py's. Nothing was compiled or run: KILL names what is EXPECTED to fail, the verdicts are the battery's.
# No mutant for keep_clause and its two callers (EQUIVALENT: the kept clause holds every atom of the equal new one, so no count
# reaches 0 there), nor for assert_term!'s redefinition and setDynamicDefinition! refusals (no row reaches them).
TARGETS = ["test/core_lang/test_s13clag_wb.jl"]
P = "src/pl-proc.jl"
C = "src/pl-comp.jl"
W = "src/pl-wam.jl"
H = "src/pl-thread.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13CLAG-callback-no-ld (KILL unregister_atom_clause)", P,
      "    PL_unregister_atom(ctx.atoms, a, ld)\n", "    PL_unregister_atom(ctx.atoms, a)\n"),
    m("S13CLAG-free-no-ld (KILL freeClause!)", P,
      "unregister_atom_clause(a, gd, ld), gd, c, ld)", "unregister_atom_clause(a, gd), gd, c, ld)"),
    m("S13CLAG-gc-no-ld (KILL clause GC)", P,
      "gd === nothing || freeClause!(gd, cl, ld)\n", "gd === nothing || freeClause!(gd, cl)\n"),
    m("S13CLAG-ssu-no-ld (KILL SSU refusal)", P,
      "        freeClause!(gd, clause, ld)                           # freeClause(clause);\n",
      "        freeClause!(gd, clause)                               # freeClause(clause);\n"),
    m("S13CLAG-overrule-no-ld (KILL system predicate not overruled)", C,
      "freeClause!(gd, clause, ld)                         # error: freeClause(clause);\n",
      "freeClause!(gd, clause)                             # error: freeClause(clause);\n"),
    m("S13CLAG-static-no-ld (KILL static refusal)", C,
      "freeClause!(gd, clause, ld)                         # derror: freeClause(clause)\n",
      "freeClause!(gd, clause)                             # derror: freeClause(clause)\n"),
    m("S13CLAG-threadlocal-no-ld (KILL destroyLocalDefinition)", W,
      "freeClause!(gd, cref.clause::Clause{T}, ld)\n", "freeClause!(gd, cref.clause::Clause{T})\n"),
    m("S13CLAG-destroy-all-no-ld (KILL destroyLocalDefinitions)", H,
      "destroyLocalDefinition(gd, def, tid, ld)\n", "destroyLocalDefinition(gd, def, tid)\n"),
]
