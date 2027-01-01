# UPSTREAM: swipl-devel packages/clib/uri.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2025, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CURI (packages/clib/uri.c): the foreign half of library(uri): uri_components/2, uri_is_global/1,
# uri_normalized/2,3, iri_normalized/2,3, uri_normalized_iri/2,3, uri_resolve/3, uri_query_components/2,
# uri_authority_components/2, uri_encoded/3 and uri_iri/2, registered by `install_uri` when
# `use_foreign_library(foreign(uri))` runs through `call_shared_object_function/2` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) a `pl_wchar_t *` is a position (0-based) in a `Vector{UInt32}`; a NULL pointer is -1; a read at the end of
#       the text is its terminating NUL;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) no `free_charbuf`, `PL_STRINGS_MARK` or `PL_free`: Julia's GC owns the buffers;
#   (5) the flag table is a constant built once, where upstream fills it on first use (`flags_done`);
#   (6) `myBase`'s thread-specific value is an entry of the task's local storage; `free_base_cache` and the
#       `pthread_key_delete` of `uninstall_uri` have nothing to do: the collector takes the cache with its task.

# ── escaping ─────────────────────────────────────────────────────────────────────────────────────

# PORT: uri.c CH_ALPHA
const CH_ALPHA = 0x0001
# PORT: uri.c CH_DIGIT
const CH_DIGIT = 0x0002
# PORT: uri.c CH_EX_UNRES
const CH_EX_UNRES = 0x0004
# PORT: uri.c CH_GENDELIM
const CH_GENDELIM = 0x0008
# PORT: uri.c CH_SUBDELIM
const CH_SUBDELIM = 0x0010
# PORT: uri.c CH_URL
const CH_URL = 0x0020
# PORT: uri.c CH_EX_PCHAR
const CH_EX_PCHAR = 0x0040
# PORT: uri.c CH_EX_QF
const CH_EX_QF = 0x0080                 # Extra query and fragment chars
# PORT: uri.c CH_EX_SCHEME
const CH_EX_SCHEME = 0x0100
# PORT: uri.c CH_QSUBDELIM
const CH_QSUBDELIM = 0x0200
# PORT: uri.c CH_PSUBDELIM
const CH_PSUBDELIM = 0x0400
# PORT: uri.c CH_EX_PATH
const CH_EX_PATH = 0x0800
# PORT: uri.c CH_EX_SEGMENT
const CH_EX_SEGMENT = 0x1000

# PORT: uri.c CH_SCHEME
const CH_SCHEME = CH_ALPHA | CH_DIGIT | CH_EX_SCHEME
# PORT: uri.c CH_UNRESERVED
const CH_UNRESERVED = CH_ALPHA | CH_DIGIT | CH_EX_UNRES
# PORT: uri.c CH_PCHAR
const CH_PCHAR = CH_UNRESERVED | CH_SUBDELIM | CH_EX_PCHAR

# PORT: uri.c ESC_PATH
const ESC_PATH = CH_UNRESERVED | CH_SUBDELIM | CH_EX_PATH
# PORT: uri.c ESC_SEGMENT
const ESC_SEGMENT = CH_UNRESERVED | CH_SUBDELIM | CH_EX_SEGMENT
# PORT: uri.c ESC_QUERY
const ESC_QUERY = CH_UNRESERVED | CH_PSUBDELIM | CH_EX_QF
# PORT: uri.c ESC_QVALUE
const ESC_QVALUE = CH_UNRESERVED | CH_QSUBDELIM | CH_EX_QF
# PORT: uri.c ESC_QNAME
const ESC_QNAME = CH_PCHAR
# PORT: uri.c ESC_FRAGMENT
const ESC_FRAGMENT = CH_PCHAR | CH_EX_QF
# PORT: uri.c ESC_AUTH
const ESC_AUTH = CH_PCHAR
# PORT: uri.c ESC_PASSWD
const ESC_PASSWD = CH_PCHAR
# PORT: uri.c ESC_USER
const ESC_USER = CH_PCHAR
# PORT: uri.c ESC_SCHEME
const ESC_SCHEME = CH_SCHEME
# PORT: uri.c ESC_PORT
const ESC_PORT = CH_DIGIT
# PORT: uri.c ESC_HOST
const ESC_HOST = CH_UNRESERVED | CH_SUBDELIM

# PORT: uri.c set_flags
"Add `flag` to the entry of each character of `from` (uri.c)."
function set_flags(flags::Vector{UInt16}, from::String, flag::UInt16)::Nothing
    for c in codeunits(from)
        flags[c + 1] |= flag
    end
    return nothing
end

# PORT: uri.c fill_flags
# DIVERGES: (5) returns the table.
"The character class flags of the 128 ASCII characters (uri.c)."
function fill_flags()::NTuple{128, UInt16}
    flags = zeros(UInt16, 128)
    for c in UInt8('a'):UInt8('z')
        flags[c + 1] |= CH_ALPHA
    end
    for c in UInt8('A'):UInt8('Z')
        flags[c + 1] |= CH_ALPHA
    end
    for c in UInt8('0'):UInt8('9')
        flags[c + 1] |= CH_DIGIT
    end
    set_flags(flags, "-._~", CH_EX_UNRES)
    set_flags(flags, ":/?#[]@", CH_GENDELIM)
    set_flags(flags, "!\$&'()+*,;=", CH_SUBDELIM)
    set_flags(flags, "!\$&'()*,;=", CH_PSUBDELIM)       # = CH_SUBDELIM - "+"
    set_flags(flags, "!\$'()*,", CH_QSUBDELIM)          # = CH_SUBDELIM - "&=+"
    set_flags(flags, ":@", CH_EX_PCHAR)
    set_flags(flags, "/@", CH_EX_PATH)
    set_flags(flags, "@", CH_EX_SEGMENT)
    set_flags(flags, "/?@", CH_EX_QF)
    set_flags(flags, "+-.", CH_EX_SCHEME)
    set_flags(flags, "/:?#&=", CH_URL)
    return ntuple(i -> flags[i], Val(128))
end

# PORT: uri.c charflags
const charflags = fill_flags()

# PORT: uri.c no_escape
"Does the character `c` stand for itself under the flags `f` (uri.c)."
no_escape(c::Int, f::UInt16)::Bool = c < 128 && (charflags[c + 1] & f) != 0

# PORT: uri.c iri_no_escape
"As `no_escape` for an IRI: non-ASCII characters and `%` stand for themselves (uri.c)."
iri_no_escape(c::Int, f::UInt16)::Bool =
    c >= 128 || c == Int('%') || (charflags[c + 1] & f) != 0

# ORIGINAL (S13CURI): `in[i]` of a NUL-terminated wide text, (1).
"The character at position `i` of `s`, 0 at its end."
_uri_at(s::Vector{UInt32}, i::Int)::Int = i < length(s) ? Int(s[i + 1]) : 0

# PORT: uri.c hex
# DIVERGES: returns `(end, value)`; NULL is `(-1, 0)`.
"The integer of the `digits` hexadecimal digits at `in` (uri.c)."
function hex(s::Vector{UInt32}, in::Int, digits::Int)::Tuple{Int, Int}
    v = 0
    while digits > 0
        digits -= 1
        c = _uri_at(s, in)
        in += 1
        if c >= Int('0') && c <= Int('9')
            v = (v << 4) + c - Int('0')
        elseif c >= Int('A') && c <= Int('F')
            v = (v << 4) + c + 10 - Int('A')
        elseif c >= Int('a') && c <= Int('f')
            v = (v << 4) + c + 10 - Int('a')
        else
            return (-1, 0)
        end
    end
    return (in, v)
