# ORIGINAL: the TL1 mutant list (THR-TL1: thread-local predicates and the S_THREAD_LOCAL call path at swipl-devel 18168e62, in src/pl-wam.jl,
# src/pl-thread.jl, src/pl-proc.jl) — LK-ONLY, written for the kernel's port of localDefinition, getLocalProcDefinition, the S_THREAD_LOCAL
# supervisor, localiseDefinition, registerLocalDefinition's use, cleanupLocalDefinitions, sizeof_local_definitions, `$thread_local_clause_count`/3,
# `$thread_local_predicate_size`/3, `$local_definitions`/2 and the `number_of_clauses` attribute of a thread-local predicate.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's: `id`, `file`, `old`
# (must occur EXACTLY once), `new`, `targets`, optional `equivalent` (a declared equivalent must SURVIVE). The "aimed by" lists name the rows
# (test/thread/test_thread_local.jl tl01-tl05; test/db/test_thread_local_off_swipl.jl; test/core_lang/test_thr_t14_class_a_swipl.jl;
# test/core_lang/test_thr_rest1_class_a_swipl.jl r06; test/core_lang/test_thr_a3_class_a_swipl.jl) each mutant is WRITTEN to be caught by (read, not run):
# the battery's verdict is the evidence. Every `old` was counted in its file with a throwaway `python3 -I` script (a text count, no Julia).
# setThreadLocalDefinition! has its mutants in tools/mutants/TH1AA.py (TH1AA-E1 .. E7); this list does not repeat them.
# RE-FITTED to wip/s02-r1 (audit D-1478): the series' 48 rows (168252399) were written against a kernel with ONE OS thread. 23 rows are VOID because
# the commit they were written for, 40301fa3f (GLOBAL_LD / TLD_set_LD / GET_LD and `reload.generation` moved from the database to the local data),
# is DROPPED: s02-r1 has real threads and keeps `gd.reload_generation`; a stated refusal, not a silent skip (docs/architecture.md TL-GET-LD). The void rows:
#   GD1 GD2 TS1 GT1 GT2 (GLOBAL_LD, TLD_set_LD, GET_LD), NS1 NS2 NS3 (the save and restore of the task's binding in PL_next_solution),
#   RG1 RG2 (_ld_reload_generation), RD1 .. RD13 (the readers of LD->reload.generation).
# The other 25 rows apply; ST1 ST2 SZ1 TZ2 kept their text, the other 21 are re-fitted to s02-r1's bodies (def.local_, the 4-argument
# getLocalProcDefinition(gd, ld, def), `info = get_thread(ld, A2, false)`, `gd.thread.infos[tid]`). Dropped by the re-fit: the old LC2 `equivalent` claim
# (P_LOCALISED is read by test_thr_t14 r02), LC5 (the master's clause count is always 0: the mutant is now "one clause too many at the start of the copy").
# TARGETS (audit D-0238), re-aimed BY BEHAVIOUR where the series' file is not on s02-r1: test/thread/test_thread_create.jl -> test_thr_t8 (the start of a
# thread) and the two thread/ queue files; test/core_lang/test_queues_swipl.jl -> test_message_queue_class_a_swipl.jl; test/core_lang/test_engines_swipl.jl
# -> test_s02_eng_swipl.jl; test/files/test_reload_swipl.jl -> none (only the void RD rows read the reload generation). TW: the rows of a thread-local
# predicate; TV: the files that read a predicate through getProcDefinition (every non-thread-local predicate goes through getLocalProcDefinition);
# TT: the files that start and end threads (cleanupLocalDefinitions runs at the end of every thread, localDefinition at a thread's first call).
# LEFT OUT of the list, with the reason (no row can tell them apart today; a survivor there would prove nothing):
#   * the `@atomicreplace` race of localDefinition (two threads installing the same block race in a window no row reaches reliably);
#   * `setDefaultSupervisor(gd, local_def)` in localiseDefinition (a copy that keeps the thread-local supervisor calls itself again: a mutant that would only time out);
#   * `first_clause`/`last_clause` of the copy's clause list (the master of a thread-local predicate never holds a clause:
#     src/pl-proc.jl setThreadLocalDefinition! refuses a predicate with clauses and assert goes to the thread's copy);
#   * `ld.thread_local_definitions = nothing` of cleanupLocalDefinitions (the chain is read only by this function, once per local data, at the thread's exit);
#   * the `cc != 0` test of `$local_definitions/2` (no oracle row lists a live thread with an empty copy: swipl has not been probed for it).
TW = [
    "test/thread/test_thread_local.jl",
    "test/db/test_thread_local_off_swipl.jl",
    "test/core_lang/test_thr_t14_class_a_swipl.jl",
    "test/core_lang/test_thr_rest1_class_a_swipl.jl",
    "test/core_lang/test_thr_a3_class_a_swipl.jl",
    "test/db/test_nth_clause_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
]
TV = [
    "test/db/test_clause_swipl.jl",
    "test/db/test_retract_swipl.jl",
    "test/db/test_retractall_swipl.jl",
    "test/db/test_index_context.jl",
    "test/db/test_index_swipl.jl",
    "test/db/test_procedures.jl",
    "test/db/test_source_file_swipl.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/db/test_clause_ref_swipl.jl",
    "test/files/test_load_swipl.jl",
]
TT = [
    "test/core_lang/test_thr_t8_class_a_swipl.jl",
    "test/core_lang/test_thread_exit_swipl.jl",
    "test/thread/test_message_queue_class_a_swipl.jl",
    "test/thread/test_queue_timeout_class_a_swipl.jl",
    "test/core_lang/test_s02_eng_swipl.jl",
]
TARGETS = TW + TV + TT
W = "src/pl-wam.jl"
T = "src/pl-thread.jl"
P = "src/pl-proc.jl"

