# ORIGINAL: white-box tests of jpl.c `java_thread_done` as packages/jpl/jpl_fli.jl has it; no swipl-devel counterpart
# (test_jpl.pl needs a JVM). Term-free: no term is built. Expected text: jpl.c 3658-3664.
# NOT RUN when written (edit-only): test_s13jplx_jpl has no verdict.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))
const _JX = LogicKernel

const _jx_warning = "Warning: Java thread used Prolog.create_engine() but\nWarning: did not call Prolog.destroy_engine()\n"

_jx_ld() = _JX.PL_local_data{_R}(_JX.PL_global_data{_R}())

@testset "test_s13jplx_jpl: java_thread_done warns for an engine that was not destroyed" begin
    io = IOBuffer()
    @test _JX.java_thread_done(nothing, io) === nothing
    @test isempty(take!(io))
    @test _JX.java_thread_done(_jx_ld(), io) === nothing
    @test String(take!(io)) == _jx_warning
end

@testset "test_s13jplx_jpl: the thread key's destructor" begin
    io = IOBuffer()
    value = _JX.jpl_key_value(_jx_ld())
    _JX.jpl_key_destructor(value, io)
    @test String(take!(io)) == _jx_warning
    value.e = nothing                       # destroy_engine()
    _JX.jpl_key_destructor(value, io)
    @test isempty(take!(io))
    value.e = _jx_ld()
    old = _JX.jpl_key_exiting[]
    _JX.jpl_key_exiting[] = true            # at process exit upstream runs no destructor
    try
        _JX.jpl_key_destructor(value, io)
        @test isempty(take!(io))
    finally
        _JX.jpl_key_exiting[] = old
        value.e = nothing                   # no warning when `value` is collected
    end
end
