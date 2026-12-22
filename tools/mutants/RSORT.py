# ORIGINAL: the mutant list of `sort_r!` (src/pl-rsort.jl): no swipl-devel counterpart.
# tools/mutants/RSORT.py: run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py). Verdicts: NOT RUN.
TARGETS = ["test/core_lang/test_rsort.jl"]
P = "src/pl-rsort.jl"
OLD = "    sort!(base; lt=(a, b) -> nested_cmp(compar, arg, a, b) < 0)"
MUTANTS = [
    dict(id="RSORT-1 sort_r!: the comparison is read the other way round (KILL the first order)",
         file=P, targets=TARGETS, old=OLD, new=OLD.replace("< 0", "> 0")),
    dict(id="RSORT-2 sort_r!: equal elements count as less (KILL the stable-order row)",
         file=P, targets=TARGETS, old=OLD, new=OLD.replace("< 0", "<= 0")),
    dict(id="RSORT-3 sort_r!: the result is compared with -1 by value, not by sign (KILL the first order)",
         file=P, targets=TARGETS, old=OLD, new=OLD.replace("< 0", "== -1")),
    dict(id="RSORT-4 sort_r!: a sorted copy is made and dropped (KILL every in-place row)",
         file=P, targets=TARGETS, old=OLD, new=OLD.replace("sort!(", "sort(")),
]
