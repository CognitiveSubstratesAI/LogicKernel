# ORIGINAL: the default term type — the reference implementation of the term interface; SWI's terms are tagged cells, not a Julia struct.
#
# ONE CONCRETE STRUCT WITH A KIND TAG, not an abstract hierarchy (user, 2026-10-02): an abstract
# `Term` with four subtypes makes every walk dispatch at runtime and boxes every element of a
# `Vector{Term}`. `Term{G}` is concrete for every grounded payload type `G`, so the interface
# functions compile to field reads. `G` is a type PARAMETER, not `Any`: a payload set is named
# explicitly — `Term{Float64}`, `Term{Union{Int64, Float64, String}}`, `Term{Vector{Float64}}`, the five
# types of [`DefaultTerm`](@ref).

"""
    Term{G}

The default term type: one concrete struct with a [`Kind`](@ref) tag, whose grounded values are of
type `G` (a concrete type or a `Union` of a few). Build terms with [`sym_term`](@ref),
[`gnd_term`](@ref), [`mk_var`](@ref) and [`mk_expr`](@ref); read them through the term interface.

`==` and `hash` follow IDENTITY in the standard order ([`compareStandard`](@ref) `== 0`), and so does
[`gnd_equal`](@ref), as in SWI-Prolog: `1` and `1.0` are different terms and do not unify.
"""
struct Term{G}
    kind::Kind
    ground::Bool                     # no variable anywhere below — cached at construction
    keyed::Bool                      # GND: `key` holds a grounded key (else WILDCARD)
    reserved::Bool                   # SYM: a RESERVED symbol (SWI-7's `[]`, pl-ressymbol.c)
    blob::Bool                       # SYM: a BLOB atom (a non-text atom: stream, clause reference …)
    key::UInt64                      # VAR: var key · SYM: sym key · GND: grounded key · EXPR: 0
    name::Symbol                     # SYM: the symbol · otherwise Symbol("")
    gval::Union{Nothing, G}          # GND: the value · otherwise nothing
    children::Vector{Term{G}}        # EXPR: the children, head first · otherwise empty
    pointer::Bool                    # GND: an integer that is a POINTER INTEGER (pl-data.h isPtrInt)
    Term{G}(
        kind, ground, keyed, reserved, blob, key, name, gval, children, pointer=false
    ) where {G} =
        new{G}(kind, ground, keyed, reserved, blob, key, name, gval, children, pointer)
end

"""
    DefaultTerm

`Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}` — the numbers and strings SWI-Prolog
has: integers without a bound (`2**100`), rationals (`1r3`), floats and strings.
"""
const DefaultTerm = Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}

# HOW `gval::Union{Nothing, G}` IS STORED AND READ (T1).
#   * Storage. A union field is stored inline only when every member is an isbits type (Julia manual, devdocs
#     "isbits Union Optimizations"). `String` is not one, nor are `BigInt` and `Rational{BigInt}`, so the field is a
#     reference to a boxed value, with three payload types as with five: `BigInt` and `Rational{BigInt}` change no layout.
#   * Reading. `t.gval` has the type `Union{Nothing, G}`, `gnd_value(t)` the type `G`. `v isa X` narrows a union of any
#     size (Compiler/src/abstractinterpretation.jl `isa_condition`), so an accessor that only asks `isa` needs nothing.
#   * Calling. A call with union arguments is resolved per member only while the PRODUCT of the members of all its
#     arguments is at most `max_union_splitting` = 4 (Compiler/src/types.jl; typeutils.jl `unionsplitcost`); past it the
#     call is a run-time dispatch. Three payload types and `Nothing` are 4; five and `Nothing` are 6, and the four number
#     types against themselves 16. So a value is never passed on whole: `v isa Real` separates the four number types
#     from `Nothing` and `String`, and a comparison of two values fixes one of them first (`_compare_number_with`,
#     `_compare_other`).

