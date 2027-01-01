# ORIGINAL: upstream's own tests of xpce, first part: values, classes, geometry and drawing into an image. The files are byte for byte upstream's
# and need no window (test/upstream_tests.jl says how they run; test_xpce.pl leaves out by itself what needs a display).
#
# NOT RUN when written (edit-only, S13XSYNCP): what each file answers on the kernel is UNVERIFIED.
include("upstream_tests.jl")

@testset "upstream's tests of xpce: values and classes" begin
    up_run_files([
        "test_xpce.pl" => :test_xpce,
        "chain_list", "class_variable", "expand_file_name", "figure_transform",
        "filter_item", "fragment_smp",
        "goal_backtrace", "graphics_state", "lsp_offset", "number_conversion",
        "object_reference",
        "pce_date", "pce_format", "pce_open", "pending_exception", "regex", "shadow",
        "slice",
        "syntax_table", "tracepce", "transform", "type_syntax"
    ])
end
