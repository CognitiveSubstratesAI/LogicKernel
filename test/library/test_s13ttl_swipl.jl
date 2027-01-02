# ORIGINAL: the rows of test_s13ttl_swipl.pl against swipl's answers in test_s13ttl_swipl.out (S13TTL4).
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
# The row empty_prefix is swipl 11.1.3's (ad017be).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TTLS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The atom of each row of `names` after loading the program at `path`; `NOROW` for a row with no answer."
function _ttls_rows(::Type{T}, path::String, names::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    got = String[]
    for name in names
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        value = "NOROW"
        for a in LK.query_answers(ld, q)
            value = String(LK.sym_text(LK.child(LK.child(a, 3), 3)))
            break
        end
        push!(got, value)
    end
    return got
end

@testset "turtle.c and ntriples.c against swipl" begin
    lines = split(
        read(joinpath(@__DIR__, "test_s13ttl_swipl.out"), String), '\n'; keepempty=false
    )
    rows = [String.(split(line, '\t'; limit=2)) for line in lines]
    @test length(rows) == 57
    got = _ttls_rows(_TTLS, joinpath(@__DIR__, "test_s13ttl_swipl.pl"), first.(rows))
    for ((name, want), value) in zip(rows, got)
        @test (name, value) == (name, want)
    end
end
