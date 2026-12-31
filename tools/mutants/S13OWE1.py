# ORIGINAL: S13OWE1's mutant list — the releases of memory and the trie size owed from S13KNOWN1.
# tools/mutants/S13OWE1.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's.
# Verdicts: the battery has not run.
TARGETS = ['test/core_lang/test_s13agcr2_swipl.jl', 'test/core_lang/test_s13b1d_wb.jl',
           'test/core_lang/test_trie_property_idg_swipl.jl']
MUTANTS = [
    dict(id='S13OWE1-M0 destroyXR keeps the atoms of the identifier map', file='src/pl-qlf.jl',
         old="            freeMapping(ld.atoms, name, value)              # t->free_symbol on every entry\n",
         new="            nothing                                         # (no release)\n"),
    dict(id='S13OWE1-M1 the socket blob type without its release', file='packages/clib/socket.jl',
         old='release_socket_symbol, compare_socket_symbols,', new='nothing, compare_socket_symbols,'),
    dict(id='S13OWE1-M2 the table of upstream starts with eight slots', file='src/pl-trie.jl',
         old='_htable_len(4, names) * SIZEOF_SYMBOL', new='_htable_len(8, names) * SIZEOF_SYMBOL'),
    dict(id='S13OWE1-M3 a resize only doubles', file='src/pl-trie.jl',
         old='len = i - 1 >= len >> 1 ? len << 2 : len << 1', new='len = len << 1'),
    dict(id='S13OWE1-M4 the probe limit ignores the length', file='src/pl-trie.jl',
         old='reprobe_count >= 10 + (len >> 2) && break', new='reprobe_count >= 3 && break'),
]
