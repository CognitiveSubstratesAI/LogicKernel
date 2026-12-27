# ORIGINAL: LOADCHK's mutant list — no swipl-devel counterpart.
# tools/mutants/LOADCHK.py — the mutation battery of tools/load_check.jl (audit D-1621 item 7g). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, with a `(KILL ...)` clause
# naming the row of tools/test_load_check.sh that kills the mutant. The target is a shell command (`sh:`), judged by its
# exit code; no other file runs tools/load_check.jl (D-0238).
TARGETS = ["sh:tools/test_load_check.sh"]
T = TARGETS
F = "tools/load_check.jl"

MUTANTS = [
    dict(id="LC1 a bad expression no longer fails the run (KILL: row 'an undefined name at top level')", file=F,
         targets=T, old="t.bad > 0 && return 1", new="t.bad > 0 && return 0"),
    dict(id="LC2 zero expressions pass (KILL: row 'a package with nothing to evaluate')", file=F, targets=T,
         old="t.expressions > 0 || return fault(", new="t.expressions >= 0 || return fault("),
    dict(id="LC3 the walk stops at the first bad expression (KILL: row 'two bad expressions are both reported')",
         file=F, targets=T, old="            report(t, file, line, e isa LoadError ? e.error : e)\n",
         new="            report(t, file, line, e isa LoadError ? e.error : e)\n            return nothing\n"),
    dict(id="LC4 a submodule's expressions run in the parent (KILL: row 'a submodule is a module of its own')",
         file=F, targets=T, old="                    child_module(m, def)\n", new="                    m\n"),
]
