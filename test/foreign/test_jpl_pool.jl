# ORIGINAL: tests of packages/jpl/jpl_pool.jl and PL_create_engine; no swipl-devel counterpart (test_jpl.pl needs a
# JVM and comes last). The expected values of all three groups come from the C (jpl.c 4591-4960, pl-thread.c
# 7118-7131); that '[]' is not [] in the default mode also from swipl (`[] == '[]'` fails).
# NOT RUN when written (edit-only): test_jpl_pool has no verdict.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _JPPLK = LogicKernel
const _JPPT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _jpp_env(::Type{T}) where {T}
    gd = _JPPLK.PL_global_data{T}()
    ld = _JPPLK.PL_local_data{T}(gd)
    ld.GD = gd
    _JPPLK.TLD_set_LD(nothing)      # the constructor made this task the main thread; the rows attach it to an engine of its own
    return gd, ld
end

function _jpp_clean(f)
    _JPPLK.TLD_set_LD(nothing)
    try
        return f()
    finally
        _JPPLK.TLD_set_LD(nothing)
    end
end

_jpp_ctx(::Type{T}) where {T} = _JPPLK.foreign_context{T}(0, UInt(0), nothing)

# the list of the atoms `opts`, with the tail `tail` (`nothing` for [])
function _jpp_list(ld, opts::Vector{String}, tail::Union{Nothing, String}=nothing)
    l = _JPPLK.PL_new_term_ref(ld)
    if tail === nothing
        _JPPLK.PL_put_nil(ld, l)
    else
        _JPPLK.PL_put_atom_chars(ld, l, codeunits(tail))
    end
    for o in reverse(opts)
        h = _JPPLK.PL_new_term_ref(ld)
        _JPPLK.PL_put_atom_chars(ld, h, codeunits(o))
        _JPPLK.PL_cons_list(ld, l, h, l)
    end
    return l
end

# the atoms of the proper list `l`
function _jpp_atoms(ld, l)::Vector{String}
    out = String[]
    head = _JPPLK.PL_new_term_ref(ld)
    tail = _JPPLK.PL_copy_term_ref(ld, l)
    while _JPPLK.PL_get_list(ld, tail, head, tail)
        push!(out, String(copy(_JPPLK.PL_get_atom_chars(ld, head))))
    end
    @test _JPPLK.PL_get_nil(ld, tail)
    return out
end

@testset "test_jpl_pool: engines" begin
    T = _JPPT
    _jpp_clean() do
        gd, ld = _jpp_env(T)
        jpl = gd.jpl
        @test _JPPLK.PL_thread_attach_engine(ld) >= 0
        main = _JPPLK.PL_current_engine()

        @test _JPPLK.create_pool_engines(jpl) == 0
        @test length(jpl.engines) == 10
        @test jpl.engines_allocated == 10
        @test jpl.engines[1] === main
        @test count(!isnothing, jpl.engines) == 1
        @test _JPPLK.current_pool_engine(jpl) == 0
        @test _JPPLK.pool_engine_id(jpl, nothing) == -1
        @test _JPPLK.pool_engine_id(jpl, ld) == -1

        # a new engine leaves the caller where it was
        e = _JPPLK.PL_create_engine(main)
        @test e !== nothing && e !== main
        @test _JPPLK.PL_current_engine() === main
        @test !e.thread_info.has_tid

        # the current engine is the one the caller can set
        @test _JPPLK._attach_a_pool_engine(jpl) === main

        # a task with no engine: the first entry is in use, the second is made, then the third
        for i in (1, 2)
            got, id, cur = fetch(
                Threads.@spawn begin
                    x = _JPPLK._attach_a_pool_engine(jpl)
                    (x, _JPPLK.current_pool_engine(jpl), _JPPLK.PL_current_engine())
                end
            )
            @test got === jpl.engines[i + 1]
            @test got !== main
            @test cur === got
            @test id == i
        end

        # the natives that need no JNI call, JPL taken as initialised
        jpl.jpl_status = _JPPLK.JPL_INIT_OK
        @test _JPPLK.Java_org_jpl7_fli_Prolog_thread_1self(jpl, C_NULL, C_NULL) ==
            _JPPLK.PL_thread_self()
        @test _JPPLK.Java_org_jpl7_fli_Prolog_release_1pool_1engine(jpl, C_NULL, C_NULL) ==
            0
        @test _JPPLK.PL_current_engine() === main
        rc, after = fetch(
            Threads.@spawn begin
                _JPPLK._attach_a_pool_engine(jpl)
                r = _JPPLK.Java_org_jpl7_fli_Prolog_release_1pool_1engine(
                    jpl, C_NULL, C_NULL
                )
                (r, _JPPLK.PL_current_engine())
            end
        )
        @test rc == 3
        @test after === nothing
        @test !jpl.engines[4].thread_info.has_tid
    end
end

@testset "test_jpl_pool: JVM options" begin
    T = _JPPT
    _jpp_clean() do
        gd, ld = _jpp_env(T)
        jpl = gd.jpl
        ctx = _jpp_ctx(T)
        get_default() = begin
            t = _JPPLK.PL_new_term_ref(ld)
            if _JPPLK.jni_get_default_jvm_opts_plc(ld, t, 1, ctx) == _JPPLK.FTRUE
                _jpp_atoms(ld, t)
            else
                nothing
            end
        end
        get_actual() = begin
            t = _JPPLK.PL_new_term_ref(ld)
            if _JPPLK.jni_get_actual_jvm_opts_plc(ld, t, 1, ctx) == _JPPLK.FTRUE
                _jpp_atoms(ld, t)
            else
                nothing
            end
        end
        set(n, l) = begin
            t = _JPPLK.PL_new_term_ref(ld)
            a = _JPPLK.PL_new_term_ref(ld)                  # a is t + 1
            if n === nothing
                _JPPLK.PL_put_atom_chars(ld, t, codeunits("x"))
            else
                _JPPLK.PL_put_integer(ld, t, n)
            end
            _JPPLK.PL_put_term(ld, a, l)
            _JPPLK.jni_set_default_jvm_opts_plc(ld, t, 2, ctx)
        end

        @test get_default() == ["-Xrs"]
        @test get_actual() === nothing
        @test set(2, _jpp_list(ld, ["-Xss1m", "-Xmx2g"])) == _JPPLK.FTRUE
        @test get_default() == ["-Xss1m", "-Xmx2g"]
        @test set(nothing, _jpp_list(ld, ["-a"])) == _JPPLK.FFALSE
        @test get_default() == ["-Xss1m", "-Xmx2g"]
        @test set(1, _jpp_list(ld, ["-a"], "x")) == _JPPLK.FFALSE

        jpl.jvm_aia = ["-Xint"]                             # the JVM is started
        @test set(1, _jpp_list(ld, ["-a"])) == _JPPLK.FFALSE
        @test get_default() === nothing
        @test get_actual() == ["-Xint"]
    end
end

@testset "test_jpl_pool: jpl_get_syntax" begin
    T = _JPPT
    _jpp_clean() do
        gd, ld = _jpp_env(T)
        jpl = gd.jpl
        jpl.jpl_status = _JPPLK.JPL_INIT_OK
        @test _JPPLK.jpl_get_syntax(jpl, ld, C_NULL) == _JPPLK.JPL_SYNTAX_MODERN
        jpl.jpl_syntax = _JPPLK.JPL_SYNTAX_TRADITIONAL       # found once
        @test _JPPLK.jpl_get_syntax(jpl, ld, C_NULL) == _JPPLK.JPL_SYNTAX_TRADITIONAL
    end
end
