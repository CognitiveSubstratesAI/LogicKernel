# ORIGINAL: S13AGM6's mutant list — holders of atom words that exist only in the port: sdg_init's statics, the parser's term stack.
# tools/mutants/S13AGM6.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run.
GD = 'src/pl-gcdriver.jl'
RD = 'src/pl-read.jl'
TB = 'src/pl-tabling.jl'
WM = 'src/pl-wam.jl'
CT = 'src/pl-copyterm.jl'
TR = 'src/pl-trie.jl'
TARGETS = ['test/core_lang/test_s13agm6.jl', 'test/core_lang/test_tail4.jl', 'test/core_lang/test_s13mut14.jl']
M14 = ['test/core_lang/test_s13mut14.jl']            # a row of its own (S13MUT14)
MUTANTS = [
    dict(id='S13AGM6-S1 sdg_init: the static keeps no reference', file=TB,
         old='            _registered_atom_word!(ld.atoms, ld.atom_symbols, mk_sym(T, s))     # PL_new_atom(s)',
         new='            _atom_word!(ld, mk_sym(T, s))'),
    dict(id='S13AGM6-V1 H_ATOM: the atom is not volatile', file=WM, targets=M14,
         old='    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))\n    @goto h_const\n',
         new='    @goto h_const\n'),
    dict(id='S13AGM6-V2 B_ATOM: the atom is not volatile', file=WM,
         old='    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))\n    if hc_w != 0 && ARGP.form',
         new='    if hc_w != 0 && ARGP.form'),
    dict(id='S13AGM6-V3 L_ATOM: the atom is not volatile', file=WM,
         old='    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))\n    if hc_w != 0\n',
         new='    if hc_w != 0\n'),
    dict(id='S13AGM6-V4 T_ATOM: the atom is not volatile', file=WM,
         old='    pushVolatileAtom(ld, tk_c)\n',
         new=''),
    dict(id='S13AGM6-V5 copy_term: the atom is not volatile', file=CT,
         old='                isAtomW(c) && pushVolatileAtom(ld, c) ',
         new='                nothing '),
    dict(id='S13AGM6-V6 do_copy_term: the atom is not volatile', file=CT,
         old='        isAtomW(nw) && pushVolatileAtom(ld, nw) ',
         new='        nothing '),
    dict(id='S13AGM6-V7 put_fastheap: the atom is not volatile', file=CT,
         old='    if (fht.flags & FH_ATOMS) != 0 && @atomic ld.atoms.gc_active\n',
         new='    if false\n'),
    dict(id='S13AGM6-V8 unify_key: the atom is not volatile', file=TR,
         old='        isAtomW(key) && pushVolatileAtom(ld, key) ',
         new='        nothing '),
    dict(id='S13AGM6-V9 complete_answer_clause: the atom is not volatile', file=TB,
         old='            pushVolatileAtom(ld, clref)                     # see (*) at get_answer_table()\n',
         new=''),
    dict(id='S13AGM6-V10 claim_answer_table: the atom is not volatile', file=TB,
         old='                pushVolatileAtom(ld, clref)                 # see (*) above\n',
         new=''),
]
