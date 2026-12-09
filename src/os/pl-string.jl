# UPSTREAM: swipl-devel src/os/pl-string.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2012, University of Amsterdam
#
# String helpers (since R1c): `digitValue`, the value of a digit in a base, which the reader's
# number scanner reads digits with; since LEFTROWS2, the rest of pl-string.c: `store_string`,
# `remove_string`, `strprefix`, `strpostfix`, `stripostfix`, `strcasecmp`, `strlwr`, `wstolower`,
# `int_mbscoll`, `mbscoll`, `mbscasecoll`. A `char *` is a byte vector read as a C string, from index 1
# up to its first 0 byte or its end (see `_byte` in src/os/pl-utf8.jl).

# PORT: pl-string.c digitValue
"""
The value of character code `c` as a digit of base `b` (pl-string.c): -1 if it is not one. Base 0
is `0'c` (the code itself). As upstream, a code below `'0'` in a base up to 10 gives a negative
value, not -1 (`c - '0'`); its callers test `>= 0`.
"""
function digitValue(b::Int, c::Int)::Int
    b == 0 && return c                      # 0'c
    b == 1 && return -1
    if b <= 10
        v = c - Int('0')
        v < b && return v
        return -1
    end
    c <= Int('9') && return c - Int('0')
    isUpper(c) && (c = c + Int('a') - Int('A'))     # toLower(c)
    c = c - Int('a') + 10
    (c < b && c >= 10) && return c
    return -1
end

# ORIGINAL: C string helpers for the byte vectors that stand for `char *` here.
"The length of the C string in `b` from index `i`: the bytes before the first 0 byte or the end."
function _c_strlen(b::AbstractVector{UInt8}, i::Int=1)::Int
    n = 0
    while i + n <= length(b) && b[i + n] != 0
        n += 1
    end
    return n
end

# ORIGINAL: `streq` of pl-incl.h over two byte-vector C strings from index `i1` and `i2`.
"Whether the C strings of `b1` from `i1` and of `b2` from `i2` are equal."
function _c_streq(
    b1::AbstractVector{UInt8}, i1::Int, b2::AbstractVector{UInt8}, i2::Int
)::Bool
    while true
        c1 = _byte(b1, i1)
        c1 == _byte(b2, i2) || return false
        c1 == 0 && return true
        i1 += 1
        i2 += 1
    end
end

# PORT: pl-string.c store_string
# DIVERGES: no `allocHeapOrHalt`: the copy is a new byte vector, NUL-terminated, of the C string `s` (the
# bytes before its first 0 byte); `NULL` is `nothing`.
"A copy of the C string `s`, or `nothing` for `nothing` (pl-string.c `store_string`)."
function store_string(
    s::Union{Nothing, AbstractVector{UInt8}}
)::Union{Nothing, Vector{UInt8}}
    s === nothing && return nothing
    n = _c_strlen(s)
    copy = Vector{UInt8}(undef, n + 1)
    copyto!(copy, 1, s, 1, n)
    copy[n + 1] = 0x00
    return copy
end

# PORT: pl-string.c remove_string
# DIVERGES: no `freeHeap`: the vector is the garbage collector's.
"Release a string made by `store_string` (pl-string.c `remove_string`): nothing to free here."
remove_string(s::Union{Nothing, AbstractVector{UInt8}})::Nothing = nothing

# PORT: pl-string.c strprefix
"Whether the C string `prefix` is a prefix of the C string `string` (pl-string.c)."
function strprefix(string::AbstractVector{UInt8}, prefix::AbstractVector{UInt8})::Bool
    i = 1
    j = 1
    while _byte(prefix, j) != 0 && _byte(string, i) == _byte(prefix, j)
        j += 1
        i += 1
    end
    return _byte(prefix, j) == 0
end

# PORT: pl-string.c strpostfix
"Whether the C string `postfix` is a suffix of the C string `string` (pl-string.c)."
function strpostfix(string::AbstractVector{UInt8}, postfix::AbstractVector{UInt8})::Bool
    offset = _c_strlen(string) - _c_strlen(postfix)
    offset < 0 && return false
    return _c_streq(string, offset + 1, postfix, 1)
end

