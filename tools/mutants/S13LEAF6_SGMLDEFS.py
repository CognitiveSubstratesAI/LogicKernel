# ORIGINAL: S13LEAF6 — the rows of packages/sgml/sgmldefs.jl, against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf6_sgmldefs.jl", "test/library/test_s13leaf5_sgml.jl"]
TARGETS = T
F = "packages/sgml/sgmldefs.jl"

MUTANTS = [
    dict(id="LEAF6-sgml-ichar", file=F, targets=T, old="const ichar = UInt32\n", new="const ichar = UInt16\n"),
    dict(id="LEAF6-sgml-at-last", file=F, targets=T, old="i <= length(s) ?", new="i < length(s) ?"),
    dict(id="LEAF6-sgml-at-end", file=F, targets=T, old="@inbounds(s[i]) : UInt32(0)", new="@inbounds(s[i]) : UInt32(1)"),
    dict(id="LEAF6-sgml-maxdecl", file=F, targets=T, old="const MAXDECL = 10240\n", new="const MAXDECL = 1024\n"),
    dict(id="LEAF6-sgml-maxmap", file=F, targets=T, old="const MAXMAPLEN = 32\n", new="const MAXMAPLEN = 31\n"),
    dict(id="LEAF6-sgml-crlf", file=F, targets=T, old="const CR = 13\n", new="const CR = 10\n"),
]
