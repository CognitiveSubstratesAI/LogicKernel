# Mutants of S13TAB8: pl-tabling.c from C line 6956 on read against src/pl-tabling.jl (NOT RUN when written).
# KILL: each row's comment names the testset that should fail.
C = "test/core_lang/"
WB = C + "test_s13tab8_wb.jl"
SP = C + "test_g1gc_safe_points.jl"
TARGETS = [
    WB,
    SP,
    C + "test_tabling_tb3rows_swipl.jl",
    C + "test_tabling_tb4rows_swipl.jl",
    C + "test_tabling_tb4rows2_swipl.jl",
    C + "test_tabling_wfs_swipl.jl",
    C + "test_tabling_idg_swipl.jl",
    C + "test_tabling_answers_swipl.jl",
    C + "test_shared_tables_swipl.jl",
]
TAB = "src/pl-tabling.jl"

MUTANTS = [
    # testset "the condition of a moded answer shares the variables of the skeleton", rows s1 to s4
    dict(id="S13TAB8-1 tbl_answer_c: the skeleton is the moded argument",
         file=TAB, targets=TARGETS,
         old="return trie_gen_raw(ld, tr, root, A3, 0, A4, TRIE_GEN_DELAY_INFO, PL__ctx, A2)",
         new="return trie_gen_raw(ld, tr, root, A3, 0, A4, TRIE_GEN_DELAY_INFO, PL__ctx)"),
    # the same testset, row s4: the second answer comes by a redo
    dict(id="S13TAB8-2 tbl_answer_c: the skeleton is the moded argument on a redo",
         file=TAB, targets=TARGETS,
         old="return trie_gen_raw(ld, nothing, 0, A3, 0, A4, TRIE_GEN_DELAY_INFO, PL__ctx, A2)",
         new="return trie_gen_raw(ld, nothing, 0, A3, 0, A4, TRIE_GEN_DELAY_INFO, PL__ctx)"),
    # test_g1gc_safe_points.jl, rows g50 and g51 and the table against the code
    dict(id="S13TAB8-3 set_idg_current: no collection",
         file=TAB, targets=TARGETS,
         old="    ensureGlobalSpace(ld, 0, ALLOW_GC, :set_idg_current) ||",
         new="    ensureGlobalSpace(ld, 0, 0, :set_idg_current) ||"),
    dict(id="S13TAB8-4 put_supervisor_goal: no collection",
         file=TAB, targets=TARGETS,
         old="    ensureStackSpace_ex(ld, cells, arity, ALLOW_GC, :put_supervisor_goal) ||",
         new="    ensureStackSpace_ex(ld, cells, arity, 0, :put_supervisor_goal) ||"),
    # testset "a shared table that is made fresh keeps TRIE_ISTRACKED"
    dict(id="S13TAB8-5 reset_shared_answer_table: the flag is cleared",
         file=TAB, targets=TARGETS,
         old="    (atrie.flags & TRIE_ISTRACKED) != 0 && tt_abolish_table(ld, atrie)   #",
         new="    reset_answer_table_tracked(ld, atrie)   #"),
]
