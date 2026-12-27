# The mutation battery of S13THFL: the flags `threads` and `gc_thread` (pl-prologflag.c:2616-2623, set_flag_value's
# ATOM_threads branch) and tools/r2_status.jl's reading of `threads`.
FLAG = ["test/core_lang/test_prolog_flag_swipl.jl"]
R2 = ["test/test_r2_status.jl"]
# --no-threads through the start-up (pl-init.c:1609, pl-prologflag.c:2616-2623): src/pl-init.jl.
INIT = ["test/core_lang/test_lb7_swipl.jl", "test/core_lang/test_firstboot_swipl.jl"]
N = ["test/core_lang/test_s13mut15.jl"]
TARGETS = FLAG + R2 + INIT + N
P = 'src/os/pl-prologflag.jl'
I = 'src/pl-init.jl'
MUTANTS = [
    dict(id='S13THFL-1 threads is nothreads (KILL t_th1)', file=P, targets=FLAG,
         old='setPrologFlag(gd, "threads", FT_BOOL, !gd.options.nothreads, 0)',
         new='setPrologFlag(gd, "threads", FT_BOOL, gd.options.nothreads, 0)'),
    dict(id='S13THFL-2 threads is read-only (KILL t_th1 access, t_th5)', file=P, targets=FLAG,
         old='setPrologFlag(gd, "threads", FT_BOOL, !gd.options.nothreads, 0)',
         new='setPrologFlag(gd, "threads", FT_BOOL | FF_READONLY, !gd.options.nothreads, 0)'),
    dict(id='S13THFL-3 PLFLAG_GCTHREAD is not set before initPrologFlags (KILL t_th2)', file=P, targets=FLAG,
         old='prologFlagMask(PLFLAG_GCTHREAD)                 # pl-init.c:1002',
         new='UInt64(0)                                       # pl-init.c:1002'),
    dict(id='S13THFL-4 setting threads does not call enableThreads (KILL t_th5)', file=P, targets=FLAG,
         old='enableThreads(ld, val) || return false      # do not change value',
         new='true || return false'),
    dict(id='S13THFL-5 the value changes although enableThreads refused (KILL t_th6)', file=P, targets=FLAG,
         old='enableThreads(ld, val) || return false      # do not change value',
         new='enableThreads(ld, val)'),
    dict(id='S13THFL-6 r2_status reads threads as false (KILL the loaded rows)', file='tools/r2_status.jl', targets=R2,
         old='const R2_KERNEL_FLAGS = Dict("threads" => "true")',
         new='const R2_KERNEL_FLAGS = Dict("threads" => "false")'),
    dict(id='S13THFL-7 --no-threads leaves the flag threads true (KILL lb7 t_nt1)', file=I, targets=INIT,
         old='setPrologFlag(gd, "threads", FT_BOOL, !o.nothreads, 0)',
         new='setPrologFlag(gd, "threads", FT_BOOL, true, 0)'),
    dict(id='S13THFL-8 gc_thread ignores nothreads (KILL lb7 t_nt1)', file=I, targets=INIT,
         old='gcthread = !o.nothreads && truePrologFlag(ld, PLFLAG_GCTHREAD)',
         new='gcthread = truePrologFlag(ld, PLFLAG_GCTHREAD)'),
    dict(id='S13THFL-9 gc_thread is not rewritten after the options (KILL the mask of a later engine)', file=I, targets=N,
         old='setPrologFlag(gd, "gc_thread", FT_BOOL, gcthread, PLFLAG_GCTHREAD)',
         new='nothing'),
    dict(id="S13THFL-10 the engine's GCTHREAD mask bit stays set (KILL lb7 mask row)", file=I, targets=INIT,
         old='gcthread || clearPrologFlagMask!(ld, PLFLAG_GCTHREAD)',
         new='nothing'),
    dict(id='S13THFL-11 PL_initialise does not call enableThreads (KILL lb7 thread_enabled, t_nt2)', file=I, targets=INIT,
         old='enableThreads(ld, !o.nothreads)                                 # :1609',
         new='nothing                                                         # :1609'),
]
