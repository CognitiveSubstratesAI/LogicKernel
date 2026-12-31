# ORIGINAL: S13XJOIN2 — no swipl-devel counterpart.
# tools/mutants/S13XJOIN2.py — the mutation list of tools/package_blobs.txt at the commit of the vendored files (11.1.0) and of the rule that a
# file whose own header names the GPL or the LGPL gets no row. Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once.

V = "test/test_vendored_packages.jl"
TARGETS = [V, "sh:tools/test_dterm.sh"]

P = "tools/vendor_packages.sh"

MUTANTS = [
    dict(id="XT1 a row is written whatever the header names (KILL: test_vendored_packages.jl, refuses)", file=P, targets=[V],
         old='[ ! -s "$work/gpl" ] ||', new='true ||'),
    dict(id="XT2 a name broken over two lines is not found (KILL: test_vendored_packages.jl, a.pl and e.sh)", file=P, targets=[V],
         old='head = head " " s }', new='head = head "\\n" s }'),
    dict(id="XT3 the whole text counts, not the header (KILL: test_vendored_packages.jl, c.pl and d.pl)", file=P, targets=[V],
         old="            else body = 1\n", new="            else take(s)\n"),
    dict(id="XT4 the list names the oracle's commit (KILL: test_vendored_packages.jl, the commit; test_dterm.sh UP-t3)",
         file="tools/package_blobs.txt", targets=TARGETS,
         old="# SWI-Prolog/swipl-devel af9e2e7ed0be4e80d2b60b70bb09e91fa087d116 ", new="# SWI-Prolog/swipl-devel 18168e629eab641c3ff5ff6359db5855a0128c96 "),
]
