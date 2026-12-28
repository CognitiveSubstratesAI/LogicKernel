# ORIGINAL: S13AGM8's mutant list — the references of holders outside the terms: the XR tables and the identifier map of a state file.
# tools/mutants/S13AGM8.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run.
QL = 'src/pl-qlf.jl'
GL = 'src/pl-global.jl'
TM = 'src/pl-term.jl'
TB = 'src/pl-tabling.jl'
TH = 'src/pl-thread.jl'
RC = 'src/pl-rec.jl'
MO = 'src/pl-modul.jl'
FI = 'src/os/pl-file.jl'
PF = 'src/os/pl-prologflag.jl'
FL = 'src/pl-flag.jl'
TARGETS = ['test/core_lang/test_s13agm8_wb.jl', 'test/core_lang/test_qlf2_classa.jl', 'test/core_lang/test_qlfb.jl',
           'test/core_lang/test_qlfb9_load.jl', 'test/core_lang/test_tty_swipl.jl',
           'test/core_lang/test_tabling_idg_swipl.jl', 'test/core_lang/test_s13agm1_swipl.jl', 'test/core_lang/test_s13agm2.jl',
           'test/core_lang/test_s13agrec_swipl.jl', 'test/core_lang/test_prolog_flag_swipl.jl',
           'test/core_lang/test_set_flag_swipl.jl', 'test/core_lang/test_top1_prompt_swipl.jl',
           'test/core_lang/test_s13mut14.jl']
M14 = ['test/core_lang/test_s13mut14.jl']            # a row of its own (S13MUT14)
MUTANTS = [
    dict(id='S13AGM8-X1 the first block keeps its atoms', file=QL,
         old='    for w in t.preallocated\n        isAtomW(w) && PL_unregister_atom(ld.atoms, w, ld)\n    end\n', new=''),
    dict(id='S13AGM8-X2 the last entry of the table keeps its atom', file=QL,
         old='    id = 7\n    for idx in 3:(XR_BLOCKS - 1)\n', new='    id = 8\n    for idx in 3:(XR_BLOCKS - 1)\n'),
    dict(id='S13AGM8-X3 only one block above the first is released', file=QL,
         old='    for idx in 3:(XR_BLOCKS - 1)\n', new='    for idx in 3:3\n'),
    dict(id='S13AGM8-X4 the entries of the identifier map are not released', file=QL,
         old='            freeMapping(ld.atoms, name, value)              # t->free_symbol on every entry\n', new=''),
    dict(id='S13AGM8-X5 a mapping keeps the atom it maps from', file=GL,
         old='    isAtomW(name) && PL_unregister_atom(atoms, name)        # if ( isAtom(id_from) )\n', new=''),
    dict(id='S13AGM8-X6 a mapping keeps the atom it maps to', file=GL,
         old='    isAtomW(value) && PL_unregister_atom(atoms, value)      # if ( isAtom(id_to) )\n', new=''),
    dict(id='S13AGM8-T1 a string capability takes no reference on its value', file=TM,
         old='        PL_register_atom(ld, a)                                     # locked: ok\n', new=''),
    dict(id='S13AGM8-D1 the edge state takes a reference on its trie', file=TB,
         old='            state.deptrie = gd.tries[n.atrie]           # no symbol: not a root\n',
         new='            state.deptrie = gd.tries[n.atrie]           # no symbol: not a root\n            PL_register_atom(gd.atoms, trie_symbol(gd, gd.tries[n.atrie]))\n'),
    dict(id='S13AGM8-D2 the record of a message locks its atoms', file=TH,
         old='    rec = compileTermToHeap(ld, msg, R_NOLOCK)\n    if ld.atoms_local', new='    rec = compileTermToHeap(ld, msg, UInt32(0))\n    if ld.atoms_local'),
    dict(id='S13AGM9-C1 a record list takes no reference on its key', file=RC,
         old='    isAtomW(key) && PL_register_atom(gd.atoms, key, ld)         # if ( isAtom(key) ) PL_register_atom(key)\n', new=''),
    dict(id='S13AGM9-C2 prompt/2 takes no reference on the new prompt', file=FI, targets=M14,
         old='    ld.prompt_current = a\n    PL_register_atom(ld, a)\n', new='    ld.prompt_current = a\n'),
    dict(id='S13AGM9-C3 prompt1 takes no reference on the new prompt', file=FI,
         old='        ld.prompt_first = prompt\n        PL_register_atom(ld, prompt)\n', new='        ld.prompt_first = prompt\n'),
    dict(id='S13AGM9-C4 a oneof takes no reference on its values', file=PF,
         old='        PL_register_atom(ld, a)                             # the partner is free_oneof\n', new='        nothing\n'),
    dict(id='S13AGM9-C5 a new flag takes no reference on its key', file=FL,
         old='        isAtomW(key) && PL_register_atom(gd.atoms, key, ld)  # if ( isAtom(key) ) PL_register_atom(word2atom(key))\n', new=''),
    dict(id='S13AGM9-C6 set_flag/2 takes no reference on its atom value', file=FL,
         old='            PL_register_atom(ld, a)                     # (upstream: after `f->value.a = a`)\n', new=''),
    dict(id='S13AGM9-C7 a new module takes no reference on its name', file=MO,
         old='        _registered_atom_word!(atoms, syms, name)   # PL_register_atom(name)\n', new='        nothing\n'),
]
