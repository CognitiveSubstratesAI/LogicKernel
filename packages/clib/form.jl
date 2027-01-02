# UPSTREAM: swipl-devel packages/clib/form.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CCGI (packages/clib/form.c, form.h): breaking the data of a WWW form (`name=value&...` or a multipart body) into
# its fields, and reading that data from `QUERY_STRING` or the standard input. Called by packages/clib/cgi.jl.
#
# DIVERGES (named once here, cited by the functions):
#   (1) a C `char *` is a `Vector{UInt8}` and a 1-based index; the byte at and past the end reads as NUL (`_form_at`);
#   (2) `ld` is an argument, the errors are raised in it; the callbacks get the name and value as views;
#   (3) no `SHORTVALUE` stack buffer: the decoded value is always a fresh vector.

# ORIGINAL (S13CCGI): DIVERGES (1), the byte `s[i]` of a C string, NUL outside it.
"The byte `i` of `s`, or NUL outside it."
_form_at(s::AbstractVector{UInt8}, i::Int)::UInt8 = 1 <= i <= length(s) ? s[i] : 0x00

# ORIGINAL (S13CCGI): `strchr(s+from, c)`: it stops at the NUL that ends the C string.
"The index of the first byte `c` of `s` from `from` on, before a NUL, or 0."
function _form_strchr(s::AbstractVector{UInt8}, from::Int, c::UInt8)::Int
    i = from
    while _form_at(s, i) != 0x00
        s[i] == c && return i
        i += 1
    end
    return 0
end

# ORIGINAL (S13CCGI): `strncmp(s+at, name, strlen(name)) == 0`.
"True when the bytes of `s` at `at` are `name`."
function _form_starts(s::AbstractVector{UInt8}, at::Int, name::AbstractVector{UInt8})::Bool
    for k in eachindex(name)
        _form_at(s, at + k - 1) == name[k] || return false
    end
    return true
end

# PORT: form.c dehex
# DIVERGES: -1 is the `Int` -1 (upstream: a `char`).
"The value of the hexadecimal digit `chr`, or -1 (form.c)."
function dehex(chr::UInt8)::Int
    if chr >= UInt8('0') && chr <= UInt8('9')
        return Int(chr - UInt8('0'))
    end
    if chr >= UInt8('A') && chr <= UInt8('F')
        return Int(chr - UInt8('A')) + 10
    end
    if chr >= UInt8('a') && chr <= UInt8('f')
        return Int(chr - UInt8('a')) + 10
    end
    return -1
end

# PORT: form.c form_argument_decode
# DIVERGES: (3) the result is the vector of the bytes written; `nothing` is upstream's `(size_t)-1` (syntax error).
"Decode `+` and `%XX` in the bytes `first:last-1` of `in`; `nothing` for a bad `%` (form.c)."
function form_argument_decode(
    in::Vector{UInt8}, first::Int, last::Int
)::Union{Nothing, Vector{UInt8}}
    out = UInt8[]
    i = first
    while i < last
        c = in[i]
        if c == UInt8('+')
            push!(out, UInt8(' '))
        elseif c == UInt8('%')
            if i + 2 < last
                h1 = dehex(in[i += 1])
                h2 = dehex(in[i += 1])
                (h1 < 0 || h2 < 0) && return nothing
                push!(out, UInt8(h1 << 4 | h2))
            else
                return nothing                                  # syntax error
            end
        else
            push!(out, c)
        end
        i += 1
    end
    return out
end

# PORT: form.c break_form_argument
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1), (2), (3); the `resource_error(memory)` of its `malloc` is not reached.
"Call `func(ld, name, value, closure)` for each `name=value` of `formdata`; false when an error is raised (form.c)."
function break_form_argument(
    ld::PL_local_data{T}, formdata::Vector{UInt8}, func::F, closure::term_t
)::Bool where {T, F}
    p = 1
    # SYNC: packages-clib 1cdbe1c (after 11.1.3): the segment ends at `&` first; an empty one is skipped, one without
    # `=` is a name with the empty value
    while _form_at(formdata, p) != 0x00
        e = _form_strchr(formdata, p, UInt8('&'))
        if e == 0                                               # end = formdata+strlen(formdata)
            e = p
            while _form_at(formdata, e) != 0x00
                e += 1
            end
        end
        if e == p                                               # empty segment: skip the &
            p += 1
            continue
        end
        eq = _form_strchr(formdata, p, UInt8('='))              # memchr(formdata, '=', end-formdata)
        if eq != 0 && eq < e
            nlen = eq - p
            val = eq + 1
        else                                                    # no =: name with empty value
            nlen = e - p
            val = e
        end
        value = form_argument_decode(formdata, val, e)
        value === nothing && return PL_syntax_error(ld, "cgi_value", nothing)
        func(ld, view(formdata, p:(p + nlen - 1)), view(value, 1:length(value)), closure) ||
            return false
        p = _form_at(formdata, e) != 0x00 ? e + 1 : e
    end
    return true
