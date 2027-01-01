# ORIGINAL: S13HOLD's mutant list - no swipl-devel counterpart.
# tools/mutants/S13HOLD.py - the reference count of a clause and the walks that keep one (pl-proc.c, pl-transaction.c, pl-event.c, pl-wam.c at
# af9e2e7e). Format: tools/mutate_drive.py's. KILL names the testset of test/core_lang/test_s13hold_wb.jl. Nothing was run when it was written.
H = "test/core_lang/test_s13hold_wb.jl"
WRAP = "test/core_lang/test_wrap_swipl.jl"
CGC = "test/core_lang/test_cgc_consider_swipl.jl"
GCT8 = "test/core_lang/test_s13gct8_swipl.jl"
CLIT = "test/core_lang/test_s13clit_wb.jl"
CLAG = "test/core_lang/test_s13clag_wb.jl"
LCGC = "test/core_lang/test_sync10121_localcgc.jl"
TRANS = "test/core_lang/test_transaction_swipl.jl"
EVENT = "test/core_lang/test_event_swipl.jl"
COPY = "test/db/test_copy_predicate_clauses_swipl.jl"
RELOAD = "test/db/test_reload_blocks_swipl.jl"
INDEX = ["test/core_lang/test_struct_d.jl", "test/core_lang/test_index_gap1.jl", "test/core_lang/test_index_delete_clause.jl",
         "test/db/test_sync1110_index.jl"]
GC = [H, WRAP, CGC, GCT8, CLIT, CLAG, LCGC]
TARGETS = [H, WRAP, CGC, GCT8, CLIT, CLAG, LCGC, TRANS, EVENT, COPY, RELOAD] + INDEX
P = "src/pl-proc.jl"
T = "src/pl-transaction.jl"
E = "src/pl-event.jl"
W = "src/pl-wam.jl"
S = "src/pl-srcfile.jl"
I = "src/pl-index.jl"


def m(i, file, old, new, targets):
    return dict(id="S13HOLD-" + i, file=file, targets=targets, old=old, new=new)


