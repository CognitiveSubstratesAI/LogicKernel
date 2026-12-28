# ORIGINAL: a SECOND implementation of the term interface, deliberately unlike Term{G}; Prolog has one term representation, so there is nothing upstream to port.
# test/core_lang/alt_term.jl — `AltTerm`, the second implementation (user, 2026-10-03).
#
# ITS JOB IS TO DIFFER. The interface was settled with one implementation, so anything `Term{G}`
# happens to do could have become part of the interface without anyone deciding it. Every
# representation choice here is the opposite of the reference type's, on purpose:
#
#   | `Term{G}` (src/default_term.jl)           | `AltTerm` (here)                                   |
#   |-------------------------------------------|----------------------------------------------------|
#   | ONE concrete struct with a kind tag       | an ABSTRACT type with a concrete leaf per kind —   |
#   |                                           |   and per ARITY for compounds (`AltExpr{H, N}`)    |
#   | `sym_key`: the `Symbol`'s address         | `sym_key`: an interned integer id, counting from 0 |
#   | `sym_hash`: `objectid` of the `Symbol`    | `sym_hash`: FNV-1a of the name's UTF-8 bytes       |
#   | `sym_first_byte`: read in place           | `sym_first_byte`: through the decoded `String`     |
#   | a reserved symbol: a flag on the struct   | a reserved symbol: a LEAF TYPE of its own          |
#   |                                           |   (`AltRSym`), so no kernel site may assume every  |
#   |                                           |   symbol has one leaf type                         |
#   | a blob atom: `blob` flag + a packed `key` | a blob atom: a LEAF TYPE (`AltBlob`) with three    |
#   |   `handle<<19 | -rank<<3 | 2`; `name` is  |   fields (handle, rank, type) and a DIFFERENT key |
#   |   the type name                           |   `1<<63 | handle<<16 | -rank`; no `name` at all   |
#   | children in a `Vector{Term{G}}`           | children in an `NTuple{N}`, in a `mutable struct`  |
#   |                                           |   (`===` on compounds must be constant-time; on a  |
#   |                                           |   plain tuple VALUE it walks the children)         |
#   | every `mk_expr` a new compound            | `AltTerm{true}` SHARES ground compounds: a struc-  |
#   |                                           |   turally identical ground compound is returned as |
#   |                                           |   the SAME object (hash-consing)                   |
#   | the value in `Union{Nothing, G}`          | the value BOXED (an `Any` field); any host value   |
#   | `gnd_key` for integers, floats, rationals,| `gnd_key` for integers (by decimal text), IEEE     |
#   |   strings, chars, symbols and booleans    |   floats (by bits), rationals and strings — every- |
#   |                                           |   thing else is a WILDCARD                         |
#   | `is_ground` cached at construction        | `is_ground` walks (the interface's default)        |
#   | `==` and `hash` follow the standard order | `==` and `hash` THROW: code that compares or       |
#   |                                           |   hashes terms outside the interface fails loudly  |
#   |                                           |   (Base's `===` fallback would pass by accident    |
#   |                                           |   wherever the payload happens to be bits)         |
#
# 🔴 A CORRECTNESS VEHICLE, NOT A PERFORMANCE ONE (user, 2026-10-03). It dispatches at run time,
# boxes every value and allocates freely. The zero-dispatch JET gate (test/test_static_analysis.jl)
# and the AllocCheck manifest apply to the REFERENCE type only. Do not "fix" this into a copy of
# `Term{G}`: each difference above is what lets it find where the interface is quietly shaped by
# the reference type.
#
# What it shares with `Term{G}` is SEMANTICS, never representation: SWI's identity for grounded
# values and SWI's standard order, built from the kernel's ports of SWI's leaf comparisons.
#
# The intern table is module state. That is allowed here because this is test code: the kernel's
# no-module-state contract, and the lint enforcing it, cover the `LogicKernel` module.
#
# TWO TERM TYPES, `AltTerm{H}`: `AltTerm{false}` (selector `alt`) builds a new compound on every
# `mk_expr`; `AltTerm{true}` (selector `alt_interned`) interns GROUND compounds, so equal ground
# subterms are one object — the sharing SWI's own terms have (`copy_term/2` shares ground subterms
# with the original, pl-copyterm.c), proven safe for the kernel before pl-copyterm.c is ported (user,
# 2026-10-03). Two types, not a switch: a run of one can never leak into the other.
#
# Loaded ONCE per process, into `Main`, by test/term_under_test.jl.
module LKAltTerm

