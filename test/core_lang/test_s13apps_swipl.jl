# ORIGINAL: the `swipl <app>` rows of S13APPS — swipl-devel's app/ scripts, vendored (vendor/swipl-devel/app) and linked into the home tree
# (tools/build_home.jl); boot/toplevel.pl `cli_script/2` finds them through `file_search_path(app, swi(app))` (boot/init.pl:1107), and
# pl-init.c's option loop only stops at the first word that is no option (src/pl-init.jl parseCommandLineOptions).
# test/core_lang/test_s13apps_swipl.jl — on every term type. Expected values: swipl 10.1.20 with `-f none -F none`, LC_ALL=C, its
# `--home` a copy of its own home whose app/ holds only the six vendored files, and empty XDG data directories. (The installed home also
# holds the `.qlf` twins of the scripts; the vendored tree has none, so those are not copied.)
#
# Needs the home tree (julia tools/build_home.jl); a tree built before app/ was vendored has no home/app.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _APPS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# `app list`, and the names keysorted (app/app.pl `app([list], Options)`): the scripts of app/ and the two that the packages ltx2htm and mqi
# install there (their CMakeLists.txt; tools/build_home.jl)
const _APPS_NAMES = String["app", "latex2html", "mqi", "pack", "qlf", "splfr", "sys"]

"swipl's `main()` on `swipl -f none -F none <args>` with the three standard streams in buffers: (halt status, stdout, stderr)."
function _apps_run(args::Vector{String})
    gd = LK.PL_global_data{_APPS}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_APPS}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    # an empty working directory (no file is named `app` there) and no user or system app_data(app) directory
    mktempdir() do dir
        cd(dir) do
            withenv("XDG_DATA_HOME" => dir, "XDG_DATA_DIRS" => dir) do
                ok = LK.PL_initialise!(
                    gd, ld, String["swipl", "-f", "none", "-F", "none", args...]
                )
                if ok && isempty(gd.halt_exited)
                    rc = LK.query_loop(
                        gd, ld, LK.mk_sym(_APPS, Symbol("\$toplevel")), true
                    )
                    isempty(gd.halt_exited) && LK.PL_halt(gd, ld, rc == 1 ? 0 : 1)
                elseif !ok && isempty(gd.halt_exited)
                    LK.PL_halt(gd, ld, 1)
                end
            end
        end
    end
    LK.Sflush(uo)
    LK.Sflush(ue)
    status = length(gd.halt_exited) == 1 ? gd.halt_exited[1] : -1
    return status, String(take!(bufs[2])), String(take!(bufs[3]))
end

@testset "swipl app list: the scripts of home/app, by name" begin
    st, out, err = _apps_run(String["app", "list"])
    @test st == 0
    @test out == join(_APPS_NAMES .* "\n")
    @test err == ""
end

@testset "swipl app list -l: each name padded to column 20, then its file in home/app" begin
    st, out, err = _apps_run(String["app", "list", "-l"])
    @test st == 0
    @test out == join(
        rpad(n, 20) * joinpath(pkgdir(LogicKernel), "home", "app", n * ".pl") * "\n" for
        n in _APPS_NAMES
    )
    @test err == ""
end

@testset "swipl app <unknown sub-command>: the usage of app/app.pl on user_error, status 0" begin
    st, out, err = _apps_run(String["app", "nosuch_zz"])
    @test st == 0
    @test out == ""
    @test startswith(err, "Usage:")
    @test occursin("app list", err)
    @test occursin("Long format", err)
end

@testset "swipl <no such app>: neither a file nor an app, status 1" begin
    st, out, err = _apps_run(String["nosuch_app_zz"])
    @test st == 1
    @test out == ""
    @test occursin("nosuch_app_zz' does not exist", err)
end
