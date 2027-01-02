# ORIGINAL: the autoload indexes of the home tree beside swipl's (S13INDEX) — no swipl-devel counterpart.
# test/library/test_s13index_swipl.jl — every INDEX.pl of a home tree built by tools/build_home.jl holds the names and arities (with
# module and file) of the INDEX.pl swipl 11.1.0 (af9e2e7e) installs, and the autoloader answers as swipl's. The expected lines,
# test_s13index_swipl.out, are printed by swipl over its own installation (test_s13index_swipl.pl main/0).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "..", "tools", "build_home.jl"))
const _IDX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _IDX_PL = joinpath(@__DIR__, "test_s13index_swipl.pl")
const _IDX_OUT = joinpath(@__DIR__, "test_s13index_swipl.out")
const _IDX_NROWS = 20

# Two known differences from the reference installation, both of the installation and not of the index maker.
# It was built without documentation, so it has no library(help); upstream's default is INSTALL_DOCUMENTATION=ON
# (src/CMakeLists.txt:178-180). server_health/1 is of a GPL file this repository does not hold: tools/build_home.jl --upstream adds it.
const _IDX_HELP = [
    "INDEX.pl\t$spec prolog_help help" for spec in (
        "apropos/1", "apropos/2", "help/0", "help/1", "help_apropos/4", "help_text/2"
    )
]
# Lines upstream's index got after 11.1.0 with changes this tree holds (swipl 11.1.3 has them), each with its commit.
const _IDX_LATER = [
    "INDEX.pl\t(:)/2 pio pio",                  # swipl-devel 5e1598561: a library that re-exports says so
    "INDEX.pl\tsafe_goal/2 sandbox sandbox"      # swipl-devel 78a57d791
]
const _IDX_GPL = "ext/http/http/INDEX.pl\tserver_health/1 http_server_health http_server_health"

# The packages the reference installation was built without (their C libraries): it has no index of them to compare with. Theirs
# are written by tools/gen_package_index.sh like the others.
const _IDX_NOT_BUILT = [
    "ext/$p/INDEX.pl" for
    p in ("bdb", "graphviz", "jpl", "libedit", "odbc", "pcre", "utf8proc")
]

# Known difference from swipl: library/ext/pldoc/pldoc is a link to the whole of packages/pldoc (tools/build_home.jl), so the index of pldoc is seen a
# second time through it; swipl has none there. No autoload directory: the autoloader does not read it.
const _IDX_SEEN_TWICE = "ext/pldoc/pldoc/INDEX.pl"

"The last argument of each answer of `user:goal`, as text."
function _idx_answers(ld, ::Type{T}, goal::T, arg::Int)::Vector{String} where {T}
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), goal])
    return String[
        LK.sym_text(LK.child(LK.child(a, 3), arg)) for a in LK.query_answers(ld, q)
    ]
end

"The files named INDEX.pl below `home/library`, links followed, as paths from library/."
function _idx_files(home::String)::Vector{String}
    library = joinpath(home, "library")
    found = String[]
    for (d, _, files) in walkdir(library; follow_symlinks=true)
        "INDEX.pl" in files &&
            push!(found, replace(relpath(joinpath(d, "INDEX.pl"), library), '\\' => '/'))
    end
    return sort!(found)
end

@testset "S13INDEX: the autoload indexes are swipl's [$(nameof(_IDX))]" begin
    want = readlines(_IDX_OUT)
    lines = filter(contains('\t'), want)
    rows = filter(!contains('\t'), want)
    # non-vacuity: the reference's entries and every row
    @test length(lines) > 2400
    @test length(rows) == _IDX_NROWS
    gd = LK.PL_global_data{_IDX}()
    ld = LK.PL_local_data{_IDX}(gd)
    st, ball = LK.load_file!(gd, ld, _IDX_PL)
    @test st === :ok && ball === nothing

    mktempdir() do tmp
        home = build_home(joinpath(tmp, "home"); doc=joinpath(tmp, "none"))
        # the autoloader reads the indexes of the tree built here, not of a tree built earlier in the package directory
        LK.setPrologFlag(gd, "home", LK.FT_ATOM | LK.FF_READONLY, home)
        var = lk_var(_IDX, UInt64(1))
        rels = _idx_answers(
            ld, _IDX, LK.mk_expr(_IDX, _IDX[lk_sym(_IDX, :index_rel), var]), 2
        )
        # an index where swipl has one, and nowhere else
        files = _idx_files(home)
        wanted = sort!(vcat(rels, _IDX_NOT_BUILT, _IDX_SEEN_TWICE))
        for file in setdiff(files, wanted)
            println(stderr, "  index only here:  ", file)
        end
        for file in setdiff(wanted, files)
            println(stderr, "  index only wanted: ", file)
        end
        @test files == wanted

        got = String[]
        for rel in rels
            path = joinpath(home, "library", rel)
            goal = LK.mk_expr(
                _IDX, _IDX[lk_sym(_IDX, :index_line), lk_sym(_IDX, Symbol(path)), var]
            )
            append!(got, rel * "\t" .* _idx_answers(ld, _IDX, goal, 3))
        end
        # sorted, not as sets: an index may hold a line twice
        expected = sort!(filter(!=(_IDX_GPL), vcat(lines, _IDX_HELP, _IDX_LATER)))
        sort!(got)
        for line in setdiff(got, expected)
            println(stderr, "  only here:  ", line)
        end
        for line in setdiff(expected, got)
            println(stderr, "  only swipl: ", line)
        end
        @test got == expected

        @testset "the autoloader's answers" begin
            got = String[]
            for i in 1:_IDX_NROWS
                name = "t" * lpad(i, 2, '0')
                goal = LK.mk_expr(
                    _IDX,
                    _IDX[
                        lk_sym(_IDX, :t), lk_sym(_IDX, Symbol(name)),
                        lk_var(_IDX, UInt64(1))
                    ]
                )
                answers = _idx_answers(ld, _IDX, goal, 3)
                isempty(answers) && push!(answers, "NOROW")
                append!(got, name * " " .* answers)
            end
            for (g, w) in zip(got, rows)
                g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
            end
            @test got == rows
        end
    end
end

@testset "S13INDEX: a Windows tree has dde.pl and progman.pl and their index lines" begin
    mktempdir() do tmp
        home = joinpath(tmp, "home")
        build() = build_home(home; doc=joinpath(tmp, "none"), windows=true)
        build()
        library = joinpath(home, "library")
        index = joinpath(library, "INDEX.pl")
        @test islink(joinpath(library, "dde.pl")) && islink(joinpath(library, "progman.pl"))
        @test !ispath(joinpath(library, "dom.pl")) && !ispath(joinpath(library, "wasm.pl"))
        # written, not linked: nothing went through a link into vendor/
        @test isfile(index) && !islink(index)
        lines = readlines(index)
        @test "index(dde_request(?,?,?), win_dde, dde)." in lines
        @test "index(progman_setup, progman, progman)." in lines
        vendored = readlines(joinpath(_BH_VENDOR, "library", "INDEX.pl"))
        @test lines[1:length(vendored)] == vendored
        @test length(lines) == length(vendored) + 14
        build()                                        # a second build keeps the written file
        @test readlines(index) == lines
    end
end