# Revise mode for the warm lane, which loads this file with `includet`: its default there,
# `:evalmeth`, revises METHOD definitions only, so an edited struct or constant here would stay
# stale; `:eval` re-evaluates every changed expression (unchanged ones, the intern tables below
# included, are left alone).
__revise_mode__ = :eval

using LogicKernel
import LogicKernel:
    kind, term_type, nchildren, child, sym_key, sym_hash, var_key, gnd_key, gnd_equal,
    atomic_compare, mk_var, mk_expr, mk_sym, mk_gnd, mk_reserved_symbol, is_reserved_symbol,
    mk_blob, is_blob, blob_type, blob_handle, blob_rank, compareAtomsBlob, mk_text_blob,
    is_text_blob,
    text_blob_handle,
    is_nil, is_pair, sym_text, sym_first_byte, number_kind, integer_is_int64, int64_value,
    bigint_value, rational_value, is_pointer_integer, mk_pointer,
    float_value, string_value

export AltTerm, alt_sym, alt_gnd, alt_var, alt_name, alt_value, alt_stats

"""
The second implementation's term types: ABSTRACT, so every term's `typeof` is a leaf. `H`: whether
ground compounds are shared (interned).
"""
abstract type AltTerm{H} end

struct AltVar{H} <: AltTerm{H}
    key::UInt64
end

struct AltSym{H} <: AltTerm{H}
    id::UInt32                       # an index into _NAMES, from 0
end

"A reserved symbol (SWI-7's `[]`, pl-ressymbol.c): a SYM, as `AltSym` is, of another leaf type."
struct AltRSym{H} <: AltTerm{H}
    id::UInt32                       # an index into _NAMES — shared with the text atoms
end

"""
A BLOB atom (stream, clause reference …; D-0153): a SYM of a third leaf type. No name, no text: its
type name, handle and the type's rank are fields. Same-type blobs compare by handle (DIVERGES,
D-0200, D-0149, as the reference type: upstream uses the type's compare / memcmp of the payload).
"""
struct AltBlob{H} <: AltTerm{H}
    handle::UInt64
    rank::Int
    type::Symbol
end

"A text atom known by its handle (`mk_text_blob`): the text of an `AltSym`, the identity of an `AltBlob`; another leaf type."
struct AltTextBlob{H} <: AltTerm{H}
    handle::UInt64
    name::Symbol
end
alt_name(t::AltTextBlob)::Symbol = t.name

struct AltGnd{H} <: AltTerm{H}
    val::Any                         # boxed, on purpose
    ptr::Bool                        # a pointer integer (`is_pointer_integer`)
end
AltGnd{H}(val) where {H} = AltGnd{H}(val, false)

# ONE LEAF TYPE PER ARITY: with a single compound leaf, a kernel container that holds only
# compounds still worked when built from `typeof(t)` — a mutation reverting `do_compare` to
# `typeof` SURVIVED (2026-10-03). With the arity in the type, two compounds of different arities
# are two leaves, so every `typeof` site breaks.
# MUTABLE, though never mutated: `===` on compounds must be constant-time (src/term_interface.jl).
# As a plain immutable struct, `===` and `objectid` walked the children — exponential on shared
# subterms, and the live unification differential never finished (2026-10-03).
mutable struct AltExpr{H, N} <: AltTerm{H}
    const kids::NTuple{N, AltTerm{H}}
end

# ── the intern tables ────────────────────────────────────────────────────────────────────────────
const _NAMES = Symbol[]
const _IDS = Dict{Symbol, UInt32}()
const _LOCK = ReentrantLock()

"The symbol `name`, interned: separately built twins share an id."
function alt_sym(::Type{AltTerm{H}}, name::Symbol)::AltSym{H} where {H}
    id = lock(_LOCK) do
        get!(_IDS, name) do
            push!(_NAMES, name)
            UInt32(length(_NAMES) - 1)
        end
    end
    return AltSym{H}(id)
