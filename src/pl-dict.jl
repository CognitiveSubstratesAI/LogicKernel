# UPSTREAM: swipl-devel src/pl-dict.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-dict.h @ 18168e629eab
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-fli.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-index.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2013-2026, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-dict.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect. Also re-cited: SWI-Prolog.h: PLVERSION ported; PL_get_arg_values, PL_get_list_slice are owner FLI1 (docs/architecture.md, deferred owners).
# DICTS (pl-dict.c): the six predicates boot/init.pl calls — `is_dict/1,2`, `dict_create/3`, `put_dict/3`,
# `select_dict/3` and `get_dict/3` — with the helpers each pulls in. A dict is a compound with the functor
# `dict`/(2N+1) (the reserved atom `ATOM_dict`) and the layout of pl-dict.c's header:
#
#   dict/A | tag | value1 | key1 | value2 | key2 | …            (functor cell, then the A arguments)
#
# The kernel's compound is the same cells (`gstack[p]` the functor word, the arguments at `p+1 … p+A`), so
# `arguments[i]` is position `p + 1 + i`. The keys are atoms or small integers and the pairs are sorted by the
# key WORD (`dict_order`): the kernel's words are not swipl's, so the order of the pairs differs from swipl's;
# nothing here depends on it except the order `get_dict/3` enumerates in (upstream: undefined).
#
# WAITING for their steps: the writer's dict arm (src/pl-write.jl), `is_most_general_dict/1`, the functional notation's `./3` (boot/dicts.pl
# defines it); the `dict_functors` cache (`lookupFunctorDef` is
# called each time). The reader reads dict syntax since RDDICT (src/pl-read.jl `read_dict_start` and the rest).
# Since BOOTPRED-dict the rest of pl-dict.c's table is here too (`dict_pairs/3`, `put_dict/4`, `del_dict/4`, `get_dict/5`, `:</2`,
# `>:</2`, `$get_dict_ex/3`, `dict_same_keys/2`, `$get_dict_kv/4,6,8`), for R2b (boot/dicts.pl, library/dicts.pl).

# ORIGINAL (BOOTPRED): pl-atom.ih `ATOM_dict` (generated from src/ATOMS): the reserved atom `dict` (src/pl-ressymbol.jl retypes it).
"The atom word of the reserved symbol `dict` (pl-atom.ih `ATOM_dict`): the same in every database."
const ATOM_dict = builtin_atom("dict")

# PORT: pl-dict.c dict_functor
# DIVERGES: no `GD->dict.dict_functors` cache for the small arities: the table is asked every time. The reserved
# symbol `dict` is recorded in the database's symbol store (`_atom_word!`) so a reader of the functor's name
# (the compiler's argvar placeholder, `_atom_value`) finds its interface symbol; the word is `ATOM_dict` either way.
"The functor word of a dict with `pairs` key-value pairs: `dict`/(2*pairs+1) (pl-dict.c)."
function dict_functor(ld::PL_local_data{T}, pairs::Int)::word where {T}
    _atom_word!(ld, mk_reserved_symbol(T, :dict))
    return lookupFunctorDef(ld.functors, ATOM_dict, pairs * 2 + 1)
end

# PORT: pl-dict.c is_dict_functor
"Whether functor word `f` is `dict`/N with N odd (pl-dict.c)."
function is_dict_functor(ld::PL_local_data, f::word)::Bool
    return nameFunctor(ld.functors, f) == ATOM_dict &&
           arityFunctor(ld.functors, f) % 2 == 1
end

# PORT: pl-dict.c is_dict_term
# DIVERGES: `(kind, word)` is a dereferenced location's (`_deref_loc`).
"Whether the dereferenced word `w` (of kind `k`) is a compound with a dict functor (pl-dict.c)."
function is_dict_term(ld::PL_local_data, k::UInt8, w::word)::Bool
    if k == DU_WORD && _is_gcompound(w)
        return is_dict_functor(ld, ld.gstack[valPtr(w)])
    end

    return false
end

# PORT: pl-dict.h is_dict_key
"Whether the word `w` is a legal dict key: an atom or a small integer (pl-dict.h)."
is_dict_key(w::word)::Bool = isAtomW(w) || isTaggedIntW(w)

# PORT: pl-dict.c get_dict_ex
# DIVERGES: the dict's word is the result (`*dp`), `nothing` for upstream's false.
"The dict term reference `t` holds, as a compound word; a type error when `ex` and it is no dict (pl-dict.c)."
function get_dict_ex(
    ld::PL_local_data{T}, t::term_t, ex::Bool
)::Union{Nothing, word} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))
    if is_dict_term(ld, k, w)
        return w
    end

    if !ex
        return nothing
    end

    PL_type_error(ld, "dict", t)
    return nothing
end

# PORT: pl-dict.c dict_lookup_ptr
# DIVERGES: the result is `(value position, pair index)` where upstream returns `p-1`, the value cell, and
# `*arg`; `nothing` for NULL. `dict` is the dict's compound word, `name` a key word.
"The position of the value of key `name` in the dict `dict`, and the pair's index (1-based); a binary search (pl-dict.c)."
function dict_lookup_ptr(
    ld::PL_local_data, dict::word, name::word
)::Union{Nothing, Tuple{Int, Int}}
    f = valPtr(dict)
    arity = arityFunctor(ld.functors, ld.gstack[f])
    l = 1
    h = arity ÷ 2

    if arity == 1
        return nothing                              # empty
    end
    @assert arity % 2 == 1

    while true
        m = (l + h) ÷ 2
        _, p, _ = _deref_loc(ld, f + 1 + m * 2)     # deRef2(&data->arguments[m*2], p)

        if p == name
            return (f + m * 2, m)                   # return p-1; *arg = m
        end

        if l == h
            return nothing
        end

        if p < name
            l = m + 1
        elseif m == l
            h = m
        else
            h = m - 1
        end
    end
end

# PORT: pl-dict.c is_dict as pl_is_dict1_va
# (PRED_IMPL("is_dict", 1, is_dict, 0))
"`is_dict(@Term)`: `Term` is a dict (pl-dict.c)."
function pl_is_dict1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    k, w, _ = _deref_loc(ld, -(A1 + 1))

    return is_dict_term(ld, k, w) ? FTRUE : FFALSE
end

# PORT: pl-dict.c is_dict as pl_is_dict2_va
# (PRED_IMPL("is_dict", 2, is_dict, 0))
"`is_dict(@Term, ?Tag)`: `Term` is a dict with tag `Tag` (pl-dict.c)."
function pl_is_dict2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    k, w, _ = _deref_loc(ld, -(A1 + 1))

    if is_dict_term(ld, k, w)
        f = valPtr(w)
        # unify_ptrs(&f->arguments[0], valTermRef(A2), ALLOW_GC|ALLOW_SHIFT)
        return if unify_ptrs_cells(ld, f + 1, -(A2 + 1), ALLOW_GC | ALLOW_SHIFT)
            FTRUE
        else
            FFALSE
        end
    end

    return FFALSE
end

# ── ordering, creation (part 5b) ──────────────────────────────────────────────────────────────────

# PORT: pl-dict.h _PL_dict_status_t
"What `dict_ordered` and `dict_order` found (pl-dict.h `_PL_dict_status_t`)."
@enum _PL_dict_status_t::Int8 begin
    PL_DICT_FALSE = 0
    PL_DICT_TRUE = 1
    PL_DICT_KEY_INVALID = -1
    PL_DICT_KEY_DUPLICATE = -2
end

# PORT: pl-dict.c DICT_GET_ALL
"`PL_get_dict_ex`' `flags`: all forms of a key-value pair are read (pl-dict.c)."
const DICT_GET_ALL = Int(0xff)

# PORT: pl-dict.c DICT_GET_PAIRS
"`PL_get_dict_ex`' `flags`: `Key-Value` is read (pl-dict.c)."
const DICT_GET_PAIRS = Int(0x01)

# PORT: pl-dict.c DICT_GET_EQUALS
"`PL_get_dict_ex`' `flags`: `Key=Value` is read (pl-dict.c)."
const DICT_GET_EQUALS = Int(0x02)

# PORT: pl-dict.c DICT_GET_COLON
"`PL_get_dict_ex`' `flags`: `Key:Value` is read (pl-dict.c)."
const DICT_GET_COLON = Int(0x04)

# PORT: pl-dict.c DICT_GET_TERM
"`PL_get_dict_ex`' `flags`: `Key(Value)` is read (pl-dict.c)."
const DICT_GET_TERM = Int(0x08)

# ORIGINAL (BOOTPRED): the term reference `ex` raised as `error(duplicate_key(Key), _)`: pl-error.c's `ERR_DUPLICATE_KEY`
# branch, `PL_unify_term(formal, PL_FUNCTOR, FUNCTOR_duplicate_key1, PL_TERM, key)`.
# DIVERGES: a function of its own, not a `PL_error` code (no `ERR_DUPLICATE_KEY` in the enum: pl-dict.c is its only
# caller), as `PL_existence_error3` (src/pl-error.jl).
"Raise `error(duplicate_key(Key), _)`, `Key` the term reference `key` holds (pl-error.c `ERR_DUPLICATE_KEY`); `false`."
function PL_duplicate_key_error(ld::PL_local_data{T}, key::term_t)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    PL_cons_functor(ld, formal, _err_functor(ld, :duplicate_key, 1), key)
    return _PL_error_close!(ld, caller, fid, except, formal, swi, "", 0, "")
end

# ORIGINAL (BOOTPRED): pl-inline.h `*dp = linkValI(val)` for a value LOCATION `loc` (a global position or a slot, `_deref_loc`'s):
# the cell at `dp` holds what `loc` dereferences to — an unbound or attributed variable by reference, a word as it is.
# A value-table word is shared; a slot's side value gets its own word (`_value_word!`). A variable in a slot is globalised first
# (`_link_val_loc!`, S13LV3), as `linkValG`; `linkValI` itself expects a cell.
"Store in global cell `dp` what the location `loc` dereferences to (pl-inline.h `linkValI`)."
function _dict_link!(ld::PL_local_data, dp::Int, loc::Int)::Nothing
    w = _link_val_loc!(ld, _deref_loc(ld, loc))     # first: it may grow the global stack
    ld.gstack[dp] = w
    return nothing
end

# PORT: pl-dict.c dict_ordered
# DIVERGES: `data` is the position of the first VALUE cell, the pairs follow; the result is `(status, dupl)`, `dupl` the
# duplicate key's word when `want_dupl` (upstream's `dupl` pointer is not NULL) and else the error is raised here.
# `want_dupl` is passed as a `Val` (upstream: whether `dupl` is NULL, fixed at each call site), so that a method for
# `Val(true)` does not contain the raising arm. With a `Bool` it did: from `push_overflow_context`, through
# `dict_order`, inference followed `PL_duplicate_key_error` back to `bindConst`, whose `ensureGlobalSpace` leads to
# `outOfStack!` and `push_overflow_context` again, and JET reported "failed to optimize due to recursion: bindConst".
"Whether the `count` pairs at `data` have proper keys in order: `(status, duplicate key word)` (pl-dict.c)."
function dict_ordered(
    ld::PL_local_data{T}, data::Int, count::Int, ::Val{want_dupl}
)::Tuple{_PL_dict_status_t, word} where {T, want_dupl}
    ordered = PL_DICT_TRUE

    if count > 0
        data += 1                                   # skip to key
        _, n1, _ = _deref_loc(ld, data)
        if !is_dict_key(n1)
            return (PL_DICT_KEY_INVALID, word(0))
        end

        while count > 1
            _, n2, _ = _deref_loc(ld, data + 2)
            if !is_dict_key(n2)
                return (PL_DICT_KEY_INVALID, word(0))
            end
            if n1 == n2
                if want_dupl
                    return (PL_DICT_KEY_DUPLICATE, n1)
                else
                    t = PL_new_term_ref(ld)
                    ld.slots[t + 1] = n1            # *valTermRef(t) = linkValI(n1)
                    PL_duplicate_key_error(ld, t)
                    return (PL_DICT_KEY_DUPLICATE, word(0))
                end
            elseif n1 > n2
                ordered = PL_DICT_FALSE
            end
            count -= 1
            data += 2
            n1 = n2
        end
    end

    return (ordered, word(0))
end

# SCALAR_TO_CMP (pl-incl.h): -1, 0 or 1 by the order of the two words.
_scalar_to_cmp(a, b)::Int = Int(a > b) - Int(a < b)

