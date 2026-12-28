# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/runtime/api.c @ b8570e776407
# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/runtime/utilities.c @ b8570e776407
# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/runtime/header.h @ b8570e776407
# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/runtime/api.h @ b8570e776407
# CLASS: code
# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/runtime/api.c (licence: the package's)
# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/runtime/utilities.c (licence: the package's)
# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/runtime/header.h (licence: the package's)
# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/runtime/api.h (licence: the package's)
# "The C version of the libstemmer library" from http://snowball.tartarus.org (libstemmer_c/README.SWIPL), distributed
# with SWI-Prolog.
#
# S13SNOW1: the run time of the Snowball stemmers in packages/nlp/stemmer/ (translated by tools/snowball_c2jl.py). Offsets
# (`c`, `l`, `lb`, `bra`, `ket`) are the C's 0-based offsets; the buffer `p` is a `Vector{UInt8}` whose length is the C's
# `SIZE(p)`, so byte `p[c]` of the C is `p[c + 1]` here. Allocation failure throws `OutOfMemoryError`; the C's NULL and -1
# returns for it do not exist, and `SN_close_env`, `lose_s`, `create_s`'s capacity and `increase_size` are Julia's GC and
# `resize!`.

# The C's `symbol` (header.h: `unsigned char`) is `UInt8` here: the kernel's name `symbol` is pl-table.h's struct.

# PORT: header.h among as SN_among
# DIVERGES: the member `function` is a number (0: none) that the language's `call` function dispatches on, since a Julia field
# holding any of several functions has no concrete type.
"One entry of an `among` table (header.h `struct among`)."
struct SN_among
    s_size::Int
    s::Vector{UInt8}
    substring_i::Int
    result::Int
    func::Int
end

# PORT: header.h SN_env
"The state of a stemmer (header.h `struct SN_env`)."
mutable struct SN_env
    p::Vector{UInt8}
    c::Int
    l::Int
    lb::Int
    bra::Int
    ket::Int
    S::Vector{Vector{UInt8}}
    I::Vector{Int}
    B::Vector{UInt8}
end

# PORT: utilities.c NULL as SN_NULL
# DIVERGES: the C's NULL `symbol *` is this one vector, compared by `===`.
# (No docstring: Julia would keep a second binding of the vector for it.)
const SN_NULL = UInt8[]

# PORT: utilities.c create_s
"A new text buffer of `SIZE` `CREATE_SIZE` = 1 (utilities.c)."
create_s() = zeros(UInt8, 1)

# PORT: api.c SN_create_env
"A stemmer state with `S_size` buffers, `I_size` integers and `B_size` booleans (api.c)."
function SN_create_env(S_size::Int, I_size::Int, B_size::Int)::SN_env
    return SN_env(
        create_s(), 0, 0, 0, 0, 0, Vector{UInt8}[create_s() for _ in 1:S_size],
        zeros(Int, I_size), zeros(UInt8, B_size)
    )
end

# PORT: api.c SN_set_current
"Make the `size` bytes of `s` the text of `z` (api.c)."
function SN_set_current(z::SN_env, size::Int, s::Vector{UInt8})::Int
    err = replace_s(z, 0, z.l, size, s)[1]
    z.c = 0
    return err
end

# PORT: utilities.c skip_utf8
"The offset `n` characters after `c` (`n` >= 0) or before it, -1 on failure (utilities.c)."
function skip_utf8(p::Vector{UInt8}, c::Int, lb::Int, l::Int, n::Int)::Int
    if n >= 0
        while n > 0
            c >= l && return -1
            b = p[c + 1]
            c += 1
            if b >= 0xC0
                while c < l
                    b = p[c + 1]
                    (b >= 0xC0 || b < 0x80) && break
                    c += 1
                end
            end
            n -= 1
        end
    else
        while n < 0
            c <= lb && return -1
            c -= 1
            b = p[c + 1]
            if b >= 0x80
                while c > lb
                    b = p[c + 1]
                    b >= 0xC0 && break
                    c -= 1
                end
            end
            n += 1
        end
    end
    return c
