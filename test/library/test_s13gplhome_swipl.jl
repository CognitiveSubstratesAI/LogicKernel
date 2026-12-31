# ORIGINAL: the GPL libraries of packages/clpqr and packages/http (not in this repository) from a checkout of swipl-devel, through
# tools/build_home.jl --upstream (S13GPLHOME)
# test/library/test_s13gplhome_swipl.jl — upstream's test_clpq.pl and test_clpr.pl, and one program (test_s13gplhome_swipl.pl: rows
# t(Name, Line)) whose lines are compared with test_s13gplhome_swipl.out, written by swipl 11.1.0 (af9e2e7e) with its own packages.
# Skipped, with the reason, where LOGICKERNEL_UPSTREAM_SWIPL_DEVEL names no checkout of swipl-devel with these files.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
include(joinpath(@__DIR__, "..", "..", "tools", "build_home.jl"))
const _GPH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _GPH_PL = joinpath(@__DIR__, "test_s13gplhome_swipl.pl")
const _GPH_OUT = joinpath(@__DIR__, "test_s13gplhome_swipl.out")
const _GPH_NROWS = 30
const _GPH_UPSTREAM = get(ENV, "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL", "")

"Why the files cannot be had from `upstream`; empty when they can."
function _gph_missing(upstream::String)::String
    isempty(upstream) &&
        return "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL names no checkout of swipl-devel"
    gone = [p for (_, p) in _bh_gpl_rows() if !isfile(joinpath(upstream, p))]
    return if isempty(gone)
        ""
    else
        "$upstream has no $(first(gone)) ($(length(gone)) files: submodules not checked out)"
    end
end

"A file that makes the libraries of the home tree `home` that hold the GPL files searched."
function _gph_prelude(dir::String, home::String)::String
    path = joinpath(dir, "gpl_libraries.pl")
    write(
        path,
        ":- multifile user:file_search_path/2.\n" *
        join(
            "user:file_search_path(library, '$(joinpath(home, "library", "ext", p))').\n"
            for
            p in ("clpqr", "http")
        )
    )
    return path
end

"The kernel's lines `NAME ANSWER` of the rows of the program."
function _gph_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_GPH_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"What the option does to a home tree, on a copy of the files in `dir` (nothing of them stays)."
function _gph_tree_tests(dir::String)::Nothing
    copy_ = joinpath(dir, "checkout")
    for (_, p) in _bh_gpl_rows()
        mkpath(dirname(joinpath(copy_, p)))
        cp(joinpath(_GPH_UPSTREAM, p), joinpath(copy_, p))
    end
    home = joinpath(dir, "tree")
    build(; from="") = build_home(home; gpl_from=from, doc=joinpath(dir, "none"))
    clpqr = joinpath(home, "library", "ext", "clpqr")
    http = joinpath(home, "library", "ext", "http", "http")
    index = joinpath(http, "INDEX.pl")
    @testset "the tree with and without --upstream" begin
        build()
        @test islink(clpqr) && islink(http) && !isfile(joinpath(clpqr, "clpq.pl"))
        @test !occursin("server_health", read(index, String))
        build(; from=copy_)
        @test !islink(clpqr) && !islink(http)
        @test all(
            isfile(_bh_gpl_dest(home, p)) && islink(_bh_gpl_dest(home, p)) for
            (_, p) in _bh_gpl_rows()
        )
        @test occursin(_BH_HEALTH_AFTER * _BH_HEALTH_INDEX, read(index, String))
        build()                                             # a later build keeps the links the tree has
        @test isfile(joinpath(clpqr, "clpq.pl")) &&
            occursin("server_health", read(index, String))
        rm(copy_; recursive=true)                           # and drops them once their files are gone
        build()
        @test islink(clpqr) && islink(http)
        @test !occursin("server_health", read(index, String))
    end
    @testset "a file that is not the listed one is refused before anything changes" begin
        for (_, p) in _bh_gpl_rows()
            mkpath(dirname(joinpath(copy_, p)))
            cp(joinpath(_GPH_UPSTREAM, p), joinpath(copy_, p))
        end
        open(
            io -> println(io, "% changed"),
            joinpath(copy_, "packages", "clpqr", "clpr.pl"),
            "a"
        )
        @test_throws ErrorException build(; from=copy_)
        @test islink(clpqr)
        rm(joinpath(copy_, "packages", "clpqr", "clpr.pl"))
        @test_throws ErrorException build(; from=copy_)
        @test islink(clpqr)
        @test_throws ErrorException _bh_main(["--upstream=", home])
        @test_throws ErrorException _bh_main(["--upstrem=$copy_", home])
    end
    return nothing
end

@testset "the .out answers every row" begin
    want = readlines(_GPH_OUT)
    @test length(want) == _GPH_NROWS
    @test count(contains(" yes("), want) == 27 && count(endswith(" no []"), want) == 2
    @test count(contains(" ex("), want) == 1
end

@testset "the GPL libraries from an upstream checkout [$(nameof(_GPH))]" begin
    why = _gph_missing(_GPH_UPSTREAM)
    if !isempty(why)
        @info "test_s13gplhome_swipl SKIPPED: $why"
        @test_skip isempty(why)
    else
        mktempdir() do tmp
            _gph_tree_tests(tmp)
            home = build_home(
                joinpath(tmp, "home"); gpl_from=_GPH_UPSTREAM, doc=joinpath(tmp, "none")
            )
            prelude = _gph_prelude(tmp, home)
            @testset "upstream's $file" for (file, name) in (
                ("test_clpq.pl", :test_clpq), ("test_clpr.pl", :test_clpr)
            )
                pk_run_test_file(_GPH, "clpqr", file, name; prelude=[prelude])
            end
            @testset "the program's rows == swipl's" begin
                cd(tmp) do
                    gd = LK.PL_global_data{_GPH}()
                    ld = LK.PL_local_data{_GPH}(gd)
                    for f in (prelude, _GPH_PL)
                        st, ball = LK.load_file!(gd, ld, f)
                        @test st === :ok && ball === nothing
                    end
                    got = _gph_kernel(_GPH, ld)
                    want = readlines(_GPH_OUT)
                    for (g, w) in zip(got, want)
                        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
                    end
                    @test got == want
                end
            end
        end
    end
end