# PORT: pl-dict.c compare_dict_entry
# DIVERGES: `a` and `b` are the gstack positions of two pairs (the VALUE cell, the key is the next one: upstream's
# `(Word)a+1`), not pointers; `ld` is not passed through `arg` (upstream's `sort_r` context) but as an argument. The
# result is the `cmp_t` as an `Int` (upstream: an `int`, "cmp_t, but that does not satisfy sort_r()").
"Compare the key words of the pairs at positions `a` and `b` (pl-dict.c `compare_dict_entry`): -1, 0 or 1."
function compare_dict_entry(ld::PL_local_data, a::Int, b::Int)::Int
    _, p, _ = _deref_loc(ld, a + 1)
    _, q, _ = _deref_loc(ld, b + 1)
    return _scalar_to_cmp(p, q)
end

# DIVERGES (SYNC3): NEW upstream `resortDict(p)` (25ebf765): re-sorts the dict whose functor cell is at `p` when
# `dict_ordered(&t->arguments[1], arity/2, &dupl) == PL_DICT_FALSE` (`dict_order`, then `gen_remember` of every moved
# cell when `p < LD->gen_bar`), refactored out of `resortDictsInTerm` (callers: `loadQlfTerm`, `resortDictsInClause`).
# Not ported: generational GC (gen_bar).
# PORT: pl-dict.c dict_order
# (`compare_dict_entry`, the comparison `sort_r` is given, is the order `sortperm` has on the key words.)
# DIVERGES: the pairs are sorted by their key WORDS (`SCALAR_TO_CMP` on the dereferenced key cells) with Julia's
# `sortperm` on the keys read out, the cells written back in the new order (upstream: `sort_r` over the cells in
# place); `dict` is the position of the functor cell; the result is `(status, dupl)` as `dict_ordered`'s.
# DIVERGES: no `dupl` argument: the duplicate key is always returned and nothing is raised here. Upstream's one caller
# that passes NULL is `push_overflow_context` (pl-alloc.c:633 at 18168e62), whose dict's keys are distinct atoms, so
# the raise it asks for cannot happen; the others pass `&dupl` (`PL_get_dict_ex`'s raises the error itself).
"Sort the pairs of the dict at `dict` by key and check them: `(status, duplicate key word)` (pl-dict.c)."
function dict_order(
    ld::PL_local_data{T}, dict::Int
)::Tuple{_PL_dict_status_t, word} where {T}
    arity = arityFunctor(ld.functors, ld.gstack[dict])
    @assert arity % 2 == 1
    n = arity ÷ 2

    vals = [ld.gstack[dict + 2 + 2 * i] for i in 0:(n - 1)]
    keys = [ld.gstack[dict + 3 + 2 * i] for i in 0:(n - 1)]
    ord = sortperm(                                 # sort_r(…, compare_dict_entry, LD)
        0:(n - 1);
        lt=(i, j) -> compare_dict_entry(ld, dict + 2 + 2 * i, dict + 2 + 2 * j) < 0
    )
    for (j, i) in enumerate(ord)
        ld.gstack[dict + 2 * j] = vals[i]
        ld.gstack[dict + 2 * j + 1] = keys[i]
    end

    return dict_ordered(ld, dict + 2, n, Val(true))
end

# PORT: pl-dict.c compare_term_refs
# DIVERGES: `terms` and `av` are `dict_order_term_refs`'; `ip1`, `ip2` are the two pair indexes themselves (from 0), not pointers
# into the `indexes` array.
"Compare the keys of the pairs `ip1` and `ip2` of the key/value term references (pl-dict.c `compare_term_refs`): -1, 0 or 1."
function compare_term_refs(
    ld::PL_local_data, terms::Vector{term_t}, av::Int, ip1::Int, ip2::Int
)::Int
    p = ld.slots[terms[av + ip1 * 2] + 1]           # *valTermRef(ctx->av[*ip1*2])
    q = ld.slots[terms[av + ip2 * 2] + 1]
    @assert !isRef(p)
    @assert !isRef(q)
    return _scalar_to_cmp(p, q)
end

# PORT: pl-dict.c dict_order_term_refs
# DIVERGES: upstream's `av` is the vector `terms` from index `av` on (key `i` at `av[i*2]`, value `i` at `av[i*2+1]`); `indexes`
# is the vector of pair indexes (from 0), sorted in place by the stable `sortperm`, where upstream's `sort_r` is not: both name the
# same key for the duplicate.
"Order `indexes` by the keys of the key/value term references from `terms[av]` on; 0, or the index in `indexes` of the first duplicate key (pl-dict.c)."
function dict_order_term_refs(
    ld::PL_local_data, terms::Vector{term_t}, av::Int, indexes::Vector{Int}, count::Int
)::Int
    ord = sortperm(                                 # sort_r(indexes, count, …, compare_term_refs)
        indexes[1:count]; lt=(a, b) -> compare_term_refs(ld, terms, av, a, b) < 0
    )
    indexes[1:count] = indexes[ord]

    if count > 1
        k = ld.slots[terms[av + indexes[1] * 2] + 1]
        for i in 2:count
            k2 = ld.slots[terms[av + indexes[i] * 2] + 1]
            k == k2 && return i - 1                 # the index of the duplicate, from 0
            k = k2
        end
    end

    return 0
end

# PORT: pl-dict.c resort_dicts_in_term
# DIVERGES: `p` is a LOCATION (`_deref_loc`: a gstack position, or `-(t + 1)` for term reference `t`), not a `Word`;
# the arguments of a compound are the positions `t + 1 … t + arity`. The walk is upstream's: the dicts that are not in
# order are ordered (`dict_order`), every argument but the last is walked by a call and the last by the loop
# (`goto right_arg`); the term may not be cyclic. A duplicate key is not raised here (upstream ignores `dupl` too).
"Re-sort the dicts inside the term at location `p` (pl-dict.c `resort_dicts_in_term`)."
function resort_dicts_in_term(ld::PL_local_data, p::Int)::Nothing
    while true                                      # right_arg:
        k, w, _ = _deref_loc(ld, p)
        (k == DU_WORD && _is_gcompound(w)) || return nothing    # isTerm(*p)
        t = valPtr(w)
        arity = arityFunctor(ld.functors, ld.gstack[t])
        if nameFunctor(ld.functors, ld.gstack[t]) == ATOM_dict &&
            arity > 1 &&
            arity % 2 == 1 &&
            dict_ordered(ld, t + 2, arity ÷ 2, Val(true))[1] == PL_DICT_FALSE
            dict_order(ld, t)
        end
        for q in (t + 1):(t + arity - 1)
            resort_dicts_in_term(ld, q)
        end
        p = t + arity                               # ea
    end
end

# PORT: pl-dict.c resortDictsInTerm
# DIVERGES: (upstream callers: `loadQlfTerm`, `resortDictsInClause`; the VM
# code walk are not ported).
"Re-sort the dicts inside the term `t` holds (pl-dict.c `resortDictsInTerm`)."
function resortDictsInTerm(ld::PL_local_data, t::term_t)::Nothing
    return resort_dicts_in_term(ld, -(t + 1))
end

# PORT: pl-dict.c kv_code
# DIVERGES: `start` and `len` are `Int` (upstream: `size_t`); a position of the code vector and a count of its cells.
"The code range of one key-value pair of a dict in a clause's code, and the pair's key word (pl-dict.c `struct kv_code`)."
struct kv_code
    key::word
    start::Int
    len::Int
end

# PORT: pl-dict.c cmp_kv_pos
# DIVERGES: the two pairs are the arguments (upstream: `const void *` into `qsort`).
"Order two key-value code ranges by their key words: -1, 0 or 1 (pl-dict.c, the comparator of `resortDictsInCodes`)."
function cmp_kv_pos(k1::kv_code, k2::kv_code)::Int
    return if k1.key < k2.key
        -1
    elseif k1.key == k2.key
        0
    else
        1
    end
end

# PORT: pl-dict.c get_name_ex
# DIVERGES: the key's word is the result, `nothing` for upstream's false.
"The dict key (an atom or a small integer word) the term reference `t` holds, else a type error (pl-dict.c)."
function get_name_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, word} where {T}
    _, p, _ = _deref_loc(ld, -(t + 1))
    if is_dict_key(p)
        return p
    end

    PL_type_error(ld, "dict-key", t)
    return nothing
end

# PORT: pl-dict.c get_name_value
# DIVERGES: the result is `(key word, value location)` — upstream stores `*name` and `*value = linkValI(vp)` through
# its pointers; the caller links the value location into the dict's cell (`_dict_link!`). `nothing` for upstream's false,
# after `Undo(*m)` and the type error. `p` is the position of the list's head cell; the word a type error names is
# that cell, by reference (`pushWordAsTermRef`).
"The key and the value of the pair at `p` (`K-V`, `K=V`, `K:V` or `K(V)` as `flags` allows) (pl-dict.c)."
function get_name_value(
    ld::PL_local_data{T}, p::Int, flags::Int, m::mark
)::Union{Nothing, Tuple{word, Int}} where {T}
    k, w, pp = _deref_loc(ld, p)

    if k == DU_WORD && _is_gcompound(w)
        f = valPtr(w)
        fdef = ld.gstack[f]
        minus2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :-)), 2)
        equals2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(=))), 2)
        colon2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2)

        if (fdef == minus2 && (flags & DICT_GET_PAIRS) != 0) ||
            (fdef == equals2 && (flags & DICT_GET_EQUALS) != 0) ||
            (fdef == colon2 && (flags & DICT_GET_COLON) != 0)
            _, np, npos = _deref_loc(ld, f + 1)     # deRef2(&f->arguments[0], np)
            if is_dict_key(np)
                return (np, f + 2)                  # *name = *np; *value = linkValI(&f->arguments[1])
            else
                Undo!(ld, m)
                DiscardMark(ld, m)
                t = PL_new_term_ref(ld)             # pushWordAsTermRef(np)
                ld.slots[t + 1] = makeRefG(npos)
                PL_type_error(ld, "dict-key", t)
                PL_reset_term_refs(ld, t)           # popTermRef()

                return nothing
            end
        elseif arityFunctor(ld.functors, fdef) == 1 && (flags & DICT_GET_TERM) != 0   # Name(Value)
            return (nameFunctor(ld.functors, fdef), f + 1)
        end
    end

    type = flags == DICT_GET_PAIRS ? "pair" : "key-value"

    Undo!(ld, m)
    DiscardMark(ld, m)
    t = PL_new_term_ref(ld)                         # pushWordAsTermRef(p)
    ld.slots[t + 1] = makeRefG(pp)
    PL_type_error(ld, type, t)
    PL_reset_term_refs(ld, t)

    return nothing                                  # type error
end

# PORT: pl-dict.c PL_is_dict
# DIVERGES: the dict of the term reference `t`, ordered (`dict_ordered` TRUE); a Bool as upstream's.
# Upstream's `API_STUB` wrapper (pl-dict.c:855) of the same name is the C API's no-LD entry, not a separate function here.
"Whether the term reference `t` holds a dict with ordered, proper keys (pl-dict.c)."
function PL_is_dict(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))
    if k == DU_WORD && _is_gcompound(w)
        f = valPtr(w)
        if is_dict_functor(ld, ld.gstack[f])
            arity = arityFunctor(ld.functors, ld.gstack[f])
            return dict_ordered(ld, f + 2, arity ÷ 2, Val(true))[1] == PL_DICT_TRUE   # f->arguments+1
        end
    end

    return false
end

