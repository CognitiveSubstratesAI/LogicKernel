# ORIGINAL: S13DIVSEM2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVSEM2.py — the mutation battery of S13DIVSEM2 (packages/semweb: turtle.jl against turtle.c). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ttl_swipl.jl"]
TARGETS = T + ["test/library/test_s13ttl2_wb.jl", "test/library/test_s13ttl3_wb.jl"]
F = "packages/semweb/turtle.jl"
# No mutant of ttl_skip_plx and ttl_wskip_plx: `%` is a local escape (TC_EC), so is_pn_local takes it before the PLX test,
# in C too: nothing reaches them.

MUTANTS = [
    dict(id="DIVSEM2-1 a directive name takes the colon", file=F, targets=TARGETS,
         old='        ttl_next(ts) || return false\n        if ttl_wcis_pn_chars(ts.current_char)\n',
         new='        ttl_next(ts) || return false\n        if wcis_pn_chars(ts.current_char)\n'),
    dict(id="DIVSEM2-2 the prefix ends before its last separator", file=F, targets=TARGETS,
         old="        if e <= len && (s[e] == UInt8('/') || s[e] == UInt8('#'))\n            e += 1\n",
         new="        if e <= len && (s[e] == UInt8('/') || s[e] == UInt8('#'))\n            e += 0\n"),
]
