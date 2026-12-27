# ORIGINAL: the term interface — settled by the user 2026-10-02 for MeTTa-shaped terms (head as child 1); Prolog has no such interface.
#
# A COMPOUND TERM IS A SEQUENCE OF CHILDREN WITH THE HEAD AS CHILD 1 — not Prolog's functor/arity,
# because a head may itself be a variable or a compound. Prolog's f(a, b) is [f, a, b], so nothing
# is lost; functor and arity are `child(t, 1)` and `nchildren(t) - 1` where a caller wants them.
#
# The kernel only ever touches terms through these functions. Two rules make that cheap:
#   1. every function returns a CONCRETE type (`Kind`, `Int`, `UInt64`, `Bool`, or the term type);
#   2. an implementation defines them on its CONCRETE term types,
# so the kernel's loops compile without dynamic dispatch. test/test_static_analysis.jl enforces it
# for the default term type with JET; test/core_lang/test_term_interface.jl checks the semantics.
#
# THE RULES MAKE THE KERNEL FAST, NOT CORRECT. A term type may also be ABSTRACT with concrete leaves
# — Core's `Atom` (`Sym`, `Var`, `Expression`, `Grounded{T}`) is, and so is the conformance suite's
# second implementation (test/core_lang/alt_term.jl) — and the kernel must then still be correct,
# only slower. So the kernel NEVER takes the term type from `typeof(t)`, which is a leaf there: it
# asks [`term_type`](@ref). Found 2026-10-03 by the second implementation: 18 kernel methods bound
# the term type from a term argument (`f(t::T) where {T}`), and every one failed on a hierarchy.
#
# `===` ON COMPOUNDS IS CONSTANT-TIME, AND `a === b` IMPLIES THE TERMS ARE IDENTICAL; SHARED SUBTERMS
# ARE PERMITTED (user, 2026-10-03). The kernel asks whether two terms are the SAME term with `===` —
# upstream compares cell addresses (`if ( t1 == t2 )` in pl-prims.c `unify_simple_ptrs`, pl-variant.c)
# — and keys its identity maps by them (`IdDict`: the cyclic links and the occurs-check marks, where
# upstream overwrites a cell). So `===` on two compounds must be an address compare, not a walk: a
# compound is a mutable object or holds one (`Term{G}` holds its children in a `Vector`). A compound
# that is a plain immutable VALUE — children in a `Tuple` — makes `===` and `objectid` structural:
# linear in the term, exponential on shared subterms; with such compounds the live unification
# differential did not finish (2026-10-03). Sharing itself is SWI's own behaviour: `copy_term/2`
# shares ground subterms with the original, and a subterm met twice is shared in the copy
# (pl-copyterm.c, its marking table and `COPY_SHARE`) — so an implementation may return the SAME
# object for identical subterms (hash-consing), and the kernel must be correct when it does. The
# conformance suite runs a sharing implementation (`AltTerm{true}`, test/core_lang/alt_term.jl).

"""
    Kind

The four kinds of term: [`VAR`](@ref) (a variable), [`SYM`](@ref) (a symbol), [`GND`](@ref) (a
grounded host value) and [`EXPR`](@ref) (a compound: a sequence of children, head first).
"""
@enum Kind::UInt8 VAR SYM GND EXPR

@doc "A variable term. Its identity is [`var_key`](@ref)." VAR
@doc "A symbol term. Its identity is [`sym_key`](@ref)." SYM
@doc "A grounded term: a host value, compared only through [`gnd_equal`](@ref)." GND
@doc "A compound term: [`nchildren`](@ref) children, the head as child 1." EXPR

"""
    kind(t) -> Kind

Which of [`VAR`](@ref), [`SYM`](@ref), [`GND`](@ref), [`EXPR`](@ref) the term `t` is.
"""
function kind end

