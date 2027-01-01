# ORIGINAL: upstream's own test_emacs_lsp.pl of xpce, alone in its process as CMake runs it (test/upstream_tests.jl says how it runs).
# A file of its own: its last test cannot create @emacs in the database the libraries' files have used (upstream runs every file in a swipl of its own).
include("upstream_tests.jl")

@testset "upstream's tests of xpce: emacs_lsp" begin
    up_run_files(["emacs_lsp"])
end
