# ORIGINAL: S13TTL3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13TTL3.py — the mutation battery of S13TTL3 (packages/semweb/turtle.c: the foreign predicates, local
# names and writers). Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
W = "test/library/test_s13ttl3_wb.jl"
S = "test/library/test_s13ttl_swipl.jl"
T = [W, S]
TARGETS = T
F = "packages/semweb/turtle.jl"

MUTANTS = [
    dict(id="TTP-1 a dot may end a local name", file=F, targets=T,
         old="j = ttl_skip_plx(s, i, e)\n        if j != 0\n            i = j\n            continue\n        end\n",
         new="j = ttl_skip_plx(s, i, e)\n        if j != 0\n            i = j\n            continue\n        end\n"
             "        c == Int('.') && return true\n"),
    dict(id="TTP-2 the prefix drops its separator", file=F, targets=T,
         old="(s[e] == UInt8('/') || s[e] == UInt8('#'))\n            e += 1",
         new="(s[e] == UInt8('/') || s[e] == UInt8('#'))\n            e += 0"),
    dict(id="TTP-3 the empty IRI has a prefix", file=F, targets=T,
         old="len > 0 || return FFALSE\n        e = len",
         new="len > 0 || return FTRUE\n        e = len"),
    dict(id="TTP-4 a carriage return or newline does not make a string long", file=F, targets=T,
         old="any(c -> c == UInt8('\\r') || c == UInt8('\\n'), view(narrow[2], 1:(narrow[1])))",
         new="any(c -> c == UInt8('\\r'), view(narrow[2], 1:(narrow[1])))"),
    dict(id="TTP-5 the chosen long flag is not answered", file=F, targets=T,
         old="if vwlong && !PL_unify_bool(ld, wlong, long)",
         new="if vwlong && !PL_unify_bool(ld, wlong, false)"),
    dict(id="TTP-6 a space stays in an IRI", file=F, targets=T,
         old="Int('`'), Int(' ')\n",
         new="Int('`')\n"),
    dict(id="TTP-7 control characters are written raw", file=F, targets=T,
         old="c <= 31 && return ttl_put_uesc(s, c)",
         new="c <= 31 && return Sputcode(c, s)"),
    dict(id="TTP-8 a set graph is not kept", file=F, targets=T,
         old="ts.current_graph = ttl_atom_resource(ld, ts, g)\n    return FTRUE",
         new="return FTRUE"),
    dict(id="TTP-9 a second graph does not replace the first", file=F, targets=T,
         old="r === nothing || return ttl_set_atom_resource(ld, r, g) ? FTRUE : FFALSE",
         new="r === nothing || return FTRUE"),
    dict(id="TTP-10 the auto format is answered as trig", file=F, targets=T,
         old='if ts.format == D_AUTO\n        :auto',
         new='if ts.format == D_AUTO\n        :trig'),
    dict(id="TTP-11 an unknown error mode is accepted", file=F, targets=T,
         old='PL_domain_error(ld, "on_error_option", on_error)',
         new="ts.on_error = E_WARNING"),
    dict(id="TTP-12 an unknown format is accepted", file=F, targets=T,
         old='PL_domain_error(ld, "format_option", format)',
         new="ts.format = D_AUTO"),
]
