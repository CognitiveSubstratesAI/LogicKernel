# ORIGINAL: S13X02's test of packages/xpce/src/ker/thread.jl. Expected values are worked out from ker/thread.c and
# initAnswerStack() of ker/gc.c at 8d0882112972. Needs h/, ker/thread.jl and ker/gc.jl; no boot, no terms.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

@testset "the data of a new thread" begin
    td = fetch(Threads.@spawn X.TheThreadData())
    @test td.current_goal === nothing
    @test td.var_environment === nothing
    @test td.binding === nothing
    @test td.max_goal_depth == X.NO_MAX_GOAL_DEPTH
    @test td.service_mode == X.PCE_EXEC_USER
    @test td.answer_stack === td.answer_stack_base_cell
    @test td.answer_stack.index == 1
    @test td.answer_stack.value === nothing
    @test td.answer_stack.next === nothing
    @test td.answer_stack.above === nothing
    @test td.answer_high == 1
    @test td.answer_table.size == 0
    @test td.answer_table.count == 0
end

@testset "one set of data per thread, until it is destroyed" begin
    td = X.TheThreadData()
    @test X.TheThreadData() === td
    @test fetch(Threads.@spawn X.TheThreadData()) !== td

    X.destroyPceThreadData()
    @test !haskey(task_local_storage(), X.pce_thread_data)
    X.destroyPceThreadData()                    # nothing to destroy
    @test !haskey(task_local_storage(), X.pce_thread_data)
    @test X.TheThreadData() !== td
end
