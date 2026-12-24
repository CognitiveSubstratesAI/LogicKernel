# ORIGINAL: S13GCD's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13GCD.py - the publications an atom collection beside running threads needs. NOT RUN (edit-only).
TARGETS = [
    "test/core_lang/test_s13gcd_wb.jl",
    "test/core_lang/test_s13t3a_wb.jl",
    "test/core_lang/test_s13t3b_wb.jl",
    "test/core_lang/test_s13agm3_wb.jl",
    "test/core_lang/test_atom_table.jl",
    "test/core_lang/test_blob.jl",
]


def m(i, old, new, file):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("S13GCD-M1 the walk starts at the head read before the publication (KILL published == 1)",
      "        a = @atomic t.table[v]                          # not `head`", "        a = head                          # not `head`",
      "src/pl-atom.jl"),
    m("S13GCD-M2 a blob is not published on a miss of the word cache (KILL atoms_unregistering == w; the mark)",
      "    has_blob_handle(v) && pushVolatileAtom(ld, _held_atom_word(v))\n", "", "src/pl-inline.jl"),
    m("S13GCD-M3 a blob gives back a reference it never took (KILL the references word)",
      "    has_blob_handle(v) || PL_unregister_atom(atoms, w, ld)  # the lookup's reference\n",
      "    PL_unregister_atom(atoms, w, ld)\n", "src/pl-inline.jl"),
]