"""
    term_type(t) -> Type

The TERM TYPE `t` belongs to: the `T` that [`mk_var`](@ref) and [`mk_expr`](@ref) take, that
[`child`](@ref) returns, and that the kernel's containers hold (`Vector{T}`, `PL_local_data{T}`).
For one concrete struct (the reference [`Term`](@ref)) it is `typeof(t)`; for an abstract hierarchy
(Core's `Atom`) it is the abstract type, never the leaf `typeof(t)` names. Every implementation
defines it — there is no default, because `typeof(t)` is exactly the wrong answer for a hierarchy.
"""
function term_type end

"""
    nchildren(t) -> Int

The number of children of a compound term — the head counts. `0` for every non-[`EXPR`](@ref) term,
and for the empty expression `()`.
"""
function nchildren end

"""
    child(t, i::Int) -> term

Child `i` of a compound term, `1 ≤ i ≤ nchildren(t)`. The head is `child(t, 1)`; it may be any kind
of term, a variable or a compound included.
"""
function child end

"""
    sym_key(t) -> UInt64

The identity of a [`SYM`](@ref) term: equal exactly when the two symbols are the same symbol.
Process-local — never persist it.
"""
function sym_key end

"""
    sym_hash(t) -> UInt64

A hash of a [`SYM`](@ref) term that is the SAME IN EVERY PROCESS — derived from the symbol's name,
not from where it lives — for keys whose LAYOUT must be reproducible: the clause index keys atoms
and functors with it. Equal for the same symbol; distinct symbols MAY collide, so it is a key,
never an identity — identity is [`sym_key`](@ref). Added 2026-10-02 (user): with `sym_key` an
address, the index's bucket order and last-ulp speedups differed from run to run.
"""
function sym_hash end

"""
    var_key(t) -> UInt64

The identity of a [`VAR`](@ref) term: equal exactly when the two terms are the same variable.

WHO OWNS WHICH KEYS (user, 2026-10-03): a CALLER's variables have keys below
[`KERNEL_VAR_BASE`](@ref) (2^63); the top half belongs to the kernel, which takes the variables it
creates — the renamed variables of a clause, which can survive in an answer — from one process-wide
counter and never reuses a key in a process. An implementation's caller-facing variable constructor
must enforce the caller half (the reference type's [`var_term`](@ref) does); [`mk_var`](@ref) is the
raw constructor the kernel builds its own variables with, and checks nothing.
"""
function var_key end

"""
    KERNEL_VAR_BASE

`2^63`: variable keys at or above it are the kernel's, below it the caller's (see [`var_key`](@ref)).
"""
const KERNEL_VAR_BASE = UInt64(1) << 63

"""
    gnd_key(t) -> Union{UInt64, Nothing}

An index key for a [`GND`](@ref) term, or `nothing` when the value cannot be keyed consistently
with [`gnd_equal`](@ref) — and `nothing` means WILDCARD, never a shared bucket.

The law: `gnd_equal(a, b)` and both keys non-`nothing` ⇒ the keys are equal. Keys may collide for
unequal values (an index only narrows), but matching values must never key apart, or an index drops
answers. The key follows the implementation's [`gnd_equal`](@ref): the reference type's follows SWI's
identity ([`gnd_value_key`](@ref)); an implementation matching by `==` (Core's MeTTa terms) must key
by `==`, where `==`, `isequal` and `hash` disagree on `0.0`/`-0.0` and on every container.
"""
function gnd_key end

"""
    gnd_equal(a, b) -> Bool

Whether two [`GND`](@ref) terms match — that is, unify. Always a strict `Bool` (never `missing`),
and the ONLY place the kernel compares grounded values for matching.

The matching is the IMPLEMENTATION's to define. The reference type ([`Term`](@ref)) follows SWI-Prolog:
two grounded values match exactly when they are IDENTICAL ([`atomic_compare`](@ref) `== 0`) — `1` and
`1.0` do not unify, `0.0` and `-0.0` do not (floats compare by bit pattern), a NaN unifies with an
identical NaN. Core's MeTTa terms match by `==` instead and supply their own `gnd_equal` and
[`gnd_key`](@ref) (user, 2026-10-03: the kernel stays SWI-faithful; MeTTa's semantics live in Core's
implementation of this interface).
"""
function gnd_equal end