"The seed integers key with, so an integer and the float of the same value key apart."
const _INTEGER_KEY_SEED = UInt(0x5d1e9f6b3c2a8471)
"The seed of an integer above `typemax(Int64)`: its hash is taken of the low 64 bits, which `2^63` shares with `-2^63`."
const _POSITIVE_BIG_KEY_SEED = UInt(0x2b7e151628aed2a7)
"The seed of an integer below `typemin(Int64)`."
const _NEGATIVE_BIG_KEY_SEED = UInt(0x6c62272e07bb0142)

"""
    gnd_value_key(v) -> Union{UInt64, Nothing}

A grounded key for a host value that agrees with SWI's IDENTITY — the reference type's
[`gnd_equal`](@ref) — so identical values never key apart. Integers key by value, as SWI has one
integer type (`5` and `big(5)` key alike), and the sign of one that needs more than 64 bits is part of its key, as it is in
the size field upstream's `bignum_index` hashes (pl-gmp.c); floats, rationals, strings, characters, symbols and
booleans key by their type and `hash`, which agrees with `isequal` — so `1` and `1.0`, and `0.0` and
`-0.0`, key apart, as they unify apart. Everything else is `nothing` (WILDCARD): a container or a
custom type need not keep `hash` consistent with how it compares. An implementation matching by `==`
(Core's MeTTa terms) needs a key that follows `==` instead.
"""
function gnd_value_key(v)::Union{UInt64, Nothing}
    if v isa Integer && !(v isa Bool)
        seed = if v > typemax(Int64)
            _POSITIVE_BIG_KEY_SEED
        elseif v < typemin(Int64)
            _NEGATIVE_BIG_KEY_SEED
        else
            _INTEGER_KEY_SEED
        end
        return UInt64(hash(v, seed))
    elseif v isa AbstractFloat || v isa Rational || v isa AbstractString ||
        v isa AbstractChar || v isa Symbol || v isa Bool
        return UInt64(hash(v, hash(typeof(v))))
    end
    return nothing
end

# SWI's canonical rationals (user, 2026-10-04; swipl 10.1.16 reads `2r1` as `2`): a `Rational` with
# denominator 1 IS the integer. Stored as an integer type the payload `G` holds — the numerator's own
# type, else Int64 when it fits, else BigInt — and refused when `G` holds none: a payload that can
# hold such a rational must be able to hold the integer it is.
_canonical_gnd(::Type{G}, v) where {G} = v
function _canonical_gnd(::Type{G}, v::Rational) where {G}
    denominator(v) == 1 || return v
    n = numerator(v)
    typeof(n) <: G && return n
    Int64 <: G && typemin(Int64) <= n <= typemax(Int64) && return Int64(n)
    BigInt <: G && return BigInt(n)
    throw(
        ArgumentError(
            "gnd_term: $v is the integer $n (SWI's canonical form), and the payload $G holds " *
            "no integer type to store it in"
        )
    )
end

_sym_key(s::Symbol)::UInt64 = UInt64(UInt(pointer_from_objref(s)))
# A reserved symbol is another symbol than the text atom of its name: the same address with the low
# bit set — an interned `Symbol` is word-aligned, so no text atom's key has that bit.
_reserved_sym_key(s::Symbol)::UInt64 = _sym_key(s) | UInt64(1)

