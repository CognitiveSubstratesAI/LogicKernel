# UPSTREAM: swipl-devel src/pl-termhash.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-termhash.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2010-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# COPYRIGHT: Copyright (c) 2002, Dr Brian Gladman, Worcester, UK.   All rights reserved.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-termhash.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# TERM HASHING — SWI-Prolog's `term_hash/2`, `variant_sha1/2` and `variant_hash/2`:
#   * term_hash: a 32-bit MurmurHash of a GROUND term, the same for identical (`==`) terms; no hash
#     for a term with variables.
#   * variant_sha1 / variant_hash: a digest of a term's VARIANT CLASS, the same for `=@=` terms —
#     the term is serialised in pre-order (src/pl-termwalk.jl) with each variable replaced by the
#     number of its first occurrence, and the bytes go through SHA-1 (Gladman's byte-oriented
#     implementation, ported below) or an incremental MurmurHash masked to 24 bits.
#
# DIVERGES (file-wide):
#   1. ATOMIC DATA is swipl's: an atom contributes its name's 32-bit MurmurHash (term_hash) or its length, name bytes
#      and type name (variant digests); a number or string contributes its bytes as swipl lays them out (an integer
#      from TH_MININLINEINT to TH_MAXINLINEINT as one int64, any other integer and a rational as GMP words, a float as
#      its double, a string as Latin-1 or, when a code exceeds 0xff, UTF-8 in term_hash and UCS-4 in a variant digest),
#      so the VALUES equal swipl's (the pins of test/core_lang/test_term_hash_pred_swipl.jl). The terms whose bytes the
#      term interface does not give keep the term TYPE's own keys (src/term_interface.jl): a BLOB atom contributes
#      its `sym_hash` (a variant digest: its 8 bytes as the name bytes, then the blob type's name), and a grounded
#      value of kind NUM_OTHER its `gnd_key` (a constant when it has none); for those the digest differs between the
#      term implementations (a blob's key is the term type's own; no row of test_bootpred3_swipl.jl reads one), and "the same
#      digest IFF variant" holds in one direction there: variants => the same digest. Assumes, as every key function
#      does, that identical grounded values have the same `gnd_key`. The variant hash of a trie blob is identity-based in the
#      kernel; lazy monotonic body re-run counts can differ from swipl 10.1.20 (kernel 22, swipl 30 in FIND/fn04 of
#      test/core_lang/test_tabling_tb7rows_swipl.jl: a named consequence of this divergence, audit D-0894).
#   1b. POINTER INTEGERS (TAG1, docs/tag1_design.md Q1(a), deferred). Upstream's `number_hash_data` and term_hash take `isTaggedInt(w)` and
#      hash `valInt(w)` (pl-termhash.c af9e2e7e:138-139, 221-224), so a pointer integer hashes as the plain integer of its value; no kernel
#      term is a pointer integer, so the value path is the same function. DIVERGES (named): the hashes
#      stay those of the pin 10.1.20 while the cells have the layout of af9e2e7e (8 mask bits), until the pin moves. The variant digest
#      of a variable hashes the word `(i << 7) | 1 << 5`, the marked cell of 10.1.20's layout, and an integer is hashed as an int64 in
#      10.1.20's inline range, +-2^56 (`TH_MININLINEINT`, `TH_MAXINLINEINT`): both are written as literals here because they no longer
#      follow from the cell constants. af9e2e7e hashes the number `i` alone (`HASH_VAR`) and numbers by value (7ee122f5): the pin move
#      ports that. evidence/TAG1M/termhash_pins.tsv has the rows that differ.
#      The state (`state.vars`, the bytes) is the call's own: a second thread computing a digest has
#      its own, and the numbers `i` are the call's counter, not a cell that GC could move.
#   2. HEADS. A compound whose first child is not a symbol has the functor `$expr/n` (Q2,
#      src/pl-ressymbol.jl), every child an argument: term_hash hashes its name as 0, and
#      variant_sha1 writes `C` and the child count where upstream writes `T`, name and arity (see
#      `_comp_shape`).
#   3. FINITE TREES. The registrations export their argument from its cells first (`export_cells`): an attributed
#      variable is then a plain variable (term_hash/2 leaves A2 unbound for it, variant_hash/2 numbers it, and
#      variant_sha1/2 raises `type_error(free_of_attvar, T)` after a `TV_ATTVAR` scan, as upstream's E_ATTVAR). A CYCLIC
#      argument of variant_hash/2 and variant_sha1/2 is hashed as upstream does, through its canonical form
#      (`_variant_arg`: `term_canonical_form` of pl-bisim.c, prefix `C`, `hash_prefix`); a cyclic argument of term_hash/2
#      and term_hash/4 is walked on the cells as upstream does (`termHashValue_cells`, `termHashValue4_cells`). The
#      walks of an ACYCLIC term see finite trees: no `in_cycle`, no reuse of a shared subterm's hash (a finite shared
#      subterm rehashes to the same value), no `E_CYCLE`/`E_RESOURCE`. Variables are numbered in
#      a map where upstream overwrites their cells and restores them afterwards.
#   4. BYTE ORDER. A word goes into the digest as its little-endian bytes — what upstream hashes
#      on the machines it runs on — on every host.

# ── term_hash/2 ─────────────────────────────────────────────────────────────────────────────────
# PORT: pl-termhash.c th_data
# DIVERGES: no `in_cycle` (the value path sees finite trees, file header 3; the cell walk's node is `th_cell_data`); the
# functor is `(off, arity)` from `_comp_shape`.
"A compound being hashed (pl-termhash.c `th_data`)."
mutable struct th_data{T}
    parent_offset::Int      # my parent: its index in the buffer; 0 for none (upstream (size_t)-1)
    term::T                 # term being processed
    off::Int                # child index of its argument 0
    arity::Int              # its number of arguments
    hash::UInt32            # hash collected so far
    arg::Int                # current argument (0-based)
end

# ── atomic data as swipl lays it out ────────────────────────────────────────────────────────────
# The helpers below read the bytes pl-termhash.c hashes through the term interface (src/term_interface.jl).
"Whether every code point of `s` is at most `0xff`: an ISO Latin-1 text (pl-text.c `PL_chars_t` ENC_ISO_LATIN_1)."
_text_is_latin1(s::AbstractString)::Bool = all(c -> UInt32(c) <= 0xff, s)

"Append the `n` low bytes of `x` to `b`, little-endian (what upstream hashes on the machines it runs on)."
function _push_le!(b::Vector{UInt8}, x::Unsigned, n::Int)::Nothing
    for j in 0:(n - 1)
        push!(b, (x >> (8 * j)) % UInt8)
    end
    return nothing
end

"""
The bytes swipl stores and hashes for the text `s`: its ISO Latin-1 bytes, or UCS-4 little-endian
(4 bytes a code) when a code exceeds `0xff`; and whether the text is wide.
"""
function _atom_text_bytes(s::AbstractString)::Tuple{Vector{UInt8}, Bool}
    wide = !_text_is_latin1(s)
    b = UInt8[]
    for c in s
        if wide
            _push_le!(b, UInt32(c), 4)
        else
            push!(b, UInt8(UInt32(c)))
        end
    end
    return (b, wide)
end

# ── allocation-free text hashing (the streaming form of `MurmurHashAligned2` over swipl's byte layout) ──
"""
The state of a MurmurHash2 fed one byte at a time: the running hash, the partial word `k` and the number
of bytes `nb` (0..3) it holds. isbits, so a hash over a text allocates nothing.
"""
struct _MurmurStream
    h::UInt32
    k::UInt32
    nb::Int
