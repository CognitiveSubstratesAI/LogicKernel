# UPSTREAM: swipl-devel packages/xpce/src/txt/i18n.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2005-2025, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# These functions translate CharArray (PceString, Name) into a format suitable to drive operating- or windowsystem calls,
# such as accessing filenames, window titles, etc.
#
# Both UTF-8 and locale-defined multibyte strings are not designed to deal with embedded 0-bytes and APIs generally accept
# 0-terminated strings. Only for wide-character arrays we work with sizes.
#
#   * MB: CTYPE Locale defined translation
#   * UTF-8: Well known UTF-8 encoding of UNICODE
#   * WC: wchar_t representation of UNICODE
#
# C returns pointers into a ring of RING_SIZE buffers. The bytes are gathered in the same ring here; the result is a String
# or a vector of its own, so it lives as long as it is used.

# ── RING ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: i18n.c RING_SIZE
const RING_SIZE = 16

# PORT: i18n.c MB_LEN_MAX
const MB_LEN_MAX = 16              # of the C library: <limits.h>

# PORT: i18n.c rcell
mutable struct rcell
    data::Vector{UInt8}            # actual data
    bufp::Int                      # position in data, from 1
    limitp::Int                    # position after the end
    allocated::Int                 # bytes allocated
end

"The changing statics of i18n.c."
mutable struct i18n_state
    const ring::Vector{rcell}
    ring_index::Int
end
const S_i18n = i18n_state([rcell(UInt8[], 1, 1, 0) for _ in 1:RING_SIZE], 0)

# PORT: i18n.c find_ring
@pce function find_ring()::rcell
    c = S_i18n.ring[S_i18n.ring_index + 1]
    S_i18n.ring_index += 1

    S_i18n.ring_index == RING_SIZE && (S_i18n.ring_index = 0)

    if c.allocated == 0 || c.allocated >= 4096
        c.allocated = 256
        c.data = zeros(UInt8, c.allocated)
    end
    c.bufp = 1
    c.limitp = c.allocated + 1

    return c
end

# PORT: i18n.c roomBuffer
@pce function roomBuffer(c::rcell, room::Int)::Nothing
    while c.bufp + room > c.limitp
        c.allocated *= 2
        resize!(c.data, c.allocated)
        c.limitp = c.allocated + 1
    end
end

# PORT: i18n.c addByte
@pce function addByte(c::rcell, byte::Int)::Nothing
    roomBuffer(c, 1)

    c.data[c.bufp] = byte % UInt8
    c.bufp += 1
end

"The bytes written before the 0 that `addByte` or `wcrtomb` put last, as C's `char *`."
_ringtext(c::rcell)::String = String(c.data[1:(c.bufp - 2)])

"The bytes of a narrow text as they are, as C's `(char *)str->s_textA`."
_rawtext(str::PceString)::String =
    String(str.s_textA[(str.offset + 1):(str.offset + str.s_size)])

# ── CHARARRAY --> ────────────────────────────────────────────────────────────────────────────────────────

# PORT: i18n.c stringToUTF8
@pce function stringToUTF8(str::PceString, olen::Union{Nothing, Ref{Int}})::String
    if isstrA(str)
        s = 0
        e = str.s_size

        while s < e                                    # do we need conversion
            str_fetchA(str, s) & 0x80 != 0 && break
            s += 1
        end
        if s == e
            olen !== nothing && (olen[] = str.s_size)
            return _rawtext(str)                       # no
        end

        out = find_ring()
        for i in 0:(e - 1)
            roomBuffer(out, 2)                         # max bytes per UTF-8 < 256

            out.bufp = utf8_put_char(out.data, out.bufp, str_fetchA(str, i))
        end
    else
        out = find_ring()
        for i in 0:(str.s_size - 1)
            c = str_fetchW(str, i)

            roomBuffer(out, 6)                         # max bytes per UTF-8
            out.bufp = utf8_put_char(out.data, out.bufp, c)
        end
    end

    olen !== nothing && (olen[] = out.bufp - 1)
    addByte(out, 0)

    return _ringtext(out)
end

"C's `wcrtomb(&out[at], wc, ps)`: the number of bytes, -1 if `wc` has no form in the locale."
function _wcrtomb(out::Vector{UInt8}, at::Int, wc::Int, mbs::Vector{UInt8})::Int
    return GC.@preserve out mbs begin
        rc = @ccall wcrtomb(
            pointer(out, at)::Ptr{UInt8}, (wc % Cwchar_t)::Cwchar_t,
            pointer(mbs)::Ptr{Cvoid}
        )::Csize_t
        rc % Int
    end
