# ORIGINAL: upstream's own tests of xpce, second part: the Prolog libraries (themes, the editor's set-up and its language servers, the documentation of
# classes). The files are byte for byte upstream's and open no window (test/upstream_tests.jl says how they run).
#
# NOT RUN when written (edit-only, S13XSYNCP): what each file answers on the kernel is UNVERIFIED.
include("upstream_tests.jl")

@testset "upstream's tests of xpce: its libraries" begin
    up_run_files([
        "class_doc", "class_template", "emacs_chrome_server", "emacs_init", "emacs_lsp",
        "epilog_links", "theme_file"
    ])
end
