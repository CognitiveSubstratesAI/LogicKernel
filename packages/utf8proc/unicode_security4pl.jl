# UPSTREAM: swipl-devel packages/utf8proc/unicode_security4pl.c @ 670634305216
# UPSTREAM: swipl-devel packages/utf8proc/uts39_data.h @ 670634305216
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
#
# S13USEC: all of unicode_security4pl.c, in its order, with the types of uts39_data.h. The tables of uts39_data.c are vendored as
# uts39_data.bin, written by tools/gen_uts39_data.py (the format is described there). The normalisation library is the
# libutf8proc of Julia's runtime, as in unicode4pl.jl.
# DIVERGES (named once here, cited by the functions):
# (1) the engine is an argument (`ld`, `gd`); (2) bound at `_EXT_UNICODE_SECURITY4PL_FIRST + k` (src/pl-ext.jl); (3) the atoms
# that `install` keeps (`script_atom`, `idtype_atom`, `ATOM_*`) are made where they are used (the atom table answers the same
# atom); (4) a script set is a value (`NTuple`): the `bs_*` functions return the new set where upstream writes it in place;
# (5) a buffer is a `Vector`, so a function answers it (or `nothing`) where upstream writes pointer and length and frees it.

#                    ******************************
#                    *        uts39_data.h        *
#                    ******************************

const UTS39_UNICODE_VERSION = "17.0.0"
const UTS39_IDTYPE_COUNT = 11
const UTS39_IDTYPE_DEFAULT_IGNORABLE = 0
const UTS39_IDTYPE_DEPRECATED = 1
const UTS39_IDTYPE_EXCLUSION = 2
const UTS39_IDTYPE_INCLUSION = 3
const UTS39_IDTYPE_LIMITED_USE = 4
const UTS39_IDTYPE_NOT_NFKC = 5
const UTS39_IDTYPE_NOT_XID = 6
const UTS39_IDTYPE_OBSOLETE = 7
const UTS39_IDTYPE_RECOMMENDED = 8
const UTS39_IDTYPE_TECHNICAL = 9
const UTS39_IDTYPE_UNCOMMON_USE = 10
const UTS39_ID_ALLOWED = 1
const UTS39_ID_RESTRICTED = 0
const UTS39_SCRIPT_COUNT = 179
const UTS39_SC_Zyyy = 0
const UTS39_SC_Zinh = 1
const UTS39_SCRIPT_BITSET_WORDS = 3

# ORIGINAL: the `uint64_t b[WORDS]` of a script set; bit `i` is the script with id `i`.
"A set of script ids."
const uts39_bitset = NTuple{UTS39_SCRIPT_BITSET_WORDS, UInt64}

# PORT: uts39_data.h uts39_range_t
"The code points `start .. start + len - 1` and their value."
struct uts39_range_t
    start::UInt32
    len::UInt16
    value::UInt16
end

# PORT: uts39_data.h uts39_skeleton_entry_t
"The skeleton of the code point `src`: `length` code points of `uts39_skeleton_chars` from the 0-based `offset`."
struct uts39_skeleton_entry_t
    src::UInt32
    offset::UInt32
    length::UInt16
end

# PORT: uts39_data.h uts39_pair_t
"An intentionally confusable pair of code points."
struct uts39_pair_t
    a::UInt32
    b::UInt32
end

#                    ******************************
#                    *        uts39_data.c        *
#                    ******************************

# ORIGINAL: the arrays of uts39_data.c, one field each, read from the vendored uts39_data.bin.
"The tables of UTS #39 (uts39_data.c)."
struct uts39_data_t
    unicode_version::String
    script_short::Vector{String}
    script_long::Vector{String}
    script_ranges::Vector{uts39_range_t}
    scx_sets::Vector{uts39_bitset}
    scx_ranges::Vector{uts39_range_t}
    idstatus_ranges::Vector{uts39_range_t}
    idtype_ranges::Vector{uts39_range_t}
    skeleton_entries::Vector{uts39_skeleton_entry_t}
    skeleton_chars::Vector{UInt32}
    intentional::Vector{uts39_pair_t}
end

