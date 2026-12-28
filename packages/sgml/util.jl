# UPSTREAM: swipl-devel packages/sgml/util.c @ 13697a6fbd5b
# UPSTREAM: swipl-devel packages/sgml/util.h @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13SG2 (packages/sgml/util.c, util.h): the wide-string functions, the input and output character buffers
# and the file loader of the sgml package. Strings are `ichars` (sgmldefs.jl).
#
# DIVERGES (named once here):
#   (1) memory is Julia's: `sgml_malloc`, `sgml_calloc`, `sgml_realloc`, `sgml_free`, `sgml_nomem`, `free_icharbuf`,
#       `discard_ocharbuf` and `free_ocharbuf` have no counterpart;
#   (2) the buffer ring (`init_ring`, `my_ring`, `free_ring`, `stop_ring`, `str2ring`, `ringallo`) keeps results of a C function
#       alive; here a result is a fresh vector;
#   (3) the `__WINDOWS__` lines (util.c:55-60) name `open`, `close` and `read` of the Microsoft runtime; the file loader calls Julia's.

@inline _sgml_towlower(c::UInt32)::UInt32 = ccall(:towlower, Cuint, (Cuint,), c)   # towlower(c)

# PORT: util.c istrlen
function istrlen(s::ichars)::Int
    len = 0
    while sgml_at(s, len + 1) != 0
        len += 1
    end
    return len
end

# PORT: util.c istrdup
"A NUL-terminated copy of `s`; `nothing` for NULL."
function istrdup(s::Union{Nothing, ichars})::Union{Nothing, Vector{UInt32}}
    s === nothing && return nothing
    return istrndup(s, istrlen(s))
end

# PORT: util.c istrndup
function istrndup(s::ichars, len::Int)::Vector{UInt32}
    n = max(len, 0)
    dup = Vector{UInt32}(undef, n + 1)
    for i in 1:n
        dup[i] = s[i]
    end
    dup[n + 1] = 0
    return dup
end

# PORT: util.c istrcpy
# The caller sizes `d`, as in C.
function istrcpy(d::ichars, s::ichars)::ichars
    i = 1
    while sgml_at(s, i) != 0
        d[i] = s[i]
        i += 1
    end
    d[i] = 0
    return d
end

# PORT: util.c istrcat
function istrcat(d::ichars, s::ichars)::ichars
    n = istrlen(d)
    istrcpy(view(d, (n + 1):length(d)), s)
    return d
end

# PORT: util.c istrncpy
# No closing NUL is written, as in C.
function istrncpy(d::ichars, s::ichars, len::Int)::ichars
    i = 1
    while sgml_at(s, i) != 0 && i <= len
        d[i] = s[i]
        i += 1
    end
    return d
end

# PORT: util.c istrcaseeq
function istrcaseeq(s1::ichars, s2::ichars)::Bool
    i = 1
    while (c = sgml_at(s1, i)) != 0
        _sgml_towlower(sgml_at(s2, i)) != _sgml_towlower(c) && return false
        i += 1
    end
    return sgml_at(s2, i) == 0
end

# PORT: util.c istreq
function istreq(s1::ichars, s2::ichars)::Bool
    i = 1
    while sgml_at(s1, i) != 0 && sgml_at(s1, i) == sgml_at(s2, i)
        i += 1
    end
    return sgml_at(s1, i) == 0 && sgml_at(s2, i) == 0
end

# PORT: util.c istrncaseeq
function istrncaseeq(s1::ichars, s2::ichars, len::Int)::Bool
    i = 1
    len -= 1
    while len >= 0 && _sgml_towlower(sgml_at(s1, i)) == _sgml_towlower(sgml_at(s2, i))
        i += 1
        len -= 1
    end
    return len < 0
end

# PORT: util.c istrprefix
function istrprefix(pref::ichars, s::ichars)::Bool
    i = 1
    while sgml_at(pref, i) != 0 && sgml_at(pref, i) == sgml_at(s, i)
        i += 1
    end
    return sgml_at(pref, i) == 0
end

# PORT: util.c istrchr
# DIVERGES: the pointer is the index in `s`; NULL is `nothing`.
function istrchr(s::ichars, c::Int)::Union{Nothing, Int}
    i = 1
    while (x = sgml_at(s, i)) != 0
        c == x && return i
        i += 1
    end
    return nothing
end

# PORT: util.c istrupper
# DIVERGES: `toupper` is defined for `unsigned char` only; a code point above 255 is left as it is.
function istrupper(s::ichars)::ichars
    i = 1
    while (c = sgml_at(s, i)) != 0
        c <= 0xff && (s[i] = ccall(:toupper, Cint, (Cint,), c % Cint) % UInt32)     # *s = toupper(*s)
        i += 1
    end
    return s
