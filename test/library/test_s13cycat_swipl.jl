# ORIGINAL: two engine differences the odd-argument comparison left: the culprit of `@/2` with a cyclic module
# (I_CALLATMV) keeps its cycle, and a booted database has the flag `toplevel_thread`. Expected lines from swipl 11.1.0.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CY = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "cyclic culprit of @/2 and the flag toplevel_thread" begin
    T = _CY
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "s13cycat.pl"))
    @test st === :ok && ball === nothing
    want = [
        "cyclic", "cyclic", "cyclic-cyclic", "false", "false",
        "f(g(a),\"s\",1.5)", "f(g(a))", "f(g(a))", "a()", "instantiation_error", "cyclic"
    ]
    for (i, w) in enumerate(want)
        goal = LK.mk_expr(T, T[lk_sym(T, :p), lk_gnd(T, i), lk_var(T, UInt64(1))])
        got = "(no answer)"
        for a in LK.query_answers(ld, goal)
            got = LK.sym_text(LK.child(a, 3))
            break
        end
        @test (i, got) == (i, w)
    end
end
