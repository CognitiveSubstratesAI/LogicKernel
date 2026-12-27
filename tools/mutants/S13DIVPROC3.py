# ORIGINAL: S13DIVPROC3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVPROC3.py - the repairs of the full read of pl-modul.c, pl-proc.c, pl-op.c and pl-prof.c. NOT RUN (edit-only).
# TARGETS: this step's file and the files that run the module predicates, the import and the predicate attributes.
TARGETS = [
    "test/core_lang/test_s13divproc3_swipl.jl",
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_export_import_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_supgap1.jl",
]
M = "src/pl-modul.jl"
Q = "src/pl-proc.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('D3-M1 a full table grows by two (KILL _sizeof_tableWP, g_size_procedure_table)', M,
      '        len <<= 2\n', '        len <<= 1\n'),
    m('D3-M2 a full table counts as too small (KILL _sizeof_tableWP, g_size_procedure_table)', M,
      '    while n > len\n        len <<= 2\n', '    while n >= len\n        len <<= 2\n'),
    m('D3-M3 the operator table is counted when it is empty (KILL g_size_empty_module)', M,
      '    if length(m.operators) != 0\n        size += _sizeof_tableWP(', '    if true\n        size += _sizeof_tableWP('),
    m('D3-M4 the export table is not counted (KILL g_size_export_table)', M,
      '    size += _sizeof_tableWP(length(m.public_), PUBLICHASHSIZE)\n', ''),
    m('D3-M5 the clause indexes are not counted (KILL g_size_index)', Q,
      '        size += sizeofClauseIndexes(def)\n', ''),
    m('D3-M6 the definition itself is not counted (KILL g_size_procedure)', Q,
      '    size = SIZEOF_DEFINITION                                # sizeof(*def)\n', '    size = 0\n'),
    m('D3-M7 the temporary reference of the cyclic check stays taken (KILL stripModuleName_cells gives ... back)', M,
      '            popTermRef(ld)\n            return (false, (k, w, p), nm)\n', '            return (false, (k, w, p), nm)\n'),
]
