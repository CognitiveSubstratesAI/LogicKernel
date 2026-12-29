#!/usr/bin/env python3
# tools/mutants/S13DEFLD.py - the engine passed down a definition's destroy paths, and L_SRCFILE. NOT RUN (edit-only).
S = "test/core_lang/test_s13defld_wb.jl"
PR = [S, "test/core_lang/test_proc6_swipl.jl", "test/core_lang/test_struct_d.jl"]
SU = [S, "test/core_lang/test_struct_c.jl", "test/core_lang/test_wrap_swipl.jl"]
SF = [S, "test/db/test_source_file_swipl.jl", "test/core_lang/test_module_swipl.jl"]
TARGETS = sorted(set(PR + SU + SF))
P = "src/pl-proc.jl"
M = "src/pl-modul.jl"
U = "src/pl-supervisor.jl"
F = "src/pl-srcfile.jl"


def m(i, file, old, new):
    targets = {P: PR, M: PR, U: SU, F: SF}[file]
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('DEFLD-1 the listeners are freed without the engine (KILL give the atoms back in the engine passed)', P,
      'destroy_event_list!(ld === nothing ? gd : ld, def)  #', 'destroy_event_list!(gd, def)  #'),
    m('DEFLD-2 a delayed destroy drops the engine (KILL give the atoms back in the engine passed)', P,
      '        unallocDefinition!(gd, def, ld)\n    end\n    return nothing', '        unallocDefinition!(gd, def)\n    end\n    return nothing'),
    m('DEFLD-3 unallocProcedure drops the engine (KILL give the atoms back in the engine passed)', P,
      '        destroyDefinition!(gd, def, ld)\n    end\n    proc.source_no', '        destroyDefinition!(gd, def)\n    end\n    proc.source_no'),
    m('DEFLD-4 the lingering list drops the engine (KILL give the atoms back in the engine passed)', M,
      '            unallocDefinition!(gd, def, ld)\n        end\n        c = c.next ', '            unallocDefinition!(gd, def)\n        end\n        c = c.next '),
    m('DEFLD-5 a wrapper supervisor is freed without the engine (KILL destroying a wrapped predicate)', U,
      '                freeSupervisor(gd, def, codes, do_linger, ld, crefs)\n',
      '                freeSupervisor(gd, def, codes, do_linger, nothing, crefs)\n'),
    m('DEFLD-6 lookupSourceFile takes no lock (KILL run under L_SRCFILE)', F,
      '    PL_LOCK(gd, L_SRCFILE)\n    try\n        sf = lookupSourceFile_unlocked(gd, name, create)',
      '    try\n        sf = lookupSourceFile_unlocked(gd, name, create)'),
    m('DEFLD-7 lookupSourceFile keeps the lock (KILL run under L_SRCFILE)', F,
      '        sf === nothing || acquireSourceFile(sf)\n        return sf\n    finally\n        PL_UNLOCK(gd, L_SRCFILE)\n    end',
      '        sf === nothing || acquireSourceFile(sf)\n        return sf\n    finally\n    end'),
    m('DEFLD-8 set_source_files takes no lock (KILL run under L_SRCFILE)', F,
      '        PL_LOCK(gd, L_SRCFILE)\n        try\n            n = highSourceFileIndex(gd)',
      '        try\n            n = highSourceFileIndex(gd)'),
]
