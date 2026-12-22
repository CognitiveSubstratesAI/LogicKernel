# UPSTREAM: swipl-devel src/pl-ressymbol.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2013-2024, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# RESERVED SYMBOLS (SWI-7). A reserved symbol is an atom — the atom TAG — of the blob type
# `reserved_symbol`: unique like a text atom, but NOT text, so `atom/1` fails on it (`PL_is_atom` is
# `isTextAtom`, pl-fli.h) and it is a different symbol from the text atom of the same name. The type
# is ranked 0, "between normal blob and text" (pl-ressymbol.c:97), so in the standard order a
# reserved symbol sorts before every text atom; two reserved symbols compare by `strcmp`.
#
# In the kernel a reserved symbol is a `SYM` term for which the implementation's
# `is_reserved_symbol` holds (src/term_interface.jl — a flag, not a kind, user 2026-10-03); this file
# ports what upstream decides about them.
#
# THE RESERVED SET, as `initReservedSymbols` builds it in the default (non-traditional) mode:
#   `[]` (`ATOM_nil`)                  `reserved_symbols[]`; the kernel builds it with `mk_nil`.
#   `dict`, `trienode`, `no_value`,    retyped to `reserved_symbol` by the same function
#   `term_t_free` (`ATOM_dict`, …)     (pl-ressymbol.c:99-102). NOT PORTED: internal markers of
#                                      subsystems the kernel does not have yet — dicts, trie nodes,
#                                      the foreign interface's unbound and freed handles. Each comes
#                                      with its subsystem, built by `mk_reserved_symbol`.
# Since L1b stage A, `initReservedSymbols!` registers the blob type and retypes those atoms in the
# database's ATOM TABLE (src/pl-atom.jl), as upstream does at start-up; nothing reads the table's
# types yet (the terms still carry `is_reserved_symbol`) — stage C's words do.
# NOT PORTED, and why: the `--traditional` mode (`[]` is then the text atom `'[]'`) — the kernel is
# SWI-7.

# PORT: pl-ressymbol.c isReservedSymbol
"""
    isReservedSymbol(t) -> Bool

Whether `t` is a reserved symbol (pl-ressymbol.c): a `SYM` the term type marks reserved.
"""
isReservedSymbol(t)::Bool = kind(t) === SYM && is_reserved_symbol(t)

# PORT: pl-ressymbol.c compareReservedSymbol
"""
    compareReservedSymbol(a::Symbol, b::Symbol) -> Int

Two reserved symbols by their names, as `strcmp` (pl-ressymbol.c) — the `compare` function of the
`reserved_symbol` blob type, which `compareAtoms` calls when both atoms are reserved.
"""
compareReservedSymbol(a::Symbol, b::Symbol)::Int = a === b ? CMP_EQUAL : _sign(cmp(a, b))

# From `initReservedSymbols` (`reserved_symbol.rank = 0`; the function is not ported — see above).
"The rank of the `reserved_symbol` blob type: 0, \"between normal blob and text\" (pl-ressymbol.c)."
const RESERVED_SYMBOL_RANK = 0

# DIVERGES: pl-atom.c gives each text blob type `++GD->atoms.text_rank`; the kernel has one text type.
"The rank of a text atom: above 0, the rank of every text blob type (pl-atom.c)."
const TEXT_ATOM_RANK = 1

# DIVERGES: SWI has no grounded value outside its own types, so where one sorts is LogicKernel's
# decision (user, 2026-10-04: pinned, following SWI's nearest analogue). A grounded value of the
# kind query's NUM_OTHER sorts as a NON-TEXT BLOB does: pl-atom.c gives each non-text blob type
# `--GD->atoms.nontext_rank`, below 0, so it sorts after every number and string and before the
# reserved symbols (rank 0) and every text atom (above 0). swipl 10.1.16, probed: a stream, a clause
# reference and a mutex sort after "str" and before [] and ''. Every implementation's
# `atomic_compare` follows it; conformance and the compare differential pin it.
"The rank of an opaque grounded value (NUM_OTHER) among the atoms: a non-text blob type's, below 0."
const OTHER_BLOB_RANK = -1

