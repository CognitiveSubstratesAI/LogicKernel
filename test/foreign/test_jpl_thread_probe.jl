# ORIGINAL: the question of packages/jpl/test_jpl.pl threads1 to threads3 (S13CIFIX36), answered by the job's own Java: does
# AttachCurrentThread refuse a caller on the stack of a Julia task? No swipl-devel counterpart: upstream's Prolog thread is a
# pthread on its own stack. The answer is PRINTED (`[jvm-probe] ...`), not asserted: this file is red only when the probe
# cannot run. test/library/test_s13plt_jpl.jl asks the same probe and runs the three tests accordingly.
# The last testset needs a JDK: without one it FAILS with the name of what is missing, it is never passed over.
# KERNEL-ONLY: the whole file (no term is made). NOT RUN when written (edit-only): no verdict.
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "library", "jpl_test_classes.jl"))

_jp_line(what, rc) = "[jvm-probe] case=$what copied=0 thread=2 getenv=-2 rc=$rc sp=0x10 stack=0x20-0x30 inside=false"

@testset "test_jpl_thread_probe: how the probe's lines are read" begin
    ok, no = _jp_line("task", 0), _jp_line("task", -1)
    root = _jp_line("root", 0)
    @test jpl_attach_answers([root, no, ok, "[jvm-probe] END copied=0"], "task") == [-1, 0]
    @test jpl_attach_answers([root, no], "pthread") == Int[]
    @test jpl_task_stack_refused([root, no, no], [root, ok, ok])
    @test jpl_task_stack_refused([root, ok, no], [root, ok, ok])           # one refusal is enough
    @test !jpl_task_stack_refused([root, ok, ok], [root, ok, ok])          # attached: another cause
    @test !jpl_task_stack_refused([root, no, no], [root, ok, no])          # the copied stack does not help
    @test !jpl_task_stack_refused([_jp_line("root", -1), no], [root, ok])  # nothing attaches: not the stack
    @test !jpl_task_stack_refused([root, no], String[])                    # the second run did not come so far
    @test !jpl_task_stack_refused(String[], [root, ok])
end

@testset "test_jpl_thread_probe: attach from the root task, from tasks and from a pthread" begin
    home = jpl_test_jdk("test_jpl_thread_probe")
    release = joinpath(home, "release")
    isfile(release) &&
        foreach(
            l -> println("[jvm-probe] ", l), filter(startswith("JAVA_"), readlines(release))
        )
    runs = [jpl_attach_probe(home; copied=c) for c in (false, true)]
    for lines in runs
        foreach(println, lines)
        @test count(contains(" END "), lines) == 1
        @test length(jpl_attach_answers(lines, "root")) == 1
        @test length(jpl_attach_answers(lines, "task")) == 4
        @test length(jpl_attach_answers(lines, "gcsafe")) == 4
        @test length(jpl_attach_answers(lines, "pthread")) == 1
    end
    println(
        "[jvm-probe] ANSWER: Java ",
        jpl_task_stack_refused(runs[1], runs[2]) ? "refuses" : "is not shown to refuse",
        " the stack of a Julia task"
    )
end
