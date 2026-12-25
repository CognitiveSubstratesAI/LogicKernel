# ORIGINAL: upstream's own test of packages/jpl, test_jpl.pl byte for byte the pin's, run by test/library/pk_tests_runner.jl;
# its Java classes are the pin's too (packages/jpl/src/test/java), built here. Without a JDK the file FAILS with the name of
# what is missing, it is never passed over.
# NOT RUN when written (edit-only, S13JPLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
include("jpl_test_classes.jl")
const _PKJPL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/jpl/test_jpl.pl [$(nameof(_PKJPL))]" begin
    home = jpl_test_jdk("test_s13plt_jpl")
    withenv("JAVA_HOME" => home, "CLASSPATH" => jpl_test_classpath(home)) do
        pk_run_test_file(_PKJPL, "jpl", "test_jpl.pl", :test_jpl)
    end
end
