# UPSTREAM: swipl-devel packages/sgml/utf8.h @ 13697a6fbd5b
# UPSTREAM: swipl-devel packages/sgml/utf8.c @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2023, University of Amsterdam
#
# S13SG2 (packages/sgml/utf8.h, utf8.c): the package's own UTF-8 routines. `char *` is a `Vector{UInt8}` and
# an index; `UNICODE_MAX`, `VALID_CODE_POINT`, the surrogate tests and `utf16_encode` are the kernel's.
# DIVERGES (the file): the `SIZEOF_WCHAR_T == 2` branches (`utf16_put_char`, the surrogate halves of `put_wchar`,
# `get_wchar` and `get_wchar_r`) are not ported: `ichar` is 32 bits. `utf8_utf16strlen` is then `sgml_utf8_strlen`, which it calls.

# PORT: utf8.c sgml__utf8_get_char
"Decode the sequence at index `i` of `b` as Prolog does: `(next, chr)` (utf8.c)."
function sgml__utf8_get_char(b::Vector{UInt8}, i::Int)::Tuple{Int, Int}
    _, next, chr = _PL__utf8_code_point(b, i, 0)            # PL_utf8_code_point(&in, NULL, chr)
    return (next, chr)
end

# PORT: utf8.h utf8_get_char as sgml_utf8_get_char
"`(next, chr)` for the character at index `i`; the macro's one-byte path for ASCII (utf8.h)."
@inline function sgml_utf8_get_char(b::Vector{UInt8}, i::Int)::Tuple{Int, Int}
    c = _byte(b, i)
    return (c & 0x80) != 0 ? sgml__utf8_get_char(b, i) : (i + 1, c)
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
