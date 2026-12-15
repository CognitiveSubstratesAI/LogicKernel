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
# TH1AA-M1 .. M10 RE-FIT (MREF-S02, tip of the S02 stack): the kernel's setThreadLocalDefinition! is the O_ENGINES body since THR-T15 (pl-proc.c
# 3797-3828: refuse a predicate with clauses, `new_ldef_vector`, flags `P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL`, local --> static refused),
# the `#else` body the ten rows mutated (`setDynamicDefinition!(def, val)`, set or clear `P_VOLATILE|P_THREAD_LOCAL`) is gone. 10 rows before =
# 4 applied (M1, M2, M3, M10: re-aimed by behaviour on the new body, the same fault each) + 6 VOID (removed from MUTANTS, listed here):
#   M4  false does not clear P_THREAD_LOCAL      VOID: false never clears a flag now (a thread-local predicate is not made static)
#   M5  false does not clear P_VOLATILE          VOID: the same
#   M6  false leaves the predicate dynamic       VOID: no `setDynamicDefinition!(def, val)` call; false is refused or a no-op
#   M7  the refusal of a predicate with clauses is back   VOID: that refusal IS the code now (the row's `new` text equals it)
#   M8  the early return for false is back       VOID: the early return exists (`(!val && ... == 0)` returns true)
#   M9  the refusal of thread-local to static is back     VOID: that refusal IS the code now
# The successors of the removed faults on the O_ENGINES body (refusal of clauses, the early returns, local --> static, P_VOLATILE) are rows
# E1-E7 of wip/thr-tl1-s02's own TH1AA.py (E1-E4, E6, E7 anchor on this tree too; E5 needs that branch's S_THREAD_LOCAL source).
# The new M3 and its E4 are one fault (P_VOLATILE dropped): whichever list lands second may drop it.
MUTANTS = [
    dict(id="TH1AA-M1 thread_local does not make the predicate dynamic (KILL tl03 (the `dynamic` property), the white-box testset; assertz would still create it)",
         file=V, targets=TARGETS,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n"),
    dict(id="TH1AA-M2 thread_local does not set P_THREAD_LOCAL (KILL tl02, the white-box testset, test_pr1 rd7, test_load's redefine row)",
         file=V, targets=TARGETS,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE\n"),
    dict(id="TH1AA-M3 thread_local does not set P_VOLATILE (KILL tl04, the white-box testset)",
         file=V, targets=TARGETS,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_DYNAMIC | P_TRANSACT | P_THREAD_LOCAL\n"),
    dict(id="TH1AA-M10 setThreadLocalDefinition! answers false (KILL tl01 and every row that declares a thread-local predicate, nth t01)",
         file=V, targets=TARGETS,
         old="        freeCodesDefinition!(_query_gd(ld), def, true)  # def->codes = SUPERVISOR(thread_local): reset to S_VIRGIN\n        return true\n",
         new="        freeCodesDefinition!(_query_gd(ld), def, true)  # def->codes = SUPERVISOR(thread_local): reset to S_VIRGIN\n        return false\n"),
]
