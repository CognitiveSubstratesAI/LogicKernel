# ORIGINAL: TAIL5B's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/TAIL5B.py - the mutation battery of `sort_r!` (src/pl-rsort.jl:30), and `nested_cmp`, the pl-rsort.c function it calls
# (ported GAP-W1 as `nested_cmp`, src/pl-rsort.jl): the comparison it hands to `sort!`, its two arguments and its context, and the
# in-place sort.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. Nothing was compiled or run: the verdicts are the battery's. Every `old` was counted to occur
# exactly once in its file (python3 -I).
# TARGETS (audit D-0238): `sort_r!` has no caller in the kernel (the callers upstream, pl-bisim.c and pl-dict.c, sort with `sort!`
# inline), so the only test that reaches it is test_tail5b.jl.
# NOT MUTATED: there is no loop in `sort_r!`; `sort!`'s own is Julia's.
T = ["test/core_lang/test_tail5b.jl"]
TARGETS = T
FL = "src/pl-rsort.jl"

LT = "    sort!(base; lt=(a, b) -> nested_cmp(compar, arg, a, b) < 0)"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("TAIL5B-lt-sign-flipped (KILL: negative puts a first)", FL, LT, "    sort!(base; lt=(a, b) -> nested_cmp(compar, arg, a, b) > 0)"),
    m("TAIL5B-lt-nonstrict (KILL: equal elements keep their order)", FL, LT, "    sort!(base; lt=(a, b) -> nested_cmp(compar, arg, a, b) <= 0)"),
    m("TAIL5B-args-swapped (KILL: the arguments are (a, b))", FL, LT, "    sort!(base; lt=(a, b) -> nested_cmp(compar, arg, b, a) < 0)"),
    m("TAIL5B-context-dropped (KILL: the context is passed on)", FL, LT, "    sort!(base; lt=(a, b) -> nested_cmp(compar, nothing, a, b) < 0)"),
    m("TAIL5B-not-in-place (KILL: the argument vector is the sorted one)", FL, LT, "    sort(base; lt = (a, b) -> nested_cmp(compar, arg, a, b) < 0)"),
    m("TAIL5B-lt-reversed-sort (KILL: the order is not reversed)", FL, LT, "    sort!(base; lt=(a, b) -> nested_cmp(compar, arg, a, b) < 0, rev = true)"),
    m("TAIL5B-nested_cmp-args-swapped (KILL: the elements are (a, b))", FL, "    return compar(a, b, ctx)", "    return compar(b, a, ctx)"),
    m("TAIL5B-nested_cmp-ctx-dropped (KILL: the stored context is passed last)", FL, "    return compar(a, b, ctx)", "    return compar(a, b, nothing)"),
    m("TAIL5B-nested_cmp-ctx-first (KILL: the context is the third argument)", FL, "    return compar(a, b, ctx)", "    return compar(ctx, a, b)"),
]
