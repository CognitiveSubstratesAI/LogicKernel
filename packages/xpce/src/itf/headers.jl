# ORIGINAL: the headers of src/itf. stub.h has the prototypes of stub.c and console.c only, which Julia does not need; what the
# files of this directory share is C's `vprintf`, whose format is known at run time.

"One directive of a C format: a `*` or digits for width and precision, the length letters, the conversion."
const CDIRECTIVE = r"%[-+ #0']*(\*|\d+)?(?:\.(\*|\d*))?(hh|h|ll|l|L|q|j|z|t)?([diouxXeEfFgGaAcsp%])"
for T in (:Clonglong, :(Ptr{Cvoid}), :(Ptr{UInt8}))
    @eval function cformat_goodies(fmt::String, a::$T)::String
        n = Int(
            @ccall $CSNPRINTF(C_NULL::Ptr{UInt8}, 0::Csize_t, fmt::Cstring; a::$T)::Cint
        )
        n > 0 || return ""
        buf = Vector{UInt8}(undef, n + 1)
        @ccall $CSNPRINTF(buf::Ptr{UInt8}, (n + 1)::Csize_t, fmt::Cstring; a::$T)::Cint
        return String(resize!(buf, n))
    end
end
"The text of the one directive `d`, whose conversion is `conv`, for `a`; `wide`: a length letter makes it a 64 bit number."
function cformat1(
    d::String, conv::Char, wide::Bool, a::Union{Nothing, Number, AbstractChar, String, Ptr}
)::String
    if conv == 's'
        a isa String || return cformat_goodies(d, Ptr{UInt8}(C_NULL))
        return GC.@preserve a cformat_goodies(d, pointer(a))
    end
    conv == 'p' && return cformat_goodies(d, a isa Ptr ? Ptr{Cvoid}(a) : Ptr{Cvoid}(C_NULL))
    a isa Number || a isa AbstractChar || return ""
    conv in "eEfFgGaA" && return a isa Real ? cformat_goodies(d, Cdouble(a)) : ""
    i = if a isa AbstractChar
        Int(codepoint(a))
    elseif a isa Integer
        a % Int
    else
        unsafe_trunc(Int, Float64(a))
    end
    return wide ? cformat_goodies(d, Clonglong(i)) : cformat_goodies(d, i % Cint)
end

"""
C's `vsprintf(fmt, args)`: C's own snprintf() does it, one directive a call, for the types of a call's arguments are fixed when the call
is compiled.
"""
function cformat(fmt::String, args::Tuple)::String
    out = IOBuffer()
    at, n = 1, 0
    for m in eachmatch(CDIRECTIVE, fmt)
        write(out, SubString(fmt, at, prevind(fmt, m.offset)))
        at = m.offset + ncodeunits(m.match)
        conv = String(something(m[4]))[1]
        if conv == '%'
            write(out, '%')
            continue
        end
        d = String(m.match)
        for star in (m[1], m[2])
            if star == "*"
                n += 1
                d = replace(d, "*" => string(args[n]); count=1)
            end
        end
        n += 1
        n <= length(args) || return String(take!(out))
        write(out, cformat1(d, conv, !(m[3] in (nothing, "h", "hh")), args[n]))
    end
    write(out, SubString(fmt, at))
    return String(take!(out))
end

# ORIGINAL: C's `(wchar_t *)buf` in the read and write functions of asfile.c and iostream.c, and the two loops written there twice.
"The `size` bytes at the start of `buf` as wide characters."
wcharBuffer(buf::AbstractVector{UInt8}, size::Int) = reinterpret(
    Cwchar_t, view(buf, 1:(size - size % sizeof(Cwchar_t)))
)

"The text of `s` into the wide characters of `buf`; the bytes used."
function stringToWcharBuffer(buf::AbstractVector{UInt8}, s::PceString)::Int
    at = (s.offset + 1):(s.offset + s.s_size)
    text = if isstrA(s)
        Cwchar_t[c for c in view(s.s_textA, at)]
    else
        charW_to_wchar(view(s.s_textW, at))
    end
    copyto!(buf, 1, reinterpret(UInt8, text), 1, sizeof(text))

    return sizeof(text)
end

"`s` is the text of the `size` bytes of `buf`, which are wide characters: a narrow string where every character is one byte."
function str_set_wcharBuffer(s::PceString, buf::AbstractVector{UInt8}, size::Int)::Nothing
    wbuf = wcharBuffer(buf, size)

    if all(c -> c <= 0xff, wbuf)
        str_set_n_ascii(s, length(wbuf), charA[c % charA for c in wbuf])
    else
        str_set_n_wchar(s, length(wbuf), collect(wbuf))
    end
    return nothing
end
