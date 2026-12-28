# ORIGINAL: S13PSP's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PSP.py — a module's program space (pl-comp.c compileClause, pl-proc.c, pl-thread.c, pl-wam.c,
# pl-modul.c set_module). The format is tools/mutate_drive.py's. T is the differential and its white-box testsets,
# V the '$vm_assert' testsets, D the module differential.
# NOT mutated: the `% UInt` of the three comparisons (only a wrapped, negative size tells them from signed ones) and
# src/gd_template.jl's correction (the loader's instantiation of a database template).
T = ["test/core_lang/test_s13psp_swipl.jl"]
V = ["test/core_lang/test_compv1_swipl.jl"]
D = ["test/core_lang/test_module_swipl.jl"]
TARGETS = T + V + D
C = "src/pl-comp.jl"
P = "src/pl-proc.jl"
MUTANTS = [
    dict(id="S13PSP-C1 compileClause checks no limit", file=C, targets=T,
         old="    if pm.code_limit != 0 && (clsize + pm.code_size) % UInt > pm.code_limit % UInt",
         new="    if false && (clsize + pm.code_size) % UInt > pm.code_limit % UInt"),
    dict(id="S13PSP-C2 compileClause counts no clause", file=C, targets=T,
         old="    ATOMIC_ADD(pm, Val(:code_size), clsize)                                     # ATOMIC_ADD",
         new="    pm.code_size += 0                                          # ATOMIC_ADD"),
    dict(id="S13PSP-C3 compileClause counts positions, not bytes", file=C, targets=T,
         old="    clsize = 8 * (sizeofClause(length(ci.codes)) + SIZEOF_CREF_CLAUSE)",
         new="    clsize = (sizeofClause(length(ci.codes)) + SIZEOF_CREF_CLAUSE)"),
    dict(id="S13PSP-P1 a new procedure takes nothing", file=P, targets=T + D,
         old="    ATOMIC_ADD(m, Val(:code_size), SIZEOF_PROC) ",
         new="    m.code_size += 0 "),
    dict(id="S13PSP-P2 a lingering definition is not given back", file=P, targets=T,
         old="    ATOMIC_SUB(m, Val(:code_size), SIZEOF_DEFINITION)                    # ATOMIC_SUB",
         new="    m.code_size -= 0                                    # ATOMIC_SUB"),
    dict(id="S13PSP-P3 retract gives nothing back", file=P, targets=T,
         old="    ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), size)              # ATOMIC_SUB",
         new="    gd.modules[def.module_].code_size -= 0                 # ATOMIC_SUB"),
    dict(id="S13PSP-P4 removeClausesPredicate gives nothing back", file=P, targets=T,
         old="        def.module_ == 0 || ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), memory)    # if ( def->module )",
         new="        def.module_ == 0 || (gd.modules[def.module_].code_size -= 0)         # if ( def->module )"),
    dict(id="S13PSP-P5 a reconsult gives nothing back", file=P, targets=T,
         old="            ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), memory)    # ATOMIC_SUB",
         new="            gd.modules[def.module_].code_size -= 0         # ATOMIC_SUB"),
    dict(id="S13PSP-P6 abolishing an imported link adds no definition", file=P, targets=T,
         old="        ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD",
         new="        m.code_size += 0                                # ATOMIC_ADD"),
    dict(id="S13PSP-P7 destroyDefinition keeps the definition's size", file=P, targets=T,
         old='    def.module_ == 0 ||\n        ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), SIZEOF_DEFINITION)    # if',
         new="    def.module_ == 0 || (gd.modules[def.module_].code_size -= 0)                    # if"),
    dict(id="S13PSP-H1 a localised definition takes nothing", file="src/pl-thread.jl", targets=T,
         old="ATOMIC_ADD(gd.modules[local_def.module_], Val(:code_size), SIZEOF_DEFINITION)",
         new="ATOMIC_ADD(gd.modules[local_def.module_], Val(:code_size), 0)"),
    dict(id="S13PSP-W1 a destroyed local definition is not given back", file="src/pl-proc.jl", targets=T,
         old="ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), SIZEOF_DEFINITION)    # if ( def->module )",
         new="ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), 0)"),
    dict(id="S13PSP-M1 a limit below the use is stored", file="src/pl-modul.jl", targets=T + D,
         old="            if limit != 0 && limit % UInt < m.code_size % UInt",
         new="            if false && limit % UInt < m.code_size % UInt"),
    dict(id="S13PSP-M2 program_size answers the live clauses alone", file="src/pl-modul.jl", targets=T + D,
         old="        return PL_unify_int64(ld, a, m.code_size) ? FTRUE : FFALSE",
         new="        return PL_unify_int64(ld, a, module_code_size(m)) ? FTRUE : FFALSE"),
]