# The h13 kill claims of the deep-index rows ended with cbac036f6 (a retract updates the deep indexes: h13 d_* read 0, as
# swipl 11.1.3); the rows on that code are tools/mutants/S13N14FIN.py.
MUTANTS = [
    m("erased-not-counted-down (KILL h03, h04)", P,
      "        ATOMIC_SUB(gd, Val(:clauses_erased), 1)         # ATOMIC_DEC(&GD->clauses.erased)\n", "", GC),
    m("walk-not-seen (KILL h03: the clause lingers)", P, "        if !activePredicate(active_defs, def)\n", "        if true\n", GC),
    m("walk-of-another (KILL h03: another predicate)", P, "        if !activePredicate(active_defs, def)\n",
      "        if active_defs !== nothing && isempty(active_defs)\n", GC),
    m("lingering-dropped (KILL h03: _ho_count(c1) == 0)", P, "            freeClauseRef!(gd, cref, ld)\n        else\n            lingerClauseRef!",
      "            nothing\n        else\n            lingerClauseRef!", GC),
    m("lingering-not-emptied (KILL h03: isempty)", P, "    empty!(gd.clauses_lingering)\n", "", GC),
    m("cleanup-lingers (KILL h10)", P, "    if gd.halt_cleaning != CLN_DATA\n        lock(gd.clauses_lingering_lock)\n",
      "    if true\n        lock(gd.clauses_lingering_lock)\n", GC),
    m("local-to-global-list (KILL h07: _ho_refs)", P, "    if ld !== nothing && ld.clauses_local.active        # see localClauseGC()\n",
      "    if false\n", GC),
    m("assert-keeps-its-hold (KILL h02)", P, "    release_clause!(gd, clause, ld)                     # out:\n", "", GC),
    m("veto-keeps-its-hold (KILL h01 h_veto)", P,
      "        retractClauseDefinition!(gd, ld, def, clause, false)          # error: retractClauseDefinition(def, clause, false)\n        release_clause!(gd, clause, ld)\n",
      "        retractClauseDefinition!(gd, ld, def, clause, false)          # error: retractClauseDefinition(def, clause, false)\n", [H, EVENT]),
    m("acquire-def-empty (KILL h03)", P, "    @atomic ld.thread_info.access_predicate = def       # LD->thread.info->access.predicate = def\n",
      "", [H, LCGC]),
    m("release-def-empty (KILL h03, h09)", P, "    @atomic :release ld.thread_info.access_predicate = nothing\n", "", [H, LCGC, COPY, RELOAD]),
    m("copy-leaves-its-walk (KILL h09)", P, "        cref = cref.next\n    end\n    release_def(ld)\n\n    return FTRUE\n",
      "        cref = cref.next\n    end\n\n    return FTRUE\n", [H, COPY]),
    m("event-not-held (KILL h05)", E, "            dev = delayed_event{T}(ev, cl, 0, nothing)\n            acquire_clause(cl)\n",
      "            dev = delayed_event{T}(ev, cl, 0, nothing)\n", [H, EVENT]),
    m("break-event-not-held (KILL h05)", E, "            dev = delayed_event{T}(ev, cl, event_arg(Int, args, 2), nothing)\n            acquire_clause(cl)\n",
      "            dev = delayed_event{T}(ev, cl, event_arg(Int, args, 2), nothing)\n", [H, EVENT]),
    m("event-not-released (KILL h05)", E,
      "                    noerror = _send_delayed_event(gd, ld, b, i, dev.clause::Clause{T})\n                    sent += 1\n                    release_clause!(gd, dev.clause::Clause{T}, ld)\n",
      "                    noerror = _send_delayed_event(gd, ld, b, i, dev.clause::Clause{T})\n                    sent += 1\n", [H, EVENT]),
    m("table-not-released (KILL h01 h_once, h06)", T, "        tr_free_clause_symbol(gd, ld, cl)\n", "        nothing\n", [H, TRANS]),
    m("table-last-value (KILL h06: GEN_ASSERTA)", T, "    get!(tr_clause_table(ld.transaction), clause, lgen)\n",
      "    tr_clause_table(ld.transaction)[clause] = lgen\n", [H, TRANS]),
    m("merge-holds-twice (KILL h01 h_two, h06)", T, "        if get!(into, cl, v) == v\n            acquire_clause(cl)                              # new in outer table\n        else\n",
      "        if get!(into, cl, v) == v\n            acquire_clause(cl)                              # new in outer table\n        else\n            acquire_clause(cl)\n", [H, TRANS]),
    m("merge-does-not-hold (KILL h01 h_innerd, h06)", T, "            acquire_clause(cl)                              # new in outer table\n", "", [H, TRANS]),
    # the end of a thread: tools/mutants/S13TGTHOLD.py (S13TGTHOLD2: the instance goes to clause GC, as destroyDefinition does)
    # D-1707 item 1: the references of an index inside a list hold their clause, those of the predicate's own indexes are not counted (IR1 to IR7)
    m("list-reference-not-counted (KILL h11, h02: the counts)", P,
      "    acquire_clause(clause)\n    return ClauseRef{T}(nothing, key, clause, nothing)\n",
      "    return ClauseRef{T}(nothing, key, clause, nothing)\n", GC + INDEX),
    m("deep-reference-not-counted (KILL h11 hj: _ho_count(c7) == 1 + n7[2])", P,
      "    deep ? newClauseRef(clause, key) : ClauseRef{T}(nothing, key, clause, nothing)\n",
      "    ClauseRef{T}(nothing, key, clause, nothing)\n", GC + INDEX),
    m("every-reference-counted (KILL h11 hi)", P,
      "    deep ? newClauseRef(clause, key) : ClauseRef{T}(nothing, key, clause, nothing)\n",
      "    newClauseRef(clause, key)\n", GC + INDEX),
    m("no-index-is-deep (KILL h14)", I,
      "_is_deep_index(ci::clause_index)::Bool = ci.position[1] != END_INDEX_POS\n",
      "_is_deep_index(ci::clause_index)::Bool = false\n", GC + INDEX),
    m("freed-deep-index-keeps (KILL h12 hj)", I,
      "                elseif deep                         # DIVERGES (IR4", "                elseif false                        # DIVERGES (IR4", GC + INDEX),
    m("own-index-cell-gives-back (KILL h11 hi, h12 hi)", I,
      "                elseif deep                         # DIVERGES (IR4", "                else                                # DIVERGES (IR4", GC + INDEX),
    m("freed-deep-list-keeps (KILL h14: IR3)", I,
      "        deep && gd !== nothing && lingerClauseRef!(gd, cr, ld)\n", "", GC + INDEX),
    m("deleted-cell-keeps (KILL h14: IR5)", I,
      "                deep && gd !== nothing && lingerClauseRef!(gd, c, ld)   # DIVERGES (IR5, pl-index.c:1558): else the cell holds no clause\n", "", [H] + INDEX),
    m("cleaned-list-cell-keeps (KILL h14: IR6)", I,
      "                deep && gd !== nothing && lingerClauseRef!(gd, c, ld)   # DIVERGES (IR6, pl-index.c:1601): else the cell holds no clause\n", "", [H] + INDEX),
    m("cleaned-cell-keeps (KILL h14: IR7)", I,
      "            elseif deep                             # DIVERGES (IR7", "            elseif false                            # DIVERGES (IR7", [H] + INDEX),
    m("cleaned-own-cell-gives-back (KILL h11 hi: given back once)", I,
      "            elseif deep                             # DIVERGES (IR7", "            else                                    # DIVERGES (IR7", GC + INDEX),
    m("lingering-list-index-is-a-number (KILL h11 hj)", "src/pl-alloc.jl",
      "        if object.is_list || _is_deep_index(object)\n", "        if false\n", GC + INDEX),
    m("released-clause-held-again (KILL h15: count 0)", I,
      "        deep && !_acquire_held_clause(cl) && return nothing     # (***)\n",
      "        deep && acquire_clause(cl)\n", [H] + INDEX),
    m("fill-keeps-its-hold (KILL h15: count 3)", I,
      "        deep && release_clause!(gd, cl)                 # the cells hold it now\n", "", [H] + INDEX),
    m("supervisor-walk-stays-open (KILL h09; without the acquire_def no row fails: one thread sees no difference)", "src/pl-supervisor.jl",
      "    ld === nothing || release_def(ld)\n    return found\n", "    return found\n", [H, RELOAD]),
    m("julia-error-keeps-the-assert's-hold (KILL h16)", P,
      "        finally\n            release_clause!(gd, clause, ld)\n        end\n        rethrow()\n", "        finally\n        end\n        rethrow()\n", [H, EVENT]),
    m("julia-error-keeps-the-new-clause (KILL h16 h_edup)", P,
      "        try\n            retractClauseDefinition!(gd, ld, def, clause, false)\n", "        try\n", [H, EVENT]),
    m("julia-error-keeps-the-retract's-access (KILL h16)", P,
      "                    ctx.flags = flags0\n                    free_retract_context!(ld, ctx, k)\n                    rethrow()\n",
      "                    ctx.flags = flags0\n                    rethrow()\n", [H, EVENT]),
    m("julia-error-leaves-the-transaction (KILL h16)", "src/pl-transaction.jl",
      "        _transaction_unwind!(gd, ld, outer, nested)\n", "", [H, TRANS]),
    m("julia-error-leaves-the-inner-transaction (KILL h16 h_enest: the stack)", "src/pl-transaction.jl",
      "        (parent === nothing || parent === outer) && return nothing  # not entered, or left\n", "        return nothing\n", [H, TRANS]),
    m("seen-clause-is-garbage (KILL h11: not freed while a generation sees it)", P,
      "            if GLOBALLY_VISIBLE_CLAUSE(cl, ddi.access[i])\n                return false\n",
      "            if GLOBALLY_VISIBLE_CLAUSE(cl, ddi.access[i])\n                return true\n", GC + INDEX),
]