_uts39_u16(io::IOBuffer)::UInt16 = ltoh(read(io, UInt16))
_uts39_u32(io::IOBuffer)::UInt32 = ltoh(read(io, UInt32))
_uts39_u64(io::IOBuffer)::UInt64 = ltoh(read(io, UInt64))
_uts39_string(io::IOBuffer)::String = String(readuntil(io, 0x00))

# ORIGINAL: none (the C compiler builds the arrays); the reader of the file of tools/gen_uts39_data.py.
"The tables held by `bytes`, the content of uts39_data.bin."
function _uts39_load(bytes::Vector{UInt8})::uts39_data_t
    io = IOBuffer(bytes)
    read(io, 6) == b"UTS39\x01" || error("uts39_data.bin: bad magic")
    version = _uts39_string(io)
    nscripts = Int(_uts39_u32(io))
    words = Int(_uts39_u32(io))
    (
        nscripts == UTS39_SCRIPT_COUNT && words == UTS39_SCRIPT_BITSET_WORDS &&
        version == UTS39_UNICODE_VERSION
    ) ||
        error("uts39_data.bin: not the data of the constants of unicode_security4pl.jl")
    short = String[_uts39_string(io) for _ in 1:nscripts]
    long = String[_uts39_string(io) for _ in 1:nscripts]
    ranges =
        () -> uts39_range_t[
            uts39_range_t(_uts39_u32(io), _uts39_u16(io), _uts39_u16(io)) for
            _ in 1:_uts39_u32(io)
        ]
    script_ranges = ranges()
    scx_sets = uts39_bitset[
        (_uts39_u64(io), _uts39_u64(io), _uts39_u64(io)) for _ in 1:_uts39_u32(io)
    ]
    scx_ranges = ranges()
    idstatus_ranges = ranges()
    idtype_ranges = ranges()
    entries = uts39_skeleton_entry_t[
        uts39_skeleton_entry_t(_uts39_u32(io), _uts39_u32(io), _uts39_u16(io)) for
        _ in 1:_uts39_u32(io)
    ]
    chars = UInt32[_uts39_u32(io) for _ in 1:_uts39_u32(io)]
    intentional = uts39_pair_t[
        uts39_pair_t(_uts39_u32(io), _uts39_u32(io)) for _ in 1:_uts39_u32(io)
    ]
    eof(io) || error("uts39_data.bin: trailing bytes")
    return uts39_data_t(
        version, short, long, script_ranges, scx_sets, scx_ranges, idstatus_ranges,
        idtype_ranges, entries, chars, intentional
    )
end

const _UTS39_DATA_FILE = joinpath(@__DIR__, "uts39_data.bin")
include_dependency(_UTS39_DATA_FILE)
const _UTS39 = _uts39_load(read(_UTS39_DATA_FILE))

#                    ******************************
#                    *       ATOM INTERNING       *
#                    ******************************

# PORT: unicode_security4pl.c script_long_atom
# DIVERGES: (3); the name of the atom, not the atom.
"The atom name of the script `id`: its long name in lower case (unicode_security4pl.c)."
function script_long_atom(id::Int)::String
    s = codeunits(_UTS39.script_long[id + 1])
    len = min(length(s), 63)
    return String(UInt8[UInt8(lowercase(Char(s[i]))) for i in 1:len])
end

# PORT: unicode_security4pl.c idtype_lc_atom
# DIVERGES: (3); the name of the atom, not the atom.
"The atom name of the identifier type `name`, in lower case (unicode_security4pl.c)."
function idtype_lc_atom(name::String)::String
    s = codeunits(name)
    len = min(length(s), 39)
    return String(UInt8[UInt8(lowercase(Char(s[i]))) for i in 1:len])
end

# PORT: unicode_security4pl.c idtype_short_names
# In the order of the `UTS39_IDTYPE_*` ids.
const idtype_short_names = (
    "Default_Ignorable", "Deprecated", "Exclusion", "Inclusion", "Limited_Use", "Not_NFKC",
    "Not_XID", "Obsolete",
    "Recommended", "Technical", "Uncommon_Use"
)

#                    ******************************
#                    *        RANGE LOOKUP        *
#                    ******************************