end

"C's `mbstate_t mbs` set to 0; no C library uses more than 128 bytes."
_mbstate()::Vector{UInt8} = zeros(UInt8, 128)

# PORT: i18n.c stringToMB
"""
`nothing` if a character has no form in the locale. A narrow text comes back as its own bytes: C's test loop runs to the
end of the text, and then the text is returned as it is.
"""
@pce function stringToMB(str::PceString)::Union{Nothing, String}
    mbs = _mbstate()

    if isstrA(str)
        b = zeros(UInt8, MB_LEN_MAX)

        for i in 0:(str.s_size - 1)                    # do we need conversion?
            rc = _wcrtomb(b, 1, str_fetchA(str, i), mbs)
            rc == 1 && b[1] == str_fetchA(str, i) && continue
            rc == -1 && return nothing                 # cannot convert
        end
        return _rawtext(str)                           # no
    else
        out = find_ring()
        for i in 0:(str.s_size - 1)
            roomBuffer(out, MB_LEN_MAX)

            # wcrtomb takes a wchar_t.  When charW is wider than wchar_t the cast truncates SMP code points; the
            # platform's locale codepage cannot represent them anyway.
            rc = _wcrtomb(out.data, out.bufp, str_fetchW(str, i), mbs)
            rc == -1 && return nothing
            out.bufp += rc
        end
    end

    roomBuffer(out, MB_LEN_MAX + 1)                    # add restore state + 0-byte
    rc = _wcrtomb(out.data, out.bufp, 0, mbs)
    rc == -1 && return nothing
    out.bufp += rc

    return _ringtext(out)
end

# PORT: i18n.c charArrayToCharW
"""
Widen a CharArray to charW (one Unicode code point per slot).

Used by internal code that operates on charW directly (regex, etc.). A wide text is returned as the vector it lies in if it
starts there.
"""
@pce function charArrayToCharW(ca::CharArray, len::Union{Nothing, Ref{Int}})::Vector{charW}
    str = ca.data

    len !== nothing && (len[] = str.s_size)
    if isstrA(str)
        o = zeros(charW, str.s_size + 1)

        for i in 0:(str.s_size - 1)
            o[i + 1] = str_fetchA(str, i)
        end

        return o
    else
        str.offset == 0 && return str.s_textW
        return str.s_textW[(str.offset + 1):(str.offset + str.s_size)]
    end
end

# PORT: i18n.c charArrayToWC
@pce function charArrayToWC(
    ca::CharArray, len::Union{Nothing, Ref{Int}}
)::Vector{Cwchar_t}
    str = ca.data

    if isstrA(str)
        o = zeros(Cwchar_t, str.s_size + 1)

        for i in 0:(str.s_size - 1)
            o[i + 1] = str_fetchA(str, i)
        end

        len !== nothing && (len[] = str.s_size)
        return o
    else
        # Wide string: charW → wchar_t.  When charW is wider than wchar_t (Windows) this is surrogate-encoded.
        w = charW_to_wchar(@view str.s_textW[(str.offset + 1):(str.offset + str.s_size)])
        len !== nothing && (len[] = length(w))
        return push!(w, 0)
    end
end

# PORT: i18n.c charArrayToUTF8
@pce function charArrayToUTF8(ca::CharArray)::String
    return stringToUTF8(ca.data, nothing)
end

# PORT: i18n.c charArrayToMB
@pce function charArrayToMB(ca::CharArray)::Union{Nothing, String}
    return stringToMB(ca.data)
end

# PORT: i18n.c nameToMB
@pce function nameToMB(nm::Name)::Union{Nothing, String}
    return stringToMB(nm.data)
end

# PORT: i18n.c nameToUTF8
@pce function nameToUTF8(nm::Name)::String
    return stringToUTF8(nm.data, nothing)
end

# PORT: i18n.c nameToWC
@pce function nameToWC(nm::Name, len::Union{Nothing, Ref{Int}})::Vector{Cwchar_t}
    return charArrayToWC(nm, len)
end