# PORT: pl-dict.c PL_get_dict_ex
# DIVERGES: `tag` is 0 for upstream's NULL; no trail check (the trail grows on demand); the mark is discarded
# on success (`DiscardMark`) where upstream leaves `mark_bar` raised. NOT PORTED: `{name:value, …}` (upstream's TBD).
"`dict` is the dict `data` holds, or the dict made of the list `data` holds; false with the error raised (pl-dict.c)."
function PL_get_dict_ex(
    ld::PL_local_data{T}, data::term_t, tag::term_t, dict::term_t, flags::Int
)::Bool where {T}
    if PL_is_dict(ld, data)
        PL_put_term(ld, dict, data)
        return true
    end

    if PL_is_list(ld, data)
        len = lengthList(ld, data, true)
        len < 0 && return false                     # not a proper list

        ensureGlobalSpace(ld, len * 2 + 2, ALLOW_GC, :get_dict_ex) || return false   # G1-GC safe point: get_dict_ex
        m = Mark(ld)
        dp = allocGlobalCells!(ld, len * 2 + 2)
        ap = dp
        ld.gstack[ap] = dict_functor(ld, len)       # *ap++ = dict_functor(len)
        ap += 1
        if tag != 0
            k, w, cp = _deref_loc(ld, -(tag + 1))
            if k == DU_CELL
                ld.gstack[ap] = word(0)             # setVar(*ap)
                _bind_const!(ld, cp, makeRefG(ap))  # Trail(cp, makeRefG(ap))
            elseif k == DU_ATTVAR
                ld.gstack[ap] = makeRefG(cp)
            elseif k == DU_VALUE
                ld.gstack[ap] = _value_word!(ld, w)
            else
                ld.gstack[ap] = w
            end
        end
        ap += 1

        k, w, _ = _deref_loc(ld, -(data + 1))
        while _is_list_word(ld, k, w)
            head = valPtr(w) + 1                    # HeadList(tail)
            nv = get_name_value(ld, head, flags, m)
            nv === nothing && return false
            name, vloc = nv
            ld.gstack[ap + 1] = name
            _dict_link!(ld, ap, vloc)
            ap += 2
            k, w, _ = _deref_loc(ld, valPtr(w) + 2) # TailList(tail); deRef
        end

        rc, dupl = dict_order(ld, dp)
        if rc == PL_DICT_TRUE
            DiscardMark(ld, m)
            ld.slots[dict + 1] = consPtr(dp, TAG_COMPOUND | STG_GLOBAL)
            return true
        else
            @assert rc == PL_DICT_KEY_DUPLICATE
            Undo!(ld, m)
            DiscardMark(ld, m)
            ex = PL_new_term_ref(ld)
            ld.slots[ex + 1] = dupl                 # PL_unify_atomic(ex, dupl)
            return PL_duplicate_key_error(ld, ex)
        end
    end                                             # TBD: {name:value, ...}

    return PL_type_error(ld, "dict-data", data)
end

# PORT: pl-fli.c PL_put_dict
# DIVERGES: an atom is its term `T` (as `PL_put_atom`'s `a`): `tag` is `nothing` for upstream's 0 (an unbound tag), the `len`
# keys are the vector `keys` (an atom, or an integer that fits a tagged word: `isTaggedInt`), `values` the first of `len`
# CONSECUTIVE term references, linked by `_dict_link!` (`linkValI`). The room is asked WITHOUT the stack collector (no site the
# audit rules SAFE), `globalizeTermRef`'s too; a key is checked by its cell word, made before the room is asked. The global stack is
# popped by `Undo!` of a mark taken before the dict was laid out (`gTop -= size`). A key
# that is not a dict key leaves `dupl` 0: `duplicate_key(_)`, as upstream does (it takes every status but TRUE for a duplicate).
"Make term reference `t` hold the dict with `tag` and the `len` pairs `keys[i]` - the term `values + i` holds, ordered; false with `duplicate_key` raised (pl-fli.c)."
function PL_put_dict(
    ld::PL_local_data{T}, t::term_t, tag::Union{Nothing, T}, len::Int,
    keys::AbstractVector{T}, values::term_t
)::Bool where {T}
    size = len * 2 + 2

    valid_user_term_t(ld, t)                                # valid_user_term_t(t)
    tag === nothing || valid_atom_t(ld, _atom_word!(ld, tag))   # if ( tag ) valid_atom_t(tag)
    for i in 0:(len - 1)
        if _tagged_int_word(T, keys[i + 1]) == 0            # if ( !isTaggedInt(keys[i]) )
            valid_atom_t(ld, _atom_word!(ld, keys[i + 1]))  # valid_atom_t(keys[i])
        end
        valid_term_t(ld, values + i)                        # valid_term_t(values+i)
        globalizeTermRef(ld, values + i, 0) || return false # resource error
    end

    ensureGlobalSpace(ld, size) || return false             # allocGlobal(size)
    m = Mark(ld)
    p0 = allocGlobalCells!(ld, size)
    p = p0
    ld.gstack[p] = dict_functor(ld, len)                    # *p++ = dict_functor(len)
    p += 1
    ld.gstack[p] = tag === nothing ? word(0) : _atom_word!(ld, tag)     # *p++ = tag, or setVar(*p++)
    p += 1
    for i in 0:(len - 1)
        _dict_link!(ld, p, -(values + i + 1))               # *p++ = linkValI(valTermRef(values))
        kw = _tagged_int_word(T, keys[i + 1])
        ld.gstack[p + 1] = kw != 0 ? kw : _atom_word!(ld, keys[i + 1])   # *p++ = *keys
        p += 2
    end

    rc, dupl = dict_order(ld, p0)
    if rc == PL_DICT_TRUE
        DiscardMark(ld, m)
        ld.slots[t + 1] = consPtr(p0, TAG_COMPOUND | STG_GLOBAL)    # setHandle(t, consCompound(p0))
        return true
    end

    Undo!(ld, m)                                            # gTop -= size
    DiscardMark(ld, m)
    ex = PL_new_term_ref(ld)                                # throw error(duplicate_key(Key), _)
    ld.slots[ex + 1] = dupl                                 # *valTermRef(t) = dupl
    return PL_duplicate_key_error(ld, ex)
end

# PORT: pl-dict.c get_create_dict_ex
# DIVERGES: the result is the dict's compound word, `nothing` for upstream's false (error raised); `dt` is the
# term reference that receives it, as upstream's.
"The dict `t` holds, or made of the list it holds, in the term reference `dt`; else a type error (pl-dict.c)."
function get_create_dict_ex(ld::PL_local_data{T}, t::term_t, dt::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))
    if k == DU_WORD && _is_gcompound(w)
        if is_dict_functor(ld, ld.gstack[valPtr(w)])
            ld.slots[dt + 1] = w                    # *valTermRef(dt) = *p
            return true
        end
    end

    if PL_get_dict_ex(ld, t, term_t(0), dt, DICT_GET_ALL)
        return true
    end

    return PL_type_error(ld, "dict", t)
end

# PORT: pl-dict.c dict_create as pl_dict_create3_va
# (PRED_IMPL("dict_create", 3, dict_create, 0))
"`dict_create(-Dict, +Tag, +Pairs)`: `Dict` is the dict of tag `Tag` made of the list of pairs `Pairs` (pl-dict.c)."
function pl_dict_create3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    m = PL_new_term_ref(ld)

    if PL_get_dict_ex(ld, A3, A2, m, DICT_GET_ALL)
        return PL_unify(ld, A1, m) ? FTRUE : FFALSE
    end

    return FFALSE
end

# ── put_dict/3 (part 5c) ──────────────────────────────────────────────────────────────────────────

# PORT: pl-dict.c assign_in_dict
# DIVERGES: `dp` is the position of the destination cell and `val` a value LOCATION; no TRAIL_OVERFLOW (the trail
# grows on demand), so the result is nothing. `dp < val` is `_loc_before`: a variable in a slot lies above every cell (S13LV3).
"Store in the new dict's cell `dp` the value at `val`: a younger variable is bound to the cell (pl-dict.c)."
function assign_in_dict(ld::PL_local_data, dp::Int, val::Int)::Nothing
    k, _, q = _deref_loc(ld, val)
    if k == DU_CELL
        if _loc_before(dp, q)                       # dp < val
            ld.gstack[dp] = word(0)                 # setVar(*dp)
            _bind_const!(ld, q, makeRefG(dp))       # Trail(val, makeRefG(dp))
        else
            ld.gstack[dp] = makeRefG(q)
        end
    else                                            # !canBind: *dp = *val; an attributed variable: makeRefG(val)
        _dict_link!(ld, dp, val)
    end

    return nothing
end

# ORIGINAL: pl-dict.c's helpers return `GLOBAL_OVERFLOW` (a `boolex_t`) when `gTop+n > gMax`, and the PREDICATE calls `makeMoreStackSpace(rc,
# ALLOW_GC|ALLOW_SHIFT)` and retries from its term references (pl-dict.c:1697 put_dict/3, :1836 del_dict/4, :1877 select_dict/3, :1629 unify_dict_copy).
# The kernel's stacks grow on demand, so the "full" test is the one `ensureGlobalSpace(.., ALLOW_GC)` applies (G1-GC: the collector is forced, the vector is
# full or the modelled size is passed, G1-D4) and the code carries the cells the helper needs, for the predicate's `ensureGlobalSpace(n, ALLOW_GC, site)`.
"The helper's `GLOBAL_OVERFLOW` (pl-dict.c): `n` cells are needed; the predicate makes room (collecting at its safe point) and retries."
struct DictOverflow
    n::Int
end

# ORIGINAL: the overflow test of a retry loop's FIRST pass (`gc` true): pl-dict.c's `gTop+1+arity+2*size > gMax` (pl-dict.c:382 at 18168e62,
# and :468, :533, :726-747: no room to bind is asked for) is `!fits` (G1-D4: the vector and the modelled size, src/pl-alloc.jl), or the collector
# is forced (`ld.gc_force`, G1-GC's forced safe point, not upstream's). No exception arm: while an exception is processed the retry's
# `ensureGlobalSpace` releases the spare, as upstream's `makeMoreStackSpace`. The retry (`gc` false) uses the plain check: with room made, no
# second overflow is reported (a loop that cannot end).
"Whether the helper must report `DictOverflow` for `n` cells: `gc` (the first pass) and the stack is full or `ld.gc_force`."
@inline function _dict_overflow(ld::PL_local_data, n::Int, gc::Bool)::Bool
    gc || return false
    fits = ld.gTop + n <= length(ld.gstack) && _hasGlobalSpace(ld, n)
    return ld.gc_force || !fits                     # gTop+n > gMax
end

# PORT: pl-dict.c put_dict
# DIVERGES: the merge of the two sorted runs is planned first (`plan`: which pair, from the old dict or from `nv`, comes
# next), then the cells are laid out at their exact size; upstream lays them out at gTop and sets gTop to the end
# (`gTop = out`), which the cells' allocation here cannot take back. The same pairs in the same order. The overflow
# test (`gTop+1+arity+2*size > gMax`) is `ensureGlobalSpace`, which raises the overflow: the result is then `nothing`.
# `dict` is the old dict's compound word, `nv` the position of the first VALUE cell of the `npairs` new pairs; the result is
# the new dict's compound word (the old `dict` when nothing is modified). G1-B: `gc` (default false) is the predicate's first pass of its retry loop: the
# `DictOverflow` is then reported BEFORE anything is laid out (pl-dict.c's `gTop+1+arity+2*size > gMax`) and the predicate retries with `gc` false.
"The dict `dict` with the `npairs` pairs at `nv` put into it: replaced or added (pl-dict.c)."
function put_dict(
    ld::PL_local_data{T}, dict::word, npairs::Int, nv::Int, gc::Bool=false
)::Union{Nothing, word, DictOverflow} where {T}
    f = valPtr(dict)
    arity = arityFunctor(ld.functors, ld.gstack[f])
    modified = false

    @assert arity % 2 == 1

    if npairs == 0
        return dict
    end

    _dict_overflow(ld, 1 + arity + 2 * npairs, gc) &&
        return DictOverflow(1 + arity + 2 * npairs)
    ensureGlobalSpace(ld, 1 + arity + 2 * npairs) || return nothing

    ip = f + 2                                      # data->arguments+1
    ip_end = ip + arity - 1
    nv_end = nv + npairs * 2
    plan = Tuple{Bool, Int, word}[]                 # (from the new pairs, value position, key word)

    while ip < ip_end && nv < nv_end
        _, i_name, _ = _deref_loc(ld, ip + 1)
        _, n_name, _ = _deref_loc(ld, nv + 1)

        if i_name == n_name
            push!(plan, (true, nv, i_name))
            if !modified && compareStandard_cells(ld, nv, ip, true) != 0
                modified = true
            end
            ip += 2
            nv += 2
        elseif i_name < n_name
            push!(plan, (false, ip, i_name))
            ip += 2
        else
            push!(plan, (true, nv, n_name))
            nv += 2
            modified = true
        end
    end

    if nv == nv_end
        if !modified
            return dict
        end
        while ip < ip_end
            _, i_name, _ = _deref_loc(ld, ip + 1)
            push!(plan, (false, ip, i_name))
            ip += 2
        end
    else
        while nv < nv_end
            _, n_name, _ = _deref_loc(ld, nv + 1)
            push!(plan, (true, nv, n_name))
            nv += 2
        end
    end

    new = allocGlobalCells!(ld, 2 + 2 * length(plan))
    out = new + 2                                   # functor, tag
    for (fresh, vpos, name) in plan
        if fresh
            assign_in_dict(ld, out, vpos)
        else
            _dict_link!(ld, out, vpos)              # *out++ = linkValI(ip)
        end
        ld.gstack[out + 1] = name
        out += 2
    end

    _dict_link!(ld, new + 1, f + 1)                 # new[1] = linkValI(&data->arguments[0])
    ld.gstack[new] = dict_functor(ld, length(plan))

    return consPtr(new, TAG_COMPOUND | STG_GLOBAL)
