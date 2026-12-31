# ORIGINAL: the boot files are compiled with swipl's `-O` (src/CMakeLists.txt:359): the error contexts of arithmetic
# in boot predicates, their code, and the flag `optimise` after the boot. The rows are s13booto_rows.pl; the expected
# lines are swipl 11.1.0's.
# TERM-GENERIC: test/term_under_test.jl.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones

using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _SB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SB_WANT = String[
    raw"1 raised(error(type_error(evaluable,a/0),context(system:gc_file_search_cache/1,A)))",
    raw"2 raised(error(type_error(evaluable,a/0),context(system:'$pi_head'/2,A)))",
    raw"3 raised(error(type_error(evaluable,a/0),context(system:'$canonical_pi'/2,A)))",
    raw"4 raised(error(type_error(evaluable,a/0),context('$autoload':canonical_pi/2,A)))",
    raw"5 raised(error(type_error(evaluable,a/0),context('$messages':human_stack_size/2,A)))",
    raw"6 raised(error(instantiation_error,context('$dwim':sim_arity/2,A)))",
    raw"7 raised(error(type_error(evaluable,b/0),context('$tabling':sum/3,A)))",
    raw"8 true(false)",
    raw"9 true(a_enter)",
    raw"10 true(none)",
    raw"11 true(none)"
]

function _sb_line(::Type{T}, ld, n::Int)::String where {T}
    g = LK.mk_expr(
        T, T[lk_sym(T, :s13booto_line), lk_gnd(T, n), lk_var(T, UInt64(1))]
    )
    for a in LK.query_answers(ld, g)
        return String(LK.string_value(LK.child(a, 3)))
    end
    return "$n NOANSWER"
end

@testset "the stacks a boot leaves" begin
    at = (19, 0, 1, 1)                  # lTop, trail, fli_context, nfliframes of empty stacks
    one = LK.compileFile_leaves(at, 1)
    @test LK.boot_leaves(at, false) == (one[1], one[2] + 1, one[3], one[4])
    @test LK.boot_leaves(at, true) == one
end

@testset "boot predicates compiled with -O" begin
    gd = LK.PL_global_data{_SB}()
    ld = LK.PL_local_data{_SB}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "s13booto_rows.pl"))
    @test st === :ok && ball === nothing
    for (n, want) in enumerate(_SB_WANT)
        @test _sb_line(_SB, ld, n) == want
    end
end
