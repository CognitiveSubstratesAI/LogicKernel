# UPSTREAM: swipl-devel packages/xpce/src/txt/utf8.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2005-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# A pointer into a text is a vector and a position from 1 (h/utf8.jl). C reads the 0 that ends every text; a read past the
# vector gives that 0 here.

"C's `in[i]`, 0 behind the last byte."
@inline _byteat(in_::AbstractVector{UInt8}, i::Int)::Int =
    i <= length(in_) ? Int(in_[i]) : 0

"utf8.c utf8_min_code: the least code point that needs this number of continuation bytes."
const utf8_min_code = (0, 0x80, 0x800, 0x10000)

# PORT: utf8.c F_UTF8_GET_CHAR as pce_utf8_get_char
# SYNC: 11.1.0 xpce fcee90dfa 4f9d5306e
"""
`(chr, next) = pce_utf8_get_char(in, at)`: the character that starts at `in[at]` and the position after it.

Only the shortest encoding of a code point up to UNICODE_MAX is valid. An invalid sequence decodes as its first byte, which is consumed, as
Prolog does for text. A surrogate is replaced by U+FFFD. The decoder stops at the first byte that is not a continuation byte. Callers that
decode a part of a text must make sure the sequence is complete (see UTF8_FBN()).

C calls the kernel's PL_utf8_code_point() here; xpce also loads without the kernel, so that function is written out.
"""
function pce_utf8_get_char(in_::AbstractVector{UInt8}, at::Int)::Tuple{Int, Int}
    c = _byteat(in_, at)

    c < 0xc0 && return (c, at + 1)                     # ASCII or a stray continuation
    if c < 0xe0
        code = c & 0x1f
        n = 1
    elseif c < 0xf0
        code = c & 0x0f
        n = 2
    elseif c < 0xf8
        code = c & 0x07
        n = 3
    else
        return (c, at + 1)
    end

    for k in 1:n
        b = _byteat(in_, at + k)
        ISUTF8_CB(b) || return (c, at + 1)             # also stops at the 0-byte
        code = (code << 6) | (b & 0x3f)
    end

    # longer than needed or too large
    (code < utf8_min_code[n + 1] || code > UNICODE_MAX) && return (c, at + 1)

    return (IS_UTF16_SURROGATE(code) ? Int(UTF8_MALFORMED_REPLACEMENT) : code, at + n + 1)
end

# PORT: utf8.c F_UTF8_PUT_CHAR as pce_utf8_put_char
"Stores `chr` as UTF-8 from `out[at]` on and returns the position after it."
function pce_utf8_put_char(out::AbstractVector{UInt8}, at::Int, chr::Int)::Int
    if chr < 0x80
        out[at] = chr % UInt8
        at += 1
    elseif chr < 0x800
        out[at] = (0xc0 | ((chr >> 6) & 0x1f)) % UInt8
        out[at + 1] = (0x80 | (chr & 0x3f)) % UInt8
        at += 2
    elseif chr < 0x10000
        out[at] = (0xe0 | ((chr >> 12) & 0x0f)) % UInt8
        out[at + 1] = (0x80 | ((chr >> 6) & 0x3f)) % UInt8
        out[at + 2] = (0x80 | (chr & 0x3f)) % UInt8
        at += 3
    elseif chr < 0x200000
        out[at] = (0xf0 | ((chr >> 18) & 0x07)) % UInt8
        out[at + 1] = (0x80 | ((chr >> 12) & 0x3f)) % UInt8
        out[at + 2] = (0x80 | ((chr >> 6) & 0x3f)) % UInt8
        out[at + 3] = (0x80 | (chr & 0x3f)) % UInt8
        at += 4
    elseif chr < 0x4000000
        out[at] = (0xf8 | ((chr >> 24) & 0x03)) % UInt8
        out[at + 1] = (0x80 | ((chr >> 18) & 0x3f)) % UInt8
        out[at + 2] = (0x80 | ((chr >> 12) & 0x3f)) % UInt8
        out[at + 3] = (0x80 | ((chr >> 6) & 0x3f)) % UInt8
        out[at + 4] = (0x80 | (chr & 0x3f)) % UInt8
        at += 5
    elseif chr % UInt32 < 0x80000000
        out[at] = (0xfc | ((chr >> 30) & 0x01)) % UInt8
        out[at + 1] = (0x80 | ((chr >> 24) & 0x3f)) % UInt8
        out[at + 2] = (0x80 | ((chr >> 18) & 0x3f)) % UInt8
        out[at + 3] = (0x80 | ((chr >> 12) & 0x3f)) % UInt8
        out[at + 4] = (0x80 | ((chr >> 6) & 0x3f)) % UInt8
        out[at + 5] = (0x80 | (chr & 0x3f)) % UInt8
        at += 6
    end

    return at
end

# PORT: utf8.c F_UTF8_STRLEN as pce_utf8_strlen
"Number of characters in the first `len` bytes of `s`."
function pce_utf8_strlen(s::AbstractVector{UInt8}, len::Int)::Int
    at = 1
    l = 0

    while at <= len
        _, at = utf8_get_char(s, at)
        l += 1
    end

    return l
end

# PORT: utf8.c F_UTF8_ENCLENW as pce_utf8_enclenW
"Number of bytes the first `len` characters of `s` take as UTF-8."
function pce_utf8_enclenW(s::AbstractVector{<:Union{charW, Cwchar_t}}, len::Int)::Int
    out = zeros(UInt8, 10)
    n = 0
    i = 1

    while i <= len
        c, i = get_wchar(s, i)                         # combines UTF-16 surrogate pairs
        n += pce_utf8_put_char(out, 1, c) - 1
    end

    return n
end

# PORT: utf8.c F_UTF8_ENCLENA as pce_utf8_enclenA
"Number of bytes the first `len` ISO Latin-1 characters of `s` take as UTF-8."
function pce_utf8_enclenA(s::AbstractVector{UInt8}, len::Int)::Int
    out = zeros(UInt8, 10)
    n = 0

    for i in 1:len
        n += pce_utf8_put_char(out, 1, Int(s[i])) - 1
    end

    return n
end