# ORIGINAL (S13SYMKEY): a symbol's key is an address of ONE process. A term that comes out of a package image still has the key of the process that
# made the image, and `t.key` is a stored field, so nothing sets it right on loading. The copy is where it is set right: it is made from the NAME,
# which holds in every process, as a saved state of upstream names an atom by its text and the loader looks it up (pl-qlf.c loadXR). Within one
# process it is the key the term has. The key of a blob and of a text atom known by its handle is made of the handle; a variable's is a number, a
# grounded value's a hash of the value: those are copied.
function Base.deepcopy_internal(t::Term{G}, stay::IdDict)::Term{G} where {G}
    key = if t.kind !== SYM || t.blob || is_text_blob(t)
        t.key
    elseif t.reserved
        _reserved_sym_key(t.name)
    else
        _sym_key(t.name)
    end
    # dynamic calls (as `module_blocks`, src/pl-incl.jl): a direct one on `t.children` would make inference a cycle back to this method
    gval = Base.invokelatest(Base.deepcopy_internal, t.gval, stay)::Union{Nothing, G}
    children = Base.invokelatest(Base.deepcopy_internal, t.children, stay)::Vector{Term{G}}
    return Term{G}(
        t.kind, t.ground, t.keyed, t.reserved, t.blob, key, t.name, gval, children,
        t.pointer
    )
end

"""
    _no_children(::Type{Term{G}}) -> Vector{Term{G}}

The ONE empty child vector of `Term{G}`, which every variable, symbol and grounded value shares — so
a leaf allocates nothing (user, 2026-10-05: an empty vector per fresh variable was 20% of nreverse).
NOTHING may mutate it: a leaf's children are read only through [`nchildren`](@ref) and
[`child`](@ref). test/core_lang/test_default_term.jl asserts the sharing, and test/runtests.jl that
it is still empty after every unit. Generated, so each term type has its own object, made when the
method is compiled.
"""
@generated _no_children(::Type{Term{G}}) where {G} = QuoteNode(Term{G}[])

"""
    sym_term(::Type{Term{G}}, name::Symbol) -> Term{G}

The symbol `name`.
"""
sym_term(::Type{Term{G}}, name::Symbol) where {G} =
    Term{G}(
        SYM, true, false, false, false, _sym_key(name), name, nothing, _no_children(Term{G})
    )

"""
    gnd_term(::Type{Term{G}}, v::G) -> Term{G}

The grounded value `v`, CANONICAL — a `Rational` with denominator 1 is stored as the integer, in an
integer type `G` holds (see [`mk_gnd`](@ref)); its [`gnd_key`](@ref) is computed here, once.
"""
function gnd_term(::Type{Term{G}}, v::G) where {G}
    v = _canonical_gnd(G, v)
    k = gnd_value_key(v)
    return Term{G}(
        GND, true, k !== nothing, false, false, k === nothing ? UInt64(0) : k, Symbol(""),
        v,
        _no_children(Term{G})
    )
end

mk_var(::Type{Term{G}}, key::UInt64) where {G} =
    Term{G}(
        VAR, false, false, false, false, key, Symbol(""), nothing, _no_children(Term{G})
    )

"""
    var_term(::Type{Term{G}}, key::UInt64) -> Term{G}

A CALLER's variable: [`mk_var`](@ref) for a key below [`KERNEL_VAR_BASE`](@ref), which it checks —
the top half of the key space is the kernel's (see [`var_key`](@ref)).
"""
function var_term(::Type{Term{G}}, key::UInt64) where {G}
    key < KERNEL_VAR_BASE || throw(
        ArgumentError(
            "var_term: key $(repr(key)) is in the kernel's half of the key space (≥ 2^63)"
        )
    )
    return mk_var(Term{G}, key)
end

function mk_expr(::Type{Term{G}}, children::Vector{Term{G}}) where {G}
    ground = true
    for c in children
        c.ground || (ground=false; break)
    end
    return Term{G}(
        EXPR, ground, false, false, false, UInt64(0), Symbol(""), nothing, children
    )
end

