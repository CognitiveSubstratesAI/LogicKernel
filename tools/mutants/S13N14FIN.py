# ORIGINAL: S13N14FIN's mutant list — the port of e7f9759b3 (a removed conditional answer is neither pruned nor propagated as
# false while its component is evaluated) and, in place of S13HOLD's "h13 d_*" kill claims that cbac036f6 ended, the deep-index
# updates of a retract.  Format: tools/mutate_drive.py's.  Verdicts: the battery has not run.
TAB = "src/pl-tabling.jl"
I = "src/pl-index.jl"
UF = "test/core_lang/test_s13upfix.jl"
HOLD = "test/core_lang/test_s13hold_wb.jl"
TARGETS_T = [UF, "test/core_lang/test_tabling_tb5rows_swipl.jl", "test/core_lang/test_tabling_idg_swipl.jl",
             "test/core_lang/test_s13trierows4_wb.jl", "test/core_lang/test_s13trieagb_wb.jl"]
TARGETS_I = [HOLD, UF, "test/db/test_sync1110_index.jl", "test/core_lang/test_index_delete_clause.jl"]
TARGETS = TARGETS_T + [HOLD, "test/db/test_sync1110_index.jl", "test/core_lang/test_index_delete_clause.jl"]
MUTANTS = [
    dict(id="S13N14FIN-W1 a removed conditional answer is pruned (KILL: s13upfix removed_answer_pruned)", file=TAB, targets=TARGETS_T,
         old="        trie_delete(gd, at, nid, false, ld)\n", new="        trie_delete(gd, at, nid, true, ld)\n"),
    dict(id="S13N14FIN-W2 the removal is never deferred (KILL: s13upfix removed_answer_premature_false; tb5rows S4C)",
         file=TAB, targets=TARGETS_T,
         old="            if agenda.defer_false && wl.component !== nothing\n", new="            if false\n"),
    dict(id="S13N14FIN-W3 an answer under evaluation does not defer (KILL: s13upfix removed_answer_premature_false)",
         file=TAB, targets=TARGETS_T,
         old="    agenda.defer_false = evaluating\n", new="    agenda.defer_false = false\n"),
    dict(id="S13N14FIN-I1 a retract in an emptied list's parent does not queue the deep list (KILL: s13hold h13 d_*)",
         file=I, targets=TARGETS_I,
         old="                elseif cl.clause_indexes !== nothing && agenda !== nothing\n                    push!(agenda, cl)",
         new="                elseif false\n                    push!(agenda, cl)"),
    dict(id="S13N14FIN-I2 a retract under a key does not queue the deep list of each cell (KILL: s13hold h13 d_*)",
         file=I, targets=TARGETS_I,
         old="            if cl.clause_indexes !== nothing        # SYNC: 11.1.3 cbac036f6: deep indexes\n",
         new="            if false\n"),
    dict(id="S13N14FIN-I3 a retract does not queue the deep list of its key (KILL: s13upfix retract_deep; s13hold h13 d_*)",
         file=I, targets=TARGETS_I,
         old="                if cl.clause_indexes !== nothing    # SYNC: 11.1.3 cbac036f6\n",
         new="                if false\n"),
]
