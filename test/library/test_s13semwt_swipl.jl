# ORIGINAL: upstream files added by S13SEMWT: packages/semweb bench.pl, rdf_pl.pl, rnd_test.pl, test_rdfa.pl and
# packages/RDF w3c_test.pl. (1) Every term of each file read by the kernel against swipl's read (test_s13semwt_*.out,
# swipl 10.1.13). (2) rnd_test.pl replays 400 actions recorded with seed 111; the resulting database is compared with
# swipl 10.1.12's (test_s13semwt_rnd.out). (3) test_rdfa.pl runs over four tests of our own, its W3C suite, SPARQL and
# URL cache being ClioPatria's and the network's (test_s13semwt_rdfa.out, swipl 10.1.12).
# NOT RUN on the kernel when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SEMWT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SEMWT_PACKAGES = normpath(joinpath(@__DIR__, "..", "..", "packages"))

"A fresh database with each of `files` loaded."
function _semwt_db(::Type{T}, files::String...) where {T}
    gd = LK.PL_global_data{T}()
    gd.halt_exit = false
    ld = LK.PL_local_data{T}(gd)
    for file in files
        st, ball = LK.load_file!(gd, ld, file)
        @test st === :ok && ball === nothing
    end
    return (gd, ld)
end

"Whether `name(args...)` has an answer in the module `user` of `ld`."
function _semwt_holds(ld, ::Type{T}, name::Symbol, args::T...)::Bool where {T}
    goal = LK.mk_expr(T, T[lk_sym(T, name), args...])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), goal])
    for _ in LK.query_answers(ld, q; limit=1)
        return true
    end
    return false
end

@testset "upstream semweb and RDF files read as swipl reads them [$(nameof(_SEMWT))]" begin
    T = _SEMWT
    for (pkg, name) in (
        ("semweb", "bench"),
        ("semweb", "rdf_pl"),
        ("semweb", "rnd_test"),
        ("semweb", "test_rdfa"),
        ("RDF", "w3c_test"),
    )
        mktempdir() do tmp
            _, ld = _semwt_db(T, joinpath(@__DIR__, "test_s13semwt_parse.pl"))
            src = joinpath(_SEMWT_PACKAGES, pkg, name * ".pl")
            out = joinpath(tmp, "terms.out")
            @test _semwt_holds(
                ld, T, :semwt_parse, lk_sym(T, Symbol(src)), lk_sym(T, Symbol(out))
            )
            want = readlines(joinpath(@__DIR__, "test_s13semwt_$name.out"))
            @test !isempty(want)
            @test readlines(out) == want
        end
    end
end

@testset "packages/semweb/rnd_test.pl, replayed actions [$(nameof(_SEMWT))]" begin
    T = _SEMWT
    mktempdir() do tmp
        cp(joinpath(@__DIR__, "test_s13semwt_rnd.reply"), joinpath(tmp, "rnd.reply"))
        # replay/1 opens 'rnd.reply' in the working directory
        cd(tmp) do
            _, ld = _semwt_db(
                T,
                joinpath(_SEMWT_PACKAGES, "semweb", "rnd_test.pl"),
                joinpath(@__DIR__, "test_s13semwt_rnd.pl"),
            )
            out = joinpath(tmp, "db.out")
            @test _semwt_holds(
                ld, T, :semwt_replay, LK.mk_gnd(T, 400), lk_sym(T, Symbol(out))
            )
            want = readlines(joinpath(@__DIR__, "test_s13semwt_rnd.out"))
            @test !isempty(want)
            @test readlines(out) == want
        end
    end
end

@testset "packages/semweb/test_rdfa.pl over local tests [$(nameof(_SEMWT))]" begin
    T = _SEMWT
    mktempdir() do tmp
        gd, ld = _semwt_db(T, joinpath(@__DIR__, "test_s13semwt_rdfa.pl"))
        lib = joinpath(@__DIR__, "test_s13semwt_rdfa")
        @test _semwt_holds(
            ld, T, :semwt_setup, lk_sym(T, Symbol(lib)), lk_sym(T, Symbol(tmp))
        )
        st, ball = LK.load_file!(
            gd, ld, joinpath(_SEMWT_PACKAGES, "semweb", "test_rdfa.pl")
        )
        @test st === :ok && ball === nothing
        out = joinpath(tmp, "results.out")
        @test _semwt_holds(ld, T, :semwt_results, lk_sym(T, Symbol(out)))
        @test readlines(out) ==
            readlines(joinpath(@__DIR__, "test_s13semwt_rdfa.out"))
    end
end