# ── the Prolog layer (src/term_interface.jl, Q1) ─────────────────────────────────────────────────
mk_sym(::Type{Term{G}}, name::Symbol) where {G} = sym_term(Term{G}, name)
mk_gnd(::Type{Term{G}}, v::G) where {G} = gnd_term(Term{G}, v)
# A `Term{G}` whose payload holds no `Int64` (the fixture `Term{Union{BigInt, Float64, String}}` of the D-0231
# and AV3-W4 rows) holds an integer as its `BigInt` (R2 LB4 b2: `PL_global_data{T}()` boots such a type from the
# boot files' text, whose integers `put_number` writes with `mk_gnd(T, ::Int64)`). The bound keeps `G` free of
# `Int64`, so no call the method above takes reaches this one (no ambiguity).
mk_gnd(
    ::Type{Term{G}}, v::Int64
) where {G <: Union{BigInt, Rational{BigInt}, Float64, String}} =
    gnd_term(Term{G}, BigInt(v))

# Whether `Term{G}` can hold a value of type `X` (`mk_gnd`'s method exists): a compile-time
# constant, so a caller's branch on it is folded (src/pl-gmp.jl `_put_big`).
_holds_payload(::Type{Term{G}}, ::Type{X}) where {G, X} = X <: G
mk_reserved_symbol(::Type{Term{G}}, name::Symbol) where {G} =
    Term{G}(
        SYM, true, false, true, false, _reserved_sym_key(name), name, nothing,
        _no_children(Term{G})
    )
is_reserved_symbol(t::Term)::Bool = t.kind === SYM && t.reserved

# A BLOB (a non-text atom: stream, clause reference …) is identified by its KEY alone:
#   key = (handle << 19) | (UInt64(-rank) << 3) | 2
# low 3 bits = tag 2 (a text atom's key is an 8-aligned address, a reserved symbol's is that | 1);
# bits 3-18 = -rank (16 bits); bits 19-63 = the handle (45 bits). The RANK is in the key because a
# `Term` has no link to the atom table, and pl-prims.c `compareAtoms` orders two atoms of DIFFERENT
# types by `type->rank` (the registration order: non-text types -1, -2, …; reserved symbol 0; text
# >= 1). `name` holds the blob TYPE's name (blob/2, the written form); it is not part of the identity.
const _BLOB_HANDLE_SHIFT = 19
const _BLOB_MAX_HANDLE = UInt64(1) << 45
_blob_key(handle::UInt64, rank::Int)::UInt64 =
    (handle << _BLOB_HANDLE_SHIFT) | (UInt64(-rank) << 3) | UInt64(2)
function mk_blob(
    ::Type{Term{G}}, handle::UInt64, type_name::Symbol, rank::Int
) where {G}
    handle < _BLOB_MAX_HANDLE ||
        throw(ArgumentError("mk_blob: handle $(repr(handle)) does not fit in 45 bits"))
    (-65535 <= rank <= -1) ||
        throw(
            ArgumentError("mk_blob: rank $rank is not in -65535..-1 (a non-text blob type)")
        )
    return Term{G}(
        SYM, true, false, false, true, _blob_key(handle, rank), type_name, nothing,
        _no_children(Term{G})
    )
end
is_blob(t::Term)::Bool = t.kind === SYM && t.blob
# A text atom known by its handle: key = (handle << 19) | 4 (tag 4 is no other symbol's), `name` its text, `blob` false.
const _TEXT_BLOB_TAG = UInt64(4)
function mk_text_blob(::Type{Term{G}}, handle::UInt64, name::Symbol) where {G}
    handle < _BLOB_MAX_HANDLE ||
        throw(ArgumentError("mk_text_blob: handle $(repr(handle)) does not fit in 45 bits"))
    return Term{G}(
        SYM, true, false, false, false, (handle << _BLOB_HANDLE_SHIFT) | _TEXT_BLOB_TAG,
        name,
        nothing, _no_children(Term{G})
    )
end
is_text_blob(t::Term)::Bool = t.kind === SYM && (t.key & UInt64(7)) == _TEXT_BLOB_TAG
text_blob_handle(t::Term)::UInt64 =
    if is_text_blob(t)
        t.key >> _BLOB_HANDLE_SHIFT
    else
        throw(ArgumentError("text_blob_handle: not a text blob"))
    end
