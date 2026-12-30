# UPSTREAM: swipl-devel packages/sgml/sgmldefs.h @ 53077a4ec574
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2013, University of Amsterdam
#
# S13SG2 (packages/sgml/sgmldefs.h): the character type and the limits of the sgml package.
#
# DIVERGES (the file): (1) `wchar_t` is 32 bits (Linux), held unsigned: `ichar` is `UInt32`, one element per code point;
# (2) an `ichar *` is a `Vector{UInt32}` or a view of one (`ichars`, the pointer `s + k` is `@view s[k+1:end]`);
# the string ends at the first 0 or at the end of the vector (`sgml_at`).

# PORT: sgmldefs.h ichar
const ichar = UInt32

"An `ichar *`: a buffer of code points, or a view of one from some position."
const ichars = Union{
    Vector{UInt32}, SubArray{UInt32, 1, Vector{UInt32}, Tuple{UnitRange{Int}}, true}
}

"`s[i-1]` of the C string `s`: the code point at index `i`, or 0 past the end of the vector."
@inline sgml_at(s::ichars, i::Int)::UInt32 = i <= length(s) ? @inbounds(s[i]) : UInt32(0)

# PORT: sgmldefs.h INPUT_CHARSET_SIZE
const INPUT_CHARSET_SIZE = 256
# PORT: sgmldefs.h SYMBOLHASHSIZE
const SYMBOLHASHSIZE = 256
# PORT: sgmldefs.h MAXSTRINGLEN
const MAXSTRINGLEN = 4096
# PORT: sgmldefs.h MAXNMLEN
const MAXNMLEN = 256
# PORT: sgmldefs.h MAXDECL
const MAXDECL = 10240
# PORT: sgmldefs.h MAXATTELEM
const MAXATTELEM = 256
# PORT: sgmldefs.h MAXNAMEGROUP
const MAXNAMEGROUP = 256
# PORT: sgmldefs.h MAX_ENTITY_DEPTH
const MAX_ENTITY_DEPTH = 64                     # max nesting of entities
# PORT: sgmldefs.h MAX_ENTITY_EXPANSION
const MAX_ENTITY_EXPANSION = 10000000           # default max nested expansion
# PORT: sgmldefs.h MAXMAPLEN
const MAXMAPLEN = 32
# PORT: sgmldefs.h SHORTENTITYFILE
const SHORTENTITYFILE = 100
# PORT: sgmldefs.h SHORTMAP_SIZE
const SHORTMAP_SIZE = 256
# PORT: sgmldefs.h LF
const LF = 10
# PORT: sgmldefs.h CR
const CR = 13
