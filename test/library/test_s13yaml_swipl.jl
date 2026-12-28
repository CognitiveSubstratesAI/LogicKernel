# ORIGINAL: a differential of the foreign library yaml4pl (packages/yaml/yaml4pl.c) against swipl 11.1.0 built with
# this C file (swipl-ld -shared). Since the sync with 10.1.21 the C file is V10.1.21's (packages-yaml 1ce2eb4), built against
# the same swipl with 10.1.21's PL_utf8_code_point beside it: t03 changed, t83 to t92 are new.
# test/library/test_s13yaml_swipl.jl — one program (test_s13yaml_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13yaml_swipl.out. The .out is written by that swipl; the swipl on PATH has no yaml package, so
# no live run. The rows parse from strings and emit into strings. They replace the event-decoding rows of
# test_yaml_events.jl: each event term goes through yaml_emit_event/2.
# NOT RUN when written (edit-only, S13YAML3): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _YAML = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _YAML_PL = joinpath(@__DIR__, "test_s13yaml_swipl.pl")
const _YAML_OUT = joinpath(@__DIR__, "test_s13yaml_swipl.out")
const _YAML_NROWS = 92

"Load the program into a fresh database: its engine."
function _yaml_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _YAML_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_yaml_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _yaml_kernel(::Type{T}) where {T}
    ld = _yaml_load(T)
    lines = String[]
    for i in 1:_YAML_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _yaml_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _yaml_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13YAML: yaml_parse_stream/2 and the emitter == swipl's answers (the .out), through a program" begin
    want = readlines(_YAML_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _YAML_NROWS
    @test count(contains(" yes("), want) >= 70
    @test count(contains("ex("), want) == 30
    @test count(endswith(" no"), want) == 1
    _yaml_same(_yaml_kernel(_YAML), want)
end

# DIVERGES (pinned): yaml4pl.c passes a NULL anchor of alias(_) on to yaml_alias_event_initialize, which asserts; ours raises.
@testset "S13YAML: alias/1 with an unbound anchor raises instantiation_error" begin
    ld = _yaml_load(_YAML)
    g = LK.mk_expr(
        _YAML, _YAML[lk_sym(_YAML, :alias_unbound), lk_var(_YAML, UInt64(1))]
    )
    lines = String[]
    for a in LK.query_answers(ld, _yaml_qualified(_YAML, :user, g))
        push!(lines, LK.sym_text(LK.child(LK.child(a, 3), 2)))
    end
    @test lines == ["yes(ex(instantiation_error)-\"\")"]
end
