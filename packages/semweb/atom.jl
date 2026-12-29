# UPSTREAM: swipl-devel packages/semweb/atom.c @ 7b58a7354258
# UPSTREAM: swipl-devel packages/semweb/atom.h @ 7b58a7354258
# CLASS: code
# COPYRIGHT: Copyright (c)  2006-2016, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13RDF2: comparing, hashing and matching the text of atoms without case and accents, and matching language tags.
#
# The differences from upstream, cited by number below:
# (1) an atom is its word, as the database stores it; C's 0 for "no atom" is `word(0)`.
# (2) C ends a text by a zero character, which it reads. Here a read at or past the length answers 0.
# (3) C's pointers into a text are offsets from 0.
# (4) `lang_choice` and `lang_state` (atom.c) are local variables of atom_lang_matches.
# (5) atom.h's COMPACT ids do not exist: `atom_id` is the word, so `id_atom`, which makes the atom of an id, has no code (`ID_ATOM` is the word).

# PORT: atom.h MAX_LIKE_CHOICES
const MAX_LIKE_CHOICES = 100                # max *'s in like pattern
# PORT: atom.h STR_MATCH_CASE
const STR_MATCH_CASE = 0x0                  # Default: perfect match
const STR_MATCH_PLAIN = 0x1                 # Same, also match qualifier
const STR_MATCH_ICASE = 0x2                 # case-insensitive
const STR_MATCH_SUBSTRING = 0x3             # substring
const STR_MATCH_WORD = 0x4                  # whole word
const STR_MATCH_PREFIX = 0x5                # prefix
const STR_MATCH_LIKE = 0x6                  # SeRQL *like* match
const STR_MATCH_LT = 0x7                    #  <
const STR_MATCH_LE = 0x8                    # =<
const STR_MATCH_EQ = 0x9                    # ==
const STR_MATCH_GE = 0xa                    # >=
const STR_MATCH_GT = 0xb                    # >
const STR_MATCH_BETWEEN = 0xc               # X .. Y; MAX: 0xf (4 bits in triple)

# PORT: atom.h text as rdf_text
# DIVERGES: C's `a` (ISO Latin-1) and `w` (wide) are one byte vector, the atom's own, and a flag; `length` counts characters.
"The text of an atom (atom.h)."
struct rdf_text
    bytes::Vector{UInt8}
    wide::Bool
    length::Int
end

# PORT: atom.h atom_info as rdf_atom_info
"An atom and its text once it has been asked for (atom.h)."
mutable struct rdf_atom_info
    handle::word
    text::rdf_text
    resolved::Bool
    rc::Bool                                # TRUE if text atom
end

# ORIGINAL: C's `atom_info info = {0}; info.handle = a`.
"The information of the atom `handle`, its text not asked for yet."
rdf_atom_info(handle::word) =
    rdf_atom_info(handle, rdf_text(UInt8[], false, 0), false, false)

# PORT: atom.c fetch_atom_text
# DIVERGES: returns the text, where C fills `*txt`. C answers false for an atom without text; PL_atom_nchars gives the bytes of
# a blob too, so that does not happen (the `nothing` C's callers test for is not made).
"The text of the atom `atom` (atom.c)."
function fetch_atom_text(ld::PL_local_data, atom::word)::rdf_text
    x = atomValue(ld.atoms, atom)
    if x.type === ucs_atom                                      # PL_atom_wchars(atom, &txt->length)
        return rdf_text(x.name, true, x.length ÷ sizeof(UInt32))
    end
    return rdf_text(x.name, false, x.length)                    # PL_atom_nchars(atom, &txt->length)
end

# PORT: atom.c fetch as rdf_fetch
# DIVERGES: (2).
"The character of `txt` at offset `i` (atom.c)."
function rdf_fetch(txt::rdf_text, i::Int)::UInt32
    i < txt.length || return UInt32(0)
    txt.wide || return UInt32(txt.bytes[i + 1])
    j = 4i
    b = txt.bytes
    return UInt32(b[j + 1]) | UInt32(b[j + 2]) << 8 | UInt32(b[j + 3]) << 16 |
           UInt32(b[j + 4]) << 24
end

