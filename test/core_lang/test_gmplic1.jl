# ORIGINAL: GMPLIC1's rows — pl-gmp.c `initGMP` of swipl-devel 18168e629eab: the one thing it does that a program can see, `PL_license("lgplv2+", "libgmp")`
# (src/pl-gmp.jl `initGMP!`, called by src/pl-init.jl `PL_initialise_tail!` where upstream's `registerForeignLicenses` replays it). The oracle rows are swipl
# 10.1.20's own: evidence/GMPGAP1/probe_license.pl and .out (a fresh process: `license:licensed(L, C)` holds exactly one entry, `'lgplv2+'` for `libgmp`).
# NOT RUN when written (edit-only lane, nothing compiled).
# test/core_lang/test_gmplic1.jl — on every term type:
#   * a fresh database starts with `gmp_initialised == false`; `PL_initialise!` (a `-g` goal printing the probe's two lines in the probe's format) answers
#     the probe's lines: one `licensed/2` entry, `libgmp` licensed `'lgplv2+'`;
#   * the once-flag: `initGMP!` run twice before the start (and once) still leaves one entry; a database whose flag is already set gets NO entry (the flag, not
#     the call, is what keeps the license from being registered twice), and the flag is true after a start;
#   * isolation: the template and a second fresh database are untouched by a run on the first (no `licensed/2` clause in `boot_image_predicates`).
# Mutation-tested by tools/mutants/GMPLIC1.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# swipl 10.1.20 probe_license.out, its first two lines (evidence/GMPGAP1/probe_license.pl prints them with this format)
const _GL_PROBE_OUT = "licensed_libgmp=['lgplv2+']\nlicensed_count=1\n"
const _GL_GOAL = "findall(L-C,license:licensed(L,C),Ls),findall(X,member(X-libgmp,Ls),G),length(Ls,N),format(\"licensed_libgmp=~q~nlicensed_count=~q~n\",[G,N])"

"""
A run of swipl's `main()` with the goal `_GL_GOAL`: `(standard output, the database)`; `pre(gd, ld)` runs on the fresh database before `PL_initialise!`.
The three standard streams are buffers, installed before the start (the `-g` goal runs inside it).
"""
function _gl_run(pre::Function=(gd, ld) -> nothing)
    gd = LK.PL_global_data{_GL}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_GL}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    pre(gd, ld)
    ok = LK.PL_initialise!(
        gd, ld, String["swipl", "-f", "none", "-F", "none", "-g", _GL_GOAL, "-t", "halt"]
    )
    if ok && isempty(gd.halt_exited)
        rc = LK.query_loop(gd, ld, LK.mk_sym(_GL, Symbol("\$toplevel")), true)
        isempty(gd.halt_exited) && LK.PL_halt(gd, ld, rc == 1 ? 0 : 1)
    elseif !ok && isempty(gd.halt_exited)
        LK.PL_halt(gd, ld, 1)
    end
    LK.Sflush(uo)
    return String(take!(bufs[2])), gd
end

"The number of clauses of `license:licensed/2` in `gd`'s image."
function _gl_licensed_clauses(gd)
    rows = [
        r for r in LK.boot_image_predicates(gd) if
        r.module_name == "license" && r.name == "licensed" && r.arity == 2
    ]
    @assert length(rows) == 1
    return rows[1].number_of_clauses
end

@testset "initGMP: a fresh database has not run it" begin
    gd = LK.PL_global_data{_GL}()
    @test gd.gmp_initialised === false
    @test _gl_licensed_clauses(gd) == 0                  # swipl's boot image holds no clause of licensed/2 either
end

@testset "initGMP: a started database shows exactly the probe's license (swipl 10.1.20)" begin
    out, gd = _gl_run()
    @test !isempty(_GL_PROBE_OUT)
    @test out == _GL_PROBE_OUT
    @test gd.gmp_initialised === true
    @test _gl_licensed_clauses(gd) == 1
end

@testset "initGMP: the once-flag" begin
    # initGMP! twice before the start: the start's own call is the third, and nothing is registered twice
    out2, gd2 = _gl_run((gd, ld) -> (LK.initGMP!(gd, ld); LK.initGMP!(gd, ld)))
    @test out2 == _GL_PROBE_OUT
    @test _gl_licensed_clauses(gd2) == 1
    # once before the start
    out1, gd1 = _gl_run((gd, ld) -> LK.initGMP!(gd, ld))
    @test out1 == _GL_PROBE_OUT
    # the flag already set: initGMP! registers nothing (the flag is the guard of the registration)
    out0, gd0 = _gl_run((gd, ld) -> (gd.gmp_initialised = true))
    @test out0 == "licensed_libgmp=[]\nlicensed_count=0\n"
    @test _gl_licensed_clauses(gd0) == 0
end

@testset "initGMP: the run of one database leaves the template and the next copy alone" begin
    _gl_run()
    gd = LK.PL_global_data{_GL}()
    @test gd.gmp_initialised === false
    @test _gl_licensed_clauses(gd) == 0
end