end

# PORT: pl-dict.c put_dict as pl_put_dict3_va
# (PRED_IMPL("put_dict", 3, put_dict, 0))
# DIVERGES: the loop passes the helper a flag `gc` (true on the first pass, false on the retry) that upstream has no use for: upstream's `GLOBAL_OVERFLOW`
# is a real shortage that `makeMoreStackSpace` cures, here the helper's test also fires for a forced collection, which would repeat; `DictOverflow` carries the
# cell count `ensureGlobalSpace(.., ALLOW_GC)` needs (`makeMoreStackSpace(rc, ..)` takes none), and the `Mark` is discarded on every path. The overflow the limit
# raises is `ensureGlobalSpace`'s (the stack grows on demand). The retry itself is upstream's (pl-dict.c:1697): `Mark`, the helper, on `DictOverflow` `Undo`, the
# safe point `put_dict3`, and again from the term references `dt` (the dicts are re-read, no position is held across the collection).
"`put_dict(+New, +DictIn, -DictOut)`: `DictOut` is `DictIn` with the pairs of `New` replacing or extending it (pl-dict.c)."
function pl_put_dict3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    dt = PL_new_term_refs(ld, 2)

    if get_create_dict_ex(ld, A2, dt + 0) && get_create_dict_ex(ld, A1, dt + 1)
        gc = true                                   # the first pass may report the overflow
        while true                                  # retry:
            m = Mark(ld)                            # Mark(fli_context->mark)
            _, d0, _ = _deref_loc(ld, -(dt + 0 + 1))
            _, d1, _ = _deref_loc(ld, -(dt + 1 + 1))
            f2 = valPtr(d1)
            arity = arityFunctor(ld.functors, ld.gstack[f2])

            new = put_dict(ld, d0, arity ÷ 2, f2 + 2, gc)   # &f2->arguments[1]
            if new isa DictOverflow
                Undo!(ld, m)                        # Undo(fli_context->mark)
                DiscardMark(ld, m)
                ensureGlobalSpace(ld, new.n, ALLOW_GC, :put_dict3) || return FFALSE   # G1-GC safe point: put_dict3
                gc = false
                continue                            # goto retry
            end
            DiscardMark(ld, m)
            if new !== nothing
                t = PL_new_term_ref(ld)
                ld.slots[t + 1] = new
                return PL_unify(ld, A3, t) ? FTRUE : FFALSE
            end
            break
        end
    end

    return FFALSE
end

# ── select_dict/3, get_dict/3 (part 5d) ───────────────────────────────────────────────────────────

# ORIGINAL (BOOTPRED): pl-atom.ih `ATOM_dyndict` (generated from src/ATOMS): the tag of a dict made from others (select_dict/3's rest).
"The atom word of `dyndict` (pl-atom.ih `ATOM_dyndict`): the same in every database."
const ATOM_dyndict = builtin_atom("dyndict")

# ORIGINAL (BOOTPRED): pl-dict.c `Word` pointer arguments as LOCATIONS: `_dict_unify_key` is `PL_unify_atomic(t, w)` for a key WORD
# `w` (an atom or a small integer: `PL_unify_atomic` here takes an atomic term, not a word). A variable is bound to it;
# anything else is equal to it only as the same word (an atom's word is unique, a small integer is tagged in place).
"Unify the term reference `t` with the dict key word `w` (pl-fli.c `PL_unify_atomic` on a word)."
function _dict_unify_key(ld::PL_local_data, t::term_t, w::word)::Bool
    k, c, q = _deref_loc(ld, -(t + 1))
    if k == DU_CELL || k == DU_ATTVAR
        bindConst(ld, q, w)
        return true
    end

    return c == w
end

# ── reload support: the dicts inside a clause's VM code (pl-dict.c resortDictsInClause) ──────────────────────────────────────

# PORT: pl-dict.c fix_firstvars
# DIVERGES: `start` and `stop` are positions in the code (`Code{T}`: the vector and an index), `stop` upstream's `end`; the
# operand of a variable instruction is the same word as upstream's (`VAROFFSET`). Upstream's `DEBUG(MSG_DICT, ...)` line is not
# kept. The swap is upstream's: the opcode of the later `*FIRSTVAR` goes to the earlier instruction and the earlier opcode to
# the later one, the operand words stay where they are.
"Make the first occurrence of each variable of the code range `start`..`stop` the `*FIRSTVAR` one again after a reorder (pl-dict.c)."
function fix_firstvars(
    gd::PL_global_data{T}, start::Code{T}, stop::Code{T}
)::Nothing where {T}
    codes = start.codes
    PC = start
    while PC.pc < stop.pc
        op = fetchop(gd, PC)
        firstop = code(0)
        var = code(0)
        search = true
        if op == B_VAR0 || op == B_VAR1 || op == B_VAR2
            var = VAROFFSET(Int(op - B_VAR0))
            firstop = B_FIRSTVAR
        elseif op == B_VAR
            var = codes[PC.pc + 1]
            firstop = B_FIRSTVAR
        elseif op == B_ARGVAR
            var = codes[PC.pc + 1]
            firstop = B_ARGFIRSTVAR
        elseif op == H_VAR
            var = codes[PC.pc + 1]
            firstop = H_FIRSTVAR
        else
            search = false
        end

        if search                                         # find_first:
            pc = PC
            while pc.pc < stop.pc
                op2 = fetchop(gd, pc)
                if op2 == firstop && codes[pc.pc + 1] == var
                    codes[PC.pc] = codes[pc.pc]         # *PC = *pc
                    codes[pc.pc] = op                   # *pc = encode(op)
                end
                pc = stepPC(gd, pc)
            end
        end
        PC = stepPC(gd, PC)
    end

    return nothing
end

# PORT: pl-dict.c resortDictsInCodes
# DIVERGES: `ld` is passed (the functor table that names the functor of a `*_FUNCTOR` operand: upstream's `valueFunctor(w)`);
# `PC` and `stop` are positions in the code (`Code{T}`); the key of an `H_ATOM`/`B_ATOM` is the atom WORD its packed operand
# names (`atom_operand_word`; upstream: the operand, the atom handle), an opaque literal (no word) is no key, so the code is
# "not a dict" there, as for any other instruction; the key of an `H_SMALLINT`/`B_SMALLINT` is its operand, the tagged word.
# `skipArgs` returns the `h_void` it updates; the key-value ranges are collected in a vector (no `KV_PREALOCATED` or
# `C_PREALLOCATED` buffers, and no `PL_no_memory` answer); Julia's `sort!` is stable where `qsort` is not (the two name the same
# key for a duplicate, and `fix_firstvars` makes no difference to it).
"Re-sort the key-value code ranges of the dicts in the code range `PC`..`stop`; false when memory runs out, else true (pl-dict.c)."
function resortDictsInCodes(
    ld::PL_local_data{T}, PC::Code{T}, stop::Code{T}
)::Bool where {T}
    gd = _query_gd(ld)
    codes = PC.codes
    while PC.pc < stop.pc
        op = fetchop(gd, PC)
        if op == H_RFUNCTOR || op == H_FUNCTOR || op == B_RFUNCTOR || op == B_FUNCTOR
            w = functor_operand_word(codes[PC.pc + 1])
            arity = arityFunctor(ld.functors, w)
            if nameFunctor(ld.functors, w) == ATOM_dict && arity > 1 && arity % 2 == 1
                fields = arity ÷ 2
                kv_pos = kv_code[]
                h_void = 0

                PC = stepPC(gd, PC)                         # skip *_FUNCTOR
                if fetchop(gd, PC) == H_VOID_N               # deal with _{key:_, ...}
                    @assert codes[PC.pc + 1] == code(2)
                    codes[PC.pc] = H_VOID
                    codes[PC.pc + 1] = H_VOID
                end
                PC, h_void = skipArgs(gd, PC, 1, h_void)    # skip the type
                fields_start = PC

                for _ in 1:fields
                    PCv = PC
                    fstart = PC.pc - fields_start.pc
                    PC, h_void = skipArgs(gd, PC, 1, h_void)    # skip value

                    kop = fetchop(gd, PC)
                    key = word(0)
                    if kop == H_ATOM || kop == B_ATOM
                        key = atom_operand_word(codes[PC.pc + 1])
                        key == 0 && return true         # an opaque literal: not a dict
                    elseif kop == H_SMALLINT || kop == B_SMALLINT
                        key = word(codes[PC.pc + 1])
                    else
                        return true                     # not a dict
                    end

                    resortDictsInCodes(ld, PCv, PC) || return false

                    PC = stepPC(gd, PC)                     # skip key
                    push!(kv_pos, kv_code(key, fstart, PC.pc - fields_start.pc - fstart))
                end

                sort!(kv_pos; lt=(a, b) -> cmp_kv_pos(a, b) < 0)    # qsort(kv_pos, fields, ..., cmp_kv_pos)
                c_tmp = codes[(fields_start.pc):(PC.pc - 1)]        # memcpy(c_tmp, fields_start, ...)
                fs = fields_start.pc
                for kv in kv_pos
                    copyto!(codes, fs, c_tmp, kv.start + 1, kv.len)
                    fs += kv.len
                end

                fix_firstvars(gd, fields_start, PC)
            end
        end
        PC = stepPC(gd, PC)
    end

    return true
end

# PORT: pl-dict.c resortDictsInClause
# DIVERGES: `ld` is passed (see `resortDictsInCodes`).
"Re-sort the contents of the dicts in the VM code of `clause` (pl-dict.c); false when memory runs out."
function resortDictsInClause(ld::PL_local_data{T}, clause::Clause{T})::Bool where {T}
    PC = Code(clause, 1)
    stop = Code(clause, length(clause.codes) + 1)           # &PC[clause->code_size]
    return resortDictsInCodes(ld, PC, stop)
end

# PORT: pl-dict.c unify_tags
# DIVERGES: `t1` and `t2` are locations; no `flags`: every caller passes `ALLOW_RETCODE`, so the unification is `raw_unify_cells`,
# whose overflow code is the result (as `unify_ptrs_cells` says of such a caller).
"Unify two dict tags; true if either is `dyndict`; an overflow code when a stack is full (pl-dict.c)."
function unify_tags(ld::PL_local_data, t1::Int, t2::Int)::boolex_t
    _, w1, _ = _deref_loc(ld, t1)
    _, w2, _ = _deref_loc(ld, t2)

    if w1 == ATOM_dyndict || w2 == ATOM_dyndict
        return BOOLEX_TRUE
    end

    return raw_unify_cells(ld, t1, t2)              # unify_ptrs(t1, t2, ALLOW_RETCODE)
end

