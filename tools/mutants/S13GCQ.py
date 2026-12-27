# ORIGINAL: S13GCQ's mutant list — the engine argument of `_uncounted_atom_word!` (src/pl-inline.jl) and its callers in src/pl-comp.jl.
# The queue of the main thread has its row in S13GCLIFT.py (M3), the word cache its rows in S13AGM3.py.
# Format: tools/mutate_drive.py's. Verdicts: the battery has not run.
TARGETS = ['test/core_lang/test_s13gcq_wb.jl', 'test/core_lang/test_s13clit_wb.jl', 'test/compile/test_foratoms.jl',
           'test/core_lang/test_compv1_swipl.jl']
CO = 'src/pl-comp.jl'
MUTANTS = [
    dict(id='S13GCQ-M1 _uncounted_atom_word! names no engine', file='src/pl-inline.jl',
         old='    has_blob_handle(v) || PL_unregister_atom(atoms, w, ld)\n    return w\n', new='    has_blob_handle(v) || PL_unregister_atom(atoms, w)\n    return w\n'),
    dict(id='S13GCQ-M2 an atom argument of a goal clause names no engine', file=CO,
         old='_uncounted_atom_word!(ci.gd.atoms, ci.gd.atom_symbols, arg, ci.ld)',
         new='_uncounted_atom_word!(ci.gd.atoms, ci.gd.atom_symbols, arg)'),
    dict(id='S13GCQ-M3 the name of a compound argument names no engine', file=CO,
         old='ci.gd.atoms, ci.gd.atom_symbols, child(arg, 1), ci.ld\n', new='ci.gd.atoms, ci.gd.atom_symbols, child(arg, 1)\n'),
    dict(id='S13GCQ-M4 the functor operand of the assembler names no engine', file=CO,
         old='_uncounted_atom_word!(gd.atoms, gd.atom_symbols, fname, ld)', new='_uncounted_atom_word!(gd.atoms, gd.atom_symbols, fname)'),
    dict(id='S13GCQ-M5 a literal read by forAtomsInCodes names no engine', file=CO,
         old='_uncounted_atom_word!(gd.atoms, gd.atom_symbols, lit, ld))', new='_uncounted_atom_word!(gd.atoms, gd.atom_symbols, lit))'),
    dict(id='S13GCQ-M6 a flag name is looked up without keeping the reference (KILL r04)', file='src/os/pl-prologflag.jl',
         old='w = _registered_atom_word!(gd.atoms, gd.atom_symbols, an)', new='w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, an)'),
]