blob_type(t::Term)::Symbol =
    t.blob ? t.name : throw(ArgumentError("blob_type: not a blob"))
blob_handle(t::Term)::UInt64 =
    t.blob ? t.key >> _BLOB_HANDLE_SHIFT : throw(ArgumentError("blob_handle: not a blob"))
blob_rank(t::Term)::Int =
    t.blob ? -Int((t.key >> 3) & 0xffff) : throw(ArgumentError("blob_rank: not a blob"))
function sym_text(t::Term)::String
    t.kind === SYM || throw(ArgumentError("sym_text: not a symbol"))
    t.blob && throw(ArgumentError("sym_text: a blob has no text"))
    return _sym_decode_text(String(t.name))     # NUL-ATOM-1: `C0 80` -> the character 0 (a text without it: no copy)
end
# An interned `Symbol` is never freed and its name is NUL-terminated after the header
# (`jl_symbol_name`): the byte read in place, `0x00` for `''`. NUL-ATOM-1: a text that STARTS with the
# character 0 is stored as `C0 80`, and answers `0x00` as well (upstream's `stringAtom(a)[0]`): the second
# byte is read only after a `C0`, never past the terminator. Allocation-free (the manifest's AllocCheck
# entry proves it): two `unsafe_load`s, no `String`.
function sym_first_byte(t::Term)::UInt8
    t.kind === SYM || throw(ArgumentError("sym_first_byte: not a symbol"))
    t.blob && throw(ArgumentError("sym_first_byte: a blob has no text"))
    s = t.name
    GC.@preserve s begin
        p = Base.unsafe_convert(Ptr{UInt8}, s)
        b = unsafe_load(p)
        return (b === 0xc0 && unsafe_load(p, 2) === 0x80) ? 0x00 : b
    end
end
is_nil(t::Term)::Bool = t.kind === SYM && t.reserved && t.name === NIL_NAME   # reserved ⇒ not a blob
function is_pair(t::Term)::Bool
    (t.kind === EXPR && length(t.children) == 3) || return false
    h = t.children[1]
    return h.kind === SYM && !h.reserved && !h.blob && h.name === LIST_CONS_NAME
end

is_pointer_integer(t::Term)::Bool = t.pointer
# The payload is the address in an integer type `G` holds, as `mk_gnd` stores a plain one
function mk_pointer(::Type{Term{G}}, address::Int64) where {G}
    t = mk_gnd(Term{G}, address)
    return Term{G}(
        GND, true, t.keyed, false, false, t.key, Symbol(""), t.gval, t.children, true
    )
end

# A grounded value's kind follows its host type: `Integer` (not `Bool`), `Rational`, an IEEE float,
# `AbstractString`. Every other payload — a `Bool`, a `BigFloat`, a container — is NUM_OTHER.
function number_kind(t::Term)::NumKind
    t.kind === GND || return NUM_NONE
    v = t.gval
    v isa Integer && !(v isa Bool) && return NUM_INTEGER
    v isa Rational && return NUM_RATIONAL
    v isa Base.IEEEFloat && return NUM_FLOAT
    v isa AbstractString && return NUM_STRING
    return NUM_OTHER
end
function string_value(t::Term)::String
    v = t.gval
    if t.kind === GND && v isa AbstractString                 # an `if`, so `v` narrows
        return String(v)
    end
    throw(ArgumentError("string_value: not a string"))
end
function integer_is_int64(t::Term)::Bool
    t.kind === GND || return false
    v = t.gval
    return v isa Integer && !(v isa Bool) && typemin(Int64) <= v <= typemax(Int64)
end
function int64_value(t::Term)::Int64
    v = t.gval
    if t.kind === GND && v isa Integer && !(v isa Bool)                    # an `if`, so `v` narrows (JET, 2026-10-04)
        return Int64(v)
    end
    throw(ArgumentError("int64_value: not an integer"))
