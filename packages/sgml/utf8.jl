# UPSTREAM: swipl-devel packages/sgml/utf8.h @ 8161f403ecdb
# UPSTREAM: swipl-devel packages/sgml/utf8.c @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2023, University of Amsterdam
#
# S13SG2 (packages/sgml/utf8.h, utf8.c): the package's own UTF-8 routines. `char *` is a `Vector{UInt8}` and
# an index; `UNICODE_MAX`, `VALID_CODE_POINT`, the surrogate tests and `utf16_encode` are the kernel's.
# DIVERGES (the file): the `SIZEOF_WCHAR_T == 2` branches (`utf16_put_char`, the surrogate halves of `put_wchar`,
# `get_wchar` and `get_wchar_r`) are not ported: `ichar` is 32 bits.

# The byte at index `i`, 0 past the end (the closing NUL of the C string).
@inline _sgml_byte(b::Vector{UInt8}, i::Int)::UInt8 =
    i <= length(b) ? @inbounds(b[i]) : 0x00
@inline _sgml_cont(b::Vector{UInt8}, i::Int)::Bool = (_sgml_byte(b, i) & 0xc0) == 0x80
@inline _sgml_val(b::Vector{UInt8}, i::Int, s::Int)::Int = Int(_sgml_byte(b, i) & 0x3f) << s

# PORT: utf8.c sgml__utf8_get_char
# A byte that starts no sequence is returned as a signed `char`, hence negative above 0x7f.
"Decode the sequence at index `i` of `b`: `(next, chr)`."
function sgml__utf8_get_char(b::Vector{UInt8}, i::Int)::Tuple{Int, Int}
    c = Int(_sgml_byte(b, i))
    if (c & 0xe0) == 0xc0 && _sgml_cont(b, i + 1)                                     # 2-byte, 0x80-0x7ff
        return (i + 2, ((c & 0x1f) << 6) | _sgml_val(b, i + 1, 0))
    end
    if (c & 0xf0) == 0xe0 && _sgml_cont(b, i + 1) && _sgml_cont(b, i + 2)             # 3-byte, 0x800-0xffff
        return (i + 3, ((c & 0xf) << 12) | _sgml_val(b, i + 1, 6) | _sgml_val(b, i + 2, 0))
    end
    if (c & 0xf8) == 0xf0 && _sgml_cont(b, i + 1) && _sgml_cont(b, i + 2) &&
        _sgml_cont(b, i + 3)
        return (
            i + 4,
            ((c & 0x7) << 18) | _sgml_val(b, i + 1, 12) | _sgml_val(b, i + 2, 6) |
            _sgml_val(b, i + 3, 0)
        )
    end
    if (c & 0xfc) == 0xf8 && _sgml_cont(b, i + 1) && _sgml_cont(b, i + 2) &&
        _sgml_cont(b, i + 3) &&
        _sgml_cont(b, i + 4)
        return (
            i + 5,
            ((c & 0x3) << 24) | _sgml_val(b, i + 1, 18) | _sgml_val(b, i + 2, 12) |
            _sgml_val(b, i + 3, 6) | _sgml_val(b, i + 4, 0)
        )
    end
    if (c & 0xfe) == 0xfc && _sgml_cont(b, i + 1) && _sgml_cont(b, i + 2) &&
        _sgml_cont(b, i + 3) &&
        _sgml_cont(b, i + 4) && _sgml_cont(b, i + 5)
        return (
            i + 4,
            ((c & 0x1) << 30) | _sgml_val(b, i + 1, 24) | _sgml_val(b, i + 2, 18) |    # `in+4` as in C
            _sgml_val(b, i + 3, 12) | _sgml_val(b, i + 4, 6) | _sgml_val(b, i + 5, 0)
        )
    end
    return (i + 1, Int(_sgml_byte(b, i) % Int8))
end

# PORT: utf8.h utf8_get_char as sgml_utf8_get_char
"`(next, chr)` for the character at index `i`; the macro's one-byte path for ASCII (utf8.h)."
@inline function sgml_utf8_get_char(b::Vector{UInt8}, i::Int)::Tuple{Int, Int}
    c = _sgml_byte(b, i)
    return (c & 0x80) != 0 ? sgml__utf8_get_char(b, i) : (i + 1, Int(c))
end

# ORIGINAL: the statement `*out++ = 0x80|((chr>>s)&0x3f);` of the C.
"Append the continuation byte of `chr` for the bits from `s`."
function _sgml_put_cont(out::Vector{UInt8}, chr::Int, s::Int)::Nothing
    push!(out, (0x80 | ((chr >> s) & 0x3f)) % UInt8)
    return nothing
end

# PORT: utf8.c sgml_utf8_put_char
# `utf8_put_char` (utf8.h) pushes the ASCII byte inline; this one covers both.
"Append the UTF-8 bytes of `chr` to `out` (utf8.c)."
function sgml_utf8_put_char(out::Vector{UInt8}, chr::Int)::Nothing
    if chr < 0x80
        push!(out, chr % UInt8)
    elseif chr < 0x800
        push!(out, (0xc0 | ((chr >> 6) & 0x1f)) % UInt8)
        _sgml_put_cont(out, chr, 0)
    elseif chr < 0x10000
        push!(out, (0xe0 | ((chr >> 12) & 0x0f)) % UInt8)
        _sgml_put_cont(out, chr, 6)
        _sgml_put_cont(out, chr, 0)
    elseif chr < 0x200000
        push!(out, (0xf0 | ((chr >> 18) & 0x07)) % UInt8)
        _sgml_put_cont(out, chr, 12)
        _sgml_put_cont(out, chr, 6)
        _sgml_put_cont(out, chr, 0)
    elseif chr < 0x4000000
        push!(out, (0xf8 | ((chr >> 24) & 0x03)) % UInt8)
        _sgml_put_cont(out, chr, 18)
        _sgml_put_cont(out, chr, 12)
        _sgml_put_cont(out, chr, 6)
        _sgml_put_cont(out, chr, 0)
    elseif (chr % UInt32) < 0x80000000
        push!(out, (0xfc | ((chr >> 30) & 0x01)) % UInt8)
        _sgml_put_cont(out, chr, 24)
        _sgml_put_cont(out, chr, 18)
        _sgml_put_cont(out, chr, 12)
        _sgml_put_cont(out, chr, 6)
        _sgml_put_cont(out, chr, 0)
    end
    return nothing
end

# PORT: utf8.c sgml_utf8_strlen
"The number of characters in the `len` bytes of `s` from index `i` (utf8.c)."
function sgml_utf8_strlen(s::Vector{UInt8}, i::Int, len::Int)::Int
    e = i + len
    l = 0
    while i < e
        i, _ = sgml_utf8_get_char(s, i)
        l += 1
    end
    return l
end