end

# PORT: uri.c get_encoded_utf8_cont_1
# DIVERGES: returns `(end, value)`; NULL is `(-1, 0)`.
"The six bits of the `%XX` continuation byte at `in` (uri.c)."
function get_encoded_utf8_cont_1(s::Vector{UInt32}, in::Int)::Tuple{Int, Int}
    if _uri_at(s, in) == Int('%')
        e, c = hex(s, in + 1, 2)
        if e >= 0 && (c & 0xc0) == 0x80
            return (in + 3, c & 0x3f)
        end
    end
    return (-1, 0)
end

# PORT: uri.c get_encoded_utf8_cont
# DIVERGES: returns `(end, value)`; NULL is `(-1, 0)`.
"The character of the lead bits `val` followed by `cnt` encoded continuation bytes (uri.c)."
function get_encoded_utf8_cont(
    s::Vector{UInt32}, in::Int, cnt::Int, val::Int
)::Tuple{Int, Int}
    shift = cnt * 6
    val <<= shift
    shift -= 6
    while cnt > 0
        cnt -= 1
        in, v0 = get_encoded_utf8_cont_1(s, in)
        in >= 0 || return (-1, 0)
        val |= v0 << shift
        shift -= 6
    end
    return (in, val)
end

# PORT: uri.c get_encoded_utf8_min
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: takes and returns `(end, chr)`; NULL is `(-1, 0)`.
"The character `dec` where it is the shortest encoding of a Unicode code point; a sequence that is not decodes as its bytes (uri.c)."
function get_encoded_utf8_min(dec::Tuple{Int, Int}, min::Int)::Tuple{Int, Int}
    in, chr = dec
    if in >= 0 && (
        chr < min ||                                        # overlong encoding
        chr > 0x10ffff ||                                   # not Unicode
        (chr >= 0xd800 && chr <= 0xdfff)                    # surrogate
    )
        return (-1, 0)
    end
    return dec
end

# PORT: uri.c get_encoded_utf8
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: returns `(end, chr)`; NULL is `(-1, 0)`.
"The `%`-encoded UTF-8 character at `in` (uri.c)."
function get_encoded_utf8(s::Vector{UInt32}, in::Int)::Tuple{Int, Int}
    if _uri_at(s, in) == Int('%')
        e, c1 = hex(s, in + 1, 2)
        if e >= 0
            in += 3
            (c1 & 0xc0) == 0xc0 || return (in, c1)          # ISUTF8_MB(c1); encoded ASCII
            if (c1 & 0xe0) == 0xc0                          # 2-byte
                return get_encoded_utf8_min(
                    get_encoded_utf8_cont(s, in, 1, c1 & 0x1f), Int(0x80)
                )
            elseif (c1 & 0xf0) == 0xe0                      # 3-byte
                return get_encoded_utf8_min(
                    get_encoded_utf8_cont(s, in, 2, c1 & 0xf), Int(0x800)
                )
            elseif (c1 & 0xf8) == 0xf0                      # 4-byte
                return get_encoded_utf8_min(
                    get_encoded_utf8_cont(s, in, 3, c1 & 0x7), Int(0x10000)
                )
            elseif (c1 & 0xfc) == 0xf8                      # 5-byte
                return get_encoded_utf8_min(
                    get_encoded_utf8_cont(s, in, 4, c1 & 0x3), Int(0x200000)
                )
            elseif (c1 & 0xfe) == 0xfc                      # 6-byte
                return get_encoded_utf8_min(
                    get_encoded_utf8_cont(s, in, 5, c1 & 0x1), Int(0x4000000)
                )
            end
            return (-1, 0)
        end
    end
    return (-1, 0)
end

# ── ranges and the character buffer ──────────────────────────────────────────────────────────────

# PORT: uri.c range as uri_range
# DIVERGES: (1).
"A part of a wide text: from position `start` to before `stop`; `start == -1` is absent."
struct uri_range
    text::Vector{UInt32}
    start::Int
    stop::Int
end

# ORIGINAL (S13CURI): upstream's zeroed `range`.
"The absent range."
_uri_norange()::uri_range = uri_range(UInt32[], -1, -1)

# PORT: uri.c charbuf
# DIVERGES: `base`/`here` are a vector and its length; `cap` is upstream's `end - base` (`add_nchars_charbuf`
# depends on it).
"A growing wide text."
mutable struct charbuf
    data::Vector{UInt32}
    cap::Int
end

# PORT: uri.c init_charbuf
"An empty buffer of 256 characters (uri.c)."
init_charbuf()::charbuf = charbuf(UInt32[], 256)

# PORT: uri.c init_charbuf_at_size
"An empty buffer of at least `size + 1` characters (uri.c)."
function init_charbuf_at_size(size::Int)::charbuf
    size += 1
    return charbuf(UInt32[], size < 256 ? 256 : size)
end

# PORT: uri.c add_charbuf
"Append the character `c` (uri.c)."
function add_charbuf(cb::charbuf, c::Int)::Nothing
    length(cb.data) < cb.cap || (cb.cap *= 2)
    push!(cb.data, c % UInt32)
    return nothing
end

# PORT: uri.c hexdigit
"The upper case hexadecimal digit of `val` (uri.c)."
hexdigit(val::Int)::Int = val < 10 ? Int('0') + val : Int('A') - 10 + val

# PORT: uri.c add_encoded_charbuf
"Append `c`, as `%XX` UTF-8 bytes unless the flags allow it (uri.c)."
function add_encoded_charbuf(cb::charbuf, c::Int, flags::UInt16)::Nothing
    if no_escape(c, flags)
        add_charbuf(cb, c)
    else
        tmp = UInt8[]
        utf8_put_char(tmp, c)
        for byte in tmp
            b = Int(byte)
            add_charbuf(cb, Int('%'))
            add_charbuf(cb, hexdigit(b >> 4))
            add_charbuf(cb, hexdigit(b & 0xf))
        end
    end
    return nothing
end

# PORT: uri.c iri_add_encoded_charbuf
"As `add_encoded_charbuf` for an IRI (uri.c)."
function iri_add_encoded_charbuf(cb::charbuf, c::Int, flags::UInt16)::Nothing
    if iri_no_escape(c, flags)
        add_charbuf(cb, c)
    else
        add_charbuf(cb, Int('%'))                           # assert(c < 128)
        add_charbuf(cb, hexdigit(c >> 4))
        add_charbuf(cb, hexdigit(c & 0xf))
    end
    return nothing
end

# PORT: uri.c add_nchars_charbuf
"Append the `len` characters of `s` from position `start` (uri.c)."
function add_nchars_charbuf(cb::charbuf, len::Int, s::Vector{UInt32}, start::Int)::Nothing
    if length(cb.data) + len <= cb.cap
        nul = false                                         # wcsncpy(cb->here, s, len): zeros after a NUL
        for n in 0:(len - 1)
            c = nul ? 0 : _uri_at(s, start + n)
            nul = c == 0
            push!(cb.data, c % UInt32)
        end
    else
        for n in 0:(len - 1)
            add_charbuf(cb, _uri_at(s, start + n))
        end
    end
    return nothing
