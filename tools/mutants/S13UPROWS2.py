# ORIGINAL: S13UPROWS2's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
SW = "test/core_lang/test_s13stackw_wb.jl"
TB = "test/core_lang/test_s13up_tabling.jl"
HD = "test/core_lang/test_s13r1110k_header_wb.jl"
SP = "test/core_lang/test_g1gc_safe_points.jl"
UC = "test/core_lang/test_s13up_core.jl"
TARGETS = [SW, TB, SP, UC, HD]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('UPR2-A1 the header of a frame keeps the words of an older call (KILL: words of an older call)', 'src/pl-gcdriver.jl',
      '        _clear_header!(slots, ld.frames[i].base, SIZEOF_LOCALFRAME, ltop)\n', '        nothing\n', [SW, TB]),
    m('UPR2-A2 the header of a choice point keeps them (KILL: the same)', 'src/pl-gcdriver.jl',
      '        _clear_header!(slots, ld.choices[i].base, SIZEOF_CHOICE, ltop)\n', '        nothing\n', [SW, TB]),
    m('UPR2-A3 the header of a foreign frame keeps them (KILL: the same)', 'src/pl-gcdriver.jl',
      '        _clear_header!(slots, ld.fliframes[i].base, SIZEOF_FLIFRAME, ltop)\n', '        nothing\n', [SW, TB]),
    m('UPR2-A4 the first word above lTop is not cleared (KILL: the same)', 'src/pl-gcdriver.jl',
      '    for i in (ltop + 1):min(ltop + AGC_LOCAL_MARGIN, ld.lMax, length(slots))\n',
      '    for i in (ltop + 2):min(ltop + AGC_LOCAL_MARGIN, ld.lMax, length(slots))\n', [SW, TB]),
    m('UPR2-A5 one word too many is cleared behind a header (KILL: the cell of the new frame)', 'src/pl-gcdriver.jl',
      '    for i in (base + 1):(base + size)\n', '    for i in (base + 1):(base + size + 1)\n', [HD, SW, TB]),
    m('UPR2-U1 undo/1 may not collect, so the stack grows in a failure driven loop (KILL: undo:local_reclaimed; the site undo1)',
      'src/pl-undo.jl', 'ensureGlobalSpace(ld, 4, ALLOW_GC, :undo1)', 'ensureGlobalSpace(ld, 4)', [SP, UC]),
]
