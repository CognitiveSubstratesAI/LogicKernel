# ORIGINAL: S13EDIT1's mutant list — no swipl-devel counterpart.
# tools/mutants/S13EDIT1.py — the mutation battery of libedit4pl.jl piece 1. Format: tools/mutate_drive.py's. NOT RUN when
# written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13edit1_wb.jl"]
TARGETS = T
F = "packages/libedit/libedit4pl.jl"

MUTANTS = [
    dict(id="ED-K1 \\t is a tab", file=F, targets=T,
         old="c1 == UInt8('t') && return 0x0d", new="c1 == UInt8('t') && return 0x09"),
    dict(id="ED-K2 a control key tests s[1] against Z", file=F, targets=T,
         old="_el_c(s, 2) % Int8 <= Int8('Z')", new="c1 % Int8 <= Int8('Z')"),
    dict(id="ED-C1 a new context goes to the end", file="src/os/pl-stream.jl", targets=T,
         old="AbstractSfilter[x; old]", new="AbstractSfilter[old; x]"),
    dict(id="ED-C2 std context ignores is_stdin", file=F, targets=T,
         old="c.is_stdin && return c", new="return c"),
    dict(id="ED-G1 no domain error without a context", file=F, targets=T,
         old='PL_domain_error(ld, "libedit_input", tin)', new='nothing'),
    dict(id="ED-B1 rebinding stacks", file=F, targets=T,
         old="if b.ch == k\n", new="if b.ch == -1\n"),
    dict(id="ED-B2 a long sequence is bound under its first byte", file=F, targets=T,
         old="k = Int(p[len])", new="k = Int(p[1])"),
    dict(id="ED-B3 ESC is not stripped", file=F, targets=T,
         old="p = p[3:end]", new="p = p[1:end]"),
    dict(id="ED-B4 ten arguments pass", file=F, targets=T,
         old="length(av) >= EL_BIND_MAX_ARGS", new="length(av) > EL_BIND_MAX_ARGS"),
    dict(id="ED-U1 unwrap keeps the context", file=F, targets=T,
         old="delete!(_query_gd(ld).el_clist, ctx) ", new="nothing "),
]
