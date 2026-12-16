# ORIGINAL: PROCREF1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PROCREF1.py - the mutation battery of pl-proc.c's acquire_clause, release_clause, freeClauseRef, lingerClauseRef,
# gcClauseRefs (with predicates_in_use and activePredicate) and of their callers newClauseRef, cleanDefinition! and
# pl_garbage_collect_clauses! (src/pl-proc.jl), and of the `references` field's start value (src/pl-comp.jl).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent` (the code
# reason) for a mutant that no test can kill. KILL names the testset of test/db/test_procref1.jl EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file with python3 -I.
# TARGETS (audit D-0238): the new test file for the functions only it reaches (the five functions, predicates_in_use,
# activePredicate); the rows on the callers carry WIDE, the files that run clause GC (an erased clause is unlinked and its
# reference lingers) or assert clauses: test_update_view_gc.jl, test_index_swipl.jl, test_jit.jl, test_pr1_swipl.jl,
# test_sys_swipl.jl, test_event_swipl.jl (the `erase` event is raised by cleanDefinition!) and test_reload_blocks_swipl.jl
# (freeClause!'s source-file references).
T = ["test/db/test_procref1.jl"]
WIDE = T + [
    "test/db/test_update_view_gc.jl",
    "test/db/test_index_swipl.jl",
    "test/db/test_jit.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_sys_swipl.jl",
    "test/core_lang/test_event_swipl.jl",
]
TARGETS = WIDE                      # the union of the mutants' targets (mutchk)
P = "src/pl-proc.jl"
C = "src/pl-comp.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent is not None:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # ── newClauseRef / acquire_clause! ──
    m("PROCREF1-newclauseref-no-acquire (KILL newClauseRef takes a reference)", P,
      "    acquire_clause!(clause)\n    return cref\n", "    return cref\n", WIDE),
    m("PROCREF1-acquire-by-two (KILL acquire_clause!: one reference)", P,
      "    cl.references += 1\n", "    cl.references += 2\n"),
    m("PROCREF1-acquire-no-count (KILL acquire_clause!: the count rises)", P,
      "    cl.references += 1\n    return nothing\n", "    return nothing\n"),
    m("PROCREF1-start-value-one (KILL newClauseRef takes a reference: a clause starts at 0)", C,
      "        0                                                  # references\n",
      "        1                                                  # references\n"),
    m("PROCREF1-goal-clause-start-value-one (equivalent: no clause reference holds a goal clause)", C,
      "ci.codes, ci.literals, ci.procedures, UInt32(0), UInt32(0), UInt32(0), 0\n",
      "ci.codes, ci.literals, ci.procedures, UInt32(0), UInt32(0), UInt32(0), 1\n", T,
      equivalent="a goal clause (call/1 of a control construct) is held by no clause reference (src/pl-comp.jl, compileClause for a goal): nothing acquires or releases it, so its count is never read"),
    # ── release_clause! ──
    m("PROCREF1-release-no-decrement (KILL release_clause!: the count falls)", P,
      "    cl.references -= 1\n", "    cl.references -= 0\n"),
    m("PROCREF1-release-frees-at-one (KILL release_clause!: only the last release frees)", P,
      "    if cl.references == 0\n        freeClause!(gd, cl)\n", "    if cl.references == 1\n        freeClause!(gd, cl)\n"),
    m("PROCREF1-release-never-frees (KILL release_clause!: the last release gives the source files back)", P,
      "    if cl.references == 0\n        freeClause!(gd, cl)\n    end\n", "    if cl.references == 0\n        nothing\n    end\n", WIDE),
    # ── freeClauseRef! ──
    m("PROCREF1-freeclauseref-no-release (KILL freeClauseRef!: the clause's reference goes back)", P,
      "    release_clause!(gd, cref.clause::Clause{T})\n    return nothing\n", "    return nothing\n", WIDE),
    # ── lingerClauseRef! ──
    m("PROCREF1-linger-no-push (KILL lingerClauseRef!: the reference is kept on the list)", P,
      "        push!(gd.clauses_lingering, cref)\n", "        nothing\n"),
    m("PROCREF1-linger-count-zero (KILL lingerClauseRef!: the list's count rises)", P,
      "        gd.clauses_lingering_count += 1\n", "        gd.clauses_lingering_count += 0\n"),
    m("PROCREF1-linger-halt-test-inverted (KILL lingerClauseRef!: halt's CLN_DATA frees at once)", P,
      "    if gd.halt_cleaning != CLN_DATA\n        push!", "    if gd.halt_cleaning == CLN_DATA\n        push!"),
    m("PROCREF1-linger-halt-test-wrong-state (KILL lingerClauseRef!: CLN_DATA is the freeing state)", P,
      "    if gd.halt_cleaning != CLN_DATA\n        push!", "    if gd.halt_cleaning != CLN_ATEXIT\n        push!"),
    m("PROCREF1-linger-free-no-release (KILL lingerClauseRef!: the freeing branch gives the reference back)", P,
      "    else\n        freeClauseRef!(gd, cref)\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c predicates_in_use",
      "    else\n        nothing\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c predicates_in_use"),
    # ── predicates_in_use / activePredicate ──
    m("PROCREF1-activepredicate-inverted (KILL activePredicate: true for a member)", P,
      "        d === def && return true\n", "        d !== def && return true\n"),
    m("PROCREF1-activepredicate-always-true (KILL activePredicate: false for a non-member)", P,
      "        d === def && return true\n    end\n    return false\n", "        d === def && return true\n    end\n    return true\n"),
    # ── gcClauseRefs! ──
    m("PROCREF1-gc-no-work-test-dropped (equivalent: an empty list makes the loop empty)", P,
      "    isempty(gd.clauses_lingering) && return nothing         # no work\n", "", T,
      equivalent="with an empty list `taken` is empty, so the loop frees nothing and `empty!`, the count's reset and `predicates_in_use` leave the database as it was (src/pl-proc.jl, gcClauseRefs!); the test only saves the copy"),
    m("PROCREF1-gc-count-not-reset (KILL gcClauseRefs!: the count restarts at 0)", P,
      "    gd.clauses_lingering_count = 0\n    active_defs", "    active_defs"),
    m("PROCREF1-gc-list-not-emptied (KILL gcClauseRefs!: the taken references leave the list)", P,
      "    empty!(gd.clauses_lingering)\n", ""),
    m("PROCREF1-gc-active-test-inverted (KILL gcClauseRefs!: a reference of an unused predicate is freed)", P,
      "        if !activePredicate(active_defs, def)\n", "        if activePredicate(active_defs, def)\n"),
    m("PROCREF1-gc-keeps-all (KILL gcClauseRefs!: a reference of an unused predicate is freed)", P,
      "        if !activePredicate(active_defs, def)\n            freeClauseRef!(gd, cref)\n        else\n            lingerClauseRef!(gd, cref)\n",
      "        if false\n            freeClauseRef!(gd, cref)\n        else\n            lingerClauseRef!(gd, cref)\n"),
    m("PROCREF1-gc-loop-forward (equivalent: no reference is kept, so the order of the walk shows nowhere)", P,
      "    for i in length(taken):-1:1\n", "    for i in 1:length(taken)\n", T,
      equivalent="predicates_in_use is empty in the kernel (its DIVERGES block), so gcClauseRefs! frees every taken reference and relingers none; the order only decides the order of the releases, whose sum no test or caller reads"),
    # ── the callers ──
    m("PROCREF1-clean-no-linger (KILL cleanDefinition!: the unlinked reference lingers and goes back)", P,
      "                gd !== nothing && lingerClauseRef!(gd, cref)    # lingerClauseRef(cref)\n", "", WIDE),
    m("PROCREF1-clean-linger-inverted (KILL cleanDefinition!: with a database the reference lingers)", P,
      "                gd !== nothing && lingerClauseRef!(gd, cref)    # lingerClauseRef(cref)\n",
      "                gd === nothing && lingerClauseRef!(gd, cref)    # lingerClauseRef(cref)\n", WIDE),
    m("PROCREF1-gc-not-called-after-clause-gc (KILL garbage_collect_clauses: gcClauseRefs ends it)", P,
      "        gcClauseRefs!(gd)                               # gcClauseRefs()\n", "", WIDE),
]