end

"The name of a symbol (the reference type's `sym_name`)."
alt_name(t::Union{AltSym, AltRSym})::Symbol = lock(() -> _NAMES[t.id + 1], _LOCK)

"The reserved symbol `name`: the text atom's id, in its own leaf type."
alt_rsym(::Type{AltTerm{H}}, name::Symbol) where {H} =
    AltRSym{H}(alt_sym(AltTerm{H}, name).id)

"The grounded value `v`, boxed."
alt_gnd(::Type{AltTerm{H}}, v) where {H} = AltGnd{H}(_alt_canonical(v))

is_pointer_integer(t::AltTerm) = t isa AltGnd && t.ptr
mk_pointer(::Type{AltTerm{H}}, address::Int64) where {H} = AltGnd{H}(address, true)

"SWI's canonical rationals (src/term_interface.jl `mk_gnd`): a denominator of 1 is the integer."
_alt_canonical(v) = v
_alt_canonical(v::Rational) = denominator(v) == 1 ? numerator(v) : v

"The host value of a grounded term (the reference type's `gnd_value`)."
alt_value(t::AltGnd) = t.val

"A CALLER's variable — checked, as the reference type's `var_term`: the top half is the kernel's."
function alt_var(::Type{AltTerm{H}}, key::UInt64)::AltVar{H} where {H}
    key < KERNEL_VAR_BASE || throw(
        ArgumentError(
            "alt_var: key $(repr(key)) is in the kernel's half of the key space (≥ 2^63)"
        )
    )
    return AltVar{H}(key)
end

# ── the term interface ───────────────────────────────────────────────────────────────────────────
kind(::AltVar) = VAR
kind(::AltSym) = SYM
kind(::AltRSym) = SYM
kind(::AltBlob) = SYM
kind(::AltTextBlob) = SYM
kind(::AltGnd) = GND
kind(::AltExpr) = EXPR
term_type(::AltTerm{H}) where {H} = AltTerm{H}  # the abstract type, never the leaf

nchildren(::AltTerm) = 0
nchildren(t::AltExpr) = length(t.kids)
child(t::AltExpr, i::Int) = t.kids[i]

# ONE method, the leaf asked inside: four methods are one more than inference looks at (`max_methods`, 3), so a call on the abstract
# type was made at run time and its answer boxed, 16 bytes for a key above 1023 and nothing below (Julia keeps those boxes).
# The ids count the names of the whole process, so what a warm call allocated hung on the test files before it.
function sym_key(t::AltTerm)::UInt64
    t isa AltSym && return UInt64(t.id)
    t isa AltRSym && return UInt64(t.id) | (UInt64(1) << 40)      # another symbol than the text atom
    t isa AltTextBlob && return (UInt64(1) << 62) | t.handle
    t isa AltBlob && return (UInt64(1) << 63) | (t.handle << 16) | UInt64(-t.rank)
    throw(MethodError(sym_key, (t,)))                           # no symbol
end
sym_hash(t::Union{AltSym, AltRSym, AltTextBlob}) = _fnv1a(String(alt_name(t)))   # the TEXT hash, both
sym_hash(t::AltBlob) = _fnv1a_bytes(reinterpret(UInt8, [sym_key(t)]))      # from the key's bytes
var_key(t::AltVar) = t.key
gnd_key(t::AltGnd) = _gnd_key(t.val)
gnd_equal(a::AltGnd, b::AltGnd) = atomic_compare(a, b) == 0

# ── the Prolog layer (Q1) ────────────────────────────────────────────────────────────────────────
mk_sym(::Type{AltTerm{H}}, name::Symbol) where {H} = alt_sym(AltTerm{H}, name)
mk_gnd(::Type{AltTerm{H}}, v) where {H} = alt_gnd(AltTerm{H}, v)
mk_reserved_symbol(::Type{AltTerm{H}}, name::Symbol) where {H} = alt_rsym(AltTerm{H}, name)
is_reserved_symbol(::AltTerm) = false
is_reserved_symbol(::AltRSym) = true
function mk_blob(::Type{AltTerm{H}}, handle::UInt64, type_name::Symbol, rank::Int) where {H}
    handle < (UInt64(1) << 45) || throw(ArgumentError("mk_blob: handle too large"))
    (-65535 <= rank <= -1) || throw(ArgumentError("mk_blob: rank not in -65535..-1"))
    return AltBlob{H}(handle, rank, type_name)
