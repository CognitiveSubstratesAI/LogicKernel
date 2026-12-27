# Mutants of S13TAB4: the atomic falsecount of an IDG node, a copied edge set, the thread number of two debug prints and the
# registration by `idg_new` (NOT RUN when written).
# KILL: test/core_lang/test_s13tab4_wb.jl; each id's comment names the testset that should fail.
# Rows marked "threads" can only fail with Threads.nthreads() > 1.
TARGETS = [
    "test/core_lang/test_s13tab4_wb.jl",
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_transaction_wb_swipl.jl",
    "test/core_lang/test_shared_tables_swipl.jl",
    "test/core_lang/test_tab2c_swipl.jl",
    "test/core_lang/test_tabgap1_swipl.jl",
]
S22 = "test/core_lang/test_surge_s22_class_a_swipl.jl"
MIN = "test/core_lang/test_tabling_min_swipl.jl"
TAB = "src/pl-tabling.jl"
INCL = "src/pl-incl.jl"
SET = "src/pl-idgset.jl"

MUTANTS = [
    # testset "threads that raise and lower the falsecount of one node lose no step": `isfieldatomic`
    dict(id='S13TAB4-1 idg_node: the falsecount is a plain field',
         file=INCL, targets=TARGETS,
         old='    @atomic falsecount::UInt32 ',
         new='    falsecount::Int         '),
    # the same testset, threads: the count after the raising walk
    dict(id='S13TAB4-2 idg_changed_loop: the raise is a read and a write',
         file=TAB, targets=TARGETS,
         old='                if (@atomic n.falsecount += UInt32(1)) == 1 ',
         new='                if (@atomic n.falsecount = (@atomic n.falsecount) + 1) == 1 '),
    # the same testset, threads: the count after the lowering walk
    dict(id='S13TAB4-3 idg_changed_loop: the lowering is a read and a write',
         file=TAB, targets=TARGETS,
         old='                fc = (@atomic n.falsecount -= UInt32(1)) ',
         new='                fc = (@atomic n.falsecount = (@atomic n.falsecount) - 1) '),
    # testset "a copy of a database that holds tables with IDG nodes has a graph of its own": idg_set_contains(d2.affected, ps2[i])
    dict(id='S13TAB4-4 a copied edge set: the index is copied, not made again',
         file=SET, targets=TARGETS,
         old='        copy(b.entry_dead), zeros(UInt32, length(b.index))\n    )\n    stay[b] = y                                         # first: a node of the block leads back to it\n    for i in 1:(b.count)\n        y.entries[i] = Base.deepcopy_internal(b.entries[i], stay)::P\n    end\n    if b.index_bits != 0\n',
         new='        copy(b.entry_dead), copy(b.index)\n    )\n    stay[b] = y                                         # first: a node of the block leads back to it\n    for i in 1:(b.count)\n        y.entries[i] = Base.deepcopy_internal(b.entries[i], stay)::P\n    end\n    if false\n'),
    # the same testset: the entries of the copy are the copied nodes
    dict(id='S13TAB4-5 a copied edge set: the entries are the nodes of the source',
         file=SET, targets=TARGETS,
         old='        y.entries[i] = Base.deepcopy_internal(b.entries[i], stay)::P\n',
         new='        y.entries[i] = b.entries[i]\n'),
    # testset "`idg_new` registers a trie without making its symbol"
    dict(id='S13TAB4-6 idg_new_registered: the trie gets a symbol',
         file=TAB, targets=TARGETS,
         old='    n = idg_node{T}(trie_serial!(_query_gd(ld), atrie)) ',
         new='    trie_symbol(_query_gd(ld), atrie)\n    n = idg_node{T}(atrie.serial) '),
    # test_surge_s22_class_a_swipl.jl, testset "print_answer (...)": an engine that is not thread 1
    dict(id='S13TAB4-7 print_answer: always thread 1',
         file=TAB, targets=[S22],
         old='        "[Thread ", PL_thread_self(ld), "] ", msg, ": variant ",\n',
         new='        "[Thread ", 1, "] ", msg, ": variant ",\n'),
    # the same file, testset "print_answer_table (...)": a shared trie
    dict(id='S13TAB4-8 print_answer_table: always thread 1',
         file=TAB, targets=[S22],
         old='(text = string(text, "Thread [", PL_thread_self(ld), "]: "))\n',
         new='(text = string(text, "Thread [", 1, "]: "))\n'),
    # testset "two threads that ask for the tabling properties of one predicate get the same": the second look
    dict(id='S13TAB4-9 get_predicate_table_props!: no second look under the lock',
         file=TAB, targets=TARGETS + [MIN],
         old='        p = def.tabling\n        if p === nothing\n            p = table_props() ',
         new='        if true\n            p = table_props() '),
    # the same testset: `!istaskdone(t)`
    dict(id='S13TAB4-10 get_predicate_table_props!: no lock',
         file=TAB, targets=TARGETS + [MIN],
         old='    (p = def.tabling) === nothing || return p\n\n    PL_LOCK(gd, L_PREDICATE)\n    try\n        p = def.tabling\n        if p === nothing\n            p = table_props()                   # clear_table_props(p)\n            MEMORY_RELEASE()                    # a reader takes no lock\n            def.tabling = p\n        end\n        return p\n    finally\n        PL_UNLOCK(gd, L_PREDICATE)\n    end\n',
         new='    (p = def.tabling) === nothing || return p\n\n    p = table_props()                   # clear_table_props(p)\n    def.tabling = p\n    return p\n'),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_lang/test_surge_s22_class_a_swipl.jl",
    "test/core_lang/test_tabling_min_swipl.jl",
]
