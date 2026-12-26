# Mutants of S13TAB6: pl-trie.c and pl-tabling.c read against src/pl-trie.jl and src/pl-tabling.jl (NOT RUN when written).
# KILL: test/core_lang/test_s13tab6_wb.jl; each row's comment names the testset that should fail.
WB = "test/core_lang/test_s13tab6_wb.jl"
TARGETS = [
    WB,
    "test/core_lang/test_s13trieag_wb.jl",
    "test/core_lang/test_s13trierows2_wb.jl",
    "test/core_lang/test_tabling_transaction_wb_swipl.jl",
]
TAB = "src/pl-tabling.jl"
TRI = "src/pl-trie.jl"

MUTANTS = [
    # testset "trie_discard_nodes asks for a clause and for no reference"
    dict(id="S13TAB6-1 trie_discard_nodes: a trie without a clause is discarded",
         file=TRI, targets=TARGETS,
         old="    @assert tr.clause != 0 && (@atomic tr.references) == 0\n",
         new="    @assert (@atomic tr.references) == 0\n"),
    dict(id="S13TAB6-2 trie_discard_nodes: a trie somebody walks is discarded",
         file=TRI, targets=TARGETS,
         old="    @assert tr.clause != 0 && (@atomic tr.references) == 0\n",
         new="    @assert tr.clause != 0\n"),
    # testset "trie_restore_nodes without a foreign frame"
    dict(id="S13TAB6-3 trie_restore_nodes: the foreign frame is not tested",
         file=TRI, targets=TARGETS,
         old="    if fid != 0 &&\n        (av = PL_new_term_refs(ld, 2)) != 0 &&\n",
         new="    if (av = PL_new_term_refs(ld, 2)) != 0 &&\n"),
    # testset "stat_trie holds the trie while it counts"
    dict(id="S13TAB6-4 stat_trie: the trie is not held",
         file=TRI, targets=TARGETS,
         old="    release_trie(gd, tr, ld)\n\n    return stats\n",
         new="    @atomic tr.references -= 1\n\n    return stats\n"),
    # testset "the size of a private table compares its counts"
    dict(id="S13TAB6-5 trie_property: any trie is compared",
         file=TRI, targets=TARGETS,
         old="        if tr.alloc_pool !== nothing && tr.alloc_pool === ld.tabling.node_pool\n",
         new="        if true\n"),
    dict(id="S13TAB6-6 trie_property: the values of a discarded trie are compared",
         file=TRI, targets=TARGETS,
         old="            if stats.values != tr.value_count && (tr.flags & TRIE_DISCARDED) == 0  #",
         new="            if stats.values != tr.value_count  #"),
    # testset "compile_trie without a foreign frame"
    dict(id="S13TAB6-7 compile_trie: the foreign frame is not tested",
         file=TRI, targets=TARGETS,
         old="        if fid != 0 && compile_trie_code(ld, tr, gen, st)\n",
         new="        if compile_trie_code(ld, tr, gen, st)\n"),
]
