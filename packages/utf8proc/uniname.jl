# UPSTREAM: swipl-devel packages/utf8proc/uniname.c @ 670634305216
# UPSTREAM: swipl-devel packages/utf8proc/uniname_data.h @ 670634305216
# CLASS: code
# UPSTREAM NOTICE: none in packages/utf8proc/uniname.c (licence: the package's)
# UPSTREAM NOTICE: none in packages/utf8proc/uniname_data.h (licence: the package's)
# The package is part of SWI-Prolog; an earlier header of this file named 2009-2026, University of Amsterdam; SWI-Prolog Solutions b.v. (no upstream file
# carries that line in this form).
#
# S13UNI: the decoder of uniname.c, in its order (`uniname_iter`: uniname_types.jl). The tables of uniname_data.c are
# read from `uniname_data.bin`, written by tools/gen_uniname_data.py. The test harness under `UNINAME_TEST` is not ported.
# DIVERGES (named once here): (1) a C string is a byte vector; (2) `str_at` and `build_word_index` count from the start of
# the loaded table, and the word index is built at load, not on first use (no lazy global state shared by threads).

# Hangul algorithmic names (Unicode 3.12)
const HANGUL_SBASE = UInt32(0xAC00)
const HANGUL_LCOUNT = 19
const HANGUL_VCOUNT = 21
const HANGUL_TCOUNT = 28
const HANGUL_NCOUNT = HANGUL_VCOUNT * HANGUL_TCOUNT
const HANGUL_SCOUNT = HANGUL_LCOUNT * HANGUL_NCOUNT

# PORT: uniname.c hangul_l
const hangul_l = (
    "G", "GG", "N", "D", "DD", "R", "M", "B", "BB", "S", "SS", "", "J", "JJ",
    "C", "K", "T", "P", "H")
# PORT: uniname.c hangul_v
const hangul_v = (
    "A", "AE", "YA", "YAE", "EO", "E", "YEO", "YE", "O", "WA", "WAE", "OE", "YO",
    "U", "WEO", "WE", "WI", "YU", "EU", "YI", "I")
# PORT: uniname.c hangul_t
const hangul_t = (
    "", "G", "GG", "GS", "N", "NJ", "NH", "D", "L", "LG", "LM", "LB", "LS", "LT",
    "LP", "LH", "M", "B", "BS", "S", "SS", "NG", "J", "C", "K", "T", "P", "H")

# uniname_data.h
const UNINAME_K_HEX = 0x00          # PREFIX + '-' + upperhex(cp)
const UNINAME_K_HANGUL = 0x01       # HANGUL SYLLABLE <jamo>

# PORT: uniname_data.h uniname_range_t
# DIVERGES: the C's field `end` is `end_` (`end` is a word of Julia).
"One algorithmic range of names."
struct uniname_range_t
    start::UInt32
    end_::UInt32
    prefix::UInt16          # index into uniname_prefixes
    kind::UInt8
end

# ORIGINAL: the loader of the file that stands for uniname_data.c.
"The tables `(words, prefixes, ranges, names)` of the bytes of `uniname_data.bin`."
function _read_uniname_data(blob::Vector{UInt8})
    u32(at::Int) = ltoh(only(reinterpret(UInt32, blob[at:(at + 3)])))
    u16(at::Int) = ltoh(only(reinterpret(UInt16, blob[at:(at + 1)])))
    words_len, prefixes_len = Int(u32(1)), Int(u32(5))
    range_count, names_len = Int(u32(9)), Int(u32(13))
    at = 17
    words = blob[at:(at + words_len - 1)]
    at += words_len
    prefixes = blob[at:(at + prefixes_len - 1)]
    at += prefixes_len
    ranges = [
        uniname_range_t(u32(r), u32(r + 4), u16(r + 8), blob[r + 10]) for
        r in at:12:(at + 12 * range_count - 1)
    ]
    at += 12 * range_count
    names = blob[at:(at + names_len - 1)]
    length(names) == names_len || error("uniname_data.bin: truncated")
    return (words, prefixes, ranges, names)
end