end

# PORT: util.c istrlower
function istrlower(s::ichars)::ichars
    i = 1
    while (c = sgml_at(s, i)) != 0
        s[i] = _sgml_towlower(c)
        i += 1
    end
    return s
end

# PORT: util.c istrhash
function istrhash(t::ichars, tsize::Int)::Int
    value = UInt32(0)
    shift = UInt32(5)
    i = 1
    while (c = sgml_at(t, i)) != 0
        c -= UInt32('a')
        value ⊻= c << (shift & 0xf)
        shift ⊻= c
        i += 1
    end
    value ⊻= value >> 16
    return Int(value % (tsize % UInt32))
end

# PORT: util.c istrcasehash
function istrcasehash(t::ichars, tsize::Int)::Int
    value = UInt32(0)
    shift = UInt32(5)
    i = 1
    while (c = sgml_at(t, i)) != 0
        c = _sgml_towlower(c) - UInt32('a')                                        # case insensitive
        value ⊻= c << (shift & 0xf)
        shift ⊻= c
        i += 1
    end
    value ⊻= value >> 16
    return Int(value % (tsize % UInt32))
end

# A NUL-terminated `wchar_t` copy of `s`, for the libc calls below.
function _sgml_wcs(s::ichars)::Vector{Cwchar_t}
    n = istrlen(s)
    w = Vector{Cwchar_t}(undef, n + 1)
    for i in 1:n
        w[i] = s[i] % Cwchar_t
    end
    w[n + 1] = 0
    return w
end

# PORT: util.c istrtol
# DIVERGES: the value is returned (`nothing` for FALSE) instead of stored through `val`.
# `errno` is not cleared before the call, as in C.
function istrtol(s::ichars)::Union{Nothing, Int}
    sgml_at(s, 1) == 0 && return nothing
    w = _sgml_wcs(s)
    e = Ref{Ptr{Cwchar_t}}(C_NULL)
    ok = false
    v = Int64(0)
    GC.@preserve w begin
        v = ccall(:wcstoll, Clonglong, (Ptr{Cwchar_t}, Ptr{Ptr{Cwchar_t}}, Cint), w, e, 10)   # wcstoll(s, &e, 10)
        err = Libc.errno()
        ok = unsafe_load(e[]) == 0 && err != Libc.ERANGE
    end
    return ok ? Int(v) : nothing
end

# ── the input character buffer: collects data between SGML markup, such as <...> ──────────────────

# PORT: util.h icharbuf
mutable struct icharbuf
    allocated::Int
    size::Int
    limit::Int              # in bytes; 0: none
    limit_reached::Bool
    data::Vector{UInt32}    # `allocated` elements
end

# PORT: util.c new_icharbuf
new_icharbuf(limit::Int)::icharbuf = icharbuf(0, 0, limit, false, UInt32[])

# PORT: util.c __add_icharbuf
function __add_icharbuf(buf::icharbuf, chr::Int)::Nothing
    if buf.size == buf.allocated
        sz = buf.allocated != 0 ? buf.allocated * 2 : 128
        if buf.limit != 0 && sz * sizeof(ichar) > buf.limit
            buf.limit_reached = true
            return nothing
        end
        buf.allocated = sz
        resize!(buf.data, sz)
    end
    buf.data[buf.size + 1] = chr % UInt32
    buf.size += 1
    return nothing
end

# PORT: util.h add_icharbuf
@inline function add_icharbuf(buf::icharbuf, chr::Int)::Nothing
    if buf.size < buf.allocated && chr < 128
        buf.data[buf.size + 1] = chr % UInt32
        buf.size += 1
    else
        __add_icharbuf(buf, chr)
    end
    return nothing
end

# PORT: util.c del_icharbuf
function del_icharbuf(buf::icharbuf)::Nothing
    buf.size > 0 && (buf.size -= 1)
    return nothing
end

# PORT: util.c terminate_icharbuf
"""
Add a closing 0 without changing the size. If the buffer is full and cannot grow because of the memory limit, the last
character is replaced; the parser reports `limit_reached` (util.c).
"""
function terminate_icharbuf(buf::icharbuf)::Nothing
    if buf.size < buf.allocated
        buf.data[buf.size + 1] = UInt32(0)
    else
        size0 = buf.size

        add_icharbuf(buf, 0)
        if buf.size > size0
            buf.size -= 1
        elseif buf.size > 0
            buf.size -= 1
            buf.data[buf.size + 1] = UInt32(0)
        end
    end
    return nothing
end

# PORT: util.c empty_icharbuf
function empty_icharbuf(buf::icharbuf)::Nothing
    buf.size = 0
    return nothing
end

# ── the output character buffer ───────────────────────────────────────────────────────────────────

