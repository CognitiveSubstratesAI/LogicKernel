# UPSTREAM: swipl-devel src/pl-prims.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-prims.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-termwalk.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-prims.c: ported (statistics keys 7675aa45 e776534b 38281d6b commit 1, backport 8b24de91; compareAtoms 2db0c03a unreachable in the kernel, architecture.md); pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value.
# THE STANDARD ORDER OF TERMS — SWI-Prolog's `compareStandard` and the chain under it, under the
# same names: compareStandard → compare_std → compare_fast → do_compare → compare_primitives /
# compare_functors, and the leaf comparisons compareAtoms, compareStrings, compare_neq_floats,
# compare_mixed_float_rational. Upstream's order (pl-prims.c, `compare_std` comment and the tag
# values in pl-data.h):
#
#     Var @< AttVar @< Number @< String @< Atom @< Compound
#     numbers by value (on a float/integer tie the float first), atoms and strings by character
#     codes, compounds by arity, then name, then arguments left to right.
#
# Terms are reached ONLY through the term interface (src/term_interface.jl), so this works for any
# implementation. Where the interface model differs from SWI's cells, the function says DIVERGES.
#
# UNIFICATION (the second half of this file) — pl-prims.c's `do_unify` and the predicates on it: `=`,
# `\=`, `unify_with_occurs_check/2`, `?=`, `unifiable/3`, with the `occurs_check` flag's three modes
# and the cyclic-term links that let rational trees unify. Bindings are made with `Trail!` and
# undone with `Undo!` to a `Mark` (src/pl-inline.jl), in the local data (src/pl-global.jl), which
# every function takes EXPLICITLY where upstream reaches `LD` implicitly. As upstream, unification
# does NOT undo on failure: partial bindings stay until the caller undoes to its mark — in SWI,
# backtracking does that.
#
# The standard order comes in two entries: without `ld`, for RESOLVED terms (finite trees: the fast
# walk is always the answer), and with `ld` (V5a), under bindings, where a term can be a rational
# tree — upstream's cyclic machinery (`linkTermsCyclic` in `do_compare`, `compare_descend`,
# `is_acyclic`) is ported there.
#
# CMP_MODE_PARTIAL (`partial_compare/3`) is ported on the CELLS only (`compare_primitives_cells` and the
# `_cells` walk above it, which report the first undecided pair through their `cul` argument as
# upstream's `c1`/`c2`): the value-level walk of this section decides finite resolved trees and never
# answers `CMP_UNDECIDED`.
#
# The `incomparable` flag's `error` value is ported (CHEAPROWS4: `compare_std_cells`, `compareStandard_cells`,
# `compareStandardOrder_cells`, `raiseIncomparable_cells`, `CMP_ERROR`); no code yet, deliberately: the
# stack-overflow retry loops. (An attributed variable orders as a variable — `compare_primitives`, AV3, row av18; unification binds it and wakes its hooks — AV3/AV4.)

# ── results and modes (pl-incl.h `cmp_t`/`cmpex_t`, pl-prims.c `cmp_mode`) ───────────────────────
"Standard-order result: the first term sorts before the second (pl-incl.h `CMP_LESS`)."
const CMP_LESS = -1
"Standard-order result: the terms are identical (pl-incl.h `CMP_EQUAL`)."
const CMP_EQUAL = 0
"Standard-order result: the first term sorts after the second (pl-incl.h `CMP_GREATER`)."
const CMP_GREATER = 1
# PORT: pl-incl.h CMPEX_LESS
"`cmpNumbers`' less (pl-incl.h `cmpex_t`)."
const CMPEX_LESS = -1
# PORT: pl-incl.h CMP_ERROR
"A comparison that raised an exception (pl-incl.h `CMP_ERROR`; the `incomparable` flag's `error` value): below `CMP_LESS`, so a caller tests it before `rc < 0`."
const CMP_ERROR = -2
# PORT: pl-incl.h CMPEX_EQUAL
"`cmpNumbers`' equal (pl-incl.h `cmpex_t`)."
const CMPEX_EQUAL = 0
# PORT: pl-incl.h CMPEX_GREATER
"`cmpNumbers`' greater (pl-incl.h `cmpex_t`)."
const CMPEX_GREATER = 1
"Equality-mode result: the terms differ, order not computed (pl-incl.h `CMP_NOTEQ`)."
const CMP_NOTEQ = 2
"Partial-mode result: the comparison reached a variable, so binding it may change the order (pl-incl.h `CMP_UNDECIDED`)."
const CMP_UNDECIDED = 3
"`compare_primitives` result: both terms are compound — descend (pl-incl.h `CMP_COMPOUND`)."
const CMP_COMPOUND = -3
"Mode: only decide equal / not equal (`==/2`) — pl-prims.c `CMP_MODE_EQUAL`."
const CMP_MODE_EQUAL = 0
"Mode: the full standard order (`compare/3`, `@</2`) — pl-prims.c `CMP_MODE_ORDER`."
const CMP_MODE_ORDER = 1
"Mode: the standard order, refusing to decide a comparison that involves a variable (`partial_compare/3`) — pl-prims.c `CMP_MODE_PARTIAL`."
const CMP_MODE_PARTIAL = 2

_sign(x::Integer)::Int =
    if x < 0
        CMP_LESS
    elseif x > 0
        CMP_GREATER
    else
        CMP_EQUAL
    end

# ── leaf comparisons ─────────────────────────────────────────────────────────────────────────────

# PORT: pl-prims.c compareAtoms
"""
    compareAtoms(a::Symbol, b::Symbol) -> Int

Atoms by their text: byte-wise, then shorter first (pl-prims.c `compareAtoms`, the text-blob
branch). The order of the two names' bytes is that order for text without NUL (`Base.cmp` on two
`Symbol`s is `strcmp`). An atom whose text holds the character 0 is stored with `C0 80` in its
`Symbol` (NUL-ATOM-1, term_interface.jl), and the byte `C0` is not in valid UTF-8 text, so the byte
order is wrong only where the first differing byte of the two names is `C0`: there the two
characters are decoded (`_compare_nul_atoms`: the character 0 is below every other character,
above the end of the text), so the order is the text's, as upstream's `memcmp` of the bytes then
the lengths (test_bips.pl `zero_codes`). The form is the audit's (D-1200 (2)): find the FIRST
DIFFERING BYTE, and only when either differing byte is `C0` decode; else the byte order stands, so
text without the character 0 costs one extra byte test. (The audit's second case, an equal prefix
that ends inside a `C0 80` pair, cannot differ at the next byte: both names hold `80` after a `C0`.)
Allocation-free: the names are read in place (`jl_symbol_name`, NUL-terminated), no `String` is built.
A bench against the plain `strcmp` is owed.
"""
function compareAtoms(a::Symbol, b::Symbol)::Int
    a === b && return CMP_EQUAL
    pa = Base.unsafe_convert(Ptr{UInt8}, a)
    pb = Base.unsafe_convert(Ptr{UInt8}, b)
    GC.@preserve a b begin
        i = 1
        while true                                      # the first differing byte; the names end in a 0 byte
            x = unsafe_load(pa, i)
            y = unsafe_load(pb, i)
            if x !== y
                (x === 0xc0 || y === 0xc0) && return _compare_nul_atoms(x, y)
                return x < y ? CMP_LESS : CMP_GREATER   # a name's terminator (0) is below every byte
            end
            x === 0x00 && return CMP_EQUAL
            i += 1
        end
    end
end

# The decode path of `compareAtoms`: the first differing bytes `x`, `y` of two names, one of them `C0` (the first byte of a
# `C0 80` pair, the character 0). The character at that place is read from its first byte: `C0` is the character 0, the
# terminator (0) is the end of the text, below the character 0, any other byte is a character above it (x != y and one is `C0`, so xv != yv; UTF-8's lead-byte
# order is the code point order, the equal prefix ends on a character boundary).
function _compare_nul_atoms(x::UInt8, y::UInt8)::Int
    xv = x === 0xc0 ? 0 : (x === 0x00 ? -1 : Int(x))
    yv = y === 0xc0 ? 0 : (y === 0x00 ? -1 : Int(y))
    return xv < yv ? CMP_LESS : CMP_GREATER
end

# The whole of pl-prims.c `compareAtoms`, for an implementation's `atomic_compare` (Q1, 2026-10-03):
# an atom is its name and whether it is a reserved symbol — the two blob types a kernel term can
# have. DIVERGES: upstream reads the blob type from the atom handle; released blobs and the other
# blob types (streams, clause references, wide text) do not exist here.
"""
    compareAtoms(a::Symbol, a_reserved::Bool, b::Symbol, b_reserved::Bool) -> Int

Two atoms in the standard order (pl-prims.c `compareAtoms`): of ONE blob type, by that type's
order — reserved symbols by `compareReservedSymbol` (`strcmp`), text atoms by their text (the
two-argument method); of two types, by the types' RANK — a reserved symbol (rank 0) before every
text atom, so `[]` sorts before `''`.
"""
function compareAtoms(a::Symbol, ra::Bool, b::Symbol, rb::Bool)::Int
    if ra == rb                                         # a1->type == a2->type
        return ra ? compareReservedSymbol(a, b) : compareAtoms(a, b)
    end
    r1 = ra ? RESERVED_SYMBOL_RANK : TEXT_ATOM_RANK     # SCALAR_TO_CMP(a1->type->rank, …)
    r2 = rb ? RESERVED_SYMBOL_RANK : TEXT_ATOM_RANK
    return _sign(r1 - r2)
end

"""
    compareAtomsBlob(rank_a::Int, key_a::UInt64, rank_b::Int, key_b::UInt64) -> Int

Two atoms of which at least one is a BLOB, in the standard order (pl-prims.c `compareAtoms`): of two
types, by `type->rank` (non-text blob types -1, -2, …, reserved symbol 0, text >= 1 — the rank of a
non-blob is `RESERVED_SYMBOL_RANK` / `TEXT_ATOM_RANK`); of one type (equal rank), by the key.
DIVERGES (D-0200, D-0149; representation): upstream orders two atoms of one blob type by the type's
`compare` or by memcmp of the payload (a C pointer for streams and clause references), which a `Term`
(no atom-table link) cannot do — the key's handle, i.e. creation order, stands in.
"""
function compareAtomsBlob(ra::Int, ka::UInt64, rb::Int, kb::UInt64)::Int
    ra != rb && return _sign(ra - rb)
    return ka == kb ? CMP_EQUAL : (ka < kb ? CMP_LESS : CMP_GREATER)
end

# PORT: pl-prims.c compareStrings
"""
    compareStrings(a::AbstractString, b::AbstractString) -> Int

Strings by character codes (pl-prims.c `compareStrings`).
"""
compareStrings(a::AbstractString, b::AbstractString)::Int = _sign(cmp(a, b))

"The NaN payload (significand bits) — upstream `NaN_value`."
_nan_value(f::Base.IEEEFloat)::UInt64 =
    UInt64(reinterpret(Unsigned, f) & Base.significand_mask(typeof(f)))
_nan_value(::AbstractFloat)::UInt64 = UInt64(0)

# PORT: pl-prims.c compare_neq_floats
"""
    compare_neq_floats(f1, f2) -> Int

Two floats already known not to be bit-identical, which therefore may not compare equal
(pl-prims.c `compare_neq_floats`): NaN sorts before every number, two NaNs by payload and then
sign, otherwise by value, and on a numeric tie (only `-0.0` vs `0.0`) the negative zero first.
"""
function compare_neq_floats(f1::AbstractFloat, f2::AbstractFloat)::Int
    if isnan(f1)
        if isnan(f2)
            n1, n2 = _nan_value(f1), _nan_value(f2)
            n1 < n2 && return CMP_LESS
            n1 > n2 && return CMP_GREATER
            signbit(f1) != signbit(f2) && return signbit(f1) ? CMP_LESS : CMP_GREATER
            return CMP_EQUAL
        end
        return CMP_LESS
    elseif isnan(f2)
        return CMP_GREATER
    end
    f1 < f2 && return CMP_LESS
    f1 > f2 && return CMP_GREATER
    return signbit(f1) ? CMP_LESS : CMP_GREATER
end

# PORT: pl-prims.c compare_mixed_float_rational
"""
    compare_mixed_float_rational(x::Real, y::Real) -> Int

A float against an integer or rational (pl-prims.c `compare_mixed_float_rational`): a NaN float
sorts first, otherwise by value, and on a tie THE FLOAT FIRST — so `1.0` sorts before `1`.
"""
function compare_mixed_float_rational(x::Real, y::Real)::Int
    rc = if x isa AbstractFloat && isnan(x)
        CMP_LESS
    elseif y isa AbstractFloat && isnan(y)
        CMP_GREATER
    else
        if x < y
            CMP_LESS
        elseif x > y
            CMP_GREATER
        else
            CMP_EQUAL
        end
    end
    rc == CMP_EQUAL && (rc = x isa AbstractFloat ? CMP_LESS : CMP_GREATER)
    return rc
end

# ── the walk ─────────────────────────────────────────────────────────────────────────────────────

"Variables, atomic terms, compounds: the order of the three groups (pl-data.h tag order)."
_tag_rank(k::Kind)::Int =
    if k === VAR
        0
    elseif k === EXPR
        2
    else
        1
    end

# PORT: pl-prims.c compare_primitives
# DIVERGES: upstream orders atomic cells by their tags itself; the interface hides payloads, so two
# atomic terms are ordered by the implementation's `atomic_compare`, which must follow the same
# ladder — numbers < strings < atoms, an atom by its blob type's rank (`compareAtoms`) — with ONE
# addition SWI has no counterpart for: a grounded value of no SWI type (NUM_OTHER) sorts as a
# non-text blob, after strings and before `[]` and every text atom (`OTHER_BLOB_RANK`,
# src/pl-ressymbol.jl).
"""
    compare_primitives(t1, t2, mode::Int) -> Int

One step of the walk (pl-prims.c `compare_primitives`): variables before atomic terms before
compounds; two variables by [`var_key`](@ref); two atomic terms by [`atomic_compare`](@ref); two
compounds → `CMP_COMPOUND`, meaning "descend".
"""
function compare_primitives(t1, t2, mode::Int)::Int
    t1 === t2 && return CMP_EQUAL               # w1 == w2: the same term (a variable: itself)
    k1, k2 = kind(t1), kind(t2)
    r1, r2 = _tag_rank(k1), _tag_rank(k2)
    if r1 != r2
        mode == CMP_MODE_EQUAL && return CMP_NOTEQ
        return r1 < r2 ? CMP_LESS : CMP_GREATER
    end
    if r1 == 0
        a, b = var_key(t1), var_key(t2)
        a == b && return CMP_EQUAL
        return mode == CMP_MODE_EQUAL ? CMP_NOTEQ : (a < b ? CMP_LESS : CMP_GREATER)
    elseif r1 == 1
        c = atomic_compare(t1, t2)
        if c == 0                               # two different atoms of one order are not `==` (TAG_ATOM: CMP_NOTEQ)
            differ = k1 === SYM && k2 === SYM && sym_key(t1) != sym_key(t2)
            return mode == CMP_MODE_EQUAL && differ ? CMP_NOTEQ : CMP_EQUAL
        end
        return mode == CMP_MODE_EQUAL ? CMP_NOTEQ : _sign(c)
    end
    return CMP_COMPOUND
end

# PORT: pl-prims.c compare_functors
# DIVERGES: a SWI functor is a name plus an arity. Below a symbol head the functor is that name and
# arity (children - 1); any other compound has the functor `$expr/n` (Q2, src/pl-ressymbol.jl), n
# its children. By arity, as upstream; at one arity `$expr` sorts before every symbol name. Two
# symbol names — and two `$expr` — are left to the walk, which compares the head as child 1 first:
# the order upstream gets by comparing the names here.
"""
    compare_functors(t1, t2, mode::Int) -> Int

Two compounds by functor (pl-prims.c `compare_functors`): arity first, then `\$expr/n` before a
symbol head. `CMP_EQUAL` means "compare the children", head first.
"""
function compare_functors(t1, t2, mode::Int)::Int
    off1, a1 = _comp_shape(t1)
    off2, a2 = _comp_shape(t2)
    if a1 == a2
        off1 == off2 && return CMP_EQUAL
        mode == CMP_MODE_EQUAL && return CMP_NOTEQ
        return off1 < off2 ? CMP_LESS : CMP_GREATER     # `$expr/n` (offset 1) first
    end
    mode == CMP_MODE_EQUAL && return CMP_NOTEQ
    return a1 < a2 ? CMP_LESS : CMP_GREATER
end

# PORT: pl-prims.c do_compare
"""
    do_compare(t1, t2, mode::Int) -> Int

Compare two compounds of the same shape child by child, left to right, depth first, with an
explicit agenda instead of recursion (pl-prims.c `do_compare` over a `term_agendaLR`) — so a deep
term cannot overflow the stack. The first difference decides.
"""
function do_compare(t1, t2, mode::Int)::Int
    T = term_type(t1)
    agenda = Tuple{T, T, Int}[(t1, t2, 1)]           # (left, right, next child index)
    while !isempty(agenda)
        a, b, i = agenda[end]
        if i > nchildren(a)
            pop!(agenda)
            continue
        end
        agenda[end] = (a, b, i + 1)
        c1, c2 = child(a, i), child(b, i)
        rc = compare_primitives(c1, c2, mode)
        if rc == CMP_COMPOUND
            rc = compare_functors(c1, c2, mode)
            rc == CMP_EQUAL || return rc
            push!(agenda, (c1, c2, 1))
        elseif rc != CMP_EQUAL
            return rc
        end
    end
    return CMP_EQUAL
end

# PORT: pl-prims.c compare_fast
"""
    compare_fast(t1, t2, mode::Int) -> Int

One walk over both terms (pl-prims.c `compare_fast`): decide at the top if the terms are not both
compound, otherwise compare shapes and then the children with [`do_compare`](@ref).
"""
function compare_fast(t1, t2, mode::Int)::Int
    rc = compare_primitives(t1, t2, mode)
    rc == CMP_COMPOUND || return rc
    rc = compare_functors(t1, t2, mode)
    rc == CMP_EQUAL || return rc
    return do_compare(t1, t2, mode)
end

# PORT: pl-prims.c compare_std
# DIVERGES: no cyclic-term fallback (`compare_descend`) — interface terms are finite trees, so the single fast walk is always the answer.
"""
    compare_std(t1, t2, mode::Int) -> Int

The standard-order comparison in `mode` (pl-prims.c `compare_std`).
"""
function compare_std(t1, t2, mode::Int)::Int
    return compare_fast(t1, t2, mode)
end

# PORT: pl-prims.c compareStandard
"""
    compareStandard(t1, t2, eq::Bool = false) -> Int

The standard order of terms (pl-prims.c `compareStandard`, Prolog `compare/3`): `-1`, `0` or `1`.
`0` exactly when the terms are identical — the same variables, identical atomic terms (see
[`atomic_compare`](@ref)) and the same structure. With `eq = true` it only decides equality and
returns `0` or `CMP_NOTEQ` (`2`), skipping the ordering work (`==/2`).

Both terms must be of ONE term type ([`term_type`](@ref)), or it throws an `ArgumentError`.
"""
function compareStandard(t1, t2, eq::Bool=false)::Int
    term_type(t1) === term_type(t2) || throw(
        ArgumentError(
            "compareStandard: terms of two term types, $(term_type(t1)) and $(term_type(t2))"
        )
    )
    return compare_std(t1, t2, eq ? CMP_MODE_EQUAL : CMP_MODE_ORDER)
end

"`compare_descend_cells` result: no order exists between the two terms (pl-incl.h `CMP_INCOMPARABLE`)."
const CMP_INCOMPARABLE = 4

# PORT: pl-prims.c skip_list as skip_list_cells
# DIVERGES: on a LOCATION (L1d step 9); returns the tail dereferenced, `(length, kind, word, pos)` as
# `_deref_loc` gives it (`pos` the location itself for a word in a slot), where upstream writes
# `*tailp`. The cycle check compares the two cells' WORDS (`*checkCell == *currentCell`), so two cells that hold the same
# list compound meet, as upstream's do.
"The length of the list at location `l` and its dereferenced tail (pl-prims.c `skip_list`)."
function skip_list_cells(
    ld::PL_local_data{T}, l::Int
)::Tuple{Int, UInt8, word, Int} where {T}
    k, w, p = _deref_loc(ld, l)
    p = p > 0 ? p : l
    _is_list_word(ld, k, w) || return (0, k, w, p)
    length = 0
    currentCell = p                                         # checkCell = currentCell = l
    checkWord = w                                           # *checkCell
    lam = 0
    power = 1
    while true
        k, w, currentCell = _deref_loc(ld, valPtr(w) + 2)      # TailList(currentCell); deRef
        length += 1
        (!_is_list_word(ld, k, w) || checkWord == w) && break  # !isList(*currentCell) || *checkCell == *currentCell
        lam += 1
        if power == lam
            checkWord = w                                   # checkCell = currentCell
            power *= 2
            lam = 0
        end
    end
    return (length, k, w, currentCell)
end

# ORIGINAL: pl-data.h `isList(w)` on a dereferenced location's `(kind, word)`: a `'[|]'/2` compound.
@inline _is_list_word(ld::PL_local_data, k::UInt8, w::word)::Bool =
    k == DU_WORD && _is_gcompound(w) && ld.gstack[valPtr(w)] == ld.functor_dot2

# PORT: pl-prims.c lengthList
"The length of the list term reference `list` holds; -1 if it is not one, -2 if partial (pl-prims.c)."
function lengthList(ld::PL_local_data{T}, list::term_t, errors::Bool)::Int where {T}
    length, k, w, _ = skip_list_cells(ld, -(list + 1))     # on the cells (L1e e4)
    k == DU_WORD && w == ld.atom_nil_w && return length    # isNil(*tail)
    errors && PL_error(ld, ERR_TYPE, mk_sym(T, :list), list)
    return k == DU_CELL ? -2 : -1                       # isVar(*tail) ? -2 : -1
end

# ── numbervars (pl-prims.c), since R1e's write_canonical ────────────────────────────────────────

# PORT: pl-incl.h av_action
"What `numberVars` does with an attributed variable (pl-incl.h `av_action`)."
@enum av_action::UInt8 begin
    AV_BIND
    AV_SKIP
    AV_ERROR
end

# PORT: pl-incl.h NV_ERROR
"`numberVars`' result when it raised an error (pl-incl.h)."
const NV_ERROR = -1

# PORT: pl-incl.h nv_options
# DIVERGES: the functor is its name (every `'$VAR'/1`); `singletons` and `numbered_check` are
# `Int`s as upstream's (`singletons` takes 0, 1 and 2 in `numberVars`).
"The options of `numberVars` (pl-incl.h `nv_options`)."
mutable struct nv_options{T}
    functor::T                      # Functor to use ($VAR/1): its name
    offset::Int                     # offset
    on_attvar::av_action            # How to handle attvars
    singletons::Int                 # Write singletons as $VAR('_')
    numbered_check::Bool            # Check for already numbered
end

# PORT: pl-prims.c ALREADY_NUMBERED
"`do_number_vars`' code: a `'\$VAR'(N)` with `N` past the start (pl-prims.c)."
const ALREADY_NUMBERED = -10
# PORT: pl-prims.c CONTAINS_ATTVAR
"`do_number_vars`' code: an attributed variable under `AV_ERROR` (pl-prims.c)."
const CONTAINS_ATTVAR = -11
# PORT: pl-prims.c REPRESENTATION_ERROR
"`do_number_vars`' code: a number past the tagged range (pl-prims.c)."
const REPRESENTATION_ERROR = -12

# PORT: pl-prims.c NV_EINTR
"`do_number_vars`' code: signals are pending (pl-prims.c)."
const NV_EINTR = -13



# ── numbervars on the CELLS (L1d step 7a; the workspace's L1_plan/stageL1d_design.md §3g) ─────────
# Upstream's walk on locations: a variable cell is bound (`bindConst`, trailed) to a `'$VAR'(N)` laid
# out at gTop, its argument a WORD — so the singletons passes rewrite the ones made "ourselves" (above
# the mark's globaltop: upstream's address test) in place, untrailed, as upstream; a visited compound
# is MARKed on its functor cell (`visitedWord_cells`, on `ld.cycle_vstack`), cleared by `unvisit_marked_cells`.

# PORT: pl-prims.c do_number_vars as do_number_vars_cells
# DIVERGES: on locations (`_deref_loc`'s), the one-sided cell agenda (`ld.walk_agenda`); `gtop` is the
# mark's `globaltop` (upstream passes the mark; positions, so "at or above the old top" is `> gtop`);
# `fw` the functor word of `options.functor/1` and `anon`/`var` the atom words of `_` and `var`
# (upstream: `options->functor`, `ATOM_anonvar`, `ATOM_var`). `numbered_check` reads a tagged integer
# (a value-table integer is past the tagged range: upstream's "cannot be bigger"). An attributed
# variable (AV5, pl-prims.c:3252-3263) follows `on_attvar`: skipped, `CONTAINS_ATTVAR`, or bound with
# `bindConst` (its hook runs at the next wakeup point, row hk20). `overflowCode(2)` when the two
# cells of a `'$VAR'/1` do not fit the modelled size (`hasGlobalSpace(2)`, pl-prims.c:3268):
# `numberVars` makes room and walks again. `NV_EINTR` with a signal pending at every 32768th compound of a
# `singletons` walk (pl-prims.c:3293): `numberVars` handles it and walks again.
"Number the variables of the term at location `l` from `n` on the cells: the next number, or a code below 0 (pl-prims.c `do_number_vars`)."
function do_number_vars_cells(
    ld::PL_local_data{T}, l::Int, options::nv_options{T}, n::Int, gtop::Int, fw::word,
    anon::word, var::word
)::Int where {T}
    a = ld.walk_agenda
    start = n
    progress = 0

    initCellAgenda!(a, 1, l)                                # initTermAgenda(&agenda, 1, p)
    while true
        q = nextCellAgendaNoDeRef!(a)
        q == 0 && break
        k, w, p = _deref_loc(ld, q)                         # nextTermAgenda: deRef(p)
        if k == DU_CELL || k == DU_ATTVAR                   # canBind(*p)
            if k == DU_ATTVAR                               # if ( isAttVar(*p) ) (AV5)
                if options.on_attvar == AV_SKIP             #   case AV_SKIP: continue
                    continue
                elseif options.on_attvar == AV_ERROR        #   case AV_ERROR:
                    n = CONTAINS_ATTVAR                     #     n = CONTAINS_ATTVAR; goto out
                    break
                end                                         #   case AV_BIND: break
            end
            if !hasGlobalSpace(ld, 2)                       # if ( !hasGlobalSpace(2) )
                n = Int(overflowCode(ld, 2))                #   n = overflowCode(2); goto out
                break
            end
            if options.singletons != 0
                arg = anon                                  # a[1] = ATOM_anonvar
            else
                v = n + options.offset
                if !(PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT) # valInt(a[1]) != v
                    n = REPRESENTATION_ERROR
                    break                                   # goto out
                end
                arg = consInt(v)                            # a[1] = consInt(v)
                n += 1
            end
            c = _alloc_compound!(ld, fw, 1)                 # a = gTop; a[0] = functor; gTop += 2
            ld.gstack[c + 1] = arg
            bindConst(ld, p, consPtr(c, TAG_COMPOUND | STG_GLOBAL))   # bindConst(p, v): an attvar wakes (AV5)
        elseif k == DU_WORD && _is_gcompound(w)             # isTerm(*p)
            c = valPtr(w)
            if options.singletons != 0 && (progress += 1) % 32768 == 0 &&
                is_signalled_unblocked(ld)                  # is_signalled() && !LD->critical
                n = NV_EINTR
                break                                       # goto out
            end
            if ld.gstack[c] == fw                           # f->definition == options->functor
                if c > gtop                                 # new one we created ourselves
                    if options.singletons != 0
                        ap = c + 1                          # Word p = &f->arguments[0]
                        if options.singletons == 1
                            if ld.gstack[ap] == anon
                                v = n + options.offset
                                if !(PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT)
                                    n = REPRESENTATION_ERROR
                                    break
                                end
                                ld.gstack[ap] = var         # *p = ATOM_var
                                n += 1
                            end
                        else
                            if ld.gstack[ap] == var
                                ld.gstack[ap] = consInt(n + options.offset)   # *p = consInt(v)
                                n += 1
                            end
                        end
                    end
                    continue
                else
                    ka, wa, _ = _deref_loc(ld, c + 1)       # deRef(p)
                    if options.numbered_check && ka == DU_VALUE && isTaggedIntW(wa)
                        if valInt(wa) >= start
                            n = ALREADY_NUMBERED
                            break
                        end
                    end
                    (ka == DU_CELL || (ka == DU_WORD && _is_gcompound(wa))) ||
                        continue                            # number '$VAR'(_) only
                end
            end

            # do_number:
            options.singletons == 0 && visitedWord_cells(ld, c) && continue    # visited(f)
            pushWorkCellAgenda!(a, arityFunctor(ld.functors, ld.gstack[c]), c + 1)
        end
    end

    clearCellAgenda!(a)                                     # out:
    return n
end

# PORT: pl-prims.c numberVars
# DIVERGES: on the CELLS (L1d step 7a, `do_number_vars_cells`); the functor word of `options.functor/1`
# looked up here (upstream's caller passes `PL_new_functor(name, 1)`). `CONTAINS_ATTVAR` raises
# `type_error(free_of_attvar, T)` (AV5: `on_attvar` = error, rows nv01, nv02).
# On an overflow code the numbering is undone, `makeMoreStackSpace` makes room and the walk runs
# again from the term reference (pl-prims.c:3428).
"Number the variables of term reference `t` from `n`: the next number, or `NV_ERROR` with the error raised (pl-prims.c)."
function numberVars(
    ld::PL_local_data{T}, t::term_t, options::nv_options{T}, n::Int
)::Int where {T}
    if !(PLMINTAGGEDINT <= n <= PLMAXTAGGEDINT)     # inTaggedNumRange(n)
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :tagged_integer))
        return NV_ERROR
    end

    options.offset = n
    fw = lookupFunctorDef(ld.functors, _atom_word!(ld, options.functor), 1)
    anon = _atom_word!(ld, mk_sym(T, :_))           # ATOM_anonvar
    var = _atom_word!(ld, mk_sym(T, :var))          # ATOM_var

    while true                                      # for(;;)
        m = Mark(ld)
        # initvisited(): `ld.cycle_vstack` is empty between walks
        rc = do_number_vars_cells(ld, -(t + 1), options, 0, m.globaltop, fw, anon, var)
        unvisit_marked_cells(ld)                    # unvisit()
        if rc >= 0                                  # all ok
            DiscardMark(ld, m)
            if options.singletons != 0
                options.singletons = 2
                rc2 = do_number_vars_cells(
                    ld, -(t + 1), options, 0, m.globaltop, fw, anon, var
                )
                unvisit_marked_cells(ld)            # unvisit()
                if rc2 == NV_EINTR                  # (options->singletons stays 2, as in the C)
                    Undo!(ld, m)
                    DiscardMark(ld, m)
                    PL_handle_signals(ld) < 0 && return NV_ERROR
                    @assert !is_signalled(ld)
                    continue
                end
                @assert rc == rc2
            end
            return rc + options.offset
        elseif rc == CONTAINS_ATTVAR
            DiscardMark(ld, m)
            PL_error(ld, ERR_TYPE, mk_sym(T, :free_of_attvar), t)
            return NV_ERROR
        elseif rc == ALREADY_NUMBERED
            DiscardMark(ld, m)
            PL_error(
                ld, "", 0, "already numbered", ERR_PERMISSION, mk_sym(T, :numbervars),
                mk_sym(T, :term), t
            )
            return NV_ERROR
        elseif rc == REPRESENTATION_ERROR
            DiscardMark(ld, m)
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :tagged_integer))
            return NV_ERROR
        elseif rc == NV_EINTR
            Undo!(ld, m)
            DiscardMark(ld, m)
            PL_handle_signals(ld) < 0 && return NV_ERROR
            @assert !is_signalled(ld)
            continue
        else                                        # default: an overflow code
            Undo!(ld, m)
            DiscardMark(ld, m)
            # numberVars: if ( !makeMoreStackSpace(rc, ALLOW_GC|ALLOW_SHIFT) )
            makeMoreStackSpace(ld, boolex_t(rc), ALLOW_GC | ALLOW_SHIFT) ||
                return NV_ERROR
        end
    end
end

# PORT: pl-prims.c numbervar_options
"The options of numbervars/4 (pl-prims.c `numbervar_options`)."
const numbervar_options = (
    PL_option_t(:attvar, OPT_ATOM),
    PL_option_t(:functor_name, OPT_ATOM),
    PL_option_t(:singletons, OPT_BOOL)
)

# PORT: pl-prims.c numbervars as pl_numbervars4_va
# DIVERGES: the options' values are returned by `PL_scan_options` (see there), the defaults applied
# to `nothing`; the functor is its name (`nv_options`); `PL_is_acyclic` on the cells (L1d step 3).
# numbervars/4 only: numbervars(+Term, +Functor, +Start, -End) — the comment's older form — is not
# this predicate's (upstream's A2 is always Start).
"numbervars(+Term, +Start, -End, +Options): number Term's variables from Start, End the next number (pl-prims.c)."
function pl_numbervars4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    name = mk_sym(T, Symbol("\$VAR"))             # ATOM_isovar
    av = mk_sym(T, :error)                          # ATOM_error
    singletons = false

    t = PL_copy_term_ref(ld, A1)

    n = PL_get_intptr_ex(ld, A2)
    n === nothing && return FFALSE
    endt = A3
    options = A4

    vals = PL_scan_options(ld, options, 0, "numbervar_option", numbervar_options)
    vals === nothing && return FFALSE
    vals[1] === nothing || (av = vals[1]::T)
    vals[2] === nothing || (name = vals[2]::T)
    vals[3] === nothing || (singletons = vals[3]::Bool)

    on_attvar = if sym_key(av) == sym_key(mk_sym(T, :error))
        AV_ERROR
    elseif sym_key(av) == sym_key(mk_sym(T, :skip))
        AV_SKIP
    elseif sym_key(av) == sym_key(mk_sym(T, :bind))
        AV_BIND
    else
        return if PL_error(ld, ERR_DOMAIN, mk_sym(T, :numbervar_option), options)
            FTRUE
        else
            FFALSE
        end
    end

    if singletons                                   # Hack
        is_acyclic_cells(ld, -(A1 + 1)) || (singletons = false)
    end

    opts = nv_options{T}(name, 0, on_attvar, singletons ? 1 : 0, false)  # numbered_check = false
    n = numberVars(ld, t, opts, n)
    n != NV_ERROR && return PL_unify_int64(ld, endt, n) ? FTRUE : FFALSE

    return FFALSE
end

# PORT: pl-prims.c var_number as pl_var_number2_va
# (PRED_IMPL("var_number", 2, var_number, 0))
# The argument is read as `writeNumberVar` reads it (src/pl-write.jl): its dereferenced location; an
# attributed variable is neither an atom nor an integer, so it fails as upstream's `isAtom`/`isInteger` do.
"`var_number(@Term, -VarNumber)`: `Term` is `'\$VAR'(N)` with `N` an integer or an atom; `VarNumber` is `N` (pl-prims.c)."
function pl_var_number2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    k, w, _ = _deref_loc(ld, -(A1 + 1))                      # Word p = valTermRef(t); deRef(p)
    if k == DU_WORD && _is_gcompound(w)                      # isTerm(*p)
        f = valPtr(w)                                        # Functor f = valueTerm(*p)
        isovar1 = lookupFunctorDef(
            ld.functors, _atom_word!(ld, mk_sym(T, Symbol("\$VAR"))), 1
        )                                                    # FUNCTOR_isovar1
        if ld.gstack[f] == isovar1                           # f->definition == FUNCTOR_isovar1
            ka, wa, _ = _deref_loc(ld, f + 1)                # Word a = &f->arguments[0]; deRef(a)
            if (ka == DU_WORD && isAtomW(wa)) ||             # isAtom(*a)
                (ka == DU_VALUE && (isTaggedIntW(wa) || isInteger(_indirect_value(ld, wa))))   # isInteger(*a)
                return PL_unify_atomic(ld, A2, _loc_atomic(ld, ka, wa)) ? FTRUE : FFALSE
            end
        end
    end

    return FFALSE
end

# ═════════════════════════════════════════════════════════════════════════════════════════════════
# UNIFICATION (pl-prims.c)
# ═════════════════════════════════════════════════════════════════════════════════════════════════

# ── cyclic terms (O_CYCLIC) ──────────────────────────────────────────────────────────────────────
# Bart Demoen's algorithm, as pl-prims.c describes it: before unifying the arguments of two
# compounds, link the first to the second; a compound met again resolves through its link, and a
# pair that resolves to ONE compound is already being unified — so `X = f(X), Y = f(Y), X = Y`
# terminates. Links are reset whether the unification succeeds or fails. (`initCyclic` only sets a
# segstack's unit size upstream; the function below does nothing.) On the cells: `_link_cells!`,
# `_exit_cycles!`, `_cycle_root` (below).

# PORT: pl-prims.c initCyclic
# DIVERGES: nothing to set. Upstream sets the unit size of the chunked stack `LD->cycle.lstack`; here the
# links are `ld.cycle_cells`, a vector of Int, which has no unit size. The function answers `nothing` and
# leaves every engine field as it was (the walks `assert` the vector is empty where upstream calls it).
"Prepare the stack of cycle links (pl-prims.c `initCyclic`): upstream sets the unit size of `cycle.lstack`; here there is nothing to set."
function initCyclic(ld::PL_local_data)::Nothing
    return nothing
end

# ── unify ────────────────────────────────────────────────────────────────────────────────────────
# PORT: pl-prims.c unify_simple_ptrs
# DIVERGES: on two CONSTANT terms — since L1f f3 its one caller is the VM's constant test
# (`_unify_const_loc`: a clause's literal against an atom's or a value word's term), and a term
# variable can be bound nowhere (the cells are the only store: `unify_simple_cells` binds), so the
# variable arms are gone. "The same cell" (`t1 == t2`) is `===`; atomic data: a symbol by `sym_key`
# (upstream: the same word), a grounded value by the term type's `gnd_equal` (upstream: the same
# word, or `equalIndirect` on the bits — the reference type's `gnd_equal` is that identity).
"""
Unify two constant terms (pl-prims.c): `BOOLEX_TRUE` when they are the same constant, else
`BOOLEX_FALSE`; `DO_COMPOUND` when both are compounds.
"""
function unify_simple_ptrs(ld::PL_local_data{T}, t1::T, t2::T)::boolex_t where {T}
    if t1 === t2
        return BOOLEX_TRUE
    end
    k1 = kind(t1)
    if k1 !== kind(t2)                              # tagex(w1) != tagex(w2)
        return BOOLEX_FALSE
    end
    if k1 === SYM
        return sym_key(t1) == sym_key(t2) ? BOOLEX_TRUE : BOOLEX_FALSE
    elseif k1 === GND
        return gnd_equal(t1, t2) ? BOOLEX_TRUE : BOOLEX_FALSE
    end
    return DO_COMPOUND
end

# ── unification on the CELLS (L1c sub-commit 4: the hot half of L1d) ─────────────────────────────
# Upstream's `Word` pointer is a LOCATION here: a global position (`loc > 0`), or a local-stack slot
# (`loc = -i` for slot `i`; term reference `t` is slot `t + 1`). A slot holds a reference to a cell, an
# atom or compound word, its side value, or 0, an unbound variable (S13LV1: read, bound, trailed and
# undone here; B_VOID and L_VOID leave one, S13LV5). Upstream's local stack lies above its global stack
# (`_loc_before`) and a variable binds the younger to the older, so a local cell points at a
# global one and never the reverse (user, 2026-10-15; test_unify_cells.jl pins it). A slot's side
# value (`SLOT_VALUE`, D-0024's indirect) is always ground and reads as a VALUE, its side word
# (`_side_word`, f3-1); since L1f f3 every location dereferences to a cell or a word.
"`_deref_loc`: an unbound variable, at the location returned: a global cell, or a slot (negative; S13LV1)."
const DU_CELL = 0x01
"`_deref_loc`: an atom or a compound word, returned."
const DU_WORD = 0x02
"`_deref_loc`: a VALUE word (returned): a value-table word whose entry is a value, in the cell at the position, a tagged integer (L1d step 4; in a slot, position 0), or a slot's grounded side value as its side word (`_side_word`, f3-1; position 0)."
const DU_VALUE = 0x03
"`_deref_loc`: an ATTRIBUTED VARIABLE (AV1; pl-data.h `TAG_ATTVAR`): its word, in the cell at the position returned — `canBind` but not `isVar` (pl-data.h); every caller decides which of the two it asks, as upstream's word tests do."
const DU_ATTVAR = 0x04

# ORIGINAL: upstream's `deRef` (pl-data.h) on a LOCATION (above); the result says what was found,
# as the word tests on `*p` do after upstream's `deRef`. Since AV1 (audit D-0122 condition 1) the last
# branch ASSERTS a known kind: an attributed variable is `DU_ATTVAR`, a value-table word `DU_VALUE`, and
# any other word an internal error — before AV1 every unknown word was read as a value-table word.
"Location `loc` dereferenced: `(kind, word, position)`, see `DU_*` (pl-data.h `deRef`)."
@inline function _deref_loc(
    ld::PL_local_data{T}, loc::Int
)::Tuple{UInt8, word, Int} where {T}
    if loc < 0
        w = ld.slots[-loc]
        while tagex(w) == (TAG_REFERENCE | STG_LOCAL)                   # a reference to a slot: `protect_var`, `term_variables_to_termv_cells`, `free_variables_loop_cells`
            loc = -unRef(w)
            w = ld.slots[-loc]
        end
        if !isRef(w)
            w == SLOT_VALUE && return (DU_VALUE, _side_word(-loc), 0)  # a side value (f3-1, D-0110)
            (isAtomW(w) || _is_gcompound(w)) && return (DU_WORD, w, 0)
            isTaggedIntW(w) && return (DU_VALUE, w, 0)                  # L1d step 4
            if _is_vword(w)                                             # L1e e1: a value-table word
                return (DU_VALUE, w, 0)
            end
            isVar(w) && return (DU_CELL, word(0), loc)                  # an unbound local variable (S13LV1), last: the bound words pay nothing
            throw(_slot_word_error(w))
        end
        p = unRef(w)
    else
        p = loc
    end
    while true
        c = ld.gstack[p]
        isVar(c) && return (DU_CELL, word(0), p)
        if isRef(c)
            p = unRef(c)
        elseif isAtomW(c) || _is_gcompound(c)
            return (DU_WORD, c, p)
        elseif isTaggedIntW(c)                      # a small integer (L1d step 4)
            return (DU_VALUE, c, p)
        elseif isAttVar(c)                          # an attributed variable (AV1)
            return (DU_ATTVAR, c, p)
        else                                        # a value-table word, asserted (AV1)
            # pl-trie.c:1768 (trie_lookup_abstract) leaves `consTagged(var_number, TAGEX_VAR)` in a variable's
            # cell; is_acyclic (pl-trie.c:1822) reads it as ph_acyclic_mark does, `deRef(p); isTerm(*p)`, and
            # deRef (pl-data.h) follows only references: a numbered trie variable is not a term.
            tagex(c) == TAGEX_VAR && return (DU_CELL, word(0), p)
            _is_vword(c) || throw(_cell_word_error(p, c))
            return (DU_VALUE, c, p)
        end
    end
end

# PORT: pl-termwalk.c nextTermAgenda as nextCellAgenda!
# DIVERGES: the local data is the argument (`_deref_loc` reads its cells); the answer is `_deref_loc`'s `(kind, word, position)` of the
# next location, `nothing` where upstream returns NULL. Lives here, after `_deref_loc`: src/pl-termwalk.jl is included before the
# local data is defined.
"The next location of agenda `a`, dereferenced as `_deref_loc` does, or `nothing` when it is done (pl-termwalk.c `nextTermAgenda`)."
function nextCellAgenda!(
    ld::PL_local_data{T}, a::cell_agenda
)::Union{Nothing, Tuple{UInt8, word, Int}} where {T}
    p = nextCellAgendaNoDeRef!(a)                           # p = nextTermAgendaNoDeRef(a)
    p == 0 && return nothing                                # return NULL
    return _deref_loc(ld, p)                                # deRef(p)
end

# PORT: pl-termwalk.c nextTermAgendaLRS as nextCellAgendaLRS!
# DIVERGES: as `nextCellAgenda!`: the local data is the argument, the answer is the pair of `_deref_loc`'s `(kind, word, position)`, or
# `nothing` where upstream returns false (then `arg` is -1: the walk is over and must not be asked again, as upstream's). Lives here for the
# same reason. The compounds are positions of functor cells, so argument `arg` (0-based) is at `left + 1 + arg`.
"The next pair of arguments of agenda `a`, dereferenced; calls `pop` for each pair of compounds that ended; `nothing` when done (pl-termwalk.c)."
function nextCellAgendaLRS!(
    ld::PL_local_data{T}, a::cell_agendaLRS{D, P}
)::Union{Nothing, NTuple{2, Tuple{UInt8, word, Int}}} where {T, D, P}
    while a.work.arg == a.work.arity
        w = a.work
        a.pop(w.left, w.right, w.data)
        a.work = aNodeLRS{D}(w.left, w.right, -1, w.arity, w.data)      # a->work.arg = -1
        isempty(a.stack) && return nothing                              # !popSegStack: return false
        a.work = pop!(a.stack)
    end
    w = a.work
    lp = _deref_loc(ld, w.left + 1 + w.arg)                 # deRef2(&a->work.left->arguments[a->work.arg], p)
    rp = _deref_loc(ld, w.right + 1 + w.arg)
    a.work = aNodeLRS{D}(w.left, w.right, w.arg + 1, w.arity, w.data)   # a->work.arg++
    return (lp, rp)
end

# ORIGINAL (L1c-6; SPLIT in AV1b, as upstream's two tests): `deRef(p); canBind(*p)` for slot `i` on the
# WORDS — I_VAR's and I_NONVAR's test (pl-vmi.c): an unbound cell or an attributed variable is a variable.
"Whether slot `i`, dereferenced, is unbound or attributed (pl-vmi.c I_VAR's `canBind`, on the words)."
@inline function _slot_can_bind(ld::PL_local_data{T}, i::Int)::Bool where {T}
    k, _, _ = _deref_loc(ld, -i)
    return k == DU_CELL || k == DU_ATTVAR                   # canBind(*p)
end

# ORIGINAL (L1c-6; SPLIT in AV1b): `deRef(p); isVar(*p)` for slot `i` on the WORDS — I_CATCH's and
# I_CALLCLEANUP's test (pl-vmi.c): only an unbound cell; an attributed variable is not `isVar`.
"Whether slot `i`, dereferenced, is an unbound cell (pl-vmi.c I_CATCH's `isVar`, on the words)."
@inline function _slot_is_var(ld::PL_local_data{T}, i::Int)::Bool where {T}
    k, _, _ = _deref_loc(ld, -i)
    return k == DU_CELL                                     # isVar(*p)
end

# ORIGINAL: `ARGP` as a location for `do_unify_cells`: a slot or a global cell.
"The location `ARGP` points at."
@inline _argp_loc(a::argp_t)::Int = a.form == ARGP_SLOT ? -(a.pos + 1) : a.pos

# PORT: pl-incl.h hasGlobalSpace
# (pl-incl.h:2660: `hasStackSpace(n,0)`; the two constants are in src/pl-alloc.jl)
# DIVERGES: without `hasStackSpace`'s test on the vector: the callers here allocate with `allocGlobalCells!`, which grows it.
"Whether `n` cells fit the modelled size of the global stack, with the room to bind on it and on the trail (pl-incl.h)."
@inline hasGlobalSpace(ld::PL_local_data, n::Int)::Bool =
    _hasGlobalSpace(ld, n + BIND_GLOBAL_SPACE) && _hasTrailSpace(ld, BIND_TRAIL_SPACE)

# PORT: pl-incl.h overflowCode
"The stack that has no room when `hasGlobalSpace(ld, n)` is false: `GLOBAL_OVERFLOW` or `TRAIL_OVERFLOW` (pl-incl.h)."
@inline overflowCode(ld::PL_local_data, n::Int)::boolex_t =
    _hasGlobalSpace(ld, n + BIND_GLOBAL_SPACE) ? TRAIL_OVERFLOW : GLOBAL_OVERFLOW

# PORT: pl-prims.c unify_simple_ptrs as unify_simple_cells
# DIVERGES: on dereferenced locations. Two unbound variables: the HIGHER one (`_loc_before`: by position, a slot above every
# cell) is bound to the lower's reference (upstream: by address, "always point downwards"), and two
# local ones both to a fresh global cell (S13LV1). A value-table word is upstream's indirect:
# shared by binding, two compared by the term type's `gnd_equal` (`equalIndirect`: SWI's identity in
# the reference type, `1 = 1.0` fails). An attributed variable (AV2): a plain variable is bound to a
# reference to it, as upstream's `makeRefG`; an attributed variable against anything else is
# `assignAttVar` (AV3), bound with a wakeup. Where the cells or the trail entries do not fit the answer is
# `overflowCode(0)`, as upstream's.
"Unify two dereferenced locations when neither is a compound; `DO_COMPOUND` when both are, an overflow code when the cells of a binding do not fit (pl-prims.c)."
function unify_simple_cells(
    ld::PL_local_data{T}, k1::UInt8, w1::word, p1::Int, k2::UInt8, w2::word, p2::Int
)::boolex_t where {T}
    if k1 == DU_CELL
        if k2 == DU_CELL
            p1 == p2 && return BOOLEX_TRUE          # t1 == t2
            if _loc_before(p2, p1)                  # if ( t1 > t2 ) SWAPW(t1, t2)
                p1, p2 = p2, p1
            end
            if p1 < 0                               # if ( t1 > lBase ): both local
                ld.gTop + 1 >= _globalMax(ld) && return GLOBAL_OVERFLOW     # if ( gTop+1 >= gMax ) return GLOBAL_OVERFLOW
                v = allocGlobalCells!(ld, 1)        # v = gTop++; setVar(*v)
                _bind_const!(ld, p1, makeRefG(v))   # Trail(t1, makeRefG(v))
                _bind_const!(ld, p2, makeRefG(v))   # Trail(t2, makeRefG(v))
                return BOOLEX_TRUE
            end
            _bind_const!(ld, p2, makeRefG(p1))      # Trail(t2, makeRefG(t1)): always point downwards
            return BOOLEX_TRUE
        end
        if k2 == DU_ATTVAR                          # if ( isAttVar(w2) ) w2 = makeRefG(t2)
            _bind_const!(ld, p1, makeRefG(p2))      # Trail(t1, w2)
            return BOOLEX_TRUE
        end
        _bind_const!(ld, p1, _value_word!(ld, w2))  # Trail(t1, w2) (a side word: its value's word, f3-1)
        return BOOLEX_TRUE
    end
    if k2 == DU_CELL
        if k1 == DU_ATTVAR                          # if ( isAttVar(w1) ) w1 = makeRefG(t1)
            _bind_const!(ld, p2, makeRefG(p1))      # Trail(t2, w1)
            return BOOLEX_TRUE
        end
        _bind_const!(ld, p2, _value_word!(ld, w1))  # Trail(t2, w1)
        return BOOLEX_TRUE
    end
    (k1 == DU_ATTVAR && k2 == DU_ATTVAR && p1 == p2) && return BOOLEX_TRUE   # t1 == t2: the same attvar
    if k1 == DU_ATTVAR                              # if ( isAttVar(w1) )
        hasGlobalSpace(ld, 0) || return overflowCode(ld, 0) # if ( !hasGlobalSpace(0) ) return overflowCode(0)
        assignAttVar(ld, p1, (k2, w2, p2))          # assignAttVar(t1, t2)
        return BOOLEX_TRUE
    end
    if k2 == DU_ATTVAR                              # if ( isAttVar(w2) )
        hasGlobalSpace(ld, 0) || return overflowCode(ld, 0) # if ( !hasGlobalSpace(0) ) return overflowCode(0)
        assignAttVar(ld, p2, (k1, w1, p1))          # assignAttVar(t2, t1)
        return BOOLEX_TRUE
    end
    w1 == w2 && return BOOLEX_TRUE
    k1 == k2 || return BOOLEX_FALSE                 # tagex(w1) != tagex(w2)
    if k1 == DU_VALUE
        # two small integers that are not the same word are two values (L1d step 4: upstream's
        # `tagex(w1) != tagex(w2)` for a tagged pair with `w1 != w2`); else equalIndirect, by the
        # term type's `gnd_equal` (a tagged integer against an indirect number: its term)
        (isTaggedIntW(w1) && isTaggedIntW(w2)) && return BOOLEX_FALSE
        return if gnd_equal(_value_term(ld, w1), _value_term(ld, w2))
            BOOLEX_TRUE
        else
            BOOLEX_FALSE
        end
    end
    (_is_gcompound(w1) && _is_gcompound(w2)) && return DO_COMPOUND   # tag(w1) == TAG_COMPOUND
    return BOOLEX_FALSE                             # two atoms, or an atom and a compound
end

# PORT: pl-prims.c linkTermsCyclic as _link_cells!
# DIVERGES: the functor word is SAVED beside the position: Q2's `$expr/n` unifies with `f/k`
# (different functor words), so `exitCyclic`'s `*p = *unRef(*p)` would give it the other's.
"Link compound `p1` to compound `p2` for the cycle check: its functor cell a reference (pl-prims.c)."
function _link_cells!(ld::PL_local_data, p1::Int, p2::Int)::Nothing
    push!(ld.cycle_cells, p1)                       # pushSegStack(&LD->cycle.lstack, p1, Word)
    push!(ld.cycle_saved, ld.gstack[p1])
    ld.gstack[p1] = makeRefG(p2)                    # *p1 = makeRefG(p2)
    return nothing
end

# PORT: pl-prims.c exitCyclic as _exit_cycles!
"Restore every linked functor cell, the last link first (pl-prims.c)."
function _exit_cycles!(ld::PL_local_data)::Nothing
    while !isempty(ld.cycle_cells)
        ld.gstack[pop!(ld.cycle_cells)] = pop!(ld.cycle_saved)   # *p = *unRef(*p)
    end
    return nothing
end

"Compound `p` with its cycle links followed (`do_unify`: `while ( isRef(f1->definition) ) f1 = unRef(…)`)."
@inline function _cycle_root(ld::PL_local_data, p::Int)::Int
    while true
        c = ld.gstack[p]
        isRef(c) || return p
        p = unRef(c)
    end
end

# DIVERGES: upstream's `f1->definition != f2->definition` on the functor WORDS, plus Q2 (user,
# 2026-10-04): `$expr/n` (a compound whose head is not a symbol; src/pl-ressymbol.jl) unifies with
# ANY compound of n children, child by child, heads included — against `f/k` (k + 1 == n) the head
# pair is the first argument cell against `f`'s atom word, decided at once, then the k argument
# pairs; against another `$expr/n` every argument pair.
"""
The functor test of `do_unify_cells`: push the argument pairs of the compounds at `p1` and `p2`
(Q2's head pair unified at once); `BOOLEX_FALSE` when they cannot unify, `GLOBAL_OVERFLOW` when the head pair's
binding does not fit.
"""
function _push_compound_pair!(
    ld::PL_local_data{T}, a::cell_agendaLR, p1::Int, p2::Int
)::boolex_t where {T}
    f1 = ld.gstack[p1]
    f2 = ld.gstack[p2]
    if f1 == f2                                     # f1->definition == f2->definition
        n = arityFunctor(ld.functors, f1)
        n == 0 || pushWorkCellAgendaLR!(a, n, p1, p2, 1)
        return BOOLEX_TRUE
    end
    n1 = arityFunctor(ld.functors, f1)
    n2 = arityFunctor(ld.functors, f2)
    e1 = nameFunctor(ld.functors, f1) == ld.atom_dexpr
    e2 = nameFunctor(ld.functors, f2) == ld.atom_dexpr
    if e1 && !e2                                    # (X a…) = f(…): X = f, then the arguments
        n1 == n2 + 1 || return BOOLEX_FALSE
        k, w, p = _deref_loc(ld, p1 + 1)
        rc = unify_simple_cells(ld, k, w, p, DU_WORD, nameFunctor(ld.functors, f2), 0)
        rc == BOOLEX_TRUE || return rc
        n2 == 0 || pushWorkCellAgendaLR!(a, n2, p1 + 1, p2, 1)
        return BOOLEX_TRUE
    elseif e2 && !e1
        n2 == n1 + 1 || return BOOLEX_FALSE
        k, w, p = _deref_loc(ld, p2 + 1)
        rc = unify_simple_cells(ld, DU_WORD, nameFunctor(ld.functors, f1), 0, k, w, p)
        rc == BOOLEX_TRUE || return rc
        n1 == 0 || pushWorkCellAgendaLR!(a, n1, p1, p2 + 1, 1)
        return BOOLEX_TRUE
    end
    return BOOLEX_FALSE                             # two `$expr` of different arity, or f/n ≠ g/m
end

# PORT: pl-prims.c do_unify as do_unify_cells
# DIVERGES: on locations (above); the agenda holds pairs of global positions (`cell_agendaLR`); a
# cycle link overwrites the compound's functor cell with a reference to the other's, as upstream's,
# the word saved beside it (`_link_cells!`, Q2). Both compounds are linked on EVERY pair, as
# upstream links every pair (a link is one word write).
# SYNC: 11.1.0. Upstream split it to keep the agenda out of the C stack frame of a simple unification: `do_unify_compound` is the part after
# `DO_COMPOUND` here (the agenda is `ld.ucell_agenda`, no part of a frame), and `unify_simple`, the inlined copy of `unify_simple_ptrs`, is
# `unify_simple_cells`.
"""
    do_unify_cells(ld, l1, l2) -> boolex_t

Unify the terms at locations `l1` and `l2` (pl-prims.c `do_unify`): bind cells, trailed below the
mark bar; walk compounds argument by argument with the cell agenda; link compound pairs so that
rational trees terminate. Does NOT undo on failure. `GLOBAL_OVERFLOW` when the cells of a binding do not fit:
`unify_ptrs_cells` makes room and unifies again.
"""
function do_unify_cells(ld::PL_local_data{T}, l1::Int, l2::Int)::boolex_t where {T}
    k1, w1, p1 = _deref_loc(ld, l1)                 # deRef(t1)
    k2, w2, p2 = _deref_loc(ld, l2)                 # deRef(t2)
    rc = unify_simple_cells(ld, k1, w1, p1, k2, w2, p2)
    rc != DO_COMPOUND && return rc

    f1 = valPtr(w1)                                 # Functor f1 = valueTerm(*t1)
    f2 = valPtr(w2)
    agenda = ld.ucell_agenda
    initCellAgendaLR!(agenda, 0, 0, 0, 1)
    @assert isempty(ld.cycle_cells)                 # initCyclic()
    rc = _push_compound_pair!(ld, agenda, f1, f2)   # f1->definition != f2->definition
    if rc != BOOLEX_TRUE
        clearCellAgendaLR!(agenda)
        _exit_cycles!(ld)
        return rc
    end
    _link_cells!(ld, f1, f2)                        # linkTermsCyclic(f1, f2)

    while true
        found, a1, a2 = nextCellAgendaLR!(agenda)
        found || break
        k1, w1, p1 = _deref_loc(ld, a1)
        k2, w2, p2 = _deref_loc(ld, a2)
        rc = unify_simple_cells(ld, k1, w1, p1, k2, w2, p2)
        rc == BOOLEX_TRUE && continue
        rc == BOOLEX_FALSE && break
        rc != DO_COMPOUND && break                  # an overflow code
        rc = BOOLEX_TRUE

        f1 = _cycle_root(ld, valPtr(w1))            # O_CYCLIC: the links followed
        f2 = _cycle_root(ld, valPtr(w2))
        f1 == f2 && continue

        rc = _push_compound_pair!(ld, agenda, f1, f2)   # f1->definition != f2->definition: rc = false
        rc == BOOLEX_TRUE || break
        _link_cells!(ld, f1, f2)
    end

    clearCellAgendaLR!(agenda)
    _exit_cycles!(ld)
    return rc
end

# PORT: pl-prims.c raw_unify_ptrs as raw_unify_cells
"Unify two locations under the local data's `occurs_check` flag (pl-prims.c)."
function raw_unify_cells(ld::PL_local_data{T}, l1::Int, l2::Int)::boolex_t where {T}
    flag = ld.prolog_flag_occurs_check
    flag == OCCURS_CHECK_FALSE && return do_unify_cells(ld, l1, l2)
    return unify_with_occurs_check_cells(ld, l1, l2, flag)   # on the cells since L1d step 2
end

# PORT: pl-prims.c unify_ptrs as unify_ptrs_cells
# DIVERGES: on locations; answers a Bool: where upstream's caller passes `ALLOW_RETCODE` ours calls `raw_unify_cells`. `flags`
# is `ALLOW_SHIFT` when the caller gives none: such a caller holds positions that a collection would move. Only a global
# position rides a temporary handle over the collection: a slot does not move.
"""
    unify_ptrs_cells(ld, l1, l2, flags=ALLOW_SHIFT) -> Bool

Unify two locations (pl-prims.c `unify_ptrs`), making room as `flags` allow and unifying again when a stack is full: `false` is
failure or a raised exception. Does not undo on failure.
"""
function unify_ptrs_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int, flags::Int=ALLOW_SHIFT
)::Bool where {T}
    while true                                      # for(;;)
        rc = raw_unify_cells(ld, l1, l2)
        rc == BOOLEX_TRUE && return true            # if ( rc >= 0 ) return rc;
        rc == BOOLEX_FALSE && return false

        l1 > 0 && PushPtr!(ld, l1)                  # Stack overflow: PushPtr(t1); PushPtr(t2)
        l2 > 0 && PushPtr!(ld, l2)
        rc2 = makeMoreStackSpace(ld, rc, flags)
        l2 > 0 && (l2 = PopPtr!(ld))                # PopPtr(t2); PopPtr(t1)
        l1 > 0 && (l1 = PopPtr!(ld))
        rc2 || return false
    end
end

# ── is_acyclic on CELLS (L1d step 3; the workspace's L1_plan/stageL1d_design.md) ─────────────────
# THE BITS (user, 2026-10-16: name them): a word is tag (bits 0-2, TAG_MASK) | storage (bits 3-4,
# STG_MASK; bit 5 is the VARIANT_BIT) | MARK_MASK (bit 6) | FIRST_MASK (bit 7) | payload from bit LMASK_BITS = 8.
# A functor word keeps its arity at bits 8-12 (F_ARITY_BITS = 5) and its index above; a cycle link (`_link_cells!`) is a
# reference word, its position also from bit 8. So ACYCLIC_TEMP_MASK = FIRST_MASK (bit 7) and
# ACYCLIC_PERM_MASK = MARK_MASK (bit 6) are free in every word: `arityFunctor`/`indexFunctor` shift
# past them, `isFunctor`/`tagex` read bits 0-5, `isRef`/`tag` bits 0-2. THE ORDER (upstream: do_compare
# exits its links before compare_std calls is_acyclic): no cycle link may be in place while the marks
# are — a linked functor cell holds a reference, not its functor; asserted at the entry.
"ACYCLIC_TEMP_MASK (pl-prims.c): a functor cell whose term chain is being walked (= FIRST_MASK)."
const ACYCLIC_TEMP_MASK = FIRST_MASK
"ACYCLIC_PERM_MASK (pl-prims.c): a functor cell known to start no cycle (= MARK_MASK)."
const ACYCLIC_PERM_MASK = MARK_MASK

# PORT: pl-prims.c ph_acyclic_mark as ph_acyclic_mark_cells
# DIVERGES: positions for upstream's `Functor`s — a chain's `head` and `tail` are the compounds'
# positions, `p` the location of the argument to resume (0: NULL); the chains' segstack is
# `ld.acyclic_chains`, reused. A compound of no arguments ends a chain (upstream reads its
# `arguments - 1`). No MEMORY_OVERFLOW.
"""
    ph_acyclic_mark_cells(ld, top) -> Int

Whether the compound at global position `top` is acyclic (pl-prims.c `ph_acyclic_mark`): `1` yes,
`0` no. Leaves marks on the functor cells for `ph_acyclic_unmark_cells`.
"""
function ph_acyclic_mark_cells(ld::PL_local_data{T}, top::Int)::Int where {T}
    stack = ld.acyclic_chains                               # agenda.stack
    empty!(stack)
    work = (top, top, 0)                                    # agenda.work: (head, tail, p)
    head = top
    tail = top
    pv = 0
    while true
        f = ld.gstack[tail]
        if (f & ACYCLIC_TEMP_MASK) != 0                     # is_acyclic_temp(&tail->definition)
            if (f & ACYCLIC_PERM_MASK) == 0
                empty!(stack)
                return 0
            end
            @goto end_of_chain
        end
        ld.gstack[tail] = f | ACYCLIC_TEMP_MASK             # set_acyclic_temp
        arity = arityFunctor(ld.functors, f)
        if arity > 1
            new_workspace = false
            iter = tail                                     # iter = tail: `tail` moves on below, `iter` not
            for i in arity:-1:2
                k, w, _ = _deref_loc(ld, iter + i - 1)      # p = iter->arguments + i - 2; deRef(p)
                if k == DU_WORD && _is_gcompound(w)         # isTerm(*p)
                    push!(stack, work)
                    if !new_workspace
                        work = (head, tail, iter + arity)   # agenda.work.p = iter->arguments + arity-1
                        head = tail = valPtr(w)
                        new_workspace = true
                    else
                        work = (valPtr(w), valPtr(w), 0)
                    end
                end
            end
            new_workspace && continue
        end
        arity == 0 && @goto end_of_chain
        pv = tail + arity                                   # p = tail->arguments + arity-1
        @label process_p
        k, w, _ = _deref_loc(ld, pv)
        if k == DU_WORD && _is_gcompound(w)
            tail = valPtr(w)
            continue
        end
        @label end_of_chain
        head == top && return 1
        iter = head
        while iter != tail                                  # set_acyclic_perm along the chain
            g = ld.gstack[iter]
            ld.gstack[iter] = g | ACYCLIC_PERM_MASK
            _, wi, _ = _deref_loc(ld, iter + arityFunctor(ld.functors, g))
            iter = valPtr(wi)
        end
        ld.gstack[tail] |= ACYCLIC_PERM_MASK
        head, tail, p = work
        @assert !isempty(stack) "ph_acyclic_mark_cells: the agenda ran out"
        work = pop!(stack)
        if p != 0
            pv = p
            @goto process_p
        end
    end
end

# PORT: pl-prims.c ph_acyclic_unmark as ph_acyclic_unmark_cells
# DIVERGES: the cell agenda on one side (`acell_agenda`), from the compound at `top`.
"Clear both acyclic marks from every marked compound reachable from `top` (pl-prims.c)."
function ph_acyclic_unmark_cells(ld::PL_local_data{T}, top::Int)::Nothing where {T}
    f = ld.gstack[top]
    (f & ACYCLIC_TEMP_MASK) == 0 && return nothing
    ld.gstack[top] = f & ~(ACYCLIC_TEMP_MASK | ACYCLIC_PERM_MASK)      # clear_acyclic_both
    a = ld.acell_agenda
    initCellAgendaLR!(a, arityFunctor(ld.functors, f), top, top, 1)
    while true
        found, l, _ = nextCellAgendaLR!(a)
        found || break
        k, w, _ = _deref_loc(ld, l)
        (k == DU_WORD && _is_gcompound(w)) || continue
        q = valPtr(w)
        g = ld.gstack[q]
        (g & ACYCLIC_TEMP_MASK) == 0 && continue
        ld.gstack[q] = g & ~(ACYCLIC_TEMP_MASK | ACYCLIC_PERM_MASK)
        pushWorkCellAgendaLR!(a, arityFunctor(ld.functors, g), q, q, 1)
    end
    clearCellAgendaLR!(a)
    return nothing
end

# PORT: pl-prims.c is_acyclic as is_acyclic_cells
# DIVERGES: on a location. No MEMORY_OVERFLOW.
"Whether the term at location `l` is acyclic (pl-prims.c `is_acyclic`)."
function is_acyclic_cells(ld::PL_local_data{T}, l::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, l)
    (k == DU_WORD && _is_gcompound(w)) || return true
    @assert isempty(ld.cycle_cells) "is_acyclic_cells: a cycle link is in place (exitCyclic first)"
    q = valPtr(w)
    rc = ph_acyclic_mark_cells(ld, q)
    ph_acyclic_unmark_cells(ld, q)
    return rc == 1
end

# PORT: pl-prims.c PL_is_acyclic
# DIVERGES: the local data is an argument; no MEMORY_OVERFLOW (`is_acyclic_cells` returns a Bool), so no ERR_NOMEM arm. Upstream's
# `API_STUB` wrapper of the same name is the C API's, not a separate function here.
"Whether the term `t` references is acyclic (pl-prims.c)."
function PL_is_acyclic(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    return is_acyclic_cells(ld, -(t + 1))                   # is_acyclic(valTermRef(t))
end

# ── FACTORIZE (pl-prims.c), since group F (D-0123): the writer's `@(Template, Substitutions)` ──
# Factorizing a term based on its internal sharing, on the CELLS as upstream's four passes
# (pl-prims.c:1256-1276): `scan_shared` marks every compound it visits (MARK_MASK on the functor
# cell) and FIRST_MASK on those met twice, listing `Var = Term` for each; `reverse_factor_pointers`
# puts a shared compound's functor word into its `Var` and a reference to it into the functor cell;
# `link_shared` links every location of a shared compound into a reference chain (assignments
# trailed: `TrailAssignment!`); `restore_shared_functors` puts the functor words back and makes the
# end of each chain a real variable. MARK_MASK and FIRST_MASK are bits 6 and 7, free in every word
# (see `is_acyclic_cells`). A location is `_deref_loc`'s (a global position, or `-i` for slot `i`:
# only the walk's start, a fresh wrapper, is a slot). The agenda is a fresh `cell_agenda` per pass.

# ORIGINAL: upstream's `deRef(p)` returning the LOCATION it ends at (a slot that holds no reference
# stays the slot), where `_deref_loc` returns the word too and 0 for a slot's own word.
"The location `l` dereferences to: the last reference followed, or `l` itself."
@inline function _fz_deref(ld::PL_local_data, l::Int)::Int
    if l < 0
        w = ld.slots[-l]
        isRef(w) || return l
        while storage(w) == STG_LOCAL               # a reference to a slot (S13LVFOL)
            l = -unRef(w)
            w = ld.slots[-l]
            isRef(w) || return l
        end
        l = unRef(w)
    end
    while true
        c = ld.gstack[l]
        isRef(c) || return l
        l = unRef(c)
    end
end

# ORIGINAL: `*p` of a location (a slot's word, or a global cell's).
"The word at location `l`."
@inline _fz_word(ld::PL_local_data, l::Int)::word = l < 0 ? ld.slots[-l] : ld.gstack[l]

# PORT: pl-prims.c scan_shared
# DIVERGES: `t` and `vart` are locations; returns `(rc, count)`, where upstream sets `*count`.
"""
    scan_shared(ld, t, vart) -> (boolex_t, count)

Mark the compounds of the term at location `t` (pl-prims.c): MARK_MASK on each, FIRST_MASK on one
met twice, for which a `[Var = Term|…]` cell is appended at location `vart`. The count is the
places that must be shared; `GLOBAL_OVERFLOW` when the list's cells do not fit.
"""
function scan_shared(
    ld::PL_local_data{T}, t::Int, vart::Int
)::Tuple{boolex_t, Int} where {T}
    agenda = cell_agenda(0, 0, NTuple{2, Int}[])
    shared = 0
    equals2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(=))), 2)

    initCellAgenda!(agenda, 1, t)                           # initTermAgenda(&agenda, 1, t)
    while true
        l = nextCellAgendaNoDeRef!(agenda)                  # p = nextTermAgenda(&agenda)
        l == 0 && break
        p = _fz_deref(ld, l)
        w = _fz_word(ld, p)
        if _is_gcompound(w)                                 # isTerm(*p)
            q = valPtr(w)                                   # Functor f = valueTerm(*p)
            d = ld.gstack[q]                                # Word d = &f->definition

            if (d & MARK_MASK) != 0                         # is_marked(d)
                if (d & FIRST_MASK) == 0                    # !is_first(d)
                    v = allocGlobalNoShift(ld, 6)
                    v == 0 && return (GLOBAL_OVERFLOW, shared)

                    ld.gstack[v] = ld.functor_dot2          # v[0] = FUNCTOR_dot2
                    ld.gstack[v + 1] = consPtr(v + 3, TAG_COMPOUND | STG_GLOBAL)
                    ld.gstack[v + 2] = ld.atom_nil_w        # v[2] = ATOM_nil
                    ld.gstack[v + 3] = equals2              # v[3] = FUNCTOR_equals2
                    ld.gstack[v + 4] = word(0)              # v[4] = 0: for now
                    ld.gstack[v + 5] = consPtr(q, TAG_COMPOUND | STG_GLOBAL)

                    c = consPtr(v, TAG_COMPOUND | STG_GLOBAL)
                    if vart < 0                             # *vart = consPtr(&v[0], …)
                        ld.slots[-vart] = c
                    else
                        ld.gstack[vart] = c
                    end
                    vart = v + 2

                    ld.gstack[q] = d | FIRST_MASK           # set_first(d)
                    shared += 1                             # this is already the second one
                end
                shared += 1
            else
                arity = arityFunctor(ld.functors, d)

                pushWorkCellAgenda!(agenda, arity, q + 1)   # pushWorkAgenda(&agenda, arity, f->arguments)
                ld.gstack[q] = d | MARK_MASK                # set_marked(d)
            end
        end
    end
    clearCellAgenda!(agenda)

    return (BOOLEX_TRUE, shared)
end

# PORT: pl-prims.c unscan_shared
# DIVERGES: `t` is a location.
"Clear the marks `scan_shared` left on the term at location `t` (pl-prims.c): needed to restore if we run out of stack."
function unscan_shared(ld::PL_local_data{T}, t::Int)::Nothing where {T}
    agenda = cell_agenda(0, 0, NTuple{2, Int}[])

    initCellAgenda!(agenda, 1, t)
    while true
        l = nextCellAgendaNoDeRef!(agenda)
        l == 0 && break
        w = _fz_word(ld, _fz_deref(ld, l))
        if _is_gcompound(w)
            q = valPtr(w)
            d = ld.gstack[q]

            if (d & MARK_MASK) != 0
                ld.gstack[q] = d & ~(MARK_MASK | FIRST_MASK)   # clear_marked(d); clear_first(d)
                arity = arityFunctor(ld.functors, d)
                pushWorkCellAgenda!(agenda, arity, q + 1)
            end
        end
    end
    clearCellAgenda!(agenda)
    return nothing
end

# PORT: pl-prims.c reverse_factor_pointers
# DIVERGES: `vars` is a location.
"For each `Var = Term` of the list at location `vars`: Term's functor word into Var, a marked reference to Var into Term's functor cell (pl-prims.c)."
function reverse_factor_pointers(ld::PL_local_data{T}, vars::Int)::Nothing where {T}
    while _fz_word(ld, vars) != ld.atom_nil_w
        v = valPtr(_fz_word(ld, vars))                      # Word v = (Word)valueTerm(*vars)
        t = valPtr(ld.gstack[v + 5])                        # Functor t = valueTerm(v[5])

        ld.gstack[v + 4] = ld.gstack[t] & ~(MARK_MASK | FIRST_MASK)    # v[4] is the variable
        ld.gstack[t] = makeRefG(v + 4) | MARK_MASK | FIRST_MASK

        vars = v + 2
    end
    return nothing
end

# PORT: pl-prims.c restore_shared_functors
# DIVERGES: `vars` is a location.
"For each `Var = Term` of the list at location `vars`: Term's functor word back from the end of Var's chain, which becomes a variable (pl-prims.c)."
function restore_shared_functors(ld::PL_local_data{T}, vars::Int)::Nothing where {T}
    while _fz_word(ld, vars) != ld.atom_nil_w
        v = valPtr(_fz_word(ld, vars))
        t = valPtr(ld.gstack[v + 5])
        p = _fz_deref(ld, v + 4)                            # Word p = &v[4]; deRef(p)

        restoreHiddenFunctor(ld, t, ld.gstack[p])           # t->definition = *p (SYNC: 10.1.21)
        ld.gstack[p] = word(0)                              # setVar(*p)

        vars = v + 2
    end
    return nothing
end

# PORT: pl-prims.c link_shared
# DIVERGES: `t` is a location; a location of a shared compound is a global position (only the
# walk's start, never shared, is a slot), asserted.
"Link every location of a shared compound of the term at location `t` into its reference chain, and unmark the others (pl-prims.c)."
function link_shared(ld::PL_local_data{T}, t::Int)::Nothing where {T}
    agenda = cell_agenda(0, 0, NTuple{2, Int}[])

    initCellAgenda!(agenda, 1, t)
    while true
        l = nextCellAgendaNoDeRef!(agenda)
        l == 0 && break
        p = _fz_deref(ld, l)
        w = _fz_word(ld, p)
        if _is_gcompound(w)
            q = valPtr(w)
            d = ld.gstack[q]

            if isRef(d)                                     # shared term
                v = _fz_deref(ld, unRef(d & ~(FIRST_MASK | MARK_MASK)))   # v = unRef(…); deRef(v)

                if (d & MARK_MASK) != 0                     # is_marked(d)
                    arity = arityFunctor(ld.functors, ld.gstack[v])   # arityFunctor(*v)
                    pushWorkCellAgenda!(agenda, arity, q + 1)
                end

                @assert p > 0 "link_shared: a shared compound's location is a slot"
                if v < p
                    TrailAssignment!(ld, p)
                    ld.gstack[p] = makeRefG(v)              # *p = makeRefG(v)
                else
                    TrailAssignment!(ld, p)
                    ld.gstack[p] = ld.gstack[v]             # *p = *v
                    ld.gstack[v] = makeRefG(p)              # *v = makeRefG(p)
                end
            elseif (d & MARK_MASK) != 0                     # is_marked(d)
                fun = d & ~(FIRST_MASK | MARK_MASK)

                ld.gstack[q] = d & ~MARK_MASK               # clear_marked(d)
                arity = arityFunctor(ld.functors, fun)
                pushWorkCellAgenda!(agenda, arity, q + 1)
            end
        end
    end
    clearCellAgenda!(agenda)
    return nothing
end

# PORT: pl-prims.c PL_factorize_term
# (pl-prims.c:1434-1482 at 18168e62)
# DIVERGES: the local data is an argument (upstream: `GET_LD`); the wrapper `'var'(Term)` is made
# with `PL_unify_functor` and `PL_unify_arg` (upstream's `PL_unify_term`). The loop is upstream's (G1-D4: `scan_shared`'s
# list cells are `allocGlobalNoShift`'s, which fail past the modelled size): after the marks are cleared and the frame
# discarded, `makeMoreStackSpace` makes room, collecting where it helps, and the scan runs again. The cells `TrailAssignment!` saves
# old values in (`gTop + count > gMax`, the modelled size `_globalMax`) are upstream's GLOBAL_OVERFLOW of the same loop; the
# trail grows on demand (no TRAIL_OVERFLOW). No `checkStacks` (`CHK_SECURE` is `O_DEBUG` only).
"""
    PL_factorize_term(ld, term, template, factors) -> Bool

Unify `template` with the term `term` references, every subterm it shares replaced by a variable,
and `factors` with the list of `Var = Subterm` for those (pl-prims.c): a cyclic term becomes the
acyclic `Template` and `Substitutions` of `@(Template, Substitutions)`.
"""
function PL_factorize_term(
    ld::PL_local_data{T}, term::term_t, template::term_t, factors::term_t
)::Bool where {T}
    fid = 0                                                     # fid_t fid;
    wrapped = 0                                                 # term_t vars, wrapped;
    vars = 0
    t = 0                                                       # Word t;
    while true                                                  # for(;;)
        fid = PL_open_foreign_frame(ld)
        fid == 0 && return false
        wrapped = PL_new_term_ref(ld)
        vars = PL_new_term_ref(ld)
        (
            PL_unify_functor(ld, wrapped, mk_sym(T, :var), 1) &&    # PL_FUNCTOR, FUNCTOR_var1,
            PL_unify_arg(ld, 1, wrapped, term)                      # PL_TERM, term
        ) || return false

        PL_put_nil(ld, vars)
        t = -(wrapped + 1)                                      # t = valTermRef(wrapped)

        rc, count = scan_shared(ld, t, -(vars + 1))
        if rc == BOOLEX_TRUE                                    # case true: (tTop + 2*count > tMax: the trail grows on demand)
            ld.gTop + count > _globalMax(ld) || break           # else if ( gTop + count > gMax ) … else break;
            rc = GLOBAL_OVERFLOW                                #   rc = GLOBAL_OVERFLOW; /*FALLTHROUGH*/
        end
        unscan_shared(ld, t)                                    # default: unscan_shared(t);
        PL_discard_foreign_frame(ld, fid)                       #   PL_discard_foreign_frame(fid);
        makeMoreStackSpace(ld, rc, ALLOW_GC | ALLOW_SHIFT) || return false
    end                                                         #   continue;

    startHideFunctors(ld)                                       # see restoreHiddenFunctor() (SYNC: 10.1.21)
    reverse_factor_pointers(ld, -(vars + 1))
    link_shared(ld, t)
    restore_shared_functors(ld, -(vars + 1))
    endHideFunctors(ld)
    PL_close_foreign_frame(ld, fid)

    _PL_get_arg(ld, 1, wrapped, wrapped)
    return PL_unify(ld, template, wrapped) && PL_unify(ld, factors, vars)
end

# PORT: pl-prims.c factorize_term as pl_factorize_term3_va
# (PRED_IMPL("$factorize_term", 3, factorize_term, 0))
"`'\$factorize_term'(+Term, -Template, -Factors)`: `Term` with its shared subterms replaced by variables, and `Var = Subterm` for those (pl-prims.c)."
function pl_factorize_term3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return PL_factorize_term(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

# PORT: pl-prims.c term_size as term_size_cells
# DIVERGES: on a location. The kernel keeps a number or a string in its value table, so no indirect is on the
# stacks to measure: the cells such a value takes in swipl are computed from it (`_indirect_cells`).
# The term is walked as in `term_variables_loop_cells`; no `initvisited` (the mark stack is empty here).
"The size, in cells, of the term at location `l`, as soon as it is above `max` (pl-prims.c `term_size`)."
function term_size_cells(ld::PL_local_data{T}, l::Int, max::Int)::Int where {T}
    count = 0
    a = ld.walk_agenda
    initCellAgenda!(a, 1, l)                                # initTermAgenda(&agenda, 1, p)
    while true
        q = nextCellAgendaNoDeRef!(a)
        q == 0 && break
        k, w, _ = _deref_loc(ld, q)                         # nextTermAgenda: deRef(t)
        if k == DU_ATTVAR                                   # isAttVar(*t)
            count += 1
            count > max && break
            pushWorkCellAgenda!(a, 1, valPtr(w))            # pushWorkAgenda(&agenda, 1, valPAttVar(*t))
        elseif k == DU_VALUE                                # isIndirect(*t)
            count += _indirect_cells(ld, w)                 # wsizeofInd(*p)+2
            count > max && break
        elseif k == DU_WORD && _is_gcompound(w)             # isTerm(*t)
            c = valPtr(w)
            visitedWord_cells(ld, c) && continue            # visited(f)
            arity = arityFunctor(ld.functors, ld.gstack[c])
            count += arity + 1
            count > max && break
            pushWorkCellAgenda!(a, arity, c + 1)            # pushWorkAgenda(&agenda, arity, f->arguments)
        end
    end

    clearCellAgenda!(a)
    unvisit_marked_cells(ld)                                # unvisit()
    return count
end

# ORIGINAL: the cells a value-table word takes as swipl 10.1.19 lays it out, measured with `$term_size/3`:
# a tagged integer none, a float 3, an integer 3 + its limbs, a rational 4 + the limbs of numerator and
# denominator, a string (n+9)/8 words (a wide string (12+4n)/8: its marker takes one wchar) + 2.
"The cells `wsizeofInd+2` of an indirect: 0 for a tagged integer; a float 3; an integer 3 + its 64-bit limbs; a rational 4 + the limbs of both; a string its words + 2."
function _indirect_cells(ld::PL_local_data{T}, w::word)::Int where {T}
    isTaggedIntW(w) && return 0                             # not indirect
    return _value_cells(_value_term(ld, w))
end

"The cells `wsizeofInd+2` of the indirect value `p` (see `_indirect_cells`)."
function _value_cells(p::T)::Int where {T}
    nk = number_kind(p)
    nk === NUM_FLOAT && return 3
    nk === NUM_INTEGER && return 3 + _limbs64(bigint_value(p))
    if nk === NUM_RATIONAL
        r = rational_value(p)
        return 4 + _limbs64(numerator(r)) + _limbs64(denominator(r))
    end
    n = 0
    wide = false
    for c in string_value(p)                                # allocString: the marker byte, padded
        n += 1
        wide |= c > '\u00ff'
    end
    return (wide ? (12 + 4 * n) : (n + 9)) ÷ 8 + 2
end

"The number of 64-bit limbs of the integer `n` (GMP's `mpz_size`)."
_limbs64(n::Integer)::Int = (ndigits(abs(n); base=2) + 63) ÷ 64

# PORT: pl-prims.c $term_size as pl_term_size3_va
# (PRED_IMPL("$term_size", 3, term_size, 0))
"`'\$term_size'(+Term, +Max, -Size)`: `Size` is the size of `Term` on the stacks in cells; fails when it is above `Max` (pl-prims.c)."
function pl_term_size3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t, mx, count = PL__t0, PL__t0 + 1, PL__t0 + 2

    if PL_is_variable(ld, mx)
        m = typemax(UInt64)                                 # m = (size_t)-1
    else
        n = PL_get_size_ex(ld, mx, UInt64)
        n === nothing && return FFALSE
        m = n
    end

    # the count is an `Int`, never past `typemax(Int)`: the walk's limit cut there compares as `m` does
    c = term_size_cells(ld, -(t + 1), Int(min(m, UInt64(typemax(Int)))))
    c > m && return FFALSE

    return PL_unify_integer(ld, count, c) ? FTRUE : FFALSE
end

# ── the standard order on CELLS (L1d step 1; the workspace's L1_plan/stageL1d_design.md §3) ──────
# Locations as `do_unify_cells`'s (a global position, or `-i` for slot `i`). The order is the term
# compare's, so a sort or a `==` gives the same answer on either path: variables by POSITION
# (upstream by address), atomic values by the term type's ladder (`compare_primitives` on the stored
# value or the atom's symbol — no export), compounds by arity, then `$expr/n` before symbol functors
# (Q2), then name, then the arguments left to right.

"The tag rank of a dereferenced location: a variable (attributed too) 0, atomic 1, compound 2 (`_tag_rank`)."
@inline _loc_rank(k::UInt8, w::word)::Int =
    (k == DU_CELL || k == DU_ATTVAR) ? 0 : ((k == DU_WORD && _is_gcompound(w)) ? 2 : 1)

"The atomic TERM a dereferenced atomic location holds (an atom's symbol, a stored value): no export."
@inline function _loc_atomic(ld::PL_local_data{T}, k::UInt8, w::word)::T where {T}
    # (the long form: `@inline f(…)::T where {T} = …` left `::T` at top level — did not load, 2026-10-16)
    return k == DU_VALUE ? _value_term(ld, w) : _atom_value(ld, w)   # a tagged word too (L1d-4)
end

# ORIGINAL: the call `(*a1->type->compare)(w1, w2)` of pl-prims.c `compareAtoms`: a function held in a field, so the
# kernel's three hooks are named by an `isa` test (a static call) and any other goes through `Base.invokelatest` (JET).
"What the `compare` hook `hook` of a blob type answers for the atoms `w1`, `w2`."
function _blob_compare(hook::Function, ld::PL_local_data, w1::word, w2::word)::Int
    hook isa typeof(compareUCSAtom) && return compareUCSAtom(ld, w1, w2)
    hook isa typeof(compareReservedSymbol) && return compareReservedSymbol(ld, w1, w2)
    hook isa typeof(compare_unavailable) && return compare_unavailable(ld.atoms, w1, w2)
    return Base.invokelatest(hook, ld, w1, w2)::Int
end

# PORT: pl-prims.c compare_primitives as compare_primitives_cells
# DIVERGES: (1) two unbound variables are ordered by LOCATION (`_loc_before`: every slot after every cell), upstream's address order
# (`SCALAR_TO_CMP(p1, p2)`; F3B f3b-2): allocation is LIFO at `gTop + 1`, so of two live cells the
# higher one is the younger (pl-alloc.jl `allocGlobalCells!`). (2) On two dereferenced locations; no
# CMP_MODE_PARTIAL: a pair involving a variable is `CMP_UNDECIDED`, the caller keeps the pair. (3) An attributed variable (AV3, D-0122 condition 4: the rows
# `==`, `\==`, compare/3 on one) is a variable here as upstream's TAG_ATTVAR (pl-prims.c:1859-1866):
# against an unbound cell or another attributed variable by POSITION, as (1); `==` NOTEQ.
"One step of the cell walk (pl-prims.c `compare_primitives`): decided, or `CMP_COMPOUND`."
function compare_primitives_cells(
    ld::PL_local_data{T}, k1::UInt8, w1::word, p1::Int, k2::UInt8, w2::word, p2::Int,
    mode::Int
)::Int where {T}
    if (k1 == DU_CELL || k1 == DU_ATTVAR) && (k2 == DU_CELL || k2 == DU_ATTVAR)   # TAG_VAR, TAG_ATTVAR
        p1 == p2 && return CMP_EQUAL                         # w1 == w2: the same cell
        mode == CMP_MODE_PARTIAL && return CMP_UNDECIDED     # p1 != p2: binding either decides
        mode == CMP_MODE_EQUAL && return CMP_NOTEQ
        return _loc_before(p1, p2) ? CMP_LESS : CMP_GREATER  # SCALAR_TO_CMP(p1, p2)
    end
    k1 != DU_CELL && k1 == k2 && w1 == w2 && return CMP_EQUAL   # the same word
    r1, r2 = _loc_rank(k1, w1), _loc_rank(k2, w2)
    if r1 != r2
        mode == CMP_MODE_EQUAL && return CMP_NOTEQ
        mode == CMP_MODE_PARTIAL && (r1 == 0 || r2 == 0) &&
            return CMP_UNDECIDED                             # binding the variable decides
        return r1 < r2 ? CMP_LESS : CMP_GREATER
    end
    r1 == 2 && return CMP_COMPOUND
    if isTaggedIntW(w1) && isTaggedIntW(w2)          # two small integers (L1d step 4): by value, as
        v1, v2 = valInt(w1), valInt(w2)              # compare_primitives' TAG_INTEGER/STG_INLINE
        v1 != v2 && mode != CMP_MODE_EQUAL && return v1 < v2 ? CMP_LESS : CMP_GREATER
        mode == CMP_MODE_EQUAL && return CMP_NOTEQ   # w1 != w2: one is a pointer when v1 == v2
        return isPtrInt(w1) ? CMP_GREATER : CMP_LESS # SCALAR_TO_CMP(isPtrInt(w1), isPtrInt(w2))
    end
    if k1 == DU_VALUE && k2 == DU_VALUE && mode != CMP_MODE_EQUAL &&
        truePrologFlag(ld, PLFLAG_ISO)                   # no compare_mixed_float_rational: by the tags,
        n1 = number_kind(_value_term(ld, w1))            # TAG_FLOAT < TAG_INTEGER (a rational too)
        n2 = number_kind(_value_term(ld, w2))
        n1 === NUM_FLOAT && (n2 === NUM_INTEGER || n2 === NUM_RATIONAL) && return CMP_LESS
        n2 === NUM_FLOAT && (n1 === NUM_INTEGER || n1 === NUM_RATIONAL) &&
            return CMP_GREATER
    end
    if k1 == DU_WORD && k2 == DU_WORD && isAtomW(w1) && isAtomW(w2)
        mode == CMP_MODE_EQUAL && return CMP_NOTEQ          # case TAG_ATOM (w1 != w2 here)
        type = atomValue(ld.atoms, w1).type                 # pl-prims.c compareAtoms
        hook = type.compare
        if hook !== nothing && type === atomValue(ld.atoms, w2).type
            return _sign(_blob_compare(hook, ld, w1, w2))   # SCALAR_TO_CMP(rc, 0)
        end
    end
    return compare_primitives(_loc_atomic(ld, k1, w1), _loc_atomic(ld, k2, w2), mode)
end

# PORT: pl-prims.c compare_functors as compare_functors_cells
# DIVERGES: on the functor WORDS of the compounds at `q1`, `q2`: arity first, then `$expr/n` before a
# symbol functor (Q2, as `compare_functors` on terms), then the names' symbols by `compare_primitives`
# (the atom ladder: `compareAtoms`). `CMP_EQUAL`: the same functor — the arguments decide.
"Two compounds on the stack by functor (pl-prims.c `compare_functors`)."
function compare_functors_cells(
    ld::PL_local_data{T}, q1::Int, q2::Int, mode::Int
)::Int where {T}
    f1, f2 = ld.gstack[q1], ld.gstack[q2]
    f1 == f2 && return CMP_EQUAL
    mode == CMP_MODE_EQUAL && return CMP_NOTEQ
    a1, a2 = arityFunctor(ld.functors, f1), arityFunctor(ld.functors, f2)
    a1 == a2 || return a1 < a2 ? CMP_LESS : CMP_GREATER
    n1, n2 = nameFunctor(ld.functors, f1), nameFunctor(ld.functors, f2)
    e1, e2 = n1 == ld.atom_dexpr, n2 == ld.atom_dexpr
    e1 != e2 && return e1 ? CMP_LESS : CMP_GREATER       # `$expr/n` first
    return compare_primitives(_atom_value(ld, n1), _atom_value(ld, n2), CMP_MODE_ORDER)
end

# PORT: pl-prims.c do_compare as do_compare_cells
# DIVERGES: the cell agenda on positions; EVERY compound pair linked (`_link_cells!`, the functor
# word saved and restored by `_exit_cycles!`), as upstream — the term version links only pairs reached
# through a binding; returns `(rc, linked)`. On `CMP_UNDECIDED` the two LOCATIONS of the pair are
# written to `cul[1]`, `cul[2]` (upstream's `*c1`, `*c2`, passed in partial mode only: `nothing` otherwise).
"""
    do_compare_cells(ld, q1, q2, mode, cul = nothing) -> (Int, Bool)

Compare the arguments of two compounds on the stack with one functor (pl-prims.c `do_compare`),
linking compound pairs so that rational trees terminate; `linked` when a link was followed.
"""
function do_compare_cells(
    ld::PL_local_data{T}, q1::Int, q2::Int, mode::Int,
    cul::Union{Nothing, Vector{Int}}=nothing
)::Tuple{Int, Bool} where {T}
    linked = false
    agenda = ld.ccell_agenda
    initCellAgendaLR!(agenda, arityFunctor(ld.functors, ld.gstack[q1]), q1, q2, 1)   # goto compound
    _link_cells!(ld, q1, q2)
    rc = CMP_EQUAL
    while true
        found, a1, a2 = nextCellAgendaLR!(agenda)
        found || break
        k1, w1, p1 = _deref_loc(ld, a1)
        k2, w2, p2 = _deref_loc(ld, a2)
        rc = compare_primitives_cells(ld, k1, w1, p1, k2, w2, p2, mode)
        if rc != CMP_COMPOUND
            rc == CMP_EQUAL && continue
            if rc == CMP_UNDECIDED && cul isa Vector{Int}
                (cul::Vector{Int})[1] = a1                   # *c1 = p1
                cul[2] = a2                                  # *c2 = p2
            end
            break
        end
        c1, c2 = valPtr(w1), valPtr(w2)
        if isRef(ld.gstack[c1]) || isRef(ld.gstack[c2])   # O_CYCLIC
            linked = true
            c1, c2 = _cycle_root(ld, c1), _cycle_root(ld, c2)
            if c1 == c2
                rc = CMP_EQUAL
                continue
            end
        end
        if ld.gstack[c1] != ld.gstack[c2]                 # f1->definition != f2->definition
            rc = compare_functors_cells(ld, c1, c2, mode)
            break
        end
        rc = CMP_EQUAL
        pushWorkCellAgendaLR!(agenda, arityFunctor(ld.functors, ld.gstack[c1]), c1, c2, 1)
        _link_cells!(ld, c1, c2)
    end
    clearCellAgendaLR!(agenda)
    return (rc, linked)
end

# PORT: pl-prims.c compare_fast as compare_fast_cells
"One walk over the terms at locations `l1`, `l2` (pl-prims.c `compare_fast`): `(rc, linked)`; `cul` as `do_compare_cells`'s."
function compare_fast_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int, mode::Int,
    cul::Union{Nothing, Vector{Int}}=nothing
)::Tuple{Int, Bool} where {T}
    k1, w1, p1 = _deref_loc(ld, l1)
    k2, w2, p2 = _deref_loc(ld, l2)
    rc = compare_primitives_cells(ld, k1, w1, p1, k2, w2, p2, mode)
    if rc == CMP_UNDECIDED && cul isa Vector{Int}
        (cul::Vector{Int})[1] = l1                           # *c1 = p1
        cul[2] = l2                                          # *c2 = p2
    end
    rc == CMP_COMPOUND || return (rc, false)
    q1, q2 = valPtr(w1), valPtr(w2)
    rc = compare_functors_cells(ld, q1, q2, mode)          # f1->definition != f2->definition
    rc == CMP_EQUAL || return (rc, false)
    @assert isempty(ld.cycle_cells)                        # initCyclic()
    rc, linked = do_compare_cells(ld, q1, q2, mode, cul)
    _exit_cycles!(ld)                                      # exitCyclic()
    return (rc, linked)
end

# PORT: pl-prims.c compare_descend as compare_descend_cells
# DIVERGES: on locations; for `CMP_UNDECIDED` too (partial mode) the pair is the returned `l1`, `l2`; the pair Brent's algorithm remembers is the two compounds' POSITIONS
# (upstream: the `Functor` cells); returns `(rc, l1, l2)` where upstream writes `*c1`, `*c2`. A
# `$expr/0` pair (no argument to descend into) is equal. No `CMP_ERROR` from the argument tests (no
# memory overflow).
"""
    compare_descend_cells(ld, l1, l2, mode) -> (Int, Int, Int)

The slow but sound order of the terms at locations `l1`, `l2` (pl-prims.c `compare_descend`): at
each compound skip the leading arguments that are equal (`==`, decidable for rational trees) and
descend into the first pair that is not, until a pair decides — or the descent cycles (Brent's
algorithm on the compound pairs): `CMP_INCOMPARABLE`, with the locations where it cycles.
"""
function compare_descend_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int, mode::Int
)::Tuple{Int, Int, Int} where {T}
    s1, s2 = 0, 0                                         # Functor s1 = NULL, s2 = NULL
    power, steps = 1, 0
    while true
        k1, w1, p1 = _deref_loc(ld, l1)
        k2, w2, p2 = _deref_loc(ld, l2)
        rc = compare_primitives_cells(ld, k1, w1, p1, k2, w2, p2, mode)
        rc == CMP_COMPOUND || return (rc, l1, l2)
        f1, f2 = valPtr(w1), valPtr(w2)
        rc = compare_functors_cells(ld, f1, f2, mode)      # f1->definition != f2->definition
        rc == CMP_EQUAL || return (rc, l1, l2)
        f1 == s1 && f2 == s2 && return (CMP_INCOMPARABLE, l1, l2)
        steps += 1
        if steps == power
            s1, s2 = f1, f2
            power *= 2
            steps = 0
        end
        arity = arityFunctor(ld.functors, ld.gstack[f1])
        arity == 0 && return (CMP_EQUAL, l1, l2)          # (`$expr/0`: nothing to descend into)
        i = 0                                             # the pair differs, so the last
        while i + 1 < arity                               # argument need not be tested
            rc, _ = compare_fast_cells(ld, f1 + 1 + i, f2 + 1 + i, CMP_MODE_EQUAL)
            rc == CMP_EQUAL || break
            i += 1
        end
        l1, l2 = f1 + 1 + i, f2 + 1 + i                   # p1 = &f1->arguments[i]
    end
end

# PORT: pl-prims.c compare_std as compare_std_cells
# DIVERGES: the culprit pair (upstream's `c1`, `c2`) is two LOCATIONS in `cul[1]`, `cul[2]` (a `Vector{Int}`; `nothing` in equality
# mode, and in order mode when the `incomparable` flag is `arbitrary`: the caller then has no use for it). With `cul` `nothing` an
# incomparable pair keeps the fast result, as swipl's default `incomparable=arbitrary` does; in partial mode both `CMP_UNDECIDED` and
# `CMP_INCOMPARABLE` of the slow walk replace the fast result, and with the flag `error` (`ld.prolog_flag_incomparable_error`) so does
# `CMP_INCOMPARABLE` in order mode (upstream :2135).
"The standard order of the terms at locations `l1`, `l2` in `mode` (pl-prims.c `compare_std`)."
function compare_std_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int, mode::Int,
    cul::Union{Nothing, Vector{Int}}=nothing
)::Int where {T}
    rc, linked = compare_fast_cells(ld, l1, l2, mode, cul)
    if linked && mode != CMP_MODE_EQUAL && rc != CMP_EQUAL &&
        !(is_acyclic_cells(ld, l1) && is_acyclic_cells(ld, l2))   # upstream's shortcut (L1d step 3)
        rc2, i1, i2 = compare_descend_cells(ld, l1, l2, mode)
        if rc2 == CMP_UNDECIDED || rc2 == CMP_INCOMPARABLE
            if (
                mode == CMP_MODE_PARTIAL ||
                (rc2 == CMP_INCOMPARABLE && ld.prolog_flag_incomparable_error)
            ) && cul isa Vector{Int}
                (cul::Vector{Int})[1] = i1                 # *c1 = i1
                cul[2] = i2                                # *c2 = i2
                rc = rc2
            end                                            # else keep the fast result
        else
            rc = rc2
        end
    end
    return rc
end

# PORT: pl-prims.c compareStandardOrder as compareStandardOrder_cells
# DIVERGES: the culprit pair is `cul` (a `Vector{Int}` of two locations), where upstream's takes `Word *c1, Word *c2`.
"""
    compareStandardOrder_cells(ld, l1, l2, cul) -> Int

The ordering part of `compareStandard_cells` for callers that cannot raise an exception during the comparison, such as sorting
(pl-prims.c `compareStandardOrder`): `-1`, `0`, `1`, or `CMP_INCOMPARABLE` (the flag `incomparable` is `error`, the pair that
decides in `cul`, for `raiseIncomparable_cells`).
"""
compareStandardOrder_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int, cul::Vector{Int}
) where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)

# PORT: pl-prims.c raiseIncomparable as raiseIncomparable_cells
"Raise `error(representation_error(standard_order(C1, C2)), _)` for the pair at locations `c1`, `c2`; `CMP_ERROR` (pl-prims.c)."
function raiseIncomparable_cells(ld::PL_local_data{T}, c1::Int, c2::Int)::Int where {T}
    PL_error(ld, ERR_INCOMPARABLE, _deref_loc(ld, c1), _deref_loc(ld, c2))
    return CMP_ERROR
end

# PORT: pl-prims.c compareStandard as compareStandard_cells
# DIVERGES: the culprit pair's vector is made only with the flag `incomparable` at `error` (upstream's `Word c1, c2` are free):
# with `arbitrary` the pair is never used, and this runs on every `@<`.
"""
    compareStandard_cells(ld, l1, l2, eq::Bool) -> Int

The standard order of the terms at locations `l1`, `l2` (pl-prims.c `compareStandard`): `-1`, `0`,
`1`; with `eq` `0` or `CMP_NOTEQ`. With the flag `incomparable` at `error`, two terms no order exists between
(rational trees) raise `representation_error(standard_order(_, _))` and the answer is `CMP_ERROR`.
"""
function compareStandard_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int, eq::Bool
)::Int where {T}
    eq && return compare_std_cells(ld, l1, l2, CMP_MODE_EQUAL)
    if ld.prolog_flag_incomparable_error
        cul = Int[0, 0]                                 # Word c1, c2
        rc = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)
        rc == CMP_INCOMPARABLE && return raiseIncomparable_cells(ld, cul[1], cul[2])
        return rc
    end
    return compare_std_cells(ld, l1, l2, CMP_MODE_ORDER)
end

# ORIGINAL: pl-vmi.c B_EQ_VC's `*v1 == c` on a location: the atomic constant `c` (a clause literal,
# a term) against what the location holds — an unbound cell or a compound is never identical to it;
# an atom word or a stored value by `compare_primitives` in equality mode (SWI's identity).
"Whether the location `l` holds a term identical to the atomic term `c` (pl-vmi.c B_EQ_VC)."
function _identical_atomic(ld::PL_local_data{T}, l::Int, c::T)::Bool where {T}
    k, w, _ = _deref_loc(ld, l)
    (k == DU_CELL || k == DU_ATTVAR) && return false   # an attributed variable too (AV3): never `*v1 == c`
    k == DU_WORD && _is_gcompound(w) && return false
    return compare_primitives(_loc_atomic(ld, k, w), c, CMP_MODE_EQUAL) == CMP_EQUAL
end

# ── the occurs check on CELLS (L1d step 2; the workspace's L1_plan/stageL1d_design.md) ──────────
# PORT: pl-prims.c var_occurs_in as var_occurs_in_cells
# DIVERGES: `v` is a global POSITION (the variable's cell, or — asked by the trail walk — the cell
# holding a binding's value), `t` a location; a visited compound gets FIRST_MASK on its functor cell
# exactly as upstream (bit 7, which the functor's index and arity ignore), the positions stacked to
# clear it (`occurs_cells`, upstream's `visited` segstack); the walk is the cell agenda on one side.
# No MEMORY_OVERFLOW.
# FIRST_MASK is bit 7, free in every word (see `is_acyclic_cells`); no cycle link may be in place
# while it is set — asserted: the trail walk runs after `do_unify_cells` exited its links.
"Whether the cell at position `v` occurs in the term at location `t` (pl-prims.c `var_occurs_in`)."
function var_occurs_in_cells(ld::PL_local_data{T}, v::Int, t::Int)::Bool where {T}
    @assert isempty(ld.cycle_cells) "var_occurs_in_cells: a cycle link is in place (exitCyclic first)"
    k, w, p = _deref_loc(ld, t)                         # deRef(t)
    unified = false
    if p == v && p != 0                                 # v == t
        (k == DU_WORD && _is_gcompound(w)) || return false
        unified = true                                  # goto unified
    end
    compound = false
    rc = false
    agenda = ld.ocell_agenda
    visited = ld.occurs_cells
    while true
        if !unified && p == v && p != 0                 # v == t
            rc = true
            break
        end
        unified = false
        if k == DU_WORD && _is_gcompound(w)             # isTerm(*t)
            q = valPtr(w)
            arity = arityFunctor(ld.functors, ld.gstack[q])
            if !compound
                compound = true
                ld.gstack[q] |= FIRST_MASK              # f->definition |= FIRST_MASK
                push!(visited, q)
                initCellAgendaLR!(agenda, arity, q, q, 1)
            elseif (ld.gstack[q] & FIRST_MASK) == 0
                ld.gstack[q] |= FIRST_MASK
                push!(visited, q)
                pushWorkCellAgendaLR!(agenda, arity, q, q, 1)
            end
        end
        compound || break
        found, a, _ = nextCellAgendaLR!(agenda)         # t = nextTermAgenda(&agenda)
        found || break
        k, w, p = _deref_loc(ld, a)
    end
    if compound                                         # out:
        while !isempty(visited)
            q = pop!(visited)
            ld.gstack[q] &= ~FIRST_MASK                 # f->definition &= ~FIRST_MASK
        end
        clearCellAgendaLR!(agenda)
    end
    return rc
end

# PORT: pl-prims.c PL_var_occurs_in
# DIVERGES: the local data is an argument; no overflow code to raise (`var_occurs_in_cells` returns a
# Bool: no MEMORY_OVERFLOW). Since group F (D-0123): the writer's `reunify_acyclic_substitutions`.
"Whether the variable term reference `var` holds occurs in the term `value` references (pl-prims.c)."
function PL_var_occurs_in(ld::PL_local_data{T}, var::term_t, value::term_t)::Bool where {T}
    _, _, v = _deref_loc(ld, -(var + 1))                # Word v = valTermRef(var); deRef(v)
    return var_occurs_in_cells(ld, v, -(value + 1))
end

# PORT: pl-prims.c unify_with_occurs_check as unify_with_occurs_check_cells
# DIVERGES: on locations (`onStack(global, t)` is `p > 0`, S13LV3); the failure's value is its dereferenced word, read before `Undo!`
# (upstream copies `*p2` to a fresh cell: see `failed_unify_with_occurs_check_cells`), and the error
# is built on the cells (f3b-4). An attributed variable is `canBind` (since AV2: its occurs test, row
# av22). The trail walk skips an attvar assignment's wakeup entries (since AV3, pl-prims.c:720-725):
# the tail's assignment, then the head's or the old tail cell's, each two entries when a value entry
# (`registerWakeup` trails both: `NO_MARK_BAR` is above every cell).
"""
    unify_with_occurs_check_cells(ld, l1, l2, mode) -> boolex_t

Unify the terms at locations `l1`, `l2` with the occurs check in `mode` (pl-prims.c): a variable
against a term containing it fails or raises; two non-variables are unified and every binding made
is then checked for a cycle.
"""
function unify_with_occurs_check_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int, mode::occurs_check_t
)::boolex_t where {T}
    k1, w1, p1 = _deref_loc(ld, l1)
    k2, w2, p2 = _deref_loc(ld, l2)
    if k1 == DU_CELL || k1 == DU_ATTVAR                 # canBind(*t1) (AV2: an attributed variable)
        if p1 > 0 && var_occurs_in_cells(ld, p1, l2)    # onStack(global, t1) && …
            return failed_unify_with_occurs_check_cells(
                ld, (k1, w1, p1), (k2, w2, p2), mode
            )
        end
        return do_unify_cells(ld, l1, l2)
    end
    if k2 == DU_CELL || k2 == DU_ATTVAR                 # canBind(*t2) (AV2)
        if p2 > 0 && var_occurs_in_cells(ld, p2, l1)    # onStack(global, t2) && …
            return failed_unify_with_occurs_check_cells(
                ld, (k1, w1, p1), (k2, w2, p2), mode
            )
        end
        return do_unify_cells(ld, l1, l2)
    end

    m = Mark(ld)
    ld.mark_bar = NO_MARK_BAR                           # see also unify_all_trail_ptrs()
    rc = do_unify_cells(ld, l1, l2)
    DiscardMark(ld, m)
    if rc == BOOLEX_TRUE
        tt = length(ld.trail)
        mt = m.trailtop
        while tt > mt                                   # while(--tt >= mt)
            e = ld.trail[tt]                            # Word p = tt->address
            if isTrailVal(e)                            # assignment of an attvar (L1b D: the branch)
                tt -= 1
                e = ld.trail[tt]                        # p = (--tt)->address
                tt -= 1                                 # if ( isTrailVal((--tt)->address) ) tt--
                isTrailVal(ld.trail[tt]) && (tt -= 1)   #   tail of wakeup list
                tt -= 1                                 # if ( isTrailVal((--tt)->address) ) tt--
                isTrailVal(ld.trail[tt]) && (tt -= 1)   #   head of wakeup list
            end
            pos = _trail_loc(e)
            _, _, q = _deref_loc(ld, pos)               # deRef2(p, p2)
            q == 0 && (q = pos)                         # the value is in the slot itself: p2 = p (S13LV3)
            if var_occurs_in_cells(ld, q, q)
                if mode == OCCURS_CHECK_ERROR           # *t = *p2 — read before the Undo (see above)
                    val = _deref_loc(ld, pos)
                    Undo!(ld, m)
                    failed_unify_with_occurs_check_cells(ld, _deref_loc(ld, pos), val, mode)
                end
                rc = BOOLEX_FALSE
                break
            end
            tt -= 1
        end
    end
    return rc
end

# ── occurs check ─────────────────────────────────────────────────────────────────────────────────

# PORT: pl-prims.c failed_unify_with_occurs_check as failed_unify_with_occurs_check_cells
# DIVERGES: the two terms are DEREFERENCED locations `(k, w, p)` (`_deref_loc`), where upstream takes
# `Word`s and dereferences them here; the error built on the cells (`pushWordAsTermRef`, f3b-4). The
# trail walk's value (`unify_with_occurs_check_cells`) is its word read before the Undo, where upstream
# copies `*p2` into a fresh global cell above the restored top: here `PL_error`'s term references take
# fresh global cells, which would overwrite it.
"Fail (`OCCURS_CHECK_TRUE`) or raise the occurs-check error, as `Var = Term`, on the cells (pl-prims.c)."
function failed_unify_with_occurs_check_cells(
    ld::PL_local_data{T}, t1::Tuple{UInt8, word, Int}, t2::Tuple{UInt8, word, Int},
    mode::occurs_check_t
)::boolex_t where {T}
    if mode == OCCURS_CHECK_TRUE
        return BOOLEX_FALSE
    end
    if t2[1] == DU_CELL                             # isVar(*t2): try to make Var = Term
        t1, t2 = t2, t1
    end

    blockGC(ld, 0)
    rc = PL_error(ld, ERR_OCCURS_CHECK, t1, t2)
    unblockGC(ld, 0)

    return rc ? BOOLEX_TRUE : BOOLEX_FALSE
end

# ═════════════════════════════════════════════════════════════════════════════════════════════════
# THE BUILT-INS (V5a2, decision 5) — pl-prims.c's PRED_IMPLs of the predicates ported above, under
# upstream's C names (`PRED_IMPL(name, arity, fname, flags)` is `pl_<fname><arity>_va`), each a
# line-for-line port over term references: `A1` is `PL__t0`, `A2` is `PL__t0 + 1`, … — a built-in's
# handles ARE its frame's argument slots.
# ═════════════════════════════════════════════════════════════════════════════════════════════════


# PORT: pl-prims.c unify as pl_unify2_va
# (PRED_IMPL("=", 2, unify, 0))
"`=/2` (pl-prims.c)."
function pl_unify2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return PL_unify(ld, A1, A2) ? FTRUE : FFALSE
end

# PORT: pl-prims.c can_unify as can_unify_cells
# DIVERGES: on LOCATIONS (L1e e4): `unify_ptrs_cells`. Since AV4 the wakeup runs (`foreignWakeup`);
# from AV3 to AV4 a pending one was refused (a `NotPortedError` naming AV4).
"Whether the terms at locations `l1`, `l2` can be unified, without doing so (pl-prims.c `can_unify`); `ex` gets an exception."
function can_unify_cells(ld::PL_local_data{T}, l1::Int, l2::Int, ex::term_t)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        handle_exception = ex == 0
        ex == 0 && (ex = PL_new_term_ref(ld))
        if unify_ptrs_cells(ld, l1, l2, ALLOW_GC | ALLOW_SHIFT) && foreignWakeup(ld, ex)
            PL_discard_foreign_frame(ld, fid)
            return true
        end
        ld.exception_term != 0 && PL_is_variable(ld, ex) &&
            PL_put_term(ld, ex, ld.exception_term)
        !handle_exception && !PL_is_variable(ld, ex) && PL_clear_exception(ld)
        PL_discard_foreign_frame(ld, fid)
    end
    return false
end

# PORT: pl-prims.c not_unify as pl_not_unify2_va
# (PRED_IMPL("\\=", 2, not_unify, 0))
# DIVERGES: the quick tests on words are the kernel's atomic identity (`compare_primitives`):
# two atomic terms unify exactly when they are identical, as upstream's word and indirect tests
# decide; a compound or an attributed variable on either side goes to the full check.
"`\\=/2` (pl-prims.c): the arguments cannot unify; an occurs-check error is raised again."
function pl_not_unify2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    k1, w1, _ = _deref_loc(ld, -(A1 + 1))                    # deRef(p1); w1 = *p1 (L1e e4: the cells)
    k2, w2, _ = _deref_loc(ld, -(A1 + 2))                    # deRef(p2); w2 = *p2
    if k1 == DU_CELL || k2 == DU_CELL                   # isVar(w1) || isVar(w2)
        ld.prolog_flag_occurs_check == OCCURS_CHECK_FALSE && return FFALSE   # can unify
    elseif k1 == k2 && w1 == w2                         # w1 == w2
        return FFALSE
    elseif k1 == DU_ATTVAR || k2 == DU_ATTVAR           # isAttVar(w1) || isAttVar(w2): goto full_check
    elseif !(k1 == DU_WORD && _is_gcompound(w1) && k2 == DU_WORD && _is_gcompound(w2))
        return if compare_primitives_cells(ld, k1, w1, 0, k2, w2, 0, CMP_MODE_EQUAL) ==
            CMP_EQUAL
            FFALSE                           # tag(w1) != tag(w2), the atomic cases
        else
            FTRUE                           # tag(w1) != tag(w2), the atomic cases
        end                           # tag(w1) != tag(w2), the atomic cases
    end
    ex = PL_new_term_ref(ld)                            # full_check:
    can_unify_cells(ld, -(A1 + 1), -(A1 + 2), ex) && return FFALSE
    PL_is_variable(ld, ex) || return PL_raise_exception(ld, ex) ? FTRUE : FFALSE
    return FTRUE
end

# PORT: pl-prims.c unify_with_occurs_check as pl_unify_with_occurs_check2_va
# (PRED_IMPL("unify_with_occurs_check", 2, unify_with_occurs_check, 0))
"`unify_with_occurs_check/2` (pl-prims.c): `=` with the `occurs_check` flag `true` for its duration."
function pl_unify_with_occurs_check2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    old = ld.prolog_flag_occurs_check
    ld.prolog_flag_occurs_check = OCCURS_CHECK_TRUE
    rc = PL_unify(ld, A1, A2)
    ld.prolog_flag_occurs_check = old
    return rc ? FTRUE : FFALSE
end

# ── type checking (pl-prims.c), registered since V6b ─────────────────────────────────────────────
# PORT: pl-prims.c subsumes as subsumes_cells
# DIVERGES: on the cells: the variables of `specific` are `term_variables_to_termv_cells`' term references
# (maxcount `~0` is `typemax(Int)`), and the visited marks are
# `visitedWord_cells` / `unvisit_cells`. A pending wakeup runs (`foreignWakeup`, since AV4).
"Whether `general` subsumes `specific`: unifying them binds no variable of `specific` (pl-prims.c `subsumes`)."
function subsumes_cells(
    ld::PL_local_data{T}, general::term_t, specific::term_t
)::Bool where {T}
    n, v0 = term_variables_to_termv_cells(ld, specific, typemax(Int), 0)
    n == TV_EXCEPTION && return false

    omode = ld.prolog_flag_occurs_check
    ld.prolog_flag_occurs_check = OCCURS_CHECK_FALSE
    rc = PL_unify(ld, general, specific)
    ld.prolog_flag_occurs_check = omode

    ex = 0
    if rc
        ex = PL_new_term_ref(ld)
        if ex != 0 && foreignWakeup(ld, ex)
            ok = true
            for i in 0:(n - 1)
                k, _, p = _deref_loc(ld, -(v0 + i + 1))     # Word p = valTermRef(v0+i); deRef(p)
                if !(k == DU_CELL || k == DU_ATTVAR) || (p > 0 && visitedWord_cells(ld, p))   # (a slot: the only one, n == 1)
                    ok = false
                    break
                end
            end
            unvisit_cells(ld)                               # unvisit()
            return ok
        end
    end

    if ex != 0 && !PL_is_variable(ld, ex)
        return PL_raise_exception(ld, ex)
    end
    return false
end

# PORT: pl-prims.c subsumes_term as pl_subsumes_term2_va
# (PRED_IMPL("subsumes_term", 2, subsumes_term, PL_FA_ISO))
"`subsumes_term(@General, @Specific)`: `General` is more general than `Specific`, with no binding left behind (pl-prims.c)."
function pl_subsumes_term2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    fid = PL_open_foreign_frame(ld)
    rc = subsumes_cells(ld, PL__t0, PL__t0 + 1)
    PL_discard_foreign_frame(ld, fid)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-prims.c nonvar as pl_nonvar1_va
# (PRED_IMPL("nonvar", 1, nonvar, 0))
"`nonvar/1` (pl-prims.c): the argument is not an unbound variable."
function pl_nonvar1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_variable(ld, A1) ? FFALSE : FTRUE
end

# PORT: pl-prims.c var as pl_var1_va
# (PRED_IMPL("var", 1, var, 0))
"`var/1` (pl-prims.c): the argument is an unbound variable."
function pl_var1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_variable(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c integer as pl_integer1_va
# (PRED_IMPL("integer", 1, integer, 0))
"`integer/1` (pl-prims.c): the argument is an integer."
function pl_integer1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_integer(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c float as pl_float1_va
# (PRED_IMPL("float", 1, float, 0))
"`float/1` (pl-prims.c): the argument is a float."
function pl_float1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_float(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c rational as pl_rational1_va
# (PRED_IMPL("rational", 1, rational, 0))
"`rational/1` (pl-prims.c): the argument is a rational number, an integer included."
function pl_rational1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_rational(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c string as pl_string1_va
# (PRED_IMPL("string", 1, string, 0))
"`string/1` (pl-prims.c): the argument is a string."
function pl_string1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_string(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c number as pl_number1_va
# (PRED_IMPL("number", 1, number, 0))
"`number/1` (pl-prims.c): the argument is a number."
function pl_number1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_number(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c atom as pl_atom1_va
# (PRED_IMPL("atom", 1, atom, 0))
"`atom/1` (pl-prims.c): the argument is a text atom (not `[]`)."
function pl_atom1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_atom(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c atomic as pl_atomic1_va
# (PRED_IMPL("atomic", 1, atomic, 0))
"`atomic/1` (pl-prims.c): the argument is atomic."
function pl_atomic1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_atomic(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c compound as pl_compound1_va
# (PRED_IMPL("compound", 1, compound, 0))
"`compound/1` (pl-prims.c): the argument is a compound term."
function pl_compound1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_compound(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c callable as pl_callable1_va
# (PRED_IMPL("callable", 1, callable, PL_FA_ISO))
"`callable/1` (pl-prims.c): the argument is callable."
function pl_callable1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return PL_is_callable(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c equal as pl_equal2_va
# (PRED_IMPL("==", 2, equal, 0))
# DIVERGES: no `CMP_ERROR` test: equality mode raises nothing (no memory overflow in the kernel; only the order mode raises, with the flag `incomparable` at `error`).
"`==/2` (pl-prims.c): the arguments are identical."
function pl_equal2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0                                              # on the cells (L1d step 1):
    return if compareStandard_cells(ld, -(A1 + 1), -(A1 + 2), true) == CMP_EQUAL
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-prims.c nonequal as pl_nonequal2_va
# (PRED_IMPL("\\==", 2, nonequal, 0))
# DIVERGES: no `CMP_ERROR` test (see `pl_equal2_va`).
"`\\==/2` (pl-prims.c): the arguments are not identical."
function pl_nonequal2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0                                              # on the cells (L1d step 1):
    return if compareStandard_cells(ld, -(A1 + 1), -(A1 + 2), true) == CMP_EQUAL
        FFALSE
    else
        FTRUE
    end
end

# PORT: pl-prims.c PL_same_term
# DIVERGES (since L1f f1c): on the words (`_deref_loc`): an unbound cell is the same term only as the same cell;
# equal words; two indirects — value-table words or a slot's side words (f3-1) — by `equalIndirect`:
# the term type's `gnd_equal` on their values (SWI's identity: `1` and `1.0` differ), so two equal big
# integers are the same term wherever they are held, as swipl's (audit D-0117 (a)).
"Whether term references `t1` and `t2` hold the same term — the same variable or compound, or equal atomic values (pl-prims.c)."
function PL_same_term(ld::PL_local_data{T}, t1::term_t, t2::term_t)::Bool where {T}
    k1, w1, p1 = _deref_loc(ld, -(t1 + 1))                  # deRef(t1)
    k2, w2, p2 = _deref_loc(ld, -(t2 + 1))                  # deRef(t2)
    k1 == DU_CELL && return k2 == DU_CELL && p1 == p2       # isVar(*t1): t1 == t2
    w1 == w2 && return true                                 # *t1 == *t2
    if (_is_vword(w1) || _is_side_word(w1)) &&              # isIndirect(*t1) &&
        (_is_vword(w2) || _is_side_word(w2))                 # isIndirect(*t2)
        return gnd_equal(_value_term(ld, w1), _value_term(ld, w2))   # equalIndirect
    end
    return false
end

# PORT: pl-prims.c same_term as pl_same_term2_va
# (PRED_IMPL("same_term", 2, same_term, 0))
"`same_term(@T1, @T2)`: `T1` and `T2` are the same term — the same variable or compound, or equal atomic values."
function pl_same_term2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return PL_same_term(ld, A1, A2) ? FTRUE : FFALSE
end

# PORT: pl-prims.c $term_id as pl_term_id2_va
# (PRED_IMPL("$term_id", 2, term_id, 0))
# DIVERGES: the identity is the functor cell's global POSITION less one (`(Word)f-gBase`: the first cell, position 1,
# is `gBase`; src/pl-write.jl's `_G` names are made the same way). Upstream's offset moves when the global stack
# is shifted or collected; here no shift moves a position, and a garbage collection moves it as it moves `f` upstream.
"`'\$term_id'(+Term, -Id)`: `Id` is the integer that identifies the compound `Term` by where it lives on the global stack (pl-prims.c)."
function pl_term_id2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    k, w, _ = _deref_loc(ld, -(A1 + 1))                      # Word t1 = valTermRef(A1); deRef(t1)
    if k == DU_WORD && _is_gcompound(w)                      # isTerm(*t1)
        f = valPtr(w)                                        # Functor f = valueTerm(*t1)
        return PL_unify_int64(ld, A2, f - 1) ? FTRUE : FFALSE   # PL_unify_int64(A2, (Word)f-gBase)
    end

    return PL_type_error(ld, "compound", A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c compare as pl_compare3_va
# (PRED_IMPL("compare", 3, compare, PL_FA_ISO))
# An incomparable pair (flag `incomparable` at `error`) fails with the error pending (`CMP_ERROR`). An atom is any symbol, `[]` included (`isAtom`:
# SWI-7's `[]` is an atom to it).
"`compare/3` (pl-prims.c): the order of the second and third arguments, unified with or checked against the first."
function pl_compare3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    # the order's argument on the WORDS (L1d step 1): `Word d = valTermRef(A1); deRef(d)` — a cell that
    # `canBind` (unbound, or since AV1b attributed) takes the answer's atom word (`PL_unify_atom(A1, a)`:
    # `bindConst` on the cell, no term read)
    k, w, dp = _deref_loc(ld, -(A1 + 1))
    p1, p2 = -(A2 + 1), -(A2 + 2)                            # Word p1 = valTermRef(A2); p2 = p1+1 (cells, L1d)
    given = !(k == DU_CELL || k == DU_ATTVAR)                # canBind(*d) ⇒ a = 0 (AV1b)
    kk = UInt64(0)
    if given
        if k == DU_WORD && isAtomW(w)                       # isAtom(*d)
            kk = sym_key(_atom_value(ld, w))
        else                                                 # a compound word, a value
            return PL_type_error(ld, "atom", A1) ? FTRUE : FFALSE
        end
    end
    smaller = false
    if given
        if kk == sym_key(mk_sym(T, :(=)))                    # ATOM_equals
            return compareStandard_cells(ld, p1, p2, true) == CMP_EQUAL ? FTRUE : FFALSE
        end
        smaller = kk == sym_key(mk_sym(T, :<))               # ATOM_smaller
        if !smaller && kk != sym_key(mk_sym(T, :>))          # ATOM_larger
            return PL_error(ld, ERR_DOMAIN, mk_sym(T, :order), A1) ? FTRUE : FFALSE
        end
    end
    val = compareStandard_cells(ld, p1, p2, false)
    val == CMP_ERROR && return FFALSE                        # an incomparable pair: the error is raised
    if given                                                 # diff is given
        return (smaller ? val < 0 : val > 0) ? FTRUE : FFALSE
    end
    a = if val < 0
        :<
    elseif val > 0
        :>
    else
        :(=)
    end              # unify diff
    if k == DU_CELL
        _bind_const!(ld, dp, _atom_word!(ld, mk_sym(T, a)))  # PL_unify_atom(A1, a) on the cell
        return FTRUE
    end
    return PL_unify_atom(ld, A1, mk_sym(T, a)) ? FTRUE : FFALSE
end

# PORT: pl-prims.c partial_compare as pl_partial_compare3_va
# (PRED_IMPL("partial_compare", 3, partial_compare, 0))
# DIVERGES: on the cells; no `PL_new_term_refs`/`ensureStackSpace` before the walk (no stack to shift
# under the two `Word`s: positions stay valid), the culprit pair is two LOCATIONS (`compare_std_cells`'
# `cul`), made into the term's two arguments by `_slot_link_loc!` (upstream's `linkValG`) and the
# answer built with `PL_cons_functor` and unified (upstream's `PL_unify_term`).
"""
    partial_compare(?Order, @Term1, @Term2)

`partial_compare/3` (pl-prims.c): as `compare/3`, but only decides the order if that decision is
stable under further instantiation. If it depends on a variable, `Order` is unified with
`undecided(Sub1, Sub2)`, the first pair of subterms that could not be compared; for a rational tree
with no order, `incomparable(Sub1, Sub2)`.
"""
function pl_partial_compare3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    p1, p2 = -(PL__t0 + 2), -(PL__t0 + 3)                    # Word p1 = valTermRef(A2); p2 = p1+1
    w_undecided = _atom_word!(ld, mk_sym(T, :undecided))
    w_incomparable = _atom_word!(ld, mk_sym(T, :incomparable))
    f_undecided = lookupFunctorDef(ld.functors, w_undecided, 2)      # FUNCTOR_undecided2
    f_incomparable = lookupFunctorDef(ld.functors, w_incomparable, 2)  # FUNCTOR_incomparable2

    k, w, _ = _deref_loc(ld, -(A1 + 1))                      # Word d = valTermRef(A1); deRef(d)
    if !(k == DU_CELL || k == DU_ATTVAR)                     # !canBind(*d): Order is given, validate
        if k == DU_WORD && isAtomW(w)                        # isAtom(*d)
            kk = sym_key(_atom_value(ld, w))
            if !(
                kk == sym_key(mk_sym(T, :<)) || kk == sym_key(mk_sym(T, :(=))) ||
                kk == sym_key(mk_sym(T, :>))
            )
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :partial_order), A1)
                return FFALSE
            end
        elseif !(
            k == DU_WORD && _is_gcompound(w) &&         # isTerm(*d) && (FUNCTOR_undecided2 ||
            (ld.gstack[valPtr(w)] == f_undecided ||     #                FUNCTOR_incomparable2)
             ld.gstack[valPtr(w)] == f_incomparable)
        )
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :partial_order), A1)
            return FFALSE
        end
    end

    cul = Int[0, 0]                                          # Word c1 = NULL, c2 = NULL
    val = compare_std_cells(ld, p1, p2, CMP_MODE_PARTIAL, cul)

    if val == CMP_UNDECIDED || val == CMP_INCOMPARABLE
        cv = PL_new_term_refs(ld, 2)
        _slot_link_loc!(ld, cv + 1, _deref_loc(ld, cul[1]))  # *valTermRef(cv+0) = linkValG(c1)
        _slot_link_loc!(ld, cv + 2, _deref_loc(ld, cul[2]))  # *valTermRef(cv+1) = linkValG(c2)
        ans = PL_new_term_ref(ld)
        fd = val == CMP_UNDECIDED ? f_undecided : f_incomparable
        PL_cons_functor(ld, ans, fd, cv, cv + 1)
        return PL_unify(ld, A1, ans) ? FTRUE : FFALSE
    end

    a = val < 0 ? :< : (val > 0 ? :> : :(=))
    return PL_unify_atom(ld, A1, mk_sym(T, a)) ? FTRUE : FFALSE
end

# PORT: pl-prims.c std_lt as pl_std_lt2_va
# (PRED_IMPL("@<", 2, std_lt, 0)) — on the CELLS (L1d step 1)
# `CMP_ERROR` (the flag `incomparable` at `error`): fail with the exception pending; the three below likewise.
"`@</2` (pl-prims.c `std_lt`): the first argument before the second in the standard order."
function pl_std_lt2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p1, p2 = -(PL__t0 + 1), -(PL__t0 + 2)                    # Word p1 = valTermRef(A1); p2 = p1+1
    rc = compareStandard_cells(ld, p1, p2, false)
    rc == CMP_ERROR && return FFALSE
    return rc < 0 ? FTRUE : FFALSE   # rc < 0
end

# PORT: pl-prims.c std_leq as pl_std_leq2_va
"`@=</2` (pl-prims.c `std_leq`): the first argument not after the second in the standard order."
function pl_std_leq2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p1, p2 = -(PL__t0 + 1), -(PL__t0 + 2)
    rc = compareStandard_cells(ld, p1, p2, false)
    rc == CMP_ERROR && return FFALSE
    return rc <= 0 ? FTRUE : FFALSE   # rc <= 0
end

# PORT: pl-prims.c std_gt as pl_std_gt2_va
"`@>/2` (pl-prims.c `std_gt`): the first argument after the second in the standard order."
function pl_std_gt2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p1, p2 = -(PL__t0 + 1), -(PL__t0 + 2)
    rc = compareStandard_cells(ld, p1, p2, false)
    rc == CMP_ERROR && return FFALSE
    return rc > 0 ? FTRUE : FFALSE   # rc > 0
end

# PORT: pl-prims.c std_geq as pl_std_geq2_va
"`@>=/2` (pl-prims.c `std_geq`): the first argument not before the second in the standard order."
function pl_std_geq2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p1, p2 = -(PL__t0 + 1), -(PL__t0 + 2)
    rc = compareStandard_cells(ld, p1, p2, false)
    rc == CMP_ERROR && return FFALSE
    return rc >= 0 ? FTRUE : FFALSE   # rc >= 0
end

# PORT: pl-prims.c ?= as pl_can_compare2_va
# (PRED_IMPL("?=", 2, can_compare, 0))
"`?=/2` (pl-prims.c): it can be decided now and forever whether the arguments are equal."
function pl_can_compare2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    fid = PL_open_foreign_frame(ld)
    rc = PL_unify(ld, A1, A2)
    if rc
        fr = ld.fliframes[fliFrameOfFid(ld, fid)]      # FliFrame fr = valTermRef(fid)
        if fr.mark.trailtop != length(ld.trail)         # fr->mark.trailtop != tTop
            rc = false
        end
    elseif ld.exception_term != 0
        PL_close_foreign_frame(ld, fid)                 # keep exception
        return FFALSE
    else
        rc = true                                       # could not unify
    end
    PL_discard_foreign_frame(ld, fid)
    return rc ? FTRUE : FFALSE
end


# ── unifiable/3 on the CELLS (L1e e4; the workspace's L1_plan/stageL1e_design.md §4) ──────────────
# PORT: pl-prims.c unifiable_occurs_check as unifiable_occurs_check_cells
# DIVERGES: on term references, the variable's cell and the term's location (`var_occurs_in_cells`, L1d
# step 2); the error built on the cells (`failed_unify_with_occurs_check_cells`, f3b-4). Both
# callers pass a variable (`PL_is_variable`), so `t1` is an unbound cell or an attributed variable (the C reads
# neither kind: `var_occurs_in` compares the dereferenced pointer).
"Whether binding the variable `t1` references to the term `t2` references passes the occurs check (pl-prims.c)."
function unifiable_occurs_check_cells(
    ld::PL_local_data{T}, t1::term_t, t2::term_t
)::Bool where {T}
    flag = ld.prolog_flag_occurs_check
    flag == OCCURS_CHECK_FALSE && return true
    k, w, p = _deref_loc(ld, -(t1 + 1))
    @assert k == DU_CELL || k == DU_ATTVAR          # PL_is_variable(t1) at both call sites
    var_occurs_in_cells(ld, p, -(t2 + 1)) || return true
    return failed_unify_with_occurs_check_cells(
        ld, (k, w, p), _deref_loc(ld, -(t2 + 1)), flag
    ) == BOOLEX_TRUE
end

# PORT: pl-prims.c unify_all_trail_ptrs as unify_all_trail_ptrs_cells
# DIVERGES: on locations of slots (upstream takes the two term references); returns `(rc, mark)`, where upstream sets `*m`.
"Unify the terms at locations `l1`, `l2`, every binding on the trail above the returned mark; undone on plain failure (pl-prims.c)."
function unify_all_trail_ptrs_cells(
    ld::PL_local_data{T}, l1::Int, l2::Int
)::Tuple{Bool, mark} where {T}
    while true                                          # for(;;)
        m = Mark(ld)
        ld.mark_bar = NO_MARK_BAR                       # every assignment trailed
        rc = raw_unify_cells(ld, l1, l2)
        if rc == BOOLEX_TRUE                            # the caller discards the mark
            # ORIGINAL (audit D-0162 item 3): the bar is still off when the unification returns — so every
            # wakeup-list cell `registerWakeup` changed was trailed as an address AND a value entry, which is
            # why unifiable's restore never takes its address-entry branch (AV3-P7 equivalent, D-0100).
            @assert ld.mark_bar == NO_MARK_BAR "unify_all_trail_ptrs: the bar was on during the unification"
            return (true, m)
        elseif rc == BOOLEX_FALSE                       # Terms did not unify
            ld.exception_term == 0 && Undo!(ld, m)      # check for occurs error
            DiscardMark(ld, m)
            return (false, m)
        else                                            # Stack overflow
            Undo!(ld, m)
            DiscardMark(ld, m)
            makeMoreStackSpace(ld, rc, ALLOW_GC | ALLOW_SHIFT) || return (false, m)
        end
    end
end

# ORIGINAL: `[T1 = T2]` laid out at gTop from two term references (upstream: PL_unify_term with
# FUNCTOR_dot2, FUNCTOR_equals2, PL_TERM t1, PL_TERM t2, ATOM_nil), unified with `subst`.
function _unifiable_single!(
    ld::PL_local_data{T}, t1::term_t, t2::term_t, subst::term_t
)::Bool where {T}
    p = allocGlobalCells!(ld, 6)
    ld.gstack[p] = ld.functor_dot2
    ld.gstack[p + 1] = consPtr(p + 3, TAG_COMPOUND | STG_GLOBAL)
    ld.gstack[p + 2] = ld.atom_nil_w
    ld.gstack[p + 3] = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(=))), 2)
    _cell_link_lower!(ld, p + 4, t1 + 1)            # PL_TERM, t1: an unbound slot is bound to the cell (S13LV3)
    _cell_link_lower!(ld, p + 5, t2 + 1)            # PL_TERM, t2
    r = PL_new_term_ref(ld)
    ld.slots[r + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)
    return PL_unify(ld, r, subst)
end

# ORIGINAL (AV3): one restore of `unifiable`'s attvar branch (pl-prims.c, "restore tail/head of wakeup
# list"): the trail's top entry is a value entry — the cell below it gets its old value back — or an
# address entry, whose cell is cleared (`setVar`); the entries are popped (upstream: `tt--`, then
# `tTop = m.trailtop`).
"Undo one wakeup-list assignment of an attvar binding at the trail's top (pl-prims.c `unifiable`)."
function _unifiable_restore_wakeup_cell!(ld::PL_local_data)::Nothing
    e = pop!(ld.trail)                                        # p = (--tt)->address
    if isTrailVal(e)                                          # if ( isTrailVal(p) )
        a = pop!(ld.trail)                                    #   tt--
        _untrail_value!(ld, a, ld.gstack[trailValP(e)])       #   *tt->address = trailVal(p)
    else
        _untrail!(ld, e)                                      # else setVar(*p)
    end
    return nothing
end

# PORT: pl-prims.c unifiable as unifiable_cells
# DIVERGES: on the cells (L1e e4): the substitution list laid out at gTop from the trail, newest binding first,
# 6 cells per binding as upstream (`[V = Value|…]`: `gp[4] = makeRefG(p)`, `gp[5] = *p`, `setVar(*p)`); exactly
# the cells it uses are allocated (upstream allocates `(tt-mt)*6+1` and lowers gTop), so the count
# skips an attvar assignment's wakeup entries as the list loop does. An attributed variable's binding
# (AV3: `assignAttVar`'s trailed pattern, pl-attvar.c) is undone as upstream's: the attvar re-inserted,
# the wakeup list's tail and head (or the old tail cell) restored. `LD->alerted` is NOT touched (as
# upstream): the next check point clears the bit and finds the list empty. The retry is upstream's: when the
# `(tt-mt)*6+1` cells do not fit (`hasGlobalSpace`), the unification is undone,
# `makeMoreStackSpace` makes room and it runs again from the term references.
"`unifiable(T1, T2, Subst)` on the cells (pl-prims.c `unifiable`)."
function unifiable_cells(
    ld::PL_local_data{T}, t1::term_t, t2::term_t, subst::term_t
)::Bool where {T}
    if PL_is_variable(ld, t1)
        rc = PL_compare(ld, t1, t2)
        rc == CMP_EQUAL && return PL_unify_atom(ld, subst, mk_nil(T))
        rc == CMP_ERROR && return false
        unifiable_occurs_check_cells(ld, t1, t2) || return false
        return _unifiable_single!(ld, t1, t2, subst)
    end
    if PL_is_variable(ld, t2)
        unifiable_occurs_check_cells(ld, t2, t1) || return false
        return _unifiable_single!(ld, t2, t1, subst)
    end
    tt = mt = 0
    while true                                                # retry:
        ok, m = unify_all_trail_ptrs_cells(ld, -(t1 + 1), -(t2 + 1))
        ok || return false
        tt, mt = length(ld.trail), m.trailtop
        if tt <= mt                                           # no binding: DiscardMark(m); []
            DiscardMark(ld, m)
            return PL_unify_atom(ld, subst, mk_nil(T))
        end
        needed = (tt - mt) * 6 + 1
        if hasGlobalSpace(ld, needed)
            DiscardMark(ld, m)
            break
        end
        code = overflowCode(ld, needed)                       # int rc = overflowCode(needed);
        Undo!(ld, m)
        DiscardMark(ld, m)
        # rc = makeMoreStackSpace(rc, ..); if ( rc ) goto retry; return false;
        makeMoreStackSpace(ld, code, ALLOW_GC | ALLOW_SHIFT) || return false
    end
    n = 0                                                     # the bindings: a value entry and its
    i = tt                                                    # cell count once
    while i > mt
        if isTrailVal(ld.trail[i])                            # an attvar's assignment
            i -= 1                                            # its address entry
            i -= 1
            isTrailVal(ld.trail[i]) && (i -= 1)       # the wakeup list's tail
            i -= 1
            isTrailVal(ld.trail[i]) && (i -= 1)       # … its head (or the old tail cell)
        end
        n += 1
        i -= 1
    end
    list = allocGlobalCells!(ld, 6 * n + 1)                   # tail = list = gTop; gp = list+1
    ld.gstack[list] = ld.atom_nil_w                           # *list = ATOM_nil
    tail, gp = list, list + 1
    eq2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(=))), 2)
    while length(ld.trail) > mt                               # while(--tt >= mt)
        e = pop!(ld.trail)
        ld.gstack[tail] = consPtr(gp, TAG_COMPOUND | STG_GLOBAL)   # *tail = consPtr(&gp[0], …)
        ld.gstack[gp] = ld.functor_dot2
        ld.gstack[gp + 1] = consPtr(gp + 3, TAG_COMPOUND | STG_GLOBAL)
        ld.gstack[gp + 2] = ld.atom_nil_w
        tail = gp + 2
        ld.gstack[gp + 3] = eq2
        if isTrailVal(e)                                      # an assignment: the cell below it
            a = pop!(ld.trail)
            p2 = _trail_pos(a)
            ld.gstack[gp + 4] = makeRefG(p2)                  # gp[4] = makeRefG(p2)
            ld.gstack[gp + 5] = ld.gstack[p2]                 # gp[5] = *p2
            @assert isAttVar(ld.gstack[trailValP(e)])         # assert(isAttVar(trailVal(p)))
            ld.gstack[p2] = ld.gstack[trailValP(e)]           # re-insert the attvar: *tt->address = trailVal(p)
            _unifiable_restore_wakeup_cell!(ld)               # restore tail of wakeup list
            _unifiable_restore_wakeup_cell!(ld)               # restore head of wakeup list
        else
            p = _trail_pos(e)
            @assert _trail_stack(e) == TRAIL_GLOBAL "unifiable: a slot was bound"   # assert(onGlobalArea(p))
            ld.gstack[gp + 5] = ld.gstack[p]                  # gp[5] = *p
            ld.gstack[gp + 4] = makeRefG(p)                   # gp[4] = makeRefG(p)
            ld.gstack[p] = word(0)                            # setVar(*p)
        end
        gp += 6
    end
    r = PL_new_term_ref(ld)                                   # pushWordAsTermRef(list)
    ld.slots[r + 1] = ld.gstack[list]
    return PL_unify(ld, r, subst)
end

# PORT: pl-prims.c unifiable as pl_unifiable3_va
# (PRED_IMPL("unifiable", 3, unifiable, 0)) — on the cells since L1e e4 (`unifiable_cells`)
"`unifiable/3` (pl-prims.c)."
function pl_unifiable3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return unifiable_cells(ld, A1, A2, A3) ? FTRUE : FFALSE
end

# ── text and atoms (pl-prims.c, "ATOMS"), T1 (R2) ────────────────────────────────────────────────

# PORT: pl-prims.c text_length
# DIVERGES: the result of
# `PL_get_text` is a text or `nothing`; no `PL_free_text` (Julia's GC owns the bytes).
"`len` unified with the length of the text `s` holds, as `flags` (`CVT_*`) allow it (pl-prims.c)."
function text_length(
    ld::PL_local_data{T}, s::term_t, len::term_t, flags::UInt32
)::Bool where {T}
    flags |= CVT_EXCEPTION | UInt32(BUF_ALLOW_STACK)
    txt = PL_get_text(ld, s, flags)
    if txt !== nothing
        return unify_int64_ex(ld, len, PL_text_length(txt), true)      # PL_unify_int64_ex
    end
    return false
end

# PORT: pl-prims.c atom_length as pl_atom_length2_va
# (PRED_IMPL("atom_length", 2, atom_length, PL_FA_ISO))
"`atom_length/2` (pl-prims.c): the length of an atom, string, number or (not under `iso`) code or character list."
function pl_atom_length2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    flags = truePrologFlag(ld, PLFLAG_ISO) ? CVT_ATOM | CVT_STRING : CVT_ALL
    return text_length(ld, A1, A2, flags) ? FTRUE : FFALSE
end

# PORT: pl-prims.c X_AUTO
# DIVERGES: the `X_*` modes are `Int`s written in decimal (upstream: 0x00 … 0x80).
"`x_chars` mode: `name/2`, the text is an atom or a number (pl-prims.c)."
const X_AUTO = 0
# PORT: pl-prims.c X_ATOM
"`x_chars` mode: the first argument is an atom (pl-prims.c)."
const X_ATOM = 1
# PORT: pl-prims.c X_NUMBER
"`x_chars` mode: the first argument is a number (pl-prims.c)."
const X_NUMBER = 2
# PORT: pl-prims.c X_MASK
"`x_chars` mode: the bits of the first argument's kind (pl-prims.c)."
const X_MASK = 15
# PORT: pl-prims.c X_CHARS
"`x_chars` mode: the second argument is a character list (pl-prims.c)."
const X_CHARS = 16
# PORT: pl-prims.c X_STRING
"`x_chars` mode: the second argument is a string (pl-prims.c)."
const X_STRING = 32
# PORT: pl-prims.c X_NO_SYNTAX_ERROR
"`x_chars` mode: a text that is not a number fails, it raises no syntax error (pl-prims.c)."
const X_NO_SYNTAX_ERROR = 64
# PORT: pl-prims.c X_NO_LEADING_WHITE
"`x_chars` mode: the number's text may not start with layout (pl-prims.c)."
const X_NO_LEADING_WHITE = 128

# PORT: pl-prims.c x_chars
# DIVERGES: the texts are `PL_get_text`'s: an atom's or a string's is UTF-8 and NOT canonical, so the number
# case canonicalises `stext` first (upstream's are canonical already) and `PL_mb_text(REP_UTF8)` recodes an
# `ENC_WCHAR` text as upstream; `f_is_decimal(c)` (pl-read.c:253) is `PlDecimalW(c)`; the number is read from
# the text's bytes with the EOS appended (`str_number` takes a vector); `get_text_t` is `get_text_status`.
"""
The shared body of `name/2`, `atom_codes/2`, `atom_chars/2`, `number_codes/2`, `number_chars/2` and
`number_string/2` (pl-prims.c), `how` an `X_*` mode: `atom` is converted to the text `str` holds, or the other
way round. Raises the errors ISO asks for, `pred`/2 as the context.
"""
function x_chars(
    ld::PL_local_data{T}, pred::String, atom::term_t, str::term_t, how::Int
)::Bool where {T}
    flags2 = CVT_STRING | CVT_LIST | CVT_EXCEPTION
    atext = PL_get_text(ld, atom, (how & X_NUMBER) != 0 ? CVT_NUMBER : CVT_ATOMIC)

    if atext !== nothing                                # +,?
        out_type = if (how & X_CHARS) != 0
            PL_CHAR_LIST
        elseif (how & X_STRING) != 0
            PL_STRING
        else
            PL_CODE_LIST
        end
        fid = PL_open_foreign_frame(ld)
        ok = PL_unify_text(ld, str, 0, atext, out_type)

        if ok
            PL_close_foreign_frame(ld, fid)
            return ok
        end
        flags2 |= CVT_VARNOFAIL
        PL_discard_foreign_frame(ld, fid)
    elseif !PL_is_variable(ld, atom)
        mode = how & X_MASK
        type = if mode == X_ATOM
            :atom
        elseif mode == X_NUMBER
            :number
        else
            :atomic
        end
        return PL_error(ld, pred, 2, "", ERR_TYPE, mk_sym(T, type), atom)
    end

    # A complicated way to get the proper error message :(
    stext = PL_init_text()
    if (how & X_STRING) != 0
        noerr_flags = flags2 & ~CVT_EXCEPTION
        r = PL_get_text(ld, str, noerr_flags)
        gt = get_text_status(r)
        if gt == GT_TRUE
            stext = r::PL_chars_t
        elseif gt == GT_FALSE
            return PL_get_text(ld, str, CVT_STRING | CVT_EXCEPTION) !== nothing
        else                                            # GT_ISVAR
            return false
        end
    else
        r = PL_get_text(ld, str, flags2)
        get_text_status(r) == GT_TRUE || return false
        stext = r::PL_chars_t
    end

    mode = how & X_MASK
    if mode == X_ATOM
        @goto case_atom
    elseif mode == X_NUMBER || mode == X_AUTO
        nrc = NUM_ERROR
        PL_canonicalise_text_ex(ld, stext) || return false
        b = UInt8[]
        doparse = false
        if stext.encoding === ENC_ISO_LATIN_1
            b = UInt8[stext.text; 0x00]                 # s = stext.text.t, EOS-terminated
            doparse = true
        elseif stext.encoding === ENC_WCHAR
            ws = 0
            we = stext.length

            if mode == X_NUMBER && (how & X_NO_LEADING_WHITE) == 0
                while ws < we
                    if isBlankW(text_get_char(stext, ws))
                        ws += 1
                    else
                        break
                    end
                end
            end

            if ws < we
                c = text_get_char(stext, ws)
                if c == Int('-') || c == Int('+')
                    ws += 1
                end
            end

            if ws < we
                c = text_get_char(stext, ws)

                if PlDecimalW(c)                        # f_is_decimal(c)
                    PL_mb_text(ld, stext, REP_UTF8) || return false
                    b = UInt8[stext.text; 0x00]         # goto utf8
                    doparse = true
                end
            end
        end

        if doparse
            s = 1
            # ISO: number_codes(X, "  42")
            if mode == X_NUMBER && (how & X_NO_LEADING_WHITE) == 0
                s = utf8_skip_blanks(b, s)
            end

            n = number()
            nrc, q = str_number(ld, b, s, n, UInt32(0))
            if nrc == NUM_OK
                if q == length(b)                       # q == stext.text.t + stext.length
                    ok = PL_unify_number(ld, atom, n)
                    clearNumber(n)
                    return ok
                end
                clearNumber(n)
                nrc = NUM_ERROR
            end
        end

        if mode == X_AUTO
            @goto case_atom
        else
            if (how & X_NO_SYNTAX_ERROR) == 0
                return PL_error(ld, pred, 2, "", ERR_SYNTAX, str_number_error(nrc))
            else
                return false
            end
        end
    else
        error("x_chars: unknown mode")                  # assert(0)
    end

    @label case_atom
    return PL_unify_text(ld, atom, 0, stext, PL_ATOM)
end

# PORT: pl-prims.c name as pl_name2_va
# (PRED_IMPL("name", 2, name, 0))
"`name/2` (pl-prims.c): an atom or number and its code list; a code list that reads as a number is a number."
function pl_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return x_chars(ld, "name", PL__t0, PL__t0 + 1, X_AUTO) ? FTRUE : FFALSE
end

# PORT: pl-prims.c atom_chars as pl_atom_chars2_va
# (PRED_IMPL("atom_chars", 2, atom_chars, PL_FA_ISO))
"`atom_chars/2` (pl-prims.c): an atomic and the list of its characters."
function pl_atom_chars2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return x_chars(ld, "atom_chars", PL__t0, PL__t0 + 1, X_ATOM | X_CHARS) ? FTRUE : FFALSE
end

# PORT: pl-prims.c atom_codes as pl_atom_codes2_va
# (PRED_IMPL("atom_codes", 2, atom_codes, PL_FA_ISO))
"`atom_codes/2` (pl-prims.c): an atomic and the list of its character codes."
function pl_atom_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return x_chars(ld, "atom_codes", PL__t0, PL__t0 + 1, X_ATOM) ? FTRUE : FFALSE
end

# PORT: pl-prims.c number_chars as pl_number_chars2_va
# (PRED_IMPL("number_chars", 2, number_chars, PL_FA_ISO))
"`number_chars/2` (pl-prims.c): a number and the list of the characters that write it."
function pl_number_chars2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if x_chars(ld, "number_chars", PL__t0, PL__t0 + 1, X_NUMBER | X_CHARS)
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-prims.c number_codes as pl_number_codes2_va
# (PRED_IMPL("number_codes", 2, number_codes, PL_FA_ISO))
"`number_codes/2` (pl-prims.c): a number and the list of the character codes that write it."
function pl_number_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return x_chars(ld, "number_codes", PL__t0, PL__t0 + 1, X_NUMBER) ? FTRUE : FFALSE
end

# PORT: pl-prims.c number_string as pl_number_string2_va
# (PRED_IMPL("number_string", 2, number_string, 0))
"`number_string/2` (pl-prims.c): a number and the string that writes it; a string that is no number fails."
function pl_number_string2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if x_chars(
        ld, "number_string", PL__t0, PL__t0 + 1,
        X_NUMBER | X_STRING | X_NO_SYNTAX_ERROR | X_NO_LEADING_WHITE
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-prims.c char_code as pl_char_code2_va
# (PRED_IMPL("char_code", 2, char_code, PL_FA_ISO))
"`char_code/2` (pl-prims.c): a one-character atom and its code."
function pl_char_code2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    atom = PL__t0
    chr = PL__t0 + 1
    vatom = PL_is_variable(ld, atom)
    vchr = PL_is_variable(ld, chr)
    achr = -1
    cchr = -1

    if vatom && vchr
        return PL_error(ld, ERR_INSTANTIATION) ? FTRUE : FFALSE
    end

    if !vatom
        a = PL_get_atom(ld, atom)
        if a === nothing || (achr = charCode(a)) == -1
            return PL_error(ld, ERR_TYPE, mk_sym(T, :character), atom) ? FTRUE : FFALSE
        end
    end

    if !vchr
        n = PL_get_integer_ex(ld, chr)
        n === nothing && return FFALSE

        if !VALID_CODE_POINT(n)
            return PL_error(ld, ERR_TYPE, mk_sym(T, :character_code), chr) ? FTRUE : FFALSE
        end

        cchr = n
    end

    achr == cchr && return FTRUE
    if vatom
        return PL_unify_atom(ld, atom, codeToAtom(T, cchr)) ? FTRUE : FFALSE
    else
        return PL_unify_integer(ld, chr, achr) ? FTRUE : FFALSE
    end
end

# PORT: pl-prims.c is_code
# DIVERGES: on a dereferenced location's `(kind, word)`; a small integer is a tagged one (`isTaggedInt`), or on a
# term type that tags no integer its value-table word's (`_untagged_int`, as `get_arg_integer_ex` reads it).
"Whether the dereferenced `(k, w)` is an integer that is a code point (pl-prims.c)."
function is_code(ld::PL_local_data{T}, k::UInt8, w::word)::Bool where {T}
    k == DU_VALUE || return false
    v = isTaggedIntW(w) ? valInt(w) : _untagged_int(ld, w)    # isTaggedInt(w): valInt(w)
    return v !== nothing && VALID_CODE_POINT(Int(v))
end

# PORT: pl-prims.c is_char
# DIVERGES: on a dereferenced location's `(kind, word)`; `charCode` is the one-character test (a text atom of one
# character: `[]` and a blob are no text), where upstream takes the atom's text and its `PL_text_length`.
"Whether the dereferenced `(k, w)` is an atom of one character (pl-prims.c)."
function is_char(ld::PL_local_data{T}, k::UInt8, w::word)::Bool where {T}
    (k == DU_WORD && isAtomW(w)) || return false
    return charCode(_atom_value(ld, w)) != -1
end

# PORT: pl-prims.c $is_char_code as pl_is_char_code1_va
# (PRED_IMPL("$is_char_code", 1, is_char_code, 0))
"`'\$is_char_code'(@Term)`: `Term` is an integer that is a code point (pl-prims.c)."
function pl_is_char_code1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    k, w, _ = _deref_loc(ld, -(PL__t0 + 1))             # p = valTermRef(A1); deRef(p)
    return is_code(ld, k, w) ? FTRUE : FFALSE
end

# PORT: pl-prims.c $is_char as pl_is_char1_va
# (PRED_IMPL("$is_char", 1, is_char, 0))
"`'\$is_char'(@Term)`: `Term` is an atom of one character (pl-prims.c)."
function pl_is_char1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    k, w, _ = _deref_loc(ld, -(PL__t0 + 1))             # p = valTermRef(A1); deRef(p)
    return is_char(ld, k, w) ? FTRUE : FFALSE
end

# PORT: pl-prims.c is_text_list
# DIVERGES: the test is a flag, `chars` (upstream's function pointer `test`: `is_char` when true, else `is_code`);
# `skip_list(p, &tail)` at the 1000th element is `skip_list_cells` on the position `p`.
"Whether the list `text` holds is a proper list of codes (`chars` false) or characters, and unify `lent` with its length (pl-prims.c)."
function is_text_list(
    ld::PL_local_data{T}, text::term_t, lent::term_t, chars::Bool
)::Bool where {T}
    k, w, p = _deref_loc(ld, -(text + 1))               # p = valTermRef(text); deRef(p)
    len = 0

    while _is_list_word(ld, k, w)                       # isList(*p)
        hk, hw, _ = _deref_loc(ld, valPtr(w) + 1)       # av = HeadList(p); deRef2(av, h)
        (chars ? is_char(ld, hk, hw) : is_code(ld, hk, hw)) || return false
        k, w, p = _deref_loc(ld, valPtr(w) + 2)         # deRef2(av+1, p)

        if (len += 1) == 1000
            _, tk, tw, _ = skip_list_cells(ld, p)       # skip_list(p, &tail)
            (tk == DU_WORD && tw == ld.atom_nil_w) || return false   # !isNil(*tail)
        end
    end

    return k == DU_WORD && w == ld.atom_nil_w && PL_unify_integer(ld, lent, len)   # isNil(*p) && PL_unify_int64(lent, len)
end

# PORT: pl-prims.c $is_code_list as pl_is_code_list2_va
# (PRED_IMPL("$is_code_list", 2, is_code_list, 0))
"`'\$is_code_list'(@Term, -Length)`: `Term` is a proper list of code points, `Length` its length (pl-prims.c)."
function pl_is_code_list2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return is_text_list(ld, PL__t0, PL__t0 + 1, false) ? FTRUE : FFALSE
end

# PORT: pl-prims.c $is_char_list as pl_is_char_list2_va
# (PRED_IMPL("$is_char_list", 2, is_char_list, 0))
"`'\$is_char_list'(@Term, -Length)`: `Term` is a proper list of one-character atoms, `Length` its length (pl-prims.c)."
function pl_is_char_list2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return is_text_list(ld, PL__t0, PL__t0 + 1, true) ? FTRUE : FFALSE
end

# PORT: pl-prims.c atom_number as pl_atom_number2_va
# (PRED_IMPL("atom_number", 2, atom_number, 0))
# DIVERGES: the bytes `PL_get_nchars` answers have no NUL of their own, so one is added for `str_number` (`EOS`).
"""
`atom_number/2` (pl-prims.c): the number a text atom or string writes, by `str_number` with no
flags (so no escapes: `0'\\n` fails); else the atom a number writes; else a type error.
"""
function pl_atom_number2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    s = PL_get_nchars(ld, A1, REP_UTF8 | CVT_ATOM | CVT_STRING)
    if s !== nothing                                # PL_get_nchars(A1, &len, &s, REP_UTF8|CVT_ATOM|CVT_STRING)
        b = UInt8[s[2]; 0x00]                       # char *s, EOS-terminated
        n = number()
        rc, q = str_number(ld, b, 1, n, UInt32(0))
        if rc == NUM_OK
            if b[q] == 0x00                         # *q == EOS
                ok = PL_unify_number(ld, A2, n)
                clearNumber(n)
                return ok ? FTRUE : FFALSE
            end
            clearNumber(n)
            return FFALSE
        end
        return FFALSE
    end
    s = PL_get_nchars(ld, A2, CVT_NUMBER)
    if s !== nothing                                # PL_get_nchars(A2, &len, &s, CVT_NUMBER)
        return PL_unify_atom_nchars(ld, A1, s[1], s[2]) ? FTRUE : FFALSE
    end
    if !PL_is_variable(ld, A2)
        return PL_error(ld, ERR_TYPE, mk_sym(T, :number), A2) ? FTRUE : FFALSE
    elseif !PL_is_atom(ld, A1)
        return PL_error(ld, ERR_TYPE, mk_sym(T, :atom), A1) ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-prims.c collation_key as pl_collation_key2_va
# (PRED_IMPL("collation_key", 2, collation_key, 0))
# DIVERGES: the locale is libc's current `LC_COLLATE` (`setlocale/3` sets it; the kernel's locale handling is owner CT1);
# the text is `PL_get_wchars`'s in a NUL-ended `Vector{Cwchar_t}`, and a NUL in it ends the
# string for `wcsxfrm` as in C; a `wcsxfrm` return of `(size_t)-1` (a text the locale cannot transform) fails where
# upstream's loop would grow its buffer without end. A key holding a weight that is no code point (a locale's collation table
# has such) is `representation_error(code_point)`, raised by `PL_unify_wchars`, as upstream's. The buffer grows as
# upstream's: 256, then n+1, then doubled (see (*) in pl-prims.c).
"`collation_key(+Atom, -Key)` (pl-prims.c): `Key` is a string that sorts as `Atom` does in the collation locale (`wcsxfrm`)."
function pl_collation_key2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    t = PL_get_wchars(ld, A1, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
    t === nothing && return FFALSE                      # !PL_get_wchars(A1, &len, &s, …)
    s = Cwchar_t[Cwchar_t.(t); Cwchar_t(0)]             # wchar_t *s, NUL-ended
    buflen = 256                                        # sizeof(buf)/sizeof(wchar_t) - WCSXFRM_BUFFER_OVERRUN (0 here)
    inbuf = true                                        # o == buf
    while true
        o = Vector{Cwchar_t}(undef, buflen)
        nraw = ccall(
            (:wcsxfrm, LIBC), Csize_t, (Ptr{Cwchar_t}, Ptr{Cwchar_t}, Csize_t), o, s, buflen
        )
        nraw == typemax(Csize_t) && return FFALSE       # (size_t)-1: see DIVERGES
        n = Int(nraw)
        if n < buflen
            rc = PL_unify_wchars(ld, A2, PL_STRING, n, reinterpret(UInt32, o))
            return rc ? FTRUE : FFALSE
        end
        if inbuf                                        # o == buf: see (*)
            buflen = n + 1
            inbuf = false
        else
            buflen *= 2                                 # we get a nonsense return, so double
        end
    end
end

# PORT: pl-prims.c concat
# DIVERGES: the texts are `PL_get_text`'s (UTF-8, not canonical for an atom or a string), so each is canonicalised
# after it is got (upstream's are canonical already); the three lengths are field reads (`PL_text_length`), taken when
# first needed in upstream only to spare the length of a text of which nothing is asked; a text that `PL_get_text`
# left unset is one with `encoding === ENC_UNKNOWN` (upstream: `text.t == NULL`); `ForeignRedoInt(at_n+1)` is
# `return PL_retry(at_n + 1)` and `ForeignContextInt(ctx)` is `PL_foreign_context(ctx)`.
"""
The body of `atom_concat/3` and `atomic_concat/3` (pl-prims.c): `a3` is the text of `a1` followed by that of `a2`.
`bidirectional`: with an unbound `a1` or `a2` the splits of `a3` are the solutions, `REDO_INT` carrying the position
of the next one; `accept` is the `CVT_*` set of the texts and `otype` the type of what is made (`PL_ATOM`, `PL_STRING`).
"""
function concat(
    ld::PL_local_data{T}, a1::term_t, a2::term_t, a3::term_t, bidirectional::Bool,
    ctx::control_t{T}, accept::UInt32, otype::Int
)::foreign_t where {T}
    inmode = bidirectional ? CVT_VARNOFAIL : UInt32(0)

    PL_foreign_control(ctx) == FRG_CUTTED && return FTRUE

    t1 = PL_get_text(ld, a1, accept | inmode | CVT_EXCEPTION)
    t1 === nothing && return FFALSE
    t2 = PL_get_text(ld, a2, accept | inmode | CVT_EXCEPTION)
    t2 === nothing && return FFALSE
    t3 = PL_get_text(ld, a3, accept | CVT_EXCEPTION | CVT_VARNOFAIL)
    t3 === nothing && return FFALSE
    has1 = t1.encoding !== ENC_UNKNOWN                  # t1.text.t
    has2 = t2.encoding !== ENC_UNKNOWN
    has3 = t3.encoding !== ENC_UNKNOWN
    has1 && !PL_canonicalise_text_ex(ld, t1) && return FFALSE
    has2 && !PL_canonicalise_text_ex(ld, t2) && return FFALSE
    has3 && !PL_canonicalise_text_ex(ld, t3) && return FFALSE
    l1 = PL_text_length(t1)
    l2 = PL_text_length(t2)
    l3 = PL_text_length(t3)

    if has1 && has2
        if has3
            rc =
                l1 + l2 == l3 &&
                PL_cmp_text(t1, 0, t3, 0, l1) == 0 &&
                PL_cmp_text(t2, 0, t3, l1, l2) == 0
            return rc ? FTRUE : FFALSE
        else
            c = PL_concat_text(PL_chars_t[t1, t2])
            return PL_unify_text(ld, a3, 0, c, otype) ? FTRUE : FFALSE
        end
    end

    if !has3
        return PL_error(ld, ERR_INSTANTIATION) ? FTRUE : FFALSE
    end

    if has1                                             # +, -, +
        if l1 <= l3 && PL_cmp_text(t1, 0, t3, 0, l1) == 0
            return PL_unify_text_range(ld, a2, t3, l1, l3 - l1, otype) ? FTRUE : FFALSE
        end
        return FFALSE
    elseif has2                                         # -, +, +
        if l2 <= l3 && PL_cmp_text(t2, 0, t3, l3 - l2, l2) == 0
            return PL_unify_text_range(ld, a1, t3, 0, l3 - l2, otype) ? FTRUE : FFALSE
        end
        return FFALSE
    else                                                # -, -, +
        ctl = PL_foreign_control(ctx)
        at_n = 0
        if ctl == FRG_FIRST_CALL
            if PL_same_term(ld, a1, a2)                 # sharing variables
                if l3 % 2 != 0
                    return FFALSE
                else
                    at_n = l3 ÷ 2
                    if PL_cmp_text(t3, 0, t3, at_n, at_n) == 0
                        PL_unify_text_range(ld, a1, t3, 0, at_n, otype)
                        return FTRUE
                    else
                        return FFALSE
                    end
                end
            end
            at_n = 0
        elseif ctl == FRG_REDO
            at_n = PL_foreign_context(ctx)
        else
            return FTRUE
        end

        PL_unify_text_range(ld, a2, t3, at_n, l3 - at_n, otype)
        PL_unify_text_range(ld, a1, t3, 0, at_n, otype)
        if at_n < l3
            return PL_retry(at_n + 1)                   # ForeignRedoInt(at_n+1)
        end

        return FTRUE
    end
end

# PORT: pl-prims.c atom_concat as pl_atom_concat3_va
# (PRED_IMPL("atom_concat", 3, atom_concat, PL_FA_NONDETERMINISTIC|PL_FA_ISO)) — a VARARGS built-in, as
# upstream's PRED_IMPL is: served by NF1's `I_FCALLNDETVA`, its position the `REDO_INT` context.
"`atom_concat/3` (pl-prims.c): `A3` is the atom of the text of `A1` and `A2`; with `A3` alone, every split of it."
function pl_atom_concat3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return concat(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, true, PL__ctx, CVT_ATOMIC, PL_ATOM)
end

# PORT: pl-prims.c atomic_concat as pl_atomic_concat3_va
# (PRED_IMPL("atomic_concat", 3, atomic_concat, PL_FA_ISO)); the table's flag is 0.
"`atomic_concat/3` (pl-prims.c): `A3` is the atom of the text of `A1` and `A2`, both given."
function pl_atomic_concat3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return concat(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, false, PL__ctx, CVT_ATOMIC, PL_ATOM)
end

# ── atomic_list_concat/2,3, atomics_to_string/2,3, sub_atom/5 (pl-prims.c), since P2 (R2): what boot/init.pl
# builds its paths with, and boot/messages.pl its message prefixes with ────────────────────────────────

# PORT: pl-prims.c split_atom
# DIVERGES: the separator `st` and the atom's text are canonical (`PL_canonicalise_text` after `PL_get_text`, as
# `concat` above), where upstream's are canonical as they are got; `PL_cmp_text` of a separator longer than the
# atom is not reached (the loop bound is negative).
# DIVERGES: `st` carries no `::PL_chars_t` annotation: src/os/pl-text.jl, which defines the type, is included after
# this file (src/LogicKernel.jl), and a method signature is evaluated when the method is defined; the body asserts it.
"""
The mode (-,+,+) of `atomic_list_concat/3` (pl-prims.c): `list` is unified with the pieces of the text of `atom`
between the occurrences of the non-empty separator text `st`, each made an atom.
"""
function split_atom(
    ld::PL_local_data{T}, list::term_t, st, atom::term_t
)::Bool where {T}
    st = st::PL_chars_t
    at = PL_get_text(ld, atom, CVT_ATOMIC | CVT_EXCEPTION)
    at === nothing && return false
    PL_canonicalise_text_ex(ld, at) || return false
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)
    sep_len = st.length

    last = 0
    i = 0
    while i <= at.length - sep_len
        if PL_cmp_text(st, 0, at, i, sep_len) == 0
            (
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_text_range(ld, head, at, last, i - last, PL_ATOM)
            ) || return false
            i += sep_len
            last = i
        else
            i += 1
        end
    end

    (
        PL_unify_list(ld, tail, head, tail) &&
        PL_unify_text_range(ld, head, at, last, at.length - last, PL_ATOM)
    ) || return false

    return PL_unify_nil(ld, tail)
end

# PORT: pl-prims.c append_text_to_buffer
# DIVERGES: the buffer `b` is a byte vector (upstream's `Buffer`, `addMultipleBuffer`/`addBuffer`) and `enc` a `Ref`
# the caller owns (upstream's `IOENC *`); a wide character is its native 4-byte `pl_wchar_t` (the bytes of an
# `ENC_WCHAR` text here), and the promotion of the buffer widens its bytes into the emptied vector in place of
# `PL_malloc`/`memcpy`/`discardBuffer`/`initBuffer`/`PL_free`. Only canonical texts (ISO Latin-1, `ENC_WCHAR`) reach
# it, as upstream. `txt` (a `PL_chars_t`) and `enc` (a `Ref{IOENC}`) carry no annotation: src/os/pl-text.jl and
# src/os/pl-stream.jl, which define the types, are included after this file.
"Append the canonical text `txt` to the buffer `b` holding text in `enc[]`, widening the buffer to `ENC_WCHAR` when `txt` is wide and `b` is not (pl-prims.c)."
function append_text_to_buffer(b::Vector{UInt8}, txt, enc)::Nothing
    @assert txt.canonical
    if txt.encoding === enc[]
        if txt.encoding === ENC_ISO_LATIN_1
            append!(b, view(txt.text, 1:(txt.length)))      # addMultipleBuffer(b, txt->text.t, txt->length, char)
        else
            append!(b, view(txt.text, 1:(4 * txt.length)))  # addMultipleBuffer(b, txt->text.w, txt->length, pl_wchar_t)
        end
    elseif txt.encoding === ENC_ISO_LATIN_1
        for i in 1:(txt.length)                             # each byte widened: addBuffer(b, chr, pl_wchar_t)
            append!(b, reinterpret(NTuple{4, UInt8}, UInt32(txt.text[i])))
        end
    else                                                    # promote our buffer
        tmp = copy(b)                                       # tmp: the bytes the buffer held
        empty!(b)                                           # discardBuffer(b); initBuffer(b)
        for c in tmp
            append!(b, reinterpret(NTuple{4, UInt8}, UInt32(c)))
        end
        enc[] = ENC_WCHAR
        append!(b, view(txt.text, 1:(4 * txt.length)))      # and add new text
    end
    return nothing
end

# PORT: pl-prims.c atomic_list_concat
# DIVERGES: upstream's `tmp_buffer` is the byte vector `b` with its encoding in `enc` (see `append_text_to_buffer`);
# `PL_STRINGS_MARK`/`PL_STRINGS_RELEASE` and `PL_free_text` are not needed (Julia's GC owns the bytes); the separator
# `sep` is the term reference 0 where upstream passes NULL; `ok` is upstream's 1 (continue), 0 (fail), -1 (split).
"""
The body of `atomic_list_concat/2,3` and `atomics_to_string/2,3` (pl-prims.c): `atom` is the text of the atomic
elements of `list` with the text of `sep` (0: none) between them, made a `ret_type` (`PL_ATOM`, `PL_STRING`); with an
unbound element, a separator and `PL_ATOM` the mode (-,+,+) splits the text of `atom` at `sep`.
"""
function atomic_list_concat(
    ld::PL_local_data{T}, list::term_t, sep::term_t, atom::term_t, ret_type::Int
)::foreign_t where {T}
    l = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)
    enc = Ref(ENC_ISO_LATIN_1)
    st = PL_init_text()                     # separator text
    ntxt = 0

    if sep != 0
        s = PL_get_text(ld, sep, CVT_ATOMIC)
        if s === nothing || PL_canonicalise_text(s) != 1
            PL_error(ld, ERR_TYPE, mk_sym(T, :text), sep)
            return FFALSE
        end
        st = s
    end

    b = UInt8[]                             # initBuffer(&b)
    split = false
    while PL_get_list(ld, l, head, l)
        ok = 1

        mark = PL_STRINGS_MARK(ld)
        txt = PL_get_text(ld, head, CVT_ATOMIC)
        if txt !== nothing && PL_canonicalise_text(txt) == 1
            if ntxt > 0 && sep != 0
                append_text_to_buffer(b, st, enc)
            end
            append_text_to_buffer(b, txt, enc)
        else
            if PL_is_variable(ld, head) && sep != 0 && ret_type == PL_ATOM     # see (*)
                ok = -1
            else
                PL_error(ld, ERR_TYPE, mk_sym(T, :text), head)
                ok = 0
            end
        end
        PL_STRINGS_RELEASE(ld, mark)

        if ok == 1
            ntxt += 1
            if ntxt == 100 && lengthList(ld, l, true) < 0
                ok = 0
            end
        end

        if ok != 1
            if ok == -1
                split = true
                break
            end
            return FFALSE
        end
    end

    if !split
        if PL_get_nil(ld, l)
            n = enc[] === ENC_ISO_LATIN_1 ? length(b) : length(b) ÷ 4       # entriesBuffer(&b, …)
            sum = PL_chars_t(b, n, enc[], true)
            return PL_unify_text(ld, atom, 0, sum, ret_type) ? FTRUE : FFALSE
        elseif !PL_is_variable(ld, l)
            PL_type_error(ld, "list", l)
            return FFALSE
        end
    end

    if sep == 0 || st.length == 0           # split:
        if sep == 0
            return PL_error(ld, ERR_TYPE, mk_sym(T, :text), l) ? FTRUE : FFALSE
        end

        return PL_domain_error(ld, "non_empty_atom", sep) ? FTRUE : FFALSE
    end

    return split_atom(ld, list, st, atom) ? FTRUE : FFALSE
end

# PORT: pl-prims.c atomic_list_concat as pl_atomic_list_concat3_va
# (PRED_IMPL("atomic_list_concat", 3, atomic_list_concat, 0))
"`atomic_list_concat/3` (pl-prims.c): `A3` is the atom of the elements of `A1` with the text of `A2` between them."
function pl_atomic_list_concat3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return atomic_list_concat(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL_ATOM)
end

# PORT: pl-prims.c atomic_list_concat as pl_atomic_list_concat2_va
# (PRED_IMPL("atomic_list_concat", 2, atomic_list_concat, 0))
"`atomic_list_concat/2` (pl-prims.c): `A2` is the atom of the elements of `A1`."
function pl_atomic_list_concat2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return atomic_list_concat(ld, PL__t0, 0, PL__t0 + 1, PL_ATOM)
end

# PORT: pl-prims.c atomics_to_string as pl_atomics_to_string3_va
# (PRED_IMPL("atomics_to_string", 3, atomics_to_string, 0))
"`atomics_to_string/3` (pl-prims.c): `A3` is the string of the elements of `A1` with the text of `A2` between them."
function pl_atomics_to_string3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return atomic_list_concat(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL_STRING)
end

# PORT: pl-prims.c atomics_to_string as pl_atomics_to_string2_va
# (PRED_IMPL("atomics_to_string", 2, atomics_to_string, 0))
"`atomics_to_string/2` (pl-prims.c): `A2` is the string of the elements of `A1`."
function pl_atomics_to_string2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return atomic_list_concat(ld, PL__t0, 0, PL__t0 + 1, PL_STRING)
end

# PORT: pl-prims.c pl_sub_atom as pl_sub_atom5_va
# (pl-ext.c: FRG("sub_atom", 5, pl_sub_atom, NDET|ISO)) — the body is `sub_text` (src/pl-string.jl, T2), `sub_string/5`'s.
"`sub_atom/5` (pl-prims.c): `A5` is the sub-atom of `A1` of length `A3`, after `A2` characters and before `A4`."
function pl_sub_atom5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return sub_text(
        ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4, PL__ctx, PL_ATOM
    )
end

# PORT: pl-prims.c throw as pl_throw1_va
# (PRED_IMPL("throw", 1, throw, 0))
"`throw/1` (pl-prims.c): raise the ball; a variable raises `instantiation_error`."
function pl_throw1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    if PL_is_variable(ld, A1)
        return PL_error(ld, ERR_INSTANTIATION) ? FTRUE : FFALSE
    end
    return PL_raise_exception(ld, A1) ? FTRUE : FFALSE
end

# ── ground/1, functor/3, term_variables/2,3, '$free_variable_set'/3, '$skip_list'/3 (pl-prims.c),
# since V9g-b: what boot/bags.pl's bagof/3 and setof/3 and boot/init.pl's length/2 call ───────────

# PORT: pl-prims.c ground as pl_ground1_va
# (PRED_IMPL("ground", 1, ground, PL_FA_ISO))
"`ground(@Term)`: `Term` holds no unbound variable (pl-prims.c)."
function pl_ground1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    return ground_cells(ld, -(A1 + 1)) == 0 ? FTRUE : FFALSE    # ground(valTermRef(A1)) == NULL
end

# PORT: pl-prims.c nonground as pl_nonground2_va
# (PRED_IMPL("nonground", 2, nonground, 0))
# DIVERGES: `ground_cells` gives the first variable's POSITION where upstream's `ground` gives its address (0 for NULL).
"`nonground(@Term, -V)`: `V` is the first variable of `Term`, as `ground/1` finds it; fails when `Term` is ground (pl-prims.c)."
function pl_nonground2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    p = ground_cells(ld, -(A1 + 1))                 # p = ground(valTermRef(A1))
    if p != 0
        return unify_ptrs_cells(ld, -(A2 + 1), p, ALLOW_GC | ALLOW_SHIFT) ? FTRUE : FFALSE
    end

    return FFALSE
end

# PORT: pl-prims.c is_address as pl_is_address1_va
# (PRED_IMPL("is_address", 1, is_address, 0), pl-prims.c af9e2e7e:944-955)
"`is_address(@Term)`: `Term` is a pointer integer, that is `PL_get_pointer` accepts it (pl-prims.c)."
function pl_is_address1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    return PL_get_pointer(ld, A1) === nothing ? FFALSE : FTRUE
end

# PORT: pl-prims.c acyclic_term as pl_acyclic_term1_va
# (PRED_IMPL("acyclic_term", 1, acyclic_term, PL_FA_ISO))
# DIVERGES: `PL_is_acyclic` on the cells (`is_acyclic_cells`); no MEMORY_OVERFLOW.
"`acyclic_term(@Term)`: `Term` has no cycle (pl-prims.c)."
function pl_acyclic_term1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    return is_acyclic_cells(ld, -(A1 + 1)) ? FTRUE : FFALSE
end

# PORT: pl-prims.c cyclic_term as pl_cyclic_term1_va
# (PRED_IMPL("cyclic_term", 1, cyclic_term, 0))
# DIVERGES: as `acyclic_term/1` above: `is_acyclic_cells`, no MEMORY_OVERFLOW (so no ERR_NOMEM branch).
"`cyclic_term(@Term)`: `Term` has a cycle (pl-prims.c)."
function pl_cyclic_term1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    return is_acyclic_cells(ld, -(A1 + 1)) ? FFALSE : FTRUE
end

# PORT: pl-prims.c functor as pl_functor3_va
# (PRED_IMPL("functor", 3, functor, 0)); the table's flag is `PL_FA_ISO`.
# DIVERGES: a compound whose head is no symbol is named `$expr`, its arity the number of its
# children (`PL_get_name_arity`). The arity is a `size_t` as upstream's; the kernel's stack sums are `Int`, so an arity
# past `typemax(Int) >> 2` raises the global overflow before they are taken (`resource_error(stack)`, swipl's answer at
# 2^63-1 and 2^63); below that `ensureGlobalSpace` decides.
"`functor(?Term, ?Name, ?Arity)` (pl-prims.c): the name and arity of `Term`, or the term of that name and arity."
function pl_functor3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    k, w, _ = _deref_loc(ld, -(A1 + 1))                 # p = valTermRef(A1); deRef(p) (L1e e4: the words)
    isterm = k == DU_WORD && _is_gcompound(w)
    isatomic = k == DU_VALUE || (k == DU_WORD && isAtomW(w))

    if isterm                                           # isTerm(*p)
        na = PL_get_name_arity(ld, A1)::Tuple{T, Int}   # fd = valueFunctor(functorTerm(*p))

        if na[2] == 0
            return PL_domain_error(ld, "compound_non_zero_arity", A1) ? FTRUE : FFALSE
        end

        return if (PL_unify_atom(ld, A2, na[1]) && PL_unify_integer(ld, A3, na[2]))
            FTRUE
        else
            FFALSE
        end
    end
    if isatomic                                         # isAtomic(*p)
        return (PL_unify(ld, A2, A1) && PL_unify_integer(ld, A3, 0)) ? FTRUE : FFALSE
    end
    if !PL_is_atomic(ld, A2)
        return PL_error(ld, ERR_TYPE, mk_sym(T, :atomic), A2) ? FTRUE : FFALSE
    end

    sarity = PL_get_size_ex(ld, A3, UInt64)             # size_t arity
    if sarity === nothing
        return FFALSE
    end
    if sarity == 0
        return PL_unify(ld, A1, A2) ? FTRUE : FFALSE
    end
    name = PL_get_atom_ex(ld, A2)
    if name !== nothing
        if sarity > typemax(Int) >> 2                   # 1 + arity cells: past what the `Int` stack sums count
            raiseStackOverflow(ld, GLOBAL_OVERFLOW)
            return FFALSE
        end
        arity = Int(sarity)
        ensureGlobalSpace(ld, 1 + arity, ALLOW_GC, :functor3) || return FFALSE   # (L1f f2)   # G1-GC safe point: functor3
        return PL_unify_functor(ld, A1, name, arity, ALLOW_GC) ? FTRUE : FFALSE   # bind_attvar_const may collect (G1-B)
    end

    return FFALSE
end

# PORT: pl-prims.c match_functor_type
# DIVERGES: `atype` is the WORD of the atom the caller's type holds (0: an unbound type, upstream's 0 atom) and `type`
# the symbol it is matched against; the atoms are compared by their words.
"Whether the type `atype` of `functor/4`'s caller names `type` — an unbound `Type` is unified with it; `callable` also names `atom` and `compound` (pl-prims.c)."
function match_functor_type(
    ld::PL_local_data{T}, Type::term_t, atype::word, type::T
)::Bool where {T}
    if atype == word(0)                                 # !atype
        return PL_unify_atom(ld, Type, type)
    end
    tw = _atom_word!(ld, type)
    atype == tw && return true
    if atype == _atom_word!(ld, mk_sym(T, :callable)) &&
        (
        tw == _atom_word!(ld, mk_sym(T, :atom)) ||
        tw == _atom_word!(ld, mk_sym(T, :compound))
    )
        return true
    end

    return false
end

# PORT: pl-prims.c functor as pl_functor4_va
# (PRED_IMPL("functor", 4, functor, 0))
# DIVERGES: as `functor/3` above: a compound whose head is no symbol is named `$expr`, its arity the number of its
# children (`PL_get_name_arity`), and an arity past `typemax(Int) >> 2` raises the global overflow before the `Int` stack sums
# (swipl's answer at 2^62, 2^63-1 and 2^63).
"`functor(?Callable, ?Name, ?Arity, ?Type)` (pl-prims.c): the name, arity and type (`atom`, `compound` or `atomic`) of `Callable`, or the term of that name, arity and type."
function pl_functor4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    atype = word(0)                                     # atom_t type
    type = PL_get_atom(ld, A4)
    if type === nothing
        if !PL_is_variable(ld, A4)
            return PL_type_error(ld, "atom", A4) ? FTRUE : FFALSE
        end
    else
        atype = _atom_word!(ld, type)
    end

    k, w, _ = _deref_loc(ld, -(A1 + 1))                 # p = valTermRef(A1); deRef(p)
    if k == DU_WORD && _is_gcompound(w)                 # isTerm(*p)
        na = PL_get_name_arity(ld, A1)::Tuple{T, Int}   # fd = valueFunctor(functorTerm(*p))

        return if (
            PL_unify_atom(ld, A2, na[1]) && PL_unify_integer(ld, A3, na[2]) &&
            match_functor_type(ld, A4, atype, mk_sym(T, :compound))
        )
            FTRUE
        else
            FFALSE
        end
    elseif k == DU_WORD && isAtomW(w)                   # isAtom(*p)
        return if (
            PL_unify_atom(ld, A2, _atom_value(ld, w)) && PL_unify_integer(ld, A3, 0) &&
            match_functor_type(ld, A4, atype, mk_sym(T, :atom))
        )
            FTRUE
        else
            FFALSE
        end
    elseif !(k == DU_CELL || k == DU_ATTVAR)            # !canBind(*p)
        return if (
            PL_unify(ld, A2, A1) && PL_unify_integer(ld, A3, 0) &&
            match_functor_type(ld, A4, atype, mk_sym(T, :atomic))
        )
            FTRUE
        else
            FFALSE
        end
    end

    sarity = PL_get_size_ex(ld, A3, UInt64)             # size_t arity
    sarity === nothing && return FFALSE

    if sarity > 0
        name = PL_get_atom_ex(ld, A2)
        name === nothing && return FFALSE
        match_functor_type(ld, A4, atype, mk_sym(T, :compound)) || return FFALSE
        if sarity > typemax(Int) >> 2                   # as `functor/3`
            raiseStackOverflow(ld, GLOBAL_OVERFLOW)
            return FFALSE
        end
        arity = Int(sarity)
        ensureGlobalSpace(ld, 1 + arity, ALLOW_GC, :functor4) || return FFALSE   # G1-GC safe point: functor4
        f = lookupVolatileFunctor(ld, _atom_word!(ld, name), arity)   # lookupVolatileFunctor(name, arity)
        return PL_unify_compound(ld, A1, f, ALLOW_GC) ? FTRUE : FFALSE   # bind_attvar_const may collect (G1-B)
    end

    name = PL_get_atom(ld, A2)
    if name !== nothing
        if atype == _atom_word!(ld, mk_sym(T, :compound))
            f = lookupVolatileFunctor(ld, _atom_word!(ld, name), 0)
            return PL_unify_compound(ld, A1, f) ? FTRUE : FFALSE
        elseif atype == _atom_word!(ld, mk_sym(T, :callable)) ||
            atype == _atom_word!(ld, mk_sym(T, :atom))
            return PL_unify_atom(ld, A1, name) ? FTRUE : FFALSE
        elseif atype == _atom_word!(ld, mk_sym(T, :atomic))
            return FFALSE
        else
            return PL_domain_error(ld, "functor_type", A4) ? FTRUE : FFALSE
        end
    elseif PL_is_atomic(ld, A2)
        return if (
            PL_unify(ld, A2, A1) && match_functor_type(ld, A4, atype, mk_sym(T, :atomic))
        )
            FTRUE
        else
            FFALSE
        end
    end

    return PL_type_error(ld, "atomic", A2) ? FTRUE : FFALSE
end

# PORT: pl-prims.c compound_name_arity as pl_compound_name_arity3_va
# (PRED_IMPL("compound_name_arity", 3, compound_name_arity, 0)).
# DIVERGES: as `functor/3` above: a compound whose head is no symbol is named `$expr`, its arity the number of
# its children (`PL_get_name_arity`); an arity past `typemax(Int) >> 2` raises the global overflow before the `Int`
# stack sums (swipl's answer at 2^63-1 and 2^63).
"`compound_name_arity(?Compound, ?Name, ?Arity)` (pl-prims.c): the name and arity of a compound, zero arity included."
function pl_compound_name_arity3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    k, w, _ = _deref_loc(ld, -(A1 + 1))                 # p = valTermRef(A1); deRef(p)

    if k == DU_WORD && _is_gcompound(w)                 # isTerm(*p)
        na = PL_get_name_arity(ld, A1)::Tuple{T, Int}   # fd = valueFunctor(functorTerm(*p))

        return if (PL_unify_atom(ld, A2, na[1]) && PL_unify_integer(ld, A3, na[2]))
            FTRUE
        else
            FFALSE
        end
    end
    if !(k == DU_CELL || k == DU_ATTVAR)                # !canBind(*p)
        return PL_error(ld, ERR_TYPE, mk_sym(T, :compound), A1) ? FTRUE : FFALSE
    end

    name = PL_get_atom_ex(ld, A2)
    name === nothing && return FFALSE
    sarity = PL_get_size_ex(ld, A3, UInt64)             # size_t arity
    sarity === nothing && return FFALSE
    if sarity > typemax(Int) >> 2                       # as `functor/3`
        raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        return FFALSE
    end
    arity = Int(sarity)

    ensureGlobalSpace(ld, 1 + arity, ALLOW_GC, :compound_name_arity3) || return FFALSE   # G1-GC safe point: compound_name_arity3
    f = lookupVolatileFunctor(ld, _atom_word!(ld, name), arity)   # lookupVolatileFunctor(name, arity)
    return PL_unify_compound(ld, A1, f, ALLOW_GC) ? FTRUE : FFALSE   # bind_attvar_const may collect (G1-B)
end

# PORT: pl-prims.c get_arg_integer_ex
# DIVERGES: returns `(rc, n)`: `rc` is 1 for a small positive integer `n` (upstream `true`), -1 for an unbound
# argument, 0 otherwise (upstream `false`: 0, a large positive integer, or an exception left by `PL_error`). No
# `INT_MAX` bound (`SIZEOF_VOIDP == SIZEOF_WORD`). On the words: a value-table integer is read as its value.
"The argument position `t` holds: `(1, n)` for an integer above zero, `(-1, 0)` for a variable, else `(0, 0)` and maybe an error (pl-prims.c)."
function get_arg_integer_ex(ld::PL_local_data{T}, t::term_t)::Tuple{Int, Int} where {T}
    k, x, _ = _deref_loc(ld, -(t + 1))                  # Word p = valTermRef(t); deRef(p)
    if k == DU_VALUE
        # isTaggedInt(*p); on a term type that tags no integer its small integer (`_untagged_int`, src/pl-fli.jl)
        v = isTaggedIntW(x) ? valInt(x) : _untagged_int(ld, x)
        if v !== nothing && PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT
            v > 0 && return (1, Int(v))
            v == 0 && return (0, 0)
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)   # isInteger(*p), sign < 0
            return (0, 0)
        end
        p = _value_term(ld, x)
        if isInteger(p)                                 # isInteger(*p): get_integer(*p, &n)
            neg = integer_is_int64(p) ? int64_value(p) < 0 : bigint_value(p) < 0
            neg && PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
            return (0, 0)
        end
    end
    (k == DU_CELL || k == DU_ATTVAR) && return (-1, 0)  # canBind(*p)
    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
    return (0, 0)
end

# PORT: pl-prims.c arg as pl_arg3_va
# (PRED_IMPL("arg", 3, arg, PL_FA_NONDETERMINISTIC)); the table's flags add `PL_FA_ISO`. The inline forms of a
# clause body are pl-comp.c's `B_ARG_*`; this is the predicate `call(arg, …)` and a non-inline `arg/3` reach.
# `ForeignRedoInt(argn)` is `PL_retry(argn)` after closing the frame.
"`arg(?N, +Compound, ?Arg)` (pl-prims.c): `Arg` is argument `N` of `Compound`; with `N` unbound it enumerates the arguments."
function pl_arg3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n, term, arg = PL__t0, PL__t0 + 1, PL__t0 + 2
    ctl = PL_foreign_control(PL__ctx)
    arity = 0
    argn = 0

    if ctl == FRG_FIRST_CALL
        k, w, _ = _deref_loc(ld, -(term + 1))           # Word p = valTermRef(term); deRef(p)
        if k == DU_WORD && _is_gcompound(w)             # isTerm(*p)
            arity = arityFunctor(ld.functors, ld.gstack[valPtr(w)])   # arityTerm(*p)
        else
            return if PL_error(ld, "arg", 3, "", ERR_TYPE, mk_sym(T, :compound), term)
                FTRUE
            else
                FFALSE
            end
        end

        got, idx = get_arg_integer_ex(ld, n)
        if got == 1
            idx <= arity || return FFALSE
            ap = valPtr(w) + idx                        # Word ap = argTermP(*p, idx-1)
            return if unify_ptrs_cells(ld, -(arg + 1), ap, ALLOW_GC | ALLOW_SHIFT)
                FTRUE
            else
                FFALSE
            end
        end
        got == -1 || return FFALSE                      # bigint, negative or type error
        argn = 1
    elseif ctl == FRG_REDO
        _, w, _ = _deref_loc(ld, -(term + 1))
        arity = arityFunctor(ld.functors, ld.gstack[valPtr(w)])
        argn = PL_foreign_context(PL__ctx) + 1          # (unsigned)CTX_INT + 1
    else
        return FTRUE
    end

    rc = false                                          # genarg:
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return FFALSE
    a = PL_new_term_ref(ld)
    while argn <= arity
        _PL_get_arg(ld, argn, term, a)
        if PL_unify(ld, arg, a)
            PL_unify_integer(ld, n, argn) || break
            if argn == arity
                rc = true
                break
            end
            PL_close_foreign_frame(ld, fid)
            return PL_retry(argn)                       # ForeignRedoInt(argn)
        end
        PL_exception(ld, 0) != 0 && break               # exception_term
        PL_rewind_foreign_frame(ld, fid)
        argn += 1
    end

    PL_close_foreign_frame(ld, fid)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-prims.c univ as pl_univ2_va
# (PRED_IMPL("=..", 2, univ, PL_FA_ISO)) — on the CELLS from the start (L1e e4, audit D-0020): the compound
# laid out at gTop from the list's words (`needsRef(*h) ? makeRefG(h) : *h`), the other direction through the
# FLI writers on cells (e3). DIVERGES: a compound whose head is no symbol (the kernel's `$expr/n`, Q2) gives
# the list of ALL its children, the head first (it has no functor name; swipl has no such term).
"`Term =.. List` (pl-prims.c `univ`): `List` is `[Name|Args]` of the compound `Term`, or `[Term]` of an atomic."
function pl_univ2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t, list = PL__t0, PL__t0 + 1
    if PL_is_variable(ld, t)
        tail = PL_copy_term_ref(ld, list)
        head = PL_new_term_ref(ld)
        if !PL_get_list(ld, tail, head, tail)
            PL_get_nil(ld, tail) &&
                return if PL_error(ld, ERR_DOMAIN, mk_sym(T, :non_empty_list), tail)
                    FTRUE
                else
                    FFALSE
                end
            return PL_error(ld, ERR_TYPE, mk_sym(T, :list), tail) ? FTRUE : FFALSE
        end
        if PL_get_nil(ld, tail)                             # A =.. [H]
            PL_is_atomic(ld, head) ||
                return PL_error(ld, ERR_TYPE, mk_sym(T, :atomic), head) ? FTRUE : FFALSE
            return PL_unify(ld, t, head) ? FTRUE : FFALSE
        end
        name = PL_get_atom_ex(ld, head)
        name === nothing && return FFALSE
        arity = lengthList(ld, tail, false)
        if arity < 0
            arity == -1 &&
                return PL_error(ld, ERR_TYPE, mk_sym(T, :list), list) ? FTRUE : FFALSE
            return PL_error(ld, ERR_INSTANTIATION) ? FTRUE : FFALSE
        end
        ensureGlobalSpace(ld, arity + 1, ALLOW_GC, :univ2) || return FFALSE  # allocGlobal(arity+1) (L1f f2)   # G1-GC safe point: univ2
        p = _alloc_compound!(
            ld, lookupVolatileFunctor(ld, _atom_word!(ld, name), arity), arity
        )
        ld.slots[head + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)   # *valTermRef(head) = consPtr(p, …)
        k, w, _ = _deref_loc(ld, -(tail + 1))               # Word l = valTermRef(tail); deRef(l)
        i = 0
        while _is_list_word(ld, k, w)                       # while(isList(*l))
            i += 1
            hk, hw, hp = _deref_loc(ld, valPtr(w) + 1)      # Word h = HeadList(l); deRef(h)
            ld.gstack[p + i] = if hk == DU_CELL || hk == DU_ATTVAR   # *p++ = needsRef(*h) ? makeRefG(h) : *h (AV1)
                makeRefG(hp)
            else
                hw
            end
            k, w, _ = _deref_loc(ld, valPtr(w) + 2)         # l = TailList(l); deRef(l)
        end
        return PL_unify(ld, t, head) ? FTRUE : FFALSE
    end
    k, w, _ = _deref_loc(ld, -(t + 1))                      # p = valTermRef(t); deRef(p)
    if k == DU_WORD && _is_gcompound(w)                     # isTerm(*p)
        f = ld.gstack[valPtr(w)]
        n = arityFunctor(ld.functors, f)
        n == 0 && return PL_domain_error(ld, "compound_non_zero_arity", t) ? FTRUE : FFALSE
        head = PL_new_term_ref(ld)
        l = PL_new_term_ref(ld)
        PL_unify_list_ex(ld, list, head, l) || return FFALSE
        nm = nameFunctor(ld.functors, f)
        if nm != ld.atom_dexpr                              # PL_unify_atom(head, fd->name)
            PL_unify_atom(ld, head, _atom_value(ld, nm)) || return FFALSE
        else                                                # `$expr/n`: its first child is the head
            PL_unify_arg(ld, 1, t, head) || return FFALSE
        end
        for a in (nm == ld.atom_dexpr ? 2 : 1):n
            (PL_unify_list_ex(ld, l, head, l) && PL_unify_arg(ld, a, t, head)) ||
                return FFALSE
        end
        return PL_unify_nil_ex(ld, l) ? FTRUE : FFALSE
    end
    if PL_is_atomic(ld, t)                                  # 3 =.. X, 3.4 =.. X, "foo" =.. X
        head = PL_new_term_ref(ld)
        l = PL_new_term_ref(ld)
        PL_unify_list_ex(ld, list, head, l) && PL_unify(ld, head, t) &&
            PL_unify_nil_ex(ld, l) &&
            return FTRUE
    end
    return FFALSE
end


# PORT: pl-prims.c compound_name_arguments as pl_compound_name_arguments3_va
# (PRED_IMPL("compound_name_arguments", 3, compound_name_arguments, 0)).
# DIVERGES: as `compound_name_arity/3`: a compound whose head is no symbol is named `$expr`, its arguments all its
# children (`PL_get_name_arity`); `PL_get_compound_name_arity` is the compound test of `PL_get_name_arity`
# (a text atom is no compound). A list too long for the global stack gives a failure (`ensureGlobalSpace`).
"`compound_name_arguments(?Compound, ?Name, ?Arguments)` (pl-prims.c): a compound and the list of its arguments, zero arity included."
function pl_compound_name_arguments3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t, list = PL__t0, PL__t0 + 2

    if PL_is_variable(ld, t)
        tail = PL_copy_term_ref(ld, list)
        head = PL_new_term_ref(ld)

        name = PL_get_atom_ex(ld, PL__t0 + 1)
        name === nothing && return FFALSE

        len = lengthList(ld, tail, false)
        if len < 0
            len == -1 &&
                return PL_error(ld, ERR_TYPE, mk_sym(T, :list), list) ? FTRUE : FFALSE
            return PL_error(ld, ERR_INSTANTIATION) ? FTRUE : FFALSE
        end

        ensureGlobalSpace(ld, 1 + len, ALLOW_GC, :compound_name_arguments3) || return FFALSE   # G1-GC safe point: compound_name_arguments3
        f = lookupVolatileFunctor(ld, _atom_word!(ld, name), len)   # lookupVolatileFunctor(name, len)
        PL_unify_compound(ld, t, f, ALLOW_GC) || return FFALSE   # bind_attvar_const may collect (G1-B)

        n = 1
        while PL_get_list(ld, tail, head, tail)
            PL_unify_arg(ld, n, t, head) || return FFALSE
            n += 1
        end
        return FTRUE
    end

    k, w, _ = _deref_loc(ld, -(t + 1))                  # 1st arg is term
    if k == DU_WORD && _is_gcompound(w)                 # PL_get_compound_name_arity(t, &name, &arity)
        na = PL_get_name_arity(ld, t)::Tuple{T, Int}
        head = PL_new_term_ref(ld)
        l = PL_copy_term_ref(ld, list)

        PL_unify_atom(ld, PL__t0 + 1, na[1]) || return FFALSE

        for n in 1:na[2]
            (PL_unify_list_ex(ld, l, head, l) && PL_unify_arg(ld, n, t, head)) ||
                return FFALSE
        end

        return PL_unify_nil_ex(ld, l) ? FTRUE : FFALSE
    end

    return PL_error(ld, ERR_TYPE, mk_sym(T, :compound), t) ? FTRUE : FFALSE
end

# PORT: pl-prims.c $filled_array as pl_filled_array4_va
# (PRED_IMPL("$filled_array", 4, filled_array, 0))
# DIVERGES: `allocGlobal(arity+1)` is `ensureGlobalSpace` and the compound's cells laid out on the cells
# (`_alloc_compound!`); a failed check gives a failure after the overflow is raised. `bArgVar(&p[1], v)` is
# `_cell_link_lower!` of the slot of `A4` (term reference `t` is slot `t + 1`).
"`'\$filled_array'(-Compound, +Name, +Arity, +Value)`: `Compound` is the term `Name(Value, …, Value)` of `Arity` arguments, all the one `Value` (pl-prims.c)."
function pl_filled_array4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    compound = PL_new_term_ref(ld)
    name = PL_get_atom_ex(ld, A2)
    name === nothing && return FFALSE
    sarity = PL_get_size_ex(ld, A3, UInt64)             # size_t arity
    sarity === nothing && return FFALSE
    if sarity > typemax(Int) >> 2                       # as `functor/3`
        raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        return FFALSE
    end
    arity = Int(sarity)

    # !(p = allocGlobal(arity+1))
    ensureGlobalSpace(ld, 1 + arity, ALLOW_GC, :filled_array4) || return FFALSE   # G1-GC safe point: filled_array4
    f = lookupVolatileFunctor(ld, _atom_word!(ld, name), arity)   # f = lookupVolatileFunctor(name, arity)
    p = _alloc_compound!(ld, f, arity)                  # p[0] = f
    if arity > 0
        bArgVar(ld, p + 1, A4 + 1)                      # v = valTermRef(A4); deRef(v); bArgVar(&p[1], v)
        c = ld.gstack[p + 1]
        wv = isVar(c) ? makeRefG(p + 1) : c             # w = isVar(p[1]) ? makeRefG(&p[1]) : p[1]
        for i in 2:arity
            ld.gstack[p + i] = wv
        end
    end

    ld.slots[compound + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)   # *valTermRef(compound) = consCompound(p)
    return PL_unify(ld, A1, compound) ? FTRUE : FFALSE
end

# PORT: pl-prims.c $unbind_template as pl_unbind_template1_va
# (PRED_IMPL("$unbind_template", 1, unbind_template, 0))
# DIVERGES: on the cells: an argument that is a reference (`isRef`) is the cell it references, set unbound
# (`setVar`) with no trail entry, as upstream's.
"`'\$unbind_template'(+Template)`: `Template` is `v(A1, …)`, each `Ai` a reference into another term; every referenced cell is made unbound again (pl-prims.c)."
function pl_unbind_template1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    k, w, _ = _deref_loc(ld, -(A1 + 1))                 # p = valTermRef(A1); deRef(p)
    if k == DU_WORD && _is_gcompound(w)                 # isTerm(*p)
        q = valPtr(w)
        arity = arityFunctor(ld.functors, ld.gstack[q])
        for i in 1:arity
            c = ld.gstack[q + i]                        # w = f->arguments[i]
            if isRef(c)
                ld.gstack[unRef(c)] = word(0)           # setVar(*tp)
            else
                return PL_type_error(ld, "template", A1) ? FTRUE : FFALSE
            end
        end
    elseif !(k == DU_WORD && isAtomW(w))                # !isAtom(*p)
        return PL_type_error(ld, "template", A1) ? FTRUE : FFALSE
    end

    return FTRUE
end


# PORT: pl-prims.c term_variables
# DIVERGES: `tail` 0 is "no tail", as upstream's. `flags`: TV_ATTVAR, TV_ATTS (AV6), TV_SINGLETON, TV_SHARED
# (P1: `term_variables_to_termv_first_cells`). The new walk after `TV_NOSPACE` and `TV_EINTR` is made in the walks themselves (see
# there); `TV_NOMEM` is Julia's `OutOfMemoryError`.
"Unify `vars` with the list of the unbound variables of `t`, ending in `tail` (0: in `[]`) (pl-prims.c)."
function term_variables(
    ld::PL_local_data{T}, t::term_t, vars::term_t, tail::term_t, flags::Int
)::Bool where {T}
    list = PL_copy_term_ref(ld, vars)
    head = PL_new_term_ref(ld)
    maxcount = typemax(Int)                             # ~0

    if tail == 0
        type, len = PL_skip_list(ld, vars)
        type == PL_LIST && (maxcount = len)
    end
    (flags & TV_SINGLETON) != 0 && (maxcount = typemax(Int))   # || (flags&TV_SINGLETON): maxcount = ~0

    count, v0 = if (flags & (TV_SINGLETON | TV_SHARED)) != 0
        term_variables_to_termv_first_cells(ld, t, maxcount, flags)
    else
        term_variables_to_termv_cells(ld, t, maxcount, flags)  # on the cells (L1d step 5)
    end
    if count == TV_EXCEPTION || count > maxcount
        return false
    end

    for i in 1:count
        if !PL_unify_list(ld, list, head, list) || !PL_unify(ld, head, v0 + i - 1)
            return false
        end
    end
    PL_reset_term_refs(ld, head)

    if tail != 0
        return PL_unify(ld, list, tail)
    else
        return PL_unify_nil(ld, list)
    end
end

# PORT: pl-prims.c term_variables2 as pl_term_variables2_va
# (PRED_IMPL("term_variables", 2, term_variables2, PL_FA_ISO))
"`term_variables(+Term, -Vars)`: the unbound variables of `Term`, in depth-first order (pl-prims.c)."
function pl_term_variables2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    return term_variables(ld, A1, A2, 0, 0) ? FTRUE : FFALSE
end

# PORT: pl-prims.c term_variables3 as pl_term_variables3_va
# (PRED_IMPL("term_variables", 3, term_variables3, 0))
"`term_variables(+Term, -Vars, ?Tail)`: as term_variables/2, the list ending in `Tail` (pl-prims.c)."
function pl_term_variables3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    return term_variables(ld, A1, A2, A3, 0) ? FTRUE : FFALSE
end

# PORT: pl-prims.c term_attvar_variables as pl_term_attvar_variables2_va
# (PRED_IMPL("$term_attvar_variables", 2, term_attvar_variables, 0)) (AV6)
"`'\$term_attvar_variables'(+Term, -Vars)`: as term_variables/2, also walking into the attributes of attributed variables (pl-prims.c)."
function pl_term_attvar_variables2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    return term_variables(ld, A1, A2, 0, TV_ATTS) ? FTRUE : FFALSE
end

# PORT: pl-prims.c term_attvars as pl_term_attvars2_va
# (PRED_IMPL("term_attvars", 2, term_attvars, 0)) (AV6)
"`term_attvars(+Term, -AttVars)`: the attributed variables of `Term`, the attributes' own included (pl-prims.c)."
function pl_term_attvars2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    return term_variables(ld, A1, A2, 0, TV_ATTVAR | TV_ATTS) ? FTRUE : FFALSE
end

# PORT: pl-prims.c term_singletons as pl_term_singletons2_va
# (PRED_IMPL("term_singletons", 2, term_singletons, 0))
"`term_singletons(+Term, -Vars)`: the variables that occur once in `Term`; a cyclic term is a `representation_error(acyclic_term)` (pl-prims.c)."
function pl_term_singletons2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    if is_acyclic_cells(ld, -(A1 + 1))                      # PL_is_acyclic(A1)
        return term_variables(ld, A1, A2, 0, TV_SINGLETON) ? FTRUE : FFALSE
    end
    return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :acyclic_term)) ? FTRUE : FFALSE
end

# PORT: pl-prims.c term_multitons as pl_term_multitons2_va
# (PRED_IMPL("$term_multitons", 2, term_multitons, 0))
"`'\$term_multitons'(+Term, -Vars)`: the variables that occur more than once in `Term`; a cyclic term is a `representation_error(acyclic_term)` (pl-prims.c)."
function pl_term_multitons2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    if is_acyclic_cells(ld, -(A1 + 1))                      # PL_is_acyclic(A1)
        return term_variables(ld, A1, A2, 0, TV_SHARED) ? FTRUE : FFALSE
    end
    return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :acyclic_term)) ? FTRUE : FFALSE
end

# PORT: pl-prims.c is_most_general_term as is_most_general_term_cells
# DIVERGES: on a location. `set_marked` / `is_marked` on a variable cell is its entry in `ld.tv_seen` (see
# `visitedWord_cells`), and `isVar` of a marked cell is then false: an unbound cell that is not marked.
"Whether the term at location `l` is an atom, a proper list of distinct variables, or a compound of distinct variables (pl-prims.c)."
function is_most_general_term_cells(ld::PL_local_data{T}, l::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, l)                             # deRef(p)
    (k == DU_WORD && isAtomW(w)) && return true             # isAtom(*p)
    (k == DU_WORD && _is_gcompound(w)) || return false      # isTerm(*p)

    c = valPtr(w)
    if ld.gstack[c] == ld.functor_dot2                      # t->definition == FUNCTOR_dot2
        _, tk, tw, _ = skip_list_cells(ld, l)
        (tk == DU_WORD && tw == ld.atom_nil_w) || return false   # isNil(*tail)

        rc = true
        lk, lw = k, w
        while _is_list_word(ld, lk, lw)                     # while( isList(*l) )
            hk, _, hp = _deref_loc(ld, valPtr(lw) + 1)      # Word h = HeadList(l); deRef(h)
            if !(hk == DU_CELL && !_tv_marked(ld, hp))      # !isVar(*h)
                rc = false
                break
            end
            _tv_mark!(ld, hp, true)                         # set_marked(h)
            lk, lw, _ = _deref_loc(ld, valPtr(lw) + 2)      # l = TailList(l); deRef(l)
        end

        lk, lw = k, w
        while _is_list_word(ld, lk, lw)
            hk, _, hp = _deref_loc(ld, valPtr(lw) + 1)
            if _tv_marked(ld, hp)                           # is_marked(h)
                _tv_mark!(ld, hp, false)                    # clear_marked(h)
                lk, lw, _ = _deref_loc(ld, valPtr(lw) + 2)
            else
                break
            end
        end

        return rc
    end

    arity = arityFunctor(ld.functors, ld.gstack[c])
    rc = true
    i = 0
    while i < arity
        ak, _, ap = _deref_loc(ld, c + 1 + i)               # Word a = &t->arguments[i]; deRef(a)
        if !(ak == DU_CELL && !_tv_marked(ld, ap))          # !isVar(*a)
            rc = false
            break
        end
        _tv_mark!(ld, ap, true)                             # set_marked(a)
        i += 1
    end
    for j in 0:(i - 1)
        _, _, ap = _deref_loc(ld, c + 1 + j)
        _tv_mark!(ld, ap, false)                            # clear_marked(a)
    end

    return rc
end

"Whether the variable cell at global position `p` is marked (`ld.tv_seen`)."
@inline _tv_marked(ld::PL_local_data, p::Int)::Bool =
    p <= length(ld.tv_seen) && ld.tv_seen[p]

"Set or clear the mark of the variable cell at global position `p` (`ld.tv_seen`)."
@inline function _tv_mark!(ld::PL_local_data, p::Int, v::Bool)::Nothing
    p > length(ld.tv_seen) && _grow_tv_seen!(ld, p)
    ld.tv_seen[p] = v
    return nothing
end

# PORT: pl-prims.c is_most_general_term as pl_is_most_general_term1_va
# (PRED_IMPL("is_most_general_term", 1, is_most_general_term, 0))
"`is_most_general_term(@Term)`: `Term` is an atom, a proper list of distinct variables or a compound whose arguments are distinct variables (pl-prims.c)."
function pl_is_most_general_term1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return is_most_general_term_cells(ld, -(PL__t0 + 1)) ? FTRUE : FFALSE
end

# PORT: pl-prims.c deterministic as pl_deterministic1_va
# (PRED_IMPL("deterministic", 1, deterministic, 0)) (AV9; boot/attvar.pl's run_crv/4 calls it)
# DIVERGES: positions — `(void *)BFR > (void *)FR` compares the records' `base` (the local-stack
# position, as `ld.choices[ld.BFR].base <= ec_f.base` in src/pl-wam.jl); upstream's NULL parent frame
# (a top frame) is position 0, below every choice point. `environment_frame` is this call's own frame
# (I_FCALLDETVA opens it, src/pl-wam.jl), so `->parent` is the calling clause's frame, as upstream's.
# The CHP_CLAUSE case falls through into CHP_JUMP's, as upstream's `switch` does.
"`deterministic(-Bool)` (pl-prims.c): `true` if no choice point has been created in the current clause."
function pl_deterministic1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    FR = ld.frames[ld.environment_frame].parent             # LocalFrame FR = environment_frame->parent
    fr_base = FR == 0 ? 0 : ld.frames[FR].base
    BFR = ld.BFR                                            # Choice BFR = LD->choicepoints
    while BFR != 0                                          # for( ; BFR; BFR = BFR->parent)
        ch = ld.choices[BFR]
        if ch.type == CHP_CLAUSE || ch.type == CHP_JUMP     # case CHP_CLAUSE: … case CHP_JUMP:
            if ch.type == CHP_CLAUSE && ch.frame == FR      #   if ( BFR->frame == FR )
                return PL_unify_atom(ld, A1, mk_sym(T, Symbol("true"))) ? FTRUE : FFALSE
            end
            if ch.base > fr_base                            #   if ( (void *)BFR > (void *)FR )
                return PL_unify_atom(ld, A1, mk_sym(T, Symbol("false"))) ? FTRUE : FFALSE
            else
                return PL_unify_atom(ld, A1, mk_sym(T, Symbol("true"))) ? FTRUE : FFALSE
            end
        end
        BFR = ch.parent                                     # default: continue
    end
    return PL_unify_atom(ld, A1, mk_sym(T, Symbol("true"))) ? FTRUE : FFALSE
end


# ── the walks on CELLS (L1d step 5; the workspace's L1_plan/stageL1d_design.md §3d) ──────────────
# Locations as `_deref_loc`'s. A compound is marked on its FUNCTOR cell (MARK_MASK, as upstream); a
# variable cell — upstream marks the cell itself (`visitedWord`), which ours cannot: a marked variable
# cell is no `isVar` (`w == 0`) and `_deref_loc` would read it as a value-table word — in the side
# vector `ld.tv_seen` by position (a representation-only DIVERGES: behaviour identical). Both go on
# `ld.cycle_vstack` (upstream's `LD->cycle.vstack`), cleared by `unvisit_cells`.

# PORT: pl-prims.c FUNCTOR_hat2
# (the handle itself is generated into pl-funct.ih from src/ATOMS; free_variables_loop uses it)
"The functor word of `^/2` (pl-funct.ih `FUNCTOR_hat2`): the same in every database."
const FUNCTOR_hat2 = builtin_functor("hat", 2)
# PORT: pl-prims.c FUNCTOR_colon2
# (the handle itself is generated into pl-funct.ih from src/ATOMS; free_variables_loop uses it)
"The functor word of `:/2` (pl-funct.ih `FUNCTOR_colon2`): the same in every database."
const FUNCTOR_colon2 = builtin_functor("colon", 2)

# PORT: pl-prims.c ph_visitedWord as ph_visited_cells
# (`ph_visited(f, ph)` on the functor cell at global position `c`)
"Whether the compound at global position `c` was visited in this phase (`mark`: marking), marking or unmarking it if not (pl-prims.c)."
@inline function ph_visited_cells(ld::PL_local_data, c::Int, mark::Bool)::Bool
    f = ld.gstack[c]
    if mark                                                 # ph_mark
        (f & MARK_MASK) != 0 && return true
        ld.gstack[c] = f | MARK_MASK
    else                                                    # ph_unmark
        (f & MARK_MASK) == 0 && return true
        ld.gstack[c] = f & ~MARK_MASK
    end
    return false
end


# PORT: pl-prims.c ph_visited
# DIVERGES: on the global position `c` of the functor cell (`&f->definition`), which `ph_visited_cells` takes as it takes `ph_visitedWord`'s word.
"Whether the compound whose functor cell is at global position `c` was visited in this phase (`mark`: marking), marking or unmarking it if not (pl-prims.c)."
@inline function ph_visited(ld::PL_local_data, c::Int, mark::Bool)::Bool
    return ph_visited_cells(ld, c, mark)                    # ph_visitedWord(&f->definition, ph)
end

# PORT: pl-prims.c ph_ground as ph_ground_cells
# DIVERGES: on locations, the one-sided cell agenda (`ld.walk_agenda`); returns the first cell that
# `canBind` — unbound, or (AV1b) an attributed variable — by its POSITION (upstream: its address), 0 for
# none.
"The first unbound or attributed cell of the term at location `l` in phase `mark`, 0 if none (pl-prims.c)."
function ph_ground_cells(ld::PL_local_data{T}, l::Int, mark::Bool)::Int where {T}
    a = ld.walk_agenda
    initCellAgenda!(a, 1, l)
    while true
        q = nextCellAgendaNoDeRef!(a)
        q == 0 && break
        k, w, p = _deref_loc(ld, q)                         # nextTermAgenda: deRef(p)
        if k == DU_CELL || k == DU_ATTVAR                   # canBind(*p) (AV1b)
            clearCellAgenda!(a)
            return p
        elseif k == DU_WORD && _is_gcompound(w)             # isTerm(*p)
            c = valPtr(w)
            if !ph_visited(ld, c, mark)
                pushWorkCellAgenda!(a, arityFunctor(ld.functors, ld.gstack[c]), c + 1)
            end
        end
    end
    return 0
end

# PORT: pl-prims.c ground as ground_cells
# DIVERGES: on a location; returns a POSITION, 0 when ground (see `ph_ground_cells`).
"The first unbound or attributed cell of the term at location `l`: its LOCATION (negative: a slot), 0 when ground (pl-prims.c)."
function ground_cells(ld::PL_local_data{T}, l::Int)::Int where {T}
    k, w, p = _deref_loc(ld, l)                             # deRef(p)
    (k == DU_CELL || k == DU_ATTVAR) && return p            # canBind(*p) (AV1b)
    (k == DU_WORD && _is_gcompound(w)) || return 0          # !isTerm(*p)
    rc1 = ph_ground_cells(ld, l, true)                      # mark functors
    rc2 = ph_ground_cells(ld, l, false)                     # unmark the very same functors
    @assert rc1 == rc2
    return rc1
end

# PORT: pl-prims.c PL_is_ground
# DIVERGES: the local data is an argument; `ground_cells` answers a position (0 when ground) where upstream
# answers a pointer (NULL when ground).
"Whether the term reference `t` holds a ground term (pl-prims.c `PL_is_ground`)."
function PL_is_ground(ld::PL_local_data, t::term_t)::Bool
    return ground_cells(ld, -(t + 1)) == 0                  # ground(valTermRef(t)) == NULL
end

# PORT: pl-prims.c visitedWord as visitedWord_cells
# DIVERGES: a FUNCTOR cell is marked in place (`set_marked`); a VARIABLE cell in `ld.tv_seen` (see the
# section header). Both pushed on `ld.cycle_vstack`.
"Whether the functor or variable cell at global position `p` was visited; marks it if not (pl-prims.c)."
@inline function visitedWord_cells(ld::PL_local_data, p::Int)::Bool
    w = ld.gstack[p]
    if isVar(w) || isAttVar(w)                              # an attvar cell too (AV5): canBind
        s = ld.tv_seen
        p > length(s) && _grow_tv_seen!(ld, p)
        s[p] && return true                                 # is_marked(p)
        s[p] = true                                         # set_marked(p)
    else
        (w & MARK_MASK) != 0 && return true
        ld.gstack[p] = w | MARK_MASK
    end
    push!(ld.cycle_vstack, p)                               # pushSegStack(&LD->cycle.vstack, p)
    return false
end

# PORT: pl-prims.c visited
# DIVERGES: the functor is its cell's global position `c` (upstream: `Functor f`, and `&f->definition` is that
# cell). One call of `visitedWord_cells`.
"Whether the compound whose functor cell is at global position `c` was visited; marks it if not (pl-prims.c `visited`)."
@inline function visited(ld::PL_local_data, c::Int)::Bool
    return visitedWord_cells(ld, c)                         # visitedWord(&f->definition)
end

# PORT: pl-prims.c initvisited
# DIVERGES: nothing to set. Upstream sets the unit size of the chunked stack `LD->cycle.vstack`; here that
# stack is `ld.cycle_vstack`, a vector of Int, empty between walks (the callers do not call this function).
"Prepare the stack of visited cells (pl-prims.c `initvisited`): upstream sets the unit size of `cycle.vstack`; here there is nothing to set."
function initvisited(ld::PL_local_data)::Nothing
    return nothing
end

# PORT: pl-prims.c empty_visited
# DIVERGES: upstream compiles it under `O_DEBUG` only (an `assert` helper); it is always defined here.
"Whether no cell is left marked by `visitedWord_cells` (pl-prims.c `empty_visited`: `emptySegStack(&LD->cycle.vstack)`)."
function empty_visited(ld::PL_local_data)::Bool
    return isempty(ld.cycle_vstack)
end

# ORIGINAL: the side vector grows to cover position `p` (new entries false); it never shrinks.
"Grow `ld.tv_seen` to cover global position `p`."
@noinline function _grow_tv_seen!(ld::PL_local_data, p::Int)::Nothing
    s = ld.tv_seen
    n = length(s)
    resize!(s, max(p, 2 * n, 64))
    fill!(view(s, (n + 1):length(s)), false)
    return nothing
end

# PORT: pl-prims.c unvisit_and_unfirst as unvisit_cells
# DIVERGES: a variable cell's mark is its side-vector entry (see the section header).
"Clear every mark `visitedWord_cells` left (pl-prims.c `unvisit_and_unfirst`)."
function unvisit_cells(ld::PL_local_data)::Nothing
    v = ld.cycle_vstack
    while !isempty(v)
        p = pop!(v)                                         # popSegStack(&LD->cycle.vstack, &p)
        w = ld.gstack[p]
        if isVar(w) || isAttVar(w)
            ld.tv_seen[p] = false
        else
            ld.gstack[p] = w & ~(MARK_MASK | FIRST_MASK)    # clear_both(p)
        end
    end
    return nothing
end

# PORT: pl-prims.c unvisit as unvisit_marked_cells
# DIVERGES: a variable cell's mark is its side-vector entry (see `unvisit_cells`). Unlike `unvisit_cells` (upstream's
# `unvisit_and_unfirst`, `clear_both`) it clears the MARK bit alone and leaves a FIRST bit set.
"Clear every mark `visitedWord_cells` left, the mark bit alone (pl-prims.c `unvisit`)."
function unvisit_marked_cells(ld::PL_local_data)::Nothing
    v = ld.cycle_vstack
    while !isempty(v)
        p = pop!(v)                                         # popSegStack(&LD->cycle.vstack, &p)
        w = ld.gstack[p]
        if isVar(w) || isAttVar(w)
            ld.tv_seen[p] = false
        else
            ld.gstack[p] = w & ~MARK_MASK                   # clear_marked(p)
        end
    end
    return nothing
end

# PORT: pl-prims.c popVisited as popVisited_cells
# DIVERGES: a variable cell's mark is its side-vector entry (see `unvisit_cells`). Upstream calls it only with a non-empty visited
# stack (an empty one would pass NULL to `clear_marked`); here an empty stack is a Julia `ArgumentError` from `pop!`.
"Pop the newest cell off the visited stack and clear its mark (pl-prims.c `popVisited`); a compound's `termHashValue` calls it on leaving the compound."
function popVisited_cells(ld::PL_local_data)::Nothing
    p = pop!(ld.cycle_vstack)                               # popSegStack(&LD->cycle.vstack, &p, Word)
    w = ld.gstack[p]
    if isVar(w) || isAttVar(w)
        ld.tv_seen[p] = false
    else
        ld.gstack[p] = w & ~MARK_MASK                       # clear_marked(p)
    end
    return nothing
end

# ORIGINAL: upstream's `v = PL_new_term_ref_noshift(); *valTermRef(v) = w` — a term reference holding
# the word `w` (a reference to a cell), with no fresh cell made for it (ours: `new_term_ref` binds a
# fresh global cell, which the store would overwrite).
"A new term reference holding the slot word `w`; 0 when the local stack has no room."
function _new_term_ref_word!(ld::PL_local_data, w::word)::Int
    ensureLocalSpace(ld, 1) || return 0
    t = ld.lTop
    ld.slots[t + 1] = w
    ld.lTop = t + 1
    ld.fliframes[ld.fli_context].size += 1
    return t
end


"term_variables_loop's flags (pl-prims.c, upstream's values): attributed variables only; recurse into attributes (AV6)."
const TV_ATTVAR = 1                                        # 0x1
const TV_ATTS = 8                                          # 0x8

# PORT: pl-prims.c TV_EXCEPTION
"`term_variables_loop`'s code: an exception is pending (pl-prims.c)."
const TV_EXCEPTION = -1
# PORT: pl-prims.c TV_EINTR
"`term_variables_loop`'s code: signals are pending (pl-prims.c)."
const TV_EINTR = -4

# PORT: pl-prims.c term_variables_loop as term_variables_loop_cells
# DIVERGES: on locations; each variable's term reference holds `makeRefG(p)` as upstream's (no
# export); `goto again` is the inner loop. The local stack grows at the reference itself, so where upstream answers
# `TV_NOSPACE` for a new walk the overflow is already raised: `TV_EXCEPTION`. The flags TV_SINGLETON /
# TV_SHARED (FIRST_MASK) are `term_variables_loop_first_cells`.
"The unbound variables the agenda `a` walks, each once, depth-first, as new term references; their count, `maxcount + 1` as soon as there are more (pl-prims.c)."
function term_variables_loop_cells(
    ld::PL_local_data{T}, a::cell_agenda, maxcount::Int, flags::Int
)::Int where {T}
    count = 0
    progress = 0
    while true
        q = nextCellAgendaNoDeRef!(a)
        q == 0 && break
        k, w, p = _deref_loc(ld, q)                         # nextTermAgenda: deRef(p)
        while true                                          # again:
            if k == DU_CELL || k == DU_ATTVAR               # canBind(w): a variable or an attvar (AV5)
                visitedWord_cells(ld, p) && break
                ((flags & TV_ATTVAR) != 0 && k != DU_ATTVAR) && break   # attributed vars only
                count += 1
                count > maxcount && return count
                _new_term_ref_word!(ld, makeRefG(p)) == 0 &&       # *valTermRef(v) = makeRefG(p)
                    return TV_EXCEPTION
                if (flags & TV_ATTS) != 0 && k == DU_ATTVAR
                    k, w, p = _deref_loc(ld, valPtr(w))     # p2 = valPAttVar(w); deRef2(p2, p)
                    continue                                # goto again
                end
            elseif k == DU_WORD && _is_gcompound(w)         # isTerm(w)
                c = valPtr(w)
                visitedWord_cells(ld, c) && break           # visited(f)
                (progress += 1) % 32768 == 0 && is_signalled_unblocked(ld) &&
                    return TV_EINTR                         # is_signalled() && !LD->critical
                pushWorkCellAgenda!(a, arityFunctor(ld.functors, ld.gstack[c]), c + 1)
            end
            break
        end
    end
    return count
end

# ORIGINAL (S13DIVPRIMS): the `TV_EINTR` arm of the loop in upstream's `term_variables` (pl-prims.c:3693-3699), in one place for
# every caller of the two `term_variables_to_termv`.
"Drop the references from `v0` and handle the pending signals: whether the walk may start again (false: an exception is pending)."
function _tv_eintr(ld::PL_local_data, v0::Int)::Bool
    PL_reset_term_refs(ld, v0)
    PL_handle_signals(ld) < 0 && return false
    @assert !is_signalled(ld)
    return true
end

# PORT: pl-prims.c term_variables_to_termv as term_variables_to_termv_cells
# DIVERGES: a walk that ends in `TV_EINTR` is done again here (`_tv_eintr`), upstream's caller `term_variables` does it: the
# callers see a count or `TV_EXCEPTION`.
# DIVERGES: returns `(count, v0)` where upstream writes `*vp`.
# DIVERGES: an unbound local slot can only be the root (no global cell references a slot), so it is the one variable and
# is taken here, not in the loop, whose marks are on global cells; its term reference is `makeRefLok` of the slot
# (upstream stores `makeRefG(p)` of the local address). No global cell is made, as upstream (S13LVTR).
"The unbound variables of the term `t` references, depth-first, as term references from `v0`: `(count, v0)`, `count` = `maxcount + 1` if there are more (pl-prims.c)."
function term_variables_to_termv_cells(
    ld::PL_local_data{T}, t::term_t, maxcount::Int, flags::Int
)::Tuple{Int, Int} where {T}
    v0 = PL_new_term_refs(ld, 0)
    k, _, p = _deref_loc(ld, -(t + 1))
    if k == DU_CELL && p < 0                                # canBind(w), p on the local stack
        (flags & TV_ATTVAR) != 0 && return (0, v0)          # (flags&TV_ATTVAR) && !isAttVar(w)
        maxcount < 1 && return (1, v0)                      # if ( ++count > maxcount ) return count
        _new_term_ref_word!(ld, makeRefLok(-p)) == 0 &&     # *valTermRef(v) = makeRefG(p)
            return (TV_EXCEPTION, v0)
        return (1, v0)
    end
    a = ld.walk_agenda
    while true
        initCellAgenda!(a, 1, -(t + 1))                     # initTermAgenda(&agenda, 1, valTermRef(t))
        count = term_variables_loop_cells(ld, a, maxcount, flags)
        clearCellAgenda!(a)
        unvisit_cells(ld)                                   # unvisit_and_unfirst()
        count == TV_EINTR || return (count, v0)
        _tv_eintr(ld, v0) || return (TV_EXCEPTION, v0)
    end
end

"term_variables_loop's flags (pl-prims.c, upstream's values): the singleton variables; the variables occurring more than once."
const TV_SINGLETON = 2                                     # 0x2
const TV_SHARED = 4                                        # 0x4

# PORT: pl-prims.c term_variables_loop as term_variables_loop_first_cells
# DIVERGES: the branches of `term_variables_loop_cells` that `flags&(TV_SINGLETON|TV_SHARED)` selects, kept as
# a function of their own so the loop of term_variables/2 is unchanged. A variable seen again gets upstream's
# `FIRST_MASK` as an entry of `firsts` (a variable cell has no room for the bit, see `visitedWord_cells`); a
# compound seen again is walked again (upstream's `visited(f) && !(flags&…)`), so its variables count as seen
# twice. `TV_EXCEPTION` and `TV_EINTR` as there.
"As `term_variables_loop_cells` for `TV_SINGLETON` / `TV_SHARED`: the variables, each once, and in `firsts` those met again (pl-prims.c)."
function term_variables_loop_first_cells(
    ld::PL_local_data{T}, a::cell_agenda, maxcount::Int, flags::Int, firsts::Set{Int}
)::Int where {T}
    count = 0
    progress = 0
    while true
        q = nextCellAgendaNoDeRef!(a)
        q == 0 && break
        k, w, p = _deref_loc(ld, q)                         # nextTermAgenda: deRef(p)
        while true                                          # again:
            if k == DU_CELL || k == DU_ATTVAR               # canBind(w)
                if visitedWord_cells(ld, p)
                    push!(firsts, p)                        # (*p) |= FIRST_MASK
                    break
                end
                ((flags & TV_ATTVAR) != 0 && k != DU_ATTVAR) && break
                count += 1
                count > maxcount && return count
                _new_term_ref_word!(ld, makeRefG(p)) == 0 && return TV_EXCEPTION
                if (flags & TV_ATTS) != 0 && k == DU_ATTVAR
                    k, w, p = _deref_loc(ld, valPtr(w))
                    continue                                # goto again
                end
            elseif k == DU_WORD && _is_gcompound(w)         # isTerm(w)
                c = valPtr(w)
                visitedWord_cells(ld, c)                    # visited(f): the result is not used
                (progress += 1) % 32768 == 0 && is_signalled_unblocked(ld) &&
                    return TV_EINTR
                pushWorkCellAgenda!(a, arityFunctor(ld.functors, ld.gstack[c]), c + 1)
            end
            break
        end
    end
    return count
end

# PORT: pl-prims.c term_variables_to_termv as term_variables_to_termv_first_cells
# DIVERGES: the part of `term_variables_to_termv_cells` for `TV_SINGLETON` / `TV_SHARED`: the term references
# of the variables that are not (singleton) or are (shared) in `firsts` are kept, in order. Upstream
# filters `count` references also when `count > maxcount` (it has not made the last one then); here the
# count is returned as is, so the caller fails on it (flagged for the audit: only a `$term_multitons/2` whose
# second argument is a proper list shorter than the variables reaches it).
# DIVERGES: an unbound local slot at the root is taken here, as in `term_variables_to_termv_cells`: it occurs once, so it
# is a singleton and never a shared variable.
"The singleton (`TV_SINGLETON`) or repeated (`TV_SHARED`) variables of the term `t` references, as term references from `v0`: `(count, v0)` (pl-prims.c)."
function term_variables_to_termv_first_cells(
    ld::PL_local_data{T}, t::term_t, maxcount::Int, flags::Int
)::Tuple{Int, Int} where {T}
    v0 = PL_new_term_refs(ld, 0)
    k, _, p = _deref_loc(ld, -(t + 1))
    if k == DU_CELL && p < 0                                # canBind(w), p on the local stack
        (flags & TV_ATTVAR) != 0 && return (0, v0)          # (flags&TV_ATTVAR) && !isAttVar(w)
        (flags & TV_SINGLETON) != 0 || return (0, v0)       # no FIRST_MASK: not shared, dropped, also past maxcount
        maxcount < 1 && return (1, v0)                      # if ( ++count > maxcount ) return count
        _new_term_ref_word!(ld, makeRefLok(-p)) == 0 &&     # *valTermRef(v) = makeRefG(p)
            return (TV_EXCEPTION, v0)
        return (1, v0)
    end
    a = ld.walk_agenda
    firsts = Set{Int}()
    count = 0
    while true
        initCellAgenda!(a, 1, -(t + 1))                     # initTermAgenda(&agenda, 1, valTermRef(t))
        count = term_variables_loop_first_cells(ld, a, maxcount, flags, firsts)
        clearCellAgenda!(a)
        count == TV_EINTR || break
        empty!(firsts)
        unvisit_cells(ld)                                   # unvisit_and_unfirst()
        _tv_eintr(ld, v0) || return (TV_EXCEPTION, v0)
    end
    if 0 <= count <= maxcount                               # (ssize_t)count >= 0
        o = 0
        for i in 0:(count - 1)
            isfirst = unRef(ld.slots[v0 + i + 1]) in firsts   # p = unRef(*valTermRef(v0+i)); *p & FIRST_MASK
            if (!isfirst && (flags & TV_SINGLETON) != 0) ||
                (isfirst && (flags & TV_SHARED) != 0)
                o != i && (ld.slots[v0 + o + 1] = ld.slots[v0 + i + 1])
                o += 1
            end
        end
        o < count && PL_reset_term_refs(ld, v0 + o)
        count = o
    end
    unvisit_cells(ld)                                       # unvisit_and_unfirst()
    return (count, v0)
end

"`free_variables_loop_cells`' agenda entry for upstream's `&mark` (no location is it)."
const FV_MARK = typemin(Int)

# PORT: pl-prims.c free_variables_loop as free_variables_loop_cells
# DIVERGES: on locations; returns `(n, mname)` — `mname` the module's atom WORD, 0 for none — and
# stores the goal's word in term reference `goal` (upstream: `*valTermRef(goal) = *t`; a slot's side
# word, which is never stored, as its value, `_slot_store!`); each free variable a new term reference
# holding `makeRefG(p)`. `&mark` is `FV_MARK`. (cbf4e189 + upstream fix 8b24de911: the goal after `Module:` is
# dereferenced before it is looked at, `deRef(t)` after `t = &f->arguments[1]`.) Where upstream answers `TV_NOSPACE` for a new
# walk the local stack has already grown at the reference; `TV_EXCEPTION`: it could not, the overflow is raised.
# DIVERGES: an unbound local slot at the root is taken here, as in `term_variables_to_termv_cells`: it is the one free variable, its
# term reference is `makeRefLok` of the slot, and `goal` stays unbound. No global cell is made, as upstream (S13LVTR2).
"The free variables of the `Template^Goal` at location `l` (ISO 7.1.1.4; pl-prims.c), as new term references: `(n, module word)`, the goal in `goal`."
function free_variables_loop_cells(
    ld::PL_local_data{T}, l::Int, goal::term_t
)::Tuple{Int, word} where {T}
    a = ld.walk_agenda
    in_goal = false
    existential = false                                     # true when processing left of ^
    n = 0
    mname = word(0)
    k, _, p = _deref_loc(ld, l)
    if k == DU_CELL && p < 0                                # canBind(*t), t on the local stack
        _new_term_ref_word!(ld, makeRefLok(-p)) == 0 &&     # *valTermRef(v) = makeRefG(t)
            return (TV_EXCEPTION, mname)
        return (1, mname)
    end
    initCellAgenda!(a, 1, l)
    while true
        t = nextCellAgendaNoDeRef!(a)
        t == 0 && break
        if t == FV_MARK                                     # t == &mark
            existential = false
            continue
        end
        k, w, p = _deref_loc(ld, t)                         # nextTermAgenda: deRef(t)
        @label again
        if k == DU_CELL || k == DU_ATTVAR                   # canBind(*t): a variable or an attvar (AV6)
            if !visitedWord_cells(ld, p) && !existential
                if _new_term_ref_word!(ld, makeRefG(p)) == 0        # *valTermRef(v) = makeRefG(t)
                    n = TV_EXCEPTION
                    break                                   # goto out
                end
                n += 1
            end
            continue
        end
        if k == DU_WORD && _is_gcompound(w)                 # isTerm(*t)
            c = valPtr(w)
            fd = ld.gstack[c]                               # modified by visited
            if visitedWord_cells(ld, c)                     # visited(f)
                if !in_goal && !existential
                    ld.slots[goal + 1] = w                  # *valTermRef(goal) = *t
                    in_goal = true
                end
                continue
            end
            if !in_goal
                if fd == FUNCTOR_hat2 && !existential
                    pushWorkCellAgenda!(a, 1, c + 2)        # &f->arguments[1]
                    pushWorkCellAgenda!(a, 1, FV_MARK)      # &mark
                    pushWorkCellAgenda!(a, 1, c + 1)        # &f->arguments[0]
                    existential = true
                    continue
                end
                if fd == FUNCTOR_colon2 && !existential
                    k1, w1, _ = _deref_loc(ld, c + 1)       # deRef2(&f->arguments[0], a1)
                    (k1 == DU_WORD && isAtomW(w1)) && (mname = w1)
                    k, w, p = _deref_loc(ld, c + 2)         # t = &f->arguments[1] (see DIVERGES)
                    @goto again
                elseif !existential
                    ld.slots[goal + 1] = w                  # *valTermRef(goal) = *t
                    in_goal = true
                end
            end
            pushWorkCellAgenda!(a, arityFunctor(ld.functors, fd), c + 1)
            continue
        elseif !in_goal && !existential                     # non-term goal (atom or invalid)
            # needsRef(*t) ? makeRefG(t) : *t — `*t`: canBind (above) took every bindable word, so a
            # value word is the value (audit D-0117 (b): at a slot's root it has no cell to reference)
            if _is_side_word(w)                             # (f3-1) a slot's side value: its
                _slot_store!(ld, goal + 1, _indirect_value(ld, w))  # value stored again
            else
                ld.slots[goal + 1] = w                      # *valTermRef(goal) = *t
            end
            in_goal = true
        end
    end
    clearCellAgenda!(a)
    return (n, mname)
end

# PORT: pl-prims.c free_variable_set as pl_free_variable_set3_va
# (PRED_IMPL("$free_variable_set", 3, free_variable_set, 0))
# DIVERGES: on the CELLS (L1d step 5): `free_variables_loop_cells` leaves the free variables in term
# references from `v0`, as upstream's. The new walk after `TV_NOSPACE` is not needed (the local stack grows at the reference;
# `TV_EXCEPTION` when it cannot); `TV_NOMEM` is Julia's `OutOfMemoryError`.
"`'\$free_variable_set'(+Template^GoalIn, -GoalOut, -VarTemplate)`: `GoalOut` is `GoalIn` without its `^`, `VarTemplate` is `v(V1, …)` of its free variables (pl-prims.c)."
function pl_free_variable_set3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    goal = PL_new_term_ref(ld)
    v0 = PL_new_term_refs(ld, 0)
    n, mname = free_variables_loop_cells(ld, -(A1 + 1), goal)
    unvisit_marked_cells(ld)                                # unvisit()
    n == TV_EXCEPTION && return FFALSE

    if PL_unify_functor(ld, A3, mk_sym(T, :v), n)
        for i in 1:n
            PL_unify_arg(ld, i, A3, v0 + i - 1) || return FFALSE
        end

        if mname != 0
            m = _new_term_ref_word!(ld, mname)              # m = PL_new_term_ref(); PL_put_atom(m, mname)
            m == 0 && return FFALSE
            PL_cons_functor(ld, goal, FUNCTOR_colon2, m, goal) || return FFALSE
        end

        return PL_unify(ld, A2, goal) ? FTRUE : FFALSE
    end

    return FFALSE
end


# PORT: pl-prims.c $skip_list as pl_skip_list3_va
# (PRED_IMPL("$skip_list", 3, skip_list, 0))
"`'\$skip_list'(-Length, +List, -Tail)`: the cells of `List` before its `Tail` — `[]`, a variable, or what else ends it (pl-prims.c)."
function pl_skip_list3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    len, _, _, tp = skip_list_cells(ld, -(A2 + 1))         # skip_list(valTermRef(A2), &tail) (L1e e4)
    return if (
        unify_ptrs_cells(ld, -(A3 + 1), tp, ALLOW_GC | ALLOW_SHIFT) &&
        PL_unify_integer(ld, A1, len)
    )
        FTRUE
    else
        FFALSE
    end
end

# ── '$seek_list'/4 and sub_atom_icasechk/3 (pl-prims.c), since P2b (R2): the last two predicates of
# the P2 owner rows. `'$seek_list'` is what boot/init.pl's length/2 and the list library call to skip
# a counted prefix; `sub_atom_icasechk` is the case-insensitive containment test of the library.

# PORT: pl-prims.c seek_list as pl_seek_list4_va
# (PRED_IMPL("$seek_list", 4, seek_list, 0))
# DIVERGES: on a LOCATION (`valTermRef(A2)` is `-(A2 + 1)`, a list cell's tail is `valPtr(w) + 2`, as
# `skip_list_cells`). The signals are handled where the count left is a multiple of 1024, 0 included; a collection there
# moves the cells, so the tail is kept in a term reference over the call.
"""
`'\$seek_list'(+Count, +List, -RestCount, -Rest)` (pl-prims.c): `Rest` is the tail of `List` after
`Count` cells, or after the cells it has when it has fewer; `RestCount` is the count left over.
"""
function pl_seek_list4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3

    sz = PL_get_int64_ex(ld, A1)                            # PL_get_int64_ex(A1, &size)
    sz === nothing && return FFALSE
    tail = -(A2 + 1)                                        # tail = valTermRef(A2)
    while sz > 0
        k, w, p = _deref_loc(ld, tail)                      # deRef(tail)
        if _is_list_word(ld, k, w)                          # isList(*tail)
            tail = valPtr(w) + 2                            # tail = TailList(tail)
            sz -= 1
            if sz % 1024 == 0 && is_signalled(ld)
                r = PL_new_term_ref(ld)
                r == 0 && return FFALSE
                _slot_from_cell!(ld, r + 1, tail)
                PL_handle_signals(ld) < 0 && return FFALSE  # if ( size%1024 == 0 && PL_handle_signals() < 0 ) return false;
                tail = -(r + 1)
            end
        else
            tail = p > 0 ? p : tail                         # the dereferenced location
            break
        end
    end

    return if (
        unify_ptrs_cells(ld, -(A4 + 1), tail, ALLOW_GC | ALLOW_SHIFT) &&
        PL_unify_int64(ld, A3, sz)
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL (P2b): upstream's `char` of the narrow path is signed on the platforms swipl is built for: a
# byte above 127 reads as its value less 256, as `*q != toLower(*s)` of pl-prims.c compares them.
"The byte `b` as a signed C `char` (the narrow path of pl-prims.c `sub_atom_icasechk`)."
_c_char(b::Int)::Int = b > 127 ? b - 256 : b

# PORT: pl-prims.c sub_atom_icasechk as _icasechk_search
# DIVERGES: `nt` and `ht` carry no `::PL_chars_t` annotation: src/os/pl-text.jl, which defines the type, is
# included after this file; the body asserts it. The two loops of the predicate, over `char *` and over `pl_wchar_t *`, are one function over the
# canonical texts `nt` (needle) and `ht` (haystack) and the 0-based unit index; `narrow` selects the
# loop of the `char *` text, where a needle character matches a haystack character equal to it or whose
# `toLower` (`c + 'a' - 'A'`, pl-ctype.h, for EVERY character: swipl's own, as `sub_atom_icasechk(' ',
# S, '@')` shows) equals it. Returns the offset of the match, -1 when none.
"The offset where `nt` occurs in `ht` from `offset` on (only at `offset` with `has_offset`), or -1 (pl-prims.c)."
function _icasechk_search(nt, ht, offset::Int, has_offset::Bool, narrow::Bool)::Int
    nt = nt::PL_chars_t
    ht = ht::PL_chars_t
    l1 = nt.length
    l2 = ht.length
    s2 = offset                                             # s2 = haystack + offset
    while s2 <= l2 - l1                                     # s2 <= es - l1
        q = 0
        s = s2
        while q < l1 && s < l2                              # q < eq && s < es
            qc = text_get_char(nt, q)
            sc = text_get_char(ht, s)
            if narrow
                qs = _c_char(qc)
                ss = _c_char(sc)
                (qs != ss && qs != toLower(ss)) && break
            else
                (qc != sc && qc != PL_tolower(sc)) && break
            end
            q += 1
            s += 1
        end
        q == l1 && return s2                                # q == eq: found
        has_offset && break
        s2 += 1
    end
    return -1
end

# PORT: pl-prims.c sub_atom_icasechk as pl_sub_atom_icasechk3_va
# (PRED_IMPL("sub_atom_icasechk", 3, sub_atom_icasechk, 0))
# DIVERGES: the `PL_get_nchars(CVT_ALL|BUF_STACK)` pair (no exception, ISO Latin-1 only) is
# `PL_get_text` and `PL_canonicalise_text`: the narrow loop runs when both texts are ISO Latin-1,
# else the `PL_get_wchars(CVT_ALL|CVT_EXCEPTION)` pair raises as upstream's (the needle first).
"""
`sub_atom_icasechk(+Haystack, ?Start, +Needle)` (pl-prims.c): `Needle` occurs in `Haystack` at `Start`,
ignoring the case of the haystack's letters; a variable `Start` is unified with the first such offset.
"""
function pl_sub_atom_icasechk3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    haystack, start, needle = PL__t0, PL__t0 + 1, PL__t0 + 2

    if PL_is_variable(ld, start)
        has_offset = false
        offset = 0
    else
        o = PL_get_size_ex(ld, start, UInt64)
        o === nothing && return FFALSE
        has_offset = true
        offset = o > SIZE_PAST_TEXT ? SIZE_PAST_TEXT : Int(o)   # past the haystack: no match
    end

    nt = PL_get_text(ld, needle, CVT_ALL)                   # PL_get_nchars(needle, …)
    ht = nt === nothing ? nothing : PL_get_text(ld, haystack, CVT_ALL)   # PL_get_nchars(haystack, …)
    if nt !== nothing && ht !== nothing
        if PL_canonicalise_text(nt) == 1 && PL_canonicalise_text(ht) == 1
            if nt.encoding === ENC_ISO_LATIN_1 && ht.encoding === ENC_ISO_LATIN_1
                found = _icasechk_search(nt, ht, offset, has_offset, true)
                found < 0 && return FFALSE
                has_offset && return FTRUE
                return PL_unify_integer(ld, start, found) ? FTRUE : FFALSE
            end
        end
    end

    nw = PL_get_text(ld, needle, CVT_ALL | CVT_EXCEPTION)   # PL_get_wchars(needle, …)
    nw === nothing && return FFALSE
    PL_canonicalise_text_ex(ld, nw) || return FFALSE
    hw = PL_get_text(ld, haystack, CVT_ALL | CVT_EXCEPTION)
    hw === nothing && return FFALSE
    PL_canonicalise_text_ex(ld, hw) || return FFALSE
    found = _icasechk_search(nw, hw, offset, has_offset, false)
    found < 0 && return FFALSE
    has_offset && return FTRUE                              # found:
    return PL_unify_integer(ld, start, found) ? FTRUE : FFALSE
end

# ── statistics/2 (pl-prims.c), since Y1 ─────────────────────────────────────────────────────────
# `statistics(+Key, -Value)`: the keys of C-Prolog and SWI-Prolog (`swi_statistics`, one number), then
# the Quintus/SICStus ones (`qp_statistics`, a list). The counters are `LD->statistics` (the local
# data's `statistics`, src/pl-global.jl `ld_statistics`); a counter the kernel has no source for answers
# what a run with nothing to count answers: 0, as swipl's own at startup. The collectors, the stack shifts and the
# threads have their counters (`swi_statistics` names them). The message
# counts `errors` and `warnings` are counted (`$inc_message_count/1`, src/pl-error.jl).

# ORIGINAL (Y1): `usedStack(s)` of pl-incl.h for the kernel's three stacks, in bytes (a position is a word).
"The bytes in use on the stack `which` (`:global`, `:local` or `:trail`) (pl-incl.h `usedStack`)."
function _used_stack(ld::PL_local_data{T}, which::Symbol)::Int where {T}
    n = if which === :global
        ld.gTop + ld.gblob              # with the blobs upstream lays there (`globalBlob`)
    elseif which === :local
        ld.lTop
    else
        length(ld.trail)
    end
    return 8 * n
end

# ORIGINAL (Y1; G1-D): `sizeStack(s)` of pl-incl.h (`max - base`) for the kernel's three stacks, in bytes. The global stack and the
# trail by their modelled sizes (`_globalMax`, `_trailMax`, src/pl-gc.jl): the allocation `2^k + 4080` bytes (`tmp_nalloc`'s slack,
# `STACK_NALLOC_SLACK`) less the spare and the words `initPrologStacks` keeps out (pl-setup.c:1504-1506 `gBase++; gMax--; tMax--`):
# global `2^k + 4080 - 4096 - 16` = `2^k - 32`, trail `2^k + 4080 - 2048 - 8` = `2^k + 2024`. The local stack by `lMax` (its spare
# and `LOCAL_MARGIN` kept out: `2^k - 12424`). swipl's fresh `statistics/2` shows 20344 / 65504 / 34792 (evidence/GCPLAN1/plan.md
# section 6).
"The bytes allocated for the stack `which` (`:global`, `:local` or `:trail`) (pl-incl.h `sizeStack`)."
function _size_stack(ld::PL_local_data{T}, which::Symbol)::Int where {T}
    n = if which === :global
        _globalMax(ld) + ld.gblob       # gMax - gBase (the blobs' room is part of the size)
    elseif which === :local
        ld.lMax
    else
        _trailMax(ld)                   # tMax - tBase
    end
    return 8 * n
end

# ORIGINAL: `GD->statistics.stack_space` (pl-alloc.c stack_malloc, stack_realloc, stack_free): upstream counts what every thread
# allocates for its stacks. Here the sizes are summed when asked, over the threads that have local data. The argument stack is a
# Julia vector: it counts as the 12288 bytes of upstream's first allocation. swipl's fresh `statistics(stack, S)`: 184288.
"The bytes allocated for the stacks of all threads (pl-alloc.c `GD->statistics.stack_space`)."
function _stack_space(ld::PL_local_data{T})::Int where {T}
    ts = _query_gd(ld).thread
    space = 0
    own = false                                 # `ld` is in the thread table
    for i in 1:(ts.highest_id)
        info = ts.infos[i]
        info === nothing && continue
        data = info.thread_data
        data === nothing && continue
        d = data::PL_local_data{T}
        d === ld && (own = true)
        space += _thread_stack_space(d)
    end
    return own ? space : space + _thread_stack_space(ld)
end
_thread_stack_space(ld::PL_local_data{T}) where {T} =
    8 * (_sizeStackP(ld, :global) + _sizeStackP(ld, :local) + _sizeStackP(ld, :trail)) +
    12288

# PORT: pl-incl.h roomStack as _room_stack
# (pl-incl.h:2606/2612 at 18168e62: `roomStackP(s) = (char*)s->max - (char*)s->top`; pl-prims.c:6069-6077 `statistics/2` reads it)
# DIVERGES (Y1; G1-E): in bytes from positions, `sizeStack - usedStack` of the kernel's three stacks (`_size_stack`, `_used_stack`
# above): the global stack's room under its modelled size (`_globalMax - gTop`), the local stack's `lMax - lTop`, the trail's
# `_trailMax - length(trail)`; at least 0: the kernel's unchecked 1-cell allocations (`allocGlobalCells!`) can put `gTop` past
# the modelled size until the next call boundary grows it (src/pl-wam.jl `depart_or_retry_continue`), which upstream's never do.
"The bytes the stack `which` has free below its size (pl-incl.h `roomStack`)."
function _room_stack(ld::PL_local_data{T}, which::Symbol)::Int where {T}
    return max(0, _size_stack(ld, which) - _used_stack(ld, which))   # max - top
end

# PORT: pl-prims.c programSpace
# DIVERGES: `heapUsed()` is the C heap in use, which Julia cannot tell: 0, the answer swipl gives when
# its `malloc` has no statistics (as in the 10.1.19 oracle).
"The bytes of the C heap that are not stacks: 0 (pl-prims.c)."
programSpace(ld::PL_local_data{T}) where {T} = 0

# ORIGINAL (PIN1, D-0447 item 4): `GD->clauses.erased` and `GD->clauses.erased_size`, the erased clauses not yet freed and their bytes, moved
# where the C moves them. A clause leaves both when its last reference goes (`release_clause!`). The erased clauses of a thread-local predicate count, though no such definition is in `gd.procedures_dirty`.
"The `(erased clauses, their bytes)` of the database `gd` (pl-global.h)."
_statistics_erased(gd::PL_global_data{T}) where {T} =
    (gd.clauses_erased, gd.clauses_erased_size)::NTuple{2, Int}

# PORT: pl-prims.c qp_statistics
# DIVERGES: the key is its Symbol; the values are written to `v` (four at most) and their number is
# returned, -1 for an unknown key, as upstream's. `memory`/`core` are `[UsedMemory(), FreeMemory()]`: 0 and
# -1, what swipl answers without `malloc` statistics. `runtime` excludes the stack collector's time (`ld.gc.stats.totals.time`, G1-GC G1-1;
# as upstream) and the atom collector's (`GD->atoms.gc_time`), `garbage_collection` and `stack_shifts` read `ld.gc.stats` and
# `ld.shift_status` (zero until a collection or a shift ran). The atom collector's count, bytes and time are the atom table's; the clause collector's count, reclaimed clauses and time are the database's (MISC3).
"""
    qp_statistics(ld, key, v) -> Int

The Quintus/SICStus form of the statistics `key`: the number of values written to `v`, or -1 for a key it
does not know (pl-prims.c).
"""
function qp_statistics(ld::PL_local_data{T}, key::Symbol, v::Vector{Int64})::Int where {T}
    st = ld.statistics
    if key === :runtime                         # compatibility: exclude GC-time
        v[1] = trunc(
            Int64, (st.user_cputime - ld.gc.stats.totals.time - ld.atoms.gc_time) * 1000.0
        )
        v[2] = v[1] - st.last_cputime
        st.last_cputime = v[1]
        return 2
    elseif key === :system_time
        v[1] = trunc(Int64, st.system_cputime * 1000.0)
        v[2] = v[1] - st.last_systime
        st.last_systime = v[1]
        return 2
    elseif key === :real_time
        v[1] = trunc(Int64, WallTime(ld))
        v[2] = v[1] - st.last_real_time
        st.last_real_time = v[1]
        return 2
    elseif key === :walltime
        wt = WallTime(ld)
        st.last_walltime == 0.0 && (st.last_walltime = st.start_time)
        v[1] = trunc(Int64, (wt - st.start_time) * 1000.0)
        v[2] = trunc(Int64, (wt - st.last_walltime) * 1000.0)
        st.last_walltime = wt
        return 2
    elseif key === :memory || key === :core
        v[1] = UsedMemory()
        v[2] = FreeMemory()
        return 2
    elseif key === :stacks
        v[1] = _used_stack(ld, :global)
        v[2] = _used_stack(ld, :local)
        return 2
    elseif key === :global_stack
        v[1] = _used_stack(ld, :global)
        v[2] = _room_stack(ld, :global)
        return 2
    elseif key === :local_stack
        v[1] = _used_stack(ld, :local)
        v[2] = _room_stack(ld, :local)
        return 2
    elseif key === :trail
        v[1] = _used_stack(ld, :trail)
        v[2] = _room_stack(ld, :trail)
        return 2
    elseif key === :program
        v[1] = programSpace(ld)
        v[2] = 0
        return 2
    elseif key === :garbage_collection          # collections, gained, ms, after the last
        stats = ld.gc.stats                     # G1-GC G1-1
        last = last_gc_stats(stats)
        v[1] = stats.totals.collections
        v[2] = stats.totals.trail_gained + stats.totals.global_gained
        v[3] = trunc(Int64, stats.totals.time * 1000.0)
        v[4] = last.trail_after + last.global_after
        return 4
    elseif key === :stack_shifts                # global shifts, local shifts, ms
        v[1] = ld.shift_status.global_shifts    # G1-GC G1-1
        v[2] = ld.shift_status.local_shifts
        v[3] = trunc(Int64, ld.shift_status.time * 1000.0)
        return 3
    elseif key === :atoms
        v[1] = @atomic ld.atoms.statistics_atoms          # GD->statistics.atoms
        v[2] = @atomic ld.atoms.atom_string_space         # GD->statistics.atom_string_space
        v[3] = 0
        return 3
    elseif key === :atom_garbage_collection
        v[1] = ld.atoms.gc                      # GD->atoms.gc
        v[2] = @atomic ld.atoms.atom_string_space_freed   # GD->statistics.atom_string_space_freed
        v[3] = trunc(Int64, ld.atoms.gc_time * 1000.0)
        return 3
    elseif key === :clause_garbage_collection   # GD->clauses.cgc_count, cgc_reclaimed, cgc_time (MISC3)
        gd = _query_gd(ld)
        v[1] = gd.clauses_cgc_count
        v[2] = gd.clauses_cgc_reclaimed
        v[3] = trunc(Int64, gd.clauses_cgc_time * 1000.0)
        return 3
    end
    return -1                                   # unknown key
end

# PORT: pl-prims.c swi_statistics
# DIVERGES: the key is its Symbol; the number is written to `v` and the result is 1, or -1 for an unknown key
# (upstream's `succeed` and -1). `c_stack` is `CStackSize(ld).size` (the OS thread's, see src/os/pl-cstack.jl), `atom_space`
# is `atom_space(ld.atoms)` (the C layout's byte count over this table's atoms, MEMORY-DIVERGES, see src/pl-atom.jl: not
# swipl's number) and `functor_space` is `functor_space` of the functor table, `threads`, `threads_created` and `threads_peak`
# are upstream's O_PLMT counters (1, 1 and 0 before a thread is made), `engines` and `engines_created` the engine counters (S02-ENG: the
# thread state's `engines_created` less `engines_finished`, and `engines_created`),
# `indexes_destroyed` counts a replaced index when it stops lingering, as upstream; `warnings` and
# `errors` are upstream's, the database's `statistics_warnings` and `statistics_errors`; `table_space_used` is the size of `ld.tabling.node_pool` (0 without one, since TAB1 TB0: the pool is charged by
# the trie nodes, TR1), `shared_table_space_used` that of `gd.tabling_node_pool`; `erased_clauses` and `erased_clause_space`
# are `_statistics_erased` (upstream's `GD->clauses.erased` and `erased_size`, the
# space counted as `sizeof_predicate` counts a clause, not upstream's bytes); the garbage collector and stack shift counters are the
# local data's, those of the atom and clause collectors the database's. `stack` is `_stack_space`, `cputime` and `self_cputime` are
# `LD->statistics.user_cputime` as `statistics/2` last set it, `cputime` with the joined children's (`child_cputime`).
"""
    swi_statistics(ld, key, v) -> Int

The C-Prolog/SWI-Prolog form of the statistics `key`: one number, written to `v`; 1, or -1 for a key it does
not know (pl-prims.c).
"""
function swi_statistics(ld::PL_local_data{T}, key::Symbol, v::number)::Int where {T}
    v.type = V_INTEGER                          # most of them
    st = ld.statistics
    if key === :self_cputime                    # time
        v.type = V_FLOAT
        v.f = st.user_cputime
    elseif key === :cputime
        v.type = V_FLOAT
        v.f = st.user_cputime + ld.child_cputime    # + SUBTHREAD_TIME()
    elseif key === :process_cputime
        v.type = V_FLOAT
        v.f = _query_gd(ld).statistics_user_cputime     # GD->statistics.user_cputime
    elseif key === :self_inferences || key === :inferences     # inferences
        v.i = st.inferences                     # self_inferences; inferences adds SUBTHREAD_INFERENCES()
        key === :inferences && (v.i += ld.child_inferences)
    elseif key === :stack
        v.i = _stack_space(ld)                  # GD->statistics.stack_space
    elseif key === :stack_limit
        v.i = _stack_limit_bytes(ld)
    elseif key === :local                       # local stack
        v.i = _size_stack(ld, :local)
    elseif key === :localused
        v.i = _used_stack(ld, :local)
    elseif key === :trail                       # trail
        v.i = _size_stack(ld, :trail)
    elseif key === :trailused
        v.i = _used_stack(ld, :trail)
    elseif key === :global                      # global
        v.i = _size_stack(ld, :global)
    elseif key === :globalused
        v.i = _used_stack(ld, :global)
    elseif key === :c_stack                     # c_stack
        v.i = Int64(CStackSize(ld).size)        # cinfo ? cinfo->size : 0 (never NULL here)
    elseif key === :atoms                       # atoms
        v.i = @atomic ld.atoms.statistics_atoms
    elseif key === :atom_space
        v.i = atom_space(ld.atoms)              # the C layout's byte count over the table (CLAATOM)
    elseif key === :functors                    # functors
        v.i = ld.functors.statistics_functors
    elseif key === :functor_space
        v.i = functor_space(ld.functors)
    elseif key === :predicates                  # GD->statistics.predicates
        v.i = @atomic _query_gd(ld).modules.gc_sync.statistics_predicates
    elseif key === :clauses                     # GD->statistics.clauses
        v.i = _query_gd(ld).statistics_clauses
    elseif key === :codes                       # GD->statistics.codes
        v.i = _query_gd(ld).statistics_codes
    elseif key === :modules
        v.i = _statistics_modules(_query_gd(ld))    # GD->statistics.modules (the table keeps the places of collected modules)
    elseif key === :epoch
        v.type = V_FLOAT
        v.f = st.start_time
    elseif key === :process_epoch               # PL_local_data.statistics.start_time: the main thread's
        v.type = V_FLOAT
        info = _query_gd(ld).thread.infos[1]
        main = info === nothing ? nothing : info.thread_data    # not set before a thread is made: `ld` is the main thread's
        v.f = if main === nothing
            st.start_time
        else
            (main::PL_local_data{T}).statistics.start_time
        end
    elseif key === :gctime                      # LD->gc.stats.totals.time (G1-GC G1-1)
        v.type = V_FLOAT
        v.f = ld.gc.stats.totals.time
    elseif key === :shift_time                  # LD->shift_status.time
        v.type = V_FLOAT
        v.f = ld.shift_status.time
    elseif key === :agc                         # GD->atoms.gc (S13G1A)
        v.i = ld.atoms.gc
    elseif key === :agc_gained                  # GD->atoms.collected
        v.i = ld.atoms.collected
    elseif key === :agc_time                    # GD->atoms.gc_time
        v.type = V_FLOAT
        v.f = ld.atoms.gc_time
    elseif key === :thread_cputime              # GD->statistics.thread_cputime
        v.type = V_FLOAT
        v.f = _query_gd(ld).statistics_thread_cputime
    elseif key === :cgc_time                    # GD->clauses.cgc_time (MISC3)
        v.type = V_FLOAT
        v.f = _query_gd(ld).clauses_cgc_time
    elseif key === :cgc                         # GD->clauses.cgc_count (MISC3)
        v.i = _query_gd(ld).clauses_cgc_count
    elseif key === :cgc_gained                  # GD->clauses.cgc_reclaimed (MISC3)
        v.i = _query_gd(ld).clauses_cgc_reclaimed
    elseif key === :collections                 # LD->gc.stats.totals.collections
        v.i = ld.gc.stats.totals.collections
    elseif key === :minor_collections           # LD->gc.stats.totals.minor_collections (V10.1.21)
        v.i = ld.gc.stats.totals.minor_collections
    elseif key === :collected                   # trail_gained + global_gained
        v.i = ld.gc.stats.totals.trail_gained + ld.gc.stats.totals.global_gained
    elseif key === :global_shifts               # LD->shift_status.*
        v.i = ld.shift_status.global_shifts
    elseif key === :local_shifts
        v.i = ld.shift_status.local_shifts
    elseif key === :trail_shifts
        v.i = ld.shift_status.trail_shifts
    elseif key === :shared_table_space_used     # GD->tabling.node_pool->size, 0 without a pool
        pool = @atomic :acquire _query_gd(ld).tabling_node_pool
        v.i = pool === nothing ? 0 : pool.size
    elseif key === :indexes_created             # GD->statistics.indexes.created
        v.i = @atomic _query_gd(ld).statistics_indexes_created
    elseif key === :indexes_destroyed           # GD->statistics.indexes.destroyed
        v.i = @atomic _query_gd(ld).statistics_indexes_destroyed
    elseif key === :engines                     # GD->statistics.engines_created - engines_finished (pl-prims.c:6246)
        ts = _query_gd(ld).thread
        v.i = (@atomic ts.engines_created) - (@atomic ts.engines_finished)
    elseif key === :engines_created             # GD->statistics.engines_created (pl-prims.c:6252)
        v.i = @atomic _query_gd(ld).thread.engines_created
    elseif key === :table_space_used            # LD->tabling.node_pool->size, 0 without a pool (pl-prims.c:6260; TAB1 TB0)
        pool = ld.tabling.node_pool
        v.i = pool === nothing ? 0 : pool.size
    elseif key === :erased_clauses              # GD->clauses.erased
        v.i = _statistics_erased(_query_gd(ld))[1]
    elseif key === :erased_clause_space         # GD->clauses.erased_size
        v.i = _statistics_erased(_query_gd(ld))[2]
    elseif key === :warnings                    # GD->statistics.warnings (pl-prims.c:6283-6284)
        v.i = @atomic _query_gd(ld).statistics_warnings
    elseif key === :errors                      # GD->statistics.errors (pl-prims.c:6285-6286)
        v.i = @atomic _query_gd(ld).statistics_errors
    elseif key === :heapused                    # heap usage
        v.i = programSpace(ld)
    elseif key === :threads                     # #ifdef O_PLMT (pl-prims.c:6241-6245): engines are not threads
        gd = _query_gd(ld)
        v.i =
            gd.statistics_threads_created - (@atomic gd.thread.engines_created) -
            gd.statistics_threads_finished + (@atomic gd.thread.engines_finished)
    elseif key === :threads_created             # pl-prims.c:6249-6251
        gd = _query_gd(ld)
        v.i = gd.statistics_threads_created - (@atomic gd.thread.engines_created)
    elseif key === :threads_peak                # GD->thread.peak_id (pl-prims.c:6257-6258)
        v.i = _query_gd(ld).thread.peak_id
    else
        return -1                               # unknown key
    end
    return 1                                    # succeed
end

# PORT: pl-prims.c pl_statistics_ld
# DIVERGES: the local data is the one argument (`PASS_AS_LD(ld)`): the statistics are those of the calling thread. The key's atom
# is read as its text, a Symbol. The method below is upstream's with a third thread's data (thread_statistics/3).
"`statistics/2` for the local data `ld`: unify the value of the key `k` with `value` (pl-prims.c)."
function pl_statistics_ld(ld::PL_local_data{T}, k::term_t, value::term_t)::Bool where {T}
    return pl_statistics_ld(ld, ld, k, value)
end

# PORT: pl-prims.c pl_statistics_ld
# DIVERGES: upstream's `pl_statistics_ld(k, value, ld)` reads the terms through the calling thread's `LD` and the statistics from `ld`
# (thread_statistics/3, pl-thread.c); the two local data are the arguments `ld` (the caller's: the term references, the error) and `sld`
# (the statistics' source). The source is read while another task may be running on it: a THREAD DIVERGES, the values are those of the
# moment (upstream reads the same plain members under L_THREAD only, which does not stop the thread either); a collection moving
# its stacks gives a stack size of before or after, as upstream's.
"`statistics/2` of the thread whose local data is `sld`, the terms of `ld`: unify the value of the key `k` with `value` (pl-prims.c)."
function pl_statistics_ld(
    ld::PL_local_data{T}, sld::PL_local_data{T}, k::term_t, value::term_t
)::Bool where {T}
    a = PL_get_atom_ex(ld, k)
    a === nothing && return false
    key = is_blob(a) ? Symbol("") : _sym_of_text(sym_text(a))   # a blob is no key: it has no text

    if !PL_is_list(ld, value)
        result = number()
        if swi_statistics(sld, key, result) == 1
            return PL_unify_number(ld, value, result)
        end
    end

    v = zeros(Int64, 4)
    rc = qp_statistics(sld, key, v)
    if rc >= 0
        tail = PL_copy_term_ref(ld, value)
        head = PL_new_term_ref(ld)
        p = 1
        while rc > 0                            # for(p = v; rc-- > 0; p++)
            rc -= 1
            PL_unify_list(ld, tail, head, tail) || return PL_unify_nil(ld, tail)
            PL_unify_int64(ld, head, v[p]) || return false
            p += 1
        end
        return PL_unify_nil(ld, tail)
    end

    return PL_error(ld, "statistics", 2, "", ERR_DOMAIN, mk_sym(T, :statistics_key), k)
end

# PORT: pl-prims.c statistics as pl_statistics2_va
# (PRED_IMPL("statistics", 2, statistics, 0))
# DIVERGES: `ThreadCPUTime`/`CpuTime` are the clocks of src/os/pl-os.jl and src/pl-thread.jl.
"`statistics(+Key, -Value)`: the runtime statistic `Key`; a list `Value` asks for the Quintus form (pl-prims.c)."
function pl_statistics2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    a = PL_get_atom(ld, A1)
    if a !== nothing
        k = _sym_of_text(_atom_name(a))
        st = ld.statistics
        k === :process_cputime &&
            (_query_gd(ld).statistics_user_cputime = CpuTime(ld, CPU_USER))
        if k === :cputime || k === :runtime
            st.user_cputime = ThreadCPUTime(CPU_USER)
        elseif k === :system_time
            st.system_cputime = ThreadCPUTime(CPU_SYSTEM)
        end
    end

    return pl_statistics_ld(ld, A1, A2) ? FTRUE : FFALSE
end

# ── setarg/3, nb_setarg/3, nb_linkarg/3 (pl-prims.c:2790-2923) ──────────────────────────────────
# The argument cell of a compound is assigned in place: `setarg/3` TRAILS the old value (`TrailAssignment!`) so
# backtracking restores it; `nb_setarg/3` does not, and so duplicates a compound value (`duplicate_term`, the old
# argument's compound kept shared) and freezes the global stack, so no undo frees what the cell now holds;
# `nb_linkarg/3` links the value as it is. A location is `_deref_loc`'s (a global position, `-i` for slot `i`).

# PORT: pl-prims.h SETARG_BACKTRACKABLE
"`setarg` flag: trail the assignment (pl-prims.h `SETARG_BACKTRACKABLE`)."
const SETARG_BACKTRACKABLE = UInt32(0x1)
# PORT: pl-prims.h SETARG_LINK
"`setarg` flag: link the value without duplicating it (pl-prims.h `SETARG_LINK`)."
const SETARG_LINK = UInt32(0x2)

# PORT: pl-prims.c unify_vp
# DIVERGES: `vp` is a global position and `val` a location; a value-table word is stored as `_value_word!`
# makes it (a slot's side value its own entry, f3-1), where upstream copies the word `*val`. A variable in a slot lies
# above `vp` (`_loc_before`, S13LV3): it is bound to `vp`, trailed as a binding is.
# SYNC: 11.1.3 9b471be31
"Assign the term at location `val` to the global cell `vp` as a unification would; only a binding of `val` is trailed (pl-prims.c)."
function unify_vp(ld::PL_local_data{T}, vp::Int, val::Int)::Nothing where {T}
    k, w, v = _deref_loc(ld, val)                           # deRef(val)
    if k == DU_CELL                                         # if ( isVar(*val) )
        if _loc_before(v, vp)                               # if ( val < vp )
            ld.gstack[vp] = makeRefG(v)                     # *vp = makeRefG(val)
        elseif _loc_before(vp, v)                           # else if ( vp < val )
            ld.gstack[vp] = word(0)                         # setVar(*vp)
            _bind_const!(ld, v, makeRefG(vp))               # Trail(val, makeRefG(vp))
        else
            ld.gstack[vp] = word(0)                         # setVar(*vp)
        end
    elseif k == DU_ATTVAR                                   # else if ( isAttVar(*val) )
        ld.gstack[vp] = makeRefG(v)                         # *vp = makeRefG(val)
    else
        ld.gstack[vp] = _value_word!(ld, w)                 # *vp = *val
    end
    return nothing
end

# PORT: pl-prims.c may_share_in_duplicate
# DIVERGES: the global position `p` of the cell; the new reference holds the compound's word.
"A new term reference holding the compound the cell at global position `p` holds, or 0 (pl-prims.c)."
function may_share_in_duplicate(ld::PL_local_data{T}, p::Int)::term_t where {T}
    k, w, _ = _deref_loc(ld, p)                             # deRef(p)
    if k == DU_WORD && _is_gcompound(w)                     # if ( isTerm(*p) )
        share = PL_new_term_ref(ld)
        ld.slots[share + 1] = w                             # *valTermRef(share) = *p
        return share
    end
    return 0
end

# PORT: pl-prims.c setarg
# SYNC: 10.1.21 25ebf765d
# DIVERGES: after the collection `ensureGlobalSpace(.., ALLOW_GC)` may run (G1-B) `apos` is re-derived from `term`, as upstream's (pl-prims.c:2859-2861); `TrailAssignment!` saves the old value in one global cell (`ensureGlobalSpace(1)`).
# The global stack is frozen AFTER the value is assigned, not before: assigning a side value allocates its
# entry, which the frozen region must hold too. `storage(*v) == STG_GLOBAL` is: a compound, an attributed
# variable, a value-table word or a side word.
"Set argument `argn` (from 1) of the compound in term reference `term` to `value`, as `flags` say (pl-prims.c)."
function setarg(
    ld::PL_local_data{T}, argn::Int, term::term_t, value::term_t, flags::UInt32
)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(term + 1))                   # a = valTermRef(term); deRef(a)
    if !(k == DU_WORD && _is_gcompound(w))                  # if ( !isTerm(*a) )
        return PL_error(ld, ERR_TYPE, mk_sym(T, :compound), term)
    end
    arity = arityFunctor(ld.functors, ld.gstack[valPtr(w)])  # arity = arityTerm(*a)

    (argn == 0 || argn > arity) && return false

    apos = valPtr(w) + argn                                 # a = argTermP(*a, argn-1)
    freeze = false
    if (flags & SETARG_BACKTRACKABLE) != 0
        ka, _, _ = _deref_loc(ld, apos)                     # deRef2(a, a2)
        if ka == DU_CELL                                    # if ( isVar(*a2) )
            return unify_ptrs_cells(ld, -(value + 1), apos, ALLOW_GC | ALLOW_SHIFT)
        end
        ensureGlobalSpace(ld, 1, ALLOW_GC, :setarg) || return false   # G1-GC safe point: setarg
        _, w, _ = _deref_loc(ld, -(term + 1))               # a = valTermRef(term); deRef(a): re-derived, a collection may have moved it
        apos = valPtr(w) + argn                             # a = argTermP(*a, argn-1)
        TrailAssignment!(ld, apos)
    else
        kv, wv, _ = _deref_loc(ld, -(value + 1))            # v = valTermRef(value); deRef(v)
        if kv == DU_WORD && _is_gcompound(wv) || kv == DU_ATTVAR ||
            (kv == DU_VALUE && (_is_vword(wv) || _is_side_word(wv)))   # if ( storage(*v) == STG_GLOBAL )
            if kv == DU_WORD && (flags & SETARG_LINK) == 0  # if ( isTerm(*v) && !(flags & SETARG_LINK) )
                copy = PL_new_term_ref(ld)
                keep = may_share_in_duplicate(ld, apos)
                nshare = keep != 0 ? 1 : 0
                duplicate_term(ld, value, copy, nshare, keep) || return false
                value = copy
            end
            freeze = true                                   # freezeGlobal(), below
        end
        _, w, _ = _deref_loc(ld, -(term + 1))               # a = valTermRef(term); deRef(a): `duplicate_term` may have collected
        apos = valPtr(w) + argn                             # a = argTermP(*a, argn-1)
    end
    # this is unify(), but the assignment must *not* be trailed
    if (flags & SETARG_BACKTRACKABLE) == 0 && apos <= ld.gen_bar    # a < LD->gen_bar (V10.1.21)
        gen_remember(ld, apos)
    end
    unify_vp(ld, apos, -(value + 1))
    freeze && freezeGlobal!(ld)
    return true
end

# PORT: pl-prims.c setarg_t
"`setarg` with the argument number in term reference `arg` (pl-prims.c)."
function setarg_t(
    ld::PL_local_data{T}, arg::term_t, term::term_t, value::term_t, flags::UInt32
)::Bool where {T}
    argn = PL_get_size_ex(ld, arg)
    (argn === nothing || argn == 0) && return false         # if ( !PL_get_size_ex(arg, &argn) || argn == 0 )
    return setarg(ld, argn, term, value, flags)
end

# PORT: pl-prims.c setarg as pl_setarg3_va
# (PRED_IMPL("setarg", 3, setarg, 0))
"`setarg(+Arg, +Term, +Value)`: destructively assign argument `Arg` of `Term`; undone on backtracking."
function pl_setarg3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return setarg_t(ld, A1, A2, A3, SETARG_BACKTRACKABLE) ? FTRUE : FFALSE
end

# PORT: pl-prims.c nb_setarg as pl_nb_setarg3_va
# (PRED_IMPL("nb_setarg", 3, nb_setarg, 0))
"`nb_setarg(+Arg, +Term, +Value)`: destructively assign a duplicate of `Value`; NOT undone on backtracking."
function pl_nb_setarg3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return setarg_t(ld, A1, A2, A3, UInt32(0)) ? FTRUE : FFALSE
end

# PORT: pl-prims.c nb_linkarg as pl_nb_linkarg3_va
# (PRED_IMPL("nb_linkarg", 3, nb_linkarg, 0))
"`nb_linkarg(+Arg, +Term, +Value)`: as `nb_setarg/3` without duplicating `Value`."
function pl_nb_linkarg3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return setarg_t(ld, A1, A2, A3, SETARG_LINK) ? FTRUE : FFALSE
end

# ── '$cmd_option_val'/2, '$cmd_option_set'/2 (pl-prims.c "OPTIONS"): the command-line options, `GD->options`, to Prolog ───
# The types of an option entry (pl-prims.c:6350-6353).
const CMDOPT_BOOL = 0
const CMDOPT_SIZE_T = 1
const CMDOPT_STRING = 2
const CMDOPT_LIST = 3

# PORT: pl-prims.c optdefs as OPTDEFS
# (swipl-devel cbf4e189, src/pl-prims.c:6358-6377; CMDOPT_* :6350-6353)
# DIVERGES: an entry is `(name, type, field)`, `field` the symbol of the `pl_options_t` member (`:home` is `gd.defaults_home`,
# `GD->defaults.home`), where upstream's is the member's address.
const OPTDEFS = (
    ("stack_limit", CMDOPT_SIZE_T, :stackLimit),
    ("goals", CMDOPT_LIST, :goals),
    ("toplevel", CMDOPT_STRING, :topLevel),
    ("init_file", CMDOPT_STRING, :initFile),
    ("system_init_file", CMDOPT_STRING, :systemInitFile),
    ("script_file", CMDOPT_LIST, :scriptFiles),
    ("config", CMDOPT_STRING, :config),
    ("compileout", CMDOPT_STRING, :compileOut),
    ("class", CMDOPT_STRING, :saveclass),
    ("search_paths", CMDOPT_LIST, :search_paths),
    ("defines", CMDOPT_LIST, :defines),
    ("pldoc_server", CMDOPT_STRING, :pldoc_server),
    ("nosignals", CMDOPT_BOOL, :nosignals),
    (Sys.iswindows() ? (("win_app", CMDOPT_BOOL, :win_app),) : ())...,     # #ifdef __WINDOWS__
    ("home", CMDOPT_STRING, :home)
)

# The member `field` of the options (`:home`: the home directory of `GD->defaults`).
_optdef_get(gd::PL_global_data, field::Symbol) =
    field === :home ? gd.defaults_home : getfield(gd.options, field)

# PORT: pl-prims.c cmd_option_val as pl_cmd_option_val2_va
# (PRED_IMPL("$cmd_option_val", 2, cmd_option_val, 0), pl-prims.c:6394-6444 at the pin)
# DIVERGES: the option text is a `String` holding the bytes (`PL_unify_chars(PL_ATOM|REP_FN)` reads them).
"""
    '\$cmd_option_val'(+Key, -Value)

The value of the command-line option `Key` (an atom): a Boolean, an integer (`stack_limit`), an atom (failing where the option
is unset) or a list of atoms; any other key raises `existence_error(cmd_option, Key)` (pl-prims.c).
"""
function pl_cmd_option_val2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    key = PL__t0
    val = PL__t0 + 1
    k = _atom_cstring(ld, key)
    if k !== nothing                                 # PL_get_atom_chars(key, &k)
        gd = _query_gd(ld)
        for (name, type, field) in OPTDEFS
            k == name || continue
            v = _optdef_get(gd, field)
            if type == CMDOPT_BOOL
                return PL_unify_bool(ld, val, v::Bool) ? FTRUE : FFALSE
            elseif type == CMDOPT_SIZE_T
                return PL_unify_int64(ld, val, v::Int) ? FTRUE : FFALSE
            elseif type == CMDOPT_STRING
                v === nothing && return FFALSE          # if ( *sp ) ... return false
                return if PL_unify_chars(
                    ld, val, PL_ATOM | Int(REP_FN), -1, codeunits(v::String)
                )
                    FTRUE
                else
                    FFALSE
                end
            else                                        # CMDOPT_LIST
                tail = PL_copy_term_ref(ld, val)
                head = PL_new_term_ref(ld)
                for item in v::Vector{String}
                    (
                        PL_unify_list(ld, tail, head, tail) &&
                        PL_unify_chars(
                            ld, head, PL_ATOM | Int(REP_FN), -1, codeunits(item)
                        )
                    ) || return FFALSE
                end
                return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
            end
        end
    end
    return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :cmd_option), key) ? FTRUE : FFALSE
end

# PORT: pl-prims.c set_pl_option
# (swipl-devel cbf4e189, src/pl-prims.c:6463-6513)
# DIVERGES: the databases are arguments; a BOOL option whose value is neither `true` nor `false` is upstream's `assert(0)`: an
# `AssertionError` here. `*val = (size_t)n.value.i` takes only a `V_INTEGER` (see `memarea_limit`).
"Set the command-line option `name` to `value` (pl-prims.c): `true`, or `false` for an unknown option or a bad size."
function set_pl_option(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::AbstractString, value::AbstractString
)::Bool where {T}
    name == "goal" && (name = "goals")                  # HACK
    for (oname, type, field) in OPTDEFS
        name == oname || continue
        if type == CMDOPT_BOOL
            if value == "true"
                setfield!(gd.options, field, true)
            elseif value == "false"
                setfield!(gd.options, field, false)
            else
                throw(AssertionError("set_pl_option: a Boolean option takes true or false"))
            end
            return true
        elseif type == CMDOPT_SIZE_T
            b = UInt8[codeunits(value); 0x00]
            n = number()
            rc, q = str_number(ld, b, 1, n, UInt32(0))
            if rc == NUM_OK && b[q] == 0x00 && n.type === V_INTEGER
                gd.options.stackLimit = n.i
                return true
            end
            return false
        elseif type == CMDOPT_STRING
            if field === :home
                gd.defaults_home = String(value)
            else
                setfield!(gd.options, field, String(value))
            end
            return true
        else                                            # CMDOPT_LIST
            push!(getfield(gd.options, field)::Vector{String}, String(value))
            return true
        end
    end
    return false
end

# PORT: pl-prims.c $cmd_option_set as pl_cmd_option_set2_va
# (PRED_IMPL("$cmd_option_set", 2, cmd_option_set, 0), pl-prims.c:6448-6460 at the pin)
"""
    '\$cmd_option_set'(+Key, +Value)

Set the command-line option `Key` to the text of `Value` (pl-prims.c); no boot file calls it.
"""
function pl_cmd_option_set2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    key = PL_get_chars(ld, PL__t0, CVT_ALL | CVT_EXCEPTION | REP_FN)
    key === nothing && return FFALSE
    val = PL_get_chars(ld, PL__t0 + 1, CVT_ALL | CVT_EXCEPTION | REP_FN)
    val === nothing && return FFALSE
    k = String(copy(key))
    v = String(copy(val))
    return set_pl_option(_query_gd(ld), ld, k, v) ? FTRUE : FFALSE
end

# ── '$style_check'/2 (pl-prims.c "STYLE CHECK"): what boot/syspred.pl's style_check/1 reads and writes ───
# PORT: pl-prims.c style_check as pl_style_check2_va
# (PRED_IMPL("$style_check", 2, style_check, 0), pl-prims.c:6523-6537 at the pin)
# DIVERGES: `debugstatus.styleCheck` is the local data's `debugstatus_styleCheck` (src/pl-global.jl:
# the field the reader, the compiler and the clause-adding code read). `PL_get_integer` is the C `int` of
# pl-fli.c (a value out of `int`'s range, or no integer, fails; no error is raised).
"""
    '\$style_check'(-Old, +New)

Unify `Old` with the style-check bit set, then set it to the integer `New` (pl-prims.c). Fails, leaving the set as it
was, when `Old` does not unify or `New` is not an `int`.
"""
function pl_style_check2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    old = PL__t0
    new = PL__t0 + 1

    if PL_unify_integer(ld, old, ld.debugstatus_styleCheck)
        n = PL_get_integer(ld, new)
        if n !== nothing
            ld.debugstatus_styleCheck = n
            return FTRUE
        end
    end
    return FFALSE
end

# ── call_with_depth_limit/3 and call_with_inference_limit/3 (pl-prims.c, P3): `$depth_limit*`, `$inference_limit*` ─────────
# The wrappers are boot/init.pl's; the limits are `LD->depth_info` and `LD->inference_limit`, read by `depart_alerted`
# (src/pl-wam.jl). `LD->alerted` carries `ALERT_DEPTHLIMIT` and `ALERT_INFERENCELIMIT` while a limit is set (`updateAlerted`).

# PORT: pl-prims.c unify_det
# DIVERGES: the choice chain is walked on records (`ld.choices`, `ld.frames` indexes), `environment_frame->parent` being
# the frame of the clause that called this built-in. Returns the foreign code: `PL_retry(1)` is upstream's `ForeignRedoInt(1)`.
"Unify `t` with `!` when the caller left no choice point (but a catch or a debug one), else with `true` and leave a retry (pl-prims.c)."
function unify_det(ld::PL_local_data{T}, t::term_t)::foreign_t where {T}
    chi = ld.BFR                                            # for(ch=LD->choicepoints; ch; ch = ch->parent)
    while chi != 0
        ch = ld.choices[chi]
        if ch.frame == ld.environment_frame                 #   if ( ch->frame == environment_frame ) continue (I_FOPENNDET)
            chi = ch.parent
            continue
        end
        if ch.type == CHP_CATCH || ch.type == CHP_DEBUG     #   switch(ch->type) { case CHP_CATCH: case CHP_DEBUG: continue;
            chi = ch.parent
            continue
        end
        break                                               #   default: break; } break;
    end

    if chi != 0 && ld.choices[chi].frame == ld.frames[ld.environment_frame].parent
        return PL_unify_atom(ld, t, mk_sym(T, Symbol("!"))) ? FTRUE : FFALSE    # ATOM_cut
    else
        if PL_unify_atom(ld, t, mk_sym(T, Symbol("true")))
            return PL_retry(1)                              # ForeignRedoInt(1)
        end
        return FFALSE
    end
end

# PORT: pl-prims.c unify_depth_LD as unify_depth
"Unify `t` with a depth: `inf` for `DEPTH_NO_LIMIT`, else the integer (pl-prims.c)."
function unify_depth(ld::PL_local_data{T}, t::term_t, depth::UInt)::Bool where {T}
    depth == DEPTH_NO_LIMIT && return PL_unify_atom(ld, t, mk_sym(T, :inf))
    return PL_unify_uint64(ld, t, depth)
end

# PORT: pl-prims.c get_depth_LD as get_depth
# DIVERGES: returns the depth, or `nothing` with the error raised.
"The depth `t` holds: `inf` is `DEPTH_NO_LIMIT`, else a non-negative integer; `nothing` after an error (pl-prims.c)."
function get_depth(ld::PL_local_data{T}, t::term_t)::Union{Nothing, UInt} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing && sym_key(a) == sym_key(mk_sym(T, :inf))
        return DEPTH_NO_LIMIT
    end
    return PL_get_size_ex(ld, t, UInt64)
end

# PORT: pl-prims.c $depth_limit as pl_depth_limit3_va
# (PRED_IMPL("$depth_limit", 3, pl_depth_limit, 0), pl-prims.c:5676-5700 at the pin)
"""
    '\$depth_limit'(+Limit, -OldLimit, -DepthReached)

Install a depth limit `Limit` levels below the caller and unify the old limit and the depth reached with `OldLimit` and
`DepthReached` (pl-prims.c). `representation_error(depth_limit)` where the sum overflows.
"""
function pl_depth_limit3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    clevel = UInt(levelFrame(ld.frames[ld.environment_frame])) - UInt(1)   # levelFrame(environment_frame) - 1

    levels = PL_get_size_ex(ld, A1, UInt64)
    levels === nothing && return FFALSE
    if unify_depth(ld, A2, ld.depth_info_limit) &&
        unify_depth(ld, A3, ld.depth_info_reached)
        newlimit = clevel + levels + UInt(1)                # 1 for the catch/3; the sum wraps, 2^64-1 is a limit of `clevel`
        if newlimit < clevel
            return if PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :depth_limit))
                FTRUE
            else
                FFALSE
            end
        end
        ld.depth_info_limit = newlimit
        ld.depth_info_reached = clevel
        updateAlerted(ld)
        return FTRUE
    end
    return FFALSE
end

# PORT: pl-prims.c $depth_limit_true as pl_depth_limit_true5_va
# (PRED_IMPL("$depth_limit_true", 5, pl_depth_limit_true, PL_FA_NONDETERMINISTIC), pl-prims.c:5702-5754 at the pin)
# DIVERGES: `unify_det` is the function above (the foreign code is returned as is). `FRG_RESUME` is `assert(0)` upstream and
# a failure here (the kernel's foreign control has no resume).
"""
    '\$depth_limit_true'(+Limit, +OldLimit, +OldReached, -Result, -Cut)

The goal succeeded: restore the old limits, unify `Result` with the depth used and `Cut` with `!` (deterministic) or `true`;
on redo install the limit again and fail into the goal (pl-prims.c).
"""
function pl_depth_limit_true5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    limit, olimit, oreached, res, cut = PL__t0,
    PL__t0 + 1, PL__t0 + 2, PL__t0 + 3,
    PL__t0 + 4
    ctl = PL_foreign_control(PL__ctx)

    if ctl == FRG_FIRST_CALL
        l = get_depth(ld, limit)
        l === nothing && return FFALSE
        ol = get_depth(ld, olimit)
        ol === nothing && return FFALSE
        or = get_depth(ld, oreached)
        or === nothing && return FFALSE

        clevel = Int(levelFrame(ld.frames[ld.environment_frame])) - 1
        used = reinterpret(Int, ld.depth_info_reached) - clevel - 1    # intptr_t used = LD->depth_info.reached - clevel - 1

        ld.depth_info_limit = ol
        ld.depth_info_reached = or
        updateAlerted(ld)

        used < 1 && (used = 1)
        PL_unify_integer(ld, res, used) || return FFALSE
        return unify_det(ld, cut)
    elseif ctl == FRG_REDO
        levels = get_depth(ld, limit)
        levels === nothing && return FFALSE
        clevel = UInt(levelFrame(ld.frames[ld.environment_frame])) - UInt(1)
        ld.depth_info_limit = clevel + levels + UInt(1)     # 1 for catch/3
        ld.depth_info_reached = clevel
        updateAlerted(ld)
        return FFALSE                                       # backtrack to goal
    elseif ctl == FRG_CUTTED
        return FTRUE
    end
    return FFALSE
end

# PORT: pl-prims.c depth_limit_false as pl_depth_limit_false3_va
# (PRED_IMPL("$depth_limit_false", 3, depth_limit_false, 0), pl-prims.c:5757-5775 at the pin)
"""
    '\$depth_limit_false'(+OldLimit, +OldReached, -Result)

The goal failed: restore the old limits; `Result` is `depth_limit_exceeded` when the limit was passed, else the call fails (pl-prims.c).
"""
function pl_depth_limit_false3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    ol = get_depth(ld, A1)
    ol === nothing && return FFALSE
    or = get_depth(ld, A2)
    or === nothing && return FFALSE

    exceeded = ld.depth_info_reached > ld.depth_info_limit
    ld.depth_info_limit = ol
    ld.depth_info_reached = or
    updateAlerted(ld)

    exceeded &&
        return PL_unify_atom(ld, A3, mk_sym(T, :depth_limit_exceeded)) ? FTRUE : FFALSE
    return FFALSE
end

# PORT: pl-prims.c depth_limit_except as pl_depth_limit_except3_va
# (PRED_IMPL("$depth_limit_except", 3, depth_limit_except, 0), pl-prims.c:5778-5794 at the pin)
"""
    '\$depth_limit_except'(+OldLimit, +OldReached, +Exception)

The goal raised: restore the old limits and raise the exception again (pl-prims.c).
"""
function pl_depth_limit_except3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    ol = get_depth(ld, A1)
    ol === nothing && return FFALSE
    or = get_depth(ld, A2)
    or === nothing && return FFALSE

    ld.depth_info_limit = ol
    ld.depth_info_reached = or
    updateAlerted(ld)
    return PL_raise_exception(ld, A3) ? FTRUE : FFALSE
end

# PORT: pl-prims.c INFERENCE_LIMIT_OVERHEAD
"The inferences the limit wrapper itself uses (pl-prims.c `INFERENCE_LIMIT_OVERHEAD`)."
const INFERENCE_LIMIT_OVERHEAD = 2

# PORT: pl-prims.c get_inference_limit
# DIVERGES: returns the limit, or `nothing` with the error raised.
"The inference limit `t` holds: `infinite` is `INFERENCE_NO_LIMIT`, any other atom a `domain_error(inference_limit, T)` (pl-prims.c)."
function get_inference_limit(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        sym_key(a) == sym_key(mk_sym(T, :infinite)) && return INFERENCE_NO_LIMIT
        PL_domain_error(ld, "inference_limit", t)
        return nothing
    end
    return PL_get_int64_ex(ld, t)
end

# PORT: pl-prims.c unify_inference_limit
"Unify `t` with an inference limit: `infinite` for `INFERENCE_NO_LIMIT`, else the integer (pl-prims.c)."
function unify_inference_limit(ld::PL_local_data{T}, t::term_t, limit::Int)::Bool where {T}
    limit == INFERENCE_NO_LIMIT && return PL_unify_atom(ld, t, mk_sym(T, :infinite))
    return PL_unify_int64(ld, t, limit)
end

# PORT: pl-prims.c pl_inference_limit as pl_inference_limit2_va
# (PRED_IMPL("$inference_limit", 2, pl_inference_limit, 0), pl-prims.c:5825-5849 at the pin)
# The sum wraps as upstream's does: `LD->statistics.inferences` is `uint64_t`, so `inferences + limit + INFERENCE_LIMIT_OVERHEAD` is an
# unsigned sum stored in an `int64_t` (`limit = infinite` = INT64_MAX gives a negative `nlimit`, which `nlimit < limit` installs). It
# is never reached because the check in `depart_alerted` (pl-wam.jl) compares unsigned, as C does.
"""
    '\$inference_limit'(+Limit, -OldLimit)

Install a limit of `Limit` more inferences (the new limit only if it is lower than the old one) and unify the old limit with `OldLimit`
(pl-prims.c). `domain_error(not_less_than_zero, Limit)` for a negative limit.
"""
function pl_inference_limit2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    limit = get_inference_limit(ld, A1)
    limit === nothing && return FFALSE
    unify_inference_limit(ld, A2, ld.inference_limit_limit) || return FFALSE

    nlimit = ld.statistics.inferences + limit + INFERENCE_LIMIT_OVERHEAD
    if limit < 0
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), A1)
        return FFALSE
    end
    if nlimit < ld.inference_limit_limit
        ld.inference_limit_limit = nlimit
    end
    updateAlerted(ld)
    return FTRUE
end

# PORT: pl-prims.c pl_inference_limit_true as pl_inference_limit_true3_va
# (PRED_IMPL("$inference_limit_true", 3, pl_inference_limit_true, PL_FA_NONDETERMINISTIC), pl-prims.c:5866-5909 at the pin)
"""
    '\$inference_limit_true'(+Limit, +OldLimit, ?Result)

First call: a bound `Result` means the limit was exceeded and is already reset, else restore the limit and make `Result` `!` or
`true`; on redo install the limit again and fail into the goal (pl-prims.c).
"""
function pl_inference_limit_true3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    ctl = PL_foreign_control(PL__ctx)

    if ctl == FRG_FIRST_CALL
        PL_is_variable(ld, A3) || return FTRUE
        olimit = get_inference_limit(ld, A2)
        olimit === nothing && return FFALSE
        ld.inference_limit_limit = olimit
        updateAlerted(ld)
        return unify_det(ld, A3)
    elseif ctl == FRG_REDO
        limit = get_inference_limit(ld, A1)
        if limit !== nothing
            ld.inference_limit_limit =
                ld.statistics.inferences + limit + INFERENCE_LIMIT_OVERHEAD
            updateAlerted(ld)
        end
        return FFALSE
    elseif ctl == FRG_CUTTED
        return FTRUE
    end
    return FFALSE
end

# PORT: pl-prims.c inference_limit_false as pl_inference_limit_false1_va
# (PRED_IMPL("$inference_limit_false", 1, inference_limit_false, 0), pl-prims.c:5912-5923 at the pin)
"`'\$inference_limit_false'(+OldLimit)`: the goal failed; restore the old limit and fail (pl-prims.c)."
function pl_inference_limit_false1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    olimit = get_inference_limit(ld, PL__t0)
    if olimit !== nothing
        ld.inference_limit_limit = olimit
        updateAlerted(ld)
    end
    return FFALSE
end

# PORT: pl-prims.c inference_limit_except as pl_inference_limit_except3_va
# (PRED_IMPL("$inference_limit_except", 3, inference_limit_except, 0), pl-prims.c:5933-5959 at the pin)
"""
    '\$inference_limit_except'(+OldLimit, +Exception, -Result)

Restore the limit; `Result` is `inference_limit_exceeded` when that was the exception, else the exception is raised again (pl-prims.c).
"""
function pl_inference_limit_except3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    olimit = get_inference_limit(ld, A1)
    olimit === nothing && return FFALSE

    ld.inference_limit_limit = olimit
    updateAlerted(ld)

    a = PL_get_atom(ld, A2)
    if a !== nothing && sym_key(a) == sym_key(mk_sym(T, :inference_limit_exceeded))
        return PL_unify_atom(ld, A3, a) ? FTRUE : FFALSE
    end
    return PL_raise_exception(ld, A2) ? FTRUE : FFALSE
end

# PORT: pl-prims.c raiseInferenceLimitException
# DIVERGES: the database and the local data are arguments. Upstream looks the six predicates up on every call (its
# `GD->inference_limit.initialized` is never set), as this does; the definitions are compared, not the procedures.
"""
    raiseInferenceLimitException(gd, ld) -> nothing

The inference limit was reached in the frame `environment_frame`: lift the limit and raise `inference_limit_exceeded`, unless the
frame is one of the limit wrapper's own predicates (the limit is then kept) or an exception is being processed (pl-prims.c).
"""
function raiseInferenceLimitException(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    def = ld.frames[ld.environment_frame].predicate
    ld.exception_processing && return nothing
    olimit = ld.inference_limit_limit                       # Do not throw here
    ld.inference_limit_limit = INFERENCE_NO_LIMIT

    sysm = MODULE_system(gd)
    for (name, arity) in (
        ("\$inference_limit_true", 3), ("\$inference_limit_false", 1),
        ("\$inference_limit_except", 3), ("\$inference_limit", 2),
        ("call_with_inference_limit", 3)
    )
        if lookupProcedure(mk_sym(T, Symbol(name)), arity, sysm).definition === def
            ld.inference_limit_limit = olimit               # --> Ignored
            return nothing
        end
    end
    if gd.procedures_catch3.definition === def
        ld.inference_limit_limit = olimit
        return nothing
    end

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        ld.exception_processing = true
        t = PL_new_term_ref(ld)
        PL_put_atom(ld, t, mk_sym(T, :inference_limit_exceeded))
        PL_raise_exception(ld, t)
        PL_close_foreign_frame(ld, fid)
    end
    return nothing
end

# PORT: pl-prims.c urgent_exception as pl_urgent_exception3_va
# (PRED_IMPL("$urgent_exception", 3, urgent_exception, 0), pl-prims.c:6574-6581 at the pin)
"`'\$urgent_exception'(+Ball1, +Ball2, -Ball)`: `Ball` is the more urgent of the two exceptions, `Ball1` where they are equally so (pl-prims.c)."
function pl_urgent_exception3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    c1 = classify_exception(ld, A1)
    c2 = classify_exception(ld, A2)
    return PL_unify(ld, A3, Int(c2) > Int(c1) ? A2 : A1) ? FTRUE : FFALSE
end

# PORT: pl-prims.c halt as pl_halt1_va
# (PRED_IMPL("halt", 1, halt, 0), pl-prims.c:5554-5574 at the pin)
# DIVERGES: `PL_abort_process` returns here (with the seam `gd.halt_exit` off, src/pl-global.jl), so the call is followed by
# upstream's own `return false` ("not reached"). A returning seam makes `PL_halt` return false (src/pl-fli.jl).
"""
    halt(+Status)

Halt the system: an integer is the exit status; the atom `abort` aborts the process; any other atom is a signal name
(`term`, `SIGTERM`), the status `128+Signal` with no cancel. Raises `unwind(halt(Status))` (pl-prims.c). Succeeds
where a hook cancelled the halt (`cancel_halt/1`).
"""
function pl_halt1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    code = PL__t0
    gd = _query_gd(ld)

    a = PL_get_atom(ld, code)
    if a !== nothing
        if sym_key(a) == sym_key(mk_sym(T, :abort))     # a == ATOM_abort
            PL_abort_process(gd, ld)
            return FFALSE                               # not reached
        end
        signum = PL_get_signum_ex(ld, code)
        signum === nothing && return FFALSE
        status = signum + 128
        status |= PL_CLEANUP_NO_CANCEL
    else
        i = PL_get_integer_ex(ld, code)
        i === nothing && return FFALSE
        status = i
    end

    return PL_halt(gd, ld, status | PL_HALT_WITH_EXCEPTION) ? FTRUE : FFALSE
end

# ── term_hash/4 ─────────────────────────────────────────────────────────────────────────────────
# ORIGINAL: the atomic cases of upstream's `termHashValue` (pl-prims.c): `TAG_INTEGER` hashes an inline integer by its value and any
# other number as the words of its indirect (`addressIndirect(term)+1`, `wsizeofInd` words). term_hash/2 hashes numbers by value since
# 7ee122f5f, term_hash/4 does not. A float's one word is its double; a term's number has no cells here, so they are made.
"Fold the atomic term `term` into the hash of term_hash/4; `nothing` for a variable (pl-prims.c `termHashValue`)."
function _term_hash4_atomic(term, hval::UInt32)::Union{Nothing, UInt32}
    kind(term) === GND || return primitiveHashValue(term, hval)
    nk = number_kind(term)
    cells = if nk === NUM_RATIONAL
        globalMPQ(rational_value(term))
    elseif nk === NUM_INTEGER
        if integer_is_int64(term)
            v = int64_value(term)
            PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT &&
                return primitiveHashValue(term, hval)  # isInlineInt(term)
            globalMPZ(BigInt(v))
        else
            globalMPZ(bigint_value(term))
        end
    else
        return primitiveHashValue(term, hval)
    end
    n = length(cells) - 2                                   # wsizeofInd(*p)
    b = UInt8[]
    for i in 1:n
        _push_le!(b, cells[i + 1], 8)
    end
    return MurmurHashAligned2(b, n * 8, hval)
end

# PORT: pl-prims.c termHashValue as termHashValue4
# DIVERGES: an explicit walk (five parallel stacks: the compound, the child index of its argument 0, its arity, its next
# argument, the depth its arguments are hashed at) instead of C recursion; a CYCLIC term never reaches it
# (`termHashValue4_cells` walks it); atomic data are those of
# `_term_hash4_atomic`, so a string with a code above 0xff hashes as UTF-8 where swipl's `getCharsString`
# reads a wide string as bytes (no value to pin).
"""
    termHashValue4(t, depth) -> Union{UInt32, Nothing}

The hash of `t` down to `depth` levels (`-1`: all of them) from `MURMUR_SEED` (pl-prims.c `termHashValue`): an atom or
a tagged integer adds what term_hash/2 does, a larger number the words of its indirect, a compound its functor name's hash plus its arity as 8 bytes and then, while
`--depth != 0`, its arguments. `nothing` when a variable is reached.
"""
function termHashValue4(t, depth::Int)::Union{Nothing, UInt32}
    T = term_type(t)
    hval = MURMUR_SEED
    terms = T[]
    offs = Int[]
    arities = Int[]
    nexts = Int[]
    depths = Int[]
    cur = t
    d = depth
    while true
        if kind(cur) === EXPR
            off, arity = _comp_shape(cur)
            name = off == 2 ? UInt64(_atom_hash(child(cur, 1))) : UInt64(0)
            hval = MurmurHashAligned2((name + UInt64(arity),), 8, hval)
            d -= 1
            if d != 0                                       # -1 keeps on going
                push!(terms, cur)
                push!(offs, off)
                push!(arities, arity)
                push!(nexts, 0)
                push!(depths, d)
            end
        else
            h = _term_hash4_atomic(cur, hval)
            h === nothing && return nothing                 # a variable: no hash
            hval = h
        end
        found = false
        while !isempty(terms)
            i = length(terms)
            if nexts[i] < arities[i]
                cur = child(terms[i], offs[i] + nexts[i])
                d = depths[i]
                nexts[i] += 1
                found = true
                break
            end
            pop!(terms)
            pop!(offs)
            pop!(arities)
            pop!(nexts)
            pop!(depths)
        end
        found || return hval
    end
end

# PORT: pl-prims.c termHashValue as termHashValue4_cells
# DIVERGES: on the cells of the term at location `loc`, for a CYCLIC term (an acyclic one takes `termHashValue4`): the
# explicit walk of `termHashValue4` with a Set of the compounds on the path where upstream's `visited()` marks their
# functor cells and `popVisited()` unmarks them. A compound on the path folds the running hash into itself (4 bytes,
# seeded by itself) and nothing else. Representation only.
"""
    termHashValue4_cells(ld, loc, depth) -> Union{UInt32, Nothing}

`termHashValue4` of the term at location `loc`, read off the cells (pl-prims.c `termHashValue`): a compound met again
below itself adds `Murmur(hval, 4, hval)` instead of being entered.
"""
function termHashValue4_cells(
    ld::PL_local_data{T}, loc::Int, depth::Int
)::Union{Nothing, UInt32} where {T}
    ex = cell_export{T}()
    hval = MURMUR_SEED
    qs = Int[]
    arities = Int[]
    nexts = Int[]
    depths = Int[]
    path = Set{Int}()
    d = depth
    da = _deref_loc(ld, loc)
    while true
        a = _export_leaf!(ld, ex, da)
        if a === nothing
            q = valPtr(da[2])
            if q in path                                    # visited(t)
                hval = MurmurHashAligned2((UInt64(hval),), 4, hval)
            else
                fd = ld.gstack[q]
                name = nameFunctor(ld.functors, fd)
                arity = arityFunctor(ld.functors, fd)
                nh = if name == ld.atom_dexpr
                    UInt64(0)
                else
                    UInt64(_atom_hash(_atom_value(ld, name)))
                end
                hval = MurmurHashAligned2((nh + UInt64(arity),), 8, hval)
                d -= 1
                if d != 0                                   # -1 keeps on going
                    push!(qs, q)
                    push!(arities, arity)
                    push!(nexts, 0)
                    push!(depths, d)
                    push!(path, q)
                end
            end
        else
            h = _term_hash4_atomic(a, hval)
            h === nothing && return nothing                 # a variable: no hash
            hval = h
        end
        found = false
        while !isempty(qs)
            i = length(qs)
            if nexts[i] < arities[i]
                da = _deref_loc(ld, qs[i] + 1 + nexts[i])
                d = depths[i]
                nexts[i] += 1
                found = true
                break
            end
            delete!(path, pop!(qs))                         # popVisited()
            pop!(arities)
            pop!(nexts)
            pop!(depths)
        end
        found || return hval
    end
end

# PORT: pl-prims.c term_hash as pl_term_hash_4_va
# (PRED_IMPL("term_hash", 4, term_hash4, 0), pl-prims.c:1616-1647 at the pin)
# DIVERGES: an acyclic argument is exported from its cells and takes the value path (`termHashValue4`), a cyclic one the
# walk on the cells (`termHashValue4_cells`), and only when the depth is not 0 (upstream reads the term only then);
# `range` is a C int, so a range above 2^31-1 is `representation_error(int(Range))`.
"""
`term_hash(+Term, +Depth, +Range, -HashKey)`: a hash of `Term` down to `Depth` levels (`-1`: all), modulo `Range`;
`HashKey` stays unbound when a variable is reached within the depth (pl-prims.c).
"""
function pl_term_hash_4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    hraw = MURMUR_SEED

    depth = PL_get_int64_ex(ld, A2)
    depth === nothing && return FFALSE
    if depth < -1
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), A2)
        return FFALSE
    end
    range = PL_get_integer_ex(ld, A3)
    range === nothing && return FFALSE
    if range < 1
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_one), A2)     # sic: the culprit is A2, as upstream's
        return FFALSE
    end

    if depth != 0
        loc = -(A1 + 1)
        h = if is_acyclic_cells(ld, loc)
            termHashValue4(export_cells(ld, cell_export{T}(), loc), depth)
        else
            termHashValue4_cells(ld, loc, depth)
        end
        h === nothing && return FTRUE                       # non-ground within the depth
        hraw = h
    end

    return PL_unify_integer(ld, A4, Int(hraw % UInt32(range))) ? FTRUE : FFALSE
end

# PORT: pl-prims.c BeginPredDefs as PL_predicates_from_prims
# DIVERGES: the entries of the predicates the kernel has ported, in upstream's order (prims:6570-6677);
# `PRED_DEF` ors in `PL_FA_VARARGS`. The others of upstream's table arrive with their ports.
"pl-prims.c's registration table (`BeginPredDefs(prims)`): the ported entries."
const PL_predicates_from_prims = (
    PL_extension("=", 2, pl_unify2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("\\=", 2, pl_not_unify2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension(
        "unify_with_occurs_check", 2, pl_unify_with_occurs_check2_va,
        PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension("subsumes_term", 2, pl_subsumes_term2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("nonvar", 1, pl_nonvar1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("var", 1, pl_var1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("integer", 1, pl_integer1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("float", 1, pl_float1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("rational", 1, pl_rational1_va, PL_FA_VARARGS),
    PL_extension("number", 1, pl_number1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension(
        "arg", 3, pl_arg3_va, PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension("atomic", 1, pl_atomic1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("atom", 1, pl_atom1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("string", 1, pl_string1_va, PL_FA_VARARGS),
    PL_extension("ground", 1, pl_ground1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("nonground", 2, pl_nonground2_va, PL_FA_VARARGS),
    PL_extension("is_address", 1, pl_is_address1_va, PL_FA_VARARGS),
    PL_extension("\$term_size", 3, pl_term_size3_va, PL_FA_VARARGS),
    PL_extension("acyclic_term", 1, pl_acyclic_term1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("cyclic_term", 1, pl_cyclic_term1_va, PL_FA_VARARGS),
    PL_extension("\$factorize_term", 3, pl_factorize_term3_va, PL_FA_VARARGS),
    PL_extension("compound", 1, pl_compound1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("callable", 1, pl_callable1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("==", 2, pl_equal2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("\\==", 2, pl_nonequal2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("same_term", 2, pl_same_term2_va, PL_FA_VARARGS),       # (L1f f1c)
    PL_extension("\$term_id", 2, pl_term_id2_va, PL_FA_VARARGS),
    PL_extension("compare", 3, pl_compare3_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("partial_compare", 3, pl_partial_compare3_va, PL_FA_VARARGS),
    PL_extension("?=", 2, pl_can_compare2_va, PL_FA_VARARGS),
    PL_extension("@<", 2, pl_std_lt2_va, PL_FA_ISO | PL_FA_VARARGS),       # (L1d step 1)
    PL_extension("@=<", 2, pl_std_leq2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("@>", 2, pl_std_gt2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("@>=", 2, pl_std_geq2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("functor", 3, pl_functor3_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("functor", 4, pl_functor4_va, PL_FA_VARARGS),
    PL_extension("=..", 2, pl_univ2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("compound_name_arity", 3, pl_compound_name_arity3_va, PL_FA_VARARGS),
    PL_extension(
        "compound_name_arguments", 3, pl_compound_name_arguments3_va, PL_FA_VARARGS
    ),
    PL_extension("\$filled_array", 4, pl_filled_array4_va, PL_FA_VARARGS),
    PL_extension("\$unbind_template", 1, pl_unbind_template1_va, PL_FA_VARARGS),
    PL_extension("numbervars", 4, pl_numbervars4_va, PL_FA_VARARGS),     # (L1d step 7a, D-0016)
    PL_extension("var_number", 2, pl_var_number2_va, PL_FA_VARARGS),
    PL_extension("term_variables", 2, pl_term_variables2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("term_variables", 3, pl_term_variables3_va, PL_FA_VARARGS),
    PL_extension("\$term_attvar_variables", 2, pl_term_attvar_variables2_va, PL_FA_VARARGS),   # (AV6)
    PL_extension("term_singletons", 2, pl_term_singletons2_va, PL_FA_VARARGS),
    PL_extension("\$term_multitons", 2, pl_term_multitons2_va, PL_FA_VARARGS),
    PL_extension("term_attvars", 2, pl_term_attvars2_va, PL_FA_VARARGS),
    PL_extension("is_most_general_term", 1, pl_is_most_general_term1_va, PL_FA_VARARGS),
    PL_extension("deterministic", 1, pl_deterministic1_va, PL_FA_VARARGS),   # (AV9)
    PL_extension("\$free_variable_set", 3, pl_free_variable_set3_va, PL_FA_VARARGS),
    PL_extension("unifiable", 3, pl_unifiable3_va, PL_FA_VARARGS),
    PL_extension("term_hash", 4, pl_term_hash_4_va, PL_FA_VARARGS),
    PL_extension("atom_length", 2, pl_atom_length2_va, PL_FA_ISO | PL_FA_VARARGS),       # (T1)
    PL_extension("name", 2, pl_name2_va, PL_FA_VARARGS),
    PL_extension("atom_chars", 2, pl_atom_chars2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("atom_codes", 2, pl_atom_codes2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension(
        "atom_concat", 3, pl_atom_concat3_va,
        PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension("atomic_concat", 3, pl_atomic_concat3_va, PL_FA_VARARGS),
    PL_extension("number_chars", 2, pl_number_chars2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("number_codes", 2, pl_number_codes2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("number_string", 2, pl_number_string2_va, PL_FA_VARARGS),
    PL_extension("char_code", 2, pl_char_code2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("\$is_char_code", 1, pl_is_char_code1_va, PL_FA_VARARGS),
    PL_extension("\$is_char", 1, pl_is_char1_va, PL_FA_VARARGS),
    PL_extension("\$is_code_list", 2, pl_is_code_list2_va, PL_FA_VARARGS),
    PL_extension("\$is_char_list", 2, pl_is_char_list2_va, PL_FA_VARARGS),
    PL_extension("atom_number", 2, pl_atom_number2_va, PL_FA_VARARGS),
    PL_extension("collation_key", 2, pl_collation_key2_va, PL_FA_VARARGS),
    PL_extension("statistics", 2, pl_statistics2_va, PL_FA_VARARGS),
    PL_extension("\$cmd_option_val", 2, pl_cmd_option_val2_va, PL_FA_VARARGS),     # (LB7)
    PL_extension("\$cmd_option_set", 2, pl_cmd_option_set2_va, PL_FA_VARARGS),
    PL_extension("setarg", 3, pl_setarg3_va, PL_FA_VARARGS),
    PL_extension("nb_setarg", 3, pl_nb_setarg3_va, PL_FA_VARARGS),
    PL_extension("nb_linkarg", 3, pl_nb_linkarg3_va, PL_FA_VARARGS),
    PL_extension("\$style_check", 2, pl_style_check2_va, PL_FA_VARARGS),     # (Q10)
    PL_extension("\$depth_limit", 3, pl_depth_limit3_va, PL_FA_VARARGS),     # (P3)
    PL_extension(
        "\$depth_limit_true", 5, pl_depth_limit_true5_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("\$depth_limit_false", 3, pl_depth_limit_false3_va, PL_FA_VARARGS),
    PL_extension("\$depth_limit_except", 3, pl_depth_limit_except3_va, PL_FA_VARARGS),
    PL_extension("\$inference_limit", 2, pl_inference_limit2_va, PL_FA_VARARGS),
    PL_extension(
        "\$inference_limit_true", 3, pl_inference_limit_true3_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("\$inference_limit_false", 1, pl_inference_limit_false1_va, PL_FA_VARARGS),
    PL_extension(
        "\$inference_limit_except", 3, pl_inference_limit_except3_va, PL_FA_VARARGS
    ),
    PL_extension("\$urgent_exception", 3, pl_urgent_exception3_va, PL_FA_VARARGS),     # (P3)
    PL_extension("\$skip_list", 3, pl_skip_list3_va, PL_FA_VARARGS),
    PL_extension("\$seek_list", 4, pl_seek_list4_va, PL_FA_VARARGS),            # (P2b)
    PL_extension("sub_atom_icasechk", 3, pl_sub_atom_icasechk3_va, PL_FA_VARARGS),
    PL_extension("throw", 1, pl_throw1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("halt", 1, pl_halt1_va, PL_FA_VARARGS)       # (HALT1: the last entry, as upstream's table)
)

# ── repeat/0 (NF4: the first non-deterministic built-in of the `a1, a2, …` convention) ─────────────
# PORT: pl-prims.c pl_repeat
"`repeat/0` (pl-prims.c): succeeds, and again on every backtrack — an integer retry context (`REDO_INT`)."
function pl_repeat(ld::PL_local_data{T}, h::control_t{T})::foreign_t where {T}
    c = PL_foreign_control(h)
    if c == FRG_FIRST_CALL || c == FRG_REDO
        return PL_retry(2)                          # ForeignRedoInt(2L)
    end
    return FTRUE                                    # FRG_CUTTED, default: succeed
end

# ── fail/0, true/0 (since V9f: a meta-called `true`, as catch/3's recover goal often is) ─────────
# In a clause body they compile inline (`I_FAIL`, `I_TRUE`, since V9a); called as a TERM —
# `call(true)`, a variable goal — they resolve these predicates, registered from pl-ext.c's table
# (`foreigns`, src/pl-ext.jl).
# PORT: pl-prims.c pl_fail
"`fail/0` as a predicate (pl-prims.c): fails."
pl_fail(ld::PL_local_data{T}) where {T} = FFALSE

# PORT: pl-prims.c pl_true
"`true/0` as a predicate (pl-prims.c): succeeds."
pl_true(ld::PL_local_data{T}) where {T} = FTRUE
