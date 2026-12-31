# ORIGINAL: library predicates on arguments that show how their file was compiled, against swipl 11.1.0 (S13LIBOPT,
# S13QLFHOME2): one program (test_s13libopt_swipl.pl: rows t(Name, Line)). A home with .qlf files must answer as swipl's
# installation (test_s13libopt_swipl.out), a home without as swipl from source (test_s13libopt_source_swipl.out); both are
# written by s13libopt_gen.sh.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _LO_PL = joinpath(@__DIR__, "test_s13libopt_swipl.pl")
const _LO_OUT = joinpath(@__DIR__, "test_s13libopt_swipl.out")
const _LO_SOURCE_OUT = joinpath(@__DIR__, "test_s13libopt_source_swipl.out")
const _LO_NROWS = 12

"The kernel's lines `NAME LINE` of the rows."
function _lo_kernel(::Type{T}, gd, ld) where {T}
    st, ball = LK.load_file!(gd, ld, _LO_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_LO_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            line = LK.child(LK.child(a, 3), 3)
            push!(
                lines,
                name * " " *
                (kind(line) === GND ? String(lk_value(line)) : LK.sym_text(line))
            )
            break
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

@testset "S13LIBOPT: library predicates == swipl's, for this home's kind (the .out)" begin
    installed, source = readlines(_LO_OUT), readlines(_LO_SOURCE_OUT)
    # non-vacuity: every row answered on both sides, and the two sides differ where the compilation shows
    for side in (installed, source)
        @test length(side) == _LO_NROWS && !any(endswith("NOROW"), side)
    end
    @test installed[1] == "t01 false" && source[1] != installed[1]
    qlfhome = isfile(joinpath(LK._plhome(), "library", "lists.qlf"))
    want = qlfhome ? installed : source
    gd = LK.PL_global_data{_LO}()
    ld = LK.PL_local_data{_LO}(gd)
    got = _lo_kernel(_LO, gd, ld)
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end