end
function bigint_value(t::Term)::BigInt
    v = t.gval
    if t.kind === GND && v isa Integer && !(v isa Bool)                    # an `if`, so `v` narrows (JET, 2026-10-04)
        return BigInt(v)
    end
    throw(ArgumentError("bigint_value: not an integer"))
end
function rational_value(t::Term)::Rational{BigInt}
    v = t.gval
    if t.kind === GND && v isa Rational                    # an `if`, so `v` narrows (JET, 2026-10-04)
        return Rational{BigInt}(v)
    end
    throw(ArgumentError("rational_value: not a rational"))
end
function float_value(t::Term)::Float64
    v = t.gval
    if t.kind === GND && v isa Base.IEEEFloat                    # an `if`, so `v` narrows (JET, 2026-10-04)
        return Float64(v)
    end
    throw(ArgumentError("float_value: not a float"))
end

"""
    sym_name(t::Term) -> Symbol

The name of a [`SYM`](@ref) term. Not part of the term interface — the kernel never needs names —
but a CLIENT of the default type does: printing, and recognising a functor without building one.
Found by the standalone consumer (test/test_standalone_consumer.jl), which could not otherwise read a
symbol through the public API.
"""
function sym_name(t::Term)::Symbol
    t.blob && throw(ArgumentError("sym_name: a blob has no name (see blob_type)"))
    return t.name
end

"""
    gnd_value(t::Term{G}) -> G

The host value of a [`GND`](@ref) term. Not part of the term interface — the kernel compares
grounded values only through [`gnd_equal`](@ref) — but a CLIENT computing with them (arithmetic in
the benchmark programs) must read them. Throws a `TypeError` on a non-`GND` term.
"""
gnd_value(t::Term{G}) where {G} = t.gval::G

kind(t::Term)::Kind = t.kind
term_type(::Term{G}) where {G} = Term{G}
nchildren(t::Term)::Int = length(t.children)
child(t::Term{G}, i::Int) where {G} = t.children[i]
sym_key(t::Term)::UInt64 = t.key
# An interned Symbol's `objectid` is computed from its NAME (measured equal across processes, while
# its address differs) — so it is stable for a given Julia version, and allocates nothing.
sym_hash(t::Term)::UInt64 = t.blob ? hash(t.key) : UInt64(objectid(t.name))   # a blob: from its key
var_key(t::Term)::UInt64 = t.key
gnd_key(t::Term)::Union{UInt64, Nothing} = t.keyed ? t.key : nothing
is_ground(t::Term)::Bool = t.ground
# SWI's unification of atomic data: identical or nothing (pl-prims.c `unify_simple_ptrs`: `w1 == w2`,
# or `equalIndirect` on the bits of an indirect).
gnd_equal(a::Term{G}, b::Term{G}) where {G} = atomic_compare(a, b) == CMP_EQUAL

# ── atomic order: SWI's tag ladder, extended for Julia values Prolog does not have ───────────────
# Number (integer and float tags, compared jointly by value) < String < other < Atom. DIVERGES from
# SWI, which has no "other" (user, 2026-10-04): a grounded value of no SWI type — Bool, Char,
# BigFloat, containers, custom types — sorts as SWI's NON-TEXT BLOBS do (`OTHER_BLOB_RANK`, below
# the reserved symbols' and the text atoms' ranks): after every string, before `[]` and every text
# atom. The order of anything SWI can represent is untouched.
const _RANK_NUMBER = 1
const _RANK_STRING = 2
const _RANK_OTHER = 3
const _RANK_ATOM = 4

# The standard order's class of an atomic term, from the ONE kind query (user, 2026-10-04: one place
# for a grounded value's Prolog type) — before, a `Real` such as a `BigFloat` ranked as a number here
# while `number_kind` called it no number.
function _atomic_rank(t::Term)::Int
    t.kind === SYM && return _RANK_ATOM
    k = number_kind(t)
    (k === NUM_INTEGER || k === NUM_RATIONAL || k === NUM_FLOAT) && return _RANK_NUMBER
    k === NUM_STRING && return _RANK_STRING
    return _RANK_OTHER
