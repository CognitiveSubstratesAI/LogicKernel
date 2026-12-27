# ORIGINAL: S13CURI's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CURI.py — the mutation battery of S13CURI (library(uri): packages/clib/uri.c, its static-extension
# entry). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13curi_swipl.jl"]
TARGETS = T
U = "packages/clib/uri.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="UR-L1 library(uri) is no static extension", file=L, targets=T,
         old='("uri", install_uri)', new='("no_uri", install_uri)'),
    dict(id="UR-P1 a one character scheme is global", file=U, targets=T,
         old="if e > 1 && _uri_at(s, e) == Int(':')", new="if e > 0 && _uri_at(s, e) == Int(':')"),
    dict(id="UR-P2 urn is no special scheme", file=U, targets=T,
         old="ranges.is_urn = true\n", new="ranges.is_urn = false\n"),
    dict(id="UR-E1 lower case hexadecimal digits", file=U, targets=T,
         old="Int('A') - 10 + val", new="Int('a') - 10 + val"),
    dict(id="UR-E2 a plus is no space in a query value", file=U, targets=T,
         old="        elseif c == Int('+') && flags == ESC_QVALUE\n            s += 1\n            c = Int(' ')\n        else\n            s += 1\n        end\n        add_charbuf(cb, c)\n",
         new="        else\n            s += 1\n        end\n        add_charbuf(cb, c)\n"),
    dict(id="UR-E3 an encoded delimiter of a query is decoded", file=U, targets=T,
         old="if flags == ESC_QUERY &&", new="if flags == ESC_PATH &&"),
    dict(id="UR-N1 the scheme keeps its case", file=U, targets=T,
         old="l = Int(ccall(:towlower, Cuint, (Cuint,), c % Cuint))", new="l = Int(ccall(:towupper, Cuint, (Cuint,), c % Cuint))"),
    dict(id="UR-D1 /../ keeps the path part before it", file=U, targets=T,
         old="                    resize!(out, o)\n                    continue\n                end\n",
         new="                    continue\n                end\n"),
    dict(id="UR-Q1 pairs are joined by a semicolon", file=U, targets=T,
         old="add_charbuf(out, Int('&'))", new="add_charbuf(out, Int(';'))"),
    dict(id="UR-A1 a host with a colon gets no brackets", file=U, targets=T,
         old="if any(==(':' % UInt32), view(s, 1:n))", new="if any(==('@' % UInt32), view(s, 1:n))"),
    dict(id="UR-A2 a numeric port stays an atom", file=U, targets=T,
         old="if used == port.stop - port.start ", new="if used < 0 "),
    dict(id="UR-R1 a relative path is not merged with the base's", file=U, targets=T,
         old="                        add_verb_range_charbuf(pb, path)\n", new=""),
    dict(id="UR-R2 an empty relative path keeps no base query", file=U, targets=T,
         old="s_ranges.query.start >= 0 ? s_ranges.query : b_ranges.query", new="s_ranges.query"),
    dict(id="UR-I1 uri_iri normalises an IRI back without decoding", file=U, targets=T,
         old="return foreign_t(normalized(ld, IRI, URI, true, false))", new="return foreign_t(normalized(ld, IRI, URI, false, false))"),
    dict(id="UR-M1 an overlong two byte sequence is a character", file=U, targets=T,
         old="c1 & 0x1f), Int(0x80)", new="c1 & 0x1f), 0"),
    dict(id="UR-M2 an overlong three byte sequence is a character", file=U, targets=T,
         old="c1 & 0xf), Int(0x800)", new="c1 & 0xf), 0"),
]
