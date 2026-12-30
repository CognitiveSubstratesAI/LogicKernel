# ORIGINAL: a differential of the program test_s13divbisim_load.pl against swipl at the pin (S13DIVBISIM2); no swipl-devel test file.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13divbisim_common.jl"))

_db_check("load")