end

# PORT: uri.c range_has_escape
"Does the range hold a `%`, or a `+` in a query value (uri.c)."
function range_has_escape(r::uri_range, flags::UInt16)::Bool
    for s in r.start:(r.stop - 1)
        c = _uri_at(r.text, s)
        (c == Int('%') || (c == Int('+') && flags == ESC_QVALUE)) && return true
    end
    return false
end

# PORT: uri.c range_is_unreserved
"Do all characters of the range stand for themselves (uri.c)."
function range_is_unreserved(r::uri_range, iri::Bool, flags::UInt16)::Bool
    for s in r.start:(r.stop - 1)
        c = _uri_at(r.text, s)
        (iri ? iri_no_escape(c, flags) : no_escape(c, flags)) || return false
    end
    return true
end

# PORT: uri.c add_verb_range_charbuf
"Append the range as it is (uri.c)."
add_verb_range_charbuf(cb::charbuf, r::uri_range)::Nothing =
    add_nchars_charbuf(cb, r.stop - r.start, r.text, r.start)

# PORT: uri.c add_decoded_range_charbuf
"Append the range with its `%` encoding removed (uri.c)."
function add_decoded_range_charbuf(cb::charbuf, r::uri_range, flags::UInt16)::Nothing
    s = r.start
    while s < r.stop
        c = _uri_at(r.text, s)
        if c == Int('%')
            e, chr = get_encoded_utf8(r.text, s)
            if e >= 0
                s, c = e, chr
            else
                e, chr = hex(r.text, s + 1, 2)
                if e >= 0
                    s, c = s + 3, chr
                else
                    s += 1
                end
            end
        elseif c == Int('+') && flags == ESC_QVALUE
            s += 1
            c = Int(' ')
        else
            s += 1
        end
        add_charbuf(cb, c)
    end
    return nothing
end

# PORT: uri.c keep_encoded
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (decoding a %-encoded reserved (gen-delim) character or % changes the meaning of the URI: RFC 3986, 6.2.2.2)
"Must the encoded character `c` stay encoded (uri.c)?"
keep_encoded(c::Int)::Bool =
    0 <= c < 128 && ((charflags[c + 1] & CH_GENDELIM) != 0 || c == Int('%'))

# PORT: uri.c add_pct_charbuf
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Append `c` as `%XX` (uri.c)."
function add_pct_charbuf(cb::charbuf, c::Int)::Nothing
    add_charbuf(cb, Int('%'))
    add_charbuf(cb, hexdigit(c >> 4))
    add_charbuf(cb, hexdigit(c & 0xf))
    return nothing
end

# PORT: uri.c add_normalized_range_charbuf
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Append the range decoded and encoded again (uri.c)."
function add_normalized_range_charbuf(
    cb::charbuf, r::uri_range, iri::Bool, flags::UInt16
)::Nothing
    s = r.start
    while s < r.stop
        c = _uri_at(r.text, s)
        if c == Int('%')
            encoded = true
            e, chr = get_encoded_utf8(r.text, s)
            if e >= 0
                if flags == ESC_QUERY &&
                    (chr == Int('=') || chr == Int('&') || chr == Int(';'))
                    while s < e
                        add_charbuf(cb, _uri_at(r.text, s))
                        s += 1
                    end
                    continue
                end
                s, c = e, chr
            else
                e, chr = hex(r.text, s + 1, 2)
                if e >= 0
                    s, c = s + 3, chr
                else
                    s += 1
                    encoded = false
                end
            end
            if encoded && keep_encoded(c)
                add_pct_charbuf(cb, c)
                continue
            end
        elseif c == Int('+') && flags == ESC_QVALUE
            s += 1
            c = Int(' ')
        else
            s += 1
        end
        if iri
            iri_add_encoded_charbuf(cb, c, flags)
        else
            add_encoded_charbuf(cb, c, flags)
        end
    end
    return nothing
end

# PORT: uri.c add_range_charbuf
"Append the range with its `%` encoding normalised: none where not needed, `%XX` in upper case (uri.c)."
function add_range_charbuf(
    cb::charbuf, r::uri_range, unesc::Bool, iri::Bool, flags::UInt16
)::Nothing
    if unesc && range_has_escape(r, flags)
        add_normalized_range_charbuf(cb, r, iri, flags)
    elseif range_is_unreserved(r, iri, flags)
        add_nchars_charbuf(cb, r.stop - r.start, r.text, r.start)
    else
        for s in r.start:(r.stop - 1)
            if iri
                iri_add_encoded_charbuf(cb, _uri_at(r.text, s), flags)
            else
                add_encoded_charbuf(cb, _uri_at(r.text, s), flags)
            end
        end
    end
    return nothing
end

# PORT: uri.c add_lwr_range_charbuf
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"As `add_range_charbuf`, mapping the characters to lower case (uri.c)."
function add_lwr_range_charbuf(
    cb::charbuf, r::uri_range, unesc::Bool, iri::Bool, flags::UInt16
)::Nothing
    s = r.start
    while s < r.stop
        c = _uri_at(r.text, s)
        if unesc && c == Int('%')
            encoded = true
            e, chr = get_encoded_utf8(r.text, s)
            if e >= 0
                s, c = e, chr
            else
                e, chr = hex(r.text, s + 1, 2)
                if e >= 0
                    s, c = s + 3, chr
                else
                    s += 1
                    encoded = false
                end
            end
            if encoded && keep_encoded(c)
                add_pct_charbuf(cb, Int(ccall(:towlower, Cuint, (Cuint,), c % Cuint)))
                continue
            end
        else
            s += 1
        end
        l = Int(ccall(:towlower, Cuint, (Cuint,), c % Cuint))       # towlower((wint_t)c)
        if iri
            iri_add_encoded_charbuf(cb, l, flags)
        else
            add_encoded_charbuf(cb, l, flags)
        end
    end
    return nothing
end

# PORT: uri.c TXT_EX_TEXT
const TXT_EX_TEXT = CVT_ATOM | CVT_STRING | CVT_EXCEPTION

# PORT: uri.c get_text_arg
# DIVERGES: returns `(rc, text)`: rc 0 for an unbound argument, -1 after an error, 1 with its text.
"The text of argument `pos` of `term` (uri.c)."
function get_text_arg(
    ld::PL_local_data{T}, term::term_t, pos::Int, flags::UInt32
)::Tuple{Int, Vector{UInt32}} where {T}
    tmp = PL_new_term_ref(ld)
    PL_get_arg(ld, pos, term, tmp)                          # _PL_get_arg(pos, term, tmp)
    PL_is_variable(ld, tmp) && return (0, UInt32[])
    s = PL_get_wchars(ld, tmp, flags)
    s === nothing && return (-1, UInt32[])
    return (1, s)
end

# ── uri_components/2 ─────────────────────────────────────────────────────────────────────────────

# PORT: uri.c uri_component_ranges
"The parts of a URI."
mutable struct uri_component_ranges
    is_urn::Bool
    scheme::uri_range
    authority::uri_range
    path::uri_range
    query::uri_range
    fragment::uri_range
    nid::uri_range                  # URN Namespace Identifier
    nss::uri_range                  # URN Namespace Specific String
end