end
is_blob(::AltTerm) = false
function mk_text_blob(::Type{AltTerm{H}}, handle::UInt64, name::Symbol) where {H}
    handle < (UInt64(1) << 45) || throw(ArgumentError("mk_text_blob: handle too large"))
    return AltTextBlob{H}(handle, name)
end
is_text_blob(::AltTerm) = false
is_text_blob(::AltTextBlob) = true
text_blob_handle(::AltTerm) = throw(ArgumentError("text_blob_handle: not a text blob"))
text_blob_handle(t::AltTextBlob) = t.handle
is_blob(::AltBlob) = true
blob_type(t::AltBlob) = t.type
blob_handle(t::AltBlob) = t.handle
blob_rank(t::AltBlob) = t.rank
blob_type(::AltTerm) = throw(ArgumentError("blob_type: not a blob"))
blob_handle(::AltTerm) = throw(ArgumentError("blob_handle: not a blob"))
blob_rank(::AltTerm) = throw(ArgumentError("blob_rank: not a blob"))
is_nil(::AltTerm) = false
is_nil(t::AltRSym) = alt_name(t) === Symbol("[]")
sym_text(t::Union{AltSym, AltRSym, AltTextBlob}) =
    LogicKernel._sym_decode_text(String(alt_name(t)))   # NUL-ATOM-1: `C0 80` -> NUL
sym_text(::AltBlob) = throw(ArgumentError("sym_text: a blob has no text"))
sym_first_byte(::AltBlob) = throw(ArgumentError("sym_first_byte: a blob has no text"))
# Through the decoded text, not in place (the reference type's way): it allocates, and must agree.
function sym_first_byte(t::Union{AltSym, AltRSym, AltTextBlob})::UInt8
    s = sym_text(t)                      # the decoded text: a text starting with NUL answers 0x00 (NUL-ATOM-1)
    return isempty(s) ? 0x00 : codeunit(s, 1)
end
is_pair(::AltTerm) = false
is_pair(t::AltExpr{H, 3}) where {H} =
    (h=t.kids[1]; h isa AltSym && alt_name(h) === Symbol("[|]"))

number_kind(::AltTerm) = NUM_NONE
function number_kind(t::AltGnd)
    v = t.val
    v isa Integer && !(v isa Bool) && return NUM_INTEGER
    v isa Rational && return NUM_RATIONAL
    v isa Base.IEEEFloat && return NUM_FLOAT
    v isa AbstractString && return NUM_STRING
    return NUM_OTHER
end
integer_is_int64(t::AltTerm) =
    number_kind(t) === NUM_INTEGER && typemin(Int64) <= t.val <= typemax(Int64)
_need(t::AltTerm, k::NumKind, what) =
    number_kind(t) === k ||
    throw(ArgumentError("$what: not a $(lowercase(string(k)[5:end]))"))
int64_value(t::AltTerm) = (_need(t, NUM_INTEGER, "int64_value"); Int64(t.val))
bigint_value(t::AltTerm) = (_need(t, NUM_INTEGER, "bigint_value"); BigInt(t.val))
rational_value(t::AltTerm) =
    (_need(t, NUM_RATIONAL, "rational_value"); Rational{BigInt}(t.val))
float_value(t::AltTerm) = (_need(t, NUM_FLOAT, "float_value"); Float64(t.val))
string_value(t::AltTerm) = (_need(t, NUM_STRING, "string_value"); String(t.val))

# Only the term type itself: a kernel that passes a LEAF type (`typeof(t)`) finds no method.
mk_var(::Type{AltTerm{H}}, key::UInt64) where {H} = AltVar{H}(key)
mk_expr(::Type{AltTerm{false}}, children::Vector{AltTerm{false}}) = _new_expr(children)
function mk_expr(::Type{AltTerm{true}}, children::Vector{AltTerm{true}})
    all(_shareable, children) || return _new_expr(children)
    h = _share_hash(children)
    return lock(_LOCK) do
        bucket = get!(() -> AltExpr{true}[], _SHARED, h)
        for e in bucket
            if _same_children(e, children)
                _STATS[:shared] += 1
                return e
            end
        end
        e = _new_expr(children)
        push!(bucket, e)
        _INTERNED[e] = nothing
        return e
    end