end

# PORT: form.c find_boundary
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1) 0 is `NULL`.
"The index of the boundary line that holds `boundary`, from `data` up to `last`, or 0; not before `start` (form.c)."
function find_boundary(
    s::Vector{UInt8}, start::Int, data::Int, last::Int, boundary::AbstractVector{UInt8}
)::Int
    while data < last && !_form_starts(s, data, boundary)
        data += 1
    end
    if data < last
        while data > start && s[data - 1] == UInt8('-')
            data -= 1
        end
        return data
    end
    return 0
end

# PORT: form.c attribute_of_multipart_header
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1) the answer is the range of the value, `nothing` is `NULL`; the byte that ends it is set to NUL, as
# upstream.
"Find the attribute `name` in the mime header `header:endheader-1` of a multipart field (form.c)."
function attribute_of_multipart_header(
    s::Vector{UInt8}, name::AbstractVector{UInt8}, header::Int, endheader::Int
)::Union{Nothing, UnitRange{Int}}
    nlen = length(name)
    start = header
    while header < endheader && !(
        _form_starts(s, header, name) && _form_at(s, header + nlen) == UInt8('=') &&
        (header == start || !isalnum_c(s[header - 1]))
    )
        header += 1
    end
    if header < endheader
        header += nlen + 1
        if _form_at(s, header) == UInt8('"')
            value = header + 1
            e = _form_strchr(s, value, UInt8('"'))
            if e != 0
                s[e] = 0x00
                return value:(e - 1)
            end
        else
            e = header
            while _form_at(s, e) != 0x00 && isalnum_c(s[e])
                e += 1
            end
            e <= length(s) && (s[e] = 0x00)
            return header:(e - 1)
        end
    end
    return nothing
end

# ORIGINAL (S13CCGI): `isalnum(c&0xff)` of the C locale.
"True for an ASCII letter or digit."
function isalnum_c(c::UInt8)::Bool
    return (UInt8('0') <= c <= UInt8('9')) || (UInt8('A') <= c <= UInt8('Z')) ||
           (UInt8('a') <= c <= UInt8('z'))
end

# PORT: form.c looking_at_blank_lines
# DIVERGES: (1) 0 is `NULL`.
"The index after `n` blank lines at `line`, or 0 when they are not there (form.c)."
function looking_at_blank_lines(s::Vector{UInt8}, line::Int, n::Int)::Int
    while n > 0
        n -= 1
        if _form_at(s, line) == UInt8('\r') && _form_at(s, line + 1) == UInt8('\n')
            line += 2
        elseif _form_at(s, line) == UInt8('\n')
            line += 1
        else
            return 0
        end
    end
    return line
end

# PORT: form.c next_line
# DIVERGES: (1) 0 is `NULL`.
"The index of the line after the one at `in`, or 0 (form.c)."
function next_line(s::Vector{UInt8}, in::Int)::Int
    i = _form_strchr(s, in, UInt8('\n'))
    return i == 0 ? 0 : i + 1
end

# PORT: form.c break_multipart
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1), (2); `formdata` is changed in place (the NULs), as upstream's.
"Call `func(ld, name, value, filename, closure)` for each field of the multipart body (form.c)."
function break_multipart(
    ld::PL_local_data{T}, formdata::Vector{UInt8}, len::Int,
    boundary::AbstractVector{UInt8}, func::F, closure::term_t
)::Bool where {T, F}
    p = 1
    enddata = 1 + len
    while p < enddata
        data = 0
        p = find_boundary(formdata, 1, p, enddata, boundary)
        p == 0 && break
        p = next_line(formdata, p)
        p == 0 && break
        header = p
        while p < enddata                                       # find the end of the header
            e = looking_at_blank_lines(formdata, p, 2)
            if e != 0
                formdata[p] = 0x00
                p = data = e
                break
            end
            p += 1
        end
        data == 0 && break
        name = attribute_of_multipart_header(formdata, codeunits("name"), header, data)
        if name === nothing
            t = PL_new_term_ref(ld)
            PL_put_atom(ld, t, mk_sym(T, :name))
            return PL_existence_error(ld, "field", t)
        end
        filename = attribute_of_multipart_header(
            formdata, codeunits("filename"), header, data
        )
        p = find_boundary(formdata, data, data, enddata, boundary)
        p == 0 && break
        e = p                                                   # remove line ending before boundary
        if e > data && formdata[e - 1] == UInt8('\n')
            e -= 1
            e > data && formdata[e - 1] == UInt8('\r') && (e -= 1)
        end
        e <= length(formdata) && (formdata[e] = 0x00)
        nlen = 0                                                # strlen(name)
        while _form_at(formdata, first(name) + nlen) != 0x00
            nlen += 1
        end
        func(
            ld, view(formdata, first(name):(first(name) + nlen - 1)),
            view(formdata, data:(e - 1)), filename, closure
        ) || return false
    end
    return true