# PORT: unicode_security4pl.c range_lookup
"The value of the range of `r` (sorted, disjoint) that holds `cp`, or -1 (unicode_security4pl.c)."
function range_lookup(r::Vector{uts39_range_t}, cp::UInt32)::Int
    lo, hi = 0, length(r)
    while lo < hi
        m = (lo + hi) >> 1
        e = r[m + 1]
        if cp < e.start
            hi = m
        elseif cp >= e.start + e.len
            lo = m + 1
        else
            return Int(e.value)
        end
    end
    return -1
end

# PORT: unicode_security4pl.c skeleton_lookup
# DIVERGES: returns `(offset, length)`, 0-based offset, or `nothing` where upstream returns `(size_t)-1`.
"Where the skeleton of `cp` is in `uts39_skeleton_chars` (unicode_security4pl.c)."
function skeleton_lookup(cp::UInt32)::Union{Nothing, Tuple{Int, Int}}
    entries = _UTS39.skeleton_entries
    lo, hi = 0, length(entries)
    while lo < hi
        m = (lo + hi) >> 1
        e = entries[m + 1]
        if cp < e.src
            hi = m
        elseif cp > e.src
            lo = m + 1
        else
            return (Int(e.offset), Int(e.length))
        end
    end
    return nothing
end

# PORT: unicode_security4pl.c intentional_lookup
"Whether `a` and `b` are an intentionally confusable pair (unicode_security4pl.c)."
function intentional_lookup(a::UInt32, b::UInt32)::Bool
    # Pairs are stored sorted; first canonicalize.
    lo = min(a, b)
    hi = max(a, b)
    pairs = _UTS39.intentional
    l, h = 0, length(pairs)
    while l < h
        m = (l + h) >> 1
        p = pairs[m + 1]
        pl = min(p.a, p.b)
        ph = max(p.a, p.b)
        if lo < pl
            h = m
        elseif lo > pl
            l = m + 1
        elseif hi < ph
            h = m
        elseif hi > ph
            l = m + 1
        else
            return true
        end
    end
    return false
end

#                    ******************************
#                    *    AUGMENTED SCRIPT SETS   *
#                    ******************************

# PORT: unicode_security4pl.c bs_zero
# DIVERGES: (4).
"The empty script set."
bs_zero()::uts39_bitset = (UInt64(0), UInt64(0), UInt64(0))

# PORT: unicode_security4pl.c bs_set
# DIVERGES: (4).
"`b` with the script `bit` (unicode_security4pl.c)."
function bs_set(b::uts39_bitset, bit::Int)::uts39_bitset
    w = (bit >> 6) + 1
    return ntuple(
        i -> i == w ? b[i] | (UInt64(1) << (bit & 63)) : b[i],
        Val(UTS39_SCRIPT_BITSET_WORDS)
    )
end

# PORT: unicode_security4pl.c bs_get
"Whether the script `bit` is in `b` (unicode_security4pl.c)."
bs_get(b::uts39_bitset, bit::Int)::Bool = ((b[(bit >> 6) + 1] >> (bit & 63)) & 1) != 0

# PORT: unicode_security4pl.c bs_universal
# DIVERGES: (4). `bs_copy` of the C is Julia's assignment of the value.
"The set of all scripts; the bits past `UTS39_SCRIPT_COUNT` are clear."
function bs_universal()::uts39_bitset
    tail = UTS39_SCRIPT_COUNT % 64
    return ntuple(Val(UTS39_SCRIPT_BITSET_WORDS)) do i
        w = ~UInt64(0)
        (tail != 0 && i == UTS39_SCRIPT_BITSET_WORDS) ? w & ((UInt64(1) << tail) - 1) : w
    end
end

# PORT: unicode_security4pl.c bs_and
# DIVERGES: (4).
"The intersection of two script sets."
bs_and(a::uts39_bitset, b::uts39_bitset)::uts39_bitset = map(&, a, b)

# PORT: unicode_security4pl.c bs_empty
"Whether no script is in `b`."
bs_empty(b::uts39_bitset)::Bool = all(iszero, b)

# PORT: unicode_security4pl.c scx_of
# DIVERGES: (4).
"The Script_Extensions of `cp`, not augmented: `{sc(cp)}` with no explicit entry, `{Common}` if unassigned (unicode_security4pl.c)."
function scx_of(cp::UInt32)::uts39_bitset
    sx = range_lookup(_UTS39.scx_ranges, cp)
    sx >= 0 && return _UTS39.scx_sets[sx + 1]
    s = range_lookup(_UTS39.script_ranges, cp)
    s < 0 && (s = UTS39_SC_Zyyy)
    return bs_set(bs_zero(), s)
