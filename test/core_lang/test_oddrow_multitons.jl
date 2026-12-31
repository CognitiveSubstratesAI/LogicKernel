# ORIGINAL: `'$term_multitons'/2` on a variable that is the whole term, against a list shorter than the term's variables:
# the variable occurs once, so the list of repeated variables is `[]` (swipl 11.1.0 answers true for
# `'$term_multitons'(V, [])`; recorded on GitHub, rows_d.tsv of that run, since this swipl build cannot run it from -g).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the built-in rides the term layer (src/pl-prims.jl) and the run loop
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OM = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Whether the clause `om/0` of the program `text` succeeds."
function _om_holds(::Type{T}, text::String) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    path = joinpath(mktempdir(), "om.pl")
    write(path, text)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    for _ in LK.query_answers(ld, lk_sym(T, :om))
        return true
    end
    return false
end

@testset "'\$term_multitons'(V, []) on a variable" begin
    @test _om_holds(_OM, "om :- '\$term_multitons'(_, []).\n")
    @test _om_holds(_OM, "om :- '\$term_multitons'(_, L), L == [].\n")
    # a repeated variable and a list too short for it: the call fails, as before
    @test !_om_holds(_OM, "om :- '\$term_multitons'(f(A, A), []).\n")
end