end

function _new_expr(children::Vector{AltTerm{H}}) where {H}
    N = length(children)
    lock(() -> _STATS[H ? :compounds_interned : :compounds_plain] += 1, _LOCK)
    return AltExpr{H, N}(NTuple{N, AltTerm{H}}(children))
end

# ── sharing (AltTerm{true}): a ground compound is built once ─────────────────────────────────────
const _SHARED = Dict{UInt64, Vector{AltExpr{true}}}()    # structural hash → the ground compounds
const _INTERNED = IdDict{AltExpr{true}, Nothing}()       # every shared compound — all are ground
const _STATS = Dict(:compounds_plain => 0, :compounds_interned => 0, :shared => 0)

"How many compounds each type built, and how often `AltTerm{true}` returned an existing one."
alt_stats() = lock(_LOCK) do
    (compounds_plain=_STATS[:compounds_plain],
        compounds_interned=_STATS[:compounds_interned],
        shared=_STATS[:shared])
end

"Ground, decided in O(1): atomic, or a compound in the intern table (only ground ones get in)."
_shareable(c::AltTerm{true}) =
    if kind(c) === VAR
        false
    else
        (kind(c) === EXPR ? lock(() -> haskey(_INTERNED, c), _LOCK) : true)
    end

_share_key(c::Union{AltSym, AltRSym}) = (0x1, sym_key(c))
_share_key(c::AltTextBlob) = (0x1, sym_key(c))
_share_key(c::AltBlob) = (0x1, sym_key(c))
_share_key(c::AltGnd) = (0x2, something(_gnd_key(c.val), UInt64(0)))   # a WILDCARD buckets at 0
_share_key(c::AltExpr) = (0x3, UInt64(objectid(c)))                     # children are shared too
_share_hash(children) =
    foldl((h, c) -> hash(_share_key(c), h), children; init=hash(length(children)))

"Identical children: shared compounds by `===`, symbols by id, grounded values by SWI's identity."
function _same_children(e::AltExpr, children)::Bool
    length(e.kids) == length(children) || return false
    for (a, b) in zip(e.kids, children)
        kind(a) === kind(b) || return false
        if kind(a) === EXPR
            a === b || return false
        elseif kind(a) === SYM
            sym_key(a) == sym_key(b) || return false    # NOT the id: `[]` and '[]' share one
        else
            atomic_compare(a, b) == 0 || return false
        end
    end
    return true
end

"FNV-1a, 64-bit — a process-independent hash of a name, unlike the reference's `objectid`."
function _fnv1a(s::String)::UInt64
    h = 0xcbf29ce484222325
    for b in codeunits(s)
        h = (h ⊻ b) * 0x00000100000001b3
    end
    return h
end
function _fnv1a_bytes(bs)::UInt64
    h = 0xcbf29ce484222325
    for b in bs
        h = (h ⊻ b) * 0x00000100000001b3
    end
    return h
end

"""
A grounded key that follows SWI's identity: identical values never key apart. Integers by their
decimal text (`2` and `big(2)` are identical in SWI), IEEE floats by type and bits (`0.0` and
`-0.0` differ), rationals by value, strings by text. Everything else is a WILDCARD.
"""
function _gnd_key(v)::Union{UInt64, Nothing}
    if v isa Integer && !(v isa Bool)
        return UInt64(hash(string(v), UInt(1)))
    elseif v isa Base.IEEEFloat
        return UInt64(hash(reinterpret(Unsigned, v), hash(typeof(v), UInt(2))))
    elseif v isa Rational
        return UInt64(hash((numerator(v), denominator(v)), UInt(3)))
    elseif v isa AbstractString
        return UInt64(hash(String(v), UInt(4)))
    end
    return nothing
end

# ── SWI's atomic order: Number < String < Atom; a value of no SWI type sorts as a non-text blob ───
# (`OTHER_BLOB_RANK`: after strings, before `[]` and every text atom — DIVERGES, as the reference)
const _NUMBER, _STRING, _OTHER, _ATOM = 1, 2, 3, 4

