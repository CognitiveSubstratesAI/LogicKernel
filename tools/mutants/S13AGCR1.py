# ORIGINAL: S13AGCR1's mutant list — the atom references of the clause compiler, functor, module, wrapper,
# record list and clause reference holders; rows in test_s13agcr1_swipl.
# tools/mutants/S13AGCR1.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run.
TARGETS = ['test/core_lang/test_s13agcr1_swipl.jl', 'test/core_lang/test_s13agcr2_swipl.jl',
           'test/core_lang/test_atom_api_swipl.jl', 'test/core_lang/test_fli7_wb.jl', 'test/core_lang/test_qlfb.jl',
           'test/core_lang/test_qlfb9_load.jl', 'test/core_lang/test_coverage_run.jl', 'test/core_lang/test_wrap_swipl.jl',
           'test/core_lang/test_leftrows22.jl', 'test/core_lang/test_declare_destroy_swipl.jl',
           'test/core_lang/test_setup1_swipl.jl', 'test/db/test_clause_ref_swipl.jl']
# SYNC: 10.1.21: the rows of the references taken at each emit went with them (one walk takes them, `register_clause_symbols`): SYNC10121M.py has its rows.
MUTANTS = [
    dict(id='S13AGCR1-F1 a new functor takes no reference of its name', file='src/pl-funct.jl',
         old='    atoms === nothing || PL_register_atom(atoms, atom, ld)           # PL_register_atom(atom)\n',
         new='    atoms === nothing || nothing   # nothing\n'),
    dict(id='S13AGCR1-M1 a new module takes no reference of its name', file='src/pl-modul.jl',
         old='        _registered_atom_word!(atoms, syms, name)   # PL_register_atom(name)\n',
         new='        _uncounted_atom_word!(atoms, syms, name)   # PL_register_atom(name)\n'),
    dict(id='S13AGCR1-W1 the blob reference of lookupBlob is kept', file='src/pl-wrap.jl',
         old="    PL_unregister_atom(gd.atoms, w, ld)                      # PL_unify_blob: PL_unregister_atom(a), lookupBlob's reference\n",
         new="    nothing                      # PL_unify_blob: nothing, lookupBlob's reference\n"),
    dict(id='S13AGCR1-W2 the wrapper closure is not registered', file='src/pl-wrap.jl',
         old='                PL_register_atom(gd.atoms, arefw, ld)            # PL_register_atom(aref)\n',
         new='                nothing            # nothing\n'),
    dict(id='S13AGCR1-W3 the wrapper name is not registered', file='src/pl-wrap.jl',
         old='                PL_register_atom(gd.atoms, wnamew, ld)           # PL_register_atom(wname)\n',
         new='                nothing           # nothing\n'),
    dict(id='S13AGCR1-R1 a record list key takes no reference', file='src/pl-rec.jl',
         old='    isAtomW(key) && PL_register_atom(gd.atoms, key, ld)         # if ( isAtom(key) ) PL_register_atom(key)\n',
         new='    isAtomW(key) && nothing             # if ( isAtom(key) ) nothing\n'),
    dict(id='S13AGCR1-D1 PL_unify_clref keeps the lookup reference', file='src/pl-dbref.jl',
         old="    PL_unregister_atom(ld, a)               # lookup_clref's lookupBlob took it\n",
         new="    nothing               # lookup_clref's lookupBlob took it\n"),
]
