# ORIGINAL: the mutant list of S13THIN, logic that lacked under a marker - no swipl-devel counterpart. NOTHING was run when this list
# was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN.py
TH = "test/core_lang/test_s13thin_swipl.jl"
CR = "test/core_lang/test_coverage_run.jl"
CS = "test/core_lang/test_coverage_run_swipl.jl"
CV = "test/core_lang/test_coverage_swipl.jl"
AC = "test/core_lang/test_arith_cells.jl"
TARGETS = [TH, CR, CS, CV, AC]
A = "src/pl-arith.jl"
C = "src/pl-coverage.jl"
T = "src/pl-thread.jl"
I = "src/pl-init.jl"
SG = " (KILL evalExpression: a pending signal in a long expression)"
CT = " (KILL coverage data shared by threads)"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13THIN-1 _evalExpression_walk: no signal is handled" + SG, A,
      "            if pushed % 1024 == 0 && is_signalled(ld)\n", "            if false\n", [TH, AC]),
    m("S13THIN-2 _evalExpression_walk: the walk goes on after the stacks moved" + SG, A,
      "                    signalled = true\n                    @goto error\n", "                    signalled = false\n", [TH, AC]),
    m("S13THIN-3 _evalExpression_walk: an exception of a handler is passed over" + SG, A,
      "                PL_handle_signals(ld) < 0 && @goto error\n                if ogtop", "                PL_handle_signals(ld)\n                if ogtop",
      [TH, AC]),
    m("S13THIN-4 _evalExpression_walk: moved stacks are a failure" + SG, A,
      "    if signalled                                            #", "    if false                                                #", [TH, AC]),
    m("S13THIN-5 copy_local_data: a new thread has no coverage data" + CT, T,
      "    if cov !== nothing && (cov.flags & COV_TRACK_THREADS) != 0 ", "    if false ", [TH]),
    m("S13THIN-6 copy_local_data: a new thread does not collect" + CT, T,
      "        ldnew.coverage.active = ldold.coverage.active\n", "", [TH]),
    m("S13THIN-7 copy_local_data: the user is not counted" + CT, T,
      "        share_coverage_data(cov)\n        ldnew.coverage.data = cov\n", "        ldnew.coverage.data = cov\n", [TH]),
    m("S13THIN-8 _cov_add!: the second object replaces nothing but is counted as new (KILL _cov_add!)", C,
      "        return (v, false)\n", "        return (v, true)\n", [TH]),
    m("S13THIN-9 vwarning: the tracer stays off (KILL the row warned_on)", I,
      "        validUserStreams(ld)\n        pl_trace(ld)\n", "        validUserStreams(ld)\n", [TH]),
    m("S13THIN-10 vwarning: the flag debug_on_error is not read (KILL the row warned_off)", I,
      "    if !ReadingSource(ld) && truePrologFlag(ld, PLFLAG_DEBUG_ON_ERROR) &&\n", "    if !ReadingSource(ld) &&\n", [TH]),
]