# ORIGINAL (S13CURI): upstream's `memset(&ranges, 0, sizeof(ranges))`.
"Parts that are all absent."
function _uri_noranges()::uri_component_ranges
    n = _uri_norange()
    return uri_component_ranges(false, n, n, n, n, n, n, n)
end

# PORT: uri.c skip_not
# DIVERGES: (1); `wcschr` finds the terminating NUL of its set too, so a NUL stops a search for more than one.
"The first position from `in` before `stop` holding one of `chars`, else `stop` (uri.c)."
function skip_not(s::Vector{UInt32}, in::Int, stop::Int, chars::String)::Int
    single = length(chars) == 1
    while in < stop
        c = _uri_at(s, in)
        ((!single && c == 0) || any(==(c), Iterators.map(Int, codeunits(chars)))) &&
            return in
        in += 1
    end
    return in
end

# PORT: uri.c unify_range
"Unify `t` with the atom of the range; an absent range leaves `t` as it is (uri.c)."
function unify_range(ld::PL_local_data{T}, t::term_t, r::uri_range)::Bool where {T}
    r.start >= 0 || return true
    return PL_unify_wchars(ld, t, PL_ATOM, r.stop - r.start, r.text[(r.start + 1):r.stop])
end

# PORT: uri.c parse_uri
"Split the URI text `s` (RFC-3986) into its parts (uri.c)."
function parse_uri(s::Vector{UInt32})::uri_component_ranges
    stop = length(s)
    here = 0
    ranges = _uri_noranges()

    e = skip_not(s, here, stop, ":/?#")
    if e > 0 && _uri_at(s, e) == Int(':')                   # 1&2
        ranges.scheme = uri_range(s, 0, e)
        here = e + 1
        if e == 3 && s[1] == 'u' % UInt32 && s[2] == 'r' % UInt32 && s[3] == 'n' % UInt32
            ranges.is_urn = true
        end
    end

    if ranges.is_urn
        e = skip_not(s, here, stop, ":/?#")
        if e > here && _uri_at(s, e) == Int(':')            # NID
            ranges.nid = uri_range(s, here, e)
            here = e + 1
        end
        e = skip_not(s, here, stop, "?#")
        ranges.nss = uri_range(s, here, e)
        here = e                                            # 6
    else
        if _uri_at(s, here) == Int('/') && _uri_at(s, here + 1) == Int('/')    # 3
            here += 2                                       # 4
            e = skip_not(s, here, stop, "/?#")
            ranges.authority = uri_range(s, here, e)
            here = e                                        # 5
        end
        e = skip_not(s, here, stop, "?#")
        ranges.path = uri_range(s, here, e)
        here = e                                            # 6
    end

    if _uri_at(s, here) == Int('?')
        here += 1                                           # 7
        e = skip_not(s, here, stop, "#")
        ranges.query = uri_range(s, here, e)
        here = e                                            # 8
    end

    if _uri_at(s, here) == Int('#')
        here += 1                                           # 9
        ranges.fragment = uri_range(s, here, stop)
    end

    return ranges
end

# PORT: uri.c add_query_and_fragment
"Append `?query` and `#fragment` of the components term (uri.c)."
function add_query_and_fragment(
    ld::PL_local_data{T}, components::term_t, b::charbuf
)::Bool where {T}
    rc, s = get_text_arg(ld, components, 4, TXT_EX_TEXT)
    if rc == 1
        if length(s) > 0
            add_charbuf(b, Int('?'))
            add_nchars_charbuf(b, length(s), s, 0)
        end
    elseif rc == -1
        return false
    end
    rc, s = get_text_arg(ld, components, 5, TXT_EX_TEXT)    # fragment
    if rc == 1
        add_charbuf(b, Int('#'))
        add_nchars_charbuf(b, length(s), s, 0)
    elseif rc == -1
        return false
    end
    return true
end

# ORIGINAL (S13CURI): upstream's `PL_unify_wchars(t, PL_ATOM, b.here-b.base, b.base)`.
"Unify `t` with the atom of the buffer's text."
_uri_unify_buf(ld::PL_local_data{T}, t::term_t, b::charbuf) where {T} =
    PL_unify_wchars(ld, t, PL_ATOM, length(b.data), b.data)

# ORIGINAL (S13CURI): upstream's `init_install` functor handles, looked up at each use.
"The functor word of `name/arity`."
_uri_functor(ld::PL_local_data{T}, name::Symbol, arity::Int) where {T} =
    PL_new_functor(ld, mk_sym(T, name), arity)

# PORT: uri.c uri_components as uri_components2_va
# (PL_register_foreign("uri_components", 2, uri_components, 0))
# DIVERGES: (2).
"`uri_components(?URI, ?Components)` (uri.c)."
function uri_components2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    URI = PL__t0
    components = PL__t0 + 1
    text = PL_get_wchars(ld, URI, CVT_ATOM | CVT_STRING | CVT_LIST)

    if text !== nothing
        rt = PL_new_term_refs(ld, 6)
        av = rt + 1
        ranges = parse_uri(text)

        if ranges.is_urn
            unify_range(ld, av + 0, ranges.scheme)
            unify_range(ld, av + 1, ranges.nid)
            unify_range(ld, av + 2, ranges.nss)
            unify_range(ld, av + 3, ranges.query)
            unify_range(ld, av + 4, ranges.fragment)
            fd = _uri_functor(ld, :urn_components, 5)
        else
            unify_range(ld, av + 0, ranges.scheme)
            unify_range(ld, av + 1, ranges.authority)
            unify_range(ld, av + 2, ranges.path)
            unify_range(ld, av + 3, ranges.query)
            unify_range(ld, av + 4, ranges.fragment)
            fd = _uri_functor(ld, :uri_components, 5)
        end
        return foreign_t(PL_cons_functor_v(ld, rt, fd, av) && PL_unify(ld, components, rt))
    elseif PL_is_functor(ld, components, mk_sym(T, :uri_components), 5)
        b = init_charbuf()
        rc, s = get_text_arg(ld, components, 1, TXT_EX_TEXT)    # schema
        if rc == 1
            add_nchars_charbuf(b, length(s), s, 0)
            add_charbuf(b, Int(':'))
        elseif rc == -1
            return FFALSE
        end
        rc, s = get_text_arg(ld, components, 2, TXT_EX_TEXT)    # authority
        if rc == 1
            add_charbuf(b, Int('/'))
            add_charbuf(b, Int('/'))
            add_nchars_charbuf(b, length(s), s, 0)
        elseif rc == -1
            return FFALSE
        end
        rc, s = get_text_arg(ld, components, 3, TXT_EX_TEXT)    # path
        if rc == 1
            add_nchars_charbuf(b, length(s), s, 0)
        elseif rc == -1
            return FFALSE
        end
        add_query_and_fragment(ld, components, b) || return FFALSE
        return foreign_t(_uri_unify_buf(ld, URI, b))
    elseif PL_is_functor(ld, components, mk_sym(T, :urn_components), 5)
        b = init_charbuf()
        rc, s = get_text_arg(ld, components, 1, TXT_EX_TEXT)
        if rc == 1
            add_nchars_charbuf(b, length(s), s, 0)
            add_charbuf(b, Int(':'))
        elseif rc == -1
            return FFALSE
        end
        rc, s = get_text_arg(ld, components, 2, TXT_EX_TEXT)    # NID
        if rc == 1
            add_nchars_charbuf(b, length(s), s, 0)
            add_charbuf(b, Int(':'))
        elseif rc == -1
            return FFALSE
        end
        rc, s = get_text_arg(ld, components, 3, TXT_EX_TEXT)    # NSS
        if rc == 1
            add_nchars_charbuf(b, length(s), s, 0)
        elseif rc == -1
            return FFALSE
        end
        add_query_and_fragment(ld, components, b) || return FFALSE
        return foreign_t(_uri_unify_buf(ld, URI, b))
    end
    # generate an error
    return foreign_t(
        PL_get_wchars(ld, URI, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION) !== nothing
    )