end

"Tie-break between identical-looking values of different host types (`Int32(1)` vs `Int64(1)`)."
_cmp_types(Tx::Type, Ty::Type)::Int = _sign(cmp(string(Tx), string(Ty)))

function _compare_numbers(x::Real, y::Real)::Int
    xf, yf = x isa AbstractFloat, y isa AbstractFloat
    if xf && yf
        typeof(x) === typeof(y) && x === y && return CMP_EQUAL      # bit-identical
        if typeof(x) === typeof(y)
            return compare_neq_floats(x, y)
        end
        (isnan(x) || isnan(y)) &&
            return if isnan(x)
                (isnan(y) ? _cmp_types(typeof(x), typeof(y)) : CMP_LESS)
            else
                CMP_GREATER
            end
        x < y && return CMP_LESS
        x > y && return CMP_GREATER
        return _cmp_types(typeof(x), typeof(y))
    elseif xf != yf
        return compare_mixed_float_rational(x, y)
    end
    x < y && return CMP_LESS
    x > y && return CMP_GREATER
    x isa Integer && y isa Integer && return CMP_EQUAL      # one integer type, as in SWI
    return typeof(x) === typeof(y) ? CMP_EQUAL : _cmp_types(typeof(x), typeof(y))
end

# FUNCTION BARRIER, as `_compare_other`: four number types against four are 16 combinations. `x` is one type here, so
# the call below has the four of `y` only. Both terms have the rank of a number, so `y` is a `Real`.
function _compare_number_with(x::Real, b::Term)::Int
    y = b.gval
    y isa Real || return _compare_other(x, b)
    return _compare_numbers(x, y)
end

function _compare_strings(x::AbstractString, y::AbstractString)::Int
    c = compareStrings(x, y)
    c != CMP_EQUAL && return c
    return typeof(x) === typeof(y) ? CMP_EQUAL : _cmp_types(typeof(x), typeof(y))
end

# FUNCTION BARRIER: `x == y` on two `Union{Nothing, G…}` values is a 6×6 = 36-way call — past the
# compiler's union-splitting limit (4). One union value plus the other TERM, so `y isa X` narrows `y`
# to the now-concrete type of `x` and every call below is static (JET enforces it).
function _compare_other(x::X, b::Term)::Int where {X}
    y = b.gval
    y isa X || return _cmp_types(X, typeof(y))
    isequal(x, y) && return CMP_EQUAL
    c = _sign(cmp(repr(x), repr(y)))
    c != CMP_EQUAL && return c
    return _sign(cmp(hash(x), hash(y)))                # distinct values with one repr: by hash
end

"""
    atomic_compare(a::Term{G}, b::Term{G}) -> Int

The reference atomic order: SWI-Prolog's — numbers by value with the float first on a tie, then
strings, then values Prolog has no counterpart for (as SWI's non-text blobs, see `_RANK_OTHER`),
then atoms, by character codes.
"""
function atomic_compare(a::Term{G}, b::Term{G})::Int where {G}
    ra, rb = _atomic_rank(a), _atomic_rank(b)
    ra != rb && return ra < rb ? CMP_LESS : CMP_GREATER
    if ra == _RANK_ATOM
        # DIVERGES (D-0200, D-0149; representation): two blobs of ONE type compare by HANDLE (creation
        # order); upstream uses the type's `compare` or memcmp of the payload, which a Term cannot
        # reach (and where the payload is a C pointer, the creation index is the ordering).
        (a.blob | b.blob) && return compareAtomsBlob(
            if a.blob
                blob_rank(a)
            else
                (a.reserved ? RESERVED_SYMBOL_RANK : TEXT_ATOM_RANK)
            end, a.key,
            if b.blob
                blob_rank(b)
            else
                (b.reserved ? RESERVED_SYMBOL_RANK : TEXT_ATOM_RANK)
            end, b.key
        )
        return compareAtoms(a.name, a.reserved, b.name, b.reserved)
    end
    x, y = a.gval, b.gval
    if ra == _RANK_NUMBER && x isa Real
        c = _compare_number_with(x, b)
        # one value, one of them a pointer integer: it comes after the plain one (pl-prims.c
        # compare_primitives, `SCALAR_TO_CMP(isPtrInt(w1), isPtrInt(w2))`)
        return c != CMP_EQUAL ? c : _sign(cmp(a.pointer, b.pointer))
    elseif ra == _RANK_STRING && x isa AbstractString && y isa AbstractString
        return _compare_strings(x, y)
    end
    x isa Real && return _compare_other(x, b)          # the same call twice: at most four types of `x` in each
    return _compare_other(x, b)
