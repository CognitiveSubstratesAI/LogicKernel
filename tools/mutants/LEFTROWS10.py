# ORIGINAL: LEFTROWS10's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS10.py — the mutation battery of the rows ported by wip/lane-leftrows10 (pl-prims.c, pl-init.c, pl-atom.c
# queue rows after claB2); run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's
# (as CLAPRIMS.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Verdicts: written by the
# battery, not yet run (edit-only lane). Every `old` was checked to occur exactly once in its file (a text count, no Julia); re-fit any
# that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238): per piece, the test files that reach the mutated code (named in the TARGETS_* lists below).
P = "src/pl-prims.jl"
TARGETS_PRIMS = ["test/core_lang/test_walks_cells.jl"]
MUTANTS = [
    dict(id="LEFTROWS10-P1 unvisit_marked_cells leaves a functor cell's MARK set (KILL 'unvisit_marked_cells clear marks')",
         file=P, targets=TARGETS_PRIMS,
         old="            ld.gstack[p] = w & ~MARK_MASK                   # clear_marked(p)\n",
         new="            ld.gstack[p] = w                   # clear_marked(p)\n"),
    dict(id="LEFTROWS10-P2 unvisit_marked_cells clears FIRST too (it is unvisit_and_unfirst then) (KILL the FIRST_MASK row)",
         file=P, targets=TARGETS_PRIMS,
         old="            ld.gstack[p] = w & ~MARK_MASK                   # clear_marked(p)\n",
         new="            ld.gstack[p] = w & ~(MARK_MASK | FIRST_MASK)                   # clear_marked(p)\n"),
    dict(id="LEFTROWS10-P3 unvisit_marked_cells does not clear a variable cell's side-vector entry (KILL the tv_seen rows)",
         file=P, targets=TARGETS_PRIMS,
         old="        if isVar(w) || isAttVar(w)\n            ld.tv_seen[p] = false\n        else\n            ld.gstack[p] = w & ~MARK_MASK                   # clear_marked(p)\n",
         new="        if false\n            ld.tv_seen[p] = false\n        else\n            ld.gstack[p] = w & ~MARK_MASK                   # clear_marked(p)\n"),
    dict(id="LEFTROWS10-P4 popVisited_cells pops the mark but does not clear it (KILL 'popVisited_cells' rows)",
         file=P, targets=TARGETS_PRIMS,
         old="        ld.gstack[p] = w & ~MARK_MASK                       # clear_marked(p)\n    end\n    return nothing\nend\n\n# ORIGINAL: upstream's `v = PL_new_term_ref_noshift()",
         new="        ld.gstack[p] = w                       # clear_marked(p)\n    end\n    return nothing\nend\n\n# ORIGINAL: upstream's `v = PL_new_term_ref_noshift()"),
    dict(id="LEFTROWS10-P5 popVisited_cells pops the OLDEST entry instead of the newest (KILL the order row)",
         file=P, targets=TARGETS_PRIMS,
         old="    p = pop!(ld.cycle_vstack)                               # popSegStack(&LD->cycle.vstack, &p, Word)\n",
         new="    p = popfirst!(ld.cycle_vstack)                               # popSegStack(&LD->cycle.vstack, &p, Word)\n"),
    dict(id="LEFTROWS10-P6 popVisited_cells does not clear a variable cell's side-vector entry (KILL the tv_seen row)",
         file=P, targets=TARGETS_PRIMS,
         old="    if isVar(w) || isAttVar(w)\n        ld.tv_seen[p] = false\n    else\n        ld.gstack[p] = w & ~MARK_MASK                       # clear_marked(p)\n",
         new="    if false\n        ld.tv_seen[p] = false\n    else\n        ld.gstack[p] = w & ~MARK_MASK                       # clear_marked(p)\n"),
]
