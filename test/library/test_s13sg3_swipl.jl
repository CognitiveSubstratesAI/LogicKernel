# ORIGINAL: a differential of xsd.c's two predicates (packages/sgml/xsd.c) against swipl 11.1.0
# test/library/test_s13sg3_swipl.jl — xsd_number_string/2 and xsd_time_string/3, through ONE program (test_s13sg3_swipl.pl:
# rows t(Name, Goal), one a line), the kernel's lines compared with test_s13sg3_swipl.out, written from swipl (t010, t042, t075
# and t166 on: from the C of 10.1.21, packages-sgml 13697a6fb, first asked with that C in swipl 10.1.20, now of 11.1.0). The predicates
# are not registered (their foreign library sgml2pl is a later step), so the kernel side reads each row's goal and calls the
# Julia function on its argument term references. Errors are compared by their formal term.
# NOT RUN when written (edit-only, S13SG3): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SG3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SG3_PL = joinpath(@__DIR__, "test_s13sg3_swipl.pl")
const _SG3_OUT = joinpath(@__DIR__, "test_s13sg3_swipl.out")
const _SG3_NROWS = 178
const _SG3_ROW = r"^t\((t\d+), (xsd_(?:number|time)_string\(.*\))\)\.$"

"The kernel's line of one row: `NAME yes(Goal)`, `NAME no` or `NAME ex(Formal)`."
function _sg3_row(
    ::Type{T}, ld, name::AbstractString, src::AbstractString
)::String where {T}
    goal = LK.new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(src)), goal)
    number = startswith(src, "xsd_number_string(")
    args = [LK.new_term_ref(ld) for _ in 1:(number ? 2 : 3)]
    for (i, a) in enumerate(args)
        @test LK.PL_get_arg(ld, i, goal, a)
    end
    rc = number ? LK.xsd_number_string(ld, args...) : LK.xsd_time_string(ld, args...)
    text(t) = String(copy(LK.PL_get_chars(ld, t, UInt32(LK.CVT_WRITEQ))))
    ex = LK.PL_exception(ld, 0)
    if ex != 0
        formal = LK.new_term_ref(ld)
        @test LK.PL_get_arg(ld, 1, ex, formal)
        line = "$name ex($(text(formal)))"
        LK.PL_clear_exception(ld)
        return line
    end
    return rc == LK.FTRUE ? "$name yes($(text(goal)))" : "$name no"
end

"The kernel's lines of the rows, each in a fresh database."
function _sg3_kernel(::Type{T})::Vector{String} where {T}
    lines = String[]
    for l in readlines(_SG3_PL)
        m = match(_SG3_ROW, l)
        m === nothing && continue
        gd = LK.PL_global_data{T}()
        ld = LK.PL_local_data{T}(gd)
        push!(lines, _sg3_row(T, ld, m[1], m[2]))
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _sg3_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13SG3: xsd.c's predicates == swipl's answers (the .out)" begin
    want = readlines(_SG3_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _SG3_NROWS
    @test count(contains(" yes("), want) == 100 && count(endswith(" no"), want) == 4
    @test count(contains(" ex("), want) == 74
    _sg3_same(_sg3_kernel(_SG3), want)
end

@testset "S13SG3: xsd.c's registration table" begin
    @test [(e.predicate_name, e.arity) for e in LK.sgml_xsd_extension] ==
        [("xsd_number_string", 2), ("xsd_time_string", 3)]
end
