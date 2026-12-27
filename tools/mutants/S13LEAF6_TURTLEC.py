# ORIGINAL: S13LEAF6 — the rows of packages/semweb/turtle_chars.jl, against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf6_turtle_chars.jl"]
TARGETS = T
F = "packages/semweb/turtle_chars.jl"

MUTANTS = [
    dict(id="LEAF6-ttl-az", file=F, targets=T, old="return c >= 0x0041 && c <= 0x005a", new="return c >= 0x0042 && c <= 0x005a"),
    dict(id="LEAF6-ttl-hole", file=F, targets=T, old="return c >= 0x037f && c <= 0x1fff", new="return c >= 0x037e && c <= 0x1fff"),
    dict(id="LEAF6-ttl-fdf0", file=F, targets=T, old="return c >= 0xfdf0 && c <= 0xfffd", new="return c >= 0xfdd0 && c <= 0xfffd"),
    dict(id="LEAF6-ttl-astral", file=F, targets=T, old="c <= 0xeffff", new="c <= 0x10ffff"),
    dict(id="LEAF6-ttl-minus", file=F, targets=T, old="return c == 0x002d", new="return c <= 0x002d"),
    dict(id="LEAF6-ttl-middot", file=F, targets=T, old="return c == 0x00b7", new="return c >= 0x00b7",
         equivalent="turtle_chars.jl:77: the line runs only under `if c <= 0x00b7`, where `c >= 0x00b7` is `c == 0x00b7`"),
    dict(id="LEAF6-ttl-tie", file=F, targets=T, old="c <= 0x2040", new="c <= 0x2041"),
]