end

# PORT: utilities.c get_utf8
# DIVERGES: returns `(width, code point)` where the C writes `*slot`.
"The character at offset `c` (utilities.c)."
function get_utf8(p::Vector{UInt8}, c::Int, l::Int)::Tuple{Int, Int}
    c >= l && return (0, 0)
    b0 = Int(p[c + 1])
    c += 1
    (b0 < 0xC0 || c == l) && return (1, b0)
    b1 = Int(p[c + 1])
    c += 1
    (b0 < 0xE0 || c == l) && return (2, (b0 & 0x1F) << 6 | (b1 & 0x3F))
    return (3, (b0 & 0xF) << 12 | (b1 & 0x3F) << 6 | (Int(p[c + 1]) & 0x3F))
end

# PORT: utilities.c get_b_utf8
# DIVERGES: as `get_utf8`.
"The character before offset `c` (utilities.c)."
function get_b_utf8(p::Vector{UInt8}, c::Int, lb::Int)::Tuple{Int, Int}
    c <= lb && return (0, 0)
    c -= 1
    b0 = Int(p[c + 1])
    (b0 < 0x80 || c == lb) && return (1, b0)
    c -= 1
    b1 = Int(p[c + 1])
    (b1 >= 0xC0 || c == lb) && return (2, (b1 & 0x1F) << 6 | (b0 & 0x3F))
    c -= 1
    return (3, (Int(p[c + 1]) & 0xF) << 12 | (b1 & 0x3F) << 6 | (b0 & 0x3F))
end

# PORT: utilities.c in_grouping_U
"Skip the character(s) of the grouping `s` forwards (utilities.c)."
function in_grouping_U(z::SN_env, s::Vector{UInt8}, min::Int, max::Int, repeat::Int)::Int
    while true
        w, ch = get_utf8(z.p, z.c, z.l)
        w == 0 && return -1
        if ch > max || (ch -= min) < 0 || (s[(ch >> 3) + 1] & (0x01 << (ch & 0x7))) == 0
            return w
        end
        z.c += w
        repeat == 0 && break
    end
    return 0
end

# PORT: utilities.c in_grouping_b_U
"Skip the character(s) of the grouping `s` backwards (utilities.c)."
function in_grouping_b_U(z::SN_env, s::Vector{UInt8}, min::Int, max::Int, repeat::Int)::Int
    while true
        w, ch = get_b_utf8(z.p, z.c, z.lb)
        w == 0 && return -1
        if ch > max || (ch -= min) < 0 || (s[(ch >> 3) + 1] & (0x01 << (ch & 0x7))) == 0
            return w
        end
        z.c -= w
        repeat == 0 && break
    end
    return 0
end

# PORT: utilities.c out_grouping_U
"Skip the character(s) outside the grouping `s` forwards (utilities.c)."
function out_grouping_U(z::SN_env, s::Vector{UInt8}, min::Int, max::Int, repeat::Int)::Int
    while true
        w, ch = get_utf8(z.p, z.c, z.l)
        w == 0 && return -1
        if !(ch > max || (ch -= min) < 0 || (s[(ch >> 3) + 1] & (0x01 << (ch & 0x7))) == 0)
            return w
        end
        z.c += w
        repeat == 0 && break
    end
    return 0
end

# PORT: utilities.c out_grouping_b_U
"Skip the character(s) outside the grouping `s` backwards (utilities.c)."
function out_grouping_b_U(z::SN_env, s::Vector{UInt8}, min::Int, max::Int, repeat::Int)::Int
    while true
        w, ch = get_b_utf8(z.p, z.c, z.lb)
        w == 0 && return -1
        if !(ch > max || (ch -= min) < 0 || (s[(ch >> 3) + 1] & (0x01 << (ch & 0x7))) == 0)
            return w
        end
        z.c -= w
        repeat == 0 && break
    end
    return 0
