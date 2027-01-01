# Mutants of S13TRIEROWS5, src/pl-tabling.jl (NOT RUN when written): one per release site of the new rows, `ld` dropped.
# KILL: test/core_lang/test_s13trierows5_wb.jl (the released word is `ld.atoms_unregistering` only with `ld`).
# The pl-trie.c row of the same file is mutant S13TRIEAG-57.
T1 = "test/core_lang/test_s13trierows5_wb.jl"
TARGETS = [
    T1,
    "test/core_lang/test_s13trierows_wb.jl",
    "test/core_lang/test_s13trierows3_wb.jl",
    "test/core_lang/test_s13trierows4_wb.jl",
    "test/core_lang/test_s13trieagb_wb.jl",
    "test/core_lang/test_tabling_restraint_wb_swipl.jl",
    "test/core_lang/test_shared_tables_swipl.jl",
    "test/core_lang/test_tabling_answer_subsumption_upstream_swipl.jl",
    "test/core_lang/test_tabling_monotonic_swipl.jl",
    "test/core_lang/test_tabling_wfs_swipl.jl",
    "test/core_lang/test_tabling_tb8rows_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_answers_swipl.jl",
]
F = "src/pl-tabling.jl"

# No rows -2 and -3 (withdrawn, S13CIFIX5): the two `trie_delete` calls of the answer count restraint stand in the branch of
# `tbl_add_answer_found` where `nd.value == 0`, and `trie_delete` does nothing for a node without a value (src/pl-trie.jl, pl-trie.c:2674),
# so `ld` is never read there: dropping it is an equivalent change.
MUTANTS = [
    dict(id='S13TRIEROWS5-1 the answer size restraint deletes without ld',
         file=F, targets=TARGETS,
         old='            elseif sym_key(action) == sym_key(mk_sym(T, :fail)) ||\n                !tbl_wl_tripwire(ld, wl, action, mk_sym(T, :max_table_answer_size))\n                trie_delete(_query_gd(ld), atrie, nid, true, ld)\n',
         new='            elseif sym_key(action) == sym_key(mk_sym(T, :fail)) ||\n                !tbl_wl_tripwire(ld, wl, action, mk_sym(T, :max_table_answer_size))\n                trie_delete(_query_gd(ld), atrie, nid, true)\n'),
    dict(id='S13TRIEROWS5-4 the monotonic garbage is pruned without ld',
         file=F, targets=TARGETS,
         old='            prune_trie(_query_gd(ld), atrie, root, nothing, ld)\n',
         new='            prune_trie(_query_gd(ld), atrie, root, nothing)\n'),
    dict(id='S13TRIEROWS5-5 the losing shared table is released without ld',
         file=F, targets=TARGETS,
         old="            PL_unregister_atom(gd.atoms, symb, ld)   # PL_unregister_atom(symb): the reference of `trie_symbol`'s lookup\n",
         new="            PL_unregister_atom(gd.atoms, symb)   # PL_unregister_atom(symb): the reference of `trie_symbol`'s lookup\n"),
    dict(id='S13TRIEROWS5-6 a full IDG pool releases the index trie without ld',
         file=F, targets=TARGETS,
         old='        PL_unregister_atom(gd.atoms, t.symbol, ld)   # PL_unregister_atom(t->symbol)\n',
         new='        PL_unregister_atom(gd.atoms, t.symbol)   # PL_unregister_atom(t->symbol)\n'),
    dict(id='S13TRIEROWS5-7 the completed answer clause discards without ld',
         file=F, targets=TARGETS,
         old='    trie_maybe_discard_nodes(_query_gd(ld), atrie, ld)\n',
         new='    trie_maybe_discard_nodes(_query_gd(ld), atrie)\n'),
    dict(id='S13TRIEROWS5-8 the negative literal agenda runs without ld',
         file=F, targets=TARGETS,
         old='                push_propagate(agenda, wl, 0, false)\n                _run_agenda(gd, agenda, ld)\n',
         new='                push_propagate(agenda, wl, 0, false)\n                _run_agenda(gd, agenda)\n'),
    dict(id='S13TRIEROWS5-9 the positive answer agenda runs without ld',
         file=F, targets=TARGETS,
         old='                        push_propagate(agenda, dwl, r, an == 0 || at.nodes[an].value != 0)\n                        _run_agenda(gd, agenda, ld)\n',
         new='                        push_propagate(agenda, dwl, r, an == 0 || at.nodes[an].value != 0)\n                        _run_agenda(gd, agenda)\n'),
    dict(id='S13TRIEROWS5-10 a forced unconditional answer is deleted without ld',
         file=F, targets=TARGETS,
         old='            truth || trie_delete(gd, atrie, answer, false, ld)          # TBD: propagate?\n',
         new='            truth || trie_delete(gd, atrie, answer, false)          # TBD: propagate?\n'),
]
