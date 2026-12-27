# ORIGINAL: S13TRIEROWS4's mutant list — `ld` handed on to the atom releases at more sites of pl-tabling.c, pl-transaction.c and
# pl-wam.c (`LD->atoms.unregistering`).
# tools/mutants/S13TRIEROWS4.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run.
TB = 'src/pl-tabling.jl'
TARGETS = ['test/core_lang/test_s13trierows4_wb.jl', 'test/core_lang/test_s13trierows_wb.jl',
           'test/core_lang/test_s13agm7_wb.jl', 'test/core_lang/test_tabling_transaction_wb_swipl.jl',
           'test/core_lang/test_tabling_idg_swipl.jl', 'test/core_lang/test_tabling_triech_swipl.jl']
MUTANTS = [
    dict(id='S13TRIEROWS4-1 a failed mono_index_build releases the index without ld', file=TB,
         old='mono_index_release(gd, src, ld)\n                    return false',
         new='mono_index_release(gd, src)\n                    return false'),
    dict(id='S13TRIEROWS4-2 free_mdep_chain deletes the index node without ld', file=TB,
         old='mdep.index_node, true, ld)', new='mdep.index_node, true)'),
    dict(id='S13TRIEROWS4-3 propagate_to_answer removes the answer without ld', file=TB,
         old='remove_conditional_answer(gd, agenda, atrie, nid, ld)\n',
         new='remove_conditional_answer(gd, agenda, atrie, nid)\n'),
    dict(id='S13TRIEROWS4-4 propagate_result does not pass ld', file=TB,
         old='result, at, e.answer, ld)', new='result, at, e.answer)'),
    dict(id='S13TRIEROWS4-5 the agenda loop does not pass ld', file=TB,
         old='\n        propagate_result(gd, agenda, p.worklist, p.answer, p.result, ld)\n    end\n    return nothing',
         new='\n        propagate_result(gd, agenda, p.worklist, p.answer, p.result)\n    end\n    return nothing'),
    dict(id='S13TRIEROWS4-6 simplify_answer runs the agenda without ld', file=TB,
         old='\n    _run_agenda(gd, agenda, ld)\n    exit_spf_agenda(agenda)',
         new='\n    _run_agenda(gd, agenda)\n    exit_spf_agenda(agenda)'),
    dict(id='S13TRIEROWS4-7 force_truth_value removes the answer without ld', file=TB,
         old='remove_conditional_answer(gd, agenda, atrie, answer, ld)',
         new='remove_conditional_answer(gd, agenda, atrie, answer)'),
    dict(id='S13TRIEROWS4-8 force_truth_value propagates without ld', file=TB,
         old='rc = propagate_result(gd, agenda, p.worklist, p.answer, p.result, ld)',
         new='rc = propagate_result(gd, agenda, p.worklist, p.answer, p.result)'),
    dict(id='S13TRIEROWS4-9 a committed transaction frees its table trail without ld', file=TB,
         old='tbl_trail_free(ld.atoms, tt, ld)\n    end\n\n    return true',
         new='tbl_trail_free(ld.atoms, tt)\n    end\n\n    return true'),
    dict(id='S13TRIEROWS4-10 a rolled back transaction frees its table trail without ld', file=TB,
         old='tbl_trail_free(ld.atoms, tt, ld)\n    end\n\n    return rc',
         new='tbl_trail_free(ld.atoms, tt)\n    end\n\n    return rc'),
    dict(id='S13TRIEROWS4-12 trie_gen_compiled discards the nodes without ld', file='src/pl-wam.jl',
         old='trie_maybe_discard_nodes(gd, stg_tr, ld)', new='trie_maybe_discard_nodes(gd, stg_tr)'),
]
