# UPSTREAM: swipl-devel packages/xpce/src/h/str.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: str.h uchar_t
const uchar_t = UInt32
# PORT: str.h charA
const charA = UInt8
# PORT: str.h charW
const charW = UInt32               # C: wchar_t where it holds a code point, else uint32_t

# PORT: str.h STR_SIZE_BITS
const STR_SIZE_BITS = 30
# PORT: str.h STR_MAX_SIZE
const STR_MAX_SIZE = (1 << STR_SIZE_BITS) - 1

# PORT: str.h _string as PceString
"""
C's `struct _string`, used for `string` and for its pointer `PceString`: the header bits `s_size`, `s_iswide`, `s_readonly`
and the text. `s_text` is the vector the text lies in and `offset` where it starts (C moves the pointer), `s_textA` and
`s_textW` are `s_text` as narrow and as wide characters. Two words of an object (`FIELD_WORDS`).
"""
mutable struct PceString <: AlienWord
    s_size::Int
    s_iswide::Bool
    s_readonly::Bool
    offset::Int
    s_text::Union{Nothing, Vector{charA}, Vector{charW}}
end
PceString() = PceString(0, false, false, 0, nothing)
embedded(::Type{PceString}) = true

"C's struct assignment `*to = *from`: the header and the pointer, not the text."
function assignString(to::PceString, from::PceString)::PceString
    str_cphdr(to, from)
    setfield!(to, :offset, getfield(from, :offset))
    setfield!(to, :s_text, getfield(from, :s_text))
    return to
end

@inline function Base.getproperty(s::PceString, f::Symbol)
    f === :s_textA && return getfield(s, :s_text)::Vector{charA}
    f === :s_textW && return getfield(s, :s_text)::Vector{charW}
    return getfield(s, f)
end
@inline function Base.setproperty!(s::PceString, f::Symbol, v)
    (f === :s_textA || f === :s_textW) && return setfield!(s, :s_text, v)
    return setfield!(s, f, convert(fieldtype(PceString, f), v))
end

# PORT: str.h isstrA
@inline isstrA(s::PceString)::Bool = !s.s_iswide
# PORT: str.h isstrW
@inline isstrW(s::PceString)::Bool = s.s_iswide
# PORT: str.h str_len
@inline str_len(s::PceString)::Int = s.s_size
# PORT: str.h str_fetchA
@inline str_fetchA(s::PceString, i::Int)::Int = Int(s.s_textA[s.offset + i + 1])
# PORT: str.h str_fetchW
@inline str_fetchW(s::PceString, i::Int)::Int = Int(s.s_textW[s.offset + i + 1])
# PORT: str.h str_storeA
@inline str_storeA(s::PceString, i::Int, c::Integer) = (
    s.s_textA[s.offset + i + 1]=c % charA; nothing
)
# PORT: str.h str_storeW
@inline str_storeW(s::PceString, i::Int, c::Integer) = (
    s.s_textW[s.offset + i + 1]=c % charW; nothing
)
# PORT: str.h str_cphdr
@inline function str_cphdr(t::PceString, f::PceString)::Nothing
    t.s_size = f.s_size
    t.s_iswide = f.s_iswide
    t.s_readonly = f.s_readonly
    return nothing
end
# PORT: str.h str_inithdr
@inline function str_inithdr(s::PceString, w::Bool)::Nothing
    s.s_size = 0
    s.s_readonly = false
    s.s_iswide = w
    return nothing
end
# PORT: str.h str_datasize
@inline str_datasize(s::PceString)::Int = isstrA(s) ? s.s_size : s.s_size * sizeof(charW)

# PORT: str.h tmp_string
mutable struct tmp_string
    s::PceString
    allocated::Int
    const buffer::Vector{charA}
end
tmp_string() = tmp_string(PceString(), 0, zeros(charA, 1024))