# PORT: atom.c fill_atom_info
"Look up the text of `info` if that was not done yet; whether it has one (atom.c)."
function fill_atom_info(ld::PL_local_data, info::rdf_atom_info)::Bool
    if !info.resolved
        info.resolved = true
        info.text = fetch_atom_text(ld, info.handle)
        info.rc = true
    end
    return info.rc
end

# ORIGINAL: the common body of cmpA and cmpW, on the two sort points.
"The difference of two sort points without the variant, and `dl2`, or that of the variants if `dl2` is 0."
function _cmp_points(k1::Int, k2::Int, dl2::Int)::Tuple{Int, Int}
    d = (k1 >> 8) - (k2 >> 8)
    if d == 0 && dl2 == 0
        dl2 = (k1 & 0xff) - (k2 & 0xff)
    end
    return (d, dl2)
end

# PORT: atom.c cmpA
# DIVERGES: returns `(d, dl2)`, where C writes `*dl2`.
"Compare two ISO Latin-1 characters without case and accents (atom.c)."
function cmpA(c1::UInt32, c2::UInt32, dl2::Int)::Tuple{Int, Int}
    c1 == c2 && return (0, dl2)
    return _cmp_points(Int(sort_pointA(c1)), Int(sort_pointA(c2)), dl2)
end

# PORT: atom.c cmpW
# DIVERGES: as cmpA.
"Compare two characters without case and accents (atom.c)."
function cmpW(c1::UInt32, c2::UInt32, dl2::Int)::Tuple{Int, Int}
    c1 == c2 && return (0, dl2)
    return _cmp_points(Int(sort_point(c1)), Int(sort_point(c2)), dl2)
end

# PORT: atom.c cmp_atom_info
# DIVERGES: C's loop for two wide texts is its loop for mixed ones, so it is one here.
"""
Compare the atom of `info` with `a2`: by the letters, then by case and accents, then by the handles; negative, 0 or
positive (atom.c).
"""
function cmp_atom_info(ld::PL_local_data, info::rdf_atom_info, a2::word)::Int
    info.handle == a2 && return 0
    fill_atom_info(ld, info)
    t1 = info.text
    t2 = fetch_atom_text(ld, a2)
    dl2 = 0
    i = 0
    if !t1.wide && !t2.wide                                     # if ( info->text.a && t2.a )
        while true
            c1 = rdf_fetch(t1, i)
            d, dl2 = cmpA(c1, rdf_fetch(t2, i), dl2)
            d == 0 || return d
            c1 == 0 && break                                    # goto eq
            i += 1
        end
    else
        n = min(t1.length, t2.length)
        while true
            if i == n
                t1.length == t2.length && break                 # goto eq
                return t1.length < t2.length ? -1 : 1
            end
            d, dl2 = cmpW(rdf_fetch(t1, i), rdf_fetch(t2, i), dl2)
            d == 0 || return d
            i += 1
        end
    end
    dl2 == 0 || return dl2                                      # eq:
    return info.handle < a2 ? -1 : 1                            # cmphandles: == already covered
end

# PORT: atom.c cmp_atoms
"Compare the atoms `a1` and `a2`, as `cmp_atom_info` (atom.c)."
function cmp_atoms(ld::PL_local_data, a1::word, a2::word)::Int
    a1 == a2 && return 0
    return cmp_atom_info(ld, rdf_atom_info(a1), a2)
end

# PORT: atom.c string_hashA
"The hash of the letters of the ISO Latin-1 text `t`, 256 at a time (atom.c)."
function string_hashA(t::rdf_text)::UInt32
    hash = UInt32(0)
    buf = Vector{UInt8}(undef, 256)
    at = 0
    len = t.length
    while len > 0
        cp = min(len, 256)
        for o in 1:cp
            buf[o] = (sort_pointA(rdf_fetch(t, at)) >> 8) % UInt8
            at += 1
        end
        hash ⊻= rdf_murmer_hash(buf, cp, MURMUR_SEED)
        len -= cp
    end
    return hash
end