end

"Feed the byte `b` to `s` (the body of `MurmurHashAligned2`'s loop, one byte at a time)."
@inline function _murmur_feed(s::_MurmurStream, b::UInt32)::_MurmurStream
    m = 0x5bd1e995
    k = s.k | (b << (8 * s.nb))
    nb = s.nb + 1
    if nb == 4
        k *= m                                  # MIX(h,k,m)
        k ⊻= k >> 24
        k *= m
        return _MurmurStream((s.h * m) ⊻ k, 0x00000000, 0)
    end
    return _MurmurStream(s.h, k, nb)
end

"The hash `MurmurHashAligned2` ends with: the tail bytes (`1 <= nb <= 3`) folded in, then the final mixing."
@inline function _murmur_finish(s::_MurmurStream)::UInt32
    m = 0x5bd1e995
    h = s.h
    if s.nb >= 1
        h ⊻= s.k
        h *= m
    end
    h ⊻= h >> 13
    h *= m
    h ⊻= h >> 15
    return h
end

"""
Byte `i` (1-based) of the `n` bytes at `p`, `0x00` past the end: the one raw memory read of the text hashes, bounded by
`n`, which the callers take from the text's own length (a `String`'s `ncodeunits`, a Symbol name's `strlen`).
"""
@inline _byte_at(p::Ptr{UInt8}, n::Int, i::Int)::UInt32 =
    i >= 1 && i <= n ? UInt32(unsafe_load(p, i)) : 0x00000000

"Decode the UTF-8 sequence of the `n` bytes at `p` that starts at byte `i` (1-based): the code point and the next index."
@inline function _utf8_next(p::Ptr{UInt8}, n::Int, i::Int)::Tuple{UInt32, Int}
    b0 = _byte_at(p, n, i)
    b0 < 0x80 && return (b0, i + 1)
    b1 = _byte_at(p, n, i + 1) & 0x3f
    b0 < 0xe0 && return (((b0 & 0x1f) << 6) | b1, i + 2)
    b2 = _byte_at(p, n, i + 2) & 0x3f
    b0 < 0xf0 && return (((b0 & 0x0f) << 12) | (b1 << 6) | b2, i + 3)
    b3 = _byte_at(p, n, i + 3) & 0x3f
    return (((b0 & 0x07) << 18) | (b1 << 12) | (b2 << 6) | b3, i + 4)
end

"""
The MurmurHash2 from `seed` of the bytes swipl stores for the text of `n` UTF-8 bytes at `p`: its ISO Latin-1
bytes, or UCS-4 little-endian (4 bytes a code) when a code exceeds `0xff` (what `_atom_text_bytes` returns),
without building them: the length first, then the bytes streamed.
"""
function _text_murmur(p::Ptr{UInt8}, n::Int, seed::UInt32)::UInt32
    i = 1
    count = 0
    wide = false
    while i <= n
        c, i = _utf8_next(p, n, i)
        count += 1
        wide |= c > 0xff
    end
    s = _MurmurStream(seed ⊻ ((wide ? 4 * count : count) % UInt32), 0x00000000, 0)
    i = 1
    while i <= n
        c, i = _utf8_next(p, n, i)
        s = _murmur_feed(s, wide ? c & 0xff : c)
        if wide
            s = _murmur_feed(s, (c >> 8) & 0xff)
            s = _murmur_feed(s, (c >> 16) & 0xff)
            s = _murmur_feed(s, c >> 24)
        end
    end
    return _murmur_finish(s)
end

"The MurmurHash2 from `seed` of the `n` bytes at `p`, as they are (`MurmurHashAligned2` of a byte buffer, streamed)."
function _bytes_murmur(p::Ptr{UInt8}, n::Int, seed::UInt32)::UInt32
    s = _MurmurStream(seed ⊻ (n % UInt32), 0x00000000, 0)
    for i in 1:n
        s = _murmur_feed(s, _byte_at(p, n, i))
    end
    return _murmur_finish(s)
end

"""
The MurmurHash2 from `seed` of the text bytes swipl stores (`_atom_text_bytes`) for the atom `p`, built without
the bytes: the reference type reads the interned name in place (`sym_text` builds a `String`, as `sym_first_byte`
documents), every other type through `sym_text`. A name that escapes the character 0 takes the `sym_text` path.
"""
function _sym_text_murmur(p, seed::UInt32)::UInt32
    if p isa Term
        s = p.name
        GC.@preserve s begin
            q = Base.unsafe_convert(Ptr{UInt8}, s)
            n = Int(ccall(:strlen, Csize_t, (Ptr{UInt8},), q))
            # a name holding the byte C0 escapes the character 0 (NUL-ATOM-1): hash the decoded text, below
            ccall(:memchr, Ptr{UInt8}, (Ptr{UInt8}, Cint, Csize_t), q, 0xc0, n) == C_NULL &&
                return _text_murmur(q, n, seed)
        end
    end
    t = sym_text(p)
    return GC.@preserve t _text_murmur(pointer(t), ncodeunits(t), seed)
end

"""
The MurmurHash2 from `hval` of the bytes term_hash hashes for the string `s` (`_string_hash_bytes`): its Latin-1
bytes streamed, or its UTF-8 code units when a code exceeds `0xff`.
"""
function _string_murmur(s::String, hval::UInt32)::UInt32
    GC.@preserve s begin
        _text_is_latin1(s) || return _bytes_murmur(pointer(s), ncodeunits(s), hval)
        return _text_murmur(pointer(s), ncodeunits(s), hval)
    end
end

"""
An atom's `hash_value` (pl-atom.c): the MurmurHash of its text bytes from `MURMUR_SEED`; a blob atom
contributes the low 32 bits of its `sym_hash`.
"""
function _atom_hash(p)::UInt32
    is_blob(p) && return sym_hash(p) % UInt32
    return _sym_text_murmur(p, MURMUR_SEED)
end

"""
What a variant digest writes after `A` for the atom `p` (pl-termhash.c `variant_sha1`): its name bytes
and its type's name — `text`, `ucs_text` (a wide text) or `reserved_symbol` (`[]`); a blob atom: the 8
bytes of its `sym_hash` and its blob type's name.
"""
function _atom_payload(p)::Tuple{Vector{UInt8}, String}
    if is_blob(p)
        b = UInt8[]
        _push_le!(b, sym_hash(p), 8)
        return (b, string(blob_type(p)))
    end
    b, wide = _atom_text_bytes(sym_text(p))
    return (b, is_reserved_symbol(p) ? "reserved_symbol" : (wide ? "ucs_text" : "text"))
end

"The 64-bit limbs of `|v|`, least significant first (GMP's `mpz_t` limbs)."
function _limbs(v::BigInt)::Vector{UInt64}
    a = abs(v)
    out = UInt64[]
    while !iszero(a)
        push!(out, a % UInt64)
        a >>= 64
    end
    return out
end

"The int64 `i` as an unsigned word (two's complement)."
_signed_word(i::Int)::UInt64 = reinterpret(UInt64, Int64(i))

"The words swipl stores for an integer outside the inline range: `2*s` for the signed limb count `s`, then the limbs."
function _mpz_words(v::BigInt)::Vector{UInt64}
    l = _limbs(v)
    s = v < 0 ? -length(l) : length(l)
    return vcat(UInt64[_signed_word(2 * s)], l)
end