# PORT: pl-string.c strcasecmp
# DIVERGES: upstream compiles this only when libc has no `strcasecmp` (`HAVE_STRCASECMP`) and then uses
# `stricmp` if it has it; the `makeLower` loop is the branch of neither: the bytes are compared unsigned.
"Compare the C strings `s1` and `s2` ignoring the case of ASCII letters (pl-string.c `strcasecmp`): the difference of the first bytes that differ."
function strcasecmp(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int
    i = 1
    while _byte(s1, i) != 0 && makeLower(_byte(s1, i)) == makeLower(_byte(s2, i))
        i += 1
    end
    return makeLower(_byte(s1, i)) - makeLower(_byte(s2, i))
end

# PORT: pl-string.c strlwr
"Lowercase the ASCII letters of the C string in `s`, in place; returns `s` (pl-string.c `strlwr`)."
function strlwr(s::Vector{UInt8})::Vector{UInt8}
    q = 1
    while q <= length(s) && s[q] != 0
        s[q] = makeLower(Int(s[q])) % UInt8
        q += 1
    end
    return s
end

# PORT: pl-string.c stripostfix
"Whether the C string `e` is a suffix of the C string `s`, ignoring case (pl-string.c)."
function stripostfix(s::AbstractVector{UInt8}, e::AbstractVector{UInt8})::Bool
    ls = _c_strlen(s)
    le = _c_strlen(e)
    ls >= le && return strcasecmp(view(s, (ls - le + 1):length(s)), e) == 0
    return false
end

# PORT: pl-string.c wstolower
# DIVERGES: `PL_tolower` is `_pl_tolower` (src/pl-prims.jl: Julia's simple case mapping stands in for the Unicode table).
"Lowercase the first `len` wide characters of `w`, in place (pl-string.c `wstolower`)."
function wstolower(w::AbstractVector{Cwchar_t}, len::Int)::Nothing
    for i in 1:len
        w[i] = Cwchar_t(_pl_tolower(Int(w[i])))
    end
    return nothing
end

# PORT: pl-string.c int_mbscoll
# DIVERGES: no `alloca`/`PL_malloc_atomic`: the wide buffers are vectors; libc's `mbsrtowcs` and `wcscoll` are called
# as upstream does (the collation locale is libc's current `LC_COLLATE`, as in `collation_key/2`, src/pl-prims.jl).
"Compare the multibyte C strings `s1` and `s2` with `wcscoll`, folding case when `icase`; -2 or 2 when the first or the second is no valid multibyte string (pl-string.c)."
function int_mbscoll(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8}, icase::Bool)::Int
    l1 = _c_strlen(s1)
    l2 = _c_strlen(s2)
    c1 = UInt8[view(s1, 1:l1); 0x00]
    c2 = UInt8[view(s2, 1:l2); 0x00]
    w1 = Vector{Cwchar_t}(undef, l1 + 1)
    w2 = Vector{Cwchar_t}(undef, l2 + 1)
    mbs = zeros(UInt8, 16)                                  # mbstate_t, memset to 0
    p1 = Ref{Ptr{UInt8}}()
    p2 = Ref{Ptr{UInt8}}()
    GC.@preserve c1 c2 mbs begin
        p1[] = pointer(c1)
        n1 = ccall(
            :mbsrtowcs, Csize_t, (Ptr{Cwchar_t}, Ptr{Ptr{UInt8}}, Csize_t, Ptr{UInt8}),
            w1, p1, l1 + 1, mbs
        )
        n1 == typemax(Csize_t) && return -2
        p2[] = pointer(c2)
        n2 = ccall(
            :mbsrtowcs, Csize_t, (Ptr{Cwchar_t}, Ptr{Ptr{UInt8}}, Csize_t, Ptr{UInt8}),
            w2, p2, l2 + 1, mbs
        )
        n2 == typemax(Csize_t) && return 2
    end
    if icase
        wstolower(w1, l1)
        wstolower(w2, l2)
    end
    return Int(ccall(:wcscoll, Cint, (Ptr{Cwchar_t}, Ptr{Cwchar_t}), w1, w2))
end

# PORT: pl-string.c mbscoll
"Compare the multibyte C strings `s1` and `s2` in the collation locale (pl-string.c)."
mbscoll(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int =
    int_mbscoll(s1, s2, false)

# PORT: pl-string.c mbscasecoll
"Compare the multibyte C strings `s1` and `s2` in the collation locale, ignoring case (pl-string.c)."
mbscasecoll(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int =
    int_mbscoll(s1, s2, true)