end

# PORT: unicode_security4pl.c find_script
"The id of the script with the short name `short_name`, or -1 (unicode_security4pl.c)."
function find_script(short_name::String)::Int
    for i in 1:UTS39_SCRIPT_COUNT
        _UTS39.script_short[i] == short_name && return i - 1
    end
    return -1
end

# The cached ids of the scripts of the augmentation rules and the restriction-level profiles (-1: the data lacks the script).
# ORIGINAL: statics filled by `install_unicode_security4pl`; the data is a constant here, so the ids are too.
const sc_Hani = find_script("Hani")
const sc_Bopo = find_script("Bopo")
const sc_Hira = find_script("Hira")
const sc_Kana = find_script("Kana")
const sc_Hang = find_script("Hang")
const sc_Hanb = find_script("Hanb")
const sc_Jpan = find_script("Jpan")
const sc_Kore = find_script("Kore")
const sc_Latn = find_script("Latn")
const sc_Cyrl = find_script("Cyrl")
const sc_Grek = find_script("Grek")

# PORT: unicode_security4pl.c augment_scx
# DIVERGES: (4).
"`b` augmented with the CJK writing systems (unicode_security4pl.c)."
function augment_scx(b::uts39_bitset)::uts39_bitset
    if sc_Hani >= 0 && bs_get(b, sc_Hani)
        sc_Hanb >= 0 && (b = bs_set(b, sc_Hanb))
        sc_Jpan >= 0 && (b = bs_set(b, sc_Jpan))
        sc_Kore >= 0 && (b = bs_set(b, sc_Kore))
    end
    if sc_Hira >= 0 && bs_get(b, sc_Hira)
        sc_Jpan >= 0 && (b = bs_set(b, sc_Jpan))
    end
    if sc_Kana >= 0 && bs_get(b, sc_Kana)
        sc_Jpan >= 0 && (b = bs_set(b, sc_Jpan))
    end
    if sc_Hang >= 0 && bs_get(b, sc_Hang)
        sc_Kore >= 0 && (b = bs_set(b, sc_Kore))
    end
    if sc_Bopo >= 0 && bs_get(b, sc_Bopo)
        sc_Hanb >= 0 && (b = bs_set(b, sc_Hanb))
    end
    return b
end

# PORT: unicode_security4pl.c unify_script_set
# DIVERGES: (1), (3).
"Unify `list` with the list of the atoms of the scripts in `b` (unicode_security4pl.c)."
function unify_script_set(
    ld::PL_local_data{T}, list::term_t, b::uts39_bitset
)::Bool where {T}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)
    for i in 0:(UTS39_SCRIPT_COUNT - 1)
        if bs_get(b, i)
            (
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_atom(ld, head, mk_sym(T, Symbol(script_long_atom(i))))
            ) ||
                return false
        end
    end
    return PL_unify_nil(ld, tail)
end

#                    ******************************
#                    *      PER-CP PREDICATES     *
#                    ******************************

# PORT: unicode_security4pl.c pl_unicode_script as pl_unicode_script2_va
# DIVERGES: (1), (3).
"unicode_script(+Code, -Script): fails for a code point outside Unicode or unassigned (unicode_security4pl.c)."
function pl_unicode_script2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cp = PL_get_integer_ex(ld, PL__t0)
    cp === nothing && return FFALSE
    (cp < 0 || cp > 0x10FFFF) && return FFALSE
    sid = range_lookup(_UTS39.script_ranges, UInt32(cp))
    sid < 0 && return FFALSE
    return if PL_unify_atom(ld, PL__t0 + 1, mk_sym(T, Symbol(script_long_atom(sid))))
        FTRUE
    else
        FFALSE
    end
end

