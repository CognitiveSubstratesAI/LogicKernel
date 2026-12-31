# ORIGINAL: live differential of generated programs against swipl 11.1.0; upstream has no counterpart.
# Chunk 8 of s13oddprog_gen.py's programs: answers and compiled clauses, one line each (s13oddprog_common.jl).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13oddprog_common.jl"))
@testset "generated programs, chunk 8" begin
    _op_check(8)
end
