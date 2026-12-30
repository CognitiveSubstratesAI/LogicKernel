# UPSTREAM: swipl-devel packages/xpce/src/txt/str.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# C walks a text with `charA *` or `charW *`; here the same loop counts the index and reads by `str_fetchA`, `str_fetchW`.

# ── the C library's character functions (h/str.h includes <wctype.h> and <ctype.h>) ──────────────────────────

iswspace(c::Integer)::Bool = @ccall(iswspace((c % UInt32)::UInt32)::Cint) != 0
iswalnum(c::Integer)::Bool = @ccall(iswalnum((c % UInt32)::UInt32)::Cint) != 0
iswalpha(c::Integer)::Bool = @ccall(iswalpha((c % UInt32)::UInt32)::Cint) != 0
iswdigit(c::Integer)::Bool = @ccall(iswdigit((c % UInt32)::UInt32)::Cint) != 0
iswpunct(c::Integer)::Bool = @ccall(iswpunct((c % UInt32)::UInt32)::Cint) != 0
iswupper(c::Integer)::Bool = @ccall(iswupper((c % UInt32)::UInt32)::Cint) != 0
iswlower(c::Integer)::Bool = @ccall(iswlower((c % UInt32)::UInt32)::Cint) != 0
towupper(c::Integer)::UInt32 = @ccall towupper((c % UInt32)::UInt32)::UInt32
towlower(c::Integer)::UInt32 = @ccall towlower((c % UInt32)::UInt32)::UInt32
toupper(c::Integer)::Int = Int(@ccall toupper((c % Int32)::Cint)::Cint)
tolower(c::Integer)::Int = Int(@ccall tolower((c % Int32)::Cint)::Cint)

# ── a pointer into a text ─────────────────────────────────────────────────────────────────────────────────

"A C string: the bytes of `s` and the 0 that ends them."
function cstr(s::String)::Vector{charA}
    n = ncodeunits(s)
    v = Vector{charA}(undef, n + 1)
    copyto!(v, 1, codeunits(s), 1, n)
    v[n + 1] = 0x00
    return v
end

"C's `s->s_text = p`: the text of `s` starts at element `at` (from 0) of `v`, which is not copied."
function str_settext(
    s::PceString, v::Union{Nothing, Vector{charA}, Vector{charW}}, at::Int=0
)::Nothing
    s.s_text = v
    s.offset = at
    return nothing
end
str_settext(s::PceString, v::SubArray{<:Union{charA, charW}, 1, <:Vector}, at::Int=0) =
    str_settext(s, parent(v), first(parentindices(v)[1]) - 1 + at)
str_settext(s::PceString, v::String, at::Int=0) = str_settext(s, cstr(v), at)
str_settext(s::PceString, v::Base.CodeUnits{UInt8, String}, at::Int=0) =
    str_settext(s, v.s, at)

"C's `s1->s_text == s2->s_text`."
@inline str_sametext(s1::PceString, s2::PceString)::Bool =
    s1.s_text === s2.s_text && s1.offset == s2.offset

# ── ALLOC ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: str.c str_allocsize
@pce function str_allocsize(s::PceString)::Int
    len = isstrA(s) ? s.s_size : s.s_size * sizeof(charW)

    return div(len + sizeof(Clong), sizeof(Clong)) * sizeof(Clong)
end

# PORT: str.c str_pad
"C's comment says: only 8-bit strings; the code pads both."
@pce function str_pad(s::PceString)::Nothing
    if isstrA(s)
        from = s.s_size
        len = str_allocsize(s)

        while from < len
            str_storeA(s, from, 0)
            from += 1
        end
    else
        from = s.s_size
        len = div(str_allocsize(s), sizeof(charW))

        while from < len
            str_storeW(s, from, 0)
            from += 1
        end
    end
end