"""
    atomic_compare(a, b) -> Int

The standard order of two ATOMIC terms ([`SYM`](@ref) or [`GND`](@ref), in any combination):
`-1`, `0` or `1`. Total, and `0` exactly when `a` and `b` are IDENTICAL — the same symbol, or the
same host value (integers by value, as in SWI's single integer type; otherwise the same type and
`isequal`, and for IEEE floats the same bits). `1` and `1.0` are not identical, and their order is
`1.0` before `1` as in SWI-Prolog. The reference type's [`gnd_equal`](@ref) is this identity.

The classes follow SWI-Prolog's ladder: numbers, then strings, then atoms — the reserved symbols
before every text atom (`compareAtoms`). A grounded value of no SWI type ([`NUM_OTHER`](@ref)) sorts
as SWI's non-text blobs do: after every string, before `[]` and every text atom (`OTHER_BLOB_RANK`,
DIVERGES — SWI has no such value).

The implementation supplies this because only it can see names and values; the kernel derives
the rest of the standard order ([`compareStandard`](@ref)).
"""
function atomic_compare end

"""
    mk_var(T::Type, key::UInt64) -> T

A [`VAR`](@ref) term of type `T` with `var_key(mk_var(T, key)) == key` — the RAW constructor, which
the kernel builds its own variables (keys at or above [`KERNEL_VAR_BASE`](@ref)) with; it checks
nothing. A caller creating its own variables uses its type's checked constructor ([`var_term`](@ref)
for the reference type).
"""
function mk_var end

"""
    mk_expr(T::Type, children::Vector{T}) -> T

A compound term of type `T` with the given children, head first. Takes ownership of `children`:
the caller must not mutate the vector afterwards. It MAY return an existing compound identical
to the one asked for — shared subterms are permitted (see the header).
"""
function mk_expr end

# ── THE PROLOG LAYER (Q1, user 2026-10-03) ───────────────────────────────────────────────────────
# What the compiler and the built-ins need that MeTTa-shaped terms did not: constructors for symbols
# and grounded values, SWI-7's RESERVED SYMBOLS (pl-ressymbol.c) — `[]` above all — and numbers by
# their SEMANTIC kind. A reserved symbol is a [`SYM`](@ref) with a flag, not a kind of its own (user):
# upstream gives `[]` the atom tag and makes the blob type a property of the atom, so every site that
# asks `kind(t) === SYM` (indexing, functor heads, unification) stays right for `[]`; a site that
# needs TEXT asks [`is_reserved_symbol`](@ref). A BLOB atom (stream, clause reference, …: BLOB, D-0153)
# is the second flagged SYM; it has NO text at all, so `sym_text`, `sym_first_byte` and the default
# type's `sym_name` raise on it — a site that reads them asks [`is_blob`](@ref) first.

"""
    mk_sym(T::Type, name::Symbol) -> T

The TEXT atom `name`. `mk_sym(T, Symbol("[]"))` is the atom `'[]'`, NOT the empty list — that is
[`mk_nil`](@ref).
"""
function mk_sym end

"""
    mk_gnd(T::Type, v) -> T

The grounded value `v`, in CANONICAL form: a `Rational` whose denominator is 1 is stored as the
INTEGER (user, 2026-10-04). SWI keeps rationals canonical — swipl 10.1.16 reads `2r1` as `2`:
`2r1 == 2`, `integer(2r1)`, `compare(=, 2r1, 2)`, equal `term_hash` and `variant_sha1` (probed) — so
normalising once, here, makes identity, the standard order and every hash agree by construction.
(Julia's `Rational` is already reduced: `2//6` is `1//3`.)
"""
function mk_gnd end

"""
    mk_reserved_symbol(T::Type, name::Symbol) -> T

The RESERVED SYMBOL `name` (pl-ressymbol.c `textToReservedSymbol`): a [`SYM`](@ref) of the blob type
`reserved_symbol` — atomic but NOT an atom (`atom/1` is `isTextAtom`, pl-fli.h). Against the text
atom of the same name it has
* a different [`sym_key`](@ref) — they are two symbols, so `[] == '[]'` fails;
* the SAME [`sym_hash`](@ref) — upstream's atom hash is a hash of the TEXT, so `term_hash([])` and
  `term_hash('[]')` agree;
* in the standard order: after numbers and strings, BEFORE EVERY TEXT ATOM (`reserved_symbol.rank = 0`,
  "between normal blob and text", pl-ressymbol.c:97), two reserved symbols by `strcmp` of their names.
"""
function mk_reserved_symbol end

