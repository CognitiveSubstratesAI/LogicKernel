# ORIGINAL: library(apply_macros) as a user sees it, against swipl 11.1.0 (S13QLFHOME2, audit D-1813 item 3 (c)): each variant
# of test_s13qlfhome_swipl.pl runs in a database of its own, the lines are compared with test_s13qlfhome_swipl.out (written by
# s13qlfhome_gen.sh). swipl gives the same lines from the installed .qlf library and with -D source=true, so one file holds
# for a home with and without .qlf files. The variant `none` fails if a preload of apply_macros comes back.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _QH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _QH_PL = joinpath(@__DIR__, "test_s13qlfhome_swipl.pl")
const _QH_OUT = joinpath(@__DIR__, "test_s13qlfhome_swipl.out")
const _QH_VARIANTS = (
    "none", "use", "import_list", "empty_list", "autoload", "autoload_list", "in_module"
)

"The kernel's lines of `v(variant, o, Line)` in a new database."
function _qh_kernel(::Type{T}, variant::String, o::String) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _QH_PL)
    @test st === :ok && ball === nothing
    v = LK.mk_expr(
        T,
        T[
            lk_sym(T, :v), lk_sym(T, Symbol(variant)), lk_sym(T, Symbol(o)),
            lk_var(T, UInt64(1))
        ]
    )
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), v])
    lines = String[]
    for a in LK.query_answers(ld, q)
        line = LK.child(LK.child(a, 3), 4)
        push!(lines, kind(line) === GND ? String(lk_value(line)) : LK.sym_text(line))
    end
    return lines
end

@testset "S13QLFHOME: apply_macros as a user sees it == swipl (the .out)" begin
    all = readlines(_QH_OUT)
    # non-vacuity: every variant has its ten lines; the rows a preload would change say "not there"
    @test length(all) == 2 * 10 * length(_QH_VARIANTS)
    @test "none false no" in all && "use true expanded" in all
    for variant in _QH_VARIANTS, o in ("false", "true")
        want = filter(startswith("$variant $o "), all)
        got = _qh_kernel(_QH, variant, o)
        for i in 1:max(length(got), length(want))
            g = get(got, i, "(none)")
            w = get(want, i, "(none)")
            g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
        end
        @test got == want
    end
end
