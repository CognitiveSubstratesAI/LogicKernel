# ORIGINAL: one test file of packages/xpce over the package LogicKernel, in this process: xpce with the kernel around it (UNDER_KERNEL), as
# library(pce) has it. The file named by LOGICKERNEL_XPCE_TEST ("classvar": test_classvar.jl) finds XPCE defined and does not load a second one.
#
#     LOGICKERNEL_XPCE_TEST=classvar tools/run_tests.sh packages/xpce/test/on_package.jl
#
# One process a file: a test replaces functions of xpce, and an xpce starts once a process. CI runs every file so (test/xpce_units.jl) and
# names a file in LOGICKERNEL_XPCE_COUNTS for what this one asserted: a line `passed<TAB>broken`, then a line for each test set
# that asserted nothing (on a system without Cairo or Pango the parts that draw).
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "..", "..", "test", "inert_testset_guard.jl"))

const XPCE = LogicKernel.XPCE

const XPCE_TEST_FILE = joinpath(
    @__DIR__, "test_" * get(ENV, "LOGICKERNEL_XPCE_TEST", "") * ".jl"
)
isfile(XPCE_TEST_FILE) || error("LOGICKERNEL_XPCE_TEST names no test file: $XPCE_TEST_FILE")
# opened by hand, as test/runtests.jl does, so that a failed file's counts can still be read
const XPCE_TEST_SET = Test.DefaultTestSet("$(basename(XPCE_TEST_FILE)) on the package")
Test.@with_testset XPCE_TEST_SET begin
    include(XPCE_TEST_FILE)
end
let tc = Test.get_test_counts(XPCE_TEST_SET), out = get(ENV, "LOGICKERNEL_XPCE_COUNTS", "")
    inert = [first(x) for x in inert_testsets(XPCE_TEST_SET)]
    foreach(p -> println("  NOTHING ASSERTED: ", p), inert)
    isempty(out) || open(out, "w") do io
        println(io, tc.passes + tc.cumulative_passes, '\t', tc.broken + tc.cumulative_broken)
        foreach(p -> println(io, replace(p, '\n' => ' ')), inert)
    end
end
Test.finish(XPCE_TEST_SET)            # prints the summary; throws if anything failed