"""
    mk_blob(T::Type, handle::UInt64, type_name::Symbol, rank::Int) -> T

The BLOB atom of the non-text blob type `type_name` (pl-atom.c `lookupBlob`, pl-fli.h): a [`SYM`](@ref)
with no text, identified by `handle` (the kernel's atom word) and the type's `rank`
(`PL_register_blob_type`: non-text types -1, -2, … in registration order; `reserved_symbol` is 0, text
atoms >= 1). `handle` must fit in 45 bits and `rank` lie in -65535..-1, else `ArgumentError`. Atomic
but NOT an atom (`atom/1` is `isTextAtom`); `blob/2` answers the type name.
* [`sym_key`](@ref) is a function of handle AND rank, distinct from every text atom's and reserved
  symbol's, so a blob is only ever `==` to the blob of the same handle (and type); [`sym_hash`](@ref)
  is a hash of that key (upstream hashes a blob by its atom's `hash_value`, not by a text).
* In the standard order (pl-prims.c `compareAtoms`): atoms of two types by `type->rank` — a blob
  sorts after numbers and strings, BEFORE `[]` and every text atom, and two blob types by their ranks.
  **DIVERGES (D-0200, D-0149; representation): two blobs of ONE type compare by HANDLE (creation
  order).** Upstream uses the type's `compare` hook, else `memcmp` of the payload bytes then length; where
  upstream's payload is a C pointer (streams, clause references) the creation index stands in, and a
  `Term` has no link to the atom table to reach the payload of the others. Different types: by the ranks
  given to `mk_blob` (upstream's `type->rank` values); a released blob (`!name`) is identity only.
* [`sym_text`](@ref), [`sym_first_byte`](@ref) and the default type's `sym_name` throw on a blob.
"""
function mk_blob end

"""
    is_blob(t) -> Bool

Whether `t` is a blob atom ([`mk_blob`](@ref)); `false` for every term that is not a [`SYM`](@ref),
for text atoms and for reserved symbols.
"""
function is_blob end

# ORIGINAL (S13BUFRING): pl-atom.c makes a second atom of one text when the blob type is another text type.
"""
    mk_text_blob(T::Type, handle::UInt64, name::Symbol) -> T

A TEXT atom that is not the atom `mk_sym(T, name)`: one of a user's `PL_BLOB_TEXT` type, or a `ucs_text` atom of other bytes than
`textToAtom` makes. A [`SYM`](@ref) with the text `name` ([`sym_text`](@ref), [`sym_hash`](@ref), the standard order: the text
atom's, as pl-prims.c `compareAtoms` orders two text types by their text), whose identity ([`sym_key`](@ref)) is `handle`, the
kernel's atom word ([`text_blob_handle`](@ref)). [`is_blob`](@ref) is false: it is an atom to `atom/1`. `handle` fits in 45 bits,
else `ArgumentError`.
"""
function mk_text_blob end

"""
    is_text_blob(t) -> Bool

Whether `t` is a text atom known by its handle ([`mk_text_blob`](@ref)).
"""
function is_text_blob end

# ORIGINAL (S13DIVFLI3): the accessor of `mk_text_blob`'s handle; `blob_handle` is a non-text blob's alone.
"""
    text_blob_handle(t) -> UInt64

The text atom's handle (the atom word), as given to [`mk_text_blob`](@ref). `ArgumentError` on any other term, a blob included.
"""
function text_blob_handle end

# ORIGINAL (S13BUFRING): whether the symbol leads to its atom word without a lookup of its text.
"Whether the symbol `t` holds its atom word: [`blob_handle`](@ref) of a blob, [`text_blob_handle`](@ref) of a text blob."
has_blob_handle(t)::Bool = is_blob(t) || is_text_blob(t)

