# ORIGINAL: S13DIVPROC4's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVPROC4.py - the repairs of the full read of pl-proc.c, pl-op.c and pl-prof.c. NOT RUN (edit-only).
# TARGETS: this step's file and the files that run the changed functions.
TARGETS = [
    "test/core_lang/test_s13divproc4_swipl.jl",
    "test/files/test_file2_class_a.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl",
    "test/db/test_procedures.jl",
    "test/core_lang/test_op_swipl.jl",
    "test/core_lang/test_current_op_swipl.jl",
    "test/core_lang/test_proc1_swipl.jl",
    "test/core_lang/test_proc5_swipl.jl",
]
Q = "src/pl-proc.jl"
O = "src/pl-op.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('D4-P1 the module generation follows every change, up or down (KILL setLastModifiedPredicate!)', Q,
      '        lmm < gen && !COMPARE_AND_SWAP_UINT64(', '        !COMPARE_AND_SWAP_UINT64('),
    m('D4-P2 the module generation never rises (KILL setLastModifiedPredicate!)', Q,
      '        lmm < gen && !COMPARE_AND_SWAP_UINT64(m, Val(:last_modified), lmm, gen) || break\n', '        break\n'),
    m('D4-P3 dynamic/1 does not read protect_static_code (KILL g_protect_dynamic, g_protect_attribute, g_protect_to_static)', Q,
      '        ld === nothing && return _setDynamicDefinition!(gd, def, isdyn)\n', '        true && return _setDynamicDefinition!(gd, def, isdyn)\n'),
    m('D4-P4 protect_static_code refuses a predicate without clauses too (KILL g_protect_no_clauses)', Q,
      '        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE) &&\n            hasClausesDefinition(gd, def) !== nothing\n'
      '            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")\n        end\n    end\n    return _setDynamicDefinition!(',
      '        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE)\n'
      '            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")\n        end\n    end\n    return _setDynamicDefinition!('),
    m('D4-P5 checkDefinition does not check the clause indexes (KILL the debug checks)', Q,
      '    checkClauseIndexes(ld, def)\n', ''),
    m('D4-P6 $check_definition does not check the sizes of the indexes (KILL the debug checks)', Q,
      '    checkClauseIndexSizes(ld, def, nindexable)\n', ''),
    m('D4-P7 the indexable references are those with a key (KILL the debug checks)', Q,
      '        cref.key == 0 && (nindexable += 1)\n', '        cref.key != 0 && (nindexable += 1)\n'),
    m('D4-P8 the indexes are not listed (KILL the debug checks)', Q,
      '    listIndexGenerations(ld, def, gen)\n', ''),
    m('D4-O1 current_op/3 looks from user, not from the module being read (KILL g_op_source_module, g_op_typein_module)', O,
      '    mp = gd.modules[MODULE_parse(ld)] ', '    mp = MODULE_user(gd) '),
    m('D4-O2 current_op/3 keeps the reference to a temporary module (KILL the reference row)', O,
      '    m === mp || releaseModule(gd, ld, m)\n', ''),
    m('D4-O3 current_op/3 releases a module it did not take (KILL the reference row)', O,
      '        mm = acquireModule(gd, msym) ', '        mm = isCurrentModule(gd.modules, msym) '),
    m('D4-O4 the module being read is acquired when the name is qualified with it (KILL the reference row, g_op_temporary_typein)', O,
      '        m.name == sym_key(msym) && return (true, m) ', '        '),
]
