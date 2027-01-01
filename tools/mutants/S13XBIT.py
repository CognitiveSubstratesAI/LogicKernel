# ORIGINAL: S13XBIT — no swipl-devel counterpart.
# tools/mutants/S13XBIT.py — the mutation list of xpce's data folders: their links in the home tree (tools/build_home.jl) and one byte of a
# vendored file. Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once.

TARGETS = [
    "test/test_home_tree.jl",
    "test/library/test_s13xbit_icons.jl",
    "test/test_vendored_packages.jl",
]

B = "tools/build_home.jl"

MUTANTS = [
    dict(id="XB1 the bitmaps folder is not linked (KILL: test_home_tree.jl, test_s13xbit_icons.jl)", file=B, targets=TARGETS[:2],
         old='_BH_XPCE_DATA = ("bitmaps",)', new='_BH_XPCE_DATA = ()'),
    dict(id="XB2 a data folder's link points at the folder above (KILL: test_home_tree.jl, test_s13xbit_icons.jl)", file=B, targets=TARGETS[:2],
         old="want[link] = relpath(joinpath(xpce, d), dirname(link))", new="want[link] = relpath(xpce, dirname(link))"),
    dict(id="XB3 one byte of a vendored page is changed (KILL: test_vendored_packages.jl, the blob rows)",
         file="packages/xpce/bitmaps/README", targets=TARGETS[2:],
         old="PCE Standard Icon Directory", new="PCE Standard icon Directory"),
]