end

# PORT: uri.c uri_is_global as uri_is_global1_va
# (PL_register_foreign("uri_is_global", 1, uri_is_global, 0))
# DIVERGES: (2).
"`uri_is_global(+URI)`: the text starts with a scheme of two characters or more (uri.c)."
function uri_is_global1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_wchars(ld, PL__t0, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    if s !== nothing
        e = skip_not(s, 0, length(s), ":/?#")
        if e > 1 && _uri_at(s, e) == Int(':')
            range_is_unreserved(uri_range(s, 0, e), false, CH_SCHEME) && return FTRUE
        end
    end
    return FFALSE
end

# ── query string ─────────────────────────────────────────────────────────────────────────────────

# PORT: uri.c unify_decoded_atom
"Unify `t` with the atom of the range, decoded (uri.c)."
function unify_decoded_atom(
    ld::PL_local_data{T}, t::term_t, r::uri_range, flags::UInt16
)::Bool where {T}
    if range_has_escape(r, flags)
        b = init_charbuf()
        add_decoded_range_charbuf(b, r, flags)
        return _uri_unify_buf(ld, t, b)
    end
    return unify_range(ld, t, r)
end

# PORT: uri.c unify_query_string_components
"Unify `list` with the `Name=Value` pairs of the query string `qs` (uri.c)."
function unify_query_string_components(
    ld::PL_local_data{T}, list::term_t, qs::Vector{UInt32}
)::Bool where {T}
    stop = length(qs)
    stop == 0 && return PL_unify_nil(ld, list)
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)
    eq = PL_new_term_refs(ld, 3)
    nv = eq + 1
    at = 0
    while at < stop
        # SYNC: packages-clib 158284f (after 11.1.3): a name ends at `=`, `&` or `;`
        name_end = skip_not(qs, at, stop, "=&;")
        name = uri_range(qs, at, name_end)
        value = if name_end < stop && _uri_at(qs, name_end) == Int('=')
            uri_range(qs, name_end + 1, skip_not(qs, name_end + 1, stop, "&;"))
        else                                                    # no =: name with empty value
            uri_range(qs, name_end, name_end)
        end
        at = value.stop + 1
        value.stop == name.start && continue                    # empty segment

        PL_put_variable(ld, nv + 0)
        PL_put_variable(ld, nv + 1)
        unify_decoded_atom(ld, nv + 0, name, ESC_QNAME)
        unify_decoded_atom(ld, nv + 1, value, ESC_QVALUE)

        (
            PL_cons_functor_v(ld, eq, _uri_functor(ld, Symbol("="), 2), nv) &&
            PL_unify_list(ld, tail, head, tail) &&
            PL_unify(ld, head, eq)
        ) || return false
    end
    return PL_unify_nil(ld, tail)
end

# PORT: uri.c add_encoded_term_charbuf
"Append the text of the atomic term `value`, encoded (uri.c)."
function add_encoded_term_charbuf(
    ld::PL_local_data{T}, cb::charbuf, value::term_t, iri::Bool, flags::UInt16
)::Bool where {T}
    s = PL_get_wchars(ld, value, CVT_ATOMIC | CVT_EXCEPTION)
    s === nothing && return false
    r = uri_range(s, 0, length(s))
    if range_is_unreserved(r, iri, flags)
        add_nchars_charbuf(cb, length(s), s, 0)
    else
        for c in s
            add_encoded_charbuf(cb, Int(c), flags)
        end
    end
    return true
end

# PORT: uri.c uri_query_components as uri_query_components2_va
# (PL_register_foreign("uri_query_components", 2, uri_query_components, 0))
# DIVERGES: (2).
"`uri_query_components(?QueryString, ?NameValueList)` (uri.c)."
function uri_query_components2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    string = PL__t0
    list = PL__t0 + 1
    text = PL_get_wchars(ld, string, CVT_ATOM | CVT_STRING | CVT_LIST)

    if text !== nothing
        return foreign_t(unify_query_string_components(ld, list, text))
    elseif PL_is_list(ld, list)
        tail = PL_copy_term_ref(ld, list)
        head = PL_new_term_ref(ld)
        nv = PL_new_term_refs(ld, 2)
        out = init_charbuf()

        while PL_get_list(ld, tail, head, tail)
            if PL_is_functor(ld, head, mk_sym(T, Symbol("=")), 2) ||
                PL_is_functor(ld, head, mk_sym(T, Symbol("-")), 2)
                PL_get_arg(ld, 1, head, nv + 0)
                PL_get_arg(ld, 2, head, nv + 1)
            else
                na = PL_get_name_arity(ld, head)
                if na !== nothing && na[2] == 1
                    PL_put_atom(ld, nv + 0, na[1])
                    PL_get_arg(ld, 1, head, nv + 1)
                else
                    return foreign_t(PL_type_error(ld, "name_value", head))
                end
            end

            isempty(out.data) || add_charbuf(out, Int('&'))
            add_encoded_term_charbuf(ld, out, nv + 0, false, ESC_QNAME) || return FFALSE
            add_charbuf(out, Int('='))
            add_encoded_term_charbuf(ld, out, nv + 1, false, ESC_QVALUE) || return FFALSE
        end

        return foreign_t(_uri_unify_buf(ld, string, out))
    end
    return foreign_t(
        PL_get_wchars(ld, string, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION) !==
        nothing
    )
end

