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
# TH1AA-M1 .. TH1AA-M10 RETIRED (THR-TL1) as written (the `#else` body) and RE-FIT by MREF-S02 (merge of wip/mref-s02 with wip/thr-tl1-s02, D-1483 (3)):
# M1, M2, M10 are the last three rows of the list, aimed by behaviour at the O_ENGINES body (the same fault each: P_DYNAMIC dropped, P_THREAD_LOCAL
# dropped, setThreadLocalDefinition! answering false). M3 (P_VOLATILE dropped) is E4 and stays out; M4-M9 are VOID (the refusals and the early returns
# are the code now; E1-E3, E6, E7 are their successors). The original note follows: they mutated the `#else` body of setThreadLocalDefinition!; the kernel runs the O_ENGINES
# body (pl-proc.c:3797-3828) since THR-TL1, which has none of that text. Their successors, on the O_ENGINES body, are the rows below
# (THR-TL1c: the list stays here, with its TARGETS, as tools/test_mutate_ci.py refuses a list with no mutant); the rest of THR-TL1's
# mutants (the per-thread table, the call path, `$local_definitions/2`) are tools/mutants/TL1.py.
# M2 (STALL-1, run 49703741618: NO VERDICT, the job ran into its 45-minute cap): the row as first written dropped P_THREAD_LOCAL and kept
# `def.codes = def.code_data.thread_local`. A call of such a predicate runs the `S_THREAD_LOCAL` label (src/pl-wam.jl), whose
# `getLocalProcDefinition` answers `def` itself when the flag is off, so `PCc = DEF.codes` is the same supervisor again: the label jumps to itself and
# no target ever ends (read, not run). Every target declares a thread-local predicate and calls it, so each one ran to its own 1500 s cut and the
# four together passed the cap. The row now also installs the dynamic supervisor (the same word E5 uses): the calls end, the predicate lacks the flag,
# and tl02 (the `thread_local` property), the white-box testset, rd7 and the redefine row see the wrong answer.
MUTANTS = [
    dict(id="TH1AA-E1 setThreadLocalDefinition! takes a predicate WITH clauses (aimed by tl13 tl14 tl15, t02 t03 t09, the white-box wb_s refusal)",
         file=V, targets=TARGETS,
         old="        if def.impl_clauses.first_clause !== nothing\n            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, \"\")\n        end\n        def.local_ = new_ldef_vector(T)",
         new="        def.local_ = new_ldef_vector(T)"),
    dict(id="TH1AA-E2 setThreadLocalDefinition! has no early return for val true: a repeated declaration drops the per-thread table (aimed by tl08, t05, t14)",
         file=V, targets=TARGETS,
         old="    if (val && (def.flags & P_THREAD_LOCAL) != 0) ||\n",
         new="    if (false && (def.flags & P_THREAD_LOCAL) != 0) ||\n"),
    dict(id="TH1AA-E3 setThreadLocalDefinition! has no early return for val false: a predicate that is not thread-local is refused (aimed by tl17 tl18 tl22 tl24, t07)",
         file=V, targets=TARGETS,
         old="        (!val && (def.flags & P_THREAD_LOCAL) == 0)\n        return true\n    end\n    if val ",
         new="        (false && (def.flags & P_THREAD_LOCAL) == 0)\n        return true\n    end\n    if val "),
    dict(id="TH1AA-E4 setThreadLocalDefinition! leaves P_VOLATILE off (aimed by tl04)",
         file=V, targets=TARGETS,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_DYNAMIC | P_TRANSACT | P_THREAD_LOCAL\n"),
    dict(id="TH1AA-E5 setThreadLocalDefinition! installs S_DYNAMIC, not S_THREAD_LOCAL: a call reads the shared definition (aimed by tl01 tl05, t01, the white-box `SUPERVISOR(thread_local)` test)",
         file=V, targets=TARGETS,
         old="        def.codes = def.code_data.thread_local ",
         new="        def.codes = def.code_data.dynamic #"),
    dict(id="TH1AA-E6 setThreadLocalDefinition! answers true for local --> static (aimed by tl16 tl19, t06 t17, the white-box refusal)",
         file=V, targets=TARGETS,
         old="        return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, \"predicate is thread-local\")\n",
         new="        return true\n"),
    dict(id="TH1AA-E7 setThreadLocalDefinition! refuses local --> static with no message (aimed by t06: swipl's line carries `predicate is thread-local`)",
         file=V, targets=TARGETS,
         old="        return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, \"predicate is thread-local\")\n",
         new="        return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, \"\")\n"),
    dict(id='TH1AA-M1 thread_local does not make the predicate dynamic (KILL tl03 (the `dynamic` property), the white-box testset; assertz would still create it)',
         file=V, targets=TARGETS,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n"),
    dict(id="TH1AA-M2 thread_local does not set P_THREAD_LOCAL, and the codes are the dynamic supervisor (KILL tl02, the white-box testset, test_pr1 rd7, test_load's redefine row)",
         file=V, targets=TARGETS,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n        def.codes = def.code_data.thread_local         # def->codes = SUPERVISOR(thread_local)\n",
         new="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE\n        def.codes = def.code_data.dynamic              # (STALL-1: the dynamic supervisor, see the note above MUTANTS)\n"),
    dict(id="TH1AA-M10 setThreadLocalDefinition! answers false (KILL tl01 and every row that declares a thread-local predicate, nth t01)",
         file=V, targets=TARGETS,
         old="        def.codes = def.code_data.thread_local         # def->codes = SUPERVISOR(thread_local)\n        return true\n",
         new="        def.codes = def.code_data.thread_local         # def->codes = SUPERVISOR(thread_local)\n        return false\n"),
]
