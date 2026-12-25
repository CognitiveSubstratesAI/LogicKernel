# ORIGINAL: S13FR3's mutant list - the standard streams of a new thread or engine (pl-thread.c copy_local_data, freePrologThread; pl-file.c
# initIO, copyStandardStreams; pl-setup.c freePrologLocalData). A test tool with no twin in swipl-devel.
# Nothing here was run: each KILL names the testset expected to fail. Each `old` occurs exactly once in its file (python3 text count).
T3 = "test/core_lang/test_thr_t3_class_a_swipl.jl"
THX = "test/core_lang/test_s13thx_swipl.jl"
SETUP1T = "test/core_lang/test_setup1_swipl.jl"
FILE1T = "test/files/test_file1_rest.jl"
YLD = "test/core_lang/test_s13yld_swipl.jl"
OPEN = "test/files/test_open_close_swipl.jl"
TARGETS = [T3, THX, SETUP1T, FILE1T, YLD, OPEN]
TH = "src/pl-thread.jl"
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
SU = "src/pl-setup.jl"


def m(id, file, old, new):
    return dict(id=id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("S13FR3-1 a new local data gets no standard streams (KILL r06b, S13THX case 16, 18)", TH,
      "    copyStandardStreams(caller, ldnew, ldold, attr.flags) ", "    nothing "),
    m("S13FR3-2 the thread's flags are not handed on (KILL r06b, S13THX case 15)", TH,
      "    copyStandardStreams(caller, ldnew, ldold, attr.flags) ", "    copyStandardStreams(caller, ldnew, ldold, 0) "),
    m("S13FR3-3 thread_create/3 copies as a foreign caller (KILL S13THX case 15)", TH,
      "    copy_local_data!(ldnew, ldold, attr, ld)\n", "    copy_local_data!(ldnew, ldold, attr, ldnew)\n"),
    m("S13FR3-4 a thread that ends keeps what its local data holds (KILL r06b: the counts after destroy)", TH,
      "    freePrologLocalData!(ld)  ", "    nothing  "),
    m("S13FR3-5 the references to the standard streams stay (KILL r06b, SETUP1 'freePrologLocalData!')", SU,
      "    unreferenceStandardStreams(ld)  ", "    nothing  "),
    m("S13FR3-6 initIO takes no reference (KILL r06b: the counts at the start)", F,
      "    referenceStandardStreams(ld)\n    getStreamContext(ld, sin)", "    getStreamContext(ld, sin)"),
    m("S13FR3-7 a stream with a mutex is not shared by a foreign caller (KILL FILE1 'shareStandardStream')", F,
      "s.mutex === nothing && !(owner", "!(owner"),
    m("S13FR3-8 Sshare leaves the stream unshared (KILL FILE1 'Sshare is 0 and clears SIO_NOMUTEX')", S,
      "    s.flags &= ~SIO_NOMUTEX\n", ""),
]
