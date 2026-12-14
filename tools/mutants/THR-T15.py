# ORIGINAL: THR-T15's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-T15.py — the mutation battery of THR-T15 (setThreadLocalDefinition! as the O_ENGINES branch of pl-proc.c:3797-3838;
# getProcDefinition (pl-wam.h) at compileClause, clause/2, nth_clause/3, assert, retract/1, retractall/1, '$get_predicate_attribute'/3), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once),
# `new`, optional `equivalent` and `targets`.
# Verdicts: written by the battery, not yet run. The `old` strings are written against the source before `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (D-0238): the step's own file (rows tl01-tl35, the white-box testset) plus every test file that reaches a mutated site on a thread-local predicate
# or on an ordinary one (the routed sites run for every predicate): THR-T14's test (the instance, r03's guard), the nth_clause file (the thread_local rows
# t01-t18), the PR1 redefinition rows (pr_tl), the reload-blocks r13, and the assert / retract / retractall / clause files.
# NOT LISTED (with its reason):
#   * `freeCodesDefinition!` in setThreadLocalDefinition! (the stand-in for `def->codes = SUPERVISOR(thread_local)`): the reset only shows once a call reads the
#     codes, that is after THR-T15's engine-core row (the `S_VIRGIN` branch of pl-vmi.c:3343-3349 in src/pl-wam.jl) lands; until then the VM-call rows read the
#     shared definition either way. Add the mutant with that row.
#   * the `last_modified_generation` and `erased_clauses`/`erased_clause_space` keys of `$get_predicate_attribute` (reverted to `proc.definition`): no row reads a
#     thread-local predicate's generation (it moves with the whole database) or its erased clauses (clause GC timing: swipl and the kernel unlink at their own time).
#   * Expected survivors, look first: TL-M7 (`P_TRANSACT` dropped) is judged by the white-box flag test alone; TL-M18 (the second getProcDefinition of
#     assert_term!, after overruleImportedProcedure) is reached only when the procedure is overruled: add a row where a file clause overrules a
#     thread-local predicate if it survives.
TL = ["test/db/test_thread_local_off_swipl.jl"]
T14 = ["test/core_lang/test_thr_t14_class_a_swipl.jl"]
NTH = ["test/db/test_nth_clause_swipl.jl"]
OTHER = [
    "test/core_lang/test_pr1_swipl.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/db/test_assert_swipl.jl",
    "test/db/test_retract_swipl.jl",
    "test/db/test_retractall_swipl.jl",
    "test/db/test_clause_swipl.jl",
    "test/db/test_clause_ref_swipl.jl",
    "test/files/test_load_swipl.jl",
]
TARGETS = TL + T14 + NTH + OTHER                            # the baseline job's list: the union of every mutant's targets
ALL = TL + T14 + NTH + OTHER
PR = "src/pl-proc.jl"
PC = "src/pl-comp.jl"
PW = "src/pl-wam.jl"
MUTANTS = [
    # ---- setThreadLocalDefinition! (pl-proc.c:3797-3838, O_ENGINES)
    dict(id="TL-M1 setThreadLocalDefinition!: no early return for a predicate that already has (or lacks) the attribute (KILL tl08: the third thread_local/1 meets a clause; tl17 tl22 tl24)",
         file=PR, targets=TL + NTH,
         old='''    if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
        (!val && (def.flags & P_THREAD_LOCAL) == 0)
        return true
    end
''',
         new='''    if false
        return true
    end
'''),
    dict(id="TL-M2 setThreadLocalDefinition!: the early return only for val true (KILL tl17 tl22 tl24, white-box: false on a static predicate)",
         file=PR, targets=TL + NTH,
         old='''    if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
        (!val && (def.flags & P_THREAD_LOCAL) == 0)
        return true
    end
''',
         new='''    if val && (def.flags & P_THREAD_LOCAL) != 0
        return true
    end
'''),
    dict(id="TL-M3 setThreadLocalDefinition!: the early return only for val false (KILL tl08, white-box: true twice keeps the vector)",
         file=PR, targets=TL + NTH,
         old='''    if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
        (!val && (def.flags & P_THREAD_LOCAL) == 0)
        return true
    end
''',
         new='''    if !val && (def.flags & P_THREAD_LOCAL) == 0
        return true
    end
'''),
    dict(id="TL-M4 setThreadLocalDefinition!: a predicate with a clause is not refused (KILL tl13 tl14 tl15, nth t02 t03 t09, white-box)",
         file=PR, targets=TL + NTH,
         old='''        if def.impl_clauses.first_clause !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
        def.local_ = new_ldef_vector(T)
''',
         new='''        def.local_ = new_ldef_vector(T)
'''),
    dict(id="TL-M5 setThreadLocalDefinition!: the per-thread vector is not made (KILL tl25-tl31, white-box, THR-T14 r03)",
         file=PR, targets=TL + T14,
         old='''        def.local_ = new_ldef_vector(T)
        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL
''',
         new='''        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL
'''),
    dict(id="TL-M6 setThreadLocalDefinition!: P_VOLATILE is not set (KILL tl04, white-box)",
         file=PR, targets=TL,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_DYNAMIC | P_TRANSACT | P_THREAD_LOCAL\n"),
    dict(id="TL-M7 setThreadLocalDefinition!: P_TRANSACT is not set (KILL white-box)",
         file=PR, targets=TL,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_DYNAMIC | P_VOLATILE | P_THREAD_LOCAL\n"),
    dict(id="TL-M8 setThreadLocalDefinition!: P_DYNAMIC is not set (KILL tl03, nth t04 t18, white-box)",
         file=PR, targets=TL + NTH,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n"),
    dict(id="TL-M9 setThreadLocalDefinition!: P_THREAD_LOCAL is not set (KILL tl02, tl25-tl31)",
         file=PR, targets=TL + NTH,
         old="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL\n",
         new="        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE\n"),
    dict(id="TL-M10 setThreadLocalDefinition!: thread-local to static answers true (KILL tl16 tl19, nth t06 t17, white-box)",
         file=PR, targets=TL + NTH,
         old='''        return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "predicate is thread-local")
''',
         new='''        return true
'''),
    dict(id="TL-M11 setThreadLocalDefinition!: the refusal of thread-local to static has no context message (KILL nth t06: swipl's line carries `predicate is thread-local`)",
         file=PR, targets=NTH,
         old='''        return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "predicate is thread-local")
''',
         new='''        return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
'''),
    # ---- getLocalProcDefinition / getProcDefinition (pl-wam.c, pl-wam.h)
    dict(id="TL-M12 getProcDefinition answers the shared definition (KILL tl25-tl35, THR-T14, nth, pr1)",
         file=PW, targets=ALL,
         old='''getProcDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}
) where {T} = getLocalProcDefinition(gd, ld, proc.definition)
''',
         new='''getProcDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}
) where {T} = proc.definition
'''),
    dict(id="TL-M13 getLocalProcDefinition ignores P_THREAD_LOCAL (KILL tl25-tl35, THR-T14 r02 r04)",
         file=PW, targets=TL + T14,
         old='''    (def.flags & P_THREAD_LOCAL) != 0 && return localDefinition(gd, ld, def)
    return def
''',
         new='''    return def
'''),
    # ---- the routed sites
    dict(id="TL-M14 compileClause: the clause is made for the shared definition (KILL tl33 erase, tl32 retract, THR-T14, clause ref files)",
         file=PC, targets=TL + T14 + OTHER,
         old='''    def = getProcDefinition(gd, ld, proc)
    ci = compileInfo{T}(gd, def.arity, m, proc)
''',
         new='''    def = proc.definition
    ci = compileInfo{T}(gd, def.arity, m, proc)
'''),
    dict(id="TL-M15 clause/2 reads the shared definition (KILL tl25 tl26 tl27 tl32 tl33 tl34, nth t15)",
         file=PC, targets=TL + NTH + OTHER,
         old='''        def = getProcDefinition(gd, ld, proc)
        if !isDefinedProcedure(gd, proc) && (def.flags & P_AUTOLOAD) != 0
''',
         new='''        def = proc.definition
        if !isDefinedProcedure(gd, proc) && (def.flags & P_AUTOLOAD) != 0
'''),
    dict(id="TL-M16 nth_clause/3 first call reads the shared definition (KILL tl35)",
         file=PC, targets=TL + NTH + OTHER,
         old='''        def = getProcDefinition(gd, ld, proc)
        dref = pushPredicateAccessObj!(ld, gd, def)
''',
         new='''        def = proc.definition
        dref = pushPredicateAccessObj!(ld, gd, def)
'''),
    dict(id="TL-M17 assert_term! reads the shared definition at its first site (pl-comp.c:4972) (KILL tl25 tl26 tl27 tl32)",
         file=PC, targets=TL + T14 + OTHER,
         old='''    def = getProcDefinition(gd, ld, proc)

    # If loc is defined, we are called from '$record_clause'/2.''',
         new='''    def = proc.definition

    # If loc is defined, we are called from '$record_clause'/2.'''),
    dict(id="TL-M18 assert_term! reads the shared definition after overruleImportedProcedure (pl-comp.c:5002, `may be changed`) (KILL a thread-local predicate imported or redefined by a file clause)",
         file=PC, targets=TL + NTH + OTHER,
         old="        def = getProcDefinition(gd, ld, proc)                   # may be changed\n",
         new="        def = proc.definition                                   # may be changed\n"),
    dict(id="TL-M19 assertProcedure! adds to the shared definition (pl-proc.c:1502) (KILL tl25-tl35)",
         file=PR, targets=TL + T14 + OTHER,
         old=") where {T} = assertDefinition!(gd, ld, getProcDefinition(gd, ld, proc), clause, where_)\n",
         new=") where {T} = assertDefinition!(gd, ld, proc.definition, clause, where_)\n"),
    dict(id="TL-M20 retract/1 reads the shared definition (KILL tl32, tl27)",
         file=PR, targets=TL + OTHER,
         old='''        def = getProcDefinition(gd, ld, proc)

        if (def.flags & P_FOREIGN) != 0
''',
         new='''        def = proc.definition

        if (def.flags & P_FOREIGN) != 0
'''),
    dict(id="TL-M21 retractall/1 reads the shared definition (KILL tl27 tl34)",
         file=PR, targets=TL + OTHER,
         old="    def = getProcDefinition(gd, ld, proc)                           # THR-T15: the calling thread's instance\n",
         new="    def = proc.definition                                           # THR-T15: the calling thread's instance\n"),
    dict(id="TL-M22 `$get_predicate_attribute` number_of_clauses reads the shared definition (KILL tl29)",
         file=PR, targets=TL + NTH + OTHER,
         old='''        def = getProcDefinition(gd, ld, proc)                   # THR-T15: the calling thread's instance
        num_clauses = num_visible_clauses(gd, ld, def, false)
''',
         new='''        def = proc.definition
        num_clauses = num_visible_clauses(gd, ld, def, false)
'''),
    dict(id="TL-M23 `$get_predicate_attribute` number_of_rules reads the shared definition (KILL tl30)",
         file=PR, targets=TL + NTH + OTHER,
         old="        def = getProcDefinition(gd, ld, proc)\n        def.impl_clauses.number_of_clauses == 0 && (def.flags & P_DYNAMIC) == 0 &&\n            return FFALSE\n        ",
         new="        def = proc.definition\n        def.impl_clauses.number_of_clauses == 0 && (def.flags & P_DYNAMIC) == 0 &&\n            return FFALSE\n        "),
    dict(id="TL-M24 `$get_predicate_attribute` size reads the shared definition (KILL tl31)",
         file=PR, targets=TL + NTH + OTHER,
         old='''        def = getProcDefinition(gd, ld, proc)
        return PL_unify_integer(ld, value, sizeof_predicate(def)) ? FTRUE : FFALSE
''',
         new='''        def = proc.definition
        return PL_unify_integer(ld, value, sizeof_predicate(def)) ? FTRUE : FFALSE
'''),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/db/test_reload_blocks_swipl.jl'], ['TL-M1', 'TL-M2', 'TL-M3', 'TL-M4', 'TL-M5', 'TL-M6', 'TL-M7', 'TL-M8', 'TL-M9', 'TL-M10', 'TL-M11']),
    (['test/core_lang/test_thra29_swipl.jl'], ['TL-M20', 'TL-M21', 'TL-M22', 'TL-M23', 'TL-M24']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