end

# The C's non-UTF-8 groupings (`in_grouping`, `in_grouping_b`, `out_grouping`, `out_grouping_b`) are not called by the UTF-8 stemmers and are
# not here; `debug` of utilities.c is inside `#if 0`.

# PORT: utilities.c eq_s
"Is `s` next in the text; then move over it (utilities.c)."
function eq_s(z::SN_env, s_size::Int, s::Vector{UInt8})::Int
    z.l - z.c < s_size && return 0
    for i in 1:s_size
        z.p[z.c + i] == s[i] || return 0
    end
    z.c += s_size
    return 1
end

# PORT: utilities.c eq_s_b
"Is `s` just before the cursor; then move back over it (utilities.c)."
function eq_s_b(z::SN_env, s_size::Int, s::Vector{UInt8})::Int
    z.c - z.lb < s_size && return 0
    for i in 1:s_size
        z.p[z.c - s_size + i] == s[i] || return 0
    end
    z.c -= s_size
    return 1
end

# PORT: utilities.c eq_v
"`eq_s` of a whole buffer (utilities.c)."
eq_v(z::SN_env, p::Vector{UInt8}) = eq_s(z, length(p), p)

# PORT: utilities.c eq_v_b
"`eq_s_b` of a whole buffer (utilities.c)."
eq_v_b(z::SN_env, p::Vector{UInt8}) = eq_s_b(z, length(p), p)

# PORT: utilities.c find_among
"Search the table `v` for the text after the cursor; its `result`, or 0 (utilities.c)."
function find_among(
    call::F, z::SN_env, v::Vector{SN_among}, v_size::Int
)::Int where {F <: Function}
    i = 0
    j = v_size
    c = z.c
    l = z.l
    common_i = 0
    common_j = 0
    first_key_inspected = false
    while true
        k = i + ((j - i) >> 1)
        diff = 0
        common = common_i < common_j ? common_i : common_j          # smaller
        w = v[k + 1]
        for i2 in common:(w.s_size - 1)
            if c + common == l
                diff = -1
                break
            end
            diff = Int(z.p[c + common + 1]) - Int(w.s[i2 + 1])
            diff != 0 && break
            common += 1
        end
        if diff < 0
            j = k
            common_j = common
        else
            i = k
            common_i = common
        end
        if j - i <= 1
            i > 0 && break                                          # v->s has been inspected
            j == i && break                                         # only one item in v
            first_key_inspected && break
            first_key_inspected = true
        end
    end
    while true
        w = v[i + 1]
        if common_i >= w.s_size
            z.c = c + w.s_size
            w.func == 0 && return w.result
            res = call(z, w.func)::Int
            z.c = c + w.s_size
            res != 0 && return w.result
        end
        i = w.substring_i
        i < 0 && return 0
    end
end

# PORT: utilities.c find_among_b
"`find_among` for backwards processing (utilities.c)."
function find_among_b(
    call::F, z::SN_env, v::Vector{SN_among}, v_size::Int
)::Int where {F <: Function}
    i = 0
    j = v_size
    c = z.c
    lb = z.lb
    common_i = 0
    common_j = 0
    first_key_inspected = false
    while true
        k = i + ((j - i) >> 1)
        diff = 0
        common = common_i < common_j ? common_i : common_j
        w = v[k + 1]
        for i2 in (w.s_size - 1 - common):-1:0
            if c - common == lb
                diff = -1
                break
            end
            diff = Int(z.p[c - common]) - Int(w.s[i2 + 1])          # q[-common], q = p + c - 1
            diff != 0 && break
            common += 1
        end
        if diff < 0
            j = k
            common_j = common
        else
            i = k
            common_i = common
        end
        if j - i <= 1
            i > 0 && break
            j == i && break
            first_key_inspected && break
            first_key_inspected = true
        end
    end
    while true
        w = v[i + 1]
        if common_i >= w.s_size
            z.c = c - w.s_size
            w.func == 0 && return w.result
            res = call(z, w.func)::Int
            z.c = c - w.s_size
            res != 0 && return w.result
        end
        i = w.substring_i
        i < 0 && return 0
    end
