# ORIGINAL: WAM1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/WAM1.py - the mutation battery of pl-wam.c's grow_trail_ptr. This lane's 31 rows of its own protect_var, unify_gl and
# put_call_goal were deleted with those copies (the stack carries WAMGAP1's versions; tools/mutants/WAMGAP1.py mutates them).
# The lane's own grow_trail_ptr (a second definition, `ensureGlobalSpace(ld, 0, 0, ...)`) was deleted too (COMP8: first-picked wins, WAMGAP1's
# stays, src/pl-wam.jl), so the 7 rows here are re-fitted to WAMGAP1's text; the row that dropped the push is WAMGAP1-GT3's and is deleted.
# (src/pl-wam.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once), `new`, `targets`, optional `equivalent`.
# TARGETS (audit D-0238): the four functions have no caller yet (callBreakHook, their only upstream caller, is left for a later
# piece), so the two test files that call grow_trail_ptr (test_wam1 and test_wamgap1) are the whole list.
T = ["test/core_lang/test_wam1_swipl.jl", "test/core_lang/test_wamgap1_swipl.jl"]   # grow_trail_ptr is also run by test_wamgap1 (D-0238)
M21 = ["test/core_lang/test_s13mut21.jl"]     # room is the modelled size, not stacks_limit: gMax AT gTop+7
TARGETS = T + M21
F = "src/pl-wam.jl"


def m(i, old, new, **kw):
    d = dict(id=i, file=F, targets=T, old=old, new=new)
    d.update(kw)
    return d


GT = "    rc = ensureGlobalSpace(ld, 0, ALLOW_GC)             # bool rc = ensureGlobalSpace(0, ALLOW_GC)\n"
GT_RET = "    _trail_push!(ld, _trail_loc_addr(p))                # (tTop++)->address = p\n    return true\n"
GT_REF = "    rc || return false\n"

MUTANTS = [
    # ---- grow_trail_ptr (WAMGAP1's definition)
    m("WAM1-trail-no-space-check (KILL the refused-limit row)", GT, "    rc = true\n"),
    m("WAM1-trail-space-one (KILL test_s13mut21.jl: the stack is full, 0 cells fit)", GT, GT.replace("ld, 0, ALLOW_GC", "ld, 1, ALLOW_GC"),
      targets=M21),
    m("WAM1-trail-refusal-ignored (KILL the refused-limit row)", GT_REF, "    false && return false\n"),
    m("WAM1-trail-refusal-true (KILL the refused-limit row: the answer)", GT_REF, "    rc || return true\n"),
    m("WAM1-trail-next-cell (KILL the position rows)", GT_RET, GT_RET.replace("_trail_loc_addr(p)", "_trail_loc_addr(p + 1)")),
    m("WAM1-trail-answer-false (KILL the answer rows)", GT_RET, GT_RET.replace("return true", "return false")),
]
