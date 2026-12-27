#!/usr/bin/env python3
# tools/mutants/S13ATOMHOLD2.py - the atoms of a goal clause (pl-comp.c compileClause, the local-stack arm) and the
# references of a blob resolved by `blob(resolve)` (pl-atom.c scanLiveBlobs, pl-read.c read_blob_end). NOT RUN (edit-only).
W = "test/core_lang/test_s13atomhold2_wb.jl"
D = "test/core_text/test_blob_dead_swipl.jl"
G = "test/core_lang/test_goal_clause.jl"
TARGETS = [W, D, G]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13ATOMHOLD2-1 compileGoalClause: the atoms of the code are not on the local stack (KILL p/1 after the collections)',
      "src/pl-comp.jl",
      '    p = make_atoms_reachable(ld, codes0, Code(cl, 1), code_size)\n'
      '    @assert p !== nothing && p <= codes0 + code_size "compileGoalClause: the atoms of the code do not fit"\n',
      '', [W, G]),
    m('S13ATOMHOLD2-2 scanLiveBlobs: a candidate is not referenced (KILL before + 1)',
      "src/pl-write.jl",
      'bump_atom_references(atoms, at, refs)',
      'true', [W, D]),
    m('S13ATOMHOLD2-3 scanLiveBlobs: a candidate that does not match keeps its reference (KILL the other blob)',
      "src/pl-write.jl",
      'PL_unregister_atom(atoms, at.atom, ld)      # !eq',
      'nothing                                     # !eq', [W, D]),
    m('S13ATOMHOLD2-4 scanLiveBlobs: ambiguous, the second keeps its reference (KILL the ambiguous counts)',
      "src/pl-write.jl",
      '                        PL_unregister_atom(atoms, at.atom, ld)\n'
      '                        PL_unregister_atom(atoms, found, ld)\n',
      '                        PL_unregister_atom(atoms, found, ld)\n', [W, D]),
    m('S13ATOMHOLD2-5 scanLiveBlobs: ambiguous, the first keeps its reference (KILL the ambiguous counts)',
      "src/pl-write.jl",
      '                        PL_unregister_atom(atoms, found, ld)\n',
      '', [W, D]),
    m('S13ATOMHOLD2-6 read_blob_end: the reference of newDeadBlob is kept (KILL the counts and the collection)',
      "src/pl-read.jl",
      '    PL_unregister_atom(ld.atoms, w, ld)             # PL_unregister_atom(blob): the reference of newDeadBlob\n',
      '', [W, D]),
]
