# UPSTREAM: swipl-devel packages/semweb/xsd.c @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/xsd.h @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2017, VU University Amsterdam
#
# S13RDF2: the numeric XML Schema types and the order of their literals. `URL_xsd` and decimal_dot, the same in both C
# files, are packages/sgml/xsd.jl's.

# PORT: xsd.h xsd_primary as XSD_NONNUMERIC
const XSD_NONNUMERIC = 0
const XSD_INTEGER = 1
const XSD_DECIMAL = 2
const XSD_DOUBLE = 3

# PORT: xsd.h xsd_type
# DIVERGES: no `url_atom`: is_numeric_type compares the text, so there is no atom to make once per process (xsd_init).
"A numeric XML Schema type (xsd.h)."
struct xsd_type
    url::String                             # URL
    primary::Int                            # primary type, XSD_*
    min_value::Int64                        # min for restricted integers
    max_value::Int64                        # max for restricted integers
end

# PORT: xsd.c xsd_types
"The numeric types, with C's bounds: 0, 0 is none (xsd.c)."
const xsd_types = (
    xsd_type(URL_xsd * "byte", XSD_INTEGER, -128, 127),
    xsd_type(URL_xsd * "double", XSD_DOUBLE, 0, 0),
    xsd_type(URL_xsd * "decimal", XSD_DECIMAL, 0, 0),
    xsd_type(URL_xsd * "int", XSD_INTEGER, -2147483648, 2147483647),
    xsd_type(URL_xsd * "integer", XSD_INTEGER, 0, 0),
    xsd_type(URL_xsd * "long", XSD_INTEGER, 0, 0),
    xsd_type(URL_xsd * "negativeInteger", XSD_INTEGER, 0, -1),
    xsd_type(URL_xsd * "nonPositiveInteger", XSD_INTEGER, 0, 0),
    xsd_type(URL_xsd * "positiveInteger", XSD_INTEGER, 1, 0),
    xsd_type(URL_xsd * "short", XSD_INTEGER, -32768, 32767),
    xsd_type(URL_xsd * "unsignedByte", XSD_INTEGER, 0, 255),
    xsd_type(URL_xsd * "unsignedInt", XSD_INTEGER, 0, 4294967295),
    xsd_type(URL_xsd * "unsignedLong", XSD_INTEGER, 0, 0),
    xsd_type(URL_xsd * "unsignedShort", XSD_INTEGER, 0, 65535)
)

# PORT: xsd.c is_numeric_type
# DIVERGES: as xsd_type. C compares atoms, so 0, the type of `literal(type(_, _))` with an unbound type, equals none of them.
"The primary type of the type `type`, `XSD_NONNUMERIC` if it is not numeric (xsd.c)."
function is_numeric_type(ld::PL_local_data, type::word)::Int
    type == 0 && return XSD_NONNUMERIC
    x = atomValue(ld.atoms, type)
    (x.type === ucs_atom || (x.type.flags & PL_BLOB_TEXT) == 0) && return XSD_NONNUMERIC
    for t in xsd_types
        ncodeunits(t.url) == x.length && _is_xsd_url(t.url, x.name) && return t.primary
    end
    return XSD_NONNUMERIC
end

# ORIGINAL: C compares atoms.
"Whether `name` starts with the bytes of `url`; from the end, where the types differ."
function _is_xsd_url(url::String, name::Vector{UInt8})::Bool
    for i in ncodeunits(url):-1:1
        codeunit(url, i) == name[i] || return false
    end
    return true
end

# PORT: xsd.c strtod_C
# DIVERGES: returns the value and whether the whole text was read, where C writes `*eptr`; the text is always copied.
"The float the text `in` starts with, its decimal mark a dot in every locale (xsd.c)."
function strtod_C(in::rdf_text)::Tuple{Float64, Bool}
    n = _zlen(in)
    fs = in.bytes[1:n]
    dot = decimal_dot()
    dot != UInt8('.') && replace!(fs, UInt8('.') => dot)
    v, e, _ = _strtod(fs, 1)
    return (v, e == n + 1)                                      # !*eptr
end

# ORIGINAL: the C library's `strcmp`, of which C's callers use the sign.
"Compare the bytes of `s1` from offset `i1` with those of `s2` from `i2`, up to a zero: -1, 0 or 1."
function _rdf_strcmp(s1::rdf_text, i1::Int, s2::rdf_text, i2::Int)::Int
    while true
        c1 = rdf_fetch(s1, i1)
        c2 = rdf_fetch(s2, i2)
        c1 == c2 || return c1 < c2 ? -1 : 1
        c1 == 0 && return 0
        i1 += 1
        i2 += 1
    end
end

# PORT: xsd.c xsd_compare_numeric
# DIVERGES: a text is an `rdf_text` that is not wide; of `strcmp`'s value only the sign is kept.
"Compare the texts of two numbers by value: integers digit by digit, else as floats; negative, 0 or positive (xsd.c)."
function xsd_compare_numeric(type1::Int, s1::rdf_text, type2::Int, s2::rdf_text)::Int
    if type1 == XSD_INTEGER && type2 == XSD_INTEGER
        minus = UInt32('-')
        i1 = 0
        i2 = 0
        mul = 1
        rdf_fetch(s1, 0) == minus && rdf_fetch(s2, 0) != minus && return -1
        rdf_fetch(s2, 0) == minus && rdf_fetch(s1, 0) != minus && return 1
        if rdf_fetch(s1, 0) == minus && rdf_fetch(s2, 0) == minus
            i1 += 1
            i2 += 1
            mul = -1
        end
        rdf_fetch(s1, i1) == UInt32('+') && (i1 += 1)
        rdf_fetch(s2, i2) == UInt32('+') && (i2 += 1)
        while rdf_fetch(s1, i1) == UInt32('0')
            i1 += 1
        end
        while rdf_fetch(s2, i2) == UInt32('0')
            i2 += 1
        end
        l1 = _zlen(s1) - i1
        l2 = _zlen(s2) - i2
        l1 != l2 && return (l1 < l2 ? -1 : 1) * mul
        return _rdf_strcmp(s1, i1, s2, i2) * mul
    end
    v1, all1 = strtod_C(s1)
    v2, all2 = strtod_C(s2)
    all1 && all2 && return if v1 < v2
        -1
    elseif v1 > v2
        1
    else
        0
    end
    return _rdf_strcmp(s1, 0, s2, 0)
end

# PORT: xsd.c cmp_xsd_info
"Compare the text of `v1`, a number of type `type1`, with that of the atom `v2` of type `type2` (xsd.c)."
function cmp_xsd_info(
    ld::PL_local_data, type1::Int, v1::rdf_atom_info, type2::Int, v2::word
)::Int
    if fill_atom_info(ld, v1) && !v1.text.wide
        t2 = fetch_atom_text(ld, v2)
        t2.wide || return xsd_compare_numeric(type1, v1.text, type2, t2)
    end
    return v1.handle < v2 ? -1 : 1                              # == already covered
end
