# Mutants of S13TAB5: pl-tabling.c and pl-trie.c read against src/pl-tabling.jl and src/pl-trie.jl (NOT RUN when written).
# KILL: test/core_lang/test_s13tab5_wb.jl; each row's comment names the testset that should fail.
WB = "test/core_lang/test_s13tab5_wb.jl"
TARGETS = [
    WB,
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_abolish_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_min_swipl.jl",
]
TAB = "src/pl-tabling.jl"

MUTANTS = [
    # testset "a worklist whose trie points at another one": the text
    dict(id="S13TAB5-1 free_worklist: a trie that points at another worklist is not reported",
         file=TAB, targets=TARGETS,
         old='                    Serror(ld)::IOSTREAM, "Oops, worklist trie doesn\'t point back at me!\\n"\n',
         new='                    Serror(ld)::IOSTREAM, ""\n'),
    # the same testset: `tr.worklist === wl2`
    dict(id="S13TAB5-2 free_worklist: the trie forgets a worklist that is not this one",
         file=TAB, targets=TARGETS,
         old="            if w === wl\n                atrie.worklist = nothing\n            else\n",
         new="            if w === wl\n                atrie.worklist = nothing\n            else\n                atrie.worklist = nothing\n"),
    # testset "an IDG edge without its other half"
    dict(id="S13TAB5-3 idg_free_affected: a missing backlink is not reported",
         file=TAB, targets=TARGETS,
         old='            "OOPS: idg_free_affected() failed to delete backlink\\n"\n',
         new='            ""\n'),
    dict(id="S13TAB5-4 idg_free_dependent: a missing backlink is not reported",
         file=TAB, targets=TARGETS,
         old='            "OOPS: idg_free_dependent() failed to delete backlink\\n"\n',
         new='            ""\n'),
    # testset "a monotonic answer for a table that is not monotonic; ..."
    dict(id="S13TAB5-5 '$tbl_monotonic_add_answer'/2: a table that is not monotonic is not reported",
         file=TAB, targets=TARGETS,
         old='                Serror(ld)::IOSTREAM, "Monotonic propagation to non-monotonic table??\\n"\n',
         new='                Serror(ld)::IOSTREAM, ""\n'),
    dict(id="S13TAB5-6 untable_from_clause: an unexpected clause is not reported",
         file=TAB, targets=TARGETS,
         old='            "WARNING: untable_from_clause(): unexpected clause\\n"\n',
         new='            ""\n'),
    # testset "the propagation state is a count"
    dict(id="S13TAB5-7 '$tbl_propagate_start'/1: the state is a flag, not a count",
         file=TAB, targets=TARGETS,
         old="    ld.tabling.in_assert_propagation += Int32(1)\n",
         new="    ld.tabling.in_assert_propagation = Int32(1)\n"),
    # testset "the variant of a shared table in the dependency graph"
    dict(id="S13TAB5-8 sdg_unify_table: the variant of a shared table is read in the thread's own variant table",
         file=TAB, targets=TARGETS + ["test/core_lang/test_tabling_sdg_swipl.jl", "test/core_lang/test_tabling_tbl_sdg_upstream_swipl.jl"],
         old="        vtrie = variant_table(ld, (atrie.flags & TRIE_ISSHARED) != 0)\n        unify_trie_term(ld, vtrie, atrie.variant, av + 1)[1]",
         new="        vtrie = variant_table(ld, false)\n        unify_trie_term(ld, vtrie, atrie.variant, av + 1)[1]"),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_lang/test_tabling_sdg_swipl.jl",
    "test/core_lang/test_tabling_tbl_sdg_upstream_swipl.jl",
]
