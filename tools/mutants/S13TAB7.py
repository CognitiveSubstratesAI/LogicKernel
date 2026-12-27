# Mutants of S13TAB7: pl-tabling.c and pl-trie.c read against src/pl-tabling.jl and src/pl-trie.jl (NOT RUN when written).
# KILL: each row's comment names the testset that should fail.
C = "test/core_lang/"
WB = C + "test_s13tab7_wb.jl"
SP = C + "test_g1gc_safe_points.jl"
TARGETS = [
    WB,
    SP,
    C + "test_g1d_swipl.jl",
    C + "test_tabling_tb4rows_swipl.jl",
    C + "test_tabling_wfs_swipl.jl",
    C + "test_tabling_variant_swipl.jl",
    C + "test_tabling_idg_swipl.jl",
]
TAB = "src/pl-tabling.jl"
TRI = "src/pl-trie.jl"

MUTANTS = [
    # testset "$tbl_add_global_delays/2 binds an unbound list only"
    dict(id="S13TAB7-1 tbl_add_global_delays: a bound list is unified",
         file=TAB, targets=TARGETS,
         old="        return PL_is_variable(ld, A2) && PL_unify(ld, A2, tail) ? FTRUE : FFALSE\n",
         new="        return PL_unify(ld, A2, tail) ? FTRUE : FFALSE\n"),
    # testset "the term of a trie node is made after a collection"
    dict(id="S13TAB7-2 unify_trie_term: no collection",
         file=TRI, targets=TARGETS,
         old="        makeMoreStackSpace(ld, rcu, ALLOW_GC) || return (false, parent)   #",
         new="        makeMoreStackSpace(ld, rcu, ALLOW_SHIFT) || return (false, parent)   #"),
    # testset "a full global stack is reported by unify_trie_ret"
    dict(id="S13TAB7-3 unify_trie_ret: the room is not tested",
         file=TAB, targets=TARGETS,
         old="    hasGlobalSpace(ld, arity + 1) || return GLOBAL_OVERFLOW\n",
         new=""),
    dict(id="S13TAB7-4 get_answer_table: no retry after the overflow",
         file=TAB, targets=TARGETS,
         old="                    makeMoreStackSpace(ld, rcu, ALLOW_GC) && @goto retry\n",
         new=""),
    # testset "pruning the answers of a lazy monotonic table"
    dict(id="S13TAB7-5 update_subsuming_answers: the queues are not pruned",
         file=TAB, targets=TARGETS,
         old="            idg !== nothing && idg.lazy && prune_deleted_mdeps(ld, idg)\n",
         new=""),
    dict(id="S13TAB7-6 update_subsuming_answers: the queues of any table are pruned",
         file=TAB, targets=TARGETS,
         old="            idg !== nothing && idg.lazy && prune_deleted_mdeps(ld, idg)\n",
         new="            idg !== nothing && prune_deleted_mdeps(ld, idg)\n"),
    # test_g1gc_safe_points.jl, rows g47 to g49 and the table against the code
    dict(id="S13TAB7-7 update_delay_list_any: no collection",
         file=TAB, targets=TARGETS,
         old="        ensureGlobalSpace(ld, count + 2, ALLOW_GC, :update_delay_list_any) ||",
         new="        ensureGlobalSpace(ld, count + 2, 0, :update_delay_list_any) ||"),
    dict(id="S13TAB7-8 tbl_set_delay_list: no collection",
         file=TAB, targets=TARGETS,
         old="    ensureGlobalSpace(ld, 0, ALLOW_GC, :tbl_set_delay_list) ||",
         new="    ensureGlobalSpace(ld, 0, 0, :tbl_set_delay_list) ||"),
    dict(id="S13TAB7-9 unify_dependency: no collection",
         file=TAB, targets=TARGETS,
         old="    ensureStackSpace_ex(ld, 10, 5, ALLOW_GC, :unify_dependency) ||",
         new="    ensureStackSpace_ex(ld, 10, 5, 0, :unify_dependency) ||"),
    dict(id="S13TAB7-10 answer_update_delay_list: no collection",
         file=TAB, targets=TARGETS,
         old="        ensureStackSpace_ex(ld, 10, 2, ALLOW_GC, :answer_update_delay_list) ||",
         new="        ensureStackSpace_ex(ld, 10, 2, 0, :answer_update_delay_list) ||"),
]
