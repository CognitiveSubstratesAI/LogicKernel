# ORIGINAL: S13LEAF6 — the rows of packages/sgml/xml_unicode.jl, against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf6_xml_unicode.jl"]
TARGETS = T
F = "packages/sgml/xml_unicode.jl"

MUTANTS = [
    dict(id="LEAF6-xml-low", file=F, targets=T, old="        if c < r[1]\n", new="        if c <= r[1]\n"),
    dict(id="LEAF6-xml-high", file=F, targets=T, old="        elseif c > r[2]\n", new="        elseif c >= r[2]\n"),
    dict(id="LEAF6-xml-loop", file=F, targets=T, old="    while lo <= hi\n", new="    while lo < hi\n"),
    dict(id="LEAF6-xml-hit", file=F, targets=T, old="            return true\n", new="            return false\n"),
    dict(id="LEAF6-xml-ideo", file=F, targets=T, old="(Int32(0x4e00), Int32(0x9fa5))", new="(Int32(0x4e00), Int32(0x9fa4))"),
    dict(id="LEAF6-xml-comb", file=F, targets=T, old="(Int32(0x0300), Int32(0x0345))", new="(Int32(0x0300), Int32(0x0346))"),
    dict(id="LEAF6-xml-digit", file=F, targets=T,
         old="xml_digit(c::Int)::Bool = _sgml_in_ranges(_SGML_XML_DIGIT, c)",
         new="xml_digit(c::Int)::Bool = _sgml_in_ranges(_SGML_XML_EXTENDER, c)"),
]