"The words swipl stores for a rational: `(2*sn)|1` and `(2*sd)|1` for the signed numerator and the denominator's limb counts, then both limb lists."
function _mpq_words(q::Rational{BigInt})::Vector{UInt64}
    ln = _limbs(numerator(q))
    ld = _limbs(denominator(q))
    sn = numerator(q) < 0 ? -length(ln) : length(ln)
    return vcat(
        UInt64[_signed_word((2 * sn) | 1), _signed_word((2 * length(ld)) | 1)], ln, ld
    )
end

"The little-endian bytes of the words `w`."
function _words_bytes(w::Vector{UInt64})::Vector{UInt8}
    b = UInt8[]
    for x in w
        _push_le!(b, x, 8)
    end
    return b
end

"""
The data of a string in a variant digest (pl-termhash.c `variant_sha1`, a `TAG_STRING` indirect): `B` and the
Latin-1 bytes, or `W`, three zero bytes and the UCS-4 codes, zero-padded to a whole number of words — `(len+8)÷8` of
them, `len` the bytes before the padding, so there is always at least one zero byte.
"""
function _string_data(s::AbstractString)::Vector{UInt8}
    if _text_is_latin1(s)
        b = UInt8[0x42]
        for c in s
            push!(b, UInt8(UInt32(c)))
        end
    else
        b = UInt8[0x57, 0x00, 0x00, 0x00]
        for c in s
            _push_le!(b, UInt32(c), 4)
        end
    end
    lw = (length(b) + 8) ÷ 8
    append!(b, zeros(UInt8, lw * 8 - length(b)))
    return b
end

"The bytes term_hash hashes for a string: its Latin-1 bytes, or UTF-8 when a code exceeds `0xff` (pl-termhash.c `primitiveHashValue`)."
function _string_hash_bytes(s::AbstractString)::Vector{UInt8}
    if _text_is_latin1(s)
        return UInt8[UInt8(UInt32(c)) for c in s]
    end
    return Vector{UInt8}(codeunits(s))
end

"The tag `I` and the GMP words swipl hashes for an integer outside the inline range (`nk` NUM_INTEGER) or a rational."
function _gnd_big_data(p, nk::NumKind)::Tuple{Char, Vector{UInt8}}
    nk === NUM_RATIONAL && return ('I', _words_bytes(_mpq_words(rational_value(p))))
    return ('I', _words_bytes(_mpz_words(bigint_value(p))))
end

# DIVERGES: 10.1.20's `isInlineInt` range (7 mask bits), a literal until the pin moves (file header 1b).
"The smallest integer term_hash and the variant digest hash as an int64."
const TH_MININLINEINT = -(Int64(1) << 56)
"The largest integer term_hash and the variant digest hash as an int64."
const TH_MAXINLINEINT = (Int64(1) << 56) - 1

"""
The tag and bytes swipl hashes for the grounded value `p`: `i` and the int64 for an integer from `TH_MININLINEINT`
to `TH_MAXINLINEINT`, `I` and GMP words for any other integer and for a rational, `F` and the double, `S` and the
string's data — the variant form (`_string_data`) when `variant`, else term_hash's (`_string_hash_bytes`). `nothing`
for a value of kind NUM_OTHER (the term type's `gnd_key` stands for it).
"""
function _gnd_data(p, variant::Bool)::Union{Nothing, Tuple{Char, Vector{UInt8}}}
    nk = number_kind(p)
    if nk === NUM_INTEGER
        if integer_is_int64(p)
            v = int64_value(p)
            if TH_MININLINEINT <= v <= TH_MAXINLINEINT
                b = UInt8[]
                _push_le!(b, reinterpret(UInt64, v), 8)
                return ('i', b)
            end
        end
        return _gnd_big_data(p, nk)
    elseif nk === NUM_RATIONAL
        return _gnd_big_data(p, nk)
    elseif nk === NUM_FLOAT
        b = UInt8[]
        _push_le!(b, reinterpret(UInt64, float_value(p)), 8)
        return ('F', b)
    elseif nk === NUM_STRING
        s = string_value(p)
        return ('S', variant ? _string_data(s) : _string_hash_bytes(s))
    end
    return nothing
end
# PORT: pl-termhash.c primitiveHashValue
# DIVERGES: a blob atom adds the 4 low bytes of its `sym_hash`, and a grounded value of kind NUM_OTHER the 8
# bytes of its `gnd_key` (0 when it has none): the term interface gives neither's bytes (file header 1).
"""
Fold the atomic term `term` into `hval`; `nothing` for a variable (pl-termhash.c). An atom adds the
4 bytes of its name's hash (`_atom_hash`), a number or string its bytes (`_gnd_data`).
"""
function primitiveHashValue(term, hval::UInt32)::Union{Nothing, UInt32}
    k = kind(term)
    if k === VAR
        return nothing
    elseif k === SYM
        return MurmurHashAligned2((UInt64(_atom_hash(term)),), 4, hval)
    end
    @assert k === GND                       # upstream: default: assert(0)
    # The bytes of `_gnd_data(term, false)` hashed WITHOUT building them (allocation-free): a tagged integer and a
    # float are one word, a string is streamed; the GMP words of a big integer or a rational are built (they allocate).
    nk = number_kind(term)
    if nk === NUM_FLOAT
        return MurmurHashAligned2((reinterpret(UInt64, float_value(term)),), 8, hval)
    elseif nk === NUM_STRING
        return _string_murmur(string_value(term), hval)
    elseif nk === NUM_INTEGER || nk === NUM_RATIONAL
        if nk === NUM_INTEGER && integer_is_int64(term)
            v = int64_value(term)
            if TH_MININLINEINT <= v <= TH_MAXINLINEINT
                return MurmurHashAligned2((reinterpret(UInt64, v),), 8, hval)
            end
        end
        b = _gnd_big_data(term, nk)[2]
        return MurmurHashAligned2(b, length(b), hval)
    end
    g = gnd_key(term)
    return MurmurHashAligned2((g === nothing ? UInt64(0) : g,), 8, hval)
end

# PORT: pl-termhash.c start_term as th_start_term
"""
A node for compound `t` below node `parent`: its hash starts from `MURMUR_SEED` and its name's
hash — `_atom_hash` of a symbol head, 0 for any other head (pl-termhash.c `start_term`).
"""
function th_start_term(t, parent::Int)
    T = term_type(t)
    off, arity = _comp_shape(t)
    hash = MURMUR_SEED
    name = off == 2 ? UInt64(_atom_hash(child(t, 1))) : UInt64(0)
    hash = MurmurHashAligned2((name,), 4, hash)
    return th_data{T}(parent, t, off, arity, hash, 0)
end

# PORT: pl-termhash.c next_arg as th_next_arg
"""
The next argument to hash, or `nothing` when the root is done; a finished node folds its hash into
its parent's, and `workp` moves up to the parent (pl-termhash.c `next_arg`).
"""
function th_next_arg!(
    workp::Base.RefValue{Int}, b::Vector{th_data{T}}
)::Union{Nothing, T} where {T}
    work = b[workp[]]
    while true
        if work.arg < work.arity
            return child(work.term, work.off + work.arg)
        elseif work.parent_offset != 0
            parent = b[work.parent_offset]
            myhash = work.hash
            parent.hash = MurmurHashAligned2((UInt64(myhash),), 4, parent.hash)
            workp[] = work.parent_offset
            work = parent
            work.arg += 1
        else
            return nothing
        end
    end
end

