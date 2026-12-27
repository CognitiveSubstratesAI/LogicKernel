# ORIGINAL: THR-T18's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-T18.py — the mutation battery of THR-T18 (the `P_THREAD_LOCAL` arm of `S_VIRGIN`, pl-vmi.c:3343-3349, in src/pl-wam.jl),
# run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur
# EXACTLY once), `new`, optional `equivalent` and `targets`. Verdicts: written by the battery, not yet run. The `old` strings are single lines of the
# source before `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (D-0238): every test file that calls a thread-local predicate from Prolog (the mutated arm is reached only for a definition with P_THREAD_LOCAL):
# the step's own rows (test_thread_local_off_swipl.jl tl01 tl05 tl08 tl09 tl10 tl12 tl21), the nth_clause file (t01 t04 t05 t08 t11 t12 t14 t16), the PR1
# redefinition rows (t_rd6), THR-T14's file (THR-T16's test file is not in this lineage), the load file and the boot image test (the boot text declares thread-local predicates).
# KILLING TESTS of TL18-M1 (the branch removed: the call reads the shared definition, which has no clauses): tl01 (the answer is [1,2], the mutant's `[]`),
# tl05 tl08 tl09 tl12 tl21 of test_thread_local_off_swipl.jl; t01 t04 t05 t08 t11 t12 t14 t16 of test_nth_clause_swipl.jl; t_rd6 of test_pr1_swipl.jl.
# Expected survivors, look first: TL18-M3 (`setGenerationFrame` dropped: the frame's generation was already set at depart_or_retry_continue from the global
# generation, so the line matters only inside a transaction on a thread-local predicate: add a row there if it survives); TL18-M2 (the frame's predicate
# stays the shared definition: it matters where the frame is read after the supervisor, the retry of a clause and the debugger's view).
# TL18-M4 (D-1585 item 1): killed by tl36 of test_thread_local_off_swipl.jl (the instance keeps P_TRANSACT after the shared definition lost it; inside transaction/1 only the re-set generation shows the assert).
TL = ["test/db/test_thread_local_off_swipl.jl"]
NTH = ["test/db/test_nth_clause_swipl.jl"]
OTHER = [
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_thr_t14_class_a_swipl.jl",
    "test/files/test_load_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
]
TARGETS = TL + NTH + OTHER                                  # the baseline job's list: the union of every mutant's targets
PW = "src/pl-wam.jl"
MUTANTS = [
    dict(id="TL18-M1 S_VIRGIN: the P_THREAD_LOCAL arm never runs (KILL tl01 tl05 tl08 tl09 tl12 tl21, nth t01 t04 t05 t08 t11 t12 t14 t16, pr1 t_rd6: the call reads the shared definition)",
         file=PW, targets=TL + NTH + OTHER,
         old='''    elseif (DEF.flags & P_THREAD_LOCAL) != 0           # pl-vmi.c:3343-3349 (`#ifdef O_PLMT`)
''',
         new='''    elseif false           # pl-vmi.c:3343-3349 (`#ifdef O_PLMT`)
'''),
    dict(id="TL18-M2 S_VIRGIN: the thread's instance is looked up but not taken (DEF stays the shared definition; KILL as M1)",
         file=PW, targets=TL + NTH + OTHER,
         old='''        DEF = getLocalProcDefinition(gd, ld, DEF)      # the calling thread's instance (THR-T18)
''',
         new='''        getLocalProcDefinition(gd, ld, DEF)      # the calling thread's instance (THR-T18)
'''),
    dict(id="TL18-M3 S_VIRGIN: the frame's predicate is not set to the instance (DEF is; the frame keeps the shared definition; KILL test_query.jl, the clause GC row of a thread-local predicate: the frame scan marks the shared definition, not the instance, so the erased clause is reclaimed)",
         file=PW, targets=TL + NTH + OTHER,
         old='        setFramePredicate(ld.frames[FR], DEF)\n        setGenerationFrame(gd, ld, FR)\n    end\n\n    if setDefaultSupervisor(gd, DEF, ld)\n',
         new='        setGenerationFrame(gd, ld, FR)\n    end\n\n    if setDefaultSupervisor(gd, DEF, ld)\n'),
    dict(id="TL18-M4 S_VIRGIN: the frame's generation is not set after the instance is taken (equivalent only while the shared definition and its thread_local instance agree on P_TRANSACT; the two differ only after set_predicate_attribute(P, transact, false) once the instance exists, and the shipped boot and library files write it ($notransact) only straight after the thread_local declaration, before any instance exists; now covered by case tl36 of test_thread_local_off_swipl.jl, so the mutant is killed: answer is [1] against the mutant's [])",
         file=PW, targets=TL + NTH + OTHER,
         old='        setFramePredicate(ld.frames[FR], DEF)\n        setGenerationFrame(gd, ld, FR)\n    end\n\n    if setDefaultSupervisor(gd, DEF, ld)\n',
         new='        setFramePredicate(ld.frames[FR], DEF)\n    end\n\n    if setDefaultSupervisor(gd, DEF, ld)\n',
         equivalent='src/pl-wam.jl:5118 (depart_or_retry_continue) already set the frame generation from the SHARED definition, and src/pl-wam.jl:6837 sets it again from the INSTANCE; both go through setGenerationFrame (src/pl-inline.jl:215-229), which reads only ld.transaction.generation, the P_TRANSACT bit of the frame predicate and the global generation. The instance copies the shared flags (src/pl-thread.jl:7191: shared flags minus P_THREAD_LOCAL and P_DIRTYREG, plus P_LOCALISED) and thread_local sets P_TRANSACT on the shared definition (src/pl-proc.jl:2002), so both reads see the same P_TRANSACT; the instance is made and looked up in between (localDefinition, src/pl-wam.jl:2763) without moving any generation, and the transaction record is the calling thread own. Outside a transaction both writes store global_generation (the same value unless another thread moved it inside the window, a still valid snapshot of the call time); inside one both store ld.transaction.generation. Due as a kill row if the P_TRANSACT bit of a shared thread-local definition can differ from its instance: after the instance exists, the shared definition gets its transact attribute cleared (`$set_predicate_attribute`, src/pl-proc.jl:1872 acts on proc.definition), then in a transaction the instance gets a clause and is called: the real call sees it, this mutant does not'),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/foreign/test_query.jl'], ['TL18-M1', 'TL18-M2', 'TL18-M3', 'TL18-M4']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