"The memory of a text of `str_allocsize(s)` bytes, as characters of the width of `s`."
_strmem(s::PceString)::Union{Vector{charA}, Vector{charW}} =
    if isstrA(s)
        zeros(charA, str_allocsize(s))
    else
        zeros(charW, div(str_allocsize(s), sizeof(charW)))
    end

# PORT: str.c str_alloc
@pce function str_alloc(s::PceString)::Nothing
    str_settext(s, _strmem(s))
    s.s_readonly = false
    str_pad(s)
end

# PORT: str.c STR_RING_SIZE
const STR_RING_SIZE = 16

"The changing statics of str.c."
mutable struct str_state
    const str_ring::Vector{Union{Nothing, Vector{charA}, Vector{charW}}}
    str_ring_ptr::Int
    const nl8::PceString           # str_nl()
    const nl16::PceString
    const spc8::PceString          # str_spc()
    const spc16::PceString
    const tab8::PceString          # str_tab()
    const tab16::PceString
end
const S_str = str_state(
    Union{Nothing, Vector{charA}, Vector{charW}}[nothing for _ in 1:STR_RING_SIZE], 0,
    PceString(), PceString(), PceString(), PceString(), PceString(), PceString()
)

# PORT: str.c str_ring_alloc
"""
C reuses the memory of a slot: a text lives until 16 more were made. Here the slot gets new memory, so an older text stays
as it is.
"""
@pce function str_ring_alloc(s::PceString)::Nothing
    S_str.str_ring[S_str.str_ring_ptr + 1] = _strmem(s)
    str_settext(s, S_str.str_ring[S_str.str_ring_ptr + 1])
    # s_readonly stays false: the ring buffer is *not* permanent storage.  initialiseCharArray's fast-path treats
    # s_readonly as "share the pointer, the source lives forever" — that is correct for static C-string sources
    # but not here.  Callers must not call str_unalloc on a ring-derived string.

    S_str.str_ring_ptr += 1
    S_str.str_ring_ptr == STR_RING_SIZE && (S_str.str_ring_ptr = 0)
end

# PORT: str.c str_unalloc
@pce function str_unalloc(s::PceString)::Nothing
    if s.s_text !== nothing && !s.s_readonly
        str_settext(s, nothing)
    end
end

# PORT: str.c str_init
@pce function str_init(s::PceString, proto::PceString, data::AbstractVector)::PceString
    str_cphdr(s, proto)
    str_settext(s, data)

    return s
end

# PORT: str.c fstr_inithdr
@pce function fstr_inithdr(
    s::PceString, iswide::Bool, data::AbstractVector, len::Int
)::PceString
    str_inithdr(s, iswide)
    str_settext(s, data)
    s.s_size = len

    return s
end

# PORT: str.c str_set_n_ascii
@pce function str_set_n_ascii(
    str::PceString, len::Int, text::Union{String, AbstractVector{charA}}
)::status
    len > STR_MAX_SIZE && return errorPce(NIL, NAME_stringTooLong, toInt(len))

    str_inithdr(str, false)
    str.s_size = len
    str_settext(str, text)

    return SUCCEED
end

# PORT: str.c str_set_n_wchar
@pce function str_set_n_wchar(str::PceString, len::Int, text::AbstractVector)::status
    len > STR_MAX_SIZE && return errorPce(NIL, NAME_stringTooLong, toInt(len))

    str_inithdr(str, true)

    if eltype(text) === charW
        # C: charW and wchar_t are the same width.  Cast through; no copy.
        str.s_size = len
        str_settext(str, text)
    else
        # A vector of Cwchar_t: Int32 where C only casts; 16 bits on Windows, where C decodes into a ring slot.
        w = wchar_to_charW(@view text[1:len])
        str.s_size = length(w)
        str_ring_alloc(str)
        copyto!(str.s_textW, 1, w, 1, length(w))
    end

    return SUCCEED
end

# PORT: str.c str_set_ascii
@pce function str_set_ascii(str::PceString, text::String)::status
    len = ncodeunits(text)

    return str_set_n_ascii(str, len, text)
end

