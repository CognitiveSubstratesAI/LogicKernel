# ORIGINAL: LEFT2's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFT2.py — the mutation battery of LEFT2 (pl-comp.c: make_atoms_reachable), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as COMP1.py): `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Killed by
# test/core_lang/test_left2_atoms_reachable.jl (testsets l01..l06, named in each id's KILL).
# The `old` strings are written against the source as the coding agent left it, BEFORE `tools/warm.sh fmt` ran (it had no
# daemon): RE-FIT any that fmt rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the mutated code is called by no other function (make_atoms_reachable has no caller in the
# kernel: its one caller upstream is compiled out on LP64), so the step's own file is every file that exercises it.
# NOT LISTED (each with its reason):
#   * the `::PL_global_data{T}` assertion on `ld.GD` removed: EQUIVALENT, read not run — a type assertion on a field
#     that is that type alters nothing but the inferred type.
#   * the body of make_atom_reachable and of forAtomsInCodes: mutated in COMP1.py and COMPGAP1.py; only the glue is here.
TARGETS = ["test/core_lang/test_left2_atoms_reachable.jl"]
C = "src/pl-comp.jl"
MUTANTS = [
    dict(id="LEFT2-M1 the first atom lands one cell after the one it should: here starts at base + 1 (KILL l01)", file=C,
         old="    ctx = mkatom_reach_t(base, ld.lMax)",
         new="    ctx = mkatom_reach_t(base + 1, ld.lMax)"),
    dict(id="LEFT2-M2 the end is lMax - 1: an exactly full stack is refused (KILL l04: three atoms, three cells)", file=C,
         old="    ctx = mkatom_reach_t(base, ld.lMax)",
         new="    ctx = mkatom_reach_t(base, ld.lMax - 1)"),
    dict(id="LEFT2-M3 the end is lMax + 1: one cell past the stack is written (KILL l04: one cell short)", file=C,
         old="    ctx = mkatom_reach_t(base, ld.lMax)",
         new="    ctx = mkatom_reach_t(base, ld.lMax + 1)"),
    dict(id="LEFT2-M4 a stack that is full answers the position, not nothing (KILL l04, l06)", file=C,
         old="    return nothing                                              # return NULL\n",
         new="    return ctx.here                                             # return NULL\n"),
    dict(id="LEFT2-M5 the answer is base, not the position after the last cell (KILL l01, l03, l05, l06)", file=C,
         old="size, ffunc, ld) && !full[]\n        return ctx.here ",
         new="size, ffunc, ld) && !full[]\n        return base "),
    dict(id="LEFT2-M6 the walk's answer is read the wrong way round (KILL l01: every walk that is true answers nothing)", file=C,
         old="    if for_atoms_in_codes(func, gd, PC, size, ffunc, ld) && !full[]\n",
         new="    if !for_atoms_in_codes(func, gd, PC, size, ffunc, ld)\n"),
    dict(id="LEFT2-M7 the walk is two words short (KILL l01: the last atom is not pushed; l05)", file=C,
         old="    if for_atoms_in_codes(func, gd, PC, size, ffunc, ld) && !full[]\n",
         new="    if for_atoms_in_codes(func, gd, PC, size - 2, ffunc, ld)\n"),
    dict(id="LEFT2-M8 the walk is two words long (KILL l05: size 4 reaches the third atom)", file=C,
         old="    if for_atoms_in_codes(func, gd, PC, size, ffunc, ld) && !full[]\n",
         new="    if for_atoms_in_codes(func, gd, PC, size + 2, ffunc, ld)\n"),
    dict(id="LEFT2-M9 the walk starts at the clause's first word, not at PC (KILL l05: a start in the middle)", file=C,
         old="    if for_atoms_in_codes(func, gd, PC, size, ffunc, ld) && !full[]\n",
         new="    if for_atoms_in_codes(func, gd, Code{T}(PC.codes, PC.literals, 1), size, ffunc, ld)\n"),
    dict(id="LEFT2-M10 the callback pushes nothing: it answers true for every atom (KILL l01)", file=C,
         old="    func = a -> make_atom_reachable(ld, a, ctx)\n",
         new="    func = a -> true\n"),
    dict(id="LEFT2-M11 the callback gets a new context per atom: every atom lands in the same cell (KILL l01)", file=C,
         old="    func = a -> make_atom_reachable(ld, a, ctx)\n",
         new="    func = a -> make_atom_reachable(ld, a, mkatom_reach_t(base, ld.lMax))\n"),
    dict(id="LEFT2-M12 the callback answers false after the first atom: the walk stops there (KILL l01)", file=C,
         old="    func = a -> make_atom_reachable(ld, a, ctx)\n",
         new="    func = a -> (make_atom_reachable(ld, a, ctx); false)\n"),
    dict(id="LEFT2-M13 the walk reads the literal table of another database (KILL l06: the B_UNIFY_VC atom's word; three pad atoms in the engine's table number it later than a fresh table would)", file=C,
         old="    gd = ld.GD::PL_global_data{T}\n",
         new="    gd = PL_global_data{T}()\n"),
]