"""
    blob_type(t) -> Symbol

The blob type's name, as given to [`mk_blob`](@ref). `ArgumentError` on a term that is not a blob.
"""
function blob_type end

"""
    blob_handle(t) -> UInt64

The blob's handle (the atom word), as given to [`mk_blob`](@ref). `ArgumentError` on a term that is
not a blob.
"""
function blob_handle end

"""
    blob_rank(t) -> Int

The blob type's rank, as given to [`mk_blob`](@ref) (-1, -2, … in registration order).
`ArgumentError` on a term that is not a blob.
"""
function blob_rank end

"""
    sym_text(t) -> String

The TEXT of the [`SYM`](@ref) `t` (pl-atom.c, an atom's `name`, decoded): `"foo"` for `foo`,
`"[]"` for SWI-7's `[]` and for the text atom `'[]'` alike — the two differ by their blob type
([`is_reserved_symbol`](@ref)), not by their text (user, 2026-10-06, Q-AR7). The reader, the writer
and `charCode` need it (R1).

CONTRACT (NUL-ATOM-1): an atom whose text holds the character 0 is stored in its `Symbol` with each 0
written as the two bytes `C0 80` (a Julia `Symbol` cannot hold 0); `sym_text` DECODES that escape, so
`sym_text(mk_sym(T, _sym_of_text(s))) == s` for every `s` that is valid UTF-8 (the escape cannot occur
in valid UTF-8). A caller that reads a `Symbol` name directly (`sym_name`) sees the escape.
"""
function sym_text end

"""
    sym_first_byte(t) -> UInt8

The FIRST BYTE of the [`SYM`](@ref) `t`'s text, UTF-8 (pl-atom.c, `stringAtom(a)[0]`): `0x24` for
`'\$foo'`, `0x5b` for `[]` and `'[]'` alike (their text is one), `0xc3` for `'é'`, and `0x00` for the
empty atom `''` — the C string's terminator, which upstream reads there. It reads the byte IN PLACE:
allocation-free on the reference type, where [`sym_text`](@ref) builds a `String` (D-0140, 2026-10-24:
pl-wam.c `call_internal_det_foreign` tests a predicate name's first byte on every setup and cleanup
goal, twice per findall/3). Its judge in the conformance suite is the host name's first code unit.
For an atom whose text STARTS with the character 0 it answers `0x00` (the decoded text's first byte, as
upstream's `stringAtom(a)[0]`), not the escape's `0xc0` (NUL-ATOM-1).
"""
function sym_first_byte end

# ORIGINAL: the NUL escape of an atom's `Symbol` (NUL-ATOM-1; swipl-devel 18168e62 atoms carry a
# length, so `'a\0\b'` is one atom of three characters; a Julia `Symbol` cannot hold NUL:
# `Symbol("a\0b")` throws, measured 1.13.4).
# DIVERGES (representation, Julia forces it): the character 0 of an atom's text is written `C0 80` (the
# overlong NUL of Java's modified UTF-8) in the interface `Symbol`. EXACT: valid UTF-8 never holds `C0`.
# `sym_text` / `sym_first_byte` of both term types decode it, so no reader of an atom's text is
# aware of it. Invisible at Prolog level; the row: test/core_text/test_atom_nul_swipl.jl. The path
# to close: a term type whose atom value is not a `Symbol` (phase 2).
"The `Symbol` name of the atom whose text is `s`: each character 0 becomes the bytes `C0 80`."
function _sym_encode_text(s::String)::String
    cu = codeunits(s)
    n0 = 0
    for b in cu
        b === 0x00 && (n0 += 1)
    end
    n0 == 0 && return s                    # the common case: no copy
    out = Vector{UInt8}(undef, length(cu) + n0)
    j = 0
    for b in cu
        if b === 0x00
            out[j + 1] = 0xc0
            out[j + 2] = 0x80
            j += 2
        else
            j += 1
            out[j] = b
        end
    end
    return String(out)
end

