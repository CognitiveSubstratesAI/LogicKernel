# ORIGINAL: S13XRUN6 — no swipl-devel counterpart.
# tools/mutants/S13XRUN6.py — the mutation list of xpce's vendored Prolog half: its links in tools/build_home.jl and its rows in
# tools/package_blobs.txt. Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once.

TARGETS = ["test/test_home_tree.jl", "test/test_vendored_packages.jl", "sh:tools/test_dterm.sh"]
T = TARGETS

H = "tools/build_home.jl"

MUTANTS = [
    dict(id="XP1 prolog/demo gets no link (KILL: test_home_tree.jl, the set of links)", file=H, targets=T,
         old='("boot", "contrib", "demo", "lib")', new='("boot", "contrib", "lib")'),
    dict(id="XP2 swipl-rc links the directory it is in (KILL: test_home_tree.jl, the swipl-rc branch)", file=H, targets=T,
         old='joinpath(xpce, "swipl", "swipl-rc")', new='joinpath(xpce, "swipl")'),
    dict(id="XP3 the directories link packages/xpce's own (KILL: test_home_tree.jl, the xpce/prolog branch)", file=H, targets=T,
         old='joinpath(xpce, "prolog", d)', new='joinpath(xpce, d)'),
    dict(id="XP4 one byte of pce.pl is changed (KILL: test_vendored_packages.jl, the blob rows)", file="packages/xpce/prolog/lib/pce.pl", targets=T,
         old=":- module(pce,", new=":- module(Pce,"),
]