# PORT: str.c str_set_utf8
@pce function str_set_utf8(str::PceString, text::String)::status
    in_ = codeunits(text)
    e = length(in_)
    s = 1
    iswide = false
    len = 0

    while s <= e
        chr, s = utf8_get_char(in_, s)
        chr > 0xff && (iswide = true)
        len += 1
    end

    str_inithdr(str, iswide)
    str.s_size = len
    str_ring_alloc(str)                                # NOTE: temporary space

    len = 0
    s = 1
    while s <= e
        chr, s = utf8_get_char(in_, s)
        str_store(str, len, chr % UInt32)
        len += 1
    end

    return SUCCEED
end

# PORT: str.c str_iswide
@pce function str_iswide(s::PceString)::status
    if s.s_iswide
        for i in 0:(s.s_size - 1)
            str_fetchW(s, i) > 0xff && return SUCCEED
        end
    end

    return FAIL
end

# ── COPY STUFF ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: str.c str_ncpy
@pce function str_ncpy(
    dest::PceString, at::Int, src::PceString, from::Int, len::Int
)::Nothing
    len <= 0 && return nothing
    d = dest.offset + at + 1
    s = src.offset + from + 1
    if dest.s_iswide == src.s_iswide                   # same size
        if isstrA(dest)
            copyto!(dest.s_textA, d, src.s_textA, s, len)
        else
            copyto!(dest.s_textW, d, src.s_textW, s, len)
        end
    elseif dest.s_iswide                               # 8bit --> wide
        for i in 0:(len - 1)
            str_storeW(dest, at + i, str_fetchA(src, from + i))
        end
    else                                               # wide --> 8bit (may truncate)
        for i in 0:(len - 1)
            str_storeA(dest, at + i, str_fetchW(src, from + i))
        end
    end
end

# PORT: str.c str_cpy
@pce function str_cpy(dest::PceString, src::PceString)::Nothing
    str_cphdr(dest, src)
    str_ncpy(dest, 0, src, 0, src.s_size)
end

# PORT: str.c str_textp
"The text of `s` from character `i` on, for `str_settext`."
str_textp(s::PceString, i::Int)::SubArray =
    if isstrA(s)
        (@view s.s_textA[(s.offset + i + 1):end])
    else
        (@view s.s_textW[(s.offset + i + 1):end])
    end

# ── CASE MANIPULATION ────────────────────────────────────────────────────────────────────────────────────

# PORT: str.c str_upcase
@pce function str_upcase(str::PceString, from::Int, to::Int)::Nothing
    if isstrA(str)
        for i in from:(to - 1)
            str_storeA(str, i, toupper(str_fetchA(str, i)))
        end
    else
        for i in from:(to - 1)
            str_storeW(str, i, towupper(str_fetchW(str, i)))
        end
    end
end

# PORT: str.c str_downcase
@pce function str_downcase(str::PceString, from::Int, to::Int)::Nothing
    if isstrA(str)
        for i in from:(to - 1)
            str_storeA(str, i, tolower(str_fetchA(str, i)))
        end
    else
        for i in from:(to - 1)
            str_storeW(str, i, towlower(str_fetchW(str, i)))
        end
    end
end

# PORT: str.c str_translate
@pce function str_translate(str::PceString, from::Int, to::Int)::Nothing
    if isstrA(str)
        for i in 0:(str.s_size - 1)
            str_fetchA(str, i) == from && str_storeA(str, i, to)
        end
    else
        for i in 0:(str.s_size - 1)
            str_fetchW(str, i) == from && str_storeW(str, i, to)
        end
    end
end