# ORIGINAL: the NUL escape (NUL-ATOM-1), see `_sym_encode_text`.
"The text of the atom whose `Symbol` name is `s`: each `C0 80` becomes the character 0 (the inverse of `_sym_encode_text`)."
function _sym_decode_text(s::String)::String
    cu = codeunits(s)
    n = length(cu)
    n0 = 0
    i = 1
    while i <= n
        if cu[i] === 0xc0 && i < n && cu[i + 1] === 0x80
            n0 += 1
            i += 2
        else
            i += 1
        end
    end
    n0 == 0 && return s                    # the common case: no copy
    out = Vector{UInt8}(undef, n - n0)
    j = 0
    i = 1
    while i <= n
        if cu[i] === 0xc0 && i < n && cu[i + 1] === 0x80
            j += 1
            out[j] = 0x00
            i += 2
        else
            j += 1
            out[j] = cu[i]
            i += 1
        end
    end
    return String(out)
end

# ORIGINAL: the NUL escape (NUL-ATOM-1), see `_sym_encode_text`.
"The `Symbol` of the atom whose text is `s` (`mk_sym(T, _sym_of_text(s))`)."
_sym_of_text(s::String)::Symbol = Symbol(_sym_encode_text(s))

"""
    is_reserved_symbol(t) -> Bool

Whether `t` is a reserved symbol (pl-ressymbol.c `isReservedSymbol`); `false` for every term that
is not a [`SYM`](@ref).
"""
function is_reserved_symbol end

"""
    is_nil(t) -> Bool

Whether `t` is SWI-7's `[]` — the reserved symbol `[]` (pl-fli.c `PL_get_nil`, pl-inline `isNil`).
`false` for the text atom `'[]'` and for every term that is not a [`SYM`](@ref).
"""
function is_nil end

"""
    mk_nil(T::Type) -> T

SWI-7's `[]`: the reserved symbol `[]` (pl-fli.c `PL_put_nil`).
"""
mk_nil(::Type{T}) where {T} = mk_reserved_symbol(T, NIL_NAME)

"The name of SWI-7's `[]` (pl-atom.ih `ATOM_nil`)."
const NIL_NAME = Symbol("[]")

"""
    is_pair(t) -> Bool

Whether `t` is a LIST CELL (pl-fli.c `PL_is_pair`): a compound whose head is the TEXT atom `'[|]'`
— SWI-7's list constructor, `FUNCTOR_dot2` — with exactly two arguments, `[H|T]` and `'[|]'(H, T)`
alike. `false` for `'[|]'` with any other number of arguments, for a compound headed by `[]` or
`'[]'`, for a reserved symbol named `'[|]'`, for every compound whose head is not a symbol (a
`\$expr/n`, two arguments after its head or not), and for every term that is not a compound
(user, 2026-10-04).
"""
function is_pair end

"The name of SWI-7's list constructor `'[|]'` (pl-atom.ih `ATOM_dot`, retyped to `'[|]'` in SWI-7)."
const LIST_CONS_NAME = Symbol("[|]")

"""
    NumKind

A grounded value's PROLOG TYPE — the ONE place to look it up (user, 2026-10-04): a number by its
SEMANTIC kind, as SWI-Prolog's — [`NUM_INTEGER`](@ref) (any size), [`NUM_RATIONAL`](@ref),
[`NUM_FLOAT`](@ref) — a [`NUM_STRING`](@ref) (SWI's `TAG_STRING`), or [`NUM_OTHER`](@ref) for a
grounded value SWI has no type for; and [`NUM_NONE`](@ref) for every term that is not grounded (a
variable, a symbol, a compound). The standard order's classes follow it. Small vs big integer is
STORAGE, not a kind: [`integer_is_int64`](@ref) says which getter to use. A HEAD integer
is `H_SMALLINT` when it fits a tagged word and `H_MPZ` otherwise (pl-comp.c `compileArgument`,
probed in swipl 10.1.16); pl-comp.c's `is_portable_smallint` decides only body arithmetic.
"""
@enum NumKind::UInt8 NUM_NONE NUM_INTEGER NUM_RATIONAL NUM_FLOAT NUM_STRING NUM_OTHER