_rank(::Union{AltSym, AltRSym, AltBlob, AltTextBlob}) = _ATOM
# an atom's blob-type rank (PL_register_blob_type): a blob type's own (negative), `[]`'s 0, text's 1
alt_atom_rank(t::AltBlob) = t.rank
alt_atom_rank(::AltRSym) = 0
alt_atom_rank(::AltSym) = 1
alt_atom_rank(::AltTextBlob) = 1
function _rank(t::AltGnd)::Int                 # from the ONE kind query, as the reference type
    k = number_kind(t)
    (k === NUM_INTEGER || k === NUM_RATIONAL || k === NUM_FLOAT) && return _NUMBER
    k === NUM_STRING && return _STRING
    return _OTHER
end

_sgn(x::Integer)::Int = x < 0 ? -1 : (x > 0 ? 1 : 0)
_by_type(x, y)::Int = _sgn(cmp(string(typeof(x)), string(typeof(y))))

function atomic_compare(a::AltTerm, b::AltTerm)::Int
    ra, rb = _rank(a), _rank(b)
    ra != rb && return ra < rb ? -1 : 1
    if ra == _ATOM
        (a isa AltBlob || b isa AltBlob) &&
            return compareAtomsBlob(
                alt_atom_rank(a), sym_key(a), alt_atom_rank(b), sym_key(b)
            )
        return compareAtoms(alt_name(a), a isa AltRSym, alt_name(b), b isa AltRSym)
    end
    x, y = (a::AltGnd).val, (b::AltGnd).val
    if ra == _NUMBER
        c = _compare_numbers(x, y)
        # a pointer integer comes directly after the plain integer of its value
        return c != 0 ? c : _sgn(cmp((a::AltGnd).ptr, (b::AltGnd).ptr))
    end
    if ra == _STRING
        c = compareStrings(x, y)
        return c != 0 ? c : (typeof(x) === typeof(y) ? 0 : _by_type(x, y))
    end
    typeof(x) === typeof(y) || return _by_type(x, y)
    isequal(x, y) && return 0
    c = _sgn(cmp(repr(x), repr(y)))
    return c != 0 ? c : _sgn(cmp(hash(x), hash(y)))
end

function _compare_numbers(x::Real, y::Real)::Int
    xf, yf = x isa AbstractFloat, y isa AbstractFloat
    if xf && yf
        typeof(x) === typeof(y) &&
            return x === y ? 0 : compare_neq_floats(x, y)
        # two float types (Float32 against Float64): no SWI counterpart — by value, then by type
        fx, fy = Float64(x), Float64(y)
        return fx === fy ? _by_type(x, y) : compare_neq_floats(fx, fy)
    elseif xf != yf
        return compare_mixed_float_rational(x, y)
    end
    x < y && return -1
    x > y && return 1
    x isa Integer && y isa Integer && return 0          # SWI has one integer type
    return typeof(x) === typeof(y) ? 0 : _by_type(x, y)
end

# ── no identity outside the interface ────────────────────────────────────────────────────────────
Base.:(==)(::AltTerm, ::AltTerm) = error(
    "AltTerm: `==` on terms — compare through the interface (`compareStandard(a, b, true) == 0`)"
)
Base.hash(::AltTerm, ::UInt) =
    error("AltTerm: `hash` on terms — hash through the interface")

# ── printing, for failure messages only ──────────────────────────────────────────────────────────
Base.show(io::IO, t::AltVar) = print(io, "_A", t.key)
Base.show(io::IO, t::AltSym) =
    alt_name(t) === Symbol("[]") ? print(io, "'[]'") : print(io, sym_text(t))   # decoded: NUL-ATOM-1
Base.show(io::IO, t::AltRSym) = print(io, alt_name(t))
Base.show(io::IO, t::AltBlob) =
    print(io, "<", t.type, ">(0x", string(t.handle; base=16), ")")
Base.show(io::IO, t::AltGnd) = show(io, t.val)
function Base.show(io::IO, t::AltExpr)
    print(io, "(")
    join(io, (sprint(show, c) for c in t.kids), " ")
    print(io, ")")
    return nothing
end

end # module LKAltTerm
