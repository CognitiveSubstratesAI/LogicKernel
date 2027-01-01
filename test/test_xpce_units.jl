# ORIGINAL: the tests of test/xpce_units.jl — no swipl-devel counterpart. No term is built here, and no xpce starts.
# UPSTREAM'S OWN TESTS OF xpce load library(pce), which needs SDL3: the gate's workflows run on Ubuntu 24.04, which has no package of
# it, so there they are skipped. packages/xpce/test/test_upstream_*.jl run them; .github/workflows/xpce.yml does so with SDL3.
# not run in CI: packages/xpce/prolog/lib/test_pldoc_xpce.pl: missing library: libSDL3
# not run in CI: packages/xpce/test_xpce.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_chain_list.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_class_doc.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_class_template.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_class_variable.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_emacs_chrome_server.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_emacs_init.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_emacs_lsp.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_epilog_links.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_expand_file_name.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_figure_transform.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_filter_item.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_fragment_smp.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_goal_backtrace.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_graphics_state.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_lsp_offset.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_number_conversion.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_object_reference.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_pce_date.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_pce_format.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_pce_open.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_pending_exception.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_process_encoding.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_process_exit.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_regex.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_shadow.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_slice.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_socket.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_syntax_table.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_theme_file.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_tracepce.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_transform.pl: missing library: libSDL3
# not run in CI: packages/xpce/tests/test_type_syntax.pl: missing library: libSDL3

using Test, LogicKernel

module LKXpceUnits
using LogicKernel
include(joinpath(@__DIR__, "ci_slices.jl"))
include(joinpath(@__DIR__, "xpce_units.jl"))
end
const _XU = LKXpceUnits

@testset "every test file of packages/xpce is a unit, once" begin
    files = _XU.lk_xpce_files(@__DIR__)
    dir = joinpath(@__DIR__, "..", "packages", "xpce", "test")
    @test length(files) >= 205 && allunique(files) && issorted(files)
    @test all(f -> isfile(joinpath(@__DIR__, f)), files)
    tests = filter(f -> startswith(f, "test_") && endswith(f, ".jl"), readdir(dir))     # the .out files are swipl's answers
    @test Set(basename.(files)) == Set(filter(!_XU.lk_xpce_by_hand, tests))
    # by hand: every file of the S13XROWS rows but the first of its section (test/xpce_units.jl)
    byhand = filter(_XU.lk_xpce_by_hand, tests)
    @test length(byhand) == 15 && all(f -> occursin("s13xrows_", f), byhand)
    @test all(
        s -> "test_s13xrows_$(s)_1_swipl.jl" in basename.(files),
        ("reflect", "objects", "calls", "goals")
    )
    @test "../packages/xpce/test/test_interface.jl" in files
    @test _XU.lk_xpce_stem("../packages/xpce/test/test_self_boot.jl") == "self_boot"
end

@testset "what a file may be skipped for: SDL3 counts for upstream's tests and the rows" begin
    files = _XU.lk_xpce_files(@__DIR__)
    sdl = filter(f -> :libSDL3 in _XU.lk_xpce_libs(f), files)
    @test basename.(sdl) == [
        "test_s13xrows3.jl",
        "test_s13xrows_autoload.jl",
        "test_s13xrows_calls_1_swipl.jl",
        "test_s13xrows_goals_1_swipl.jl",
        "test_s13xrows_objects_1_swipl.jl",
        "test_s13xrows_reflect_1_swipl.jl",
        "test_upstream_emacs_lsp.jl",
        "test_upstream_epilog_links.jl",
        "test_upstream_libraries.jl",
        "test_upstream_processes.jl",
        "test_upstream_theme_file.jl",
        "test_upstream_values.jl"
    ]
    @test all(f -> issubset(_XU.LK_XPCE_LIBS, _XU.lk_xpce_libs(f)), files)
    @test all(l -> getglobal(LogicKernel.XPCE, l) isa String, _XU.lk_xpce_libs(sdl[end]))
end

@testset "each of Evidence's file groups gets a share, and the shares are about equal" begin
    files = _XU.lk_xpce_files(@__DIR__)
    costs = _XU.lk_unit_costs(joinpath(@__DIR__, "xpce_costs.tsv"))
    @test !isempty(costs) && issubset(keys(costs), files)       # a row names a real file
    g = _XU.lk_file_groups(files, 4, costs)
    @test Set(keys(g)) == Set(files)
    load = [sum(get(costs, f, 100.0) for f in files if g[f] == k) for k in 1:4]
    @test maximum(load) <= 1.05 * sum(load) / 4
end

@testset "the jobs of the second and third term type run them, every file once" begin
    files = _XU.lk_xpce_files(@__DIR__)
    costs = _XU.lk_unit_costs(joinpath(@__DIR__, "xpce_costs.tsv"))
    impls = ("reference", "alt", "alt_interned")
    terms = _XU.lk_xpce_terms(files, costs, impls)
    @test Set(keys(terms)) == Set(files) && Set(values(terms)) == Set(impls[2:3])
    slices = [
        _XU.lk_xpce_slice(files, terms, costs, t, k, 4) for t in impls for k in 1:4
    ]
    @test all(isempty, slices[1:4]) && all(!isempty, slices[5:12])
    @test sort!(reduce(vcat, slices)) == files
    load = [sum(get(costs, f, 100.0) for f in s) for s in slices[5:12]]
    @test maximum(load) <= 1.1 * sum(load) / 8
end

