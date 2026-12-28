# ORIGINAL: S13R1110E - the C stack of the first thread once the Java VM of library(jpl) runs in the process. The VM cuts that stack
# to `-Xss` and puts pages without access below it (packages/jpl/jpl_jvm.jl, difference (7)); the recursion of cs_deep then ended the process.
# A test of the kernel's own, without a file in swipl-devel. The answer resource_error(c_stack) of the row is swipl's
# (test/library/test_s13cstack_swipl.out).
# The part with the VM needs a JDK: without one it FAILS with the name of what is missing, as test_s13jplp12_jpl.jl.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "library", "pk_tests_runner.jl"))
include(joinpath(@__DIR__, "..", "library", "jpl_test_classes.jl"))
const _R10E = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _R10E_PL = """
:- use_module(library(jpl)).
t_vm :- jpl_call('org.jpl7.fli.Prolog', get_syntax, [], S), S == 203.
p(0) :- !.
p(N) :- N1 is N-1, sig_atomic(p(N1)).
low(N) :- catch(( p(N), R = ok ), error(E, _), R = E), R == resource_error(c_stack).
t_low :- low(1000000), low(1000000), p(5).
"""

"The bytes between this frame and the low end of the thread's stack as the C library finds it now."
_r10e_truth()::Int = Int(LK._cstack_local_address()) - Int(LK._pthread_stack()[1])

@testset "S13R1110E: a noted low end of the stack counts [$(nameof(_R10E))]" begin
    gd = LK.PL_global_data{_R10E}()
    ld = LK.PL_local_data{_R10E}(gd)
    # in a task: its stack is its own, so the note is made by hand and goes with the task
    fetch(
        Threads.@spawn begin
            LK._note_c_stack_floor!()
            @test LK._c_stack_floor() == 0                  # the thread's stack does not hold this frame
            room = LK._task_stack_room()
            @test room > 2 * LK.C_STACK_RESERVE
            here = UInt(LK._cstack_local_address())
            task_local_storage(LK._C_STACK_FLOOR_KEY, here - UInt(LK.C_STACK_RESERVE))
            @test LK._task_stack_room() <= LK.C_STACK_RESERVE
            @test LK.stack_avail(ld) == 0
            @test !LK.require_c_stack(ld, LK.C_STACK_MIN)
            @test ld.exception_term != 0
            task_local_storage(LK._C_STACK_FLOOR_KEY, here + UInt(4096))   # below the noted end already: no room, no wrap
            @test LK._task_stack_room() == 0
        end
    )
end

@testset "S13R1110E: the option of the Java VM (difference (7))" begin
    xss = LK.jpl_stack_option()
    @test 1280 <= parse(Int, match(r"^-Xss(\d+)k$", xss)[1]) <= 8192
    @test LK.fix_thread_stack(["-Xrs"], xss) == ["-Xrs", xss]
    @test LK.fix_thread_stack(["-Xss2m"], xss) == ["-Xss2m"]
end

@testset "S13R1110E: a deep recursion after the Java VM started [$(nameof(_R10E))]" begin
    home = jpl_test_jdk("test_s13r1110e_jpl")
    room = Int(LK._task_stack_room())
    mktempdir() do dir
        withenv("JAVA_HOME" => home, "CLASSPATH" => jpl_test_classpath(home)) do
            path = joinpath(dir, "r1110e.pl")
            write(path, _R10E_PL)
            gd = LK.PL_global_data{_R10E}()
            gd.halt_exit = false
            ld = LK.PL_local_data{_R10E}(gd)
            st, ball = LK.load_file!(gd, ld, path)
            @test st === :ok && ball === nothing
            @test _pk_holds(ld, _R10E, lk_sym(_R10E, :t_vm))
            @static if Sys.islinux()
                # (false: the file runs in a task with a stack of its own)
                if 0 <= _r10e_truth() < Int(LK._pthread_stack()[2])
                    @test Int(LK._task_stack_room()) <= _r10e_truth()
                end
            end
            @test Int(LK._task_stack_room()) > room - 1024 * 1024      # the VM leaves the stack its size
            @test _pk_holds(ld, _R10E, lk_sym(_R10E, :t_low))
        end
    end
end