end

# PORT: utilities.c replace_s
# DIVERGES: returns `(0, adjustment)` where the C returns 0 and writes `*adjptr`.
"Replace the bytes `c_bra` to `c_ket` of the text by the `s_size` bytes of `s` (utilities.c)."
function replace_s(
    z::SN_env, c_bra::Int, c_ket::Int, s_size::Int, s::Vector{UInt8}
)::Tuple{Int, Int}
    adjustment = s_size - (c_ket - c_bra)
    len = length(z.p)
    if adjustment != 0
        adjustment > 0 && resize!(z.p, adjustment + len)
        copyto!(z.p, c_ket + adjustment + 1, z.p, c_ket + 1, len - c_ket)     # memmove
        adjustment < 0 && resize!(z.p, adjustment + len)
        z.l += adjustment
        if z.c >= c_ket
            z.c += adjustment
        elseif z.c > c_bra
            z.c = c_bra
        end
    end
    s_size == 0 || copyto!(z.p, c_bra + 1, s, 1, s_size)
    return (0, adjustment)
end

# PORT: utilities.c slice_check
"-1 when `bra`, `ket` and `l` do not describe a slice of the text (utilities.c)."
function slice_check(z::SN_env)::Int
    (z.bra < 0 || z.bra > z.ket || z.ket > z.l || z.l > length(z.p)) && return -1
    return 0
end

# PORT: utilities.c slice_from_s
"Replace the slice by `s` (utilities.c)."
function slice_from_s(z::SN_env, s_size::Int, s::Vector{UInt8})::Int
    slice_check(z) != 0 && return -1
    return replace_s(z, z.bra, z.ket, s_size, s)[1]
end

# PORT: utilities.c slice_from_v
"Replace the slice by a whole buffer (utilities.c)."
slice_from_v(z::SN_env, p::Vector{UInt8}) = slice_from_s(z, length(p), p)

# PORT: utilities.c slice_del
"Delete the slice (utilities.c)."
slice_del(z::SN_env) = slice_from_s(z, 0, SN_NULL)

# PORT: utilities.c insert_s
"Replace `bra` to `ket` by `s` and move `z.bra`, `z.ket` accordingly (utilities.c)."
function insert_s(z::SN_env, bra::Int, ket::Int, s_size::Int, s::Vector{UInt8})::Int
    err, adjustment = replace_s(z, bra, ket, s_size, s)
    err != 0 && return -1
    bra <= z.bra && (z.bra += adjustment)
    bra <= z.ket && (z.ket += adjustment)
    return 0
end

# PORT: utilities.c insert_v
"`insert_s` of a whole buffer (utilities.c)."
insert_v(z::SN_env, bra::Int, ket::Int, p::Vector{UInt8}) =
    insert_s(z, bra, ket, length(p), p)

# PORT: utilities.c slice_to
"Copy the slice into `p`; the buffer, or `SN_NULL` (utilities.c)."
function slice_to(z::SN_env, p::Vector{UInt8})::Vector{UInt8}
    slice_check(z) != 0 && return SN_NULL
    len = z.ket - z.bra
    p === SN_NULL && (p = UInt8[])   # the shared NULL buffer is never written
    resize!(p, len)
    copyto!(p, 1, z.p, z.bra + 1, len)
    return p
end

# PORT: utilities.c assign_to
"Copy the whole text into `p` (utilities.c)."
function assign_to(z::SN_env, p::Vector{UInt8})::Vector{UInt8}
    len = z.l
    p === SN_NULL && (p = UInt8[])   # the shared NULL buffer is never written
    resize!(p, len)
    copyto!(p, 1, z.p, 1, len)
    return p
end
