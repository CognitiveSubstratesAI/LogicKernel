# ORIGINAL: S13SG2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SG2.py — the mutation battery of packages/sgml/quote.c (packages/sgml/quote.jl) and its
# static-extension entry `sgml2pl`. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only, S13SG4): no mutant has a verdict yet.
T = ["test/library/test_s13sg2_swipl.jl"]
TARGETS = T
Q = "packages/sgml/quote.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="SG2-L1 sgml2pl is no static extension", file=L, targets=T,
         old='    ("sgml2pl", install_sgml2pl)', new='    ("sgml2pl_", install_sgml2pl)'),
    dict(id="SG2-A1 an attribute keeps its double quote", file=Q, targets=T,
         old="""'&' => "&amp;", '"' => "&quot;\"""", new="""'&' => "&amp;\""""),
    dict(id="SG2-C1 cdata keeps the ampersand", file=Q, targets=T,
         old="""const _SGML_CDATA_MAP = _sgml_quote_map('<' => "&lt;", '>' => "&gt;", '&' => "&amp;")""",
         new="""const _SGML_CDATA_MAP = _sgml_quote_map('<' => "&lt;", '>' => "&gt;")"""),
    dict(id="SG2-E1 ascii allows a byte above 127", file=Q, targets=T,
         old="return 0x7f % Int", new="return 0xff % Int"),
    dict(id="SG2-E2 unicode stops at latin 1", file=Q, targets=T,
         old="return 0x10ffff % Int", new="return 0xff % Int"),
    dict(id="SG2-N1 a name may start as it goes on", file=Q, targets=T,
         old="(map.class[c + 1] & sgml_CH_NMSTART) != 0 || return false",
         new="(map.class[c + 1] & sgml_CH_NAME) != 0 || return false"),
    dict(id="SG2-N2 the later characters of a byte name are not tested", file=Q, targets=T,
         old="(c > maxchr || (map.class[c + 1] & sgml_CH_NAME) == 0) && return false",
         new="c > maxchr && return false"),
    dict(id="SG2-I1 the local name starts at a digit", file=Q, targets=T,
         old="while p < e && (map.class[Int(s[p + 1]) + 1] & sgml_CH_NMSTART) == 0",
         new="while p < e && (map.class[Int(s[p + 1]) + 1] & sgml_CH_NAME) == 0"),
    dict(id="SG2-I2 a wide IRI is not split", file=Q, targets=T,
         old="is_xml_chname(map, Int(w[p])) || break", new="is_xml_chname(map, Int(w[p])) && break"),
    dict(id="SG2-T1 a character test is negated", file=Q, targets=T,
         old="return c !== nothing && test(c)", new="return c !== nothing && !test(c)"),
]