@testset "which runs have them: sliced by term type, with a unit list" begin
    wanted(only, out) = withenv(
        _XU.lk_xpce_wanted, "LOGICKERNEL_TERM_ONLY" => only,
        "LOGICKERNEL_UNITS_OUT" => out
    )
    @test wanted("reference", "units.tsv") && wanted("alt", "units.tsv")   # one list in every job
    @test !wanted("reference", nothing)         # the `analysis` job, a mutation target
    @test !wanted(nothing, "units.tsv")         # Pkg.test's groups
    @test !wanted(nothing, nothing) && !wanted("", "")
end

@testset "the watch of a file group leaves an xpce process to its own limit" begin
    own = Float64(_XU.LK_XPCE_LIMIT)
    @test all(l -> _XU.lk_xpce_watch_limit(l, 600.0) > own, _XU.lk_xpce_files(@__DIR__))
    @test _XU.lk_xpce_watch_limit(_XU.LK_XPCE_WARM, 600.0) > own
    @test _XU.lk_xpce_watch_limit(_XU.LK_XPCE_WARM, 9000.0) == 9000.0
    @test _XU.lk_xpce_watch_limit("test_xpce_units.jl", 600.0) == 600.0
    @test _XU.lk_xpce_watch_limit("", 600.0) == 600.0
    run_ = read(joinpath(@__DIR__, "runtests.jl"), String)
    @test occursin("lk_xpce_watch_limit(", run_)
    @test occursin("lk_note(LK_PROGRESS, \"start\", LK_XPCE_WARM)", run_)
end

@testset "a run: every file once, its status, its counts, its output, in order" begin
    notes = Tuple{Symbol, String}[]
    labels = ["test_$k.jl" for k in 1:9]
    r = _XU.lk_xpce_run(
        labels; procs=3, start=f -> push!(notes, (:start, f)),
        done=f -> push!(notes, (:done, f))
    ) do label, counts, log
        k = parse(Int, _XU.lk_xpce_stem(label))
        write(log, "output of $k")
        k == 4 || write(counts, "$k\t0\n" * (k == 5 ? "a set\nanother\n" : ""))
        k == 7 ? 1 : 0
    end
    @test [x.label for x in r] == labels
    @test [x.status for x in r] == [0, 0, 0, 0, 0, 0, 1, 0, 0]
    @test [x.text for x in r] == ["output of $k" for k in 1:9]
    @test r[4].counts === nothing                               # it wrote none: the caller fails it
    @test r[5].counts == (5, 0, ["a set", "another"]) && r[7].counts == (7, 0, String[])
    @test sort(notes) == sort([(s, l) for s in (:start, :done) for l in labels])
end

@testset "a process: its output, its status, and an end when it waits for ever" begin
    mktempdir() do d
        log = joinpath(d, "log")
        @test _XU.lk_xpce_status(`sh -c 'echo out; echo err >&2; exit 3'`, log) == 3
        @test read(log, String) == "out\nerr\n"
        @test _XU.lk_xpce_status(`sh -c 'exec tail -f /dev/null'`, log; limit=1) == 137
        @test occursin("ENDED after 1 s", read(log, String))
    end
end

@testset "the output of a failed file: whole, or its ends and what is left out" begin
    @test _XU.lk_xpce_excerpt("a\nb\n"; most=1) == "a\nb\n"
    @test _XU.lk_xpce_excerpt("a\nb\nc\nd\ne\n"; most=1) ==
        "a\n  ... 3 lines left out ...\ne"
    # a difference in the part left out is printed with its two answers, and nothing else of that part
    @test _XU.lk_xpce_excerpt("a\nb\nDIFF r\n  swipl 1\n  ours 2\nc\ne\n"; most=1) ==
        "a\n  ... 5 lines left out, of them: ...\nDIFF r\n  swipl 1\n  ours 2\ne"
end

@testset "the process of a file: no coverage, the driver that counts" begin
    @test "--code-coverage=none" in _XU.lk_xpce_julia().exec
    driver = joinpath(@__DIR__, "..", "packages", "xpce", "test", "on_package.jl")
    s = read(driver, String)
    @test occursin("LOGICKERNEL_XPCE_COUNTS", s) && occursin("LOGICKERNEL_XPCE_TEST", s)
    run_ = read(joinpath(@__DIR__, "runtests.jl"), String)
    @test occursin("NOT in this run", run_)                     # the runs without them say so
end

@testset "the job with the real libraries installs each of them, on the image that has them (.github/workflows/xpce.yml)" begin
    text = read(joinpath(@__DIR__, "..", ".github", "workflows", "xpce.yml"), String)
    code = join(filter(l -> !startswith(strip(l), "#"), split(text, '\n')), '\n')
    install = only(filter(contains("apt-get install"), split(code, '\n')))
    package = Dict(                                             # Ubuntu's package of each library
        :libSDL3 => "libsdl3-0", :libSDL3_image => "libsdl3-image0",
        :libcairo => "libcairo2",
        :libpango => "libpango-1.0-0", :libpangocairo => "libpangocairo-1.0-0"
    )
    needed = _XU.lk_xpce_libs("test_upstream_values.jl")
    @test Set(keys(package)) == Set(needed)
    @test all(l -> package[l] in split(install), needed)
    @test occursin("runs-on: ubuntu-26.04", code)
    @test occursin(r"(?m)^ +run: julia --project=\. test/xpce_real\.jl$", code)
    # the driver by SDL 2's name, the one the tests set themselves: SDL 3's own name would win over theirs
    @test occursin(r"(?m)^ +SDL_VIDEODRIVER: dummy$", code) &&
        !occursin("SDL_VIDEO_DRIVER", code)
end
