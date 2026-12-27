# ORIGINAL: upstream's own tests of packages/swipy (test_janus.pl, with its Python modules), the files byte for byte the
# pin's, run by test/library/pk_tests_runner.jl. Expected values: the ones in the upstream file.
# NOT RUN when written (edit-only, S13JANUS11): every expectation on the kernel is UNVERIFIED: gate decides.
# Needs libpython3.12.so.1.0. A file of its own: the `_swipl` module serves the first database that starts Python.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKJANUS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/swipy/test_janus.pl [$(nameof(_PKJANUS))]" begin
    # A database of its own for each term type, one Python for them all (upstream: one database a process). The modules that
    # janus_load made for an earlier database are still in Python and in janus' module cache, and py_module/2 brings that cache up
    # to date only for a module it has a py_dyn_module/2 fact of: the new database is told of them.
    mktempdir() do dir
        known = joinpath(dir, "known_modules.pl")
        write(
            known,
            """
:- use_module(library(janus)).
:- forall(( member(M, [load_test, load_test2]), py_call(sys:modules:'__contains__'(M), @true) ),
          asserta(janus:py_dyn_module(M, earlier_database))).
"""
        )
        pk_run_test_file(_PKJANUS, "swipy", "test_janus.pl", :test_janus; prelude=[known])
    end
end
