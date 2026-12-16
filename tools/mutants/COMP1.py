# ORIGINAL: COMP1's mutant list — no swipl-devel counterpart.
# tools/mutants/COMP1.py — the mutation battery of COMP1 (pl-comp.c: freeVarDefs, make_atom_reachable with
# mkatom_reach_t), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format:
# tools/mutate_drive.py's (as COMP3B.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and
# `targets`. Killed by test/core_lang/test_comp1_swipl.jl (testsets c01, c02, named in each id's KILL).
# The `old` strings are written against the source as the coding agent left it, BEFORE `tools/warm.sh fmt` ran (it had no
# daemon): RE-FIT any that fmt rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the mutated code is called by no other function (freeVarDefs and make_atom_reachable have no
# caller in the kernel: `make_atom_reachable` serves a callback of `forAtomsInCodes`, on no tip of main), so the step's own
# file is every file that exercises it.
# NOT LISTED (each with its reason):
#   * freeVarDefs's `isempty` guard made always true (`if true`): EQUIVALENT, read not run — `empty!` of an empty `Dict`
#     does nothing (upstream's `if ( ld->comp.vardefs )` skips the same call on NULL, a case the Dict has no value for).
TARGETS = ["test/core_lang/test_comp1_swipl.jl"]
C = "src/pl-comp.jl"
MUTANTS = [
    # ── freeVarDefs ──
    dict(id="COMP1-F1 freeVarDefs empties nothing: the records stay (KILL c01)", file=C,
         old="        empty!(ci.vardefs)                                      # vardefs = NULL, nvardefs = 0, free each, free(vardefs)\n",
         new="        nothing\n"),
    dict(id="COMP1-F2 freeVarDefs empties only an empty table: a table with records is kept (KILL c01)", file=C,
         old="    if !isempty(ci.vardefs)                                     # if ( ld->comp.vardefs )\n",
         new="    if isempty(ci.vardefs)\n"),
    # ── make_atom_reachable ──
    dict(id="COMP1-M1 a built-in atom is stored too (KILL c02: here stays, its cell is untouched)", file=C,
         old="    if indexAtom(a) >= ld.atoms.builtin                         # !isBuiltInAtom(a)\n",
         new="    if true\n"),
    dict(id="COMP1-M2 the atom of index `builtin` counts as built-in: the edge of the range (KILL c02: first_user)", file=C,
         old="    if indexAtom(a) >= ld.atoms.builtin                         # !isBuiltInAtom(a)\n",
         new="    if indexAtom(a) > ld.atoms.builtin\n"),
    dict(id="COMP1-M3 an atom is stored at here == max, one cell past the end (KILL c02: the full stack answers false)", file=C,
         old="        if ctx.here < ctx.max\n",
         new="        if ctx.here <= ctx.max\n"),
    dict(id="COMP1-M4 here does not advance: every atom lands in one cell (KILL c02)", file=C,
         old="            ctx.here += 1\n            return true\n",
         new="            return true\n"),
    dict(id="COMP1-M5 the atom is stored one cell too far (KILL c02)", file=C,
         old="            ld.slots[ctx.here + 1] = a                          # *r->here++ = atom2word(a)\n",
         new="            ld.slots[ctx.here + 2] = a\n"),
    dict(id="COMP1-M6 a full stack answers true (KILL c02)", file=C,
         old="            ctx.here += 1\n            return true\n        end\n        return false\n",
         new="            ctx.here += 1\n            return true\n        end\n        return true\n"),
    dict(id="COMP1-M7 a built-in atom answers false (KILL c02)", file=C,
         old="            ctx.here += 1\n            return true\n        end\n        return false\n    end\n    return true\n",
         new="            ctx.here += 1\n            return true\n        end\n        return false\n    end\n    return false\n"),
]
