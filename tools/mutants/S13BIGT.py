# ORIGINAL: S13PKGC's mutant list for the rows that S13BIG3 (25ebf765d) and S13BIG4 (77c3148da) left owing. Each id names the testset that
# kills it. NOTHING was run when this list was written.
WB = "test/core_lang/test_s13bigt_wb.jl"
TS = "test/core_lang/test_s13trstarts_swipl.jl"
M1 = "test/core_lang/test_misc1_swipl.jl"
TH = "test/thread/test_s13up_thread1.jl"
GC = "test/core_lang/test_s13up_gc2.jl"
TARGETS = [WB, TS, M1, TH, GC]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('BIGT-P1 thread_create/3 does not pin its context module (KILL bt_m2)', 'src/pl-thread.jl',
      '    info.module_ = PL_context(ld).index                 # PL_context()\n',
      '    info.module_ = contextModule(gd, ld, ld.environment_frame)\n', [WB, TH]),
    m('BIGT-P2 PL_strip_module_nocreate does not pin the context module (KILL bt_m3)', 'src/pl-proc.jl',
      '    m = pinnedContextModule(gd, ld, ld.environment_frame).index\n    raw != plain',
      '    m = contextModule(gd, ld, ld.environment_frame)\n    raw != plain', [WB, GC]),
    m('BIGT-P3 the module of an install function is not pinned (KILL bt_m4)', 'src/pl-load.jl',
      '    m = PL_context(ld)                                  # (resolveModule(NULL)',
      '    m = gd.modules[contextModule(gd, ld, ld.environment_frame)]     # (resolveModule(NULL)', [WB]),
    m('BIGT-P4 pinnedContextModule gives the module without the pin (KILL bt_m2, bt_m3, bt_m4)', 'src/pl-fli.jl',
      '        m = pinModulePtr(m)\n', '        nothing\n', [WB, TH, GC]),
    m('BIGT-G1 the walk records the generation of an exiting thread (KILL: an exiting thread)', 'src/pl-gc.jl',
      '    (@atomic ld.magic) == 0 && return nothing       # thread is exiting; see freePrologThread()\n', '', [WB, TS]),
    m('BIGT-D1 the topic MSG_GC_GEN_VERIFY is missing (KILL: the table)', 'src/pl-debug.jl',
      '    (130, "MSG_GC_GEN_VERIFY"),\n', '', [M1]),
    m('BIGT-D2 the topic MSG_GC_STRESS is missing (KILL: the table)', 'src/pl-debug.jl',
      '    (131, "MSG_GC_STRESS"),\n', '', [M1]),
]
