# ORIGINAL: PROC6's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PROC6.py - the mutation battery of pl-proc.c's destroyDefinition, delayedDestroyDefinition, unallocDefinition,
# unallocProcedure, free_ddi_symbol, initProcedures, cleanupProcedures, unallocClause, register_atom_clause and
# unregister_atom_clause (src/pl-proc.jl), and of the P_ERASED flag (src/pl-incl.jl).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent` (the code
# reason) for a mutant that no test can kill. KILL names the testset of test/core_lang/test_proc6_swipl.jl EXPECTED to fail:
# nothing was compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file
# (python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/PROC6.py).
# TARGETS (audit D-0238): the new test file for the functions that only it reaches (destroyDefinition!, delayedDestroyDefinition!,
# unallocDefinition!, unallocProcedure!, free_ddi_symbol!, initProcedures!, cleanupProcedures!, the atom callbacks: no caller outside
# it, the others are reached through a P_ERASED predicate, which only destroyDefinition! makes). The code the older files reach
# has the wider TARGETS: freeClause!/unallocClause! (a reload releases the references of the clauses it drops:
# test_reload_blocks_swipl.jl) and maybeUnregisterDirtyDefinition! (every clause GC: test_proc1_swipl.jl, test_update_view_gc.jl).
# NOT LISTED: `deleteIndexes!` of destroyDefinition!/delayedDestroyDefinition! (the facts the rows use build no index, so no
# row sees it dropped), and `unshareDefinition(def) <= 0` (equivalent: the count is never negative).
T = ["test/core_lang/test_proc6_swipl.jl"]
# unallocDefinition! is also run by STRUCT-D's lingering list (test_struct_d.jl, src/pl-proc.jl `free_lingering!` of the definition)
UNALLOC = T + ["test/core_lang/test_struct_d.jl"]
WIDE = UNALLOC + [
    "test/core_lang/test_proc1_swipl.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/db/test_update_view_gc.jl",
]
NEW = ["test/core_lang/test_s13mut13.jl"]              # unbooted: under these two faults no database boots
# a fault that ends the boot is a failing test only in a child process (S13R1110R; the run log shows the boot end)
BOOT = ["test/core_lang/test_boot_child.jl"]
TARGETS = BOOT + WIDE + NEW                      # the union of the mutants' targets (mutchk)
P = "src/pl-proc.jl"
I = "src/pl-incl.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent is not None:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # ── P_ERASED ──
    m("PROC6-perased-bit-dirtyreg (KILL the booted database: P_ERASED != P_DIRTYREG)", I,
      "const P_ERASED = FLAG64(24)\n", "const P_ERASED = FLAG64(23)\n"),
    m("PROC6-perased-bit-25 (KILL the booted database: P_ERASED == FLAG64(24))", I,
      "const P_ERASED = FLAG64(24)\n", "const P_ERASED = FLAG64(25)\n"),
    # ── unallocClause! / freeClause! ──
    m("PROC6-unallocclause-owner-dropped (KILL unallocClause!: owner != source)", P,
      "    if c.source_no != 0                             # set by assert_term()\n"
      "        c.owner_no != c.source_no && releaseSourceFileNo(gd, c.owner_no)\n",
      "    if c.source_no != 0                             # set by assert_term()\n", WIDE),
    m("PROC6-unallocclause-owner-always (KILL unallocClause!: owner == source gives back ONE)", P,
      "        c.owner_no != c.source_no && releaseSourceFileNo(gd, c.owner_no)\n",
      "        releaseSourceFileNo(gd, c.owner_no)\n", WIDE),
    m("PROC6-unallocclause-owner-equal (KILL unallocClause!: owner != source)", P,
      "        c.owner_no != c.source_no && releaseSourceFileNo(gd, c.owner_no)\n",
      "        c.owner_no == c.source_no && releaseSourceFileNo(gd, c.owner_no)\n", WIDE),
    m("PROC6-unallocclause-source-dropped (KILL unallocClause!: owner == source)", P,
      "        releaseSourceFileNo(gd, c.source_no)\n    end\n    return nothing\nend\n\n"
      "# PORT: pl-proc.c unregister_atom_clause\n",
      "    end\n    return nothing\nend\n\n# PORT: pl-proc.c unregister_atom_clause\n", WIDE),
    m("PROC6-unallocclause-guard-dropped (KILL unallocClause!: source_no 0 releases nothing)", P,
      "    if c.source_no != 0                             # set by assert_term()\n",
      "    if true                                         # set by assert_term()\n", WIDE),
    m("PROC6-freeclause-dbref-inverted (KILL freeClause!: a blob's clause is left alone)", P,
      "        if (flags & DBREF_CLAUSE) == 0\n            unallocClause!(gd, c, ld)\n",
      "        if (flags & DBREF_CLAUSE) != 0\n            unallocClause!(gd, c, ld)\n", WIDE),
    m("PROC6-freeclause-no-unalloc (KILL freeClause!: released)", P,
      "        unallocClause!(gd, c, ld)\n",
      "        nothing\n", WIDE),
    # ── the atom callbacks ──
    m("PROC6-unregister-atom-dropped (KILL the callbacks: PL_unregister_atom is reached)", P,
      "    PL_unregister_atom(ctx.atoms, a, ld)\n", "", NEW),
    m("PROC6-register-atom-dropped (KILL the callbacks: PL_register_atom is reached)", P,
      "    PL_register_atom(ctx.atoms, a, ld)\n", ""),
    m("PROC6-register-atom-swapped (KILL the callbacks: PL_register_atom, not the unregister)", P,
      "    PL_register_atom(ctx.atoms, a, ld)\n", "    PL_unregister_atom(ctx.atoms, a)\n"),
    # ── unallocDefinition! ──
    m("PROC6-unallocdef-tabling-kept (KILL unallocDefinition!: tabling attributes released)", P,
      "        def.tabling = nothing                           # if ( def->tabling && owner )", "        nothing                                         #", targets=UNALLOC),
    m("PROC6-unallocdef-events-kept (KILL unallocDefinition!: event list released)", P,
      '        destroy_event_list!(ld === nothing ? gd : ld, def)  # if ( def->events && owner ) destroy_event_list(&def->events)\n', "", targets=UNALLOC),
    m("PROC6-unallocdef-codes-kept (KILL unallocDefinition!: supervisor reset)", P,
      '    freeCodesDefinition!(gd, def, false, ld)\n    free_lingering!(def, GEN_MAX, gd, ld) ',
      "    free_lingering!(def, GEN_MAX, gd, ld) ", targets=UNALLOC),
    # ── destroyDefinition! ──
    m("PROC6-destroy-codes-kept (KILL destroyDefinition!: freeCodesDefinition first)", P,
      '    freeCodesDefinition!(gd, def, false, ld)\n    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0',
      "    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0"),
    m("PROC6-destroy-mask-no-threadlocal (KILL destroyDefinition!: a thread-local predicate is freed at once)", P,
      "    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0     # normal Prolog predicate\n",
      "    if (def.flags & (P_FOREIGN)) == 0                      # normal Prolog predicate\n"),
    m("PROC6-destroy-mask-no-foreign (KILL destroyDefinition!: a foreign predicate is freed at once)", P,
      "    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0     # normal Prolog predicate\n",
      "    if (def.flags & (P_THREAD_LOCAL)) == 0                 # normal Prolog predicate\n"),
    m("PROC6-destroy-normal-inverted (KILL destroyDefinition!: a normal predicate is erased)", P,
      "    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0     # normal Prolog predicate\n",
      "    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) != 0     # normal Prolog predicate\n"),
    m("PROC6-destroy-clauses-kept (KILL destroyDefinition!: the clauses are erased)", P,
      (
          "            deleteIndexesDefinition!(def, gd, ld)\n"
          "            removeClausesPredicate!(gd, ld, def, 0, false)\n"
      ),
      "            deleteIndexesDefinition!(def, gd, ld)\n"),
    m("PROC6-destroy-cleaning-inverted (KILL destroyDefinition!: CLN_DATA frees at once)", P,
      '        if gd.halt_cleaning != CLN_DATA\n            registerDirtyDefinition!(gd, ld, def)\n',
      '        if gd.halt_cleaning == CLN_DATA\n            registerDirtyDefinition!(gd, ld, def)\n'),
    m("PROC6-destroy-not-registered (KILL destroyDefinition!: no clauses, still registered dirty)", P,
      '            registerDirtyDefinition!(gd, ld, def)\n            def.module_ = 0                                # def->module = NULL\n',
      "            def.module_ = 0                                # def->module = NULL\n"),
    m("PROC6-destroy-module-kept (KILL destroyDefinition!: module NULL)", P,
      "            def.module_ = 0                                # def->module = NULL\n            set(def, P_ERASED)\n",
      "            set(def, P_ERASED)\n", BOOT + T),
    m("PROC6-destroy-not-erased (KILL destroyDefinition!: P_ERASED)", P,
      "            set(def, P_ERASED)\n            return nothing\n",
      "            return nothing\n"),
    m("PROC6-destroy-no-early-return (KILL destroyDefinition!: left to clause GC, not freed)", P,
      "            set(def, P_ERASED)\n            return nothing\n",
      "            set(def, P_ERASED)\n"),
    m("PROC6-destroy-dirty-kept (KILL destroyDefinition!: a dirty foreign predicate is unregistered)", P,
      (
          "    (def.flags & P_DIRTYREG) != 0 && unregisterDirtyDefinition!(gd, def)\n"
          "    releaseDefinition!(gd, def, ld)                     # SYNC: 11.1.0 ff01f74d8\n"
      ),
      "    releaseDefinition!(gd, def, ld)                     # SYNC: 11.1.0 ff01f74d8\n"),
    m("PROC6-destroy-no-unalloc (KILL destroyDefinition!: foreign, thread-local and CLN_DATA are unallocated)", P,
      (
          "    (def.flags & P_DIRTYREG) != 0 && unregisterDirtyDefinition!(gd, def)\n"
          "    releaseDefinition!(gd, def, ld)                     # SYNC: 11.1.0 ff01f74d8\n"
      ),
      "    (def.flags & P_DIRTYREG) != 0 && unregisterDirtyDefinition!(gd, def)\n"),
    # ── delayedDestroyDefinition! ──
    m("PROC6-delayed-assert-dropped (KILL delayedDestroyDefinition!: module NULL asserted)", P,
      "    @assert def.module_ == 0\n    if def.impl_clauses.first_clause",
      "    if def.impl_clauses.first_clause"),
    m("PROC6-delayed-clauses-inverted (KILL delayedDestroyDefinition!: waits while clauses are left)", P,
      "    if def.impl_clauses.first_clause === nothing || gd.halt_cleaning == CLN_DATA\n",
      "    if def.impl_clauses.first_clause !== nothing || gd.halt_cleaning == CLN_DATA\n"),
    m("PROC6-delayed-cleaning-dropped (KILL delayedDestroyDefinition!: CLN_DATA finishes with clauses left)", P,
      "    if def.impl_clauses.first_clause === nothing || gd.halt_cleaning == CLN_DATA\n",
      "    if def.impl_clauses.first_clause === nothing || false\n"),
    m("PROC6-delayed-clauses-kept (KILL delayedDestroyDefinition!: CLN_DATA removes the clauses)", P,
      '        gd.halt_cleaning == CLN_DATA && removeClausesPredicate!(gd, ld, def, 0, false)\n', ""),
    m("PROC6-delayed-not-unregistered (KILL delayedDestroyDefinition!: leaves the dirty table)", P,
      (
          "        unregisterDirtyDefinition!(gd, def)\n"
          "        deleteIndexes!(def, def.impl_clauses, true, gd, ld)\n"
          "        releaseDefinition!(gd, def, ld)                 # SYNC: 11.1.0 ff01f74d8\n"
      ),
      (
          "        deleteIndexes!(def, def.impl_clauses, true, gd, ld)\n"
          "        releaseDefinition!(gd, def, ld)                 # SYNC: 11.1.0 ff01f74d8\n"
      )),
    m("PROC6-delayed-no-unalloc (KILL delayedDestroyDefinition!: unallocated)", P,
      (
          "        unregisterDirtyDefinition!(gd, def)\n"
          "        deleteIndexes!(def, def.impl_clauses, true, gd, ld)\n"
          "        releaseDefinition!(gd, def, ld)                 # SYNC: 11.1.0 ff01f74d8\n"
      ),
      (
          "        unregisterDirtyDefinition!(gd, def)\n"
          "        deleteIndexes!(def, def.impl_clauses, true, gd, ld)\n"
      )),
    # ── unallocProcedure! ──
    m("PROC6-unallocproc-shared-inverted (KILL unallocProcedure!: the last sharer destroys)", P,
      "    if unshareDefinition(def) == 0\n", "    if unshareDefinition(def) != 0\n"),
    m("PROC6-unallocproc-module-kept (KILL unallocProcedure!: a foreign definition's module NULL)", P,
      "    if unshareDefinition(def) == 0\n        def.module_ = 0                             # def->module = NULL\n",
      "    if unshareDefinition(def) == 0\n"),
    m("PROC6-unallocproc-no-destroy (KILL unallocProcedure!: destroyDefinition!)", P,
      '        destroyDefinition!(gd, def, ld)\n    end\n    proc.source_no',
      "    end\n    proc.source_no"),
    m("PROC6-unallocproc-source-kept (KILL unallocProcedure!: the source file is released)", P,
      "    proc.source_no != 0 && releaseSourceFileNo(gd, proc.source_no)\n", ""),
    m("PROC6-unallocproc-source-inverted (KILL unallocProcedure!: source_no 0 is none)", P,
      "    proc.source_no != 0 && releaseSourceFileNo(gd, proc.source_no)\n",
      "    proc.source_no == 0 && releaseSourceFileNo(gd, proc.source_no)\n"),
    # ── free_ddi_symbol!, maybeUnregisterDirtyDefinition!, initProcedures!, cleanupProcedures! ──
    m("PROC6-freeddi-inverted (KILL free_ddi_symbol!: only an erased predicate)", P,
      ')::Nothing where {T}\n    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)\n    return nothing\nend\n\n# PORT: pl-proc.c initProcedures\n',
      ')::Nothing where {T}\n    (def.flags & P_ERASED) == 0 && delayedDestroyDefinition!(gd, def, ld)\n    return nothing\nend\n\n# PORT: pl-proc.c initProcedures\n'),
    m("PROC6-freeddi-no-destroy (KILL free_ddi_symbol!: an erased predicate is finished)", P,
      ')::Nothing where {T}\n    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)\n    return nothing\nend\n\n# PORT: pl-proc.c initProcedures\n',
      ")::Nothing where {T}\n    return nothing\nend\n\n# PORT: pl-proc.c initProcedures\n"),
    m("PROC6-maybeunreg-trailer-dropped (KILL destroyDefinition!: no clauses, finished by clause GC)", P,
      '    end\n    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)\n    return nothing\nend\n',
      "    end\n    return nothing\nend\n", WIDE),
    m("PROC6-maybeunreg-trailer-inverted (KILL maybeUnregisterDirtyDefinition!: only an erased predicate)", P,
      '    end\n    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)\n    return nothing\nend\n',
      '    end\n    (def.flags & P_ERASED) == 0 && delayedDestroyDefinition!(gd, def, ld)\n    return nothing\nend\n', NEW),
    m("PROC6-initprocs-not-replaced (KILL initProcedures!: a new table)", P,
      "    gd.procedures_dirty = Dict{Definition{T}, dirty_def_info{T}}()\n    return nothing\n",
      "    empty!(gd.procedures_dirty)\n    return nothing\n"),
    m("PROC6-initprocs-dropped (KILL initProcedures!: an empty table)", P,
      "    gd.procedures_dirty = Dict{Definition{T}, dirty_def_info{T}}()\n    return nothing\n",
      "    return nothing\n"),
    m("PROC6-cleanupprocs-loop-dropped (KILL cleanupProcedures!: an erased predicate is finished)", P,
      '    for (def, ddi) in collect(gd.procedures_dirty)\n        free_ddi_symbol!(gd, def, ddi, ld)\n    end\n', ""),
    m("PROC6-cleanupprocs-not-emptied (KILL cleanupProcedures!: the table is freed)", P,
      "    empty!(gd.procedures_dirty)\n    takeProcedureCandidates(",
      "    takeProcedureCandidates("),
]
