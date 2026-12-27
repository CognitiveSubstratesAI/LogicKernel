# ORIGINAL: S13T3A's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13T3A.py - the atom hash table is changed by compare-and-swap, its rehash is made under L_REHASH_ATOMS. NOT RUN (edit-only).
# M1 to M7, M9 and M10 need two threads in the default pool (`-t 2`): M1 to M4 lose a race, the others let a task go on that has to wait.
# M10 is found by a failed row and then hangs in the row of the small table (the hook rehashes, and waits for the atom it is asked about).
# No mutant for:
#   - `t === (@atomic atoms.table)` after the insert: a whole rehash has to pass between two instructions of the insert;
#   - the test of table and head before `reserveAtom`: the insert makes both again, it only saves a slot;
#   - the `atomic_fence`s: the operations beside them are sequentially consistent, no row can tell;
#   - `a.type !== ATOM_TYPE_INVALID` in rehashAtoms: without it the rehash waits for ever for the slot no thread will fill.
TARGETS = [
    "test/core_lang/test_s13t3a_wb.jl",
    "test/core_lang/test_atom_table.jl",
    "test/core_lang/test_atom2_swipl.jl",
    "test/core_lang/test_atom3_swipl.jl",
    "test/core_lang/test_s13t2a_wb.jl",
    "test/core_lang/test_s13t2b_wb.jl",
    "test/core_lang/test_s13g1a_wb.jl",
    "test/core_lang/test_atom_api_swipl.jl",
    "test/core_lang/test_atomgap1_swipl.jl",
    "test/thread/test_th1b_locks.jl",
]
A = "src/pl-atom.jl"


def m(i, old, new, file=A, **extra):
    d = dict(id=i, file=file, targets=TARGETS, old=old, new=new)
    d.update(extra)                             # expect= / site= (a mutant that must hang, tools/mutate_ci.py)
    return d


MUTANTS = [
    m('S13T3A-M1 lookupBlob stores the head without comparing (KILL one new text; the head another task unlinks)',
      '            (@atomicreplace t.table[v] head => a).success &&    # COMPARE_AND_SWAP_PTR(&table[v], head, a)\n',
      '            (@atomic t.table[v] = a) === a &&\n'),
    m('S13T3A-M2 invalidateAtom stores the head without comparing (KILL the head another task unlinks)',
      '            (@atomicreplace table.table[v] a => (@atomic a.next)).success || @goto redo\n',
      '            @atomic table.table[v] = @atomic a.next\n'),
    m('S13T3A-M3 invalidateAtom does not search again when an insert came first (KILL the head another task unlinks)',
      '(@atomic a.next)).success || @goto redo\n',
      '(@atomic a.next)).success\n'),
    m('S13T3A-M4 the count of atoms is read and stored (KILL overlapping texts)',
      '    natoms = @atomic atoms.statistics_atoms += 1 ',
      '    natoms = @atomic atoms.statistics_atoms = (@atomic atoms.statistics_atoms) + 1 '),
    m('S13T3A-M5 a lookup makes the atom another thread is making once more (KILL a lookup waits)',
      '                if !ATOM_IS_VALID(ref)\n                    release_atom_table(atoms, ld)\n                    GC.safepoint()\n                    @goto redo\n',
      '                if !ATOM_IS_VALID(ref)\n                    GC.safepoint()\n                    break\n'),
    m('S13T3A-M6 a lookup answers an atom that is not valid yet (KILL a lookup waits)',
      '                if !ATOM_IS_VALID(ref)\n                    release_atom_table(atoms, ld)\n                    GC.safepoint()\n                    @goto redo\n',
      '                if !ATOM_IS_VALID(ref)\n                    release_atom_table(atoms, ld)\n                    GC.safepoint()\n                    return a.atom, false\n'),
    m('S13T3A-M7 the rehash passes over every slot that is not valid (KILL rehashAtoms waits)',
      '            while ATOM_IS_RESERVED(ref) && !ATOM_IS_VALID(ref) &&\n                  a.type !== ATOM_TYPE_INVALID\n',
      '            while false\n'),
    m('S13T3A-M8 the rehash chains a slot that is not valid (KILL rehashAtoms passes over: the reserved slot is chained)',
      '            if ATOM_IS_VALID(ref) && ATOM_IS_RESERVED(ref) &&\n                a.type.flags & PL_BLOB_UNIQUE != 0\n',
      '            if ATOM_IS_RESERVED(ref) && (a.type === ATOM_TYPE_INVALID || a.type.flags & PL_BLOB_UNIQUE != 0)\n'),
    m('S13T3A-M9 an atom is inserted while a rehash runs (KILL no atom is inserted)',
      '            !(@atomic atoms.rehashing) &&               # see (**) in pl-atom.c\n', ''),
    m('S13T3A-M10 the rehash is made without L_REHASH_ATOMS (KILL waits for L_REHASH_ATOMS, then a hang)',
      '        countingMutexLock(atoms.rehash_lock)\n        try\n            return rehashAtoms(atoms, ld)\n'
      '        finally\n            countingMutexUnlock(atoms.rehash_lock)\n        end\n',
      '        return rehashAtoms(atoms, ld)\n', expect="hang", site="rehashAtoms"),
    m('S13T3A-M11 a rehash another thread has made is made again (KILL rehashAtoms passes over: the second call)',
      '    buckets * 2 >= (@atomic atoms.statistics_atoms) && return true\n', ''),
    # S13T3A-M12 (a hook that raises): its code is gone; S13GCRAISE's list mutates `_ask_agc_hook`.
    m('S13T3A-M13 the lock table keeps a mutex of its own for L_REHASH_ATOMS (KILL one object)',
      '    mutexes[L_REHASH_ATOMS + 1] = atoms.rehash_lock\n', '', 'src/pl-thread.jl'),
    m('S13T3A-M14 a new table has a head more than its size (KILL a new table is empty)',
      '    table = AtomicMemory{Union{Nothing, atom}}(undef, buckets)\n',
      '    table = AtomicMemory{Union{Nothing, atom}}(undef, buckets + 1)\n'),
    m('S13T3A-M15 a copied table has no chains (KILL a copy has its own)',
      '        @atomic y.table[i] = Base.deepcopy_internal(a, stay)::atom\n', ''),
    m('S13T3A-M16 a copied table keeps the atoms of the first (KILL a copy has its own)',
      '        @atomic y.table[i] = Base.deepcopy_internal(a, stay)::atom\n',
      '        @atomic y.table[i] = a\n'),
    m('S13T3A-M17 a rehash is asked for blobs that are not in the table (KILL not for another)',
      '    a = ld === nothing ? reserveAtom(atoms) : reserveAtom(atoms, ld)\n    a.length = length\n    a.type = type\n',
      '    (@atomic atoms.table).buckets * 2 < (@atomic atoms.statistics_atoms) && _rehash_atoms_locked(atoms)\n'
      '    a = ld === nothing ? reserveAtom(atoms) : reserveAtom(atoms, ld)\n    a.length = length\n    a.type = type\n'),
]
