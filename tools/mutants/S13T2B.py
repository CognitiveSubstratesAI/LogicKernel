# ORIGINAL: S13T2B's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13T2B.py - the atomic counters beside the atom table. NOT RUN (edit-only).
# All but M4 turn an atomic operation into a read and a store, or relax it: they need two threads in the default pool (`-t 2`).
# M10 needs a processor that lets a load pass an earlier store to another word (x86-64 and AArch64 do); no other test can see it.
# The increment of `statistics_atoms` in lookupBlob is in S13T3A.py. No mutant for the subtraction in pl_garbage_collect_atoms: it runs
# while the other threads are held, so no test can force the race.
TARGETS = [
    "test/core_lang/test_s13t2b_wb.jl",
    "test/core_lang/test_s13t2a_wb.jl",
    "test/core_lang/test_atom2_swipl.jl",
    "test/core_lang/test_atom_api_swipl.jl",
    "test/core_lang/test_atomgap1_swipl.jl",
    "test/core_lang/test_s13agc1_swipl.jl",
    "test/core_lang/test_s13t1_wb.jl",
]
A = "src/pl-atom.jl"


def m(i, old, new, file=A):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('S13T2B-M1 unregister_atom reads and stores the table count (KILL the unregistered counts)',
      '                @atomic atoms.unregistered += 1 ',
      '                @atomic atoms.unregistered = (@atomic atoms.unregistered) + 1 '),
    m('S13T2B-M2 register_atom reads and stores the table count (KILL the unregistered counts: toggle)',
      '            elseif ATOM_REF_COUNT(nref) == 1\n                @atomic atoms.unregistered -= 1 ',
      '            elseif ATOM_REF_COUNT(nref) == 1\n                @atomic atoms.unregistered = (@atomic atoms.unregistered) - 1 '),
    m('S13T2B-M3 bump_atom_references reads and stores the table count (KILL the unregistered counts: bump)',
      '            elseif ATOM_REF_COUNT(ref) == 0\n                @atomic atoms.unregistered -= 1 ',
      '            elseif ATOM_REF_COUNT(ref) == 0\n                @atomic atoms.unregistered = (@atomic atoms.unregistered) - 1 '),
    m('S13T2B-M4 del_type_units takes the units off `space` (KILL the unregistered counts: units)',
      '    reg.gc_margin != 0 && sub_size(reg, Val(:unregistered), a.length) ',
      '    reg.gc_margin != 0 && sub_size(reg, Val(:space), a.length) '),
    m('S13T2B-M5 sub_size stores without comparing (KILL live and space: out)',
      '        if replacefield!(\n            reg, F, old, new, :sequentially_consistent, :sequentially_consistent\n        ).success ',
      '        if setfield!(reg, F, new, :sequentially_consistent) >= 0 '),
    m('S13T2B-M6 add_type_units reads and stores (KILL the unregistered counts: units)',
      '(@atomic reg.unregistered += a.length)',
      '(@atomic reg.unregistered = (@atomic reg.unregistered) + a.length)'),
    m('S13T2B-M7 add_type_live reads and stores `live` (KILL live and space: in)',
      '    @atomic reg.live += 1 ',
      '    @atomic reg.live = (@atomic reg.live) + 1 '),
    m('S13T2B-M8 add_type_live reads and stores `space` (KILL live and space: in)',
      '    @atomic reg.space += a.length ',
      '    @atomic reg.space = (@atomic reg.space) + a.length '),
    m('S13T2B-M9 del_type_live reads and stores `live` (KILL live and space: out)',
      '    @atomic reg.live -= 1 ',
      '    @atomic reg.live = (@atomic reg.live) - 1 '),
    m('S13T2B-M10 pushVolatileAtom announces the atom with a relaxed store (KILL the atom announced)',
      '    @atomic ld.atoms_unregistering = a\n',
      '    @atomic :monotonic ld.atoms_unregistering = a\n', 'src/pl-inline.jl'),
    m('S13T2B-M11 pushVolatileAtom reads `gc_active` before it announces the atom (KILL the atom announced)',
      '    @atomic ld.atoms_unregistering = a\n    (@atomic ld.atoms.gc_active) && markAtom(ld.atoms, a)\n',
      '    active = @atomic ld.atoms.gc_active\n    @atomic ld.atoms_unregistering = a\n    active && markAtom(ld.atoms, a)\n',
      'src/pl-inline.jl'),
    m('S13T2B-M12 the claim of the collection reads, then stores (KILL one is let in)',
      '    (@atomicreplace gd.atoms.gc_active false => true).success\n',
      '    !(@atomic gd.atoms.gc_active) && (@atomic gd.atoms.gc_active = true)\n',
      'src/pl-fli.jl'),
]
