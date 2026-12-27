# ORIGINAL: S13ES's mutant list: no swipl-devel counterpart.
# Mutation battery of the lock order of the shared answer tables and of the failing path of claim_answer_table (src/pl-tabling.jl; audit D-1621
# item 6). Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off
# test/core_lang/test_s13es_lock_order.jl (lo01..lo04, pr01, cl01), none observed.
# TARGETS (audit D-0238): the new file and every test file that calls a mutated function or makes a shared or incremental table.
# No mutant here can wait for ever in the new file: the main task releases its locks after a bounded wait.
T = "test/core_lang/test_s13es_lock_order.jl"
TARGETS = [
    T,
    "test/core_lang/test_shared_tables_swipl.jl",
    "test/core_lang/test_tabgap1_swipl.jl",
    "test/core_lang/test_tab2c_swipl.jl",
    "test/core_lang/test_tab2e_swipl.jl",
    "test/core_lang/test_tabwait1.jl",
    "test/core_lang/test_th1_idgset.jl",
    "test/core_lang/test_trie_compiled_swipl.jl",
    "test/core_lang/test_tabling_abolish_swipl.jl",
    "test/core_lang/test_tabling_abolish_bulk_upstream_swipl.jl",
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_idg_sets_upstream_swipl.jl",
    "test/core_lang/test_tabling_tbl_sdg_upstream_swipl.jl",
    "test/core_lang/test_tabling_tb5rows_swipl.jl",
    "test/core_lang/test_tabling_tb6rows_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_tb9rows_swipl.jl",
    "test/core_lang/test_tabling_transaction_wb_swipl.jl",
]
TAB = "src/pl-tabling.jl"
MUTANTS = [
    # claim_answer_table
    dict(id="S13ES-CL1 claim_answer_table keeps the mutex when compile_trie fails (KILL `cl01`: another task cannot take it)",
         file=TAB, targets=TARGETS,
         old="                    if clref == 0 || clref == _atom_word!(ld, mk_sym(T, :error))\n                        return false\n",
         new="                    if clref == 0 || clref == _atom_word!(ld, mk_sym(T, :error))\n                        lock(gd.tabling_cvar)\n                        return false\n"),
    dict(id="S13ES-CL2 claim_answer_table takes a refused clause (0) for a compiled one (KILL `cl01`: true instead of false)",
         file=TAB, targets=TARGETS,
         old="                    if clref == 0 || clref == _atom_word!(ld, mk_sym(T, :error))\n",
         new="                    if clref == _atom_word!(ld, mk_sym(T, :error))\n"),
    dict(id="S13ES-PR1 claim_answer_table takes the mutex for a private table (KILL `pr01`)",
         file=TAB, targets=TARGETS,
         old="    if (atrie.flags & TRIE_ISSHARED) != 0 && (flags & AT_NOCLAIM) == 0\n        gd = _query_gd(ld)\n",
         new="    if (flags & AT_NOCLAIM) == 0\n        gd = _query_gd(ld)\n"),
    dict(id="S13ES-PR2 idg_new takes the mutex for a private table (KILL `pr01`)",
         file=TAB, targets=TARGETS,
         old="    (atrie.flags & TRIE_ISSHARED) != 0 || return idg_new_registered(ld, atrie)\n",
         new=""),
    dict(id="S13ES-PR3 idg_add_child takes the mutex for a private child (KILL `pr01`)",
         file=TAB, targets=TARGETS,
         old="    (ctflags & TRIE_ISSHARED) != 0 || return idg_add_edge_halves(ld, parent, child, dep)\n",
         new=""),
    dict(id="S13ES-PR4 with_new_idg takes the mutex for a private table (KILL `pr01`)",
         file=TAB, targets=TARGETS,
         old="    (atrie.flags & TRIE_ISSHARED) != 0 || return make(atrie)\n",
         new=""),
    # two locks swapped
    dict(id="S13ES-LO1 idg_add_child takes the child's stripe before the mutex (KILL `lo01`, `lo02`)",
         file=TAB, targets=TARGETS,
         old="    lock(gd.tabling_cvar)                               # LOCK_SHARED_TABLE\n    try\n        return idg_add_edge_halves(ld, parent, child, dep)\n    finally\n        unlock(gd.tabling_cvar)                         # UNLOCK_SHARED_TABLE\n    end\n",
         new="    m = lock_set(ld, child.affected, child)\n    lock(gd.tabling_cvar)\n    try\n        return idg_add_edge_halves(ld, parent, child, dep)\n    finally\n        unlock(gd.tabling_cvar)\n        unlock_set(m)\n    end\n"),
    dict(id="S13ES-LO2 idg_new takes the shared pool's lock before the mutex (KILL `lo04`)",
         file=TAB, targets=TARGETS,
         old="    lock(gd.tabling_cvar)                               # LOCK_SHARED_TABLE\n    try\n        return idg_new_registered(ld, atrie)\n    finally\n        unlock(gd.tabling_cvar)                         # UNLOCK_SHARED_TABLE\n    end\n",
         new="    pl = gd.tabling_node_pool.lock\n    lock(pl)\n    lock(gd.tabling_cvar)\n    try\n        return idg_new_registered(ld, atrie)\n    finally\n        unlock(gd.tabling_cvar)\n        unlock(pl)\n    end\n"),
]