const _SGML_LOCALBUF = 256

# PORT: util.h ocharbuf
# `data === localbuf` while the initial local store is in use.
mutable struct ocharbuf
    allocated::Int
    size::Int
    limit::Int              # in bytes; 0: none
    limit_reached::Bool
    data::Vector{UInt32}    # the union member `data.w`
    localbuf::Vector{UInt32}
end

# PORT: util.c init_ocharbuf
function init_ocharbuf(buf::ocharbuf, limit::Int)::ocharbuf
    buf.size = 0
    buf.allocated = length(buf.localbuf)
    buf.limit = limit
    buf.limit_reached = false
    buf.data = buf.localbuf
    return buf
end

# PORT: util.c new_ocharbuf
function new_ocharbuf(limit::Int)::ocharbuf
    localbuf = zeros(UInt32, _SGML_LOCALBUF)
    return init_ocharbuf(ocharbuf(0, 0, 0, false, localbuf, localbuf), limit)
end

# PORT: util.c malloc_ocharbuf
function malloc_ocharbuf(buf::ocharbuf)::ocharbuf
    if buf.data === buf.localbuf
        data = Vector{UInt32}(undef, buf.size + 1)
        copyto!(data, 1, buf.localbuf, 1, min(buf.size + 1, length(buf.localbuf)))
        data[buf.size + 1] = 0
        buf.data = data
    else
        terminate_ocharbuf(buf)
    end
    return buf
end

# PORT: util.h fetch_ocharbuf
fetch_ocharbuf(buf::ocharbuf, at::Int)::UInt32 = buf.data[at + 1]

# PORT: util.h poke_ocharbuf
function poke_ocharbuf(buf::ocharbuf, at::Int, chr::Int)::Nothing
    buf.data[at + 1] = chr % UInt32
    return nothing
end

# PORT: util.c add_ocharbuf
# `at`, `size` count from 0 as in C.
function add_ocharbuf(buf::ocharbuf, chr::Int)::Nothing
    needed = 1
    if buf.size + needed > buf.allocated
        sz = buf.allocated * 2
        if buf.limit != 0 && sz * sizeof(ichar) > buf.limit
            buf.limit_reached = true
            return nothing
        end
        buf.allocated = sz
        if buf.data !== buf.localbuf
            resize!(buf.data, sz)
        else
            buf.data = Vector{UInt32}(undef, sz)
            copyto!(buf.data, buf.localbuf)
        end
    end
    buf.data[buf.size + 1] = chr % UInt32                                          # put_wchar
    buf.size += needed
    return nothing
end

# PORT: util.c del_ocharbuf
function del_ocharbuf(buf::ocharbuf)::Nothing
    buf.size > 0 && (buf.size -= 1)                                                # get_wchar_r
    return nothing
end

# PORT: util.c terminate_ocharbuf
"Add a closing 0 without changing the size, as `terminate_icharbuf` (util.c)."
function terminate_ocharbuf(buf::ocharbuf)::Nothing
    if buf.size < buf.allocated
        buf.data[buf.size + 1] = UInt32(0)
    else
        size0 = buf.size

        add_ocharbuf(buf, 0)
        if buf.size > size0
            buf.size -= 1
        elseif buf.size > 0
            buf.size -= 1
            buf.data[buf.size + 1] = UInt32(0)
        end
    end
    return nothing
end

# PORT: util.c empty_ocharbuf
"Set the size to 0, and give up the buffer after a big lump has been in it."
function empty_ocharbuf(buf::ocharbuf)::Nothing
    buf.size = 0
    if buf.allocated > 8192
        @assert buf.data !== buf.localbuf
        buf.allocated = length(buf.localbuf)
        buf.data = buf.localbuf
    end
    return nothing
end

# ── conversions and files ─────────────────────────────────────────────────────────────────────────

# PORT: util.c str_summary
function str_summary(s::ichars, len::Int)::ichars
    l = istrlen(s)
    l < len && return s
    buf = zeros(UInt32, len + 10)
    for i in 1:(len - 5)
        buf[i] = sgml_at(s, i)
    end
    for (i, c) in enumerate(" ... ")
        buf[len - 5 + i] = UInt32(c)
    end
    for i in 1:5                                                                   # &s[l-5] and its NUL
        buf[len + i] = s[l - 5 + i]
    end
    return buf
end

# PORT: util.c utf8towcs
# `in` ends at its first 0 byte or at the end of the vector; the result is NUL-terminated.
function utf8towcs(in_::Vector{UInt8})::Vector{UInt32}
    z = findfirst(==(0x00), in_)
    sl = z === nothing ? length(in_) : z - 1
    out = UInt32[]
    i = 1
    while i <= sl
        i, chr = sgml_utf8_get_char(in_, i)
        push!(out, chr % UInt32)
    end
    push!(out, 0)
    return out