# PORT: pl-dict.c select_dict
# DIVERGES: the result is the new dict's compound word, or upstream's `boolex_t`: `BOOLEX_FALSE` (also when `ensureGlobalSpace` raised the
# overflow) and the overflow code of a unification. The `GLOBAL_OVERFLOW` of the new dict itself is `DictOverflow` (G1-B, `gc` the predicate's first
# pass). The bindings made so far are the predicate's to `Undo`. `keep` is a `Vector{Bool}`,
# not a `bit_vector` on a 256-int buffer; the cells are laid out after the count is known (`allocGlobalCells!`).
"The rest of the dict `from` after the dict `del` was unified with the keys it shares: a `dyndict` dict, else false or an overflow (pl-dict.c)."
function select_dict(
    ld::PL_local_data{T}, del::word, from::word, gc::Bool=false
)::Union{word, DictOverflow, boolex_t} where {T}
    dd = valPtr(del)
    fd = valPtr(from)
    din = dd + 1                                    # dd->arguments
    fin = fd + 1
    dend = din + arityFunctor(ld.functors, ld.gstack[dd])
    fend = fin + arityFunctor(ld.functors, ld.gstack[fd])
    keep = nothing

    # unify the tags
    rc = unify_tags(ld, din, fin)
    rc == BOOLEX_TRUE || return rc

    # advance to first v+k entry
    din += 1
    fin += 1

    i = 0
    while din < dend && fin < fend
        _, d, _ = _deref_loc(ld, din + 1)
        _, f, _ = _deref_loc(ld, fin + 1)

        if d == f                                   # same keys
            rc = raw_unify_cells(ld, din, fin)      # unify_ptrs(din, fin, ALLOW_RETCODE)
            rc == BOOLEX_TRUE || return rc
            din += 2
        elseif d < f
            return BOOLEX_FALSE
        else
            if keep === nothing
                keep = fill(false, arityFunctor(ld.functors, ld.gstack[fd]) ÷ 2)
            end
            keep[i + 1] = true
        end
        i += 1
        fin += 2
    end

    if din == dend                                  # unification succeeded
        nsize = (keep === nothing ? 0 : count(keep)) + (fend - fin) ÷ 2

        _dict_overflow(ld, nsize * 2 + 2, gc) && return DictOverflow(nsize * 2 + 2)
        ensureGlobalSpace(ld, nsize * 2 + 2) || return BOOLEX_FALSE
        out = allocGlobalCells!(ld, nsize * 2 + 2)
        new_dict = consPtr(out, TAG_COMPOUND | STG_GLOBAL)
        ld.gstack[out] = dict_functor(ld, nsize)
        _atom_word!(ld, mk_sym(T, Symbol("#")))                # records the symbol of `dyndict` (text `#`) for readers
        ld.gstack[out + 1] = ATOM_dyndict
        out += 2

        fe = fin
        fin = fd + 2                                # fd->arguments+1
        i = 0
        while fin < fend
            if fin >= fe || (keep !== nothing && keep[i + 1])
                _, f, _ = _deref_loc(ld, fin + 1)
                _dict_link!(ld, out, fin)           # *out++ = linkValI(fin)
                ld.gstack[out + 1] = f              # *out++ = *f
                out += 2
            end
            i += 1
            fin += 2
        end

        return new_dict
    end

    return BOOLEX_FALSE
end

# PORT: pl-dict.c select_dict as pl_select_dict3_va
# (PRED_IMPL("select_dict", 3, select_dict, 0))
# DIVERGES: the loop passes the helper a flag `gc` (true on the first pass, false on the retry; the reason as for `put_dict3`), `DictOverflow` carries the cell
# count for `ensureGlobalSpace(.., ALLOW_GC)`, the `Mark` is discarded on every path, and upstream's `case MEMORY_OVERFLOW: return PL_no_memory()` has no arm
# (the overflow the limit raises is `ensureGlobalSpace`'s). The retry itself is upstream's (pl-dict.c:1877): `Mark` after the dicts are read, `Undo` on the
# overflow, the safe point `select_dict3`, and again from the top (the dicts are re-read from `dt`).
"`select_dict(+Select, +From, -Rest)`: `Select` unifies with the pairs of `From` it names; `Rest` is the others (pl-dict.c)."
function pl_select_dict3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    dt = PL_new_term_refs(ld, 2)

    gc = true                                       # the first pass may report the overflow
    while true                                      # retry:
        get_create_dict_ex(ld, A1, dt + 0) && get_create_dict_ex(ld, A2, dt + 1) || break
        m = Mark(ld)                                # Mark(fli_context->mark)
        _, d0, _ = _deref_loc(ld, -(dt + 0 + 1))
        _, d1, _ = _deref_loc(ld, -(dt + 1 + 1))
        r = select_dict(ld, d0, d1, gc)

        if r isa DictOverflow
            Undo!(ld, m)                            # Undo(fli_context->mark)
            DiscardMark(ld, m)
            ensureGlobalSpace(ld, r.n, ALLOW_GC, :select_dict3) || return FFALSE   # G1-GC safe point: select_dict3
            gc = false
            continue                                # goto retry
        elseif r isa boolex_t
            if r == BOOLEX_FALSE                    # case false: return rc
                DiscardMark(ld, m)
                return FFALSE
            end
            Undo!(ld, m)                            # default: a stack was full in a unification
            DiscardMark(ld, m)
            makeMoreStackSpace(ld, r, ALLOW_GC | ALLOW_SHIFT) || return FFALSE
            continue                                # goto retry
        end
        DiscardMark(ld, m)
        t = PL_new_term_ref(ld)                     # case true
        ld.slots[t + 1] = r
        return PL_unify(ld, A3, t) ? FTRUE : FFALSE
    end

    return FFALSE
end

# PORT: pl-dict.c pl_get_dict
# DIVERGES: `i` is the 0-based index into the ARGUMENTS as upstream's (`f->arguments[i]` is position `f + 1 + i`);
# `exception_term` is `PL_exception(ld, 0) != 0`. `ex` as upstream's: `get_dict/3` is `ex = false`, which raises
# `type_error(dict, …)` for a non-dict (`get_dict_ex(A2, &dict, !ex)`); `$get_dict_ex/3` (`ex = true`) is `pl_get_dict_ex3_va`.
# With a key bound the lookup is one binary search (`dict_lookup_ptr`); with it unbound the
# pairs are enumerated in the dict's (kernel-word) order, `ForeignRedoInt(i)` carrying the index.
"The body of `get_dict/3` (and `\$get_dict_ex/3`): `Value` is the value of `Key` in the dict, or on backtracking every pair (pl-dict.c)."
function pl_get_dict(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, ex::Bool, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    ctl = PL_foreign_control(PL__ctx)
    dict = word(0)
    i = 0

    if ctl == FRG_FIRST_CALL
        d = get_dict_ex(ld, A2, !ex)
        d === nothing && return FFALSE
        dict = d

        k, np, _ = _deref_loc(ld, -(A1 + 1))
        if is_dict_key(np)
            r = dict_lookup_ptr(ld, dict, np)
            if r !== nothing
                return if unify_ptrs_cells(ld, r[1], -(A3 + 1), ALLOW_GC | ALLOW_SHIFT)
                    FTRUE
                else
                    FFALSE
                end
            end

            if ex
                PL_existence_error3(ld, mk_sym(T, :key), A1, A2)
            end
            return FFALSE
        end
        if k == DU_CELL || k == DU_ATTVAR           # canBind(*np)
            i = 1
        else
            if !ex
                PL_type_error(ld, "dict-key", A1)
            end
            return FFALSE
        end
    elseif ctl == FRG_REDO
        i = PL_foreign_context(PL__ctx) + 2
        _, dict, _ = _deref_loc(ld, -(A2 + 1))
    else
        return FTRUE
    end

    # search:
    # DIVERGES: `f` is read from `A2` for every pair, as upstream does since bc05e82f: `unify_ptrs_cells` may collect, which moves the dict.
    arity = arityFunctor(ld.functors, ld.gstack[valPtr(dict)])

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        while i < arity
            _, dict, _ = _deref_loc(ld, -(A2 + 1))          # p = valTermRef(A2); deRef(p); f = valueTerm(*p)
            f = valPtr(dict)
            _, np, _ = _deref_loc(ld, f + 1 + i + 1)        # deRef2(&f->arguments[i+1], np)    TBD: check type
            if unify_ptrs_cells(ld, f + 1 + i, -(A3 + 1), ALLOW_GC | ALLOW_SHIFT) &&
                _dict_unify_key(ld, A1, np)
                PL_close_foreign_frame(ld, fid)

                if i + 2 < arity
                    return PL_retry(i)                      # ForeignRedoInt(i)
                else
                    return FTRUE
                end
            elseif PL_exception(ld, 0) != 0
                PL_close_foreign_frame(ld, fid)
                return FFALSE
            end
            PL_rewind_foreign_frame(ld, fid)
            i += 2
        end
        PL_close_foreign_frame(ld, fid)
    end

    return FFALSE
end

# PORT: pl-dict.c get_dict as pl_get_dict3_va
# (PRED_IMPL("get_dict", 3, get_dict, PL_FA_NONDETERMINISTIC))
"`get_dict(?Key, +Dict, ?Value)`: `Key` is associated with `Value` in `Dict`; with `Key` unbound, every pair (pl-dict.c)."
function pl_get_dict3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_get_dict(ld, PL__t0, PL__ac, false, PL__ctx)
end

# PORT: pl-dict.c get_dict_ex as pl_get_dict_ex3_va
# (PRED_IMPL("get_dict_ex", 3, get_dict_ex, PL_FA_NONDETERMINISTIC); registered as `$get_dict_ex`, pl-dict.c's table)
# DIVERGES: the predicate's name in the registration table is `$get_dict_ex`; the PRED_IMPL name is `get_dict_ex`.
"`\$get_dict_ex(?Key, +Dict, ?Value)`: `get_dict/3` that raises for a missing key and fails for a non-dict (pl-dict.c)."
function pl_get_dict_ex3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_get_dict(ld, PL__t0, PL__ac, true, PL__ctx)
end

# PORT: pl-dict.c get_dict as pl_get_dict5_va
# (PRED_IMPL("get_dict", 5, get_dict, 0))
# DIVERGES: `put_dict` reads global positions, so each pass lays the pair (upstream's `av`, two term references in a row) out as two
# global cells (`_dict_pair_cells!`); the value's term reference is `dt + 1`, the key word is kept as it is. `gc` and `DictOverflow` as
# in `pl_put_dict3_va`. The loop is upstream's (pl-dict.c:1521): the safe point `get_dict5`, and the dict read again from `dt`.
"`get_dict(+Key, +Dict, -Val, -NewVal, -NewDict)`: `Val` is `Key`'s value in `Dict` and `NewDict` has `NewVal` there (pl-dict.c)."
function pl_get_dict5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4, A5 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    dt = PL_new_term_refs(ld, 3)
    av = dt + 1

    key = get_name_ex(ld, A1)
    key === nothing && return FFALSE
    get_create_dict_ex(ld, A2, dt) || return FFALSE
    _, d0, _ = _deref_loc(ld, -(dt + 1))
    r = dict_lookup_ptr(ld, d0, key)
    r === nothing && return FFALSE
    unify_ptrs_cells(ld, r[1], -(A3 + 1), ALLOW_GC | ALLOW_SHIFT) || return FFALSE
    PL_put_term(ld, av, A5)                         # PL_put_term(av+0, A5)

    gc = true                                       # the first pass may report the overflow
    while true                                      # for(;;)
        _, dict, _ = _deref_loc(ld, -(dt + 1))      # *valTermRef(dt)
        new = put_dict(ld, dict, 1, _dict_pair_cells!(ld, av, key), gc)
        if new isa DictOverflow
            ensureGlobalSpace(ld, new.n, ALLOW_GC, :get_dict5) || return FFALSE   # G1-GC safe point: get_dict5
            gc = false
            continue
        end
        new === nothing && return FFALSE
        t = dt + 2
        ld.slots[t + 1] = new
        return PL_unify(ld, A4, t) ? FTRUE : FFALSE
    end
end

# ORIGINAL: upstream's `av` (`*valTermRef(av+1) = key`, `PL_put_term(av+0, value)`) as the two cells in a row `put_dict` reads.
"The pair of the value the term reference `value` holds and the key word `key`, laid out on the global stack; the value cell's position."
function _dict_pair_cells!(ld::PL_local_data, value::term_t, key::word)::Int
    nv = allocGlobalCells!(ld, 2)
    _dict_link!(ld, nv, -(value + 1))
    ld.gstack[nv + 1] = key
    return nv
end

# PORT: pl-dict.c put_dict4
# DIVERGES: the pair, `gc` and `DictOverflow` as in `pl_get_dict5_va`; `Undo` before room is made (as `pl_put_dict3_va`). The retry is
# upstream's (pl-dict.c:1733): the safe point `put_dict4`, and again from the term references `dt`.
"`put_dict(+Key, +Dict0, +Value, -Dict)`: `Dict` is `Dict0` with `Key` added or replaced by `Value` (pl-dict.c)."
function put_dict4(
    ld::PL_local_data{T}, key::term_t, dict::term_t, value::term_t, newdict::term_t
)::foreign_t where {T}
    dt = PL_new_term_refs(ld, 2)
    av = dt + 1

    if get_create_dict_ex(ld, dict, dt)
        k = get_name_ex(ld, key)
        k === nothing && return FFALSE
        PL_put_term(ld, av, value)

        gc = true                                   # the first pass may report the overflow
        while true                                  # retry:
            m = Mark(ld)                            # Mark(fli_context->mark)
            _, d0, _ = _deref_loc(ld, -(dt + 1))
            new = put_dict(ld, d0, 1, _dict_pair_cells!(ld, av, k), gc)
            if new isa DictOverflow
                Undo!(ld, m)                        # Undo(fli_context->mark)
                DiscardMark(ld, m)
                ensureGlobalSpace(ld, new.n, ALLOW_GC, :put_dict4) || return FFALSE   # G1-GC safe point: put_dict4
                gc = false
                continue                            # goto retry
            end
            DiscardMark(ld, m)
            new === nothing && return FFALSE
            t = PL_new_term_ref(ld)
            ld.slots[t + 1] = new
            return PL_unify(ld, newdict, t) ? FTRUE : FFALSE
        end
    end

    return FFALSE
end

# PORT: pl-dict.c put_dict as pl_put_dict4_va
# (PRED_IMPL("put_dict", 4, put_dict, 0))
"`put_dict(+Key, +DictIn, +Value, -DictOut)`: `DictOut` is `DictIn` with `Key` set to `Value` (pl-dict.c)."
function pl_put_dict4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return put_dict4(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
end

# PORT: pl-dict.c setdict
# DIVERGES: `dict_lookup_ptr` returns the pair's index `m` (1-based) beside the value position; the value is argument
# `2*m` of the dict compound (upstream's `arg*2`), the argument number `setarg` takes. The type check of the dict comes
# before the check of the key, as upstream's `&&` order.
"The body of `b_set_dict/3`, `nb_set_dict/3` and `nb_link_dict/3`: assign `value` to the value cell of `key` in `dict`, as `flags` say (pl-dict.c)."
function setdict(
    ld::PL_local_data{T}, key::term_t, dict::term_t, value::term_t, flags::UInt32
)::Bool where {T}
    m = get_dict_ex(ld, dict, true)
    m === nothing && return false
    k = get_name_ex(ld, key)
    k === nothing && return false

    r = dict_lookup_ptr(ld, m, k)
    if r !== nothing
        return setarg(ld, r[2] * 2, dict, value, flags)
    end

    PL_existence_error3(ld, mk_sym(T, :key), key, dict)
    return false
end

# PORT: pl-dict.c b_set_dict as pl_b_set_dict3_va
# (PRED_IMPL("b_set_dict", 3, b_set_dict, 0))
"`b_set_dict(+Key, !Dict, +Value)`: backtrackable destructive assignment of the value of `Key`, similar to `setarg/3` (pl-dict.c)."
function pl_b_set_dict3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ok = setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_BACKTRACKABLE)
    return ok ? FTRUE : FFALSE
end

# PORT: pl-dict.c nb_set_dict as pl_nb_set_dict3_va
# (PRED_IMPL("nb_set_dict", 3, nb_set_dict, 0))
"`nb_set_dict(+Key, !Dict, +Value)`: destructive assignment of a duplicate of `Value`, NOT undone on backtracking (pl-dict.c)."
function pl_nb_set_dict3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, UInt32(0)) ? FTRUE : FFALSE
end