# PORT: atom.c string_hashW
"The hash of the letters of the wide text `t`, 256 at a time, as 16-bit numbers (atom.c)."
function string_hashW(t::rdf_text)::UInt32
    hash = UInt32(0)
    buf = Vector{UInt8}(undef, 512)                             # unsigned short buf[256]
    at = 0
    len = t.length
    while len > 0
        cp = min(len, 256)
        for o in 1:cp
            k = sort_point(rdf_fetch(t, at)) >> 8
            buf[2o - 1] = k % UInt8
            buf[2o] = (k >> 8) % UInt8
            at += 1
        end
        hash ⊻= rdf_murmer_hash(buf, 2cp, MURMUR_SEED)
        len -= cp
    end
    return hash
end

# PORT: atom.c atom_hash_case
"The hash of the atom `a`, the same for atoms that differ in case and accents only (atom.c)."
function atom_hash_case(ld::PL_local_data, a::word)::UInt32
    t = fetch_atom_text(ld, a)
    return t.wide ? string_hashW(t) : string_hashA(t)
end

# PORT: atom.c first_atom
"""
The atom that sorts first of those equal to `a` without case and accents, for a prefix search; under `STR_MATCH_LIKE` of
the text before the first `*`, and 0 if that is empty. The caller holds a reference on the atom (atom.c).
"""
function first_atom(ld::PL_local_data{T}, a::word, match::UInt8)::word where {T}
    t = fetch_atom_text(ld, a)
    len = t.length
    out = Vector{UInt32}(undef, len)
    i = 0
    while i < len
        c = rdf_fetch(t, i)
        if c == UInt32('*') && match == STR_MATCH_LIKE
            i == 0 && return word(0)                            # like '*...'
            len = i                                             # only up to the first *
            break
        end
        out[i + 1] = sort_point(c) >> 8
        i += 1
    end
    r = PL_new_atom_wchars(ld, len, out)
    r === nothing && return word(0)
    first = _atom_word!(ld, r)
    PL_register_atom(ld.atoms, first, ld)                       # PL_new_atom_wchars' reference; free_search_state gives it up
    return first
end

# ORIGINAL: the C library's `iswalnum`.
"Whether the character `c` is a letter or a digit in the locale of the process."
_rdf_iswalnum(c::UInt32)::Bool = ccall(:iswalnum, Cint, (Cuint,), c) != 0

# PORT: atom.c nextwordA
# DIVERGES: (2), (3).
"The offset of the next word of `s` after offset `i` (atom.c)."
function nextwordA(s::rdf_text, i::Int)::Int
    while rdf_fetch(s, i) != 0 && _rdf_iswalnum(rdf_fetch(s, i))
        i += 1
    end
    while rdf_fetch(s, i) != 0 && !_rdf_iswalnum(rdf_fetch(s, i))
        i += 1
    end
    return i
end

# PORT: atom.c cmp_pointA
"The letter of the ISO Latin-1 character of `t` at offset `i`, without case and accents (atom.c)."
cmp_pointA(t::rdf_text, i::Int)::UInt32 = sort_pointA(rdf_fetch(t, i)) >> 8

# ORIGINAL: the loop `for( ; *l && *f; l++, f++ )` that four cases of matchA share.
"The offset in `f` where it ends or first differs from `l` read from offset `il`, and the offset in `l` there."
function _match_runA(f::rdf_text, l::rdf_text, il::Int)::Tuple{Int, Int}
    i = 0
    while rdf_fetch(l, il) != 0 && rdf_fetch(f, i) != 0 &&
          cmp_pointA(l, il) == cmp_pointA(f, i)
        il += 1
        i += 1
    end
    return (i, il)
end

