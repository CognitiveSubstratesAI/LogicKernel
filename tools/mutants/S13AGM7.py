# ORIGINAL: S13AGM7's mutant list — the references of holders outside the terms: the coverage records, the
# compiled tries, the transaction trail.
# tools/mutants/S13AGM7.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run.
CV = 'src/pl-coverage.jl'
TR = 'src/pl-trie.jl'
TB = 'src/pl-tabling.jl'
TARGETS = ['test/core_lang/test_s13agm7_wb.jl', 'test/core_lang/test_s13agcr2_swipl.jl',
           'test/core_lang/test_coverage_run.jl', 'test/core_lang/test_coverage_swipl.jl',
           'test/core_lang/test_unas1.jl', 'test/core_lang/test_trie_swipl.jl', 'test/core_lang/test_trie_compiled_swipl.jl',
           'test/core_lang/test_tabling_transaction_wb_swipl.jl']
MUTANTS = [
    dict(id='S13AGM7-C1 a site record keeps its clause blob', file=CV,
         old='    PL_unregister_atom(atoms, blob_handle(obj.cref))    # PL_unregister_atom(cov->cref)\n', new=''),
    dict(id='S13AGM7-C2 the records are not released with the table', file=CV,
         old='            free_cov_symbol(atoms, obj)\n', new='            nothing\n'),
    dict(id='S13AGM7-C3 an enumeration is no user of the data', file=CV,
         old='        share_coverage_data(cov)                        # the records stay until free_state\n', new=''),
    dict(id='S13AGM7-C4 an ended enumeration stays a user of the data', file=CV,
         old='        unshare_coverage_data(atoms, cov)\n', new='        nothing\n'),
    dict(id='S13AGM7-T1 a discarded clause keeps the trie\'s reference', file=TR,
         old='            PL_unregister_atom(gd.atoms, dbref, ld)\n', new='            nothing\n'),
    dict(id='S13AGM7-B1 the trail takes no reference on its table', file=TB,
         old='        PL_register_atom(ld.atoms, symbol)       # PL_register_atom(symbol)\n', new=''),
    dict(id='S13AGM7-B2 the trail does not give its table back', file=TB,
         old="    PL_unregister_atom(atoms, k, ld)             # PL_unregister_atom(symbol): `tt_add_table`'s\n", new=''),
]