# ── <-- NAME ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: i18n.c UTF8ToCharArray
@pce function UTF8ToCharArray(utf8::String, asname::Bool)::PceAny
    in_ = codeunits(utf8)
    e = length(in_)

    if !any(c -> c & 0x80 != 0, in_)                   # simple ASCII string
        if asname
            return CtoName(utf8)
        else
            return CtoString(utf8)
        end
    end

    at = 1
    len = 0
    wide = false
    while at <= e
        chr, at = utf8_get_char(in_, at)
        chr > 0xff && (wide = true)
        len += 1
    end

    s = PceString()
    at = 1
    if wide
        # DIVERGES: C's `ws` is an array of wchar_t. Here it is charW, one element for each of the `len` characters on Windows too.
        ws = zeros(charW, len + 1)
        o = 1

        while at <= e
            chr, at = utf8_get_char(in_, at)
            o = put_wchar(ws, o, chr)
        end

        str_set_n_wchar(s, len, ws)
    else
        as = zeros(charA, len + 1)

        for i in 1:len
            chr, at = utf8_get_char(in_, at)
            as[i] = chr % charA
        end

        str_set_n_ascii(s, len, as)
    end

    return asname ? StringToName(s) : StringToString(s)
end

# PORT: i18n.c UTF8ToName
@pce function UTF8ToName(utf8::String)::Union{Nothing, Name}
    return UTF8ToCharArray(utf8, true)
end

# PORT: i18n.c UTF8ToString
@pce function UTF8ToString(utf8::String)::Union{Nothing, StringObj}
    return UTF8ToCharArray(utf8, false)
end

"""
C's `mbsrtowcs(NULL, &in, 0, &mbs)` for the length and then the call that fills the text: `nothing` if `text` (with its 0)
is no multibyte string of the locale.
"""
function _mbsrtowcs(text::Vector{UInt8})::Union{Nothing, Vector{Cwchar_t}}
    return GC.@preserve text begin
        mbs = _mbstate()
        in_ = Ref{Ptr{UInt8}}(pointer(text))
        rc = @ccall mbsrtowcs(
            C_NULL::Ptr{Cwchar_t}, in_::Ref{Ptr{UInt8}}, 0::Csize_t, mbs::Ptr{UInt8}
        )::Csize_t
        if rc == typemax(Csize_t)
            nothing
        else
            ws = zeros(Cwchar_t, Int(rc) + 1)
            fill!(mbs, 0x00)
            in_[] = pointer(text)
            @ccall mbsrtowcs(
                ws::Ptr{Cwchar_t}, in_::Ref{Ptr{UInt8}}, length(ws)::Csize_t,
                mbs::Ptr{UInt8}
            )::Csize_t
            ws
        end
    end
end

# PORT: i18n.c MBToName
@pce function MBToName(mb::String)::Union{Nothing, Name}
    ws = _mbsrtowcs(cstr(mb))

    if ws !== nothing
        s = PceString()

        str_set_n_wchar(s, length(ws) - 1, ws)

        return StringToName(s)
    end

    return nothing
end

# PORT: i18n.c WCToName
"`len` -1 (C: `(size_t)-1`): up to the 0 that ends `wc`."
@pce function WCToName(
    wc::Union{Nothing, AbstractVector{charW}, AbstractVector{Cwchar_t}}, len::Int
)::Union{Nothing, Name}
    if wc !== nothing
        s = PceString()

        if len == -1
            n = findfirst(iszero, wc)
            len = n === nothing ? length(wc) : n - 1
        end

        str_set_n_wchar(s, len, wc)

        return StringToName(s)
    end

    return nothing
end

# ── FILE-NAMES ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: i18n.c FNToName
"Turn an OS filename into an XPCE name.  With XOS (Windows), the filename representation is always UTF-8."
@pce function FNToName(name::String)::Union{Nothing, Name}
    rc = @static Sys.iswindows() ? UTF8ToName(name) : MBToName(name)

    rc === nothing && (rc = CtoName(name))             # Illegal Multibyte; use plain

    return rc
end

# PORT: i18n.c charArrayToFN
@pce function charArrayToFN(ca::CharArray)::Union{Nothing, String}
    return @static Sys.iswindows() ? charArrayToUTF8(ca) : charArrayToMB(ca)
end

# PORT: i18n.c stringToFN
@pce function stringToFN(s::PceString)::Union{Nothing, String}
    return @static Sys.iswindows() ? stringToUTF8(s, nothing) : stringToMB(s)
end

# PORT: i18n.c nameToFN
@pce function nameToFN(nm::Name)::Union{Nothing, String}
    return stringToFN(nm.data)
end