# PORT: atom.c matchA
# DIVERGES: (2), (3); the `like` case is the function _match_like, whose two copies in C differ in how they see the end.
"Whether the ISO Latin-1 text `l` matches `f` in the way `how`, without case and accents (atom.c)."
function matchA(ld::PL_local_data, how::UInt8, f::rdf_text, l::rdf_text)::Bool
    if how == STR_MATCH_ICASE
        i, il = _match_runA(f, l, 0)
        return rdf_fetch(l, il) == 0 && rdf_fetch(f, i) == 0
    elseif how == STR_MATCH_PREFIX
        i, _ = _match_runA(f, l, 0)
        return rdf_fetch(f, i) == 0
    elseif how == STR_MATCH_SUBSTRING                           # use Boyle-More!
        h = 0
        while rdf_fetch(l, h) != 0
            i, _ = _match_runA(f, l, h)
            rdf_fetch(f, i) == 0 && return true
            h += 1
        end
        return false
    elseif how == STR_MATCH_WORD
        h = 0
        while rdf_fetch(l, h) != 0
            i, il = _match_runA(f, l, h)
            if rdf_fetch(f, i) == 0
                (rdf_fetch(l, il) == 0 || !_rdf_iswalnum(rdf_fetch(l, il))) && return true
            end
            rdf_fetch(l, il) == 0 && return false
            h = nextwordA(l, h)
        end
        return false
    elseif how == STR_MATCH_LIKE
        return _match_like(ld, f, _zlen(f), l, _zlen(l))
    end
    return throw(ArgumentError("matchA: how = $how"))           # assert(0)
end

# ORIGINAL: C's `strlen` on an ISO Latin-1 text, (2).
"The number of characters of `t` before its first zero."
function _zlen(t::rdf_text)::Int
    n = 0
    while n < t.length && t.bytes[n + 1] != 0
        n += 1
    end
    return n
end

# ORIGINAL: the `STR_MATCH_LIKE` case of matchA and match_text (atom.c), SeRQL like: * --> wildcart. `search_like` and
# `retry_like` are C's labels.
"Whether the first `ll` characters of `l` match the pattern of the first `fl` of `f`."
function _match_like(ld::PL_local_data, f::rdf_text, fl::Int, l::rdf_text, ll::Int)::Bool
    chps = Tuple{Int, Int}[]                                    # chp chps[MAX_LIKE_CHOICES]: (ip, il)
    ip = 0
    il = 0
    @label next
    if il < ll && ip < fl
        if rdf_fetch(f, ip) != UInt32('*')
            cmp_point(l, il) == cmp_point(f, ip) || @goto retry_like
            ip += 1
            il += 1
            @goto next
        end
        ip += 1
        ip == fl && return true                                 # foo*
        @goto search_like
    end
    if il == ll && (ip == fl || (rdf_fetch(f, ip) == UInt32('*') && ip + 1 == fl))
        return true
    end
    @label retry_like
    isempty(chps) && return false
    ip, il = pop!(chps)
    @label search_like
    while il < ll && cmp_point(l, il) != cmp_point(f, ip)
        il += 1
    end
    il < ll || @goto retry_like
    if length(chps) >= MAX_LIKE_CHOICES
        Sdprintf(
            Serror(ld)::IOSTREAM,
            "rdf_db: too many * in `like' expression (>%d)",
            MAX_LIKE_CHOICES
        )
        return false
    end
    push!(chps, (ip, il + 1))
    ip += 1                                                     # continue
    il += 1
    @goto next
end

# PORT: atom.c nextword
# DIVERGES: (3).
"The offset of the next word of `txt` after offset `i` (atom.c)."
function nextword(txt::rdf_text, i::Int)::Int
    while i < txt.length && _rdf_iswalnum(rdf_fetch(txt, i))
        i += 1
    end
    while i < txt.length && !_rdf_iswalnum(rdf_fetch(txt, i))
        i += 1
    end
    return i
end

# PORT: atom.c cmp_point
"The letter of the character of `t` at offset `i`, without case and accents (atom.c)."
cmp_point(t::rdf_text, i::Int)::UInt32 = sort_point(rdf_fetch(t, i)) >> 8

# PORT: atom.c match_atoms
"Whether the text of the atom `label` matches that of `search` in the way `how` (atom.c)."
function match_atoms(ld::PL_local_data, how::UInt8, search::word, label::word)::Bool
    l = fetch_atom_text(ld, label)
    f = fetch_atom_text(ld, search)
    return match_text(ld, how, f, l)
end

# ORIGINAL: the loop `for(i=0; i<f->length; i++)` that four cases of match_text share.
"Whether `l` from offset `s` starts with `f`; C has tested that it is long enough."
function _match_run(f::rdf_text, l::rdf_text, s::Int)::Bool
    for i in 0:(f.length - 1)
        cmp_point(l, i + s) == cmp_point(f, i) || return false
    end
    return true