end

# ORIGINAL (S13CCGI): the label `no_data` of `get_raw_form_data`.
"Raise the error of a failed or short read of the CGI data (form.c)."
function _form_no_data(ld::PL_local_data{T}, e::Int)::Nothing where {T}
    obj = PL_new_term_ref(ld)
    PL_put_atom(ld, obj, mk_nil(T))                             # PL_put_nil(obj)
    pl_error(ld, CLIB_ERR_ERRNO, e, "read", "cgi_data", obj)
    return nothing
end

const EINTR = 4                                 # errno.h (Linux)

# PORT: form.c get_raw_form_data
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1), (2); the answer is the data and its length, `nothing` is upstream's `false`; `maxlen` 0 is its `NULL`
# or 0 `*lenp`. A forced difference in the read loop: the descriptor may be non-blocking in a Julia process (libuv):
# `EAGAIN` waits with `poll(2)`.
"The CGI data: standard input for `REQUEST_METHOD=POST`, else `QUERY_STRING`; `nothing` when raised (form.c)."
function get_raw_form_data(
    ld::PL_local_data{T}, maxlen::Int=0
)::Union{Nothing, Tuple{Vector{UInt8}, Int}} where {T}
    method = getenv3("REQUEST_METHOD")
    if method !== nothing && method == "POST"
        lenvar = getenv3("CONTENT_LENGTH")
        if lenvar === nothing
            env = PL_new_term_ref(ld)
            PL_put_atom(ld, env, mk_sym(T, :CONTENT_LENGTH))
            PL_existence_error(ld, "environment", env)
            return nothing
        end
        len = Int(ccall((:atol, LIBC), Clong, (Cstring,), lenvar))      # len = atol(lenvar)
        if len < 0
            t = PL_new_term_ref(ld)
            PL_put_int64_api(ld, t, len) || return nothing
            pl_error(ld, CLIB_ERR_DOMAIN, t, "content_length"; msg="< 0")
            return nothing
        end
        if maxlen != 0 && len > maxlen
            t = PL_new_term_ref(ld)
            PL_put_int64_api(ld, t, len) || return nothing
            pl_error(ld, CLIB_ERR_DOMAIN, t, "content_length"; msg="> $(maxlen)")
            return nothing
        end
        total = len
        s = len == typemax(Int) ? Ptr{UInt8}(0) : Ptr{UInt8}(Libc.malloc(len + 1))
        if s == C_NULL
            PL_resource_error(ld, "memory")
            return nothing
        end
        q = s
        while len > 0
            @static if !Sys.iswindows()                         # the wait of the read: the other tasks run, a signal is seen
                if S__poll(ld, nothing, Cint(0), _POLLIN, -1) == S_SIGNALLED
                    PL_handle_signals(ld) >= 0 && continue
                    Libc.free(s)
                    return nothing
                end
            end
            # read(fileno(stdin), q, RDLEN(len))
            done = @crt_ccall read(
                0::Cint, q::Ptr{UInt8}, (len % _crt_size_t)::_crt_size_t
            )::_crt_ssize_t
            if done > 0
                q += done
                len -= Int(done)
                continue
            end
            e = done == 0 ? Int(Libc.EIO) : Int(Libc.errno())   # premature end of input
            if done < 0 && e == Libc.EINTR
                PL_handle_signals(ld) >= 0 && continue
                Libc.free(s)
                return nothing
            end
            e == EAGAIN && continue                             # poll(&pfd, 1, -1): above
            Libc.free(s)
            return _form_no_data(ld, e)
        end
        data = Vector{UInt8}(undef, total)
        total > 0 && unsafe_copyto!(pointer(data), s, total)
        Libc.free(s)
        return (data, total)
    end
    query = getenv3("QUERY_STRING")
    if query !== nothing
        data = Vector{UInt8}(codeunits(query))
        return (data, length(data))
    end
    env = PL_new_term_ref(ld)
    PL_put_atom(ld, env, mk_sym(T, :QUERY_STRING))
    PL_existence_error(ld, "environment", env)
    return nothing
end
