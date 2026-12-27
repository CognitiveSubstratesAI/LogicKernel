# ORIGINAL: S13LOCKT's mutant list: no swipl-devel counterpart.
# Mutation battery of the release and the lock order of the shared answer tables' mutexes (src/pl-tabling.jl; audit D-1623 item 5b). Format:
# tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off test/core_lang/test_s13lockt.jl, none observed.
# TARGETS (audit D-0238): the new file and the test files that call a mutated function or make a shared table (S13ES's list holds them).
# No mutant here can wait for ever in the new file: the main task releases its locks after a bounded wait.
T = "test/core_lang/test_s13lockt.jl"
TARGETS = [
    T,
    "test/core_lang/test_s13es_lock_order.jl",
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
    dict(id="S13LOCKT-CW1 COMPLETE_WORKLIST releases the mutex only when its code returns (KILL `lt04`)",
         file=TAB, targets=TARGETS,
         old="        cv_broadcast(gd.tabling_cvar)\n    finally\n        unlock(gd.tabling_cvar)                     # UNLOCK_SHARED_TABLE\n",
         new="        cv_broadcast(gd.tabling_cvar)\n        unlock(gd.tabling_cvar)\n    catch\n        rethrow()\n"),
    dict(id="S13LOCKT-CW2 COMPLETE_WORKLIST takes the pool lock before the mutex (KILL `lt05`: the pool is held while it waits)",
         file=TAB, targets=TARGETS,
         old="    lock(gd.tabling_cvar)                           # LOCK_SHARED_TABLE\n    try\n        atrie.tid != 0 || take_trie(atrie, PL_thread_self(ld))\n",
         new="    lock(gd.tabling_node_pool.lock)\n    lock(gd.tabling_cvar)\n    unlock(gd.tabling_node_pool.lock)\n    try\n        atrie.tid != 0 || take_trie(atrie, PL_thread_self(ld))\n"),
    dict(id="S13LOCKT-AB1 abolish_shared_table keeps the mutex for a table another thread owns (KILL `lt07`)",
         file=TAB, targets=TARGETS,
         old="            atrie.flags |= TRIE_ABOLISH_ON_COMPLETE\n        end\n    finally\n",
         new="            atrie.flags |= TRIE_ABOLISH_ON_COMPLETE\n            lock(gd.tabling_cvar)\n        end\n    finally\n"),
    dict(id="S13LOCKT-IN1 install_shared_table keeps the mutex when the variant already has a table (KILL `lt03`)",
         file=TAB, targets=TARGETS,
         old="            return value_trie(gd, node.value)\n        end\n        node.value = symb\n",
         new="            lock(gd.tabling_cvar)\n            return value_trie(gd, node.value)\n        end\n        node.value = symb\n"),
    dict(id="S13LOCKT-CR1 shared_variant_table_create takes the trie table's lock before the mutex (KILL `lt06`: held while it waits)",
         file=TAB, targets=TARGETS,
         old="    if gd.tabling_variant_table == 0\n        lock(gd.tabling_cvar)\n        try\n            if gd.tabling_node_pool === nothing\n",
         new="    if gd.tabling_variant_table == 0\n        lock(gd.tries.lock)\n        lock(gd.tabling_cvar)\n        unlock(gd.tries.lock)\n        try\n            if gd.tabling_node_pool === nothing\n"),
]