# PORT: unicode_security4pl.c pl_unicode_script_extensions as pl_unicode_script_extensions2_va
# DIVERGES: (1), (4).
"unicode_script_extensions(+Code, -Scripts) (unicode_security4pl.c)."
function pl_unicode_script_extensions2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cp = PL_get_integer_ex(ld, PL__t0)
    cp === nothing && return FFALSE
    (cp < 0 || cp > 0x10FFFF) && return FFALSE
    sx = range_lookup(_UTS39.scx_ranges, UInt32(cp))
    if sx >= 0
        b = _UTS39.scx_sets[sx + 1]
    else
        s = range_lookup(_UTS39.script_ranges, UInt32(cp))
        s < 0 && return FFALSE
        b = bs_set(bs_zero(), s)
    end
    return unify_script_set(ld, PL__t0 + 1, b) ? FTRUE : FFALSE
end

# PORT: unicode_security4pl.c pl_unicode_identifier_status as pl_unicode_identifier_status2_va
# DIVERGES: (1), (3).
"unicode_identifier_status(+Code, -Status): `allowed`, or fail (unicode_security4pl.c)."
function pl_unicode_identifier_status2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cp = PL_get_integer_ex(ld, PL__t0)
    cp === nothing && return FFALSE
    (cp < 0 || cp > 0x10FFFF) && return FFALSE
    range_lookup(_UTS39.idstatus_ranges, UInt32(cp)) == UTS39_ID_ALLOWED || return FFALSE
    return PL_unify_atom(ld, PL__t0 + 1, mk_sym(T, Symbol("allowed"))) ? FTRUE : FFALSE
end

# PORT: unicode_security4pl.c pl_unicode_identifier_type as pl_unicode_identifier_type2_va
# DIVERGES: (1), (3).
"unicode_identifier_type(+Code, -Types) (unicode_security4pl.c)."
function pl_unicode_identifier_type2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cp = PL_get_integer_ex(ld, PL__t0)
    cp === nothing && return FFALSE
    (cp < 0 || cp > 0x10FFFF) && return FFALSE
    bits = range_lookup(_UTS39.idtype_ranges, UInt32(cp))
    bits < 0 && return FFALSE
    tail = PL_copy_term_ref(ld, PL__t0 + 1)
    head = PL_new_term_ref(ld)
    for i in 0:(UTS39_IDTYPE_COUNT - 1)
        if (bits & (1 << i)) != 0
            name = mk_sym(T, Symbol(idtype_lc_atom(idtype_short_names[i + 1])))
            (PL_unify_list(ld, tail, head, tail) && PL_unify_atom(ld, head, name)) ||
                return FFALSE
        end
    end
    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

#                    ******************************
#                    *          SKELETON          *
#                    ******************************

# PORT: unicode_security4pl.c nfd
# DIVERGES: (5).
"The NFD of the UTF-8 `s`, or `nothing` on error (unicode_security4pl.c)."
function nfd(s::Vector{UInt8})::Union{Nothing, Vector{UInt8}}
    r, out = _utf8proc_map(s, UTF8PROC_DECOMPOSE | UTF8PROC_STABLE)
    return r < 0 ? nothing : out
end

# ORIGINAL: utf8proc.h's `utf8proc_iterate`; `(bytes read or error code, code point)` of `s` at the 1-based `i`.
"The code point at `s[i]` (utf8proc)."
function _utf8proc_iterate(s::Vector{UInt8}, i::Int)::Tuple{Int, Int32}
    cp = Ref{Int32}(0)
    r = GC.@preserve s ccall(
        :utf8proc_iterate, Cssize_t, (Ptr{UInt8}, Cssize_t, Ref{Int32}), pointer(s, i),
        length(s) - i + 1, cp
    )
    return (Int(r), cp[])
end

# PORT: unicode_security4pl.c substitute_skeleton
# DIVERGES: (5).
"Each code point of `s` replaced by its skeleton mapping, or `nothing` on error (unicode_security4pl.c)."
function substitute_skeleton(
    s::Vector{UInt8}, ignore_intentional::Bool
)::Union{Nothing, Vector{UInt8}}
    out = UInt8[]
    chars = _UTS39.skeleton_chars
    enc = Vector{UInt8}(undef, 4)
    i = 1
    while i <= length(s)
        r, cp = _utf8proc_iterate(s, i)
        r < 0 && return nothing

        m = skeleton_lookup(reinterpret(UInt32, cp))
        off, tn = 0, 0                      # tn == 0: keep the original
        if m !== nothing
            toff, tlen = m
            if !(
                ignore_intentional && tlen == 1 &&
                intentional_lookup(reinterpret(UInt32, cp), chars[toff + 1])
            )
                off, tn = toff, tlen        # else: an intentional confusable, not substituted
            end
        end

        for j in 1:max(tn, 1)
            tcp = tn == 0 ? cp : reinterpret(Int32, chars[off + j])
            el = ccall(:utf8proc_encode_char, Cssize_t, (Int32, Ptr{UInt8}), tcp, enc)
            el <= 0 && return nothing
            append!(out, view(enc, 1:Int(el)))
        end
        i += r
    end
    return out