# ── COMPARE ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: str.c str_cmp
"""
    str_cmp(s1, s2)

Less than 0 if `s1` is before `s2`, 0 if equal and more than 0 if `s2` is before `s1`. Two narrow texts are compared as
C's `strncmp` does, which stops at a character 0.
"""
@pce function str_cmp(s1::PceString, s2::PceString)::Int
    n = minPCE(s1.s_size, s2.s_size)

    if s1.s_iswide == s2.s_iswide
        if isstrA(s1)
            for i in 0:(n - 1)
                c1 = str_fetchA(s1, i)
                d = c1 - str_fetchA(s2, i)
                d != 0 && return d
                c1 == 0 && break
            end

            return s1.s_size - s2.s_size
        else
            for i in 0:(n - 1)
                d = str_fetchW(s1, i) - str_fetchW(s2, i)
                d != 0 && return d
            end

            return s1.s_size - s2.s_size
        end
    else                                               # inconsistent encoding
        for i in 0:(n - 1)
            c1 = str_fetch(s1, i)
            c2 = str_fetch(s2, i)

            c1 != c2 && return Int(c1) - Int(c2)
        end

        return s1.s_size - s2.s_size
    end
end

# PORT: str.c str_icase_cmp
@pce function str_icase_cmp(s1::PceString, s2::PceString)::Int
    n = minPCE(s1.s_size, s2.s_size)

    if s1.s_iswide == s2.s_iswide
        if isstrA(s1)
            for i in 0:(n - 1)
                d = tolower(str_fetchA(s1, i)) - tolower(str_fetchA(s2, i))
                d != 0 && return d
            end

            return s1.s_size - s2.s_size
        else
            for i in 0:(n - 1)
                d = Int(towlower(str_fetchW(s1, i))) - Int(towlower(str_fetchW(s2, i)))
                d != 0 && return d
            end

            return s1.s_size - s2.s_size
        end
    else
        for i in 0:(n - 1)
            c1 = towlower(str_fetch(s1, i))
            c2 = towlower(str_fetch(s2, i))

            c1 != c2 && return Int(c1) - Int(c2)
        end

        return s1.s_size - s2.s_size
    end
end

# PORT: str.c str_eq
"True if `s1` equals `s2`."
@pce function str_eq(s1::PceString, s2::PceString)::Bool
    s1.s_size == s2.s_size && return str_cmp(s1, s2) == 0

    return false
end

# PORT: str.c str_icase_eq
@pce function str_icase_eq(s1::PceString, s2::PceString)::Bool
    s1.s_size == s2.s_size && return str_icase_cmp(s1, s2) == 0

    return false
end

# PORT: str.c str_prefix_offset
"`s2` is prefix of `s1`+`offset`. The sizes are compared as `unsigned int`, as in C."
@pce function str_prefix_offset(s1::PceString, offset::Int, s2::PceString)::Bool
    if s2.s_size % UInt32 <= (s1.s_size - offset) % UInt32
        n = s2.s_size

        if isstrA(s1) && isstrA(s2)
            for i in 0:(n - 1)
                str_fetchA(s1, offset + i) != str_fetchA(s2, i) && return false
            end

            return true
        else
            for i in 0:(n - 1)
                str_fetch(s1, i + offset) != str_fetch(s2, i) && return false
            end
        end

        return true
    end

    return false
end

# PORT: str.c str_prefix
"`s2` is prefix of `s1`."
@pce function str_prefix(s1::PceString, s2::PceString)::Bool
    return str_prefix_offset(s1, 0, s2)
end

# PORT: str.c str_icase_prefix
"`s2` is prefix of `s1`."
@pce function str_icase_prefix(s1::PceString, s2::PceString)::Bool
    if s2.s_size <= s1.s_size
        n = s2.s_size

        if isstrA(s1) && isstrA(s2)
            for i in 0:(n - 1)
                tolower(str_fetchA(s1, i)) != tolower(str_fetchA(s2, i)) && return false
            end
        else
            for i in 0:(n - 1)
                towlower(str_fetch(s1, i)) != towlower(str_fetch(s2, i)) && return false
            end
        end

        return true
    end

    return false
end