const _uniname_data_file = joinpath(@__DIR__, "uniname_data.bin")
include_dependency(_uniname_data_file)
const uniname_words, uniname_prefixes, uniname_ranges, uniname_names = _read_uniname_data(
    read(_uniname_data_file)
)

# PORT: uniname.c str_at
# DIVERGES: (1); the string is returned as a copy, without its NUL.
"The string number `idx` (from 0) of the NUL-separated `blob`."
function str_at(blob::Vector{UInt8}, idx::Integer)::Vector{UInt8}
    p = 1
    for _ in 1:idx
        p = findnext(==(0x00), blob, p)::Int + 1
    end
    return blob[p:(findnext(==(0x00), blob, p)::Int - 1)]
end

# PORT: uniname.c build_word_index
# DIVERGES: (2); returns the index: per word id (from 0, at id + 1) the range of its bytes in `uniname_words`.
"The id -> word index over `uniname_words`."
function build_word_index(words::Vector{UInt8})::Vector{UnitRange{Int}}
    word_ptr = UnitRange{Int}[]
    p = 1
    while p <= length(words)
        z = findnext(==(0x00), words, p)::Int
        push!(word_ptr, p:(z - 1))
        p = z + 1
    end
    return word_ptr
end

const uniname_word_ptr = build_word_index(uniname_words)

# PORT: uniname.c leb_get
# DIVERGES: takes the index into `uniname_names` and returns `(value, next index)`.
"The unsigned LEB128 number at `p` of `uniname_names`."
function leb_get(p::Int)::Tuple{UInt32, Int}
    v = UInt32(0)
    shift = 0
    while true
        b = uniname_names[p]
        p += 1
        v |= UInt32(b & 0x7f) << shift
        (b & 0x80) == 0 && break
        shift += 7
    end
    return (v, p)
end

# PORT: uniname.c range_lookup
# DIVERGES: returns the range, or `nothing`.
"The algorithmic range that holds `cp`."
function range_lookup(cp::UInt32)::Union{Nothing, uniname_range_t}
    lo, hi = 0, length(uniname_ranges) - 1
    while lo <= hi
        mid = div(lo + hi, 2)
        r = uniname_ranges[mid + 1]
        if cp < r.start
            hi = mid - 1
        elseif cp > r.end_
            lo = mid + 1
        else
            return r
        end
    end
    return nothing
end

# ORIGINAL: the loop over the tokens of one name that uniname.c has in `uniname_get` and in `uniname_iter_next`.
"Write the words of the name whose tokens start at `p` into `buf`: `(length, index of the 0 terminator, complete)`."
function _uniname_words_into!(
    buf::Vector{UInt8}, buflen::Int, p::Int, stop::Bool
)::Tuple{Int, Int, Bool}
    n = 0
    first = true
    while uniname_names[p] != 0x00
        id, p = leb_get(p)
        id -= UInt32(1)
        w = uniname_word_ptr[id + 1]
        wl = length(w)
        if !first && n + 1 < buflen
            buf[n += 1] = UInt8(' ')
        end
        first = false
        if n + wl < buflen
            copyto!(buf, n + 1, uniname_words, Base.first(w), wl)
            n += wl
        elseif stop
            return (n, p, false)
        end
    end
    return (n, p, true)
end

# PORT: uniname.c uniname_get
"Write the name of `cp` into `buf` (of `buflen` bytes) and return its length, or 0 if `cp` has no name."
function uniname_get(cp::UInt32, buf::Vector{UInt8}, buflen::Int)::Int
    buflen == 0 && return 0

    r = range_lookup(cp)
    if r !== nothing
        text = if r.kind == UNINAME_K_HEX
            string(
                String(str_at(uniname_prefixes, r.prefix)),
                '-',
                uppercase(string(cp; base=16, pad=4))
            )
        else            # UNINAME_K_HANGUL
            s = Int(cp - HANGUL_SBASE)
            l = div(s, HANGUL_NCOUNT)
            v = div(s % HANGUL_NCOUNT, HANGUL_TCOUNT)
            t = s % HANGUL_TCOUNT
            string("HANGUL SYLLABLE ", hangul_l[l + 1], hangul_v[v + 1], hangul_t[t + 1])
        end
        n = ncodeunits(text)
        n < buflen || return 0
        copyto!(buf, 1, codeunits(text), 1, n)
        return n
    end

    p = 1
    stop = length(uniname_names)
    cur = UInt32(0)
    while p <= stop
        d, p = leb_get(p)
        cur += d
        if cur == cp
            n, _, complete = _uniname_words_into!(buf, buflen, p, true)
            return complete ? n : 0
        end
        while uniname_names[p] != 0x00          # skip this name's tokens
            _, p = leb_get(p)
        end
        p += 1                                  # skip 0 terminator
    end
    return 0
