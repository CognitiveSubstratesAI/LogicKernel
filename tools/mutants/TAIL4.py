# ORIGINAL: TAIL4's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/TAIL4.py - the mutation battery of the seven names TAIL4 wrote: pl-funct.c `FUNCTOR`, pl-termwalk.c
# `ac_clearTermAgenda`, pl-prof.c `prof_clear_environments` and `prof_clear_choicepoints`, pl-tabling.c `sdg_init`,
# pl-variant.c `add_node_buffer`, pl-rec.c `markAtomsRecord`.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. Nothing was compiled or run: the verdicts are the battery's. Every `old` was counted to occur
# exactly once in its file (python3 -I).
# TARGETS (audit D-0238): the six names other than `add_node_buffer` have no caller in the kernel, so the only test that reaches them
# is test_tail4.jl. `add_node_buffer` is called by `vt_node_id`, which every variant check runs: its rows add the variant files.
# NOT MUTATED: the loops of `ac_clearTermAgenda`, `prof_clear_environments` and `prof_clear_choicepoints` (a loop condition).
# MARK-MOVE3 added pl-prof.c `prof_clear_stacks` (3 rows, TAIL4-ps-*; no caller, so TARGETS is test_tail4.jl); the verdicts of those rows are the battery's.
T = ["test/core_lang/test_tail4.jl"]
# `add_node_buffer` is run by `vt_node_id`, which only the cell walk of pl-variant.jl calls (`isomorphic_cells`, `variant_cells`); test_variant_swipl.jl
# and test_tabling_variant_swipl.jl use the generic `is_variant_ptr` (term layer) and do not reach it, so V adds the files that run the walk
# (TAB-S08C: the same list as CELLS of tools/mutants/TAB8.py, one reading of its callers: `=@=` goals on the kernel, `is_variant_frame` through the
# overflow context, the monotonic IDG edge checks `find_dep` / `mono_index_find`).
V = T + [
    "test/core_lang/test_variant_swipl.jl",
    "test/core_lang/test_variant_cells.jl",
    "test/core_lang/test_tabling_variant_swipl.jl",
    "test/core_lang/test_variant_termset_swipl.jl",
    "test/core_lang/test_unify_swipl.jl",
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_term.jl",
    "test/core_lang/test_tabling_answers_swipl.jl",
    "test/core_lang/test_attvar_wakeup.jl",
    "test/foreign/test_builtins_swipl.jl",
    "test/core_lang/test_gc_upstream_swipl.jl",
    "test/core_lang/test_trie_gen_swipl.jl",
    "test/core_lang/test_trie_compiled_swipl.jl",
    "test/core_lang/test_prims_c_swipl.jl",
    "test/core_lang/test_tabling_answer_insert_upstream_swipl.jl",
    "test/core_lang/test_tabling_incr_answer_subsumption_upstream_swipl.jl",
    "test/core_lang/test_tabling_monotonic_lazy_upstream_swipl.jl",
    "test/core_lang/test_tabling_monotonic_upstream_swipl.jl",
    "test/core_lang/test_tabling_reeval_upstream_swipl.jl",
    "test/core_lang/test_tabling_reeval_exceptions_upstream_swipl.jl",
    "test/core_lang/test_tabling_wfs_upstream_swipl.jl",
    "test/core_lang/test_tabling_tb4rows2_swipl.jl",
    "test/core_lang/test_stack_overflow_swipl.jl",
    "test/core_lang/test_overflow_context_swipl.jl",
    "test/core_lang/test_stack_limit.jl",
    "test/core_lang/test_local_stack.jl",
    "test/core_lang/test_tabling_monotonic_swipl.jl",
    "test/core_lang/test_tabling_tb7rows_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_tb9rows_swipl.jl",
    "test/core_lang/test_tabling_mono_reuse_upstream_swipl.jl",
    "test/core_lang/test_tabling_mono_subsumptive_upstream_swipl.jl",
    "test/core_lang/test_tabling_w2_swipl.jl",
    "test/core_lang/test_tabling_triech_swipl.jl",
    "test/core_lang/test_tabling_transaction_swipl.jl",
    "test/core_lang/test_tabling_events_swipl.jl",
    "test/core_lang/test_tabling_abolish_bulk_upstream_swipl.jl",
]
TARGETS = V                                    # the baseline's (mutate_ci.py plan reads TARGETS): the union
F = "src/pl-funct.jl"
W = "src/pl-termwalk.jl"
P = "src/pl-prof.jl"
S = "src/pl-tabling.jl"
VA = "src/pl-variant.jl"
R = "src/pl-rec.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # FUNCTOR
    m("TAIL4-fn-swap", F, "(Int(n), Int(a))     # { n, a }", "(Int(a), Int(n))     # { n, a }"),
    # ac_clearTermAgenda
    m("TAIL4-ac-nowork", W, "        a.work = pop!(a.stack)\n    end\n    return nothing\nend\n\n# ── the LR agenda on CELLS",
      "        pop!(a.stack)\n    end\n    return nothing\nend\n\n# ── the LR agenda on CELLS"),
    # prof_clear_environments
    m("TAIL4-pe-null", P, "    fr == 0 && return 0\n    while true\n        f = ld.frames[fr]\n",
      "    fr == 0 && return 1\n    while true\n        f = ld.frames[fr]\n"),
    m("TAIL4-pe-marked", P, "(f.flags & UInt32(FR_MARKED)) != 0 && return 0\n        f.flags |= UInt32(FR_MARKED)",
      "(f.flags & UInt32(FR_MARKED)) == 0 && return 0\n        f.flags |= UInt32(FR_MARKED)"),
    m("TAIL4-pe-nomark", P, "        f.flags |= UInt32(FR_MARKED)\n        f.prof_node = 0",
      "        f.flags |= UInt32(0)\n        f.prof_node = 0"),
    m("TAIL4-pe-node", P, "        f.prof_node = 0                                 # fr->prof_node = NULL\n", ""),
    m("TAIL4-pe-top", P, "f.parent != 0 || return queryOfFrame(ld, fr)", "f.parent == 0 || return queryOfFrame(ld, fr)"),
    m("TAIL4-pe-query", P, "f.parent != 0 || return queryOfFrame(ld, fr)", "f.parent != 0 || return 0"),
    # prof_clear_choicepoints
    m("TAIL4-pc-frame", P, "        prof_clear_environments(ld, c.frame)\n", "        prof_clear_environments(ld, c.parent)\n"),
    m("TAIL4-pc-next", P, "        ch = c.parent\n    end\n    return nothing", "        ch = 0\n    end\n    return nothing"),
    # prof_clear_stacks
    m("TAIL4-ps-null", P, "    while fr != 0\n        qf = prof_clear_environments(ld, fr)", "    while fr == 0\n        qf = prof_clear_environments(ld, fr)"),
    m("TAIL4-ps-choices", P, "        prof_clear_choicepoints(ld, ch)\n        q = ld.queries[qf]", "        q = ld.queries[qf]"),
    m("TAIL4-ps-frame", P, "        qf = prof_clear_environments(ld, fr)\n        qf == 0", "        qf = prof_clear_environments(ld, ch)\n        qf == 0"),
    # sdg_init
    m("TAIL4-sdg-guard", S, "if st.dependency5 == 0 ", "if st.dependency5 != 0 "),
    m("TAIL4-sdg-name", S, "Symbol(SDG_ATOM_NAMES[i])", "Symbol(SDG_ATOM_NAMES[1])"),
    m("TAIL4-sdg-table", S, "st.table5 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :table)), 5)",
      "st.table5 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :table)), 4)"),
    m("TAIL4-sdg-edge", S, "st.edge4 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :edge)), 4)",
      "st.edge4 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :scc)), 4)"),
    m("TAIL4-sdg-scc", S, "st.scc3 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :scc)), 3)",
      "st.scc3 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :scc)), 2)"),
    # add_node_buffer
    m("TAIL4-nb-push", VA, "    push!(b, obj)  ", "    pushfirst!(b, obj)  ", V),
    m("TAIL4-nb-ret", VA, "    return true\nend\n\n# PORT: pl-variant.c term_id as vt_node_id",
      "    return false\nend\n\n# PORT: pl-variant.c term_id as vt_node_id", T),
    # markAtomsRecord
    m("TAIL4-mr-noop", R, "    scanAtomsRecord(ld, record, markAtom)               # ci.version_map",
      "    scanAtomsRecord(ld, record, w -> nothing)           # ci.version_map"),
]
