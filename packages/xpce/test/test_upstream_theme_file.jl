# ORIGINAL: upstream's own test_theme_file.pl of xpce, alone in its process as CMake runs it (test/upstream_tests.jl says how it runs).
# A file of its own: upstream runs every file in a swipl of its own; this one failed in the database emacs_lsp had used.
include("upstream_tests.jl")

@testset "upstream's tests of xpce: theme_file" begin
    up_run_files(["theme_file"])
end