# PORT: pl-dict.c nb_link_dict as pl_nb_link_dict3_va
# (PRED_IMPL("nb_link_dict", 3, nb_link_dict, 0))
"`nb_link_dict(+Key, !Dict, +Value)`: as `nb_set_dict/3` without duplicating `Value` (pl-dict.c)."
function pl_nb_link_dict3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_LINK) ? FTRUE : FFALSE
end

# PORT: SWI-Prolog.h PL_FOR_DICT_SORTED
"`PL_for_dict`' flag: the pairs are visited in the standard order of terms of their keys (SWI-Prolog.h)."
const PL_FOR_DICT_SORTED = Int(0x1)

# PORT: pl-dict.c pl_dict_pairs
"The number of key-value pairs of the dict the term reference `dict` holds (pl-dict.c)."
function pl_dict_pairs(ld::PL_local_data, dict::term_t)::Int
    _, w, _ = _deref_loc(ld, -(dict + 1))
    return arityFunctor(ld.functors, ld.gstack[valPtr(w)]) ÷ 2
end

# PORT: pl-dict.c cmp_dict_index
# DIVERGES: `f` is the position of the dict's functor cell (upstream's `ctx->data`, the first pair, through `ctx`) and
# `ip1`, `ip2` are pair indexes from 0; the keys are compared by `compareStandard_cells` (numbers before atoms,
# integers by value, atoms by `compareAtoms`), which is upstream's order for two atoms and for two integers. For an
# integer against an atom upstream reads `valInt` of the atom's word (its handle) in the integer branch, so it puts
# the integer first only while the integer is below the handle; the kernel always puts numbers first.
"Compare the keys of pairs `ip1` and `ip2` of the dict at `f` in the standard order (pl-dict.c `cmp_dict_index`)."
function cmp_dict_index(ld::PL_local_data, f::Int, ip1::Int, ip2::Int)::Int
    return compareStandard_cells(ld, f + 3 + 2 * ip1, f + 3 + 2 * ip2, false)
end

# PORT: pl-dict.c pl_dict_sort_indexes
# DIVERGES: the result is the vector of the pair indexes (0-based) in the standard order of their keys, where upstream
# fills a caller buffer through `sort_r(…, cmp_dict_index, …)`; the keys are atoms or small integers and the standard
# order (numbers before atoms, integers by value, atoms by `compareAtoms`) is `cmp_dict_index`'s, so the comparison is
# `compareStandard_cells` on the key cells.
"The pair indexes of the dict `dict` holds, in the standard order of terms of the keys (pl-dict.c)."
function pl_dict_sort_indexes(ld::PL_local_data, dict::term_t, pairs::Int)::Vector{Int}
    _, w, _ = _deref_loc(ld, -(dict + 1))
    f = valPtr(w)
    indexes = collect(0:(pairs - 1))
    sort!(indexes; lt=(a, b) -> cmp_dict_index(ld, f, a, b) < 0)

    return indexes
end

# PORT: pl-dict.c pl_dict_pair
# DIVERGES: `indexes` is `nothing` for upstream's NULL. The key is put in `av+0`, the value in `av+1` as `linkValI`
# reads the cells (`_slot_from_cell!`).
"Put the key and the value of the `i`-th pair (0-based, in the order `indexes` gives) of `dict` in `av+0`, `av+1` (pl-dict.c)."
function pl_dict_pair(
    ld::PL_local_data, dict::term_t, indexes::Union{Nothing, Vector{Int}}, i::Int,
    av::term_t
)::Nothing
    _, w, _ = _deref_loc(ld, -(dict + 1))
    f = valPtr(w)
    in_ = (indexes === nothing ? i : indexes[i + 1]) * 2 + 1
    _slot_from_cell!(ld, av + 0 + 1, f + 1 + in_ + 1)       # *valTermRef(av+0) = linkValI(&f->arguments[in+1])
    _slot_from_cell!(ld, av + 1 + 1, f + 1 + in_)           # *valTermRef(av+1) = linkValI(&f->arguments[in])

    return nothing
end

# PORT: pl-dict.c pl_for_dict
# DIVERGES: `func` and `closure` are type parameters (upstream's function pointer and its `void *closure`), so that the call
# is specialised and not a runtime dispatch; `func(key, value, closure, last)` returns 0 to go on, and takes `last`
# (true on the final pair) as a fourth argument.
"Run `func(key, value, closure, last)` on each pair of `dict` until it returns non-zero, that value (pl-dict.c)."
function pl_for_dict(
    ld::PL_local_data, dict::term_t, func::F, closure::C, flags::Int
)::Int where {F, C}
    av = PL_new_term_refs(ld, 2)
    pairs = pl_dict_pairs(ld, dict)
    indexes =
        (flags & PL_FOR_DICT_SORTED) != 0 ? pl_dict_sort_indexes(ld, dict, pairs) : nothing
    rc = 0

    i = 0
    while i < pairs
        pl_dict_pair(ld, dict, indexes, i, av)
        i += 1
        rc = func(av + 0, av + 1, closure, i == pairs)
        rc != 0 && break
    end

    return rc
end

# PORT: pl-dict.c dict_helper
# DIVERGES: the local data is a field (upstream's `GET_LD` reads the thread's); the three fields are type parameters so that
# the callback is called through a concrete type, as `pl_for_dict`'s own are.
"The closure `PL_for_dict` hands to `pl_for_dict`: the public callback, its closure and the local data (pl-dict.c)."
struct dict_helper{L, F, C}
    ld::L
    func::F
    closure::C
end

# PORT: pl-dict.c public_for_dict_helper
# DIVERGES: the argument order is the one `pl_for_dict` calls its callback with, `(key, value, closure, last)`; the public
# callback gets the local data first, `func(ld, key, value, closure)`, where upstream's reads it from the thread.
"The callback `PL_for_dict` gives `pl_for_dict`: the public callback on the pair, without `last` (pl-dict.c)."
public_for_dict_helper(key::term_t, value::term_t, h::dict_helper, ::Bool)::Int =
    h.func(h.ld, key, value, h.closure)

# PORT: pl-dict.c PL_for_dict
"Run `func(ld, key, value, closure)` on each pair of `dict` until it returns non-zero, that value (pl-dict.c, FLI)."
function PL_for_dict(
    ld::PL_local_data, dict::term_t, func::F, closure::C, flags::Int
)::Int where {F, C}
    h = dict_helper(ld, func, closure)

    return pl_for_dict(ld, dict, public_for_dict_helper, h, flags)
end

# PORT: pl-dict.c PL_get_dict_key
# DIVERGES: no `valid_dict_key`/`valid_term_t` checks (`O_DEBUG` only upstream); `key` is the atom's (or the small
# integer's) word; the value's slot is set from the cell as `linkValI` does (`_slot_from_cell!`).
"Put the value of `key` in the dict `dict` holds into `value`; false when `dict` is no dict or has no `key` (pl-dict.c, FLI)."
function PL_get_dict_key(
    ld::PL_local_data{T}, key::word, dict::term_t, value::term_t
)::Bool where {T}
    d = get_dict_ex(ld, dict, false)
    d === nothing && return false

    r = dict_lookup_ptr(ld, d, key)
    if r !== nothing
        _slot_from_cell!(ld, value + 1, r[1])       # *valTermRef(value) = linkValI(vp)
        return true
    end

    return false
end

# ORIGINAL (BOOTPRED-dict): the closure of `dict_pairs/3`'s `put_pair` callback (pl-dict.c's `put_pair_closure`-style
# `void *closure`): the local data and the `head`, `tail`, `tmp` term references, as a concrete type for `pl_for_dict`.
"The closure `dict_pairs/3` hands to `pl_for_dict`: the local data and the term references `put_pair` fills."
struct PutPairClosure{T}
    ld::PL_local_data{T}
    head::term_t
    tail::term_t
    tmp::term_t
end

# PORT: pl-dict.c put_pair
# DIVERGES: the closure's `head`, `tail`, `tmp` term references and the local data are passed as `put_pair_cb`'s `PutPairClosure`.
"Append `key-value` to the list under construction: `tmp` the pair, `tail` the open tail, `head` its new head (pl-dict.c)."
function put_pair(
    ld::PL_local_data{T}, key::term_t, value::term_t, head::term_t, tail::term_t,
    tmp::term_t
)::Int where {T}
    if PL_cons_functor(ld, tmp, _err_functor(ld, :-, 2), key, value) &&
        PL_unify_list_ex(ld, tail, head, tail) &&
        PL_unify(ld, head, tmp)
        return 0
    end

    return -1
end

# ORIGINAL (BOOTPRED-dict): `put_pair` in the callback form `pl_for_dict` calls (upstream's `func(key, value, closure)`).
"The callback `dict_pairs/3` gives `pl_for_dict`: `put_pair` on the closure's term references (pl-dict.c)."
put_pair_cb(key::term_t, value::term_t, c::PutPairClosure, ::Bool)::Int =
    put_pair(c.ld, key, value, c.head, c.tail, c.tmp)