# PORT: str.c str_suffix
"`s2` is suffix of `s1`."
@pce function str_suffix(s1::PceString, s2::PceString)::Bool
    if s2.s_size <= s1.s_size
        n = s2.s_size
        offset = s1.s_size - s2.s_size

        if isstrA(s1) && isstrA(s2)
            for i in 0:(n - 1)
                str_fetchA(s1, offset + i) != str_fetchA(s2, i) && return false
            end

            return true
        else
            while (n -= 1) >= 0
                str_fetch(s1, n + offset) != str_fetch(s2, n) && return false
            end

            return true
        end
    end

    return false
end

# PORT: str.c str_icase_suffix
"`s2` is suffix of `s1`. With a wide text C compares from the start of `s1`, not from `offset`."
@pce function str_icase_suffix(s1::PceString, s2::PceString)::Bool
    if s2.s_size <= s1.s_size
        n = s2.s_size
        offset = s1.s_size - s2.s_size

        if isstrA(s1) && isstrA(s2)
            for i in 0:(n - 1)
                c1 = tolower(str_fetchA(s1, offset + i))
                c1 != tolower(str_fetchA(s2, i)) && return false
            end

            return true
        else
            for i in 0:(n - 1)
                towlower(str_fetch(s1, i)) != towlower(str_fetch(s2, i)) && return false
            end
        end

        return true
    end

    return false
end

# PORT: str.c str_sub
"`s2` is substring of `s1`."
@pce function str_sub(s1::PceString, s2::PceString)::Bool
    if s2.s_size <= s1.s_size
        m = s1.s_size - s2.s_size

        if s1.s_iswide == s2.s_iswide
            if isstrA(s1)
                for n in 0:m
                    for i in 0:(s2.s_size - 1)
                        str_fetchA(s1, n + i) != str_fetchA(s2, i) && @goto next8
                    end

                    return true
                    @label next8
                end
            else
                for n in 0:m
                    for i in 0:(s2.s_size - 1)
                        str_fetchW(s1, n + i) != str_fetchW(s2, i) && @goto next16
                    end

                    return true
                    @label next16
                end
            end
        else
            for n in 0:m
                for i in 0:(s2.s_size - 1)
                    str_fetch(s1, n + i) != str_fetch(s2, i) && @goto nextmixed
                end

                return true
                @label nextmixed
            end
        end
    end

    return false
end

# PORT: str.c str_icasesub
"`s2` is substring of `s1`."
@pce function str_icasesub(s1::PceString, s2::PceString)::Bool
    if s2.s_size <= s1.s_size
        m = s1.s_size - s2.s_size

        if s1.s_iswide == s2.s_iswide
            if isstrA(s1)
                for n in 0:m
                    for i in 0:(s2.s_size - 1)
                        c1 = tolower(str_fetchA(s1, n + i))
                        c1 != tolower(str_fetchA(s2, i)) && @goto next8
                    end

                    return true
                    @label next8
                end
            else
                for n in 0:m
                    for i in 0:(s2.s_size - 1)
                        w1 = towlower(str_fetchW(s1, n + i))
                        w1 != towlower(str_fetchW(s2, i)) && @goto next16
                    end

                    return true
                    @label next16
                end
            end
        else
            for n in 0:m
                for i in 0:(s2.s_size - 1)
                    m1 = towlower(str_fetch(s1, n + i))
                    m1 != towlower(str_fetch(s2, i)) && @goto nextmixed
                end

                return true
                @label nextmixed
            end
        end
    end

    return false
end

# PORT: str.c str_next_index
@pce function str_next_index(s::PceString, from::Int, chr::uchar_t)::Int
    n = s.s_size

    if isstrA(s)
        for i in from:(n - 1)
            str_fetchA(s, i) == chr && return i
        end
    else
        for i in from:(n - 1)
            str_fetchW(s, i) % uchar_t == chr && return i
        end
    end

    return -1
end

