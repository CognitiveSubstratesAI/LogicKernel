# ORIGINAL: upstream's own test of packages/jpl, test_jpl.pl byte for byte the pin's, run by test/library/pk_tests_runner.jl;
# its Java classes are the pin's too (packages/jpl/src/test/java), built here. Without a JDK the file FAILS with the name of
# what is missing, it is never passed over.
# threads1 to threads3 call Java from a Prolog thread, here a Julia task on a stack of its own. The probe of
# test/foreign/test_jpl_thread_probe.jl is asked first (audit D-1711 item 2). Only when it shows that Java refuses such a stack do
# these three run in a process of their own with JULIA_COPY_STACKS=1, and the log names them; all the others stay in this
# process. When it does not show that, the file runs whole, as upstream runs it.
# NOT RUN when written (edit-only, S13JPLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
include("jpl_test_classes.jl")
const _PKJPL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _PKJPL_HALVES = joinpath(@__DIR__, "pk_jpl_threads.pl")

"""
Whether the thread tests (`pk_jpl_threads`) pass in a Julia of its own on the reference term type, started with JULIA_COPY_STACKS=1; JAVA_HOME and
CLASSPATH are this process's. The child is ended after `seconds`.
"""
function _pkjpl_threads_child(; seconds::Float64=800.0)::Bool
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=$(Threads.nthreads()) --project=$(Base.active_project()) $(@__FILE__)`,
        "LK_JPL_THREADS_CHILD" => "1",
        "JULIA_COPY_STACKS" => "1",
        "LOGICKERNEL_TERM" => "reference",       # no second kernel is compiled (test/child_run.jl)
        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
    )
    p = run(ignorestatus(cmd), devnull, RawFD(1), RawFD(2); wait=false)
    timedwait(() -> process_exited(p), seconds) === :ok && return success(p)
    println("[jvm-probe] the thread tests: the process did not end in $seconds s")
    kill(p, Base.SIGKILL)
    return false
end

if get(ENV, "LK_JPL_THREADS_CHILD", "") == "1"
    @testset "packages/jpl/test_jpl.pl thread tests, copied stacks [$(nameof(_PKJPL))]" begin
        pk_run_test_file(
            _PKJPL, "jpl", "test_jpl.pl", :pk_jpl_threads; prelude=[_PKJPL_HALVES]
        )
    end
else
    @testset "packages/jpl/test_jpl.pl [$(nameof(_PKJPL))]" begin
        home = jpl_test_jdk("test_s13plt_jpl")
        withenv("JAVA_HOME" => home, "CLASSPATH" => jpl_test_classpath(home)) do
            own, copied = (jpl_attach_probe(home; copied=c) for c in (false, true))
            foreach(println, own)
            foreach(println, copied)
            if jpl_task_stack_refused(own, copied)
                println(
                    "[jvm-probe] Java refuses the stack of a Julia task: jpl:threads1 to threads3, jpl_local:local_sweep_releases, jpl_local:other_thread_same_ref ",
                    "run in a process of their own with JULIA_COPY_STACKS=1"
                )
                pk_run_test_file(
                    _PKJPL,
                    "jpl",
                    "test_jpl.pl",
                    :pk_jpl_without_threads;
                    prelude=[_PKJPL_HALVES]
                )
                @test _pkjpl_threads_child()
            else
                println(
                    "[jvm-probe] no refusal shown: test_jpl.pl runs whole in this process"
                )
                pk_run_test_file(_PKJPL, "jpl", "test_jpl.pl", :test_jpl)
            end
        end
    end
end