# PORT: pl-dict.c dict_pairs as pl_dict_pairs3_va
# (PRED_IMPL("dict_pairs", 3, dict_pairs, 0))
"`dict_pairs(?Dict, ?Tag, ?Pairs)`: `Pairs` are the `Key-Value` pairs of `Dict` in standard order of the keys; also creates (pl-dict.c)."
function pl_dict_pairs3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    if !PL_is_variable(ld, A1)
        dict = PL_new_term_ref(ld)

        if get_create_dict_ex(ld, A1, dict)
            tail = PL_copy_term_ref(ld, A3)
            head = PL_new_term_refs(ld, 2)
            tmp = head + 1

            if _PL_get_arg(ld, 1, dict, tmp) &&
                PL_unify(ld, tmp, A2) &&
                pl_for_dict(
                    ld, dict, put_pair_cb, PutPairClosure(ld, head, tail, tmp),
                    PL_FOR_DICT_SORTED
                ) == 0
                return PL_unify_nil_ex(ld, tail) ? FTRUE : FFALSE
            end

            return FFALSE
        end
    else
        m = PL_new_term_ref(ld)

        if PL_get_dict_ex(ld, A3, A2, m, DICT_GET_PAIRS)
            return PL_unify(ld, A1, m) ? FTRUE : FFALSE
        end
    end

    return FFALSE
end

# PORT: pl-dict.c del_dict
# DIVERGES: the result is the new dict's compound word, `nothing` for the overflow `ensureGlobalSpace` raised, `DictOverflow` for upstream's
# `GLOBAL_OVERFLOW` (G1-B: `gc` is the predicate's first pass); the pairs kept are planned first and laid out at their exact size (as `put_dict`). `dict` is the dict's
# compound word, `key` a key word.
"The dict `dict` without the pair of key `key`, tag and the other pairs kept (pl-dict.c)."
function del_dict(
    ld::PL_local_data{T}, dict::word, key::word, gc::Bool=false
)::Union{Nothing, word, DictOverflow} where {T}
    f = valPtr(dict)
    arity = arityFunctor(ld.functors, ld.gstack[f])

    @assert arity % 2 == 1

    _dict_overflow(ld, 1 + arity - 2, gc) && return DictOverflow(1 + arity - 2)
    ensureGlobalSpace(ld, 1 + arity - 2) || return nothing

    keep = Tuple{Int, word}[]                       # (value position, key word)
    in_ = f + 2                                     # data->arguments+1
    in_end = in_ + arity - 1
    while in_ < in_end
        _, i_name, _ = _deref_loc(ld, in_ + 1)
        if i_name != key
            push!(keep, (in_, i_name))
        end
        in_ += 2
    end

    new = allocGlobalCells!(ld, 2 + 2 * length(keep))
    out = new + 2                                   # functor, tag
    for (vpos, name) in keep
        _dict_link!(ld, out, vpos)                  # *out++ = linkValI(in)
        ld.gstack[out + 1] = name
        out += 2
    end

    _dict_link!(ld, new + 1, f + 1)                 # new[1] = linkValI(&data->arguments[0])  tag
    ld.gstack[new] = dict_functor(ld, length(keep)) # arity

    return consPtr(new, TAG_COMPOUND | STG_GLOBAL)
end

# PORT: pl-dict.c del_dict as pl_del_dict4_va
# (PRED_IMPL("del_dict", 4, del_dict, 0))
# DIVERGES: the foreign frame is closed on every path (upstream's is closed by the predicate's exit); the loop passes the helper a flag `gc` (true on
# the first pass, false on the retry; the reason as for `put_dict3`) and `DictOverflow` carries the cell count. The retry itself is upstream's
# (pl-dict.c:1836): the `retry:` label after the frame, the safe point `del_dict4`, the frame rewound, everything re-read from `mt` and the argument.
"`del_dict(+Key, +DictIn, ?Value, -DictOut)`: `Key-Value` is in `DictIn`, `DictOut` has all its keys but `Key` (pl-dict.c)."
function pl_del_dict4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    mt = PL_new_term_ref(ld)
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return FFALSE
    rc = false

    gc = true                                       # the first pass may report the overflow
    while true                                      # retry:
        get_create_dict_ex(ld, A2, mt) || break
        key = get_name_ex(ld, A1)
        key === nothing && break
        _, d0, _ = _deref_loc(ld, -(mt + 1))
        r = dict_lookup_ptr(ld, d0, key)
        r === nothing && break
        unify_ptrs_cells(ld, r[1], -(A3 + 1), ALLOW_GC | ALLOW_SHIFT) || break
        _, d, _ = _deref_loc(ld, -(mt + 1))         # *valTermRef(mt): a collection moves the dict
        new = del_dict(ld, d, key, gc)
        if new isa DictOverflow
            ensureGlobalSpace(ld, new.n, ALLOW_GC, :del_dict4) || break   # G1-GC safe point: del_dict4
            PL_rewind_foreign_frame(ld, fid)
            gc = false
            continue                                # goto retry
        end
        new === nothing && break
        t = PL_new_term_ref(ld)
        ld.slots[t + 1] = new
        rc = PL_unify(ld, A4, t)
        break
    end
    PL_close_foreign_frame(ld, fid)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-dict.c partial_unify_dict
# DIVERGES: `dict1`, `dict2` are the dicts' compound words.
"Unify all common elements of the two dicts, tags included; an overflow code when a stack is full (pl-dict.c)."
function partial_unify_dict(ld::PL_local_data, dict1::word, dict2::word)::boolex_t
    d1 = valPtr(dict1)
    d2 = valPtr(dict2)
    in1 = d1 + 1                                    # d1->arguments
    in2 = d2 + 1
    end1 = in1 + arityFunctor(ld.functors, ld.gstack[d1])
    end2 = in2 + arityFunctor(ld.functors, ld.gstack[d2])

    rc = unify_tags(ld, in1, in2)                   # unify the tags
    rc == BOOLEX_TRUE || return rc

    in1 += 1                                        # advance to first v+k entry
    in2 += 1

    while in1 < end1 && in2 < end2
        _, n1, _ = _deref_loc(ld, in1 + 1)
        _, n2, _ = _deref_loc(ld, in2 + 1)
        if n1 == n2
            rc = raw_unify_cells(ld, in1, in2)      # unify_ptrs(in1, in2, ALLOW_RETCODE)
            rc == BOOLEX_TRUE || return rc
            in1 += 2
            in2 += 2
        elseif n1 < n2
            in1 += 2
        else
            in2 += 2
        end
    end

    return BOOLEX_TRUE
end

# PORT: pl-dict.c unify_left_dict
# DIVERGES: as `partial_unify_dict`.
"Demand `del` to be a sub-dict of `from`, unifying the values of the keys they share; an overflow code when a stack is full (pl-dict.c)."
function unify_left_dict(ld::PL_local_data, del::word, from::word)::boolex_t
    dd = valPtr(del)
    fd = valPtr(from)
    din = dd + 1                                    # dd->arguments
    fin = fd + 1
    dend = din + arityFunctor(ld.functors, ld.gstack[dd])
    fend = fin + arityFunctor(ld.functors, ld.gstack[fd])

    rc = unify_tags(ld, din, fin)                   # unify the tags
    rc == BOOLEX_TRUE || return rc

    din += 1                                        # advance to first v+k entry
    fin += 1

    while din < dend && fin < fend
        _, d, _ = _deref_loc(ld, din + 1)
        _, f, _ = _deref_loc(ld, fin + 1)

        if d == f                                   # same keys
            rc = raw_unify_cells(ld, din, fin)      # unify_ptrs(din, fin, ALLOW_RETCODE)
            rc == BOOLEX_TRUE || return rc
            din += 2
            fin += 2
        elseif d < f
            return BOOLEX_FALSE
        else
            fin += 2
        end
    end

    return din == dend ? BOOLEX_TRUE : BOOLEX_FALSE
end

# PORT: pl-dict.c :< as pl_unify_left_dict2_va
# (PRED_IMPL(":<", 2, unify_left_dict, 0))
# DIVERGES: the `Mark` is discarded on every path; no arm for `MEMORY_OVERFLOW` (Julia's `OutOfMemoryError`).
"`Select :< From`: every key of `Select` is in `From` and the values unify (pl-dict.c)."
function pl_unify_left_dict2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    dt = PL_new_term_refs(ld, 2)

    while true                                      # retry:
        get_create_dict_ex(ld, PL__t0, dt + 0) &&
            get_create_dict_ex(ld, PL__t0 + 1, dt + 1) || break
        m = Mark(ld)                                # Mark(fli_context->mark)
        _, d0, _ = _deref_loc(ld, -(dt + 0 + 1))
        _, d1, _ = _deref_loc(ld, -(dt + 1 + 1))
        rc = unify_left_dict(ld, d0, d1)
        if Int(rc) >= 0                             # case true: case false: return rc
            DiscardMark(ld, m)
            return rc == BOOLEX_TRUE ? FTRUE : FFALSE
        end
        Undo!(ld, m)
        DiscardMark(ld, m)
        makeMoreStackSpace(ld, rc, ALLOW_GC | ALLOW_SHIFT) || return FFALSE
    end                                             # goto retry

    return FFALSE
end

# PORT: pl-dict.c >:< as pl_punify_dict2_va
# (PRED_IMPL(">:<", 2, punify_dict, 0))
"`Dict1 >:< Dict2`: the values of the keys the two dicts share unify (pl-dict.c)."
function pl_punify_dict2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    dt = PL_new_term_refs(ld, 2)

    while true                                      # retry:
        get_create_dict_ex(ld, PL__t0, dt + 0) &&
            get_create_dict_ex(ld, PL__t0 + 1, dt + 1) || break
        _, d0, _ = _deref_loc(ld, -(dt + 0 + 1))
        _, d1, _ = _deref_loc(ld, -(dt + 1 + 1))
        rc = partial_unify_dict(ld, d0, d1)
        Int(rc) >= 0 && return rc == BOOLEX_TRUE ? FTRUE : FFALSE    # case true: case false: return rc
        makeMoreStackSpace(ld, rc, ALLOW_GC | ALLOW_SHIFT) || return FFALSE
    end                                             # goto retry

    return FFALSE
end

# PORT: pl-dict.c copy_keys_dict
# DIVERGES: the result is the new dict's compound word, `nothing` for the overflow `ensureGlobalSpace` raised, `DictOverflow` for upstream's
# `GLOBAL_OVERFLOW` (G1-B: `gc` is `unify_dict_copy`'s first pass); `dict` is the dict's compound word.
"A new dict with the keys of `dict`, its tag and all values fresh variables (pl-dict.c)."
function copy_keys_dict(
    ld::PL_local_data, dict::word, gc::Bool=false
)::Union{Nothing, word, DictOverflow}
    f = valPtr(dict)
    arity = arityFunctor(ld.functors, ld.gstack[f])

    _dict_overflow(ld, 1 + arity, gc) && return DictOverflow(1 + arity)
    ensureGlobalSpace(ld, 1 + arity) || return nothing

    new = allocGlobalCells!(ld, 1 + arity)
    out = new
    ld.gstack[out] = ld.gstack[f]                   # copy C'dict functor
    out += 1
    ld.gstack[out] = word(0)                        # set tag to var
    out += 1
    in_ = f + 2                                     # data->arguments+1
    in_end = in_ + arity - 1

    while in_ < in_end
        _, i_name, _ = _deref_loc(ld, in_ + 1)
        ld.gstack[out] = word(0)                    # setVar(*out++)
        ld.gstack[out + 1] = i_name
        out += 2
        in_ += 2
    end

    return consPtr(new, TAG_COMPOUND | STG_GLOBAL)
end

# PORT: pl-dict.c same_keys_dict
"Whether the dicts `dict1` and `dict2` have the same functor and the same keys (pl-dict.c)."
function same_keys_dict(ld::PL_local_data, dict1::word, dict2::word)::Bool
    f1 = valPtr(dict1)
    f2 = valPtr(dict2)
    arity = arityFunctor(ld.functors, ld.gstack[f1])

    if ld.gstack[f1] != ld.gstack[f2]
        return false
    end

    d1 = f1 + 2                                     # data1->arguments+1
    d2 = f2 + 2
    dend = d1 + arity - 1

    while d1 < dend
        _, k1, _ = _deref_loc(ld, d1 + 1)
        _, k2, _ = _deref_loc(ld, d2 + 1)
        if k1 != k2
            return false
        end
        d1 += 2
        d2 += 2
    end

    return true
end