# PORT: str.c str_next_rindex
@pce function str_next_rindex(s::PceString, from::Int, chr::uchar_t)::Int
    # the character after the text is a 0 in C's memory; the vector may end before it
    from = min(from, length(s.s_text::Union{Vector{charA}, Vector{charW}}) - s.offset - 1)
    if isstrA(s)
        for i in from:-1:0
            str_fetchA(s, i) == chr && return i
        end
    else
        for i in from:-1:0
            str_fetchW(s, i) % uchar_t == chr && return i
        end
    end

    return -1
end

# PORT: str.c str_index
@pce function str_index(s::PceString, chr::uchar_t)::Int
    return str_next_index(s, 0, chr)
end

# PORT: str.c str_rindex
"C starts at the character after the text, which `str_pad` or the C string made 0."
@pce function str_rindex(s::PceString, chr::uchar_t)::Int
    return str_next_rindex(s, s.s_size, chr)
end

# PORT: str.c str_count_chr
"Count `chr` in [from,to)."
@pce function str_count_chr(s::PceString, from::Int, to::Int, chr::uchar_t)::Int
    count = 0

    if isstrA(s)
        for i in from:(to - 1)
            str_fetchA(s, i) == chr && (count += 1)
        end
    else
        for i in from:(to - 1)
            str_fetchW(s, i) % uchar_t == chr && (count += 1)
        end
    end

    return count
end

# PORT: str.c str_lineno
@pce function str_lineno(s::PceString, at::Int)::Int
    return str_count_chr(s, 0, at, UInt32('\n')) + 1
end

# PORT: str.c str_fetch
@pce function str_fetch(s::PceString, idx::Int)::uchar_t
    return s.s_iswide ? str_fetchW(s, idx) % uchar_t : str_fetchA(s, idx) % uchar_t
end

# PORT: str.c str_store
@pce function str_store(s::PceString, idx::Int, chr::UInt32)::Int
    if s.s_iswide
        str_storeW(s, idx, chr)
        return Int(chr)
    else
        str_storeA(s, idx, chr)
        return Int(chr % charA)
    end
end

# ── UTIL ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: str.c str_from_char
@pce function str_from_char(s::PceString, c::charA)::Nothing
    text = charA[c, 0]

    str_inithdr(s, false)
    str_settext(s, text)
    s.s_size = 1
end

# PORT: str.c str_from_char16
@pce function str_from_char16(s::PceString, c::Int)::Nothing
    text = charW[c, 0]

    str_inithdr(s, true)
    str_settext(s, text)
    s.s_size = 1
end

# PORT: str.c str_nl
@pce function str_nl(proto::Union{Nothing, PceString})::PceString
    if proto === nothing || !proto.s_iswide
        S_str.nl8.s_size == 0 && str_from_char(S_str.nl8, UInt8('\n'))

        return S_str.nl8
    else
        S_str.nl16.s_size == 0 && str_from_char16(S_str.nl16, Int('\n'))

        return S_str.nl16
    end
end

# PORT: str.c str_spc
@pce function str_spc(proto::Union{Nothing, PceString})::PceString
    if proto === nothing || !proto.s_iswide
        S_str.spc8.s_size == 0 && str_from_char(S_str.spc8, UInt8(' '))

        return S_str.spc8
    else
        S_str.spc16.s_size == 0 && str_from_char16(S_str.spc16, Int(' '))

        return S_str.spc16
    end
end

# PORT: str.c str_tab
@pce function str_tab(proto::Union{Nothing, PceString})::PceString
    if proto === nothing || !proto.s_iswide
        S_str.tab8.s_size == 0 && str_from_char(S_str.tab8, UInt8('\t'))

        return S_str.tab8
    else
        S_str.tab16.s_size == 0 && str_from_char16(S_str.tab16, Int('\t'))

        return S_str.tab16
    end
end