end

# PORT: util.c wcstoutf8 as sgml_wcstoutf8
# The result has no closing NUL. (`wcstoutf8` is the name of the Windows layer's function.)
function sgml_wcstoutf8(in_::ichars)::Vector{UInt8}
    o = UInt8[]
    i = 1
    while (c = sgml_at(in_, i)) != 0
        sgml_utf8_put_char(o, c % Int32 % Int)
        i += 1
    end
    return o
end

# The multibyte form of `name` in the current locale, NUL-terminated; `nothing` when the C code sees
# `mbl == 0` (the empty name) or the conversion fails.
function _sgml_mbs(name::ichars)::Union{Nothing, Vector{UInt8}}
    w = _sgml_wcs(name)
    mbl = ccall(:wcstombs, Csize_t, (Ptr{UInt8}, Ptr{Cwchar_t}, Csize_t), C_NULL, w, 0)   # wcstombs(NULL, name, 0)
    (mbl == 0 || mbl == typemax(Csize_t)) && return nothing
    mbs = zeros(UInt8, mbl + 1)
    ccall(:wcstombs, Csize_t, (Ptr{UInt8}, Ptr{Cwchar_t}, Csize_t), mbs, w, mbl + 1)      # wcstombs(mbs, name, mbl+1)
    return mbs
end

# PORT: util.c wfopen
# DIVERGES: a `mbl` of `(size_t)-1` is refused (C goes on to `sgml_malloc(0)`); the result is a `FILE *`.
function wfopen(name::ichars, mode::String)::Ptr{Cvoid}
    mbs = _sgml_mbs(name)
    mbs === nothing && return C_NULL
    return ccall(:fopen, Ptr{Cvoid}, (Ptr{UInt8}, Cstring), mbs, mode)             # f = fopen(mbs, mode)
end

# PORT: util.c wopen
function wopen(name::ichars, flags::Cint)::Cint
    mbs = _sgml_mbs(name)
    mbs === nothing && return Cint(-1)
    return ccall(:open, Cint, (Ptr{UInt8}, Cint), mbs, flags)                      # fd = open(mbs, flags)
end

# PORT: util.c load_sgml_file_to_charp
# DIVERGES: the `length` out-parameter is the second result. As in C the size `fstat` gives is read, no more.
"""
Load `file` into an `ichar` buffer, one element per byte, ending lines with CR LF when `normalise_rsre`:
`(buffer, length)`, or `nothing` when the file cannot be read.
"""
function load_sgml_file_to_charp(
    file::ichars, normalise_rsre::Bool
)::Union{Nothing, Tuple{Vector{UInt32}, Int}}
    fd = wopen(file, Cint(0))                                                      # O_RDONLY
    fd >= 0 || return nothing
    left = Int(filesize(RawFD(fd)))                                                # fstat(fd, &buf); buf.st_size
    r = Vector{UInt8}(undef, left)
    s = 1
    while left > 0
        n = GC.@preserve r ccall(
            :read, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), fd, pointer(r, s), left
        )                                                                          # read(fd, s, len)
        if n < 0
            ccall(:close, Cint, (Cint,), fd)                                       # I/O error
            return nothing
        end
        n == 0 && break
        left -= Int(n)
        s += Int(n)
    end
    len = s - 1
    resize!(r, len)
    ccall(:close, Cint, (Cint,), fd)
    z = findfirst(==(0x00), r)                                                     # the loops stop at a NUL
    sl = z === nothing ? len : z - 1
    # `s[-1]` after the read loop is the last byte read
    last_is_lf = normalise_rsre && len > 0 && r[len] == UInt8('\n')
    r2 = UInt32[]
    for i in 1:sl
        c = r[i]
        if c == UInt8('\n')
            (i > 1 && r[i - 1] != UInt8('\r')) && push!(r2, UInt32(CR))
            push!(r2, UInt32(LF))
        else
            push!(r2, (c % Int8) % UInt32)                                         # *t++ = *s: `char` is signed
        end
    end
    n2 = length(r2)
    push!(r2, 0)
    if last_is_lf && n2 > 0
        r2[n2] = 0                                                                 # delete last LF
        n2 -= 1
    end
    return (r2, n2)
end

# PORT: util.c wputs
# DIVERGES: C's `stderr` is the argument `err`, as in sgml.jl. (upstream: a help for the debugger, nothing calls it)
"Write the text `s` to the error stream (util.c)."
function wputs(s::ichars, err::IO=stderr)::Nothing
    print(err, String(Char[Char(sgml_at(s, i)) for i in 1:istrlen(s)]))    # fwprintf(stderr, L"%ls", s)
    return nothing
end