# PORT: pl-dict.c unify_dict_copy
# DIVERGES: the loop passes the helper a flag `gc` (true on the first pass, false on the retry; the reason as for `put_dict3`) and `DictOverflow` carries the
# cell count for `ensureGlobalSpace(.., ALLOW_GC)`; `dict` is the compound word. The `for(;;)` loop itself is upstream's (pl-dict.c:1629): on the overflow the safe
# point `copy_keys_dict` (`makeMoreStackSpace`), and `dict` is reloaded from `dt` (a collection moves it).
"Unify `t` with a copy of the keys of `dict` (fresh tag and values); `dt` is the term reference of `dict` (pl-dict.c)."
function unify_dict_copy(
    ld::PL_local_data{T}, t::term_t, dt::term_t, dict::word
)::Bool where {T}
    tmp = PL_new_term_ref(ld)
    gc = true                                       # the first pass may report the overflow
    while true                                      # for(;;)
        copy = copy_keys_dict(ld, dict, gc)
        if copy isa DictOverflow
            ensureGlobalSpace(ld, copy.n, ALLOW_GC, :copy_keys_dict) || return false   # G1-GC safe point: copy_keys_dict
            gc = false
            _, dict, _ = _deref_loc(ld, -(dt + 1))  # p = valTermRef(dt); deRef(p); dict = *p
            continue
        end
        copy === nothing && return false
        ld.slots[tmp + 1] = copy
        return PL_unify(ld, tmp, t)
    end
end

# PORT: pl-dict.c dict_same_keys as pl_dict_same_keys2_va
# (PRED_IMPL("dict_same_keys", 2, dict_same_keys, 0))
"`dict_same_keys(?Dict1, ?Dict2)`: both dicts have the same keys; an unbound one is made a copy of the other's keys (pl-dict.c)."
function pl_dict_same_keys2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    k1, d1, _ = _deref_loc(ld, -(A1 + 1))
    k2, d2, _ = _deref_loc(ld, -(A2 + 1))

    if is_dict_term(ld, k1, d1)
        if is_dict_term(ld, k2, d2)
            return same_keys_dict(ld, d1, d2) ? FTRUE : FFALSE
        elseif k2 == DU_CELL || k2 == DU_ATTVAR     # canBind(*d2)
            return unify_dict_copy(ld, A2, A1, d1) ? FTRUE : FFALSE
        else
            return PL_type_error(ld, "dict", A2) ? FTRUE : FFALSE
        end
    elseif is_dict_term(ld, k2, d2)
        if k1 == DU_CELL || k1 == DU_ATTVAR         # canBind(*d1)
            return unify_dict_copy(ld, A1, A2, d2) ? FTRUE : FFALSE
        else
            return PL_type_error(ld, "dict", A1) ? FTRUE : FFALSE
        end
    end

    return PL_type_error(ld, "dict", A1) ? FTRUE : FFALSE
end

# PORT: pl-dict.c get_dict_kv
# DIVERGES: `PL_is_functor(dict, f->definition)` (a functor WORD) is the dereferenced compound word's functor cell compared.
# (SYNC3, bc05e82f: upstream now keeps `functor_t df = functorTerm(*p)` instead of `Functor f` so that the functor survives
# a stack shift in `PL_is_functor(dict, df)`; `fw` below is that functor word already.)
"The `Index`-th key and the values of the dicts at `t0+1…` for `\$get_dict_kv` of `arity` (pl-dict.c)."
function get_dict_kv(ld::PL_local_data{T}, t0::term_t, arity::Int)::Bool where {T}
    i = PL_get_size_ex(ld, t0)
    (i === nothing || i == 0) && return false

    k, w, _ = _deref_loc(ld, -(t0 + 1 + 1))
    if k == DU_WORD && _is_gcompound(w)
        fw = ld.gstack[valPtr(w)]
        darity = arityFunctor(ld.functors, fw)

        if !is_dict_functor(ld, fw)
            return PL_type_error(ld, "dict", t0 + 1)
        end

        if i > darity ÷ 2
            return false
        end
        i -= 1

        dict_count = (arity - 2) ÷ 2
        key_arg = t0 + 1 + dict_count
        value = PL_new_term_ref(ld)
        key = PL_new_term_ref(ld)

        for di in 0:(dict_count - 1)
            dict = t0 + 1 + di

            if di > 0
                dk, dw, _ = _deref_loc(ld, -(dict + 1))
                if !(dk == DU_WORD && _is_gcompound(dw) && ld.gstack[valPtr(dw)] == fw)    # !PL_is_functor(dict, f->definition)
                    if !PL_is_dict(ld, dict)
                        return PL_type_error(ld, "dict", dict)
                    else
                        return PL_domain_error(ld, "compatible_dict", dict)
                    end
                end
            end
            _PL_get_arg(ld, 2 + i * 2, dict, value)
            _PL_get_arg(ld, 3 + i * 2, dict, key)

            if !PL_unify(ld, key_arg, key)
                if di == 0
                    return false
                end
                return PL_domain_error(ld, "compatible_dict", dict)
            end

            if !PL_unify(ld, key_arg + 1 + di, value)
                return false
            end
        end

        return true
    end

    return PL_type_error(ld, "dict", t0 + 1)
end

# PORT: pl-dict.c get_dict_kv as pl_get_dict_kv4_va
# (PRED_IMPL("$get_dict_kv", 4, get_dict_kv, 0))
"`\$get_dict_kv(+Index, +Dict, -K, -V)`: the `Index`-th key and value of `Dict` (pl-dict.c)."
function pl_get_dict_kv4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_dict_kv(ld, PL__t0, 4) ? FTRUE : FFALSE
end

# PORT: pl-dict.c get_dict_kv as pl_get_dict_kv6_va
# (PRED_IMPL("$get_dict_kv", 6, get_dict_kv, 0))
"`\$get_dict_kv(+Index, +Dict1, +Dict2, -K, -V1, -V2)`: the `Index`-th key and the values in two dicts (pl-dict.c)."
function pl_get_dict_kv6_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_dict_kv(ld, PL__t0, 6) ? FTRUE : FFALSE
end

# PORT: pl-dict.c get_dict_kv as pl_get_dict_kv8_va
# (PRED_IMPL("$get_dict_kv", 8, get_dict_kv, 0))
"`\$get_dict_kv(+Index, +Dict1, +Dict2, +Dict3, -K, -V1, -V2, -V3)`: the `Index`-th key and the values in three dicts (pl-dict.c)."
function pl_get_dict_kv8_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_dict_kv(ld, PL__t0, 8) ? FTRUE : FFALSE
end

# PORT: pl-dict.c BeginPredDefs as PL_predicates_from_dict
"pl-dict.c's registration table (`BeginPredDefs(dict)`)."
const PL_predicates_from_dict = (
    PL_extension("is_dict", 1, pl_is_dict1_va, PL_FA_VARARGS),
    PL_extension("is_dict", 2, pl_is_dict2_va, PL_FA_VARARGS),
    PL_extension("dict_create", 3, pl_dict_create3_va, PL_FA_VARARGS),
    PL_extension("dict_pairs", 3, pl_dict_pairs3_va, PL_FA_VARARGS),
    PL_extension("dict_same_keys", 2, pl_dict_same_keys2_va, PL_FA_VARARGS),
    PL_extension("put_dict", 3, pl_put_dict3_va, PL_FA_VARARGS),
    PL_extension("put_dict", 4, pl_put_dict4_va, PL_FA_VARARGS),
    PL_extension("b_set_dict", 3, pl_b_set_dict3_va, PL_FA_VARARGS),
    PL_extension("nb_set_dict", 3, pl_nb_set_dict3_va, PL_FA_VARARGS),
    PL_extension("nb_link_dict", 3, pl_nb_link_dict3_va, PL_FA_VARARGS),
    PL_extension("get_dict", 3, pl_get_dict3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension(
        "\$get_dict_ex", 3, pl_get_dict_ex3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("del_dict", 4, pl_del_dict4_va, PL_FA_VARARGS),
    PL_extension("get_dict", 5, pl_get_dict5_va, PL_FA_VARARGS),
    PL_extension("select_dict", 3, pl_select_dict3_va, PL_FA_VARARGS),
    PL_extension(":<", 2, pl_unify_left_dict2_va, PL_FA_VARARGS),
    PL_extension(">:<", 2, pl_punify_dict2_va, PL_FA_VARARGS),
    PL_extension("\$get_dict_kv", 4, pl_get_dict_kv4_va, PL_FA_VARARGS),
    PL_extension("\$get_dict_kv", 6, pl_get_dict_kv6_va, PL_FA_VARARGS),
    PL_extension("\$get_dict_kv", 8, pl_get_dict_kv8_va, PL_FA_VARARGS)
)

# PORT: pl-index.c init_index_keys
# (here, not in src/pl-index.jl: that file is loaded before `PL_local_data` and `_atom_word!`)
# DIVERGES: an atom is its term `T` (as `PL_put_dict`'s keys), interned by name, so the atoms are made on each call and returned
# (upstream fills the static `i_index_keys` and `i_tag_hash` once); the order is upstream's `i_index_keys` (the dict sorts them).
"The atoms that are the keys of an index dict, in the order of `unify_clause_index`'s values, and its tag `hash` (pl-index.c)."
function init_index_keys(::PL_local_data{T})::Tuple{Vector{T}, T} where {T}
    keys = T[
        mk_sym(T, :arguments), mk_sym(T, :position), mk_sym(T, :buckets),
        mk_sym(T, :speedup), mk_sym(T, :list), mk_sym(T, :size),
        mk_sym(T, :realised), mk_sym(T, :collisions)
    ]
    return keys, mk_sym(T, :hash)
end

# PORT: pl-index.c NUM_INDEX_KEYS
"The number of keys of an index dict (pl-index.c)."
const NUM_INDEX_KEYS = 8

# PORT: pl-index.c unify_clause_index as unify_index_property
# DIVERGES: `ip` is the `index_property` `unify_clause_index(ci)` made; the term is built from it (`put_args` takes the
# argument array, rebuilt here).
"Unify term reference `t` with the dict of the index property `ip`: `hash{arguments:…, position:…, …}` (pl-index.c)."
function unify_index_property(
    ld::PL_local_data{T}, t::term_t, ip::index_property
)::Bool where {T}
    values = PL_new_term_refs(ld, NUM_INDEX_KEYS)
    tmp = PL_new_term_ref(ld)
    (values == 0 || tmp == 0) && return false

    args = ntuple(
        i -> i <= length(ip.arguments) ? iarg_t(ip.arguments[i]) : iarg_t(0),
        Val(MAX_MULTI_INDEX)
    )
    put_args(ld, values + 0, args) || return false

    pos = values + 1
    PL_put_nil(ld, pos)
    for i in length(ip.position):-1:1
        (PL_put_integer(ld, tmp, ip.position[i]) && PL_cons_list(ld, pos, tmp, pos)) ||
            return false
    end

    (
        PL_unify_int64(ld, values + 2, ip.buckets) &&
        PL_unify_float(ld, values + 3, Float64(ip.speedup)) &&
        PL_unify_bool(ld, values + 4, ip.list) &&
        PL_unify_int64(ld, values + 5, ip.size) &&
        PL_unify_bool(ld, values + 6, ip.realised) &&
        PL_unify_int64(ld, values + 7, ip.collisions)
    ) || return false

    keys, tag = init_index_keys(ld)
    rc = PL_put_dict(ld, tmp, tag, NUM_INDEX_KEYS, keys, values) && PL_unify(ld, t, tmp)
    PL_reset_term_refs(ld, values)

    return rc
end

# PORT: pl-index.c unify_index_pattern
# DIVERGES: the traversal of the indexes, the deep ones (`add_deep_indexes`) included, is `unify_index_pattern(def)`'s; this
# method unifies the list of their dicts.
"`'\$get_predicate_attribute'(P, indexed, L)`: unify `value` with the list of the dicts of the indexes of `def`; false if it has none (pl-index.c)."
function unify_index_pattern(
    ld::PL_local_data{T}, def::Definition{T}, value::term_t
)::Bool where {T}
    props = unify_index_pattern(def)
    props === nothing && return false
    tail = PL_copy_term_ref(ld, value)
    head = PL_new_term_ref(ld)
    for ip in props
        (PL_unify_list(ld, tail, head, tail) && unify_index_property(ld, head, ip)) ||
            return false
    end
    return PL_unify_nil(ld, tail)
end