# PORT: pl-termhash.c termHashValue
"The hash of `p`, or `nothing` when it is not ground (pl-termhash.c)."
function termHashValue(p)::Union{Nothing, UInt32}
    if kind(p) !== EXPR
        return primitiveHashValue(p, MURMUR_SEED)
    end
    b = th_data{term_type(p)}[]
    push!(b, th_start_term(p, 0))
    workp = Ref(1)
    while true
        q = th_next_arg!(workp, b)
        q === nothing && break
        work = b[workp[]]
        if kind(q) !== EXPR
            h = primitiveHashValue(q, work.hash)
            if h === nothing
                return nothing                  # rc = false: non-ground
            end
            work.hash = h
            work.arg += 1
        else
            push!(b, th_start_term(q, workp[]))
            workp[] = length(b)
        end
    end
    return b[1].hash
end

# PORT: pl-termhash.c CYCLE_CONST
"The hash a node on a cycle contributes to its parent, in place of its own (pl-termhash.c `CYCLE_CONST`)."
const CYCLE_CONST = UInt32(123456)

# PORT: pl-termhash.c th_data as th_cell_data
# DIVERGES: the walk of a CYCLIC term on the cells (a value cannot hold a cycle): the compound is its functor position
# `q` on the global stack, its arguments the cells `q+1:q+arity` (`arity` is the functor's, `$expr/n` included); `hash`,
# `arg` and `in_cycle` are upstream's. Representation only.
"A compound being hashed on the cells (pl-termhash.c `th_data`, with `in_cycle`)."
mutable struct th_cell_data
    parent_offset::Int      # my parent: its index in the buffer; 0 for none (upstream (size_t)-1)
    q::Int                  # position of the compound's functor cell
    arity::Int              # its number of arguments
    hash::UInt32            # hash collected so far
    arg::Int                # current argument (0-based)
    in_cycle::Bool          # we are part of a cycle
end

# PORT: pl-termhash.c start_term as th_cell_start
"""
A node for the compound whose functor cell is at `q`, below node `parent`: its hash starts from `MURMUR_SEED` and its
name's hash — 0 for the head-less `\$expr/n` (pl-termhash.c `start_term`).
"""
function th_cell_start(ld::PL_local_data{T}, q::Int, parent::Int) where {T}
    fd = ld.gstack[q]
    name = nameFunctor(ld.functors, fd)
    nh = name == ld.atom_dexpr ? UInt64(0) : UInt64(_atom_hash(_atom_value(ld, name)))
    hash = MurmurHashAligned2((nh,), 4, MURMUR_SEED)
    return th_cell_data(parent, q, arityFunctor(ld.functors, fd), hash, 0, false)
end

# PORT: pl-termhash.c next_arg as th_cell_next_arg!
"""
The location of the next argument to hash, or `nothing` when the root is done; a finished node folds its hash (the
constant of a node on a cycle) into its parent's and marks the parent as on a cycle when it is, and `cur` moves up to
the parent (pl-termhash.c `next_arg`, with its `(*)` rule: every parent of a cyclic node is a cycle).
"""
function th_cell_next_arg!(
    nodes::Vector{th_cell_data}, cur::Base.RefValue{Int}
)::Union{Nothing, Int}
    work = nodes[cur[]]
    while true
        if work.arg < work.arity
            return work.q + 1 + work.arg
        elseif work.parent_offset != 0
            parent = nodes[work.parent_offset]
            myhash = work.in_cycle ? CYCLE_CONST : work.hash
            parent.hash = MurmurHashAligned2((UInt64(myhash),), 4, parent.hash)
            work.in_cycle && (parent.in_cycle = true)
            cur[] = work.parent_offset
            work = parent
            work.arg += 1
        else
            return nothing
        end
    end
end

# PORT: pl-termhash.c update_cycle as th_update_cycle!
"""
`here` has met node `start` still being hashed: fold `CYCLE_CONST` into `here`'s hash and mark every node from `here` up
to `start` as on a cycle (pl-termhash.c `update_cycle`).
"""
function th_update_cycle!(nodes::Vector{th_cell_data}, here::Int, start::Int)
    h = nodes[here]
    h.hash = MurmurHashAligned2((UInt64(CYCLE_CONST),), 4, h.hash)
    while true
        nodes[here].in_cycle = true
        here == start && break
        here = nodes[here].parent_offset
    end
    return nothing
end

# PORT: pl-termhash.c termHashValue as termHashValue_cells
# DIVERGES: on the cells of the term at location `loc`, for a CYCLIC term (an acyclic one takes the value path,
# `termHashValue`): a Dict from a compound's functor position to its node's index holds what upstream writes into the
# functor cell (`consInt(nodeID)`), so there is nothing to restore. Representation only.
"""
    termHashValue_cells(ld, loc) -> Union{UInt32, Nothing}

The hash of the (cyclic) term at location `loc`, or `nothing` when it has a variable (pl-termhash.c `termHashValue`):
a compound met again while its arguments are still being hashed makes a cycle (`th_update_cycle!`), one met again after
it is done reuses its hash.
"""
function termHashValue_cells(
    ld::PL_local_data{T}, loc::Int
)::Union{Nothing, UInt32} where {T}
    ex = cell_export{T}()
    d0 = _deref_loc(ld, loc)
    leaf = _export_leaf!(ld, ex, d0)
    leaf === nothing || return primitiveHashValue(leaf, MURMUR_SEED)
    q0 = valPtr(d0[2])
    nodes = th_cell_data[]
    push!(nodes, th_cell_start(ld, q0, 0))
    seen = Dict{Int, Int}(q0 => 1)
    cur = Ref(1)
    while true
        p = th_cell_next_arg!(nodes, cur)
        p === nothing && break
        work = nodes[cur[]]
        da = _deref_loc(ld, p)
        a = _export_leaf!(ld, ex, da)
        if a !== nothing
            h = primitiveHashValue(a, work.hash)
            h === nothing && return nothing                 # rc = false: non-ground
            work.hash = h
            work.arg += 1
        else
            q = valPtr(da[2])
            s = get(seen, q, 0)
            if s == 0
                push!(nodes, th_cell_start(ld, q, cur[]))
                seen[q] = length(nodes)
                cur[] = length(nodes)
            else
                sn = nodes[s]
                if sn.arg < sn.arity
                    th_update_cycle!(nodes, cur[], s)
                else
                    shash = sn.in_cycle ? CYCLE_CONST : sn.hash
                    work.hash = MurmurHashAligned2((UInt64(shash),), 4, work.hash)
                    sn.in_cycle && (work.in_cycle = true)
                end
                work.arg += 1
            end
        end
    end
    return nodes[1].hash
end

# PORT: pl-termhash.c term_hash as pl_term_hash
"""
    pl_term_hash(t) -> Union{UInt32, Nothing}

`term_hash/2`: a hash of the ground term `t`, the same for identical terms; `nothing` when `t` has
a variable (upstream leaves the hash unbound) (pl-termhash.c).
"""
pl_term_hash(t) = termHashValue(t)

# ── SHA-1 (Brian Gladman, byte oriented) ────────────────────────────────────────────────────────
# PORT: pl-termhash.h SHA1_DIGEST_SIZE
"Bytes in a SHA-1 digest (pl-termhash.h)."
const SHA1_DIGEST_SIZE = 20
# PORT: pl-termhash.c SHA1_BLOCK_SIZE
"Bytes in a SHA-1 block (pl-termhash.c)."
const SHA1_BLOCK_SIZE = 64
# PORT: pl-termhash.c SHA1_MASK
"`SHA1_BLOCK_SIZE - 1` (pl-termhash.c)."
const SHA1_MASK = SHA1_BLOCK_SIZE - 1