end

# ── Base: identity, hashing, printing ────────────────────────────────────────────────────────────
Base.:(==)(a::Term{G}, b::Term{G}) where {G} = compareStandard(a, b, true) == CMP_EQUAL

# A host value's part of a term's hash. Every integer type hashes alike, as `==` has one integer type: `DefaultTerm`
# holds 5 as an `Int64` or as a `BigInt`.
_gnd_hash(v, h::UInt)::UInt =
    v isa Integer && !(v isa Bool) ? hash(v, hash(Integer, h)) : hash(v, hash(typeof(v), h))

# The hash of a term that is no compound, below `h`.
function _leaf_hash(t::Term, h::UInt)::UInt
    h = hash(t.kind, h)
    if t.kind === VAR || t.kind === SYM
        return hash(t.key, h)
    end
    v = t.gval
    h = t.pointer ? hash(true, h) : h
    v isa Real && return _gnd_hash(v, h)               # the same call twice: at most four types of `v` in each
    return _gnd_hash(v, h)
end

# An agenda, not recursion: a term can be nested deeper than the Julia stack.
function Base.hash(t::Term, h::UInt)::UInt
    t.kind === EXPR || return _leaf_hash(t, h)
    agenda = [t]
    while !isempty(agenda)
        u = pop!(agenda)
        if u.kind === EXPR
            h = hash(u.kind, h)
            append!(agenda, Iterators.reverse(u.children))  # the first child is the next one
        else
            h = _leaf_hash(u, h)
        end
    end
    return h
end

# `t`, which is no compound, as text.
function _show_leaf(io::IO, t::Term)::Nothing
    if t.kind === VAR
        print(io, "_G", t.key)
    elseif t.kind === SYM
        # the reserved `[]` bare; a TEXT atom named `[]` quoted, so the two print apart
        if t.blob
            print(io, "<", t.name, ">(0x", string(blob_handle(t); base=16), ")")
        else
            # NUL-ATOM-1: `show` of a `Symbol` holding `C0 80` throws (`InvalidCharError`): print the decoded text
            !t.reserved && t.name === NIL_NAME ? print(io, "'[]'") : print(io, sym_text(t))
        end
    else
        v = t.gval
        v isa Real ? show(io, v) : show(io, v)         # the same call twice: at most four types of `v` in each
    end
    return nothing
end

# A stack of open compounds, each with the number of its children written, not recursion (as `hash`).
function Base.show(io::IO, t::Term)
    t.kind === EXPR || return _show_leaf(io, t)
    open = [(t, 0)]
    print(io, "(")
    while !isempty(open)
        u, i = pop!(open)
        if i == length(u.children)
            print(io, ")")
            continue
        end
        i > 0 && print(io, " ")
        push!(open, (u, i + 1))
        c = u.children[i + 1]
        if c.kind === EXPR
            print(io, "(")
            push!(open, (c, 0))
        else
            _show_leaf(io, c)
        end
    end
    return nothing
end