end

# PORT: unicode_security4pl.c skeleton
# DIVERGES: (5).
"The UTS #39 skeleton of the UTF-8 `s`: NFD, substitute confusables, NFD (unicode_security4pl.c)."
function skeleton(s::Vector{UInt8}, ignore_intentional::Bool)::Union{Nothing, Vector{UInt8}}
    n1 = nfd(s)
    n1 === nothing && return nothing
    sub = substitute_skeleton(n1, ignore_intentional)
    sub === nothing && return nothing
    return nfd(sub)
end

# PORT: unicode_security4pl.c get_options_ignore_intentional
# DIVERGES: (1), (3); returns the flag, or `nothing` with the error raised.
"The `ignore_intentional/1` option of the list `opts` (unicode_security4pl.c)."
function get_options_ignore_intentional(
    ld::PL_local_data{T}, opts::term_t
)::Union{Nothing, Bool} where {T}
    flag = false
    if PL_skip_list(ld, opts)[1] != PL_LIST
        PL_type_error(ld, "list", opts)
        return nothing
    end
    tail = PL_copy_term_ref(ld, opts)
    head = PL_new_term_ref(ld)
    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        if na !== nothing && na[2] == 1 &&
            sym_key(na[1]) == sym_key(mk_sym(T, Symbol("ignore_intentional")))
            arg = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, arg)
            v = PL_get_atom_ex(ld, arg)
            v === nothing && return nothing
            if sym_key(v) == sym_key(mk_sym(T, Symbol("true")))
                flag = true
            elseif sym_key(v) == sym_key(mk_sym(T, Symbol("false")))
                flag = false
            else
                PL_domain_error(ld, "boolean", arg)
                return nothing
            end
        end
    end
    return flag
end

# ORIGINAL: the `PL_get_nchars(t, ..., CVT_ATOM|CVT_STRING|CVT_LIST|CVT_EXCEPTION|REP_UTF8)` every text predicate starts with.
"The UTF-8 text of `t`, or `nothing` with the error raised."
function _uts39_get_text(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    r = PL_get_nchars(
        ld, t, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | REP_UTF8)
    )
    r === nothing && return nothing
    return r[2][1:r[1]]
end

# PORT: unicode_security4pl.c pl_unicode_skeleton as pl_unicode_skeleton2_va
# DIVERGES: (1), (5).
"unicode_skeleton(+Text, -Skeleton) (unicode_security4pl.c)."
function pl_unicode_skeleton2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    utf8 = _uts39_get_text(ld, PL__t0)
    utf8 === nothing && return FFALSE
    sk = skeleton(utf8, false)
    if sk === nothing
        PL_resource_error(ld, "memory")
        return FFALSE
    end
    return if PL_unify_chars(ld, PL__t0 + 1, Int(PL_ATOM | REP_UTF8), length(sk), sk)
        FTRUE
    else
        FFALSE
    end
end

# PORT: unicode_security4pl.c skeleton_for_term
# DIVERGES: (1), (5).
"The skeleton of the text of `t`, or `nothing` (unicode_security4pl.c)."
function skeleton_for_term(
    ld::PL_local_data{T}, t::term_t, ignore_intentional::Bool
)::Union{Nothing, Vector{UInt8}} where {T}
    utf8 = _uts39_get_text(ld, t)
    utf8 === nothing && return nothing
    return skeleton(utf8, ignore_intentional)
end