# PORT: uri.c uri_encoded as uri_encoded3_va
# (PL_register_foreign("uri_encoded", 3, uri_encoded, 0))
# DIVERGES: (2).
"`uri_encoded(+Component, ?Value, ?Encoded)` (uri.c)."
function uri_encoded3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    what = PL__t0
    qv = PL__t0 + 1
    enc = PL__t0 + 2
    w = PL_get_atom(ld, what)

    w === nothing && return foreign_t(PL_type_error(ld, "atom", what))
    flags = if _sym_is(w, :query_value)
        ESC_QVALUE
    elseif _sym_is(w, :fragment)
        ESC_FRAGMENT
    elseif _sym_is(w, :path)
        ESC_PATH
    elseif _sym_is(w, :segment)
        ESC_SEGMENT
    else
        return foreign_t(PL_domain_error(ld, "uri_component", what))
    end

    if !PL_is_variable(ld, qv)
        out = init_charbuf()
        add_encoded_term_charbuf(ld, out, qv, false, flags) || return FFALSE
        return foreign_t(_uri_unify_buf(ld, enc, out))
    end
    s = PL_get_wchars(ld, enc, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
    s === nothing && return FFALSE
    return foreign_t(unify_decoded_atom(ld, qv, uri_range(s, 0, length(s)), flags))
end

# ── authority ────────────────────────────────────────────────────────────────────────────────────

# PORT: uri.c unify_uri_authority_components
# DIVERGES: (1).
"Unify `components` with `uri_authority(User, Password, Host, Port)` of the text `s` (uri.c)."
function unify_uri_authority_components(
    ld::PL_local_data{T}, components::term_t, s::Vector{UInt32}
)::Bool where {T}
    stop = length(s)
    at = 0
    user = _uri_norange()
    passwd = _uri_norange()
    port = _uri_norange()
    t = PL_new_term_refs(ld, 5)
    av = t + 1

    e = skip_not(s, at, stop, "@")
    if e < stop
        user = uri_range(s, at, e)
        at = e + 1
        e = skip_not(s, user.start, user.stop, ":")
        if e < user.stop
            passwd = uri_range(s, e + 1, user.stop)
            user = uri_range(s, user.start, e)
        end
    end
    hstart = at
    hstop = -1
    done = false
    if _uri_at(s, at) == Int('[')
        hstop = skip_not(s, at + 1, stop, "]")
        if hstop == stop                                    # no "]": goto no_ipv6
        elseif hstop == stop - 1                            # ends with "]"
            hstart += 1
            done = true
        elseif hstop + 1 < stop && _uri_at(s, hstop + 1) == Int(':')
            hstart += 1
            port = uri_range(s, hstop + 2, stop)
            done = true
        else
            at = hstop
        end
    end
    if !done                                                # no_ipv6:
        hstop = skip_not(s, at, stop, ":")
        if hstop < stop
            port = uri_range(s, hstop + 1, stop)
        end
    end
    host = uri_range(s, hstart, hstop)

    user.start >= 0 && unify_decoded_atom(ld, av + 0, user, ESC_USER)
    passwd.start >= 0 && unify_decoded_atom(ld, av + 1, passwd, ESC_PASSWD)
    unify_decoded_atom(ld, av + 2, host, ESC_HOST)
    if port.start >= 0
        digits = Cwchar_t[reinterpret(Cwchar_t, s[(port.start + 1):port.stop]); Cwchar_t(0)]
        ep = Ref{Ptr{Cwchar_t}}(C_NULL)
        pn, used = GC.@preserve digits begin                # long pn = wcstol(port.start, &ep, 10);
            v = ccall(
                :wcstol, Clong, (Ptr{Cwchar_t}, Ref{Ptr{Cwchar_t}}, Cint), pointer(digits),
                ep, 10
            )
            (Int(v), Int(ep[] - pointer(digits)) ÷ sizeof(Cwchar_t))
        end
        if used == port.stop - port.start                   # ep == port.end
            PL_put_integer(ld, av + 3, pn) || return false
        else
            unify_decoded_atom(ld, av + 3, port, ESC_PORT)
        end
    end

    return PL_cons_functor_v(ld, t, _uri_functor(ld, :uri_authority, 4), av) &&
           PL_unify(ld, components, t)
end

# PORT: uri.c uri_authority_components as uri_authority_components2_va
# (PL_register_foreign("uri_authority_components", 2, uri_authority_components, 0))
# DIVERGES: (2).
"`uri_authority_components(?Authority, ?Components)` (uri.c)."
function uri_authority_components2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Authority = PL__t0
    components = PL__t0 + 1
    text = PL_get_wchars(ld, Authority, CVT_ATOM | CVT_STRING | CVT_LIST)

    if text !== nothing
        return foreign_t(unify_uri_authority_components(ld, components, text))
    elseif PL_is_functor(ld, components, mk_sym(T, :uri_authority), 4)
        b = init_charbuf()
        rc, s = get_text_arg(ld, components, 1, TXT_EX_TEXT)    # user[:password]
        if rc == 1
            add_nchars_charbuf(b, length(s), s, 0)
            rc, s = get_text_arg(ld, components, 2, TXT_EX_TEXT)
            if rc == 1
                add_charbuf(b, Int(':'))
                add_nchars_charbuf(b, length(s), s, 0)
            elseif rc == -1
                return FFALSE
            end
            add_charbuf(b, Int('@'))
        elseif rc == -1
            return FFALSE
        end
        rc, s = get_text_arg(ld, components, 3, TXT_EX_TEXT)    # host
        if rc == 1
            z = findfirst(iszero, s)                            # wcschr(s, ':') stops at a NUL
            n = z === nothing ? length(s) : z - 1
            if any(==(':' % UInt32), view(s, 1:n))
                add_charbuf(b, Int('['))
                add_nchars_charbuf(b, length(s), s, 0)
                add_charbuf(b, Int(']'))
            else
                add_nchars_charbuf(b, length(s), s, 0)
            end
        elseif rc == -1
            return FFALSE
        end
        rc, s = get_text_arg(ld, components, 4, TXT_EX_TEXT | CVT_INTEGER)    # port
        if rc == 1
            add_charbuf(b, Int(':'))
            add_nchars_charbuf(b, length(s), s, 0)
        elseif rc == -1
            return FFALSE
        end
        return foreign_t(_uri_unify_buf(ld, Authority, b))
    end
    return foreign_t(
        PL_get_wchars(ld, Authority, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION) !==
        nothing
    )
end

# ── normalization ────────────────────────────────────────────────────────────────────────────────

# PORT: uri.c normalize_query_and_fragment
"Append the normalised `?query` and `#fragment` (uri.c)."
function normalize_query_and_fragment(
    cb::charbuf, ranges::uri_component_ranges, unesc::Bool, iri::Bool
)::Nothing
    if ranges.query.start >= 0
        add_charbuf(cb, Int('?'))
        add_range_charbuf(cb, ranges.query, unesc, iri, ESC_QUERY)
    end
    if ranges.fragment.start >= 0
        add_charbuf(cb, Int('#'))
        add_range_charbuf(cb, ranges.fragment, unesc, iri, ESC_QVALUE)
    end
    return nothing
end

# PORT: uri.c add_path_charbuf
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1).
"Append the path of `len` characters of `s` from `start`; without an authority it may not start with `//` (uri.c)."
function add_path_charbuf(
    cb::charbuf, len::Int, s::Vector{UInt32}, start::Int, has_authority::Bool
)::Nothing
    if !has_authority && len >= 2 && _uri_at(s, start) == Int('/') &&
        _uri_at(s, start + 1) == Int('/')
        add_charbuf(cb, Int('/'))
        add_charbuf(cb, Int('.'))
    end
    add_nchars_charbuf(cb, len, s, start)
    return nothing
end

# PORT: uri.c normalize_in_charbuf
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Append the normalised form of the parts (uri.c)."
function normalize_in_charbuf(
    cb::charbuf, ranges::uri_component_ranges, unesc::Bool, iri::Bool
)::Nothing
    if ranges.scheme.start >= 0
        add_lwr_range_charbuf(cb, ranges.scheme, unesc, iri, ESC_SCHEME)
        add_charbuf(cb, Int(':'))
    end
    if ranges.is_urn
        if ranges.nid.start >= 0
            add_lwr_range_charbuf(cb, ranges.nid, unesc, iri, ESC_SCHEME)
            add_charbuf(cb, Int(':'))
        end
        if ranges.nss.start >= 0
            add_lwr_range_charbuf(cb, ranges.nss, unesc, iri, ESC_SEGMENT)
        end
        normalize_query_and_fragment(cb, ranges, unesc, iri)
    else
        if ranges.authority.start >= 0
            add_charbuf(cb, Int('/'))
            add_charbuf(cb, Int('/'))
            add_lwr_range_charbuf(cb, ranges.authority, unesc, iri, ESC_AUTH)
        end
        if ranges.path.stop > ranges.path.start
            pb = init_charbuf()
            add_range_charbuf(pb, ranges.path, unesc, iri, ESC_PATH)
            path = removed_dot_segments(length(pb.data), pb.data, 0)
            out = init_charbuf_at_size(length(pb.data))
            append!(out.data, path)
            add_path_charbuf(cb, length(out.data), out.data, 0, ranges.authority.start >= 0)
        end
        normalize_query_and_fragment(cb, ranges, unesc, iri)
    end
    return nothing
