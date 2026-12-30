# ORIGINAL: S13DIVPROC's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVPROC.py - the clause collection and the reload of src/pl-proc.jl, the module functions of src/pl-modul.jl. NOT RUN (edit-only).
# TARGETS: the files that run the clause collector, the reload and the final cleanup of a predicate.
# NOT LISTED, equivalent: `erased >= GEN_TRANSACTION_BASE &&` dropped with a generation below it: no `g0` of a transaction is that low, but the
# answer then is "garbage" for a clause erased globally at or after `start`; the row DP-M2 is that one, and it is killed.
TALL = [
    "test/core_lang/test_s13divproc_wb.jl",
    "test/core_lang/test_s13trstarts_swipl.jl",
    "test/core_lang/test_s13gct1_swipl.jl",
    "test/core_lang/test_s13clgchost_wb.jl",
    "test/core_lang/test_struct_c.jl",
    "test/core_lang/test_cgc_consider_swipl.jl",
    "test/core_lang/test_erased_clauses_swipl.jl",
    "test/core_lang/test_misc4.jl",
    "test/core_lang/test_declare_destroy_swipl.jl",
    "test/core_lang/test_struct_d.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/files/test_reload_swipl.jl",
]
TARGETS = TALL + ["test/core_lang/test_index_gap1_deps.jl"]     # the last one for DP-M13 alone
Q = "src/pl-proc.jl"
M = "src/pl-modul.jl"


def m(i, file, old, new, targets=TALL):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('DP-M1 a transaction at the clause erase generation does not keep it (KILL ddi_is_garbage: a clause a transaction erased)', Q,
      '                if erased >= g0 && erased < GEN_TRMAX(g0)\n',
      '                if erased > g0 && erased < GEN_TRMAX(g0)\n'),
    m('DP-M2 a clause erased globally is judged by the transactions (KILL ddi_is_garbage: erased globally)', Q,
      '        if erased >= GEN_TRANSACTION_BASE && tr_starts !== nothing && !isempty(tr_starts)\n',
      '        if tr_starts !== nothing && !isempty(tr_starts)\n'),
    m('DP-M3 the space of a transaction has no end (KILL ddi_is_garbage: the last generation of the space)', Q,
      '                if erased >= g0 && erased < GEN_TRMAX(g0)\n',
      '                if erased >= g0\n'),
    m('DP-M4 GEN_TRMAX is the first generation of the next space (KILL GEN_TRMAX)', Q,
      'GEN_TRMAX(g0::gen_t)::gen_t = g0 | (GEN_TRANSACTION_SIZE - gen_t(1))\n',
      'GEN_TRMAX(g0::gen_t)::gen_t = g0 + GEN_TRANSACTION_SIZE\n'),
    m('DP-M5 cleanDefinition! drops the transactions (KILL cleanDefinition!: the generations reach ddi_is_garbage)', Q,
      'ddi_is_garbage(ddi, start, tr_starts, cl)\n',
      'ddi_is_garbage(ddi, start, nothing, cl)\n'),
    m('DP-M6 the messages are printed inside print_message too (KILL trace_gc inside print_message)', Q,
      "    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0\n",
      "    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC)\n"),
    m('DP-M7 cgc(done) names the bytes pending as the bytes gained (KILL g_messages)', Q,
      "            ld, removed, erased_pending - gd.clauses_erased_size,\n",
      "            ld, removed, gd.clauses_erased_size - erased_pending,\n"),
    m('DP-M8 the final cleanup keeps the list (KILL removeClausesPredicate!: the final cleanup)', Q,
      '        def.impl_clauses.first_clause = nothing\n        def.impl_clauses.last_clause = nothing\n        return deleted\n',
      '        return deleted\n'),
    m('DP-M9 the final cleanup does not mark the clauses erased (KILL the same)', Q,
      '            ATOMIC_OR(cl, Val(:flags), CL_ERASED)\n            freeClauseRef!(gd, c, ld)\n',
      '            freeClauseRef!(gd, c, ld)\n'),
    m('DP-M10 a reload leaves the break-points of an erased clause (KILL g_reload_break)', Q,
      "                        clearBreakPointsClause(gd, ld, cl)  # (void)rc\n", ''),
    m('DP-M11 the events of a reload are not delayed (KILL programs: the listener runs under L_GENERATION)', Q,
      "        delayEvents(ld)\n        PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)\n",
      "        PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)\n"),
    m("DP-M14 a destroyed module keeps its procedures (KILL a destroyed temporary module: PROC_VOLATILE, isempty)", M,
      "    abolishProceduresModule(gd, ld, m, how)             # collect the procedures\n", "    nothing                                             # collect the procedures\n"),
    m("DP-M15 a collected module is still counted (KILL the same: _statistics_modules == n)", M,
      "    @atomic gd.modules.gc_sync.statistics_modules -= 1\n", "    nothing\n"),
    m("DP-M16 acquireModulePtr counts nothing (KILL the same: gc_references == 2)", M,
      "    isPermanentModule(m) || (@atomic m.gc_references += UInt32(1))\n", "    nothing\n"),
    m("DP-M17 a collected module keeps its super modules (KILL the same)", M,
      "    @atomic :release m.supers = Int[]                   # unallocList(m->supers)\n", "    nothing                                             # unallocList(m->supers)\n"),
    m('DP-M12 a running transaction names its start, not its generation (KILL test_s13trstarts_swipl: the marking; g_two)', "src/pl-gc.jl",
      'push!(tr_starts, ld.transaction.generation)', 'push!(tr_starts, gen_start)'),
    m('DP-M13 the index cleaning does not know the transactions (KILL test_index_gap1_deps.jl gcClauseBucket!)', "src/pl-index.jl",
      '            if (cl.flags & CL_ERASED) != 0 && ddi_is_garbage(ddi, start, tr_starts, cl)\n',
      '            if (cl.flags & CL_ERASED) != 0 && ddi_is_garbage(ddi, start, nothing, cl)\n', ["test/core_lang/test_index_gap1_deps.jl"]),
]