# PORT: unicode_security4pl.c pl_unicode_confusable2 as pl_unicode_confusable2_va
# DIVERGES: (1), (5).
"unicode_confusable(+T1, +T2) (unicode_security4pl.c)."
function pl_unicode_confusable2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s1 = skeleton_for_term(ld, PL__t0, false)
    s1 === nothing && return FFALSE
    s2 = skeleton_for_term(ld, PL__t0 + 1, false)
    s2 === nothing && return FFALSE
    return s1 == s2 ? FTRUE : FFALSE
end

# PORT: unicode_security4pl.c pl_unicode_confusable3 as pl_unicode_confusable3_va
# DIVERGES: (1), (5).
"unicode_confusable(+T1, +T2, +Options) (unicode_security4pl.c)."
function pl_unicode_confusable3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ignore = get_options_ignore_intentional(ld, PL__t0 + 2)
    ignore === nothing && return FFALSE
    s1 = skeleton_for_term(ld, PL__t0, ignore)
    s1 === nothing && return FFALSE
    s2 = skeleton_for_term(ld, PL__t0 + 1, ignore)
    s2 === nothing && return FFALSE
    return s1 == s2 ? FTRUE : FFALSE
end

#                    ******************************
#                    *      RESOLVED SCRIPTS      *
#                    ******************************

# PORT: unicode_security4pl.c resolved_scripts
# DIVERGES: (4); returns the set, or `nothing` on a UTF-8 decode error. The `empty` out parameter has no reader.
"The resolved augmented script set (UTS #39 5.1) of the UTF-8 `text` (unicode_security4pl.c)."
function resolved_scripts(text::Vector{UInt8})::Union{Nothing, uts39_bitset}
    cur = bs_universal()
    first = true
    i = 1
    while i <= length(text)
        r, cp = _utf8proc_iterate(text, i)
        r < 0 && return nothing
        scx = scx_of(reinterpret(UInt32, cp))
        if !bs_get(scx, UTS39_SC_Zyyy) && !bs_get(scx, UTS39_SC_Zinh)
            scx = augment_scx(scx)
            if first
                cur = scx
                first = false
            else
                cur = bs_and(cur, scx)
            end
        end
        i += r
    end
    first && (cur = bs_zero())      # all Common/Inherited: no script identified
    return cur
end

# PORT: unicode_security4pl.c pl_unicode_resolved_scripts as pl_unicode_resolved_scripts2_va
# DIVERGES: (1).
"unicode_resolved_scripts(+Text, -Scripts) (unicode_security4pl.c)."
function pl_unicode_resolved_scripts2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    utf8 = _uts39_get_text(ld, PL__t0)
    utf8 === nothing && return FFALSE
    b = resolved_scripts(utf8)
    if b === nothing
        PL_domain_error(ld, "utf8_string", PL__t0)
        return FFALSE
    end
    return unify_script_set(ld, PL__t0 + 1, b) ? FTRUE : FFALSE
end

#                    ******************************
#                    *      RESTRICTION LEVEL     *
#                    ******************************

# PORT: unicode_security4pl.c covers_profile
"Whether each character with a script of its own has one in `profile` (unicode_security4pl.c)."
function covers_profile(text::Vector{UInt8}, profile::uts39_bitset)::Bool
    i = 1
    while i <= length(text)
        r, cp = _utf8proc_iterate(text, i)
        r < 0 && return false
        scx = scx_of(reinterpret(UInt32, cp))
        if !bs_get(scx, UTS39_SC_Zyyy) && !bs_get(scx, UTS39_SC_Zinh)
            bs_empty(bs_and(augment_scx(scx), profile)) && return false
        end
        i += r
    end
    return true
end

# PORT: unicode_security4pl.c profile_pair
# DIVERGES: (4).
"The script set of `a` and `b` (-1: none)."
function profile_pair(a::Int, b::Int)::uts39_bitset
    p = bs_zero()
    a >= 0 && (p = bs_set(p, a))
    b >= 0 && (p = bs_set(p, b))
    return p
end

