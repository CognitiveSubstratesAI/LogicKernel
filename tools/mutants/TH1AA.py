# ORIGINAL: the TH1AA mutant list (setThreadLocalDefinition! of the kernel's ENGINES=OFF build, src/pl-proc.jl) — no swipl-devel counterpart.
# tools/mutants/TH1AA.py — the mutation battery of step TH1-A (audit D-0740 item 2: the kernel is MULTI_THREADED=OFF ENGINES=OFF, so
# `setThreadLocalDefinition` is the `#else` body of pl-proc.c:3829-3838: `setDynamicDefinition(def, val)`, then set or clear
# `P_VOLATILE|P_THREAD_LOCAL`, always true). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. The KILL lists are what the
# rows are EXPECTED to do (read, not run): the battery's verdict is the evidence. Every `old` was counted in its file with a throwaway
# `python3 -I` script (a text count, no Julia). Successors of LB2-78 .. LB2-83 (tools/mutants/LB2c.py, retired with the O_ENGINES body).
# TARGETS (audit D-0238): every test file that reaches the mutated function: the new file (rows tl01-tl24 and its white-box testset),
# test_nth_clause_swipl.jl (rows t01-t18, `_NTH_OFF`), test_load_swipl.jl (`:- thread_local p/1`, the redefine path) and test_pr1_swipl.jl
# (`'$get_predicate_attribute'(_, thread_local, _)` of a declared predicate).
TARGETS = [
    "test/db/test_thread_local_off_swipl.jl",
    "test/db/test_nth_clause_swipl.jl",
    "test/files/test_load_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
]
V = "src/pl-proc.jl"
# TH1AA-M1 .. TH1AA-M10 RETIRED (THR-TL1): they mutated the `#else` body of setThreadLocalDefinition!; the kernel runs the O_ENGINES
# body (pl-proc.c:3797-3828) since THR-TL1, which has none of that text. Their successors, on the O_ENGINES body, are in
# tools/mutants/TL1.py.
MUTANTS = []