# PORT: pl-termhash.c sha1_ctx
# DIVERGES: C arrays are Vectors, 1-based: `count[0]` is `count[1]`.
"The SHA-1 context (pl-termhash.c)."
struct sha1_ctx
    count::Vector{UInt32}           # 2: the byte count, low word first
    hash::Vector{UInt32}            # 5
    wbuf::Vector{UInt32}            # 16: the block being filled
end
sha1_ctx() = sha1_ctx(zeros(UInt32, 2), zeros(UInt32, 5), zeros(UInt32, 16))

# PORT: pl-termhash.c rotl32
"Rotate left (pl-termhash.c)."
rotl32(x::UInt32, n::Int)::UInt32 = (x << n) | (x >> (32 - n))
# PORT: pl-termhash.c rotr32
"Rotate right (pl-termhash.c)."
rotr32(x::UInt32, n::Int)::UInt32 = (x >> n) | (x << (32 - n))
# PORT: pl-termhash.c bswap_32
"Reverse the bytes of a word (pl-termhash.c)."
bswap_32(x::UInt32)::UInt32 = (rotr32(x, 24) & 0x00ff00ff) | (rotr32(x, 8) & 0xff00ff00)

# PORT: pl-termhash.c bsw_32
"""
Byte-swap the first `n` words of `p` on a little-endian machine (`SWAP_BYTES`), so that the bytes
written in arrive in big-endian word order; nothing on a big-endian one (pl-termhash.c).
"""
function bsw_32!(p::Vector{UInt32}, n::Int)::Nothing
    if ENDIAN_BOM == 0x04030201             # PLATFORM_BYTE_ORDER == IS_LITTLE_ENDIAN
        _i = n
        while _i > 0
            _i -= 1
            p[_i + 1] = bswap_32(p[_i + 1])
        end
    end
    return nothing
end

# PORT: pl-termhash.c ch as sha1_ch
"SHA-1's choice function (pl-termhash.c `ch`)."
sha1_ch(x::UInt32, y::UInt32, z::UInt32)::UInt32 = z ⊻ (x & (y ⊻ z))
# PORT: pl-termhash.c parity as sha1_parity
"SHA-1's parity function (pl-termhash.c `parity`)."
sha1_parity(x::UInt32, y::UInt32, z::UInt32)::UInt32 = x ⊻ y ⊻ z
# PORT: pl-termhash.c maj as sha1_maj
"SHA-1's majority function (pl-termhash.c `maj`)."
sha1_maj(x::UInt32, y::UInt32, z::UInt32)::UInt32 = (x & y) | (z & (x ⊻ y))

# PORT: pl-termhash.c hf as sha1_hf
# DIVERGES: upstream redefines the `hf` macro after round 15; one function chooses by `i`.
"""
The message word of round `i`: `w[i]` for the first 16 rounds, then the next word of the expanded
schedule, computed in place (pl-termhash.c `hf`).
"""
@inline function sha1_hf!(w::Vector{UInt32}, i::Int)::UInt32
    @inbounds begin                         # `w` is `wbuf` (16 words); every index is `& 15`
        if i < 16
            return w[i + 1]
        end
        w[(i & 15) + 1] = rotl32(
            w[((i + 13) & 15) + 1] ⊻ w[((i + 8) & 15) + 1] ⊻ w[((i + 2) & 15) + 1] ⊻
            w[(i & 15) + 1],
            1
        )
        return w[(i & 15) + 1]
    end
end

# PORT: pl-termhash.c one_cycle
"""
`one_cycle(v,a,b,c,d,e,f,k,h)` (pl-termhash.c): one round over the caller's locals `v0`…`v4` —
upstream's default build, where `q(v,n)` is `v##n`, so the positions `a`…`e` are integer literals.
"""
macro one_cycle(a::Int, b::Int, c::Int, d::Int, e::Int, f, k, h)
    va, vb, vc, vd, ve = (Symbol(:v, x) for x in (a, b, c, d, e))
    return esc(quote
        $ve += rotr32($va, 27) + $f($vb, $vc, $vd) + $k + $h
        $vb = rotr32($vb, 2)
    end)
end

# PORT: pl-termhash.c five_cycle
"`five_cycle(v,f,k,i)` (pl-termhash.c): five rounds from round `i`, the positions rotating."
macro five_cycle(f, k, i::Int)
    return esc(quote
        @one_cycle(0, 1, 2, 3, 4, $f, $k, sha1_hf!(w, $i))
        @one_cycle(4, 0, 1, 2, 3, $f, $k, sha1_hf!(w, $(i + 1)))
        @one_cycle(3, 4, 0, 1, 2, $f, $k, sha1_hf!(w, $(i + 2)))
        @one_cycle(2, 3, 4, 0, 1, $f, $k, sha1_hf!(w, $(i + 3)))
        @one_cycle(1, 2, 3, 4, 0, $f, $k, sha1_hf!(w, $(i + 4)))
    end)
end

# PORT: pl-termhash.c sha1_compile
"Compile the 64-byte block in `ctx.wbuf` into `ctx.hash` (pl-termhash.c)."
function sha1_compile!(ctx::sha1_ctx)::Nothing
    w = ctx.wbuf
    v0 = ctx.hash[1]
    v1 = ctx.hash[2]
    v2 = ctx.hash[3]
    v3 = ctx.hash[4]
    v4 = ctx.hash[5]

    @five_cycle(sha1_ch, 0x5a827999, 0)
    @five_cycle(sha1_ch, 0x5a827999, 5)
    @five_cycle(sha1_ch, 0x5a827999, 10)
    @one_cycle(0, 1, 2, 3, 4, sha1_ch, 0x5a827999, sha1_hf!(w, 15))

    @one_cycle(4, 0, 1, 2, 3, sha1_ch, 0x5a827999, sha1_hf!(w, 16))
    @one_cycle(3, 4, 0, 1, 2, sha1_ch, 0x5a827999, sha1_hf!(w, 17))
    @one_cycle(2, 3, 4, 0, 1, sha1_ch, 0x5a827999, sha1_hf!(w, 18))
    @one_cycle(1, 2, 3, 4, 0, sha1_ch, 0x5a827999, sha1_hf!(w, 19))

    @five_cycle(sha1_parity, 0x6ed9eba1, 20)
    @five_cycle(sha1_parity, 0x6ed9eba1, 25)
    @five_cycle(sha1_parity, 0x6ed9eba1, 30)
    @five_cycle(sha1_parity, 0x6ed9eba1, 35)

    @five_cycle(sha1_maj, 0x8f1bbcdc, 40)
    @five_cycle(sha1_maj, 0x8f1bbcdc, 45)
    @five_cycle(sha1_maj, 0x8f1bbcdc, 50)
    @five_cycle(sha1_maj, 0x8f1bbcdc, 55)

    @five_cycle(sha1_parity, 0xca62c1d6, 60)
    @five_cycle(sha1_parity, 0xca62c1d6, 65)
    @five_cycle(sha1_parity, 0xca62c1d6, 70)
    @five_cycle(sha1_parity, 0xca62c1d6, 75)

    ctx.hash[1] += v0
    ctx.hash[2] += v1
    ctx.hash[3] += v2
    ctx.hash[4] += v3
    ctx.hash[5] += v4
    return nothing
end

