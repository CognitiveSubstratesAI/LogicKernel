# ORIGINAL: live differential of generated programs against swipl 11.1.0; upstream has no counterpart.
# Chunk 5 of s13oddprog_gen.py's programs: answers and compiled clauses, one line each (s13oddprog_common.jl).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
# Row "1597 run" is swipl 11.1.3's answer, not 11.1.0's: since upstream a4af178d8 (assess_remove_duplicates
# sums the compound counts of equal keys) p1597/3 gets a deep index and the call ends deterministic.
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13oddprog_common.jl"))
@testset "generated programs, chunk 5" begin
    _op_check(5)
end