end

# PORT: uri.c normalized
"Unify `canonical` with the normalised `URI` (uri.c)."
function normalized(
    ld::PL_local_data{T}, URI::term_t, canonical::term_t, unesc::Bool, iri::Bool
)::Bool where {T}
    s = PL_get_wchars(ld, URI, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    s === nothing && return false
    ranges = parse_uri(s)
    b = init_charbuf()
    normalize_in_charbuf(b, ranges, unesc, iri)
    return _uri_unify_buf(ld, canonical, b)
end

# PORT: uri.c uri_normalized as uri_normalized2_va
# (PL_register_foreign("uri_normalized", 2, uri_normalized, 0))
# DIVERGES: (2).
"`uri_normalized(+URI, -Normalized)` (uri.c)."
uri_normalized2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = foreign_t(normalized(ld, PL__t0, PL__t0 + 1, true, false))

# PORT: uri.c iri_normalized as iri_normalized2_va
# (PL_register_foreign("iri_normalized", 2, iri_normalized, 0))
# DIVERGES: (2).
"`iri_normalized(+IRI, -Normalized)` (uri.c)."
iri_normalized2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = foreign_t(normalized(ld, PL__t0, PL__t0 + 1, false, true))

# PORT: uri.c uri_normalized_iri as uri_normalized_iri2_va
# (PL_register_foreign("uri_normalized_iri", 2, uri_normalized_iri, 0))
# DIVERGES: (2).
"`uri_normalized_iri(+URI, -IRI)` (uri.c)."
uri_normalized_iri2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = foreign_t(normalized(ld, PL__t0, PL__t0 + 1, true, true))

# PORT: uri.c ranges_in_charbuf
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Append the parts as they are (uri.c)."
function ranges_in_charbuf(cb::charbuf, ranges::uri_component_ranges)::Nothing
    if ranges.scheme.start >= 0
        add_verb_range_charbuf(cb, ranges.scheme)
        add_charbuf(cb, Int(':'))
    end
    if ranges.authority.start >= 0
        add_charbuf(cb, Int('/'))
        add_charbuf(cb, Int('/'))
        add_verb_range_charbuf(cb, ranges.authority)
    end
    path = ranges.path
    add_path_charbuf(
        cb, path.stop - path.start, path.text, path.start, ranges.authority.start >= 0
    )
    if ranges.query.start >= 0
        add_charbuf(cb, Int('?'))
        add_verb_range_charbuf(cb, ranges.query)
    end
    if ranges.fragment.start >= 0
        add_charbuf(cb, Int('#'))
        add_verb_range_charbuf(cb, ranges.fragment)
    end
    return nothing
end

# PORT: uri.c base_cache
"The last base URI of this thread and its parts (uri.c)."
mutable struct base_cache
    text::Union{Nothing, Vector{UInt32}}
    ranges::Union{Nothing, uri_component_ranges}
end

# PORT: uri.c myBase
# DIVERGES: (6).
"This thread's `base_cache`, made at first use (uri.c)."
function myBase()::base_cache
    return get!(
        () -> base_cache(nothing, nothing), task_local_storage(), :uri_base_cache
    )::base_cache
end

"`wcscmp(a, b) == 0`: equal up to the first character of code zero."
function _wcscmp_eq(a::Vector{UInt32}, b::Vector{UInt32})::Bool
    i = 0
    while true
        c = _uri_at(a, i)
        c == _uri_at(b, i) || return false
        c == 0 && return true
        i += 1
    end
end

# PORT: uri.c base_ranges
# DIVERGES: NULL is `nothing`.
"The parts of the base URI `t`; the last base of the thread is not parsed again (uri.c)."
function base_ranges(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, uri_component_ranges} where {T}
    s = PL_get_wchars(ld, t, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
    s === nothing && return nothing
    base = myBase()
    last = base.text
    if last === nothing || !_wcscmp_eq(last, s)
        base.text = s
        base.ranges = parse_uri(s)
    end
    return base.ranges
end

# PORT: uri.c resolve_guarded
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (no `terminate_charbuf`: a read at the end of `pb` is a NUL, (1))
"Unify `URI` with `Rel` resolved against `Base` (RFC-3986) (uri.c)."
function resolve_guarded(
    ld::PL_local_data{T},
    Rel::term_t,
    Base_uri::term_t,
    URI::term_t,
    unesc::Bool,
    normalize::Bool,
    iri::Bool
)::Bool where {T}
    pb = init_charbuf()                                     # path-buffer
    s = PL_get_wchars(ld, Rel, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    s === nothing && return false
    s_ranges = parse_uri(s)
    local t_ranges::uri_component_ranges
    if s_ranges.scheme.start >= 0
        t_ranges = s_ranges
    else
        b_ranges = base_ranges(ld, Base_uri)
        b_ranges === nothing && return false

        t_ranges = _uri_noranges()
        if s_ranges.authority.start >= 0
            t_ranges.authority = s_ranges.authority
            t_ranges.path = s_ranges.path
            t_ranges.query = s_ranges.query
        else
            if s_ranges.path.start == s_ranges.path.stop
                t_ranges.path = b_ranges.path
                t_ranges.query =
                    s_ranges.query.start >= 0 ? s_ranges.query : b_ranges.query
            else
                if _uri_at(s_ranges.path.text, s_ranges.path.start) == Int('/')
                    t_ranges.path = s_ranges.path
                else
                    if b_ranges.authority.start >= 0 &&
                        b_ranges.path.start == b_ranges.path.stop
                        add_charbuf(pb, Int('/'))
                        add_verb_range_charbuf(pb, s_ranges.path)
                    else
                        path = b_ranges.path
                        path = uri_range(
                            path.text, path.start,
                            remove_last_segment(path.text, path.start, path.stop)
                        )
                        add_verb_range_charbuf(pb, path)
                        add_verb_range_charbuf(pb, s_ranges.path)
                    end
                    t_ranges.path = uri_range(pb.data, 0, length(pb.data))
                end
                t_ranges.query = s_ranges.query
            end
            t_ranges.authority = b_ranges.authority
        end
        t_ranges.scheme = b_ranges.scheme
        t_ranges.fragment = s_ranges.fragment
    end

    out = init_charbuf()                                    # output buffer

    if normalize
        normalize_in_charbuf(out, t_ranges, unesc, iri)
    else
        len = t_ranges.path.stop - t_ranges.path.start
        path_text = removed_dot_segments(len, t_ranges.path.text, t_ranges.path.start)
        t_ranges.path = uri_range(path_text, 0, length(path_text))
        ranges_in_charbuf(out, t_ranges)
    end

    return _uri_unify_buf(ld, URI, out)
end

# PORT: uri.c resolve
# DIVERGES: (4).
"`resolve_guarded` (uri.c)."
function resolve(
    ld::PL_local_data{T},
    Rel::term_t,
    Base_uri::term_t,
    URI::term_t,
    unesc::Bool,
    normalize::Bool,
    iri::Bool
)::Bool where {T}
    return resolve_guarded(ld, Rel, Base_uri, URI, unesc, normalize, iri)
end

# PORT: uri.c uri_resolve as uri_resolve3_va
# (PL_register_foreign("uri_resolve", 3, uri_resolve, 0))
# DIVERGES: (2).
"`uri_resolve(+Relative, +Base, -Absolute)` (uri.c)."
uri_resolve3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = foreign_t(resolve(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, true, false, false))

# PORT: uri.c uri_normalized3 as uri_normalized3_va
# (PL_register_foreign("uri_normalized", 3, uri_normalized3, 0))
# DIVERGES: (2).
"`uri_normalized(+Relative, +Base, -Absolute)` (uri.c)."
uri_normalized3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = foreign_t(resolve(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, true, true, false))

# PORT: uri.c iri_normalized3 as iri_normalized3_va
# (PL_register_foreign("iri_normalized", 3, iri_normalized3, 0))
# DIVERGES: (2).
"`iri_normalized(+Relative, +Base, -Absolute)` (uri.c)."
iri_normalized3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = foreign_t(resolve(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, false, true, true))

# PORT: uri.c uri_normalized_iri3 as uri_normalized_iri3_va
# (PL_register_foreign("uri_normalized_iri", 3, uri_normalized_iri3, 0))
# DIVERGES: (2).
"`uri_normalized_iri(+Relative, +Base, -Absolute)` (uri.c)."
uri_normalized_iri3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = foreign_t(resolve(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, true, true, true))

# ── path logic ───────────────────────────────────────────────────────────────────────────────────

# PORT: uri.c remove_last_segment
# DIVERGES: (1).
"The position after the last `/` between `base` and `o`, else `base` (uri.c)."
function remove_last_segment(s::Vector{UInt32}, base::Int, o::Int)::Int
    while o > base && _uri_at(s, o - 1) != Int('/')
        o -= 1
    end
    return o
end

# PORT: uri.c fetch as uri_fetch
"The character at `in + at`, 0 at or after `stop` (uri.c)."
uri_fetch(s::Vector{UInt32}, in::Int, stop::Int, at::Int)::Int =
    in + at >= stop ? 0 : _uri_at(s, in + at)

# PORT: uri.c removed_dot_segments
# DIVERGES: (1); returns the output (upstream: writes `out` and returns its length).
"The `len` characters of `s` from `in` without their `.` and `..` parts (RFC-3986) (uri.c)."
function removed_dot_segments(len::Int, s::Vector{UInt32}, in::Int)::Vector{UInt32}
    stop = in + len
    out = UInt32[]
    dot = Int('.')
    slash = Int('/')

    while in < stop
        c0 = _uri_at(s, in)
        if c0 == dot
            if uri_fetch(s, in, stop, 1) == slash ||
                (uri_fetch(s, in, stop, 1) == dot && uri_fetch(s, in, stop, 2) == slash)
                in += 2                                     # 2A
                continue
            end
        end
        if c0 == slash && uri_fetch(s, in, stop, 1) == dot
            if uri_fetch(s, in, stop, 2) == slash
                in += 2                                     # 2B "/./" --> "/"
                continue
            end
            if uri_fetch(s, in, stop, 2) == 0
                push!(out, slash % UInt32)                  # 2B "/." --> "/" (and close)
                in += 2
                continue
            end
            if uri_fetch(s, in, stop, 2) == dot
                if uri_fetch(s, in, stop, 3) == slash
                    in += 3                                 # 2C "/../" --> "/"
                    o = remove_last_segment(out, 0, length(out))
                    o > 0 && (o -= 1)                       # delete /
                    resize!(out, o)
                    continue
                end
                if uri_fetch(s, in, stop, 3) == 0
                    o = remove_last_segment(out, 0, length(out))
                    o > 0 && (o -= 1)                       # delete /
                    resize!(out, o)
                    push!(out, slash % UInt32)
                    in += 3
                    continue
                end
            end
        end
        if c0 == dot
            if uri_fetch(s, in, stop, 1) == 0
                in += 1                                     # 3D
                continue
            end
            if uri_fetch(s, in, stop, 1) == dot && uri_fetch(s, in, stop, 2) == 0
                in += 2                                     # 3D
                continue
            end
        end
        if c0 == slash
            push!(out, s[in + 1])
            in += 1
        end
        while in < stop && _uri_at(s, in) != slash
            push!(out, s[in + 1])
            in += 1
        end
    end

    return out
end

# ── IRI handling ─────────────────────────────────────────────────────────────────────────────────

# PORT: uri.c uri_iri as uri_iri2_va
# (PL_register_foreign("uri_iri", 2, uri_iri, 0))
# DIVERGES: (2).
"`uri_iri(?URI, ?IRI)`: translate between a URI and an IRI (uri.c)."
function uri_iri2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    URI = PL__t0
    IRI = PL__t0 + 1
    if !PL_is_variable(ld, URI)
        return uri_normalized_iri2_va(ld, URI, PL__ac, PL__ctx)
    end
    return foreign_t(normalized(ld, IRI, URI, true, false))     # uri_normalized(IRI, URI)
end

# ── registration ─────────────────────────────────────────────────────────────────────────────────

# PORT: uri.c install_uri as clib_uri_extension
# (the registration table, in upstream's order)
# DIVERGES: (2); (3) a table of the static-extension route, as unix.c's.
"uri.c's registration table (`install_uri`'s `PL_register_foreign` calls)."
const clib_uri_extension = (
    PL_extension("uri_components", 2, uri_components2_va, PL_FA_VARARGS),
    PL_extension("uri_is_global", 1, uri_is_global1_va, PL_FA_VARARGS),
    PL_extension("uri_normalized", 2, uri_normalized2_va, PL_FA_VARARGS),
    PL_extension("iri_normalized", 2, iri_normalized2_va, PL_FA_VARARGS),
    PL_extension("uri_normalized_iri", 2, uri_normalized_iri2_va, PL_FA_VARARGS),
    PL_extension("uri_resolve", 3, uri_resolve3_va, PL_FA_VARARGS),
    PL_extension("uri_normalized", 3, uri_normalized3_va, PL_FA_VARARGS),
    PL_extension("iri_normalized", 3, iri_normalized3_va, PL_FA_VARARGS),
    PL_extension("uri_normalized_iri", 3, uri_normalized_iri3_va, PL_FA_VARARGS),
    PL_extension("uri_query_components", 2, uri_query_components2_va, PL_FA_VARARGS),
    PL_extension(
        "uri_authority_components", 2, uri_authority_components2_va, PL_FA_VARARGS
    ),
    PL_extension("uri_encoded", 3, uri_encoded3_va, PL_FA_VARARGS),
    PL_extension("uri_iri", 2, uri_iri2_va, PL_FA_VARARGS)
)

# PORT: uri.c install_uri
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_URI_FIRST + k`), by `bindForeign!`, where upstream calls `PL_register_foreign`; no atom or functor handles
# to make and no `pthread_key_create`.
"Register the predicates of library(uri) in the module `m` (uri.c `install_uri`)."
function install_uri(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_uri_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_URI_FIRST + k, e.flags)
    end
    return nothing
end
