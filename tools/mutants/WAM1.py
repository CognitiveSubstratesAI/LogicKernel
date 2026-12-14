# ORIGINAL: WAM1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/WAM1.py - the mutation battery of pl-wam.c's grow_trail_ptr. This lane's 31 rows of its own protect_var, unify_gl and
# put_call_goal were deleted with those copies (the stack carries WAMGAP1's versions; tools/mutants/WAMGAP1.py mutates them).
# (src/pl-wam.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once), `new`, `targets`, optional `equivalent`.
# TARGETS (audit D-0238): the four functions have no caller yet (callBreakHook, their only upstream caller, is left for a later
# piece), so the two test files that call grow_trail_ptr (test_wam1 and test_wamgap1) are the whole list.
T = ["test/core_lang/test_wam1_swipl.jl", "test/core_lang/test_wamgap1_swipl.jl"]   # grow_trail_ptr is also run by test_wamgap1 (D-0238)
TARGETS = T
F = "src/pl-wam.jl"


def m(i, old, new, **kw):
    d = dict(id=i, file=F, targets=T, old=old, new=new)
    d.update(kw)
    return d


GT = "    rc = ensureGlobalSpace(ld, 0, 0, :grow_trail_ptr)   # PushPtr(p); rc = ensureGlobalSpace(0, ALLOW_GC); PopPtr(p)\n"
GT_RET = "    _trail_push!(ld, _trail_addr(p, TRAIL_GLOBAL))  # (tTop++)->address = p\n    return true\n"

MUTANTS = [
    # ---- grow_trail_ptr
    m("WAM1-trail-no-space-check (KILL the refused-limit row)", GT, "    rc = true\n"),
    m("WAM1-trail-space-one (KILL the row with the limit AT the use)", GT, GT.replace("ld, 0, 0,", "ld, 1, 0,")),
    m("WAM1-trail-refusal-ignored (KILL the refused-limit row)",
      "    rc || return false                              # if ( !rc ) return false\n", "    false && return false\n"),
    m("WAM1-trail-refusal-true (KILL the refused-limit row: the answer)",
      "    rc || return false                              # if ( !rc ) return false\n", "    rc || return true\n"),
    m("WAM1-trail-no-push (KILL the length rows)", GT_RET,
      GT_RET.replace("    _trail_push!(ld, _trail_addr(p, TRAIL_GLOBAL))  # (tTop++)->address = p\n", "")),
    m("WAM1-trail-next-cell (KILL the position rows)", GT_RET, GT_RET.replace("_trail_addr(p,", "_trail_addr(p + 1,")),
    m("WAM1-trail-answer-false (KILL the answer rows)", GT_RET, GT_RET.replace("return true", "return false")),
]