MUTANTS = [
    # localDefinition, getLocalProcDefinition
    dict(id='TL1-LD1 localDefinition: every thread of a block takes slot 1 (two threads share one copy; aimed by tl01, tl04, t14 r05)',
         file=W, targets=TW,
         old='    ld0 = block[tid - bs + 1]\n    if ld0 === nothing\n        ld0 = localiseDefinition(gd, ld, def)\n        block[tid - bs + 1] = ld0\n',
         new='    ld0 = block[1]\n    if ld0 === nothing\n        ld0 = localiseDefinition(gd, ld, def)\n        block[1] = ld0\n'),
    dict(id='TL1-LD2 localDefinition: a copy is made at every call, not once (the clauses a thread asserted are lost; aimed by tl01, tl02, tl03)',
         file=W, targets=TW,
         old='    if ld0 === nothing\n        ld0 = localiseDefinition(gd, ld, def)\n',
         new='    if true\n        ld0 = localiseDefinition(gd, ld, def)\n'),
    dict(id='TL1-LD3 localDefinition: the new block is never installed in the table (aimed by tl01, t14 r02)',
         file=W, targets=TW,
         old='        @atomicreplace blk.v nothing => newblock',
         new='        nothing'),
    dict(id='TL1-GL1 getLocalProcDefinition: a thread-local predicate answers the shared definition (aimed by tl01, tl02, tl03, the off file)',
         file=W, targets=TW + TV,
         old='    (def.flags & P_THREAD_LOCAL) != 0 && return localDefinition(gd, ld, def)\n    return def\n',
         new='    return def\n'),
    dict(id='TL1-GL2 getLocalProcDefinition: the flag test is inverted (aimed by tl01, tl03, the off file; every ordinary predicate reaches it)',
         file=W, targets=TW + TV,
         old='    (def.flags & P_THREAD_LOCAL) != 0 && return localDefinition(gd, ld, def)\n',
         new='    (def.flags & P_THREAD_LOCAL) == 0 && return localDefinition(gd, ld, def)\n'),
    # the S_THREAD_LOCAL supervisor
    dict(id='TL1-ST1 S_THREAD_LOCAL: the frame keeps the shared definition as its predicate (the redo of a findall over two clauses; aimed by tl01)',
         file=W, targets=TW,
         old='    DEF = getLocalProcDefinition(gd, ld, DEF)\n    setFramePredicate(ld.frames[FR], DEF)\n',
         new='    DEF = getLocalProcDefinition(gd, ld, DEF)\n'),
    dict(id="TL1-ST2 S_THREAD_LOCAL: the frame's generation is not set (aimed by tl01, tl02)",
         file=W, targets=TW,
         old='    setFramePredicate(ld.frames[FR], DEF)\n    setGenerationFrame(gd, ld, FR)\n\n    @assert !isempty(DEF.codes)                     # assert(DEF->codes)\n',
         new='    setFramePredicate(ld.frames[FR], DEF)\n\n    @assert !isempty(DEF.codes)                     # assert(DEF->codes)\n'),
    # localiseDefinition, cleanupLocalDefinitions, sizeof_local_definitions
    dict(id='TL1-LC1 localiseDefinition: the copy stays thread-local (aimed by tl01, tl03, the off file)',
         file=T, targets=TW,
         old='    flags = (def.flags & ~(P_THREAD_LOCAL | P_DIRTYREG)) | P_LOCALISED',
         new='    flags = (def.flags & ~P_DIRTYREG) | P_LOCALISED'),
    dict(id='TL1-LC2 localiseDefinition: the copy is not marked P_LOCALISED (aimed by t14 r02)',
         file=T, targets=TW,
         old='    flags = (def.flags & ~(P_THREAD_LOCAL | P_DIRTYREG)) | P_LOCALISED',
         new='    flags = (def.flags & ~(P_THREAD_LOCAL | P_DIRTYREG))'),
    dict(id='TL1-LC3 localiseDefinition: the thread does not list the predicate it localised (the exit frees nothing; aimed by tl28 of the off file, t14)',
         file=T, targets=TW,
         old='    registerLocalDefinition(ld, def)\n    return local_def\n',
         new='    return local_def\n'),
    dict(id="TL1-LC4 localiseDefinition: the thread lists the copy, not the predicate (cleanup's assertion fires at the thread's end; aimed by t14)",
         file=T, targets=TW,
         old='    registerLocalDefinition(ld, def)\n    return local_def\n',
         new='    registerLocalDefinition(ld, local_def)\n    return local_def\n'),
    dict(id='TL1-LC5 localiseDefinition: the copy starts with one clause too many (aimed by tl01, tl03, t14 r02)',
         file=T, targets=TW,
         old='    cl.unindexed = def.impl_clauses.unindexed\n',
         new='    cl.number_of_clauses = def.impl_clauses.number_of_clauses + UInt32(1)\n    cl.unindexed = def.impl_clauses.unindexed\n'),
    dict(id='TL1-CL1 cleanupLocalDefinitions: no slot is destroyed (the copy outlives its thread; aimed by tl28 of the off file, t14)',
         file=T, targets=TW + TT,
         old='            def.local_ === nothing || destroyLocalDefinition(gd, def, id)',
         new='            nothing'),
    dict(id="TL1-CL2 cleanupLocalDefinitions: the id destroyed is the main thread's (aimed by tl28 of the off file, t14)",
         file=T, targets=TW + TT,
         old='    id = ld.thread_info.pl_tid\n    while ch !== nothing                                # for( ; ch; ch = next)\n',
         new='    id = 1\n    while ch !== nothing                                # for( ; ch; ch = next)\n'),
    dict(id='TL1-SZ1 sizeof_local_definitions counts one unit for each copy (aimed by tl05)',
         file=T, targets=TW,
         old='        local_ === nothing || (size += sizeof_predicate(local_))\n',
         new='        local_ === nothing || (size += 1)\n'),
    # the count and size predicates
    dict(id='TL1-TC1 thread_local_clause_count: no test for a thread-local predicate (a dynamic predicate answers 0, not fails; aimed by rest1 r06)',
         file=T, targets=TW,
         old='    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE         # isoff(def, P_THREAD_LOCAL)\n',
         new='    nothing\n'),
    dict(id="TL1-TC2 thread_local_clause_count: a thread that never used the predicate answers 1 (aimed by rest1 r06's count 0 of main)",
         file=T, targets=TW,
         old='    number_of_clauses = 0\n    PL_LOCK(gd, L_THREAD)\n',
         new='    number_of_clauses = 1\n    PL_LOCK(gd, L_THREAD)\n'),
    dict(id='TL1-TC3 thread_local_clause_count: the count is one too many (aimed by rest1 r06)',
         file=T, targets=TW,
         old='(number_of_clauses = Int(ldef.impl_clauses.number_of_clauses))',
         new='(number_of_clauses = Int(ldef.impl_clauses.number_of_clauses) + 1)'),
    dict(id="TL1-TC4 thread_local_clause_count: an unknown thread answers 0 instead of failing (aimed by rest1 r06's `nonexist`)",
         file=T, targets=TW,
         old='    info === nothing && return FFALSE\n\n    number_of_clauses = 0\n',
         new='    info === nothing && return PL_unify_integer(ld, A3, 0) ? FTRUE : FFALSE\n\n    number_of_clauses = 0\n'),
    dict(id='TL1-TZ1 thread_local_predicate_size: the size of a copy is 0 (aimed by rest1 r06)',
         file=T, targets=TW,
         old='    found && (size = sizeof_predicate(ldef::Definition{T}))\n',
         new='    found && (size = 0)\n'),
    dict(id="TL1-TZ2 thread_local_predicate_size: a thread with no copy answers instead of failing (aimed by rest1 r06's main before its first assertz)",
         file=T, targets=TW,
         old='    return found && PL_unify_int64(ld, A3, size) ? FTRUE : FFALSE\n',
         new='    return PL_unify_int64(ld, A3, size) ? FTRUE : FFALSE\n'),
    # $local_definitions/2
    dict(id='TL1-LD21 local_definitions/2 does not refuse a predicate that is not thread-local (aimed by the off file, t14 r01)',
         file=P, targets=TW,
         old='    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE\n\n    tit = PL_new_term_ref(ld)\n',
         new='    nothing\n\n    tit = PL_new_term_ref(ld)\n'),
    dict(id='TL1-LD22 local_definitions/2 names every thread main (aimed by t14, tl28 of the off file)',
         file=P, targets=TW,
         old='info = gd.thread.infos[tid]::PL_thread_info{T}',
         new='info = gd.thread.infos[1]::PL_thread_info{T}'),
    dict(id='TL1-LD23 local_definitions/2 lists one clause too many (aimed by t14, tl28 of the off file)',
         file=P, targets=TW,
         old='PL_unify(ld, pair, _message_term(ld, :-, tit, _err_int(ld, cc)))',
         new='PL_unify(ld, pair, _message_term(ld, :-, tit, _err_int(ld, cc + 1)))'),
    # the number_of_clauses attribute reads the calling thread's copy
    dict(id='TL1-NC1 number_of_clauses: the attribute reads the shared definition of a thread-local predicate (aimed by the off file tl29, tl30)',
         file=P, targets=TW,
         old="        def = getProcDefinition(gd, ld, proc)                   # THR-T15: the calling thread's instance\n        num_clauses = num_visible_clauses(gd, ld, def, false)\n",
         new='        num_clauses = num_visible_clauses(gd, ld, def, false)\n'),
]
