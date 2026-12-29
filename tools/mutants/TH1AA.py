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
# S13CL: setThreadLocalDefinition! is now the O_ENGINES body (pl-proc.c), not the `#else` body described above. M4, M5 and M6
# (clearing the flags on `false`) are retired with that body; M7-M9 now mutate the two refusals and the early return.
TARGETS = [
    "test/db/test_thread_local_off_swipl.jl",
    "test/db/test_nth_clause_swipl.jl",
    "test/files/test_load_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
]
V = "src/pl-proc.jl"
MUTANTS = [
    dict(id='TH1AA-M1 thread_local does not make the predicate dynamic (KILL tl03, the white-box testset)',
         file=V, targets=TARGETS,
         old='        set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)\n',
         new='        def.flags |= P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n'),
    dict(id='TH1AA-M2 thread_local does not set P_THREAD_LOCAL (KILL tl02, the white-box testset)',
         file=V, targets=TARGETS,
         old='        set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)\n',
         new='        set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE)\n'),
    dict(id='TH1AA-M3 thread_local does not set P_VOLATILE (KILL tl04, the white-box testset)',
         file=V, targets=TARGETS,
         old='        set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)\n',
         new='        set(def, P_DYNAMIC | P_TRANSACT | P_THREAD_LOCAL)\n'),
    dict(id='TH1AA-M7 a predicate with clauses is accepted as thread-local (KILL the clause-refusal rows)',
         file=V, targets=TARGETS,
         old='        elseif def.impl_clauses.first_clause !== nothing && # static --> local\n            def.impl_clauses.number_of_clauses > 0\n            # ERR_MODIFY_STATIC_PREDICATE, below\n        elseif def.impl_clauses.first_clause !== nothing || # see (**)\n            def.codes !== def.code_data.virgin              # see (*)\n            in_use = true\n        else\n',
         new='        elseif false\n            in_use = true\n        else\n'),
    dict(id='TH1AA-M8 false on a predicate that is not thread-local raises instead of succeeding',
         file=V, targets=TARGETS,
         old='        (!val && (def.flags & P_THREAD_LOCAL) == 0)\n',
         new='        false\n'),
    dict(id='TH1AA-M9 thread-local to static is accepted (the refusal is gone)',
         file=V, targets=TARGETS,
         old='            message = "predicate is thread-local"\n',
         new='            return true\n'),
    dict(id='TH1AA-M10 setThreadLocalDefinition! answers false for a new thread-local predicate (KILL tl01)',
         file=V, targets=TARGETS,
         old='            def.codes_crefs = supervisor_table(def.codes, ClauseRef{T}[])\n            return true\n',
         new='            def.codes_crefs = supervisor_table(def.codes, ClauseRef{T}[])\n            return false\n'),
]
