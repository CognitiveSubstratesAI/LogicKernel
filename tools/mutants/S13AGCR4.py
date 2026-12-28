# ORIGINAL: S13AGCR4's mutant list — the atom references of tries and continuations (pl-trie.c, pl-cont.c).
# tools/mutants/S13AGCR4.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run. No rows for the releases of pl-tabling.c that no `'$atom_references'/2` question can reach (the
# variant tables' own symbols, the monotonic index, droppable tables, transaction tables, the losing shared table).
TR = 'src/pl-trie.jl'
CO = 'src/pl-cont.jl'
TARGETS = ['test/core_lang/test_s13agcr4_swipl.jl',
           'test/core_lang/test_trie_swipl.jl',
           'test/core_lang/test_trie_gen_swipl.jl',
           'test/core_lang/test_trie_preds_swipl.jl',
           'test/core_lang/test_trie_compiled_swipl.jl',
           'test/core_lang/test_idg2.jl',
           'test/core_lang/test_tabling_variant_swipl.jl',
           'test/core_lang/test_cont_run_swipl.jl',
           'test/core_lang/test_cont_boot_swipl.jl']

MUTANTS = [
    dict(id='S13AGCR4-K1 acquire_key takes no reference', file=TR,
         old='key::word, ld::L=nothing)::Nothing where {L}\n    isAtomW(key) && PL_register_atom(atoms, key, ld)',
         new='key::word, ld::L=nothing)::Nothing where {L}\n    nothing'),
    dict(id='S13AGCR4-K2 release_key drops no reference', file=TR,
         old='isAtomW(key) && PL_unregister_atom(atoms, key, ld)',
         new='nothing'),
    dict(id='S13AGCR4-K3 new_trie_node: the key is not counted', file=TR,
         old='ld === nothing || acquire_key(ld.atoms, key, ld)',
         new='nothing'),
    dict(id='S13AGCR4-K4 clear_node keeps the key', file=TR,
         old='(n.flags & TN_CHUNKED) == 0 && release_key(gd.atoms, n.key, ld)',
         new='nothing'),
    dict(id='S13AGCR4-V1 release_value keeps the atom value', file=TR,
         old='        release_key(gd.atoms, value, ld)\n',
         new='        nothing\n'),
    dict(id='S13AGCR4-V2 trie_insert: the value of a node that was there is not counted', file=TR,
         old='                old = n.value\n                acquire_key(gd.atoms, val, ld)\n',
         new='                old = n.value\n'),
    dict(id='S13AGCR4-V3 trie_insert: a new value is not counted', file=TR,
         old='    end\n    acquire_key(gd.atoms, val, ld)\n',
         new='    end\n'),
    dict(id='S13AGCR4-C1 create_trie_clause registers no atom', file=TR,
         old='a -> register_trie_clause_atom(a, gd.atoms), gd, cl',
         new='a -> true, gd, cl'),
    dict(id='S13AGCR4-C2 register_trie_clause_atom takes no reference', file=TR,
         old='PL_register_atom(ctx, a)\n',
         new='nothing\n'),
    dict(id='S13AGCR4-S1 trie_new: the reference of the lookup is kept', file=TR,
         old='PL_unregister_atom(gd.atoms, symbol, ld)                 # PL_unregister_atom(symbol): the reference of `trie_symbol`',
         new='nothing                 # PL_unregister_atom(symbol): the reference of `trie_symbol`'),
    dict(id='S13AGCR4-N1 put_environment keeps the reference of lookup_clref', file=CO,
         old='PL_unregister_atom(gd.atoms, blob_handle(cref), ld)      # PL_unregister_atom(cref)',
         new='nothing      # PL_unregister_atom(cref)'),
]
