# ORIGINAL: S13LEAF6 — the rows of packages/semweb/unicode_map.jl, against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf6_unicode_map.jl"]
TARGETS = T
F = "packages/semweb/unicode_map.jl"

MUTANTS = [
    dict(id="LEAF6-um-size", file=F, targets=T, old="const RDF_UNICODE_MAP_SIZE = 128\n", new="const RDF_UNICODE_MAP_SIZE = 127\n"),
    dict(id="LEAF6-um-default", file=F, targets=T, old="UInt32[UInt32(code) << 8 for", new="UInt32[UInt32(code) << 7 for"),
    dict(id="LEAF6-um-slot", file=F, targets=T, old="map[parse(Int, code; base=16) + 1]", new="map[parse(Int, code; base=16) + 2]"),
    dict(id="LEAF6-um-beyond", file=F, targets=T, old="    return code << 8\n", new="    return code\n"),
    dict(id="LEAF6-um-index", file=F, targets=T, old="return ucoll_map[code + 1]\n    return", new="return ucoll_map[code]\n    return"),
    dict(id="LEAF6-um-latin", file=F, targets=T, old="sort_pointA(code::UInt32)::UInt32 = ucoll_map[code + 1]",
         new="sort_pointA(code::UInt32)::UInt32 = code << 8"),
]
