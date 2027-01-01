# ORIGINAL: no swipl-devel counterpart. Runs upstream's own tests of xpce, unchanged (packages/xpce/tests/*.pl and test_xpce.pl, byte for byte those
# of packages-xpce 5d3ebfc0075c), the way upstream's build does (CMakeLists.txt, tests/CMakeLists.txt): SDL's `dummy` driver stands for a display, no
# Defaults file is read (-Dxpce_defaults=none), the file is loaded and the predicate it exports under its own name is called. That one
# calls run_tests/1 and so fails when a test fails. Included by test_upstream_*.jl.
#
# One database a process: xpce starts once, so the files of one test_upstream_*.jl share it, as they would share one swipl.
using Test, LogicKernel

const LK = LogicKernel
const UP_KERNEL_TESTS = joinpath(@__DIR__, "..", "..", "..", "test")
include(joinpath(UP_KERNEL_TESTS, "term_under_test.jl"))
include(joinpath(UP_KERNEL_TESTS, "library", "pk_tests_runner.jl"))     # _pk_holds, pk_enough_threads
const UP_T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const UP_XPCE = normpath(joinpath(@__DIR__, ".."))

"The Prolog half: the flags of upstream's build, library(pce)'s place (as boot/build_home.pl's add_package(xpce, ...)), and a count of units."
const UP_DRIVER = """
:- create_prolog_flag(xpce_defaults, none, []).
:- use_module(library(plunit)).
:- use_module(swi('xpce/prolog/swipl-rc')).
:- dynamic up_units/1.
up_count(N) :- findall(U, plunit:current_test_unit(U, _), Us), length(Us, N).
up_mark :- retractall(up_units(_)), up_count(N), assertz(up_units(N)).
% the file loaded since up_mark/0 declares at least one unit: a run of nothing does not count.
up_new_units :- up_units(N0), up_count(N), N > N0.
up_has_pce :- use_module(library(pce)), current_prolog_flag(xpce, true).
"""

"The system libraries library(pce) cannot be loaded without (interface.jl `pl2xpce_libraries`) that are not on this system."
function up_missing()::Vector{String}
    X = LK.XPCE
    return String[
        l for l in (X.libSDL3, X.libSDL3_image, X.libcairo, X.libpango, X.libpangocairo) if
        LK.PL_dlopen(l, LK.RTLD_NOW) == C_NULL
    ]
end

"Make `dir` the working directory of Prolog (and so of the process) while `f` runs."
function up_in_directory(f, ld, dir::String)::Nothing
    here = pwd()
    goto(d) = _pk_holds(
        ld,
        UP_T,
        LK.mk_expr(
            UP_T,
            UP_T[
                lk_sym(UP_T, :working_directory),
                lk_var(UP_T, UInt64(1)),
                lk_sym(UP_T, Symbol(d))
            ]
        )
    )
    @test goto(dir)
    try
        f()
    finally
        @test goto(here)
    end
    return nothing
end

"Load `file` (relative to packages/xpce) and call `name/0` in the file's own directory. A file without plunit units is run with `plunit=false`."
function up_run(gd, ld, file::String, name::Symbol; plunit::Bool=true)::Nothing
    path = joinpath(UP_XPCE, file)
    @test isfile(path)
    @testset "$file" begin
        # the directory is changed by Prolog's working_directory/2, not by Julia's cd(): Prolog keeps its own copy, and upstream runs
        # each file from its own directory
        up_in_directory(ld, dirname(path)) do
            @test _pk_holds(ld, UP_T, lk_sym(UP_T, :up_mark))
            st, ball = LK.load_file!(gd, ld, path)
            @test st === :ok && ball === nothing
            plunit && @test _pk_holds(ld, UP_T, lk_sym(UP_T, :up_new_units))
            @test _pk_holds(ld, UP_T, lk_sym(UP_T, name))
        end
    end
    return nothing
end

"""
Start library(pce) in a fresh database and run `files` in it: names of tests/test_<name>.pl, or `file => predicate` for a file without units.
Skipped, with the names of what is missing, on a system without the libraries xpce needs. The configuration of the user is not touched.
"""
function up_run_files(files::Vector)::Nothing
    if !isdefined(LK, :XPCE) || !any(e -> first(e) == "pl2xpce", LK.static_extensions)
        error("the package has no foreign library pl2xpce: library(pce) cannot be loaded")
    end
    missing_ = up_missing()
    if !isempty(missing_)
        @info "upstream's tests of xpce skipped: not on this system: $(join(missing_, ", "))"
        @test_skip isempty(missing_)
        return nothing
    end
    mktempdir() do tmp
        withenv("SDL_VIDEODRIVER" => "dummy", "XDG_CONFIG_HOME" => tmp) do
            gd = LK.PL_global_data{UP_T}()
            gd.halt_exit = false
            ld = LK.PL_local_data{UP_T}(gd)
            driver = joinpath(tmp, "up_driver.pl")
            write(driver, UP_DRIVER)
            st, ball = LK.load_file!(gd, ld, driver)
            @test st === :ok && ball === nothing
            started = _pk_holds(ld, UP_T, lk_sym(UP_T, :up_has_pce))
            @test started
            started || return nothing
            for f in files
                if f isa Pair
                    up_run(gd, ld, first(f), last(f); plunit=false)
                else
                    up_run(gd, ld, "tests/test_$f.pl", Symbol("test_", f))
                end
            end
        end
    end
    return nothing
end