# PORT: unicode_security4pl.c classify_text
# DIVERGES: (3), (4); returns the name of the level, or `nothing` on a UTF-8 decode error.
"The UTS #39 5.2 restriction level of the UTF-8 `text` (unicode_security4pl.c)."
function classify_text(text::Vector{UInt8})::Union{Nothing, String}
    only_ascii = true
    all_allowed = true
    all_recommended_or_inclusion = true
    rss = bs_universal()
    first = true
    allowed_types = (1 << UTS39_IDTYPE_RECOMMENDED) | (1 << UTS39_IDTYPE_INCLUSION)

    i = 1
    while i <= length(text)
        r, cp = _utf8proc_iterate(text, i)
        r < 0 && return nothing
        cp > 0x7F && (only_ascii = false)
        c = reinterpret(UInt32, cp)

        range_lookup(_UTS39.idstatus_ranges, c) == UTS39_ID_ALLOWED || (all_allowed = false)

        bits = range_lookup(_UTS39.idtype_ranges, c)
        bits < 0 && (bits = 0)
        (bits == 0 || (bits & ~allowed_types) != 0) &&
            (all_recommended_or_inclusion = false)

        scx = scx_of(c)
        if !bs_get(scx, UTS39_SC_Zyyy) && !bs_get(scx, UTS39_SC_Zinh)
            scx = augment_scx(scx)
            if first
                rss = scx
                first = false
            else
                rss = bs_and(rss, scx)
            end
        end
        i += r
    end
    first && (rss = bs_zero())

    only_ascii && all_allowed && return "ascii_only"

    if all_allowed
        bs_empty(rss) || return "single_script"

        covers_profile(text, profile_pair(sc_Latn, sc_Hanb)) && return "highly_restrictive"
        covers_profile(text, profile_pair(sc_Latn, sc_Jpan)) && return "highly_restrictive"
        covers_profile(text, profile_pair(sc_Latn, sc_Kore)) && return "highly_restrictive"

        covers_profile(text, profile_pair(sc_Latn, sc_Cyrl)) &&
            return "moderately_restrictive"
        covers_profile(text, profile_pair(sc_Latn, sc_Grek)) &&
            return "moderately_restrictive"
    end

    all_recommended_or_inclusion && return "minimally_restrictive"

    return "unrestricted"
end

# PORT: unicode_security4pl.c pl_unicode_restriction_level as pl_unicode_restriction_level2_va
# DIVERGES: (1), (3).
"unicode_restriction_level(+Text, -Level) (unicode_security4pl.c)."
function pl_unicode_restriction_level2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    utf8 = _uts39_get_text(ld, PL__t0)
    utf8 === nothing && return FFALSE
    lvl = classify_text(utf8)
    if lvl === nothing
        PL_domain_error(ld, "utf8_string", PL__t0)
        return FFALSE
    end
    return PL_unify_atom(ld, PL__t0 + 1, mk_sym(T, Symbol(lvl))) ? FTRUE : FFALSE
end

#                    ******************************
#                    *        INSTALLATION        *
#                    ******************************

# ORIGINAL: the `PL_register_foreign` calls of `install_unicode_security4pl`, as a table.
const unicode_security4pl_extension = (
    PL_extension("unicode_script", 2, pl_unicode_script2_va, PL_FA_VARARGS),
    PL_extension(
        "unicode_script_extensions", 2, pl_unicode_script_extensions2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "unicode_identifier_status", 2, pl_unicode_identifier_status2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "unicode_identifier_type", 2, pl_unicode_identifier_type2_va, PL_FA_VARARGS
    ),
    PL_extension("unicode_skeleton", 2, pl_unicode_skeleton2_va, PL_FA_VARARGS),
    PL_extension("unicode_confusable", 2, pl_unicode_confusable2_va, PL_FA_VARARGS),
    PL_extension("unicode_confusable", 3, pl_unicode_confusable3_va, PL_FA_VARARGS),
    PL_extension(
        "unicode_resolved_scripts", 2, pl_unicode_resolved_scripts2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "unicode_restriction_level", 2, pl_unicode_restriction_level2_va, PL_FA_VARARGS
    )
)

# PORT: unicode_security4pl.c install_unicode_security4pl
# DIVERGES: (2), (3); the script ids and the tables are constants.
"Register the predicates of unicode_security4pl.c in the module `m`."
function install_unicode_security4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(unicode_security4pl_extension)
        bindForeign!(
            gd,
            ld,
            m,
            e.predicate_name,
            e.arity,
            _EXT_UNICODE_SECURITY4PL_FIRST + k,
            e.flags
        )
    end
    return nothing
end
