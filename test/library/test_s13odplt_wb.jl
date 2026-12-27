# ORIGINAL: S13ODPLT — `writeAtom` calls the `write` hook of a package's blob type (the type's `write` slot). The blob is
# rdf_db's snapshot: its hook's text, `<rdf-snapshot>(...)` (snapshot.c write_snapshot), is not the text of a blob
# whose type has no hook, `<#...>`.
# NOT RUN when written (edit-only): gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _ODPLT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "writeAtom calls a package blob's write hook [$(nameof(_ODPLT))]" begin
    gd = LK.PL_global_data{_ODPLT}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_ODPLT}(gd)
    mktempdir() do tmp
        file = joinpath(tmp, "s13odplt.pl")
        write(
            file,
            """
            :- use_module(library(semweb/rdf_db)).
            s13odplt_write(Format) :-
                rdf_snapshot(S),
                format(atom(A), Format, [S]),
                sub_atom(A, 0, _, _, '<rdf-snapshot>(').
            s13odplt_w :- s13odplt_write('~w').
            s13odplt_q :- s13odplt_write('~q').
            """,
        )
        st, ball = LK.load_file!(gd, ld, file)
        @test st === :ok && ball === nothing
        @test _pk_holds(ld, _ODPLT, lk_sym(_ODPLT, :s13odplt_w))
        @test _pk_holds(ld, _ODPLT, lk_sym(_ODPLT, :s13odplt_q))
    end
end