@doc "Not a grounded value: a variable, a symbol or a compound." NUM_NONE
@doc "An integer, of any size." NUM_INTEGER
@doc "A rational number that is not an integer (guaranteed by `mk_gnd`'s canonical form)." NUM_RATIONAL
@doc "A float (an IEEE double; narrower IEEE floats widen exactly)." NUM_FLOAT
@doc "A string — SWI's `TAG_STRING` (any `AbstractString` payload); its text: `string_value`." NUM_STRING
@doc """
A grounded value SWI has no type for (any other host value, a `BigFloat` included). The standard
order puts it last; in a head it is an `H_ATOM` until L2 compiles it as an opaque literal compared
by `gnd_equal` — `# DIVERGES` there, since SWI has no such case.
""" NUM_OTHER

"""
    number_kind(t) -> NumKind

The [`NumKind`](@ref) of `t`. Callers branch ONCE on it and then call the one typed getter that
kind has — [`int64_value`](@ref)/[`bigint_value`](@ref), [`rational_value`](@ref),
[`float_value`](@ref), [`string_value`](@ref) — so everything after the branch is type-stable.
"""
function number_kind end

"""
    string_value(t) -> String

The text of a [`NUM_STRING`](@ref); an `ArgumentError` for any other term.
"""
function string_value end

"""
    integer_is_int64(t) -> Bool

Whether `t` is an integer that fits an `Int64` — the small-integer path ([`int64_value`](@ref)).
"""
function integer_is_int64 end

"""
    int64_value(t) -> Int64

The value of an integer that fits an `Int64`; an `InexactError` for a larger one, an
`ArgumentError` for any other term.
"""
function int64_value end

"""
    bigint_value(t) -> BigInt

The value of an integer of any size; an `ArgumentError` for any other term.
"""
function bigint_value end

"""
    rational_value(t) -> Rational{BigInt}

The value of a [`NUM_RATIONAL`](@ref); an `ArgumentError` for any other term.
"""
function rational_value end

"""
    float_value(t) -> Float64

The value of a [`NUM_FLOAT`](@ref), bit for bit (`-0.0` and NaN payloads kept); an `ArgumentError`
for any other term.
"""
function float_value end

"""
    is_pointer_integer(t) -> Bool

Whether `t` is a POINTER INTEGER (swipl-devel 0bf03c7fb, pl-data.h `isPtrInt`): a [`NUM_INTEGER`](@ref)
that `PL_put_pointer` or `PL_unify_pointer` made. It is an integer for every type test and for
arithmetic (`int64_value` gives the address), and it is NEVER identical to the plain integer of the
same value: in the standard order it comes directly after it ([`atomic_compare`](@ref)), so it does
not unify with it ([`gnd_equal`](@ref)). False for every other term.
"""
function is_pointer_integer end

"""
    mk_pointer(T::Type, address::Int64) -> T

The pointer integer of `address` (see [`is_pointer_integer`](@ref)). It does not check that the
address fits a tagged word: `PL_put_pointer` does.
"""
function mk_pointer end

"""
    is_ground(t) -> Bool

Whether `t` contains no variable. This default walks the term; an implementation may answer from a
cached bit instead, and must then agree with [`is_ground_walk`](@ref).
"""
is_ground(t) = is_ground_walk(t)

"""
    is_ground_walk(t) -> Bool

Groundness recomputed by walking `t` through the interface — the reference [`is_ground`](@ref)
must agree with.
"""
function is_ground_walk(t)::Bool
    k = kind(t)
    k === VAR && return false
    k === EXPR || return true
    # an agenda, not recursion: a term can be nested deeper than the Julia stack (R1d: SWI's
    # read_deep units read 80,000 levels)
    agenda = term_type(t)[t]
    while !isempty(agenda)
        u = pop!(agenda)
        for i in 1:nchildren(u)
            c = child(u, i)
            kc = kind(c)
            kc === VAR && return false
            kc === EXPR && push!(agenda, c)
        end
    end
    return true
end