end

# PORT: uniname.c uniname_lookup
# DIVERGES: returns the code point, or `nothing`; `name` ends at its first NUL, as the C string does. The C's `strtoul`
# also takes blanks, a sign or `0x`, which its `strcmp` of the formatted number then refuses; here `tryparse` and the
# same comparison.
"The code point of the name `name`."
function uniname_lookup(name::AbstractVector{UInt8})::Union{Nothing, UInt32}
    buf = Vector{UInt8}(undef, 256)
    nul = findfirst(==(0x00), name)
    nul === nothing || (name = name[1:(nul - 1)])
    len = length(name)

    # Algorithmic ranges.
    for r in uniname_ranges
        if r.kind == UNINAME_K_HEX
            pfx = str_at(uniname_prefixes, r.prefix)
            pl = length(pfx)
            if len > pl && view(name, 1:pl) == pfx && name[pl + 1] == UInt8('-')
                v = tryparse(UInt64, String(name[(pl + 2):len]); base=16)
                if v !== nothing && r.start <= v <= r.end_
                    text = string(String(pfx), '-', uppercase(string(v; base=16, pad=4)))
                    codeunits(text) == name && return UInt32(v)
                end
            end
        else            # UNINAME_K_HANGUL: brute the 11k block (reverse is rare)
            if len >= 16 && view(name, 1:16) == codeunits("HANGUL SYLLABLE ")
                for c in (r.start):(r.end_)
                    n = uniname_get(c, buf, length(buf))
                    view(buf, 1:n) == name && return c
                end
            end
        end
    end

    # Explicit, tokenised names.
    p = 1
    stop = length(uniname_names)
    cur = UInt32(0)
    while p <= stop
        d, p = leb_get(p)
        cur += d
        n, p, _ = _uniname_words_into!(buf, length(buf), p, false)
        p += 1
        view(buf, 1:n) == name && return cur
    end
    return nothing
end

# PORT: uniname.c uniname_iter_init
"Start the enumeration of `it`."
function uniname_iter_init(it::uniname_iter)::Nothing
    it.p = 1
    it.cur = UInt32(0)
    it.ri = 0
    it.rc = isempty(uniname_ranges) ? UInt32(0) : uniname_ranges[1].start
    it.phase = 0
    return nothing
end

# PORT: uniname.c uniname_iter_next
# DIVERGES: returns `(cp, length of the name in buf)`, or `nothing` when exhausted.
"The next named code point of `it`, its name written into `buf`."
function uniname_iter_next(
    it::uniname_iter, buf::Vector{UInt8}, buflen::Int
)::Union{Nothing, Tuple{UInt32, Int}}
    if it.phase == 0
        if it.p <= length(uniname_names)
            d, p = leb_get(it.p)
            it.cur += d
            n, p, _ = _uniname_words_into!(buf, buflen, p, false)
            it.p = p + 1
            return (it.cur, n)
        end
        it.phase = 1
    end
    while it.ri < length(uniname_ranges)
        r = uniname_ranges[it.ri + 1]
        if it.rc <= r.end_
            c = it.rc
            it.rc += UInt32(1)
            return (c, uniname_get(c, buf, buflen))
        end
        it.ri += 1
        if it.ri < length(uniname_ranges)
            it.rc = uniname_ranges[it.ri + 1].start
        end
    end
    return nothing
end
