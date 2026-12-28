# ORIGINAL: S13T3B's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13T3B.py - a reader of the atom hash table publishes the table and the bucket it walks. NOT RUN (edit-only).
# No mutant for the `@atomic` orders of the publications: no row can tell.
TARGETS = [
    "test/core_lang/test_s13t3b_wb.jl",
    "test/core_lang/test_s13t3a_wb.jl",
    "test/core_lang/test_thr_a17_swipl.jl",
    "test/core_lang/test_s13agm3_wb.jl",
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
    m('S13T3B-M1 no bucket is published (KILL the walked atom is destroyed)',
      '    @atomic ld.thread_info.access_atom_bucket = _bucket_word(t, v)\n',
      '    nothing\n'),
    m('S13T3B-M2 no table is published (KILL the table a reader walks is dropped)',
      '        @atomic ld.thread_info.access_atom_table = _access_word(t)      # PUBLISH_HAZARD\n',
      '        nothing\n'),
    m('S13T3B-M3 destroyAtom looks at the newest table only (KILL the bucket of a previous table)',
      '            bucket == _bucket_word(t, v) && return true\n            t = t.prev\n',
      '            bucket == _bucket_word(t, v) && return true\n            break\n'),
    m('S13T3B-M4 the new table does not hold the old one (KILL a rehash under a walk)',
      '    newtab = atom_table(buckets * 2, oldtab)            # newtab->prev = GD->atoms.table\n',
      '    newtab = atom_table(buckets * 2)\n'),
    m('S13T3B-M5 a table in use is dropped (KILL a reader in the oldest table)',
      '        if t2 !== nothing && (gd === nothing || !pl_atom_table_in_use(gd, t2))\n',
      '        if t2 !== nothing\n'),
    m('S13T3B-M6 readers without local data are ignored (KILL the counted reader)',
      '    j = unnamed || shared ? 0 : length(invalid)         # newest first, as upstream\'s list\n',
      '    j = shared ? 0 : length(invalid)\n'),
    m('S13T3B-M7 a hit does not release (KILL a lookup that finds leaves nothing published)',
      '                release_atom_table(atoms, ld)\n                release_atom_bucket(ld)\n                return a.atom, false\n',
      '                return a.atom, false\n'),
    m('S13T3B-M8 a raising acquire hook does not release (KILL the hook that raises)',
      '        if unique\n            release_atom_table(atoms, ld)\n            release_atom_bucket(ld)\n        end\n        rethrow()\n',
      '        rethrow()\n'),
]
