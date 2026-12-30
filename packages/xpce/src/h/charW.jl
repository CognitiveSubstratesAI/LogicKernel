# UPSTREAM: swipl-devel packages/xpce/src/h/charW.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# C converts between `wchar_t` (16 bits on Windows) and `charW`. A `wchar_t *` is a Vector{Cwchar_t} here; where that is 32 bits
# wide the functions copy.

# PORT: charW.h CHARW_IS_UTF16_LEAD
CHARW_IS_UTF16_LEAD(c::Integer)::Bool = c >= 0xD800 && c <= 0xDBFF
# PORT: charW.h CHARW_IS_UTF16_TRAIL
CHARW_IS_UTF16_TRAIL(c::Integer)::Bool = c >= 0xDC00 && c <= 0xDFFF
# PORT: charW.h wchar_to_charW
"The converted text (C fills `dst` and returns its end)."
function wchar_to_charW(src::AbstractVector{Cwchar_t})::Vector{charW}
    sizeof(Cwchar_t) == sizeof(charW) && return charW[c % charW for c in src]
    dst = charW[]
    i, e = 1, length(src)
    while i <= e
        c = Int(src[i] % UInt16)
        i += 1
        if CHARW_IS_UTF16_LEAD(c) && i <= e && CHARW_IS_UTF16_TRAIL(src[i] % UInt16)
            trail = Int(src[i] % UInt16)
            i += 1
            c = ((c - 0xD800) << 10) + (trail - 0xDC00) + 0x10000
        end
        push!(dst, c)
    end
    return dst
end
# PORT: charW.h charW_to_wchar
"The converted text (C fills `dst` and returns its end)."
function charW_to_wchar(src::AbstractVector{charW})::Vector{Cwchar_t}
    sizeof(Cwchar_t) == sizeof(charW) && return Cwchar_t[c % Cwchar_t for c in src]
    dst = Cwchar_t[]
    for ch in src
        c = Int(ch)
        if c <= 0xFFFF
            push!(dst, c % Cwchar_t)
        else
            adj = c - 0x10000
            push!(dst, (0xD800 + (adj >> 10)) % Cwchar_t)
            push!(dst, (0xDC00 + (adj & 0x3FF)) % Cwchar_t)
        end
    end
    return dst
end
# C counts first, to know the size of the buffer it converts into: wchar_to_charW_len() and charW_to_wchar_len() walk the text by the
# rules of the two functions above and only count. The vectors above grow, so the counts are the lengths of these results.
