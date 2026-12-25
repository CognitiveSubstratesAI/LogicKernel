# ORIGINAL: packages/jpl wired up (S13JPLP12): the static extension, the route of `load_foreign_library(foreign(libjpl))`,
# the JDK probe, and one call from Java into a registered native. No swipl-devel counterpart (test_jpl.pl needs upstream's
# own test classes); expected values: jpl.c @ f225c2a78bc6 (`jpl_get_syntax`, JPL_SYNTAX_MODERN 203; `install`).
# Pins the difference "RegisterNatives with @cfunction in place of exported symbols" (docs/divergence_audit.md).
# The last testset needs a JDK: without one it FAILS with the name of what is missing, it is never passed over.
# NOT RUN when written (edit-only): no verdict.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "library", "pk_tests_runner.jl"))
include(joinpath(@__DIR__, "..", "library", "jpl_test_classes.jl"))
const _JPLP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# `shlib:`: jpl.pl loads with library(shlib), whose table holds the entry (shlib.pl:498). In a kernel with static extensions `user` sees
# the system predicate of the same name (boot/syspred.pl:584) first, over the table of use_foreign_library/1.
const _JPLP_PL = """
:- use_module(library(jpl)).
t_loaded :-
    current_predicate(jpl:jni_func/2), current_predicate(jpl:jni_void/5),
    current_predicate(jpl:jni_get_default_jvm_opts/1), current_predicate(jpl:jpl_c_lib_version/4),
    shlib:current_foreign_library(foreign(libjpl), Public), Public = [_|_].
t_extension :-
    '\$activate_static_extension'(jpl), current_predicate(jni_ensure_jvm/0).
t_syntax :- jpl_call('org.jpl7.fli.Prolog', get_syntax, [], S), S == 203.
t_thread :- jpl_call('org.jpl7.fli.Prolog', thread_self, [], N), integer(N), N >= 0.
"""

"Load the goals above in a fresh database, `CLASSPATH` naming `jar`, and call `f(ld)`."
function _jplp_with(f, ::Type{T}, dir::String, jar::String) where {T}
    path = joinpath(dir, "jplp12.pl")
    write(path, _JPLP_PL)
    withenv("CLASSPATH" => jar) do
        gd = LK.PL_global_data{T}()
        gd.halt_exit = false
        ld = LK.PL_local_data{T}(gd)
        st, ball = LK.load_file!(gd, ld, path)
        @test st === :ok && ball === nothing
        f(ld)
    end
    return nothing
end

@testset "test_s13jplp12_jpl: the JDK probe [$(nameof(_JPLP))]" begin
    mktempdir() do dir
        home = mkpath(joinpath(dir, "jdk"))
        java = joinpath(mkpath(joinpath(home, "bin")), "java")
        touch(java)
        @test LK.jpl_java_home_of(nothing) === nothing
        @test LK.jpl_java_home_of(java) == realpath(home)
        @test LK.jpl_probe_jdk(nothing, nothing) ==
            (nothing, "a JDK (JAVA_HOME or java on PATH)")
        @test LK.jpl_probe_jdk(home, nothing) == (nothing, "include/jni.h")
        touch(joinpath(mkpath(joinpath(home, "include")), "jni.h"))
        @test LK.jpl_probe_jdk(nothing, java) == (nothing, "lib/server/libjvm.so")
        touch(joinpath(mkpath(joinpath(home, "lib", "server")), "libjvm.so"))
        @test LK.jpl_probe_jdk(nothing, java) == (realpath(home), "")
        @test LK.jpl_probe_jdk(home, nothing) == (home, "")
        @test LK.jpl_probe_jdk(joinpath(dir, "absent"), java) == (realpath(home), "")
    end
end

@testset "test_s13jplp12_jpl: library(jpl) finds the ported libjpl [$(nameof(_JPLP))]" begin
    mktempdir() do dir
        # nothing opens the jar here: jpl.pl `add_jpl_to_classpath/0` reads the name of the CLASSPATH entry only
        _jplp_with(_JPLP, dir, joinpath(dir, "jpl.jar")) do ld
            @test _pk_holds(ld, _JPLP, lk_sym(_JPLP, :t_loaded))
            @test _pk_holds(ld, _JPLP, lk_sym(_JPLP, :t_extension))
        end
    end
end

@testset "test_s13jplp12_jpl: Java calls a registered native [$(nameof(_JPLP))]" begin
    home = jpl_test_jdk("test_s13jplp12_jpl")
    mktempdir() do dir
        classpath = jpl_test_classpath(home)
        withenv("JAVA_HOME" => home) do
            _jplp_with(_JPLP, dir, classpath) do ld
                @test _pk_holds(ld, _JPLP, lk_sym(_JPLP, :t_syntax))
                @test _pk_holds(ld, _JPLP, lk_sym(_JPLP, :t_thread))
            end
        end
    end
end
