# ORIGINAL: VARID's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/VARID.py - the mutation battery of pl-variant.c `var_id` (:144-160), ported as `var_id` in src/pl-variant.jl (OWN-S99B).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no test
# can tell from the original. Nothing was compiled or run: the verdicts are the battery's. Every `old` was counted to occur exactly once
# in src/pl-variant.jl (python3 -I); the comments after the code make each line of `var_id` differ from its twin `vt_node_id`.
# TARGETS (audit D-0238): `var_id` is called only by `variant_cells`, which is run by `=@=` on cells: test_variant_cells.jl (the var_id rows)
# and every file that reaches the cell walk (the list V of tools/mutants/TAIL4.py, one reading of its callers, TAB-S08C).
T = ["test/core_lang/test_variant_cells.jl"]
V = T + [
    "test/core_lang/test_variant_swipl.jl",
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
VA = "src/pl-variant.jl"
TARGETS = V                                    # the baseline's (mutate_ci.py plan reads TARGETS): the union


def m(i, old, new, targets=V, equivalent=None):
    d = dict(id=i, file=VA, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


NUM = "    loc > 0 && (n = _vt_id(ld, loc)) != 0 && return n      # if ( (w&FIRST_MASK) ) return valVar(w)\n"
LEN = "    n = length(ld.vt_nodes)                                 # n = entriesBuffer(buf, node) (1-based here)\n"
REC = "    loc > 0 && _vt_id!(ld, loc, n)                          # *p = consVar(n)\n"
ADD = ("    add_node_buffer(ld.vt_nodes, vt_node(loc, w, 0, 0))     # node new = {p, w, 0, 0}; add_node_buffer(buf, &new)\n" + LEN)

MUTANTS = [
    # the "already numbered" test
    m("VARID-known-never", NUM,
      "    false && (n = _vt_id(ld, loc)) != 0 && return n         # if ( (w&FIRST_MASK) ) return valVar(w)\n"),
    m("VARID-known-ne", NUM,
      "    loc > 0 && (n = _vt_id(ld, loc)) == 0 && return n      # if ( (w&FIRST_MASK) ) return valVar(w)\n"),
    m("VARID-known-slot", NUM,
      "    loc >= 0 && (n = _vt_id(ld, loc)) != 0 && return n     # if ( (w&FIRST_MASK) ) return valVar(w)\n"),
    m("VARID-known-plus", NUM,
      "    loc > 0 && (n = _vt_id(ld, loc)) != 0 && return n + 1  # if ( (w&FIRST_MASK) ) return valVar(w)\n"),
    # the new node
    m("VARID-node-orig", ADD,
      "    add_node_buffer(ld.vt_nodes, vt_node(loc, word(1), 0, 0))\n" + LEN),
    m("VARID-node-loc", ADD,
      "    add_node_buffer(ld.vt_nodes, vt_node(loc + 1, w, 0, 0))\n" + LEN),
    m("VARID-node-a", ADD,
      "    add_node_buffer(ld.vt_nodes, vt_node(loc, w, 1, 0))\n" + LEN),
    m("VARID-node-b", ADD,
      "    add_node_buffer(ld.vt_nodes, vt_node(loc, w, 0, 1))\n" + LEN),
    m("VARID-node-none", ADD,
      "    nothing\n" + LEN),
    m("VARID-n-zero-based", LEN,
      "    n = length(ld.vt_nodes) - 1                             # n = entriesBuffer(buf, node) (1-based here)\n"),
    # the number recorded
    m("VARID-rec-none", REC, "    nothing                                                 # *p = consVar(n)\n"),
    m("VARID-rec-off", REC,
      "    loc > 0 && _vt_id!(ld, loc, n + 1)                      # *p = consVar(n)\n"),
    m("VARID-rec-slot", REC,
      "    loc >= 0 && _vt_id!(ld, loc, n)                         # *p = consVar(n)\n"),
    m("VARID-rec-loc", REC,
      "    loc > 0 && _vt_id!(ld, loc + 1, n)                      # *p = consVar(n)\n"),
    m("VARID-ret-off", "    return n\nend\n\n# PORT: pl-variant.c Root as vt_root",
      "    return n + 1\nend\n\n# PORT: pl-variant.c Root as vt_root"),
    # the callers in variant_cells
    m("VARID-call-i-right", "            i = var_id(ld, p1, word(0))\n", "            i = var_id(ld, p2, word(0))\n"),
    m("VARID-call-j-left", "            j = var_id(ld, p2, word(0))\n", "            j = var_id(ld, p1, word(0))\n"),
    m("VARID-call-i-term", "            i = var_id(ld, p1, word(0))\n", "            i = vt_node_id(ld, p1, word(0))\n",
      equivalent="src/pl-variant.jl:var_id vs vt_node_id - read, not run: the two bodies are the same statements over the same side vector "
                 "(a location holds a variable or a compound, never both), so the call returns the same number and leaves the same state."),
    m("VARID-call-j-term", "            j = var_id(ld, p2, word(0))\n", "            j = vt_node_id(ld, p2, word(0))\n",
      equivalent="src/pl-variant.jl:var_id vs vt_node_id - read, not run: the two bodies are the same statements over the same side vector "
                 "(a location holds a variable or a compound, never both), so the call returns the same number and leaves the same state."),
]