end

# PORT: atom.c match_text
"Whether the text `l` matches `f` in the way `how`, without case and accents (atom.c)."
function match_text(ld::PL_local_data, how::UInt8, f::rdf_text, l::rdf_text)::Bool
    f.length == 0 && return true
    !f.wide && !l.wide && return matchA(ld, how, f, l)
    if how == STR_MATCH_ICASE
        return l.length == f.length && _match_run(f, l, 0)
    elseif how == STR_MATCH_PREFIX
        return f.length <= l.length && _match_run(f, l, 0)
    elseif how == STR_MATCH_SUBSTRING                           # use Boyle-More!
        for s in 0:(l.length - f.length)
            _match_run(f, l, s) && return true
        end
        return false
    elseif how == STR_MATCH_WORD
        s = 0
        while s + f.length <= l.length
            if _match_run(f, l, s)
                e = f.length + s
                (e == l.length || !_rdf_iswalnum(rdf_fetch(l, e))) && return true
            end
            s = nextword(l, s)
        end
        return false
    elseif how == STR_MATCH_LIKE
        return _match_like(ld, f, f.length, l, l.length)
    end
    return throw(ArgumentError("match_text: how = $how"))       # assert(0)
end

# PORT: atom.c MAX_CHOICES
const MAX_CHOICES = 10                      # Max number of stars

# PORT: atom.c create_chp
# DIVERGES: (4); takes the choice vector and the positions of the C's `lang_state`.
"""
Leave a choice point for the `*` at `ip`; false when there are already `MAX_CHOICES`
(atom.c).
"""
function create_chp(choices::Vector{Tuple{Int, Int}}, il::Int, ip::Int)::Bool
    length(choices) < MAX_CHOICES || return false
    push!(choices, (il, ip + 2))                            # patp: points after *-
    return true
end

# PORT: atom.c next_choice as _lang_next_choice
# (4): `choices` holds `(langp, patp)` pairs.
"Take the last choice on to the next `-` of `l`: the new `(il, ip)`, or `nothing` when no choice has one."
function _lang_next_choice(
    choices::Vector{Tuple{Int, Int}}, l::rdf_text
)::Union{Nothing, Tuple{Int, Int}}
    while !isempty(choices)
        il, patp = choices[end]                                 # langp: points after -
        while il < l.length
            if rdf_fetch(l, il) == UInt32('-')
                choices[end] = (il + 1, patp)
                return (il + 1, patp)
            end
            il += 1
        end
        pop!(choices)
    end
    return nothing
end

# PORT: atom.c atom_lang_matches
# DIVERGES: (2), (4). A position past the end of the language answers false: there is no character to go on with.
"Whether the language tag `lang` matches `pattern`, in which `*` stands for any part (atom.c)."
function atom_lang_matches(ld::PL_local_data{T}, lang::word, pattern::word)::Bool where {T}
    lang == pattern && return true                              # exact match
    l = fetch_atom_text(ld, lang)
    p = fetch_atom_text(ld, pattern)
    lang == _atom_word!(ld, mk_sym(T, Symbol(""))) && return false      # no language
    pattern == _atom_word!(ld, mk_sym(T, :*)) && return true    # Everything matches "*"
    choices = Tuple{Int, Int}[]
    il = 0
    ip = 0
    while true
        ip == p.length && return true
        il > l.length && return false
        if il == l.length
            rdf_fetch(p, ip) == UInt32('*') && return true
            next = _lang_next_choice(choices, l)
            next === nothing && return false
            il, ip = next
        end
        cl = rdf_fetch(l, il)
        cp = rdf_fetch(p, ip)
        if cl != cp && sort_point(cl) >> 8 != sort_point(cp) >> 8
            if cp == UInt32('*')
                ip + 1 == p.length && return true
                if (ip == 0 || rdf_fetch(p, ip - 1) == UInt32('-')) &&
                    rdf_fetch(p, ip + 1) == UInt32('-')
                    create_chp(choices, il, ip) || return false
                end
            end
            next = _lang_next_choice(choices, l)
            next === nothing && return false
            il, ip = next
        end
        ip += 1
        il += 1
    end
end
