# ORIGINAL: S13MODGC's mutant list. Each id names the rows that kill it. NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13MODGC.py
T = "test/core_lang/test_s13modgc_swipl.jl"
G = "test/core_lang/test_s13up_gc2.jl"
L = "test/core_lang/test_lb7_swipl.jl"
TARGETS = [T, G, L]
M = "src/pl-modul.jl"


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T, G])


MUTANTS = [
    # with one Julia thread neither can be killed
    m("MODGC-5 the clean-up timer waits by the event loop (KILL 'abort_sig, set_cleanup_timeout': the row where the thread hangs)",
      "src/pl-init.jl", "        if Threads.nthreads() > 1\n            while time_ns() < deadline\n",
      "        if false\n            while time_ns() < deadline\n", [L]),
    m("MODGC-6 the clean-up timer stays on the caller's thread (KILL the same row)",
      "src/pl-init.jl", "    return Threads.@spawn begin\n        if Threads.nthreads() > 1\n",
      "    return @async begin\n        if Threads.nthreads() > 1\n", [L]),
    m("MODGC-1 statistics(modules) is the length of the table (KILL call_20 lambda_20 call_2000 assert_1; module_gc:meta_call)",
      "src/pl-prims.jl", "        v.i = _statistics_modules(_query_gd(ld)) ", "        v.i = length(_query_gd(ld).modules) "),
    m("MODGC-2 a collected module stays in the count (KILL call_1 call_20 call_2000)", M,
      "    @atomic gd.modules.gc_sync.statistics_modules -= 1\n", ""),
    m("MODGC-3 a new module is not counted (KILL assert_1 assert_3)", M,
      "    @atomic modules.gc_sync.statistics_modules += 1\n", ""),
]
