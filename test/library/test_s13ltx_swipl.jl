# ORIGINAL: S13LTX: get_ps_parameters/3 (packages/ltx2htm/psfile.c). The expected answers are those of swipl's
# `tex` library on the
# same file contents; `noepsf` and `empty` pin our own answer (packages/ltx2htm/psfile.jl, `# DIVERGES:`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LTX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _LTX_PL = joinpath(@__DIR__, "test_s13ltx_swipl.pl")

# name => file content => answer
const _LTX_ROWS = (
    (
        "a",
        "%!PS-Adobe-3.0 EPSF-3.0\n%%BoundingBox: 0 1.5 -2 3e2\n",
        "eps-bb(0.0,1.5,-2.0,300.0)"
    ),
    (
        "b",
        "%!PS EPSF\n%%BoundingBox: (atend)\nx\n  %%BoundingBox:1 2 3 4 junk\n",
        "eps-bb(1.0,2.0,3.0,4.0)"
    ),
    ("c", "%!PS EPSF\nnothing\n", "failed"),
    ("d", "%!PS EPSF\n%%BoundingBox:1-2+3 4\n", "eps-bb(1.0,-2.0,3.0,4.0)"),
    (
        "e",
        "EPSF\n %% BoundingBox: 1 2 3 4\n% %BoundingBox: 5 6 7 8\n%%BoundingBox:  9 9 9 9\n",
        "eps-bb(5.0,6.0,7.0,8.0)"
    ),
    ("x", "EPSF\n%%BoundingBox: 0x10 inf 1. .5\n", "eps-bb(16.0,1.0Inf,1.0,0.5)"),
    (
        "y",
        "EPSF\n%%BoundingBox: 1 2 3\n%%BoundingBox: +1e1 -2.5E-1 007 4junk\n",
        "eps-bb(10.0,-0.25,7.0,4.0)"
    ),
    ("noepsf", "%!PS\n%%BoundingBox: 1 2 3 4\n", "ps-bb(1.0,2.0,3.0,4.0)"),
    ("empty", "", "failed"),
    ("nofile", nothing, "failed"),
    ("compound", nothing, "failed")
)

@testset "S13LTX: get_ps_parameters/3 reads an EPS file's type and bounding box" begin
    gd = LK.PL_global_data{_LTX}()
    ld = LK.PL_local_data{_LTX}(gd)
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)        # else a warning switches the tracer on, which reads the process's stdin
    LK.install_ps(gd, ld, LK.MODULE_user(gd))
    st, ball = LK.load_file!(gd, ld, _LTX_PL)
    @test st === :ok && ball === nothing
    ask(g) = [
        a for a in LK.query_answers(
            ld,
            LK.mk_expr(_LTX, _LTX[lk_sym(_LTX, Symbol(":")), lk_sym(_LTX, :user), g])
        )
    ]
    function answer(args...)
        g = LK.mk_expr(_LTX, _LTX[args..., lk_var(_LTX, UInt64(1))])
        got = ask(g)
        length(got) == 1 || return "answers: $(length(got))"
        q = LK.child(got[1], 3)
        return LK.sym_text(LK.child(q, length(args) + 1))
    end
    cd(mktempdir()) do
        for (name, content, want) in _LTX_ROWS
            content === nothing || write(name, content)
            got = answer(lk_sym(_LTX, :s13ltx), lk_sym(_LTX, Symbol(name)))
            got == want || println(stderr, "  ", name, ": kernel ", got, " want ", want)
            @test got == want
        end
        # the type argument bound to the other type: no answer
        @test answer(lk_sym(_LTX, :s13ltx_bound)) == "no"
    end
end
