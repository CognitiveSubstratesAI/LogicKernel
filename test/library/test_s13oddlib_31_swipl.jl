# ORIGINAL: chunk 31 of the libraries' exports called with unusual arguments (s13oddlib_common.jl) against swipl 11.1.0.
# SYNC: 11.1.3 72d3b05e8: the rows of the source home after a load that a limit ended are swipl 11.1.3's (the error names backward_compatibility, 11.1.0: rdf_db).

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13oddlib_common.jl"))

@testset "S13ODDLIB 31: library exports with unusual arguments == swipl" begin
    _ol_check(31)
end