# PORT: pl-ressymbol.c ATOM_nil
# (the handle itself is generated into pl-atom.ih from src/ATOMS; pl-ressymbol.c uses it)
# (L1d step 4) the handle of `[]` in the atom table: a built-in atom, registered in a fixed order in
# every database (`registerBuiltinAtoms`), so one word names it everywhere — `PL_global_data` asserts
# it is the database's. `argKey` keys `H_NIL` with it and `indexOfWord` gives it for `[]`, as upstream.
"The atom word of `[]` (pl-atom.ih `ATOM_nil`): the same in every database."
const ATOM_nil = builtin_atom("nil")

# ── `$expr/n` (Q2) ──────────────────────────────────────────────────────────────────────────────
# DIVERGES: SWI has no compound whose head is not an atom; the term interface has them — MeTTa's
# variable and compound heads, a grounded head, and `()` with no children. Q2 (user, 2026-10-03)
# gives each the functor `$expr/n`, `n` its number of children, whose arguments are ALL its
# children, head included. Its name is reserved, as upstream's reserved symbol `dict` names the
# functor of dicts (pl-dict.c `FUNCTOR_dict`): never the text atom `'$expr'`, so `'$expr'(X, a)`
# has another functor. It names a functor and nothing else — no term is the symbol `$expr`.
#   * standard order (src/pl-prims.jl `compare_functors`): by arity, then name — `$expr` before
#     every symbol, as a reserved symbol sorts before the text atoms and, by `strcmp`, before `[]`;
#   * head code (src/pl-comp.jl `compileArgument!`): `H_FUNCTOR` whose operand names NO literal —
#     literal index 0, `functor_operand(0, n, f)` — where a symbol head's names its literal (since V1 L2,
#     user 2026-10-04; Q2's marking bit is retired with it);
#   * index: a WILDCARD — `argKey` and `indexOfWord` give 0 — because unification goes child by
#     child (src/pl-prims.jl `_unify_functor`): `(X a)` unifies with `f(a)`, whose functor is `f/1`.

# ORIGINAL: `compareReservedSymbol` and `blob_write_reserved_symbol` in the form of the `compare` and `write` slots of
# `PL_blob_t` (upstream's C functions have those signatures themselves).
"The `compare` slot of `reserved_symbol`: `strcmp` of the two names (pl-ressymbol.c `compareReservedSymbol`)."
function compareReservedSymbol(ld::PL_local_data, h1::word, h2::word)::Int
    a1 = atomValue(ld.atoms, h1)
    a2 = atomValue(ld.atoms, h2)
    return _sign(cmp(view(a1.name, 1:(a1.length)), view(a2.name, 1:(a2.length))))
end

