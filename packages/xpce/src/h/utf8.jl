# UPSTREAM: swipl-devel packages/xpce/src/h/utf8.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2005-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# C moves pointers; here a text is a vector and a position from 1, and the functions return the next position.

# PORT: utf8.h UTF8_MALFORMED_REPLACEMENT
const UTF8_MALFORMED_REPLACEMENT = 0xfffd
# PORT: utf8.h ISUTF8_CB
ISUTF8_CB(c::Integer)::Bool = c & 0xc0 == 0x80        # Is continuation byte
# PORT: utf8.h ISUTF8_FB2
ISUTF8_FB2(c::Integer)::Bool = c & 0xe0 == 0xc0
# PORT: utf8.h ISUTF8_FB3
ISUTF8_FB3(c::Integer)::Bool = c & 0xf0 == 0xe0
# PORT: utf8.h ISUTF8_FB4
ISUTF8_FB4(c::Integer)::Bool = c & 0xf8 == 0xf0
# PORT: utf8.h UTF8_FBN
# SYNC: 11.1.0 xpce fcee90dfa
"""
Number of continuation bytes announced by first byte c, -1 if c does not start a sequence. UTF-8 has at most 3: no code point above U+10FFFF
needs more.
"""
UTF8_FBN(c::Integer)::Int =
    if c & 0x80 == 0
        0
    elseif ISUTF8_FB2(c)
        1
    elseif ISUTF8_FB3(c)
        2
    elseif ISUTF8_FB4(c)
        3
    else
        -1
    end
# PORT: utf8.h utf8_get_char
"`(chr, next) = utf8_get_char(in, i)`."
@inline utf8_get_char(in::AbstractVector{UInt8}, i::Int)::Tuple{Int, Int} =
    in[i] & 0x80 != 0 ? pce_utf8_get_char(in, i) : (Int(in[i]), i + 1)
# PORT: utf8.h utf8_put_char
"Stores `chr` from `out[i]` on and returns the next position."
@inline utf8_put_char(out::AbstractVector{UInt8}, i::Int, chr::Integer)::Int =
    chr < 0x80 ? (out[i]=chr; i + 1) : pce_utf8_put_char(out, i, Int(chr))

# PORT: utf8.h IS_UTF16_LEAD
IS_UTF16_LEAD(c::Integer)::Bool = c >= 0xD800 && c <= 0xDBFF
# PORT: utf8.h IS_UTF16_TRAIL
IS_UTF16_TRAIL(c::Integer)::Bool = c >= 0xDC00 && c <= 0xDFFF
# PORT: utf8.h IS_UTF16_SURROGATE
IS_UTF16_SURROGATE(c::Integer)::Bool = c >= 0xD800 && c <= 0xDFFF
# PORT: utf8.h VALID_CODE_POINT
VALID_CODE_POINT(c::Integer)::Bool = c >= 0 && c <= UNICODE_MAX && !IS_UTF16_SURROGATE(c)
# PORT: utf8.h utf16_decode
utf16_decode(lead::Integer, trail::Integer)::Int =
    ((Int(lead) - 0xD800) << 10) + (Int(trail) - 0xDC00) + 0x10000
# PORT: utf8.h utf16_encode
"`(lead, trail) = utf16_encode(c)`."
utf16_encode(c::Integer)::Tuple{Int, Int} =
    (((Int(c) - 0x10000) >> 10) + 0xD800, ((Int(c) - 0x10000) & 0x3FF) + 0xDC00)

# C's `SIZEOF_WCHAR_T == 2` (Windows) is the size of the vector's elements here: a text of `Cwchar_t` has 2 bytes for each on Windows,
# one of `charW` has 4 everywhere.

# PORT: utf8.h utf16_put_char
"Stores `chr` as one or two UTF-16 code units from `out[i]` on and returns the next position."
@inline function utf16_put_char(out::AbstractVector{<:Integer}, i::Int, chr::Integer)::Int
    if chr <= 0xffff
        out[i] = chr % eltype(out)
        return i + 1
    else
        l, t = utf16_encode(chr)
        out[i] = l % eltype(out)
        out[i + 1] = t % eltype(out)
        return i + 2
    end
end
# PORT: utf8.h put_wchar
"Stores `chr` in the wide text `out` from `out[i]` on and returns the next position."
@inline function put_wchar(out::AbstractVector{<:Integer}, i::Int, chr::Integer)::Int
    sizeof(eltype(out)) == 2 && return utf16_put_char(out, i, chr)

    out[i] = chr % eltype(out)
    return i + 1
end
# PORT: utf8.h get_wchar
"""
`(chr, next) = get_wchar(in, i)`: combines a surrogate pair. C reads the unit after a lead without a test, at the end that is the 0
behind the text; here the vector ends there.
"""
@inline function get_wchar(in::AbstractVector{<:Integer}, i::Int)::Tuple{Int, Int}
    c = Int(in[i] % Int32)

    if sizeof(eltype(in)) == 2 && IS_UTF16_LEAD(c) && i < length(in) &&
        IS_UTF16_TRAIL(in[i + 1])
        return (utf16_decode(c, in[i + 1]), i + 2)
    end

    return (c, i + 1)
end
