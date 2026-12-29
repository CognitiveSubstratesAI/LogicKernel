# ORIGINAL: the mutant list of S13TGTHOLD, the repairs of the 11.1.0 line's red test files about holds, tables and atoms; the list itself is the
# kernel's own. Each id names the row that kills it. NOTHING was run when this list was written.
HOLD3 = ["test/core_lang/test_s13hold3_functor_swipl.jl"]
BLOBREL = ["test/core_lang/test_s13blobrel_wb.jl", "test/core_lang/test_tabling_monotonic_swipl.jl",
           "test/core_lang/test_tabling_monotonic_lazy_upstream_swipl.jl"]
TLOC = ["test/core_lang/test_s13clit_wb.jl", "test/core_lang/test_s13hold_wb.jl", "test/core_lang/test_s13hold7_left_swipl.jl",
        "test/core_lang/test_s13clag_wb.jl", "test/core_lang/test_thr_t14_class_a_swipl.jl", "test/core_lang/test_sync10121_localcgc.jl"]
ZERO = ["test/core_lang/test_zero_exports.jl", "test/core_lang/test_s13modgc_swipl.jl"]
STACKW = ["test/core_lang/test_s13stackw_wb.jl", "test/core_lang/test_sync10121_localatom.jl", "test/core_lang/test_s13up_gc3.jl"]
LATOM = ["test/core_lang/test_sync10121_localatom.jl"]
TARGETS = [*HOLD3, *BLOBREL, *TLOC, *ZERO, *STACKW]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('TGH-1 current_predicate/1 leaves no functor (KILL f01 clause current_pi)', 'src/pl-proc.jl',
      '        e.has_functor && PL_new_functor_sz(ld, ename::T, earity) ', '        false && PL_new_functor_sz(ld, ename::T, earity) ', HOLD3),
    m('TGH-2 a clause reference is looked for among the value words (KILL a lazy monotonic table gets the clauses asserted since)',
      'src/pl-tabling.jl', '    k == DU_WORD && isAtomW(w) && return -Int(w) ', '    k == DU_VALUE && isAtomW(w) && return -Int(w) ', BLOBREL),
    m('TGH-3 the instance of a thread is not given to clause GC (KILL h08, s13_th, v_die)', 'src/pl-wam.jl',
      '        destroyDefinition!(gd, ld0, ld)\n', '        nothing\n', TLOC),
    m('TGH-4 the instance takes the listeners of its predicate along (KILL the listeners of a thread-local predicate stay)', 'src/pl-proc.jl',
      '    if (def.flags & P_LOCALISED) == 0                   # bool owner', '    if true                                             # bool owner', TLOC),
    m('TGH-5 the instance is not registered as dirty: what lingers waits for another erased clause (KILL v_local, r06, h08)', 'src/pl-proc.jl',
      '            registerDirtyDefinition!(gd, ld, def)\n            def.module_ = 0 ', '            def.module_ = 0 ', TLOC),
    m('TGH-6 the meta-call takes the pair of volatileModule (KILL _ZT_BAG_PIN fatop, botop)', 'src/pl-modul.jl',
      '    return m === nothing ? volatileModule(gd, ld, name, MP_HAZARD)[1] : m\n',
      '    return volatileModule(gd, ld, name, MP_HAZARD)[1]\n', ZERO),
    m('TGH-7 the clause of a meta-called goal leaves the words of an older call (KILL words of an older call under the clause)', 'src/pl-comp.jl',
      '    for i in (p0 + 1):(p0 + variables - ci.variables)\n', '    for i in (p0 + 1):p0\n', STACKW),
    m('TGH-8 the first word of the goal clause is not cleared (KILL words of an older call under the clause)', 'src/pl-comp.jl',
      '    for i in (p0 + 1):(p0 + variables - ci.variables)\n', '    for i in (p0 + 2):(p0 + variables - ci.variables)\n', STACKW),
    m('TGH-9 the boot leaves its destroyed instances to clause GC (KILL every file: boot_global_data raises)', 'src/pl-qlf.jl',
      '        pl_garbage_collect_clauses!(gd, ld)                           # they are left to clause GC', '        # they are left to clause GC', TLOC),
    m("TGH-10 the boot keeps its pooled chunks (KILL la11, la15, la25)", 'src/pl-qlf.jl',
      '        drop_boot_atom_pool!(ld)                                      # nor', '        # nor', LATOM),
    m("TGH-12 the boot's engine keeps its chunks (KILL la25: a reserved slot, a chunk with an owner)", 'src/pl-qlf.jl',
      '        releaseLocalAtoms(ld)                                         # its', '        # its', LATOM),
    m("TGH-11 the pool is emptied and its slots stay reserved (KILL la25, la26: a reserved slot)", 'src/pl-qlf.jl',
      '            @atomic :release a.references = UInt32(0)\n            atoms.no_hole_before > index', '            atoms.no_hole_before > index', LATOM),
    m("TGH-13 the engine that makes the flags of a term keeps its batch (KILL la25, la27b: reserved slots)", 'src/os/pl-prologflag.jl',
      '    releaseReservedAtoms(ld)                            # upstream', '    # upstream', LATOM),
]
