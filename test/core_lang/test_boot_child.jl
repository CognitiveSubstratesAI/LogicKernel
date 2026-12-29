# ORIGINAL: (S13R1110P) a fault met WHILE a database boots (`boot_global_data`) is a system error of the boot session and ends the process:
# no testset sees it, and a mutation run of such a fault has no verdict. This file boots a database in a child process, so the fault is a
# failing test here. It is the first target of the rows whose fault breaks the boot (SSU1-H2, SSU1-A3, Q10-A8).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))

# The child boots on the REFERENCE term type whatever type this file runs on (the reason: pk_prolog_executable in
# library/pk_tests_runner.jl: LogicKernel's precompiled code is that type's). The other types boot in the process of every test file.
const _BOOT_CHILD = """
    using LogicKernel, Test
    include($(repr(joinpath(@__DIR__, "..", "term_under_test.jl"))))
    LogicKernel.PL_global_data{lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})}()
    println("booted")
    """

@testset "a new database boots (in a child process)" begin
    proj = dirname(Base.active_project())
    out, err = IOBuffer(), IOBuffer()
    cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$proj -e $_BOOT_CHILD`
    p, _ = lk_run_child(
        "a new database boots", addenv(cmd, "LOGICKERNEL_TERM" => "reference");
        stdout=out, stderr=err
    )
    p.exitcode == 0 || println(last(String(take!(err)), 4000))      # the child's report of what ended it
    @test p.exitcode == 0
    @test endswith(String(take!(out)), "booted\n")
end
