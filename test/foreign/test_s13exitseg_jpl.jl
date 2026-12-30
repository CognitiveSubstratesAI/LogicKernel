# ORIGINAL: S13EXITSEG - the end of a process that made the Java VM of library(jpl) while a thread is still at work (packages/jpl/jpl_jvm.jl,
# difference (8)). A test of the kernel's own: upstream has no thread that is stopped by a memory fault, so swipl has nothing to answer here.
# In CI such a process ended with status 139 after its last test had passed.
# KERNEL-ONLY: the whole file (no term is made).
# The last testset needs a JDK: without one it FAILS with the name of what is missing, as test_s13jplp12_jpl.jl.
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "child_run.jl"))
include(joinpath(@__DIR__, "..", "library", "jpl_test_classes.jl"))

# Three threads leave a C call every 0.1 to 0.23 s and are then stopped by Julia, whose way to stop a thread is the memory fault. `usleep` runs in `exit`
# after the destructors of libjvm (it is registered before that library is loaded), so each thread comes back once in that second: without
# (8) nearly every end of this process is a fault, not one in three.
const _S13EXITSEG_CHILD = raw"""
using LogicKernel
const LK = LogicKernel
@ccall __cxa_atexit(cglobal(:usleep)::Ptr{Cvoid}, Ptr{Cvoid}(1_000_000)::Ptr{Cvoid}, C_NULL::Ptr{Cvoid})::Cint
nap(us) = @ccall gc_safe = true usleep(us::Cuint)::Cint
found = LK.jpl_fault_action()
rc = LK.jni_create_jvm_c(LK.jpl_statics(), nothing)
now = LK.jpl_fault_action()
for us in (100_000, 170_000, 230_000)
    Threads.@spawn while true
        nap(us)
    end
end
nap(300_000)
GC.gc()                                 # the VM's handler hands Julia's faults on while it lives
println("vm ", rc, " taken ", now.handler != found.handler)
"""

@testset "S13EXITSEG: no hook where nobody took Julia's handler" begin
    if Sys.islinux()
        now = LK.jpl_fault_action()
        @test now.handler != LK.SIG_DFL
        @test !LK.jpl_restore_at_exit(now)
        # not `==`: libc writes the first words of `sa_mask` only, the rest of the C struct is what stood on its stack
        after = LK.jpl_fault_action()
        @test (after.handler, after.flags, after.restorer) ==
            (now.handler, now.flags, now.restorer)
    end
end

@testset "S13EXITSEG: a process with the Java VM ends well while threads work" begin
    home = jpl_test_jdk("test_s13exitseg_jpl")
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4 --project=$(Base.active_project()) -e $_S13EXITSEG_CHILD`,
        "JAVA_HOME" => home, "LOGICKERNEL_TERM" => "reference",
        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
    )
    if Sys.islinux()
        for _ in 1:3
            out = IOBuffer()
            p, _ = lk_run_child("test_s13exitseg_jpl", cmd; stdout=out)
            @test String(take!(out)) == "vm 0 taken true\n"
            @test (p.exitcode, p.termsignal) == (0, 0)
        end
    end
end