# PORT: pl-termhash.c sha1_begin
"Start a SHA-1 digest (pl-termhash.c)."
function sha1_begin!(ctx::sha1_ctx)::Nothing
    ctx.count[1] = ctx.count[2] = 0
    ctx.hash[1] = 0x67452301
    ctx.hash[2] = 0xefcdab89
    ctx.hash[3] = 0x98badcfe
    ctx.hash[4] = 0x10325476
    ctx.hash[5] = 0xc3d2e1f0
    return nothing
end

# PORT: pl-termhash.c sha1_hash
# DIVERGES: `len` is checked against `data` — upstream trusts it — because the copies are
# upstream's `memcpy`s (`unsafe_copyto!` into `wbuf`'s bytes; measured 4 ns against 15 ns through a
# `reinterpret` view, the same bytes at every offset).
"Add the first `len` bytes of `data` to the digest (pl-termhash.c)."
function sha1_hash!(data::Vector{UInt8}, len::Int, ctx::sha1_ctx)::Nothing
    0 <= len <= length(data) || throw(BoundsError(data, len))
    pos = Int(ctx.count[1] & UInt32(SHA1_MASK))
    space = SHA1_BLOCK_SIZE - pos
    sp = 0

    ctx.count[1] = ctx.count[1] + (len % UInt32)
    if ctx.count[1] < len
        ctx.count[2] += 1
    end

    while len >= space                      # transfer whole blocks if possible
        _sha1_memcpy!(ctx, pos, data, sp, space)
        sp += space
        len -= space
        space = SHA1_BLOCK_SIZE
        pos = 0
        bsw_32!(ctx.wbuf, SHA1_BLOCK_SIZE >> 2)
        sha1_compile!(ctx)
    end

    _sha1_memcpy!(ctx, pos, data, sp, len)
    return nothing
end

"""
`memcpy(((unsigned char*)ctx->wbuf) + pos, data + sp, n)`. The callers keep `pos + n ≤ 64`; the
range is CHECKED here anyway, because `unsafe_copyto!` is unchecked in every bounds mode (user,
2026-10-04: Julia 1.13's `Pkg.test` no longer forces `--check-bounds=yes`).
"""
function _sha1_memcpy!(
    ctx::sha1_ctx, pos::Int, data::Vector{UInt8}, sp::Int, n::Int
)::Nothing
    (
        0 <= pos && 0 <= n && pos + n <= 4 * length(ctx.wbuf) && 0 <= sp &&
        sp + n <= length(data)
    ) ||
        throw(BoundsError(data, (sp + 1):(sp + n)))
    GC.@preserve ctx data begin
        unsafe_copyto!(Ptr{UInt8}(pointer(ctx.wbuf)) + pos, pointer(data, sp + 1), n)
    end
    return nothing
end

# PORT: pl-termhash.c sha1_end
"Pad, finish, and write the 20-byte digest into `hval` (pl-termhash.c)."
function sha1_end!(hval::AbstractVector{UInt8}, ctx::sha1_ctx)::Nothing
    i = ctx.count[1] & UInt32(SHA1_MASK)

    # put bytes in the buffer in an order in which references to 32-bit words will put bytes
    # with lower addresses into the top of 32 bit words on BOTH big and little endian machines
    bsw_32!(ctx.wbuf, Int((i + UInt32(3)) >> 2))

    # mask valid bytes and add the padding: a single 1 bit and as many zero bits as necessary;
    # the first padding byte always fits, as the buffer always has an empty slot
    ctx.wbuf[(i >> 2) + 1] &= 0xffffff80 << (8 * (~i & UInt32(3)))
    ctx.wbuf[(i >> 2) + 1] |= 0x00000080 << (8 * (~i & UInt32(3)))

    # 9 or more empty positions are needed: one for the padding byte, eight for the length; if
    # there are not enough, pad and empty the buffer
    if i > SHA1_BLOCK_SIZE - 9
        if i < 60
            ctx.wbuf[16] = 0
        end
        sha1_compile!(ctx)
        i = UInt32(0)
    else                                    # a word index for the empty buffer positions
        i = (i >> 2) + UInt32(1)
    end

    while i < 14                            # zero pad all but the last two positions
        ctx.wbuf[i + 1] = 0
        i += UInt32(1)
    end

    # the length in bits, as two 32-bit words
    ctx.wbuf[15] = (ctx.count[2] << 3) | (ctx.count[1] >> 29)
    ctx.wbuf[16] = ctx.count[1] << 3
    sha1_compile!(ctx)

    # extract the hash value as bytes
    for j in 0:(SHA1_DIGEST_SIZE - 1)
        hval[j + 1] = (ctx.hash[(j >> 2) + 1] >> (8 * (~j & 3))) % UInt8
    end
    return nothing
end

# ── incremental MurmurHash ──────────────────────────────────────────────────────────────────────
# PORT: pl-termhash.c HASH_BLOCK_SIZE
"Bytes `variant_hash` collects before hashing them into its running hash (pl-termhash.c)."
const HASH_BLOCK_SIZE = 256

# PORT: pl-termhash.c hash_state
"An incremental MurmurHash: the hash of the full blocks so far and the bytes since (pl-termhash.c)."
mutable struct hash_state
    hash::UInt32
    len::Int
    buf::Vector{UInt8}              # HASH_BLOCK_SIZE bytes
end
hash_state() = hash_state(MURMUR_SEED, 0, zeros(UInt8, HASH_BLOCK_SIZE))

# PORT: pl-termhash.c hash_init
"Start an incremental hash (pl-termhash.c)."
function hash_init!(state::hash_state)::Nothing
    state.len = 0
    state.hash = MURMUR_SEED
    return nothing
end

# PORT: pl-termhash.c hash_compile
# `data += copy` is upstream's fix e02d93f (SWI-Prolog/swipl-devel#1538, docs/upstream_reports.md
# #2): until it, every chunk of a piece that did not fit in the block was copied from the START of
# `data`, so the bytes past the first chunk were replaced by `data`'s first bytes. The hash of a
# term with such a piece CHANGED with the fix. `data` is not a pointer here: `at` is the offset.
"Add the first `len` bytes of `data` (pl-termhash.c)."
function hash_compile!(state::hash_state, data::AbstractVector{UInt8}, len::Int)::Nothing
    if len + state.len <= HASH_BLOCK_SIZE
        copyto!(state.buf, state.len + 1, data, 1, len)
        state.len += len
    else
        at = 1
        while len > 0
            copy = len
            if len > HASH_BLOCK_SIZE - state.len
                copy = HASH_BLOCK_SIZE - state.len
            end
            len -= copy
            copyto!(state.buf, state.len + 1, data, at, copy)
            at += copy                                      # data += copy
            state.len += copy
            if state.len == HASH_BLOCK_SIZE
                state.hash = MurmurHashAligned2(state.buf, HASH_BLOCK_SIZE, state.hash)
                state.len = 0
            end
        end
    end
    return nothing
end

# PORT: pl-termhash.c hash_end
"The hash of everything added (pl-termhash.c)."
hash_end(state::hash_state)::UInt32 = MurmurHashAligned2(state.buf, state.len, state.hash)

# ── variant_sha1/2, variant_hash/2 ──────────────────────────────────────────────────────────────
# PORT: pl-termhash.h hash_algo
"Which digest a variant walk computes (pl-termhash.h)."
@enum hash_algo HASH_SHA1 HASH_MURMUR

# PORT: pl-termhash.h termhash_t
# DIVERGES: a union upstream; here both members, the one not computed zero.
"A variant digest: the SHA-1 bytes or the MurmurHash (pl-termhash.h)."
struct termhash_t
    sha1::NTuple{SHA1_DIGEST_SIZE, UInt8}
    murmur::UInt32
