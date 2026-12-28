# ORIGINAL: a differential of library(json) (packages/json/json.pl over json.c) against swipl 11.1.0 with the json.c
# and json.pl of the package commit the pin names (131f0c660; json.c built with swipl-ld, the oracle of the pin has no
# json package). One program (test_s13json_swipl.pl: rows t(Name, Line)), the kernel's lines compared with
# test_s13json_swipl.out, written from swipl. No live swipl run: CI's swipl cannot load library(json). The program
# reaches the library through the `home` flag's tree (tools/build_home.jl: library/ext/json -> packages/json).
# NOT RUN on the kernel when written (edit-only, S13JSON): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _JS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _JS_PL = joinpath(@__DIR__, "test_s13json_swipl.pl")
const _JS_OUT = joinpath(@__DIR__, "test_s13json_swipl.out")
const _JS_NROWS = 16

"The kernel's lines `NAME ANSWER` of the rows."
function _js_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _JS_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_JS_NROWS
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

@testset "S13JSON: library(json) == swipl's answers (the .out), through a program" begin
    want = readlines(_JS_OUT)
    # non-vacuity: every row answered, values and errors among them (t09, t16; t14, an integer where a text is asked, is no error
    # since packages-json 8be86c1)
    @test length(want) == _JS_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" error("), want) == 2
    got = _js_kernel(_JS)
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end
