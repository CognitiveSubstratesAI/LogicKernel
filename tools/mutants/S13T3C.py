# ORIGINAL: S13T3C's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13T3C.py - `highest` moves and a block is put in by compare-and-swap. NOT RUN (edit-only).
# M1 to M6 need two threads in the default pool (`-t 2`); M7 and M8 are found with one.
# No mutant for `|| continue` in `reserveAtom`: when the swap fails `highest` is past `index` already, and the claim decides the owner.
TARGETS = [
    "test/core_lang/test_s13t3c_wb.jl",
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
    "test/core_lang/test_constant_words.jl",
    "test/core_lang/test_tail1.jl",
    "test/core_lang/test_s13agm3_wb.jl",
    "test/db/test_gd_template.jl",
]
A = "src/pl-atom.jl"


def m(i, old, new, file=A, **extra):
    d = dict(id=i, file=file, targets=TARGETS, old=old, new=new)
    d.update(extra)
    return d


MUTANTS = [
    m('S13T3C-M1 reserveAtom stores highest without comparing (KILL extend the array: reserveAtom)',
      '        (@atomicreplace atoms.highest index => index + 1).success || continue',
      '        @atomic atoms.highest = index + 1'),
    m('S13T3C-M2 reserveAtomSlots stores highest without comparing (KILL extend the array: reserveAtomSlots)',
      '        (@atomicreplace atoms.highest index => upto).success || continue',
      '        @atomic atoms.highest = upto'),
    m('S13T3C-M3 reserveAtomSlots goes on when its swap failed (KILL extend the array: reserveAtomSlots)',
      '        (@atomicreplace atoms.highest index => upto).success || continue',
      '        (@atomicreplace atoms.highest index => upto).success'),
    m('S13T3C-M4 allocateAtomBlock stores the block without comparing (KILL one block missing)',
      '        @atomicreplace atoms.array.blocks[idx + 1] nothing => newblock\n',
      '        @atomic atoms.array.blocks[idx + 1] = newblock\n'),
    m('S13T3C-M5 setAtomSymbol! stores the block without comparing (KILL both are there)',
      '        r = @atomicreplace s.blocks[idx + 1] nothing => newblock\n'
      '        b = r.success ? newblock : r.old::Vector{Union{Nothing, T}}     # done by someone else\n',
      '        @atomic s.blocks[idx + 1] = newblock\n'
      '        b = newblock\n'),
    m('S13T3C-M6 setAtomSymbol!: the task that lost writes into its own block (KILL both are there)',
      '        r = @atomicreplace s.blocks[idx + 1] nothing => newblock\n'
      '        b = r.success ? newblock : r.old::Vector{Union{Nothing, T}}     # done by someone else\n',
      '        @atomicreplace s.blocks[idx + 1] nothing => newblock\n'
      '        b = newblock\n'),
    m('S13T3C-M7 reserveAtom leaves the hint one past the end of its scan (KILL reserveAtom extends the array by one)',
      '    atoms.no_hole_before = index\n\n    while true',
      '    atoms.no_hole_before = index + 1\n\n    while true'),
    m('S13T3C-M8 reserveAtom takes a new slot it did not claim (KILL a new slot that a hole scan took first is passed over)',
      '        if claimAtomSlot(atoms, index)                  # a hole scan may take it\n',
      '        if claimAtomSlot(atoms, index) || true          # a hole scan may take it\n'),
]