end

# PORT: pl-termhash.c sha1_state
# DIVERGES: both contexts where upstream has a union; `vars` maps a variable to its number where
# upstream keeps the cells it overwrote, to restore them; `word` is scratch for the bytes of `HASH`.
"The state of a variant walk (pl-termhash.c)."
struct sha1_state
    var_count::Base.RefValue{Int}
    algorithm::hash_algo
    sha1::sha1_ctx
    murmur::hash_state
    vars::Dict{UInt64, Int}
    word::Vector{UInt8}
end
sha1_state(algorithm::hash_algo) = sha1_state(
    Ref(0), algorithm, sha1_ctx(), hash_state(), Dict{UInt64, Int}(), zeros(UInt8, 8)
)

# PORT: pl-termhash.c push_var
# DIVERGES: `vars` is a `Dict` of the variables the walk numbered (see `sha1_state`), not a stack of the cells it overwrote: pushing the
# cell `p` is recording its number, the one `var_count` gave it (the caller counts first, as upstream's `var_count++`), so the walk can
# tell a variable it met from a new one and nothing needs restoring; a `Dict` holds any number of entries, so the answer is true
# (upstream false: `E_RESOURCE`).
"Record the variable `p` as numbered by the walk (pl-termhash.c `push_var`): true."
function push_var(p, state::sha1_state)::Bool
    state.vars[var_key(p)] = state.var_count[] - 1       # pushSegStack(&state->vars, p, Word)
    return true
end

# PORT: pl-termhash.c push_attvar
# DIVERGES: upstream pushes the attributed variable's cell and the cell its value points to (to restore both); here the registrations
# have exported the argument first (file-wide 3 above): an attributed variable is a plain variable, so the one record `push_var`
# makes is all there is.
"Record the attributed variable `p` as numbered by the walk (pl-termhash.c `push_attvar`): true."
function push_attvar(p, state::sha1_state)::Bool
    return push_var(p, state)                           # pushSegStack(vars, p) && pushSegStack(vars, w)
end

# PORT: pl-termhash.c HASH
"Add the first `l` bytes of `p` to the digest the walk computes (pl-termhash.c `HASH`)."
function HASH!(state::sha1_state, p::AbstractVector{UInt8}, l::Int)::Nothing
    if state.algorithm == HASH_SHA1
        sha1_hash!(p, l, state.sha1)
    else
        hash_compile!(state.murmur, p, l)
    end
    return nothing
end

"`HASH(\"c\", 1)`: one tag character."
function _HASH_char!(state::sha1_state, c::Char)::Nothing
    state.word[1] = UInt8(c)
    return HASH!(state, state.word, 1)
end

"`HASH(p, l)` for a whole byte vector."
function _HASH_bytes!(state::sha1_state, b::Vector{UInt8})::Nothing
    return HASH!(state, b, length(b))
end

"`HASH(s, strlen(s))`: the bytes of `s`."
_HASH_str!(state::sha1_state, s::String)::Nothing =
    _HASH_bytes!(state, Vector{UInt8}(codeunits(s)))

"`HASH(&w, sizeof(w))`: the 8 bytes of a word, little-endian."
function _HASH_word!(state::sha1_state, w::UInt64)::Nothing
    for j in 1:8
        state.word[j] = (w >> (8 * (j - 1))) % UInt8
    end
    return HASH!(state, state.word, 8)
end

# PORT: pl-termhash.c variant_sha1 as variant_sha1_walk
# DIVERGES: a blob atom writes the 8 bytes of its `sym_hash` as its name bytes, and a grounded value of kind NUM_OTHER
# `G` and its `gnd_key` (or `g` alone when it has none); a compound whose head is not a symbol writes `C` and its child
# count where upstream writes `T`, name and arity. Everything else is upstream's bytes: a variable `V` and its numbered
# word; an atom `A`, its length, name bytes and type name; an integer `i` + int64 or `I` + GMP words; a float `F` +
# double; a string `S` + data; a compound `T`, its name's length and bytes, and its arity (as a word).
"Write the serialisation of every subterm the agenda walks into the digest (pl-termhash.c)."
function variant_sha1_walk!(agenda::ac_term_agenda{T}, state::sha1_state)::Nothing where {T}
    while true
        p = ac_nextTermAgenda(agenda)
        p === nothing && return nothing
        k = kind(p)
        if k === VAR
            i = get!(state.vars, var_key(p), state.var_count[])
            if i == state.var_count[]       # isVar(w): the first occurrence, numbered now
                state.var_count[] += 1
            end
            _HASH_char!(state, 'V')
            _HASH_word!(state, (UInt64(i) << 7) | (UInt64(1) << 5))
        elseif k === SYM
            _HASH_char!(state, 'A')
            bytes, tname = _atom_payload(p)
            _HASH_word!(state, UInt64(length(bytes)))       # av->length
            _HASH_bytes!(state, bytes)                      # av->name
            # HASH(av->type->name, strlen(…)): the blob type's name, so `[]` (reserved_symbol)
            # and `'[]'` (text) — one text — still hash apart, as in swipl
            _HASH_str!(state, tname)
        elseif k === GND
            d = _gnd_data(p, true)
            if d !== nothing
                _HASH_char!(state, d[1])
                _HASH_bytes!(state, d[2])
            else
                g = gnd_key(p)
                if g === nothing
                    _HASH_char!(state, 'g')
                else
                    _HASH_char!(state, 'G')
                    _HASH_word!(state, g)
                end
            end
        else
            off, arity = ac_pushTermAgenda(agenda, p)
            if off == 2
                bytes, _ = _atom_payload(child(p, 1))
                _HASH_char!(state, 'T')
                _HASH_word!(state, UInt64(length(bytes)))   # fn->length
                _HASH_bytes!(state, bytes)                  # fn->name
            else
                _HASH_char!(state, 'C')
            end
            _HASH_word!(state, UInt64(arity))
        end
    end
end

# PORT: pl-termhash.c hash_prefix
"Mix `prefix` into the digest before the term (pl-termhash.c `hash_prefix`): `HASH(prefix, strlen(prefix))`."
hash_prefix!(state::sha1_state, prefix::String)::Nothing = _HASH_str!(state, prefix)

# PORT: pl-termhash.c variant_hash_walk
"""
The digest of `term`'s variant class under `algorithm` (pl-termhash.c); a non-empty `prefix` is mixed in before the term
(upstream's `prefix` argument, NULL for the acyclic path).
"""
function variant_hash_walk(term, algorithm::hash_algo; prefix::String="")::termhash_t
    state = sha1_state(algorithm)
    if algorithm == HASH_SHA1
        sha1_begin!(state.sha1)
    else
        hash_init!(state.murmur)
    end
    isempty(prefix) || hash_prefix!(state, prefix)
    agenda = ac_initTermAgenda(term)
    variant_sha1_walk!(agenda, state)
    if state.algorithm == HASH_SHA1
        hval = zeros(UInt8, SHA1_DIGEST_SIZE)
        sha1_end!(hval, state.sha1)
        return termhash_t(ntuple(i -> hval[i], Val(SHA1_DIGEST_SIZE)), UInt32(0))
    end
    return termhash_t(ntuple(_ -> 0x00, Val(SHA1_DIGEST_SIZE)), hash_end(state.murmur))
end