"The loop of `str_strip`, which C writes once per width: the new size."
function _strip(s::PceString, fetch::F, store::G)::Int where {F, G}
    size = s.s_size
    f = 0
    t = 0

    while f < size && iswspace(fetch(s, f))            # ISO-Latin-1
        f += 1
    end

    while true
        while f < size && !iswspace(fetch(s, f))
            store(s, t, fetch(s, f))
            t += 1
            f += 1
        end
        while f < size && iswspace(fetch(s, f))
            f += 1
        end
        if f < size
            store(s, t, Int(' '))
            t += 1
        end
        f < size || break
    end

    return t
end

# PORT: str.c str_strip
@pce function str_strip(s::PceString)::Nothing
    if isstrA(s)
        s.s_size = _strip(s, str_fetchA, str_storeA)
    else
        s.s_size = _strip(s, str_fetchW, str_storeW)
    end
end

# PORT: str.c str_common_length
@pce function str_common_length(s1::PceString, s2::PceString)::Int
    i = 0
    size = minPCE(s1.s_size, s2.s_size)

    if s1.s_iswide == s2.s_iswide
        if isstrA(s1)
            while i < size && str_fetchA(s1, i) == str_fetchA(s2, i)
                i += 1
            end
        else
            while i < size && str_fetchW(s1, i) == str_fetchW(s2, i)
                i += 1
            end
        end
    end

    return i
end

# PORT: str.c str_icase_common_length
@pce function str_icase_common_length(s1::PceString, s2::PceString)::Int
    i = 0
    size = minPCE(s1.s_size, s2.s_size)

    if s1.s_iswide == s2.s_iswide
        if isstrA(s1)
            while i < size && tolower(str_fetchA(s1, i)) == tolower(str_fetchA(s2, i))
                i += 1
            end
        else
            while i < size && towlower(str_fetchW(s1, i)) == towlower(str_fetchW(s2, i))
                i += 1
            end
        end
    end

    return i
end

# ── TEMPORARY STRINGS ────────────────────────────────────────────────────────────────────────────────────

# Temporary strings are designed to get character data code-by-code without knowing the size in advance or whether or not
# the data fits in an ISO Latin-1 string or not.

# PORT: str.c str_tmp_init
@pce function str_tmp_init(tmp::tmp_string)::tmp_string
    str_inithdr(tmp.s, false)
    str_settext(tmp.s, tmp.buffer)
    tmp.allocated = sizeof(tmp.buffer)

    return tmp
end

# PORT: str.c str_tmp_put
"""
C keeps the first 1024 bytes in `tmp.buffer`, as wide characters too once one is needed; a Julia vector has one width, so
the text becomes a vector of its own at that moment. `tmp.allocated` counts characters, as in C.
"""
@pce function str_tmp_put(tmp::tmp_string, c::uchar_t)::uchar_t
    s = tmp.s

    if c > 0xff && !s.s_iswide
        if s.s_text === tmp.buffer && s.s_size * sizeof(charW) < sizeof(tmp.buffer)
            tmp.allocated = div(tmp.allocated, sizeof(charW))
        end
        new = zeros(charW, tmp.allocated)
        # DIVERGES: a narrow text longer than `tmp.buffer` is copied from where it is; C copies from `tmp->buffer`.
        for i in 0:(s.s_size - 1)
            new[i + 1] = str_fetchA(s, i)
        end
        str_settext(s, new)
        s.s_iswide = true
    end
    if s.s_size >= tmp.allocated
        tmp.allocated *= 2

        if isstrA(s)
            str_settext(s, copyto!(zeros(charA, tmp.allocated), 1, s.s_textA, 1, s.s_size))
        else
            str_settext(s, copyto!(zeros(charW, tmp.allocated), 1, s.s_textW, 1, s.s_size))
        end
    end

    if !s.s_iswide
        str_storeA(s, s.s_size, c)
    else
        str_storeW(s, s.s_size, c)
    end
    s.s_size += 1

    return c
end

# PORT: str.c str_tmp_done
@pce function str_tmp_done(tmp::tmp_string)::Nothing
    if tmp.s.s_text !== tmp.buffer
        str_settext(tmp.s, nothing)
    end
end
