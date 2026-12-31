# ORIGINAL: S13XSYNCP — no swipl-devel counterpart.
# tools/mutants/S13XSYNCP.py — the mutation list of xpce's Prolog files and tests at packages-xpce 5d3ebfc0075c: one byte of a new file, and the tables that name
# what has no row on the list. Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once.

TARGETS = ["test/test_vendored_packages.jl"]
T = TARGETS

V = "test/test_vendored_packages.jl"

MUTANTS = [
    dict(id="XY1 one byte of a new library is changed (KILL: test_vendored_packages.jl, the blob rows)",
         file="packages/xpce/prolog/lib/graphviz_layout.pl", targets=T,
         old=":- module(graphviz_layout,", new=":- module(Graphviz_layout,"),
    dict(id="XY2 one byte of an upstream test is changed (KILL: test_vendored_packages.jl, the blob rows)",
         file="packages/xpce/tests/test_slice.pl", targets=T,
         old=":- module(test_slice,", new=":- module(Test_slice,"),
    dict(id="XY3 the files without a row are not counted as known (KILL: test_vendored_packages.jl, nothing added, nothing missing)", file=V, targets=T,
         old="vcat(listed, _VK_OURS, norow, indexes,", new="vcat(listed, _VK_OURS, indexes,"),
]