"The `write` slot of `reserved_symbol`: `blob_write_reserved_symbol` of the symbol the atom word `aref` holds."
function write_reserved_symbol_ref(
    ld::PL_local_data{T}, out::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    return blob_write_reserved_symbol(out, _atom_value(ld, aref), flags) == 1
end

# PORT: pl-ressymbol.c reserved_symbol
# DIVERGES: the `compare` and `write` hooks are installed, the others are NULL upstream; `padding` is `sizeof(char)`, as
# upstream's (registration sets it for text types only: `blob_registration`).
"The blob type of a reserved symbol (pl-ressymbol.c): unique, NOT text."
const reserved_symbol = PL_blob_t(
    PL_BLOB_UNIQUE,
    "reserved_symbol",
    nothing,
    compareReservedSymbol,
    write_reserved_symbol_ref,
    nothing,
    nothing,
    nothing
)

# PORT: pl-ressymbol.c reserved_symbols
"The atoms that are reserved symbols in SWI-7 mode (pl-ressymbol.c): `[]` alone."
const reserved_symbols = ("nil",)                   # ATOM_nil: `[]`

# PORT: pl-ressymbol.c initReservedSymbols
# DIVERGES: on one database's atom table (`GD->atoms`); the atoms by their generated ids
# (`builtin_atom`); always SWI-7 (`!GD->options.traditional`).
"Register `reserved_symbol` and retype the reserved atoms (pl-ressymbol.c)."
function initReservedSymbols!(atoms::atoms_t)::Nothing
    r = PL_register_blob_type(atoms, reserved_symbol, builtin_atom("reserved_symbol"))
    r.padding = sizeof(UInt8)                           # the static type's `sizeof(char)`
    r.rank = 0                                          # sort between normal blob and text
    atoms.nontext_rank += 1
    for id in ("dict", "trienode", "no_value", "term_t_free")
        atomValue(atoms, builtin_atom(id)).type = reserved_symbol
    end
    for id in reserved_symbols
        atomValue(atoms, builtin_atom(id)).type = reserved_symbol
    end
    return nothing
end

# PORT: pl-ressymbol.c special_atoms
# DIVERGES: the words of the built-in atoms by their generated ids (`builtin_atom`); the 0 that ends the C array is kept.
"The atoms the foreign interface calls special (pl-ressymbol.c): `[]`, the list functor's name, `dict`, `trienode`, `no_value`, `term_t_free`; 0 ends the list."
const special_atoms = (
    ATOM_nil,                                       # 0: []
    builtin_atom("dot"),                            # 1: .(_|_) or '[|]'(_,_)
    builtin_atom("dict"),                           # 2: <dict>
    builtin_atom("trienode"),                       # 3: <trienode>
    builtin_atom("no_value"),                       # 4: <no value>
    builtin_atom("term_t_free"),                    # 5: Freed term_t
    UInt64(0)                                      # (atom_t)0
)

# PORT: pl-ressymbol.c _PL_atoms
# DIVERGES: a tuple of atom words, ended by 0, where upstream returns a pointer to a C array of `atom_t`; the kernel's atoms
# are words of the database's table (`builtin_atom`: the same in every database), so no database is an argument.
"The table of special atoms of the foreign interface (pl-ressymbol.c `_PL_atoms`)."
_PL_atoms()::NTuple{7, UInt64} = special_atoms

# PORT: pl-ressymbol.c blob_write_reserved_symbol
# DIVERGES: `atom` is the reserved-symbol term the writer holds, not an `atom_t` (`writeReservedSymbol` takes the symbol,
# src/pl-write.jl). The `write` slot of the blob type is `write_reserved_symbol_ref`; `writeAtom`'s reserved-symbol branch
# calls `writeReservedSymbol` on the term it holds, which is what this function does.
"The `write` hook of the `reserved_symbol` blob type: 1 when written, -1 on a stream error (pl-ressymbol.c)."
function blob_write_reserved_symbol(fd::IOSTREAM, atom, flags::Int)::Int
    rc = writeReservedSymbol(fd, atom, flags)       # bool rc = writeReservedSymbol(fd, atom, flags)
    return rc ? 1 : -1                              # return rc ? 1 : -1
end

# PORT: pl-ressymbol.c new_reserved_symbol
# DIVERGES: on one database's atom table (`GD->atoms`); the bytes and their length are arguments (C: `len, s`); `new` is not
# returned (the C function discards it).
"The reserved symbol whose name is the `len` bytes of `s`, made if there is none (pl-ressymbol.c `new_reserved_symbol`)."
function new_reserved_symbol(atoms::atoms_t, len::Int, s::AbstractVector{UInt8})::UInt64
    return first(lookupBlob(atoms, s, len, reserved_symbol))    # lookupBlob(s, len, &reserved_symbol, &new)
end

# PORT: pl-ressymbol.c textToReservedSymbol
# DIVERGES: on one database's atom table; a canonicalisation error returns 0 without raising, as `textToAtom` here (the C
# function also returns 0 and leaves the error to its caller); `text` is a `PL_chars_t` (src/os/pl-text.jl, included later).
"The reserved symbol of the text `text`, 0 when the text is not Latin-1 or cannot be canonicalised (pl-ressymbol.c)."
function textToReservedSymbol(atoms::atoms_t, text)::UInt64
    PL_canonicalise_text(text) == 1 || return UInt64(0)     # if ( PL_canonicalise_text(text) != true ) return 0
    if text.encoding === ENC_ISO_LATIN_1
        return new_reserved_symbol(atoms, text.length, text.text)
    else
        return UInt64(0)
    end
end
