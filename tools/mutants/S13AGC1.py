# ORIGINAL: S13AGC1's mutant list — the atom references: lookupBlob's bump, PL_(un)register_atom, the debug pair, unregister_atom's
# `LD->atoms.unregistering` and its mark while a collection runs, `$atom_references/2`.
# tools/mutants/S13AGC1.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as ATOMGAP1.py).
# Verdicts: the battery has not run. No row for `break` in lookupBlob: bump_atom_references answers false only when the reference word
# changed after it was read, which one thread never sees.
AT = 'src/pl-atom.jl'
FL = 'src/pl-fli.jl'
TARGETS = ['test/core_lang/test_s13agc1_swipl.jl', 'test/core_lang/test_atom_table.jl', 'test/core_lang/test_atom_api_swipl.jl',
           'test/core_lang/test_atom3_swipl.jl', 'test/core_lang/test_proc6_swipl.jl', 'test/core_lang/test_locgap1.jl',
           'test/db/test_rec_helpers.jl']
REG = '''        p = fetchAtomArray(ld.atoms, index)

        register_atom(ld.atoms, p, true, ld)
'''
MUTANTS = [
    dict(id='S13AGC1-L1 lookupBlob: a found atom takes no reference', file=AT,
         old='if indexAtom(a.atom) >= atoms.builtin && !(',
         new='if false && !('),
    dict(id='S13AGC1-L2 lookupBlob: the first atom after the built-in ones is not counted', file=AT,
         old='if indexAtom(a.atom) >= atoms.builtin && !(',
         new='if indexAtom(a.atom) > atoms.builtin && !('),
    dict(id='S13AGC1-L3 lookupBlob: built-in atoms are counted', file=AT,
         old='if indexAtom(a.atom) >= atoms.builtin && !(',
         new='if !('),
    dict(id='S13AGC1-U1 unregister_atom: LD->atoms.unregistering not set', file=AT,
         old='                    @atomic ld.atoms_unregistering = p.atom     #',
         new='                    nothing                             #'),
    dict(id='S13AGC1-V1 pushVolatileAtom: LD->atoms.unregistering not set', file='src/pl-inline.jl',
         old='    @atomic ld.atoms_unregistering = a\n', new=''),
    dict(id='S13AGC1-V2 pushVolatileAtom: no mark while a collection runs', file='src/pl-inline.jl',
         old='    (@atomic ld.atoms.gc_active) && markAtom(ld.atoms, a)\n', new=''),
    dict(id='S13AGC1-U2 unregister_atom: no mark while a collection runs', file=AT,
         old='            newref |= ATOM_MARKED_REFERENCE\n',
         new='            nothing\n'),
    dict(id='S13AGC1-U3 unregister_atom: gc_active not read', file=AT,
         old='    if @atomic atoms.gc_active\n        while true\n            oldref = @atomic p.references\n            if ATOM_REFS_FIXED(oldref)                  # SYNC: 11.1.3 a55632700\n                fixed_references(p, oldref, ld)\n                return false\n            end\n            newref = oldref - UInt32(1)\n            if ATOM_REF_COUNT(newref) == 0',
         new='    if false\n        while true\n            oldref = @atomic p.references\n            if ATOM_REFS_FIXED(oldref)                  # SYNC: 11.1.3 a55632700\n                fixed_references(p, oldref, ld)\n                return false\n            end\n            newref = oldref - UInt32(1)\n            if ATOM_REF_COUNT(newref) == 0'),
    dict(id='S13AGC1-U4 unregister_atom: marked with a reference left', file=AT,
         old='    if @atomic atoms.gc_active\n        while true\n            oldref = @atomic p.references\n            if ATOM_REFS_FIXED(oldref)                  # SYNC: 11.1.3 a55632700\n                fixed_references(p, oldref, ld)\n                return false\n            end\n            newref = oldref - UInt32(1)\n            if ATOM_REF_COUNT(newref) == 0',
         new='    if @atomic atoms.gc_active\n        while true\n            oldref = @atomic p.references\n            if ATOM_REFS_FIXED(oldref)                  # SYNC: 11.1.3 a55632700\n                fixed_references(p, oldref, ld)\n                return false\n            end\n            newref = oldref - UInt32(1)\n            if true'),
    dict(id='S13AGC1-P1 PL_register_atom: nothing counted', file=FL,
         old=REG, new='        nothing\n'),
    dict(id='S13AGC1-P2 PL_unregister_atom: nothing dropped', file=FL,
         old='        unregister_atom(ld.atoms, p, ld)\n', new='        nothing\n'),
    dict(id='S13AGC1-P3 PL_unregister_atom: without the local data', file=FL,
         old='        unregister_atom(ld.atoms, p, ld)\n', new='        unregister_atom(ld.atoms, p)\n'),
    dict(id='S13AGC1-D1 _PL_debug_register_atom: nothing counted', file=FL,
         old='        register_atom(ld.atoms, fetchAtomArray(ld.atoms, i), true, ld)\n', new='        nothing\n'),
    dict(id='S13AGC1-D2 _PL_debug_unregister_atom: nothing dropped', file=FL,
         old='        unregister_atom(ld.atoms, fetchAtomArray(ld.atoms, i), ld)\n', new='        nothing\n'),
    dict(id='S13AGC1-A1 $atom_references/2: a lookup by text, which counts itself', file=FL,
         old='        _, atom, _ = _deref_loc(ld, -(A1 + 1))\n        av = ',
         new='        atom = _atom_word!(ld, a)\n        av = '),
]
