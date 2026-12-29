# ORIGINAL: S13RULE1L's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1l_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1l_wb.jl"
TX = "test/core_lang/test_s13thx_swipl.jl"
PF = "test/core_lang/test_s13prof1_swipl.jl"
TARGETS = [TW, TX, PF]
TH = "src/pl-thread.jl"
MUTANTS = [
    dict(id="S13RULE1L-C1 another thread's CPU time is read from /proc (KILL `before <= t`, the row of thread_statistics/3)", file=TH, targets=[TW, TX],
         old="        t = _clock_gettime(_thread_cpuclockid(info.tid)) ", new="        t = _procfs_cpu_time(gd, info, which) "),
    dict(id="S13RULE1L-C2 the clock is the calling thread's (KILL the tid that is no thread)", file=TH, targets=[TW, TX],
         old="        t = _clock_gettime(_thread_cpuclockid(info.tid)) ", new="        t = _clock_gettime(CLOCK_THREAD_CPUTIME_ID) "),
    dict(id="S13RULE1L-C3 the system time of a thread is its CPU time (KILL the CPU_SYSTEM row)", file=TH, targets=[TW, TX],
         old="        which == CPU_SYSTEM && return 0.0                       # NO_THREAD_SYSTEM_TIME\n", new=""),
    dict(id="S13RULE1L-P1 stopProfiler reads the clock of the calling thread (KILL `e.profile.time == 0.0`)", file="src/pl-prof.jl", targets=[TW, PF],
         old="            ThreadCPUTime(gd, p.thread_info, CPU_USER)\n", new="            ThreadCPUTime(CPU_USER)\n"),
]
