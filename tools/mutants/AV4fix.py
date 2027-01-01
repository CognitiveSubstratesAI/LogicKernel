# ORIGINAL: the FIXED step's mutant list (found by AV4's run) — no swipl-devel counterpart.
# tools/mutants/AV4fix.py — the mutation battery of the FIXED step "attributed variables as sub-goal arguments of
# control constructs" (pl-comp.c localGoal: an attvar argument is an argvar, :1116-1119, whose cell is a reference
# to it, :3178-3179; in goal position it is not callable, :901, :3557-3558), run ONCE, in CI. The format is
# tools/mutate_drive.py's. Killed by test/core_lang/test_attvar_wakeup.jl (rows lg01-lg07).
TARGETS = ["test/core_lang/test_attvar_wakeup.jl"]
T = TARGETS
C = "src/pl-comp.jl"
MUTANTS = [
    dict(id="AV4fix-M1 an attributed variable of a goal is a variable (a compound to the walk before)", file=C, targets=T,
         old="    return t.kind == DU_ATTVAR | CT_LOCAL ? EXPR : VAR\n",
         new="    return VAR\n"),
    dict(id="AV4fix-M2 the attvar argument's cell takes the word of its value, not a reference to it", file=C, targets=T,
         old="    (k == DU_CELL || k == DU_ATTVAR) || return t.w\n",
         new="    k == DU_CELL || return t.w\n"),
]