# PORT: pl-termhash.c variant_hash
# DIVERGES: the walk's digest is the answer: a cyclic argument and an attributed variable are dealt with by the
# registrations before the walk (`_variant_arg`, file header 3: the canonical form of a cyclic argument is hashed there,
# with the prefix `C`), so no `E_CYCLE` rehash and no `E_ATTVAR` here.
"""
    variant_hash(term, algorithm; prefix="") -> termhash_t

The digest of `term`'s variant class: equal for `=@=` terms (pl-termhash.c). `prefix` is what upstream passes for the
canonical form of a cyclic term, `"C"`.
"""
variant_hash(term, algorithm::hash_algo; prefix::String="") =
    variant_hash_walk(term, algorithm; prefix)

# PORT: pl-termhash.c variant_sha1 as pl_variant_sha1
"""
    pl_variant_sha1(t; prefix="") -> String

`variant_sha1/2`: the SHA-1 digest of `t`'s variant class, as 40 lowercase hex digits; the same
for `=@=` terms (pl-termhash.c).
"""
function pl_variant_sha1(t; prefix::String="")::String
    hash = variant_hash(t, HASH_SHA1; prefix)
    hexd = "0123456789abcdef"
    o = Vector{UInt8}(undef, SHA1_DIGEST_SIZE * 2)
    for n in 1:SHA1_DIGEST_SIZE
        i = hash.sha1[n]
        o[2n - 1] = codeunit(hexd, (i >> 4) + 1)
        o[2n] = codeunit(hexd, (i & 0x0f) + 1)
    end
    return String(o)
end

# PORT: pl-termhash.c variant_hash as pl_variant_hash
"""
    pl_variant_hash(t; prefix="") -> Int

`variant_hash/2`: the MurmurHash of `t`'s variant class, masked to `PLMAXTAGGEDINT32`; the same
for `=@=` terms (pl-termhash.c).
"""
pl_variant_hash(t; prefix::String="")::Int =
    Int(variant_hash(t, HASH_MURMUR; prefix).murmur & PLMAXTAGGEDINT32)

# PORT: pl-termhash.c variant_hash as _variant_arg
# (the `E_CYCLE` branch of variant_hash: the digest of a cyclic term is that of its canonical form, with the prefix `C`)
# DIVERGES: a cyclic argument is detected by `is_acyclic_cells` before the walk, where upstream walks first and meets
# `E_CYCLE`; the canonical form (pl-bisim.c `term_canonical_form`, in a foreign frame of its own, discarded after the
# export) is exported and hashed with the prefix `C` as upstream does. The `E_ATTVAR` error of variant_sha1/2 is a
# `TV_ATTVAR` scan of the cells before the export (the exported term holds an attributed variable as a plain one, as
# upstream's canonical form does for variant_hash/2); for a cyclic argument it is the `attvars` flag of
# `term_canonical_form`.
"""
The term `A1` holds, exported from its cells, for a variant digest (pl-termhash.c `variant_hash`), with the prefix to mix
in: `""` for a finite term, `"C"` for the canonical form of a cyclic one. With `sha1`, an attributed variable raises
`type_error(free_of_attvar, A1)` and the result is `nothing`.
"""
function _variant_arg(
    ld::PL_local_data{T}, A1::term_t, sha1::Bool
)::Union{Nothing, Tuple{T, String}} where {T}
    if !is_acyclic_cells(ld, -(A1 + 1))
        fid = PL_open_foreign_frame(ld)
        fid == 0 && return nothing
        form = PL_new_term_ref(ld)
        ok, attvars = term_canonical_form(ld, A1, form)
        t = if ok && !(attvars && sha1)
            export_cells(ld, cell_export{T}(), -(form + 1))
        else
            nothing
        end
        PL_discard_foreign_frame(ld, fid)         # the form was only needed here
        ok || return nothing                      # exception already raised
        if attvars && sha1
            PL_error(ld, ERR_TYPE, mk_sym(T, :free_of_attvar), A1)
            return nothing
        end
        return (t::T, "C")        # `t` is `nothing` only on the two returns above (`ok` false, or attvars with sha1)
    end
    if sha1
        fid = PL_open_foreign_frame(ld)
        fid == 0 && return nothing
        n, _ = term_variables_to_termv_cells(ld, A1, 1, TV_ATTVAR)
        PL_discard_foreign_frame(ld, fid)
        if n > 0
            PL_error(ld, ERR_TYPE, mk_sym(T, :free_of_attvar), A1)
            return nothing
        end
    end
    return (export_cells(ld, cell_export{T}(), -(A1 + 1)), "")
end

# PORT: pl-termhash.c variant_sha1 as pl_variant_sha1_2_va
# (PRED_IMPL("variant_sha1", 2, variant_sha1, 0), pl-termhash.c:659-681 at the pin)
# DIVERGES: the registration wraps `pl_variant_sha1` (BOOTPRED3): the term is exported from its cells first
# (`_variant_arg`), and the digest's 40 hex digits are unified as an ATOM (upstream: `PL_unify_chars(A2,
# PL_ATOM|REP_ISO_LATIN_1, …)`, whatever its documentation says).
"`variant_sha1(@Term, -SHA1)`: the SHA-1 digest of `Term`'s variant class as an atom of 40 hex digits (pl-termhash.c)."
function pl_variant_sha1_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    r = _variant_arg(ld, A1, true)
    r === nothing && return FFALSE
    t, prefix = r

    return if PL_unify_atom(ld, A2, mk_sym(T, Symbol(pl_variant_sha1(t; prefix))))
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-termhash.c variant_hash as pl_variant_hash_2_va
# (PRED_IMPL("variant_hash", 2, variant_hash, 0), pl-termhash.c:684-692 at the pin)
"`variant_hash(@Term, -Hash)`: the MurmurHash of `Term`'s variant class, masked to 24 bits; an attributed variable counts as a plain one (pl-termhash.c)."
function pl_variant_hash_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    r = _variant_arg(ld, A1, false)
    r === nothing && return FFALSE
    t, prefix = r

    return PL_unify_integer(ld, A2, pl_variant_hash(t; prefix)) ? FTRUE : FFALSE
end

# PORT: pl-termhash.c term_hash as pl_term_hash_2_va
# (PRED_IMPL("term_hash", 2, term_hash, 0), pl-termhash.c:306-319 at the pin)
# DIVERGES: an acyclic argument is exported from its cells and takes the value path (`pl_term_hash`); a cyclic one takes
# the walk on the cells (`termHashValue_cells`: its marks in a Dict, not in the functor cells). An attributed variable is a
# plain variable after the export, as upstream's tag test.
"`term_hash(+Term, -HashKey)`: a 32-bit hash of the ground `Term`; `HashKey` stays unbound when `Term` has a variable (pl-termhash.c)."
function pl_term_hash_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    loc = -(A1 + 1)
    h = if is_acyclic_cells(ld, loc)
        pl_term_hash(export_cells(ld, cell_export{T}(), loc))
    else
        termHashValue_cells(ld, loc)
    end
    h === nothing && return FTRUE                       # term is non-ground

    return PL_unify_integer(ld, A2, Int(h)) ? FTRUE : FFALSE
end

# PORT: pl-termhash.c BeginPredDefs as PL_predicates_from_termhash
"pl-termhash.c's registration table (`BeginPredDefs(termhash)`): variant_sha1/2, variant_hash/2, term_hash/2."
const PL_predicates_from_termhash = (
    PL_extension("variant_sha1", 2, pl_variant_sha1_2_va, PL_FA_VARARGS),
    PL_extension("variant_hash", 2, pl_variant_hash_2_va, PL_FA_VARARGS),
    PL_extension("term_hash", 2, pl_term_hash_2_va, PL_FA_VARARGS)
)
