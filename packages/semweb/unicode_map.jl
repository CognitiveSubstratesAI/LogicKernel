# UPSTREAM: swipl-devel packages/semweb/unicode_map.c @ 273ae2b588c1
# CLASS: code
# UPSTREAM NOTICE: none in packages/semweb/unicode_map.c (licence: the package's)
# The package is part of SWI-Prolog; an earlier header of this file named 2006-2015, University of Amsterdam, VU University Amsterdam (no upstream file
# carries that line in this form).
#
# S13RDF2: the collation table of the RDF database. The sort point of a character is `(base << 8) | variant`: characters
# with one base are the same letter without case and accents, the variant orders them.

# PORT: unicode_map.c UNICODE_MAP_SIZE as RDF_UNICODE_MAP_SIZE
# DIVERGES: renamed. unicode_map.c and pl-umap.c each have a `UNICODE_MAP_SIZE` of their own, and here both files are in one
# module.
const RDF_UNICODE_MAP_SIZE = 128

const _UNICODE_MAP_FILE = joinpath(@__DIR__, "unicode_map.txt")
include_dependency(_UNICODE_MAP_FILE)

# ORIGINAL: the reader of unicode_map.txt, which holds the entries of the C tables that are not `code << 8`.
"The sort points of the codes below `RDF_UNICODE_MAP_SIZE * 256`, each a little-endian UInt32 (`_ucoll_entry`)."
function _read_unicode_map(file::String)::String
    map = UInt32[UInt32(code) << 8 for code in 0:(RDF_UNICODE_MAP_SIZE * 256 - 1)]
    for line in eachline(file)
        startswith(line, '#') && continue
        code, value = split(line, ' ')
        map[parse(Int, code; base=16) + 1] = parse(UInt32, value; base=16)
    end
    bytes = UInt8[]
    for v in map, shift in 0:8:24
        push!(bytes, (v >> shift) % UInt8)
    end
    return String(bytes)
end

# PORT: unicode_map.c ucoll_map
# DIVERGES: one table of all pages, read from unicode_map.txt when the module is compiled; a page C leaves NULL has the
# entries sort_point answers for it. A String, as the maps of src/pl-umap.jl (frozen: no module-level mutable state).
"The sort point of each code below `RDF_UNICODE_MAP_SIZE * 256` (unicode_map.c)."
const ucoll_map = _read_unicode_map(_UNICODE_MAP_FILE)

# ORIGINAL: `ucoll_map[code]` of the C.
"The entry of `code` in `ucoll_map`."
function _ucoll_entry(code::UInt32)::UInt32
    at = 4 * Int(code)
    return UInt32(codeunit(ucoll_map, at + 1)) |
           (UInt32(codeunit(ucoll_map, at + 2)) << 8) |
           (UInt32(codeunit(ucoll_map, at + 3)) << 16) |
           (UInt32(codeunit(ucoll_map, at + 4)) << 24)
end

# PORT: unicode_map.c sort_point
"The sort point of the character `code` (unicode_map.c)."
function sort_point(code::UInt32)::UInt32
    code < RDF_UNICODE_MAP_SIZE * 256 && return _ucoll_entry(code)
    return code << 8
end

# PORT: unicode_map.c sort_pointA
"The sort point of the ISO Latin-1 character `code` (unicode_map.c)."
sort_pointA(code::UInt32)::UInt32 = _ucoll_entry(code)
