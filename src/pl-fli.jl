# UPSTREAM: swipl-devel src/pl-fli.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-fli.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-atom.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-file.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-text.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1996-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-fli.c: access-only (d755bdc4), the validate_api flag ported; PL_get_arg_values, PL_get_list_slice and the validateAPI gate are in src/pl-fli.jl; pl-fli.h: the validate_api flag ported; validateAPI is in src/pl-fli.jl.
# THE TERM REFERENCES of SWI-Prolog's foreign language interface (pl-fli.c): a `term_t` is a
# position on the local stack (src/pl-incl.jl § the local stack), allocated at `lTop` inside the
# innermost foreign frame, which counts them. Since V5a2, the `PL_*` functions the first built-ins
# and the foreign call path use, under upstream's names, on `(ld, term_t)`.

# The check upstream's API stubs make (fli:535-550): a term reference is made inside a foreign frame
# newer than the running Prolog frame — never while a query's answer has been left without one (after
# `PL_next_solution` returned a deterministic last answer and was called again). Only the stubs check
# (`PL_new_term_ref_api`, `PL_new_term_refs_api` below), the foreign-interface surface: the kernel's
# own ports call the LD forms, which make no check, as upstream's C files do (pl-fli.h:72-74 maps
# their `PL_new_term_ref()`/`PL_new_term_refs(n)` to the LDFUNC forms) — since ENG3 (audit D-0379).
function _check_foreign_environment(ld::PL_local_data{T}, what::String)::Bool where {T}
    env = ld.environment_frame
    if env != 0 && ld.fliframes[ld.fli_context].base <= ld.frames[env].base
        fatalError(ld, what * "(): No foreign environment")
        return false                                            # (the seam returned)
    end
    return true
end

# PORT: pl-fli.c PL_new_term_refs
# (pl-fli.c:450-476, the LD form: no foreign-environment check — `PL_new_term_refs_api` makes it.)
# DIVERGES: `n` positions. Each new reference is an unbound slot, no global cell (S13LVTR). `O_CHECK_TERM_REFS` is
# `O_DEBUG` only.
"`n` new term references, each holding a fresh variable; the first one, or 0 (pl-fli.c)."
function PL_new_term_refs(ld::PL_local_data{T}, n::Int)::Int where {T}
    if !ensureLocalSpace(ld, n)
        return 0
    end

    t = ld.lTop
    r = t                                       # consTermRef(t)

    for _ in 1:n
        ld.slots[t + 1] = word(0)               # setVar(*t++)
        t += 1
    end
    ld.lTop = t
    fr = ld.fli_context
    ld.fliframes[fr].size += n

    return r
end

# PORT: pl-fli.c new_term_ref
"A new term reference holding a fresh variable, without making room first (pl-fli.c)."
function new_term_ref(ld::PL_local_data{T})::Int where {T}
    t = ld.lTop
    r = t                                       # consTermRef(t)
    ld.slots[t + 1] = word(0)                   # setVar(*t++)
    t += 1

    ld.lTop = t
    fr = ld.fli_context
    ld.fliframes[fr].size += 1

    return r
end

# PORT: pl-fli.c PL_new_term_ref
# (pl-fli.c:503-508, the LD form the kernel's ports call: no foreign-environment check.)
"A new term reference holding a fresh variable, or 0 (pl-fli.c)."
function PL_new_term_ref(ld::PL_local_data{T})::Int where {T}
    if !ensureLocalSpace(ld, 1)
        return 0
    end

    return new_term_ref(ld)
end

# PORT: pl-fli.c PL_new_term_refs as PL_new_term_refs_api
# (pl-fli.c:535-541, `API_STUB(term_t)(PL_new_term_refs)(size_t n)`.)
# DIVERGES: a name of its own — upstream's stub and its LD form share the name, the LDFUNC macro of
# pl-fli.h:74 tells them apart; the local data is an argument (upstream: `GET_LD`).
"""
`PL_new_term_refs` as a foreign caller reaches it (pl-fli.c's API stub): an error while no foreign
frame is newer than the running Prolog frame, else `n` new term references (the first one, or 0).
"""
function PL_new_term_refs_api(ld::PL_local_data{T}, n::Int)::Int where {T}
    # if ( (void*)fli_context <= (void*)environment_frame ) fatalError("PL_new_term_refs(): …")
    _check_foreign_environment(ld, "PL_new_term_refs") || return 0

    return PL_new_term_refs(ld, n)
end

# PORT: pl-fli.c PL_new_term_ref as PL_new_term_ref_api
# (pl-fli.c:544-550, `API_STUB(term_t)(PL_new_term_ref)()`.)
# DIVERGES: a name of its own — upstream's stub and its LD form share the name, the LDFUNC macro of
# pl-fli.h:72 tells them apart; the local data is an argument (upstream: `GET_LD`).
"""
`PL_new_term_ref` as a foreign caller reaches it (pl-fli.c's API stub): an error while no foreign
frame is newer than the running Prolog frame, else a new term reference (or 0).
"""
function PL_new_term_ref_api(ld::PL_local_data{T})::Int where {T}
    # if ( (void*)fli_context <= (void*)environment_frame ) fatalError("PL_new_term_ref(): …")
    _check_foreign_environment(ld, "PL_new_term_ref") || return 0

    return PL_new_term_ref(ld)
end

# PORT: pl-fli.c PL_free_term_ref as PL_free_term_ref_api
# (pl-fli.c:552-557, `API_STUB(void)(PL_free_term_ref)(term_t ref)`: `valid_user_term_t(ref)`, a reference as the user made it.)
# DIVERGES: a name of its own (the LDFUNC macro of pl-fli.h:72-74 tells the two forms apart upstream); the local data is an
# argument (`GET_LD`).
"`PL_free_term_ref` as a foreign caller reaches it: `ref` is checked as a user term reference when `validate_api` is set (pl-fli.c)."
function PL_free_term_ref_api(ld::PL_local_data{T}, ref::Int)::Nothing where {T}
    valid_user_term_t(ld, ref)                  # valid_user_term_t(ref)
    return PL_free_term_ref(ld, ref)
end

# PORT: pl-fli.c PL_reset_term_refs
# DIVERGES: lowering `lTop` drops the records above it (decision 3; there are none above a term
# reference of the innermost foreign frame).
"Free term reference `r` and every one allocated after it (pl-fli.c)."
function PL_reset_term_refs(ld::PL_local_data{T}, r::Int)::Nothing where {T}
    fr = ld.fli_context
    f = ld.fliframes[fr]

    lowerLTop!(ld, r)                           # lTop = (LocalFrame) valTermRef(r);
    f.size = ld.lTop - (f.base + SIZEOF_FLIFRAME)
    @assert f.size >= 0 "PL_reset_term_refs: below its foreign frame"   # DEBUG(0, …)
    return nothing
end

# PORT: pl-fli.c globalizeTermRef
# (pl-fli.c:578-598 at 18168e629eab; the body since S13LV1)
# DIVERGES: the callers that upstream checks (`PL_copy_term_ref`, `PL_strip_module_ex`) still omit the call; `_slot_link!` globalises
# for them. `ensureGlobalSpace` is both of upstream's space calls and raises the overflow; the slot is tested again after it (`goto retry`).
# `flags` is upstream's `ALLOW_GC`; a caller that is no safe point (docs/g1gc_safe_points.md) passes 0: the stack grows, nothing is collected.
"Make term reference `t` hold no unbound local variable: such a one moves to a new global cell; false when there is no room (pl-fli.c)."
function globalizeTermRef(ld::PL_local_data, t::term_t, flags::Int=ALLOW_GC)::Bool
    @assert t >= 0 && t < length(ld.slots)              # valTermRef(t)
    isVar(ld.slots[t + 1]) || return true               # if ( isVar(*p) )
    ensureGlobalSpace(ld, 1, flags) || return false     # hasGlobalSpace(1), else make the room
    isVar(ld.slots[t + 1]) && globaliseVar!(ld, t + 1)  # goto retry; v = gTop++; setVar(*v); Trail(p, makeRefG(v))
    return true
end

# PORT: pl-fli.c PL_copy_term_ref
# DIVERGES: `globalizeTermRef` is `_slot_link!`'s arm for an unbound slot (`globaliseVar!`, S13LV1), which cannot fail.
# `CHK_SECURE` is `O_DEBUG` only.
"A new term reference to the term `from` references; or 0 (pl-fli.c)."
function PL_copy_term_ref(ld::PL_local_data{T}, from::Int)::Int where {T}
    if !ensureLocalSpace(ld, 1)
        return 0
    end

    t = ld.lTop
    r = t                                       # consTermRef(t)
    _slot_link!(ld, t + 1, from + 1)                # *t = linkValI(valHandleP(from))
    ld.lTop = t + 1
    fr = ld.fli_context
    ld.fliframes[fr].size += 1

    return r
end

# PORT: pl-fli.c PL_cons_list
# DIVERGES: on the CELLS (L1e e3): three cells at gTop, the head and tail laid in by `bindConsVal` from their slots.
"Make term reference `l` hold the list cell of the terms `head` and `tail` reference (pl-fli.c)."
function PL_cons_list(
    ld::PL_local_data{T}, l::term_t, head::term_t, tail::term_t
)::Bool where {T}
    ensureGlobalSpace(ld, 3) || return false                # ensureGlobalSpace(3, ALLOW_GC); no collection here (docs/g1gc_safe_points.md)
    a = _alloc_compound!(ld, ld.functor_dot2, 2)            # a = gTop; gTop += 3; a[0] = FUNCTOR_dot2
    bindConsVal(ld, a + 1, head + 1)                        # bindConsVal(&a[1], valHandleP(head))
    bindConsVal(ld, a + 2, tail + 1)                        # bindConsVal(&a[2], valHandleP(tail))
    ld.slots[l + 1] = consPtr(a, TAG_COMPOUND | STG_GLOBAL) # setHandle(l, consPtr(a, …))
    return true
end

# PORT: pl-fli.c PL_cons_list_v
# SYNC: 11.1.0 f9f5f6231
# DIVERGES: on the CELLS, as `PL_cons_list`: the
# `count` list cells at `gTop`, each head laid in by `bindConsVal` from the consecutive term
# references `elems`, `elems+1`, …, the last tail `[]`. `list` is set after the heads are read, so
# it may be `elems` itself.
"Make term reference `list` hold the list of the `count` terms the references `elems`… hold (pl-fli.c)."
function PL_cons_list_v(
    ld::PL_local_data{T}, list::term_t, count::Int, elems::term_t
)::Bool where {T}
    if count > 0
        ensureGlobalSpace(ld, 3 * count) || return false        # ensureGlobalSpace(3*count, ALLOW_GC); no collection here (docs/g1gc_safe_points.md)
        p = allocGlobalCells!(ld, 3 * count)                    # p = gTop; (3*count cells)
        for i in 0:(count - 1)
            q = p + 3 * i
            ld.gstack[q] = ld.functor_dot2                      # p[0] = FUNCTOR_dot2
            bindConsVal(ld, q + 1, elems + i + 1)               # bindConsVal(&p[1], valHandleP(elems))
            ld.gstack[q + 2] =
                i + 1 < count ? consPtr(q + 3, TAG_COMPOUND | STG_GLOBAL) : ld.atom_nil_w
        end
        ld.slots[list + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)  # setHandle(list, consPtr(gTop, …))
    else
        ld.slots[list + 1] = ld.atom_nil_w                      # setHandle(list, ATOM_nil)
    end
    return true
end

# PORT: pl-fli.c PL_unify_list
# DIVERGES: on the CELLS (L1e e3): a cell that `canBind` — unbound, or (AV1b) an
# attributed variable — bound (`bindConst`) to a new `'[|]'/2` compound at gTop, `h`/`t` its argument
# cells' references; a list word's arguments linked (`linkValI`).
"Unify term reference `l` with a list cell, putting its head and tail into `h` and `t` (pl-fli.c)."
function PL_unify_list(
    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t
)::Bool where {T}
    k, w, q = _deref_loc(ld, -(l + 1))                      # p = valHandleP(l); deRef(p)
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p) (AV1b)
        ensureGlobalSpace(ld, 3) || return false            # ensureGlobalSpace(3, ALLOW_GC); no collection here (docs/g1gc_safe_points.md)
        a = _alloc_compound!(ld, ld.functor_dot2, 2)        # a[0] = FUNCTOR_dot2; setVar(a[1]), (a[2])
        ld.slots[h + 1] = makeRefG(a + 1)                   # setHandle(h, makeRefG(&a[1]))
        ld.slots[t + 1] = makeRefG(a + 2)                   # setHandle(t, makeRefG(&a[2]))
        bindConst(ld, q, consPtr(a, TAG_COMPOUND | STG_GLOBAL))      # bindConst(p, c)
        return true
    elseif _is_list_word(ld, k, w)                          # isList(*p)
        _slot_link_loc!(ld, h + 1, _deref_loc(ld, valPtr(w) + 1))    # setHandle(h, linkValI(a))
        _slot_link_loc!(ld, t + 1, _deref_loc(ld, valPtr(w) + 2))    # setHandle(t, linkValI(a+1))
        return true
    end
    return false
end

# PORT: pl-fli.c PL_unify_nil
"Unify term reference `l` with `[]` (pl-fli.c)."
function PL_unify_nil(ld::PL_local_data{T}, l::term_t)::Bool where {T}
    k, c, q = _deref_loc(ld, -(l + 1))                      # deRef(p): with the word ATOM_nil, no term is built
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p)
        return bindConst(ld, q, ATOM_nil)
    end
    return k == DU_WORD && c == ATOM_nil                    # *p == ATOM_nil
end

# PORT: pl-fli.c PL_skip_list
# SYNC: 11.1.0 f9f5f6231
# DIVERGES: returns `(type, length)` where upstream writes the length through `len`; on the WORDS (L1e e2:
# `skip_list_cells`, L1d step 9). `tail` is 0 for none, as upstream. The tests of `*t` come after `tail` is unified, as upstream: a list
# that is itself an unbound local variable is then a reference to a new global one, so its type is `PL_NOT_A_LIST` with a `tail`
# and `PL_PARTIAL_LIST` without one.
"The type of the list term reference `list` holds — `PL_LIST`, `PL_PARTIAL_LIST`, `PL_CYCLIC_TERM`, `PL_NOT_A_LIST` — and its cells; `tail`, unless 0, gets its tail (pl-fli.c)."
function PL_skip_list(
    ld::PL_local_data{T}, list::term_t, tail::term_t=0
)::Tuple{Int, Int} where {T}
    length, k, w, t = skip_list_cells(ld, -(list + 1))                # length = skip_list(l, &t)
    if tail != 0
        ld.slots[tail + 1] = word(0)                                  # setVar(*t2)
        unify_ptrs_cells(ld, -(tail + 1), t)                          # unify_ptrs(t2, t, 0)
        k == DU_CELL && !isVar(t > 0 ? ld.gstack[t] : ld.slots[-t]) &&
            return (PL_NOT_A_LIST, length)                            # *t is a reference now
    end

    k == DU_WORD && w == ld.atom_nil_w && return (PL_LIST, length)    # isNil(*t)
    k == DU_CELL && return (PL_PARTIAL_LIST, length)                  # isVar(*t)
    _is_list_word(ld, k, w) && return (PL_CYCLIC_TERM, length)        # isList(*t)
    return (PL_NOT_A_LIST, length)
end

# PORT: pl-fli.c PL_unify_functor
# `flags` (G1-B, default 0): as `PL_unify_compound`'s.
# DIVERGES: the functor is its name and arity. A term that `canBind` (unbound,
# or since AV1b an attributed variable: `bindConst`) is bound to `name` of `arity` fresh variables. So the functor word is made here, where
# upstream's caller has it: volatile, as `functor/3`'s (SYNC: 10.1.21 8783a5bd8), and only the new term keeps it; the check makes none.
"Unify term reference `t` with a term `name/arity` — binding it to one of fresh variables, or checking its functor (pl-fli.c)."
function PL_unify_functor(
    ld::PL_local_data{T}, t::term_t, name::T, arity::Int, flags::Int=0
)::Bool where {T}
    k, w, q = _deref_loc(ld, -(t + 1))                      # p = valHandleP(t); deRef(p) (L1e e3)
    nw = _atom_word!(ld, name)                              # nameFunctor(f)
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p) (AV1b)
        if arity == 0
            return bindConst(ld, q, nw, flags)              # return bindConst(p, name)
        else                                                # *a = f; setVar(*++a)…
            ensureGlobalSpace(ld, 1 + arity) || return false    # ensureGlobalSpace(needed, ALLOW_GC); the collection is the caller's (docs/g1gc_safe_points.md)
            a = _alloc_compound!(ld, lookupVolatileFunctor(ld, nw, arity), arity)
            return bindConst(ld, q, consPtr(a, TAG_COMPOUND | STG_GLOBAL), flags)   # return bindConst(p, to)
        end
    end
    arity == 0 && return k == DU_WORD && w == nw            # *p == nameFunctor(f)
    return k == DU_WORD && _is_gcompound(w) &&              # hasFunctor(*p, f)
           ld.gstack[valPtr(w)] == isCurrentFunctor(ld.functors, nw, arity)
end

# PORT: pl-fli.c PL_unify_compound
# DIVERGES: `f` is a functor WORD (`$expr/n` too).
# `flags` (G1-B, default 0) is what `bind_attvar_const` passes to its `ensureGlobalSpace`: `ALLOW_GC` from a caller the audit rules SAFE (docs/g1gc_safe_points.md).
"Unify term reference `t` with a compound of functor word `f` — binding it to one of fresh arguments, or checking its functor (pl-fli.c)."
function PL_unify_compound(
    ld::PL_local_data{T}, t::term_t, f::word, flags::Int=0
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, q = _deref_loc(ld, -(t + 1))                      # p = valHandleP(t); deRef(p)
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p) (AV1b)
        arity = arityFunctor(ld.functors, f)
        ensureGlobalSpace(ld, 1 + arity) || return false    # ensureGlobalSpace(needed, ALLOW_GC); the collection is the caller's (docs/g1gc_safe_points.md)
        a = _alloc_compound!(ld, f, arity)                  # *a = f; setVar(*++a)…
        bindConst(ld, q, consPtr(a, TAG_COMPOUND | STG_GLOBAL), flags)   # bindConst(p, to)
        return true
    end
    return k == DU_WORD && _is_gcompound(w) && ld.gstack[valPtr(w)] == f   # hasFunctor(*p, f)
end

# PORT: pl-fli.c PL_unify_arg_sz as PL_unify_arg
# DIVERGES: a compound whose head is no symbol has every child as an argument (see `_PL_get_arg`). One function for `PL_unify_arg_sz` and
# the `int` form with its check of a negative index (:3892-3898).
"Unify argument `index` (from 1) of the compound term reference `t` holds with the term `a` references (pl-fli.c)."
function PL_unify_arg(
    ld::PL_local_data{T}, index::Int, t::term_t, a::term_t
)::Bool where {T}
    if index < 0
        fatalError(ld, "PL_unify_arg(): negative index: $index")
        return false
    end
    k, x, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t) (L1e e3: the cells)
    if k == DU_WORD && _is_gcompound(x)                     # isTerm(w)
        q = valPtr(x)
        0 < index <= arityFunctor(ld.functors, ld.gstack[q]) || return false   # index <= arity
        return unify_ptrs_cells(ld, q + index, -(a + 1))    # unify_ptrs(argTermP(w, index-1), valHandleP(arg))
    end
    return false
end

# PORT: pl-fli.c PL_put_term
# DIVERGES: `globalizeTermRef` as `PL_copy_term_ref`'s, so it cannot fail; on the WORDS
# (`_slot_link!`, L1c) — a compound's word moved, not exported and copied back, and a value (the
# exception's ball, decision 1) kept a value, as upstream's frozen ball stays where it is.
"Make term reference `t1` reference the term `t2` references (pl-fli.c)."
function PL_put_term(ld::PL_local_data{T}, t1::Int, t2::Int)::Bool where {T}
    _slot_link!(ld, t1 + 1, t2 + 1)                 # setHandle(t1, linkValI(p2))
    return true
end

# PORT: pl-fli.h PL_put_variable
"Make term reference `t` hold a fresh variable (pl-fli.h)."
function PL_put_variable(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    ld.slots[t + 1] = word(0)                       # setVar(*valTermRef(t))
    return true
end

# PORT: pl-fli.h PL_put_atom
"Make term reference `t` hold the atom `a` (pl-fli.h)."
function PL_put_atom(ld::PL_local_data{T}, t::term_t, a::T)::Bool where {T}
    ld.slots[t + 1] = _atom_word!(ld, a)            # setHandle(t, a)
    return true
end

# PORT: pl-fli.c PL_put_bool
# DIVERGES: `ATOM_true`/`ATOM_false` are the atoms of the symbols `true`/`false` (as `PL_unify_bool`'s); `val` is a `Bool`
# where upstream's is an `int` (any non-zero is true).
"Make term reference `t` hold the atom `true` or `false` as `val` says (pl-fli.c)."
function PL_put_bool(ld::PL_local_data{T}, t::term_t, val::Bool)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    PL_put_atom(ld, t, mk_sym(T, val ? Symbol("true") : Symbol("false")))
    return true
end

# PORT: pl-fli.c PL_put_nil
# SYNC: 11.1.0 f9f5f6231
"Make term reference `l` hold `[]` (pl-fli.c)."
function PL_put_nil(ld::PL_local_data{T}, l::term_t)::Bool where {T}
    ld.slots[l + 1] = ATOM_nil                          # setHandle(l, ATOM_nil)
    return true
end

# PORT: pl-fli.h PL_put_int64
# DIVERGES: the integer's word as `PL_put_intptr` lays it (a tagged integer, or a value-table word
# under `_slot_store!`'s older-slot rule); it cannot fail (no `put_int64` allocation to refuse).
"Make term reference `t` hold the integer `i` (pl-fli.h)."
PL_put_int64(ld::PL_local_data{T}, t::term_t, i::Int) where {T} = PL_put_intptr(ld, t, i)

# PORT: pl-fli.c PL_put_integer
"Make term reference `t` hold the integer `i` (pl-fli.c)."
PL_put_integer(ld::PL_local_data{T}, t::term_t, i::Int) where {T} = PL_put_int64(ld, t, i)

# PORT: pl-fli.c PL_put_uint64
# DIVERGES: the number's word as `PL_put_float` lays a float (`put_uint64` is the term, `setSlotValue!` stores it);
# it cannot fail (no representation error to raise: `put_mpz` holds any size).
"Make term reference `t` hold the unsigned integer `i` (pl-fli.c)."
function PL_put_uint64(ld::PL_local_data{T}, t::term_t, i::UInt64)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    setSlotValue!(ld, t + 1, put_uint64(T, i))
    return true
end

# PORT: pl-fli.c PL_put_float
# DIVERGES: the float's word as `PL_put_intptr` lays an integer (`mk_gnd`); a NaN is the canonical one
# (`put_double`, as `put_number` does); it cannot fail (no `put_double` allocation to refuse).
"Make term reference `t` hold the float `f` (pl-fli.c)."
function PL_put_float(ld::PL_local_data{T}, t::term_t, f::Float64)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    isnan(f) && (f = PL_nan())
    setSlotValue!(ld, t + 1, mk_gnd(T, f))
    return true
end

# PORT: pl-fli.c _PL_put_number
# DIVERGES: the number is a `number` record; its word as `_slot_store!` lays a number (tagged, or
# a value-table word), so it cannot fail.
"Make term reference `t` hold the number `n` (pl-fli.c)."
function _PL_put_number(ld::PL_local_data{T}, t::term_t, n::number)::Bool where {T}
    setSlotValue!(ld, t + 1, put_number(T, n))      # setHandle(t, consInt(…)) / put_number(&w, n)
    return true
end

# PORT: pl-fli.c _PL_put_atomic
# DIVERGES: `a` is an atomic TERM (upstream's `PL_atomic_t` is a word): an atom is put as `PL_put_atom` puts it, any other
# atomic term as `PL_put_float` lays a float (`setSlotValue!`).
"Make term reference `t` hold the atomic term `a` (pl-fli.c)."
function _PL_put_atomic(ld::PL_local_data{T}, t::term_t, a::T)::Nothing where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    if kind(a) === SYM
        PL_put_atom(ld, t, a)                       # setHandle(t, a): an atom's word
    else
        setSlotValue!(ld, t + 1, a)                 # setHandle(t, a): an indirect's word
    end
    return nothing
end

# PORT: pl-fli.c cons_functorv
# (static bool cons_functorv(DECL_LD term_t h, functor_t fd, va_list args), pl-fli.c:1474-1495 at the pin)
# DIVERGES: the arguments are a tuple of term references (upstream's `va_list`, read with `va_arg(args, term_t)`), the
# functor a functor WORD. Each
# argument is laid in by `bindConsVal`, a slot's side value through its word (f3b-1). The tuple's
# length is the functor's arity: a mismatch is a programming error (`@assert`), where upstream reads `arity`
# term references off the list whatever it holds.
"Make term reference `h` hold a new compound of functor word `fd` whose arguments are the terms `args` reference (pl-fli.c)."
function cons_functorv(
    ld::PL_local_data{T}, h::term_t, fd::word, args::NTuple{N, term_t}
)::Bool where {T, N}
    @assert arityFunctor(ld.functors, fd) == N                  # size_t arity = arityFunctor(fd)
    if N == 0
        ld.slots[h + 1] = nameFunctor(ld.functors, fd)          # setHandle(h, nameFunctor(fd))
        return true
    end
    ensureGlobalSpace(ld, 1 + N) || return false                # ensureGlobalSpace(1+arity, ALLOW_GC); no collection here (docs/g1gc_safe_points.md)
    p = _alloc_compound!(ld, fd, N)                             # a = t = gTop; gTop += 1+arity; *a = fd
    for i in 1:N
        bindConsVal(ld, p + i, args[i] + 1)                     # bindConsVal(++a, valHandleP(r))
    end
    ld.slots[h + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)     # setHandle(h, consPtr(t, …))
    return true
end

# PORT: pl-fli.c PL_cons_functor
# DIVERGES: the arguments are a typed `Vararg` of term references (upstream's `va_list`, handed to `cons_functorv`), the
# functor a functor WORD.
"Make term reference `h` hold a new compound of functor word `fd` whose arguments are the terms `a…` reference (pl-fli.c)."
function PL_cons_functor(
    ld::PL_local_data{T}, h::term_t, fd::word, a::Vararg{term_t, N}
)::Bool where {T, N}
    return cons_functorv(ld, h, fd, a)                          # va_start(args, fd); rc = cons_functorv(h, fd, args)
end

# PORT: pl-fli.c PL_cons_functor_v
# SYNC: 11.1.0 f9f5f6231
# DIVERGES: the functor is a functor WORD, as `PL_cons_functor`'s. The arguments are the consecutive term references `a0`, `a0+1`, …, each laid in by
# `bindConsVal`.
"Make term reference `h` hold a new compound of functor word `fd` whose arguments are the term references `a0`… (pl-fli.c)."
function PL_cons_functor_v(
    ld::PL_local_data{T}, h::term_t, fd::word, a0::term_t
)::Bool where {T}
    arity = arityFunctor(ld.functors, fd)                       # size_t arity = arityFunctor(fd)
    if arity == 0
        ld.slots[h + 1] = nameFunctor(ld.functors, fd)          # setHandle(h, nameFunctor(fd))
    else
        ensureGlobalSpace(ld, 1 + arity) || return false        # ensureGlobalSpace(1+arity, ALLOW_GC); no collection here (docs/g1gc_safe_points.md)
        p = _alloc_compound!(ld, fd, arity)                     # a = t = gTop; gTop += 1+arity; *a = fd
        for i in 1:arity
            bindConsVal(ld, p + i, a0 + i)                      # bindConsVal(++a, ai++): slot of a0+i-1
        end
        ld.slots[h + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL) # setHandle(h, consPtr(t, …))
    end
    return true
end

# PORT: pl-fli.c PL_put_functor
# DIVERGES: the functor is a functor WORD, as `PL_cons_functor`'s; no global space to ensure (`allocGlobal(1 + arity)`
# cannot fail), so it cannot fail.
"Make term reference `t` hold a new compound of functor word `f` whose arguments are fresh variables, or the atom of a functor of arity 0 (pl-fli.c)."
function PL_put_functor(ld::PL_local_data{T}, t::term_t, f::word)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    valid_functor_t(ld, f)                              # valid_functor_t(f)
    arity = arityFunctor(ld.functors, f)                        # size_t arity = arityFunctor(f)
    if arity == 0
        ld.slots[t + 1] = nameFunctor(ld.functors, f)           # setHandle(t, nameFunctor(f))
    else
        ensureGlobalSpace(ld, 1 + arity) || return false        # allocGlobal(): the room, or its error
        p = _alloc_compound!(ld, f, arity)                      # a = allocGlobal(1+arity); *a++ = f; setVar(*a++)…
        ld.slots[t + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL) # setHandle(t, consCompound(a))
    end
    return true
end

# ORIGINAL (FLI8): the text of upstream's `globalString(len, s)`: the `len` bytes of `s` are ISO Latin-1 characters; `len == -1`
# is all of `s` (upstream's `(size_t)-1` is not a length there).
"The string of the first `len` bytes of `s`, each byte the character of that code (`len == -1`: all of `s`)."
function _latin1_string(s::AbstractVector{UInt8}, len::Int)::String
    len == -1 && (len = length(s))
    return String(Char[Char(s[i]) for i in 1:len])
end

# PORT: pl-fli.c PL_unify_string_chars
# (pl-fli.c:3003 at the pin)
# DIVERGES: `s` is a byte vector read up to its first NUL byte (`strlen`), its bytes ISO Latin-1 characters; the string is the
# grounded value of the term type (`mk_gnd`, as `PL_unify_text` of `PL_STRING`), so no global space is asked for and it cannot
# fail for lack of it.
"Unify the term `t` references with the string of the C string `s` (pl-fli.c)."
function PL_unify_string_chars(
    ld::PL_local_data{T}, t::term_t, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    str = mk_gnd(T, _latin1_string(s, _c_strlen(s)))        # globalString(strlen(s), s)
    return PL_unify_atomic(ld, t, str)                      # PL_unify_atomic(t, str)
end

# PORT: pl-fli.c PL_unify_string_nchars
# DIVERGES: as `PL_unify_string_chars`; the `len` bytes are those of the vector, `len == -1` is all of it.
"Unify the term `t` references with the string of the first `len` bytes of `s` (pl-fli.c)."
function PL_unify_string_nchars(
    ld::PL_local_data{T}, t::term_t, len::Int, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    str = mk_gnd(T, _latin1_string(s, len))                 # globalString(len, s)
    return PL_unify_atomic(ld, t, str)                      # PL_unify_atomic(t, str)
end

# PORT: pl-fli.c PL_put_atom_chars
# DIVERGES: `s` is a byte vector read up to its first NUL byte (`strlen`), as `PL_new_atom`'s;
# `PL_new_atom` gives a symbol and no reference (`_atom_word!`), so the one the call drops is taken first.
"Make term reference `t` hold the atom of the C string `s` (pl-fli.c)."
function PL_put_atom_chars(
    ld::PL_local_data{T}, t::term_t, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    a = PL_new_atom(ld, s)                                  # a = lookupAtom(s, strlen(s))
    PL_register_atom(ld, a)                                 # (lookupAtom's reference of the caller)
    rc = PL_put_atom(ld, t, a)                              # setHandle(t, a)
    PL_unregister_atom(ld, a)                               # PL_unregister_atom(a)
    return rc
end

# PORT: pl-fli.c PL_put_atom_nchars
# DIVERGES: as `PL_put_atom_chars`; the `len` bytes are those of the vector. Upstream looks the atom up with `len` BEFORE it
# turns a `(size_t)-1` into `strlen(s)` (the adjustment is dead code); here `len == -1` is `strlen`, as `PL_new_atom_nchars`'s.
"Make term reference `t` hold the atom of the first `len` bytes of `s` (pl-fli.c)."
function PL_put_atom_nchars(
    ld::PL_local_data{T}, t::term_t, len::Int, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    a = PL_new_atom_nchars(ld, len, s)                      # a = lookupAtom(s, len)
    PL_register_atom(ld, a)                                 # (lookupAtom's reference of the caller)
    rc = PL_put_atom(ld, t, a)                              # setHandle(t, a)
    PL_unregister_atom(ld, a)                               # PL_unregister_atom(a)
    return rc
end

# PORT: pl-fli.c PL_put_string_chars
# DIVERGES: as `PL_unify_string_chars` (the string is the term type's grounded value, stored as `PL_put_float` stores a float).
"Make term reference `t` hold the string of the C string `s` (pl-fli.c)."
function PL_put_string_chars(
    ld::PL_local_data{T}, t::term_t, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    w = mk_gnd(T, _latin1_string(s, _c_strlen(s)))          # w = globalString(strlen(s), s)
    setSlotValue!(ld, t + 1, w)                             # setHandle(t, w)
    return true
end

# PORT: pl-fli.c PL_put_string_nchars
# DIVERGES: as `PL_put_string_chars`; the `len` bytes are those of the vector, `len == -1` is all of it.
"Make term reference `t` hold the string of the first `len` bytes of `s` (pl-fli.c)."
function PL_put_string_nchars(
    ld::PL_local_data{T}, t::term_t, len::Int, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    w = mk_gnd(T, _latin1_string(s, len))                   # w = globalString(len, s)
    setSlotValue!(ld, t + 1, w)                             # setHandle(t, w)
    return true
end

# PORT: pl-fli.c PL_put_chars
# DIVERGES: as `PL_unify_chars` (`s` a byte vector, `len == -1` its `strlen`, `flags` the type or-ed with `REP_UTF8`, else ISO
# Latin-1; `REP_MB` without `REP_UTF8` is `ENC_ANSI`, the locale's multibyte); an atom is the term type's symbol of the text (`textToAtom`), a string its grounded
# value (`textToString`); the list types are `PL_unify_text` on a fresh variable; a type other than the four is `assert(0)`.
# No `PL_unregister_atom(w)`; the call of `PL_free_text`, which frees nothing here, is left away.
"Make term reference `t` hold the text `s` (`len` bytes) made the type `flags` names (pl-fli.c)."
function PL_put_chars(
    ld::PL_local_data{T}, t::term_t, flags::Int, len::Int, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    len == -1 && (len = _c_strlen(s))                       # if ( len == (size_t)-1 ) len = strlen(s)
    enc = if (flags & Int(REP_UTF8)) != 0                   # text.encoding = REP_UTF8, REP_MB or Latin-1
        ENC_UTF8
    else
        ((flags & Int(REP_MB)) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)
    end
    text = PL_chars_t(Vector{UInt8}(s[1:len]), len, enc, false)    # text.length = len; text.canonical = false
    flags &= ~Int(REP_UTF8 | REP_MB)                        # flags &= ~(REP_UTF8|REP_MB|REP_ISO_LATIN_1)
    if flags == PL_ATOM
        w = textToAtom(ld, text)                            # w = textToAtom(&text)
        w === nothing && return false                       # text_error() raised
        PL_register_atom(ld, w)                             # (textToAtom's reference of the caller)
        rc = PL_put_atom(ld, t, w)                          # setHandle(t, w)
        PL_unregister_atom(ld, w)                           # PL_unregister_atom(w)
        return rc
    elseif flags == PL_STRING
        s = textToString(ld, text)                          # w = textToString(&text)
        s === nothing && return false                       # text_error() raised
        setSlotValue!(ld, t + 1, s)                         # setHandle(t, w)
        return true
    elseif flags == PL_CODE_LIST || flags == PL_CHAR_LIST
        PL_put_variable(ld, t)                              # PL_put_variable(t)
        return PL_unify_text(ld, t, 0, text, flags)         # rc = PL_unify_text(t, 0, &text, flags)
    else
        error("PL_put_chars: unknown type $flags")          # assert(0)
    end
end

# PORT: pl-fli.c PL_put_list_ncodes
# DIVERGES: `chars` is a byte vector, its first `len` bytes the codes (each `& 0xff`, as the `(intptr_t)*chars & 0xff` of the
# C text); the `len` list cells are laid out on the global stack by `allocGlobalCells!`.
"Make term reference `t` hold the list of the codes of the first `len` bytes of `chars` (pl-fli.c)."
function PL_put_list_ncodes(
    ld::PL_local_data{T}, t::term_t, len::Int, chars::AbstractVector{UInt8}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    cs = view(chars, 1:len)                                 # chars[0..len-1]
    if len == 0
        ld.slots[t + 1] = ld.atom_nil_w                     # setHandle(t, ATOM_nil)
    else
        ensureGlobalSpace(ld, len * 3, ALLOW_GC, :PL_put_list_ncodes) || return false   # allocGlobal(): the room, or its error   # G1-GC safe point: PL_put_list_ncodes
        p = allocGlobalCells!(ld, len * 3)                  # p = allocGlobal(len*3)
        ld.slots[t + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)     # setHandle(t, consCompound(p))
        for i in 0:(len - 1)
            q = p + 3 * i
            ld.gstack[q] = ld.functor_dot2                  # *p++ = FUNCTOR_dot2
            ld.gstack[q + 1] = consInt(Int(cs[i + 1]) & 0xff)       # *p++ = consInt((intptr_t)*chars & 0xff)
            ld.gstack[q + 2] =                              # *p = consCompound(p+1); p[-1] = ATOM_nil at the end
                i + 1 < len ? consPtr(q + 3, TAG_COMPOUND | STG_GLOBAL) : ld.atom_nil_w
        end
    end
    return true
end

# PORT: pl-fli.c PL_put_list_codes
# DIVERGES: `chars` is a byte vector read up to its first NUL byte (`strlen`).
"Make term reference `t` hold the list of the codes of the C string `chars` (pl-fli.c)."
PL_put_list_codes(ld::PL_local_data{T}, t::term_t, chars::AbstractVector{UInt8}) where {T} =
    PL_put_list_ncodes(ld, t, _c_strlen(chars), chars)

# PORT: pl-fli.c PL_put_list_nchars
# DIVERGES: as `PL_put_list_ncodes`; a one-character atom is the term type's symbol of the character (`codeToAtom`). Nothing
# but the cell holds it (upstream's table of characters keeps a reference), so each is made as its cell is written, as upstream does.
"Make term reference `t` hold the list of the one-character atoms of the first `len` bytes of `chars` (pl-fli.c)."
function PL_put_list_nchars(
    ld::PL_local_data{T}, t::term_t, len::Int, chars::AbstractVector{UInt8}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    cs = view(chars, 1:len)                                 # chars[0..len-1]
    if len == 0
        ld.slots[t + 1] = ld.atom_nil_w                     # setHandle(t, ATOM_nil)
    else
        ensureGlobalSpace(ld, len * 3, ALLOW_GC, :PL_put_list_nchars) || return false   # allocGlobal(): the room, or its error   # G1-GC safe point: PL_put_list_nchars
        p = allocGlobalCells!(ld, len * 3)                  # p = allocGlobal(len*3)
        ld.slots[t + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)     # setHandle(t, consCompound(p))
        for i in 0:(len - 1)
            q = p + 3 * i
            ld.gstack[q] = ld.functor_dot2                  # *p++ = FUNCTOR_dot2
            ld.gstack[q + 1] = _atom_word!(ld, codeToAtom(T, Int(cs[i + 1]) & 0xff))   # *p++ = codeToAtom(*chars & 0xff)
            ld.gstack[q + 2] =                              # *p = consCompound(p+1); p[-1] = ATOM_nil at the end
                i + 1 < len ? consPtr(q + 3, TAG_COMPOUND | STG_GLOBAL) : ld.atom_nil_w
        end
    end
    return true
end

# PORT: pl-fli.c PL_put_list_chars
# DIVERGES: `chars` is a byte vector read up to its first NUL byte (`strlen`).
"Make term reference `t` hold the list of the one-character atoms of the C string `chars` (pl-fli.c)."
PL_put_list_chars(ld::PL_local_data{T}, t::term_t, chars::AbstractVector{UInt8}) where {T} =
    PL_put_list_nchars(ld, t, _c_strlen(chars), chars)

# PORT: pl-fli.c PL_unify_list_ncodes
# DIVERGES: `chars` is a byte vector, its first `len` bytes the codes (each `& 0xff`). As upstream
# a failed step returns `false` at once, the term references made stay until the foreign frame ends.
"Unify term reference `l` with the list of the codes of the first `len` bytes of `chars` (pl-fli.c)."
function PL_unify_list_ncodes(
    ld::PL_local_data{T}, l::term_t, len::Int, chars::AbstractVector{UInt8}
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    if PL_is_variable(ld, l)
        tmp = PL_new_term_ref(ld)                           # term_t tmp = PL_new_term_ref()
        return PL_put_list_ncodes(ld, tmp, len, chars) && PL_unify(ld, l, tmp)
    else
        head = PL_new_term_ref(ld)
        t = PL_copy_term_ref(ld, l)
        for i in 1:len                                      # for( ; len-- != 0; chars++ )
            (
                PL_unify_list(ld, t, head, t) &&
                PL_unify_integer(ld, head, Int(chars[i]) & 0xff)
            ) || return false
        end
        rval = PL_unify_nil(ld, t)
        PL_reset_term_refs(ld, head)
        return rval
    end
end

# PORT: pl-fli.c PL_unify_list_codes
# DIVERGES: `chars` is a byte vector read up to its first NUL byte (`strlen`).
"Unify term reference `l` with the list of the codes of the C string `chars` (pl-fli.c)."
PL_unify_list_codes(
    ld::PL_local_data{T}, l::term_t, chars::AbstractVector{UInt8}
) where {T} =
    PL_unify_list_ncodes(ld, l, _c_strlen(chars), chars)

# PORT: pl-fli.c PL_unify_list_nchars
# DIVERGES: as `PL_unify_list_ncodes`; a one-character atom is the term type's symbol of the character (`codeToAtom`).
"Unify term reference `l` with the list of the one-character atoms of the first `len` bytes of `chars` (pl-fli.c)."
function PL_unify_list_nchars(
    ld::PL_local_data{T}, l::term_t, len::Int, chars::AbstractVector{UInt8}
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    if PL_is_variable(ld, l)
        tmp = PL_new_term_ref(ld)                           # term_t tmp = PL_new_term_ref()
        return PL_put_list_nchars(ld, tmp, len, chars) && PL_unify(ld, l, tmp)
    else
        head = PL_new_term_ref(ld)
        t = PL_copy_term_ref(ld, l)
        for i in 1:len                                      # for( ; len-- != 0; chars++ )
            (
                PL_unify_list(ld, t, head, t) &&
                PL_unify_atom(ld, head, codeToAtom(T, Int(chars[i]) & 0xff))
            ) ||
                return false
        end
        rval = PL_unify_nil(ld, t)
        PL_reset_term_refs(ld, head)
        return rval
    end
end

# PORT: pl-fli.c PL_unify_list_chars
# DIVERGES: `chars` is a byte vector read up to its first NUL byte (`strlen`).
"Unify term reference `l` with the list of the one-character atoms of the C string `chars` (pl-fli.c)."
PL_unify_list_chars(
    ld::PL_local_data{T}, l::term_t, chars::AbstractVector{UInt8}
) where {T} =
    PL_unify_list_nchars(ld, l, _c_strlen(chars), chars)

# PORT: pl-fli.c PL_put_pointer
# (pl-fli.c af9e2e7e:3392-3408)
# DIVERGES: a pointer is the integer the kernel hands out in its place (no C address exists), so `pointerToInt` is the identity.
"Make term reference `t` hold the pointer integer of `ptr`; `representation_error(address)` for one that does not fit the tagged word (pl-fli.c)."
function PL_put_pointer(ld::PL_local_data{T}, t::term_t, ptr::Int)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    w = consPtrInt(ptr)
    if valInt(w) == ptr
        ld.slots[t + 1] = w                             # setHandle(t, w)
        return true
    end
    PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :address))   # return PL_representation_error("address")
    return false
end

# PORT: pl-fli.c PL_put_list
# DIVERGES: as `PL_put_functor`: no global space to ensure, so it cannot fail.
"Make term reference `l` hold a new list cell whose head and tail are fresh variables (pl-fli.c)."
function PL_put_list(ld::PL_local_data{T}, l::term_t)::Bool where {T}
    valid_user_term_t(ld, l)                            # valid_user_term_t(l)
    ensureGlobalSpace(ld, 3) || return false                # allocGlobal(): the room, or its error
    a = _alloc_compound!(ld, ld.functor_dot2, 2)            # a = allocGlobal(3); *a++ = FUNCTOR_dot2; setVar(*a++), setVar(*a)
    ld.slots[l + 1] = consPtr(a, TAG_COMPOUND | STG_GLOBAL) # setHandle(l, consCompound(a))
    return true
end

# ORIGINAL: `FUNCTOR_at_sign1` (pl-funct.ih), which the kernel has no constant for: the functor word of `@/1`.
"The functor word of `@/1` (upstream's `FUNCTOR_at_sign1`)."
_functor_at_sign1(ld::PL_local_data{T}) where {T} =
    lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, Symbol("@"))), 1)

# PORT: pl-fli.c _PL_get_xpce_reference
# DIVERGES: returns `(type, value)` — `(PL_INTEGER, i)` or `(PL_ATOM, atom)` — where upstream fills `xpceref_t`; `nothing`
# where upstream returns false (no `@/1` compound). Upstream's third result, `return -1` (the argument of `@/1` is
# neither a tagged integer nor a text atom), is a `bool` function's `true` with `*ref` left unset: pinned as
# `:error` (an unbound argument, a blob, a bigint, a compound). On the WORDS (`valHandle(t)`, `_deref_loc`): the
# argument's cell is dereferenced, as upstream's `isRef` loop follows it.
"The xpce reference `@(Ref)` term reference `t` holds, as `(PL_INTEGER, i)` or `(PL_ATOM, a)`; `:error` for another argument; else `nothing` (pl-fli.c)."
function _PL_get_xpce_reference(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Symbol, Tuple{Int, Union{Int, T}}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    (k == DU_WORD && _is_gcompound(w)) || return nothing    # if ( !isTerm(w) ) return false
    ld.gstack[valPtr(w)] == _functor_at_sign1(ld) || return nothing   # fd == FUNCTOR_at_sign1
    ka, wa, _ = _deref_loc(ld, valPtr(w) + 1)               # Word p = argTermP(w, 0)
    if ka == DU_VALUE                                       # isTaggedInt(*p) (`_untagged_int`: a term type with no tagged integer)
        i = isTaggedIntW(wa) ? valInt(wa) : _untagged_int(ld, wa)
        i === nothing || return (PL_INTEGER, Int(i))        # ref->type = PL_INTEGER; ref->value.i = valInt(*p)
    end
    if ka == DU_WORD && isAtomW(wa)
        a = _atom_value(ld, wa)
        isTextAtom(a) && return (PL_ATOM, a)                # isTextAtom(*p): ref->type = PL_ATOM
    end
    return :error                                           # return -1; /* error! */
end

# PORT: pl-fli.c _PL_put_xpce_reference_i
# DIVERGES: false after the overflow error, where upstream's `allocGlobal` answers NULL; `i` is an `Int`
# (upstream's `uintptr_t`) in the tagged range, else the `assert(valInt(w) == i)` fails; on a term type that tags
# no integer (`_holds_payload`) the word is the value-table word of `i` (as `unify_int64_ex`'s).
"Make term reference `t` hold `@(i)`, `i` an integer (pl-fli.c)."
function _PL_put_xpce_reference_i(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    @assert valInt(consInt(i)) == i                         # word w = consInt(i); assert(valInt(w) == i)
    w = _holds_payload(T, Int64) ? consInt(i) : _gnd_word!(ld, mk_gnd(T, i))
    ensureGlobalSpace(ld, 2) || return false                # allocGlobal(): the room, or its error
    p = _alloc_compound!(ld, _functor_at_sign1(ld), 1)      # Word a = allocGlobal(2); *a++ = FUNCTOR_at_sign1
    ld.gstack[p + 1] = w                                    # *a++ = w
    ld.slots[t + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL) # setHandle(t, consCompound(a))
    return true
end

# PORT: pl-fli.c _PL_put_xpce_reference_a
# DIVERGES: false after the overflow error, as `_PL_put_xpce_reference_i`; the name is the atom's symbol.
"Make term reference `t` hold `@(name)`, `name` an atom (pl-fli.c)."
function _PL_put_xpce_reference_a(ld::PL_local_data{T}, t::term_t, name::T)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    ensureGlobalSpace(ld, 2) || return false                # allocGlobal(): the room, or its error
    p = _alloc_compound!(ld, _functor_at_sign1(ld), 1)      # Word a = allocGlobal(2); *a++ = FUNCTOR_at_sign1
    ld.gstack[p + 1] = _atom_word!(ld, name)                # *a++ = name
    ld.slots[t + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL) # setHandle(t, consCompound(a))
    return true
end

# PORT: pl-file.c protocol
# DIVERGES: `HAS_LD` is always true
# (`ld` is passed); `str` is a byte vector, the first `n` of its bytes are written. THREAD/MEMORY: none — the protocol stream is
# `ld.IO_streams[SNO_PROTOCOL + 1]` of the calling engine, written and flushed here, nothing kept; a collection moves no word.
"Write the first `n` bytes of `str` to the protocol stream, if one is set, and flush it (pl-file.c `protocol`)."
function protocol(ld::PL_local_data, str::AbstractVector{UInt8}, n::Int)::Nothing
    s = getStream(ld.IO_streams[SNO_PROTOCOL + 1])          # HAS_LD && Sprotocol && (s = getStream(Sprotocol))
    if s !== nothing
        for i in 1:n                                        # while( n-- > 0 ) Sputcode(*str++&0xff, s);
            Sputcode(Int(str[i]), s)
        end
        Sflush(s)
        PL_release_stream_noerror(ld, s)                    # if ( !releaseStream(s) ) PL_clear_exception(); /* we do not check errors */
    end
    return nothing
end

# PORT: pl-fli.c PL_add_to_protocol
"Write the first `n` bytes of `buf` to the protocol stream, if there is one (pl-fli.c: `protocol(buf, n)`)."
function PL_add_to_protocol(ld::PL_local_data, buf::AbstractVector{UInt8}, n::Int)::Nothing
    protocol(ld, buf, n)                                    # { protocol(buf, n); }
    return nothing
end

# PORT: pl-fli.c put_xpce_ref_arg
# DIVERGES: `ref` is `(PL_INTEGER, i)` or `(PL_ATOM, atom)` (`_PL_get_xpce_reference`'s result) where upstream passes an
# `xpceref_t *`; returns the argument's word, or `nothing` where upstream returns the 0 `PL_representation_error` gives (an
# integer outside the tagged range). On a term type that tags no integer (`_holds_payload`) an integer's word is its
# value-table word (as `_PL_put_xpce_reference_i`'s).
"The word `@/1`'s argument holds for the xpce reference `ref`; `nothing`, the exception `representation_error(pce_reference)` raised, for an integer too large to tag (pl-fli.c)."
function put_xpce_ref_arg(
    ld::PL_local_data{T}, ref::Tuple{Int, Union{Int, T}}
)::Union{Nothing, word} where {T}
    kind_, val = ref
    if kind_ == PL_INTEGER                                  # ref->type == PL_INTEGER
        i = val::Int
        if valInt(consInt(i)) != i                          # word w = consInt(i); valInt(w) != ref->value.i
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, Symbol("pce_reference")))
            return nothing                                  # return PL_representation_error("pce_reference")
        end
        return _holds_payload(T, Int64) ? consInt(i) : _gnd_word!(ld, mk_gnd(T, i))
    end
    return _atom_word!(ld, val::T)                          # return ref->value.a
end

# PORT: pl-fli.c _PL_unify_xpce_reference
# DIVERGES: `ref` is `(PL_INTEGER, i)` or `(PL_ATOM, atom)` (`_PL_get_xpce_reference`'s result) where upstream passes an
# `xpceref_t *`; on the CELLS: `_deref_loc` is the walk of `do … while ( isRef(*p) && (p = unRef(*p)) )`. As upstream, the
# answer is true where the reference is stored, also after `put_xpce_ref_arg`'s error: the argument is then the word 0, a
# variable, and the exception is pending.
"Unify the term reference `t` with `@(ref)`, the xpce reference `ref` as `(PL_INTEGER, i)` or `(PL_ATOM, atom)` (pl-fli.c)."
function _PL_unify_xpce_reference(
    ld::PL_local_data{T}, t::term_t, ref::Tuple{Int, Union{Int, T}}
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    ensureGlobalSpace(ld, 2) || return false                # ensureGlobalSpace(2, ALLOW_GC); no collection here (docs/g1gc_safe_points.md)
    k, w, q = _deref_loc(ld, -(t + 1))                      # p = valHandleP(t)
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p)
        p = _alloc_compound!(ld, _functor_at_sign1(ld), 1)  # a = gTop; gTop += 2; *a++ = FUNCTOR_at_sign1
        c = put_xpce_ref_arg(ld, ref)
        c === nothing || (ld.gstack[p + 1] = c)             # *a++ = put_xpce_ref_arg(ref)
        bindConst(ld, q, consPtr(p, TAG_COMPOUND | STG_GLOBAL))     # bindConst(p, c)
        return true
    end
    if k == DU_WORD && _is_gcompound(w) && ld.gstack[valPtr(w)] == _functor_at_sign1(ld)   # hasFunctor(*p, FUNCTOR_at_sign1)
        ka, wa, a = _deref_loc(ld, valPtr(w) + 1)           # a = argTermP(*p, 0); deRef(a)
        if ka == DU_CELL || ka == DU_ATTVAR                 # canBind(*a)
            c = put_xpce_ref_arg(ld, ref)
            c === nothing || bindConst(ld, a, c)            # bindConst(a, c): the word 0 leaves the variable one
            return true
        elseif ref[1] == PL_INTEGER                         # ref->type == PL_INTEGER
            ka == DU_VALUE || return false
            i = isTaggedIntW(wa) ? valInt(wa) : _untagged_int(ld, wa)   # isTaggedInt(*a) (as `_PL_get_xpce_reference`)
            return i !== nothing && i == ref[2]::Int        # valInt(*a) == ref->value.i
        else
            return ka == DU_WORD && wa == _atom_word!(ld, ref[2]::T)    # *a == ref->value.a
        end
    end
    return false
end

# PORT: pl-fli.c pushWordAsTermRef
# DIVERGES: the word is a DEREFERENCED location `(k, w, p)` (`_deref_loc`), where upstream passes a
# `Word` — a slot's own word has no global position here; `linkValNoG(p)` is `_slot_link_loc!`. The
# handles are TMP_PTR_SIZE consecutive references from `ld.tmp_h`, made by `emptyStacks!`.
"A temporary term reference holding the location `(k, w, p)`; release it with `popTermRef` (pl-fli.c)."
function pushWordAsTermRef(
    ld::PL_local_data{T}, loc::Tuple{UInt8, word, Int}
)::term_t where {T}
    i = ld.tmp_top                                  # int i = LD->tmp.top++
    ld.tmp_top += 1
    t = ld.tmp_h + i                                # term_t t = LD->tmp.h[i]
    @assert i < TMP_PTR_SIZE
    _slot_link_loc!(ld, t + 1, loc)                 # setHandle(t, linkValNoG(p))
    return t
end

# PORT: pl-fli.c popTermRef
# DIVERGES: `setVar` of the handle makes it reference its PERMANENT cell again, unbound (as
# `_reset_exception_slot!`): a fresh cell would be freed by the next `Undo!` under the handle.
"Release the last temporary term reference `pushWordAsTermRef` handed out (pl-fli.c)."
function popTermRef(ld::PL_local_data{T})::Nothing where {T}
    ld.tmp_top -= 1                                 # int i = --LD->tmp.top
    i = ld.tmp_top
    @assert i >= 0
    c = ld.tmp_cells + i
    ld.gstack[c] = word(0)                          # setVar(*valTermRef(LD->tmp.h[i]))
    ld.slots[ld.tmp_h + i + 1] = makeRefG(c)
    return nothing
end

# PORT: pl-incl.h PushPtr
# DIVERGES: `p` is a global position and the temporary handle takes the reference to it (`makeRefG`, where
# upstream's `makeRefLG` covers a local or a global pointer); it rides the handle across a collection, as upstream's.
"Keep the global position `p` safe over a collection in the next temporary handle; take it back with `PopPtr!` (pl-incl.h)."
function PushPtr!(ld::PL_local_data{T}, p::Int)::Nothing where {T}
    i = ld.tmp_top                                  # int i = LD->tmp.top++
    ld.tmp_top += 1
    @assert i < TMP_PTR_SIZE
    ld.slots[ld.tmp_h + i + 1] = makeRefG(p)        # *valTermRef(LD->tmp.h[i]) = makeRefLG(p)
    return nothing
end

# PORT: pl-incl.h PopPtr
# DIVERGES: returns the position (upstream assigns its argument); the handle is reset by `popTermRef`.
"The global position the last `PushPtr!` kept, as a collection left it (pl-incl.h)."
function PopPtr!(ld::PL_local_data{T})::Int where {T}
    @assert ld.tmp_top > 0
    p = unRef(ld.slots[ld.tmp_h + ld.tmp_top])      # p = unRef(*valTermRef(LD->tmp.h[i]))
    popTermRef(ld)                                  # setVar(*valTermRef(LD->tmp.h[i]))
    return p
end

# PORT: pl-incl.h PushVal
# The word itself is stored, a value-table word too: the collector gives a marked slot the entry's new number (`gc_renumbered`,
# src/pl-gcsweep.jl). `_slot_link_loc!` would store its VALUE (`SLOT_VALUE`) here, the handles being older than every foreign frame, and
# `PopVal!` would hand back a word without the value. As upstream's pair, it does not outlive an `Undo` below the value's cells.
"Keep the word `w` safe over a collection in the next temporary handle; take it back with `PopVal!` (pl-incl.h)."
function PushVal!(ld::PL_local_data{T}, w::word)::Nothing where {T}
    i = ld.tmp_top                                  # int i = LD->tmp.top++
    ld.tmp_top += 1
    @assert i < TMP_PTR_SIZE
    ld.slots[ld.tmp_h + i + 1] = w                  # *valTermRef(LD->tmp.h[i]) = w
    return nothing
end

# PORT: pl-incl.h PopVal
# DIVERGES: returns the word (upstream assigns its argument).
"The word the last `PushVal!` kept, as a collection left it (pl-incl.h)."
function PopVal!(ld::PL_local_data{T})::word where {T}
    @assert ld.tmp_top > 0
    w = ld.slots[ld.tmp_h + ld.tmp_top]             # w = *valTermRef(LD->tmp.h[i])
    popTermRef(ld)                                  # setVar(*valTermRef(LD->tmp.h[i]))
    return w
end

# (untyped: an implementation's leaves may be of different concrete types under one term type)
"`p` is a compound `name/arity` (`hasFunctor`): a symbol head named `name` and `arity` arguments."
_hasFunctor(p, name, arity::Int) =
    kind(p) === EXPR && nchildren(p) == arity + 1 && kind(child(p, 1)) === SYM &&
    sym_key(child(p, 1)) == sym_key(name)

# PORT: pl-fli.h classify_exception
"The class of the ball term reference `exception` holds, `EXCEPT_NONE` for none (pl-fli.h)."
function classify_exception(ld::PL_local_data{T}, exception::Int)::except_class where {T}
    exception == 0 && return EXCEPT_NONE
    k, w, _ = _deref_loc(ld, -(exception + 1))      # valTermRef(exception); deRef (L1e e5: the words)
    return classify_exception_cells(ld, k, w)
end

# PORT: pl-fli.c classify_exception_p as classify_exception_cells
# DIVERGES: on a dereferenced location's `(kind, word)` (L1e e5), the functors compared as words.
# `error(resource_error(_), _)` is `EXCEPT_RESOURCE` since upstream's fix 85d0cc2
# (SWI-Prolog/swipl-devel#1535, docs/upstream_reports.md #5); until it the test was for the ATOM
# `resource_error`, which nothing raises, and the stack overflow's error ranked as an ordinary one.
"The class of the exception the dereferenced `(k, w)` holds (pl-fli.c `classify_exception_p`)."
function classify_exception_cells(
    ld::PL_local_data{T}, k::UInt8, w::word
)::except_class where {T}
    k == DU_CELL && return EXCEPT_NONE                                  # isVar(*p)
    if k == DU_WORD && isAtomW(w)                                       # isTextAtom(*p)
        w == builtin_atom("time_limit_exceeded") && return EXCEPT_TIMEOUT
    elseif k == DU_WORD && _is_gcompound(w)
        q = valPtr(w)
        f = ld.gstack[q]
        if f == builtin_functor("error", 2)                             # hasFunctor(*p, FUNCTOR_error2)
            ka, wa, _ = _deref_loc(ld, q + 1)                          # p = argTermP(*p, 0); deRef(p)
            ka == DU_WORD && _is_gcompound(wa) &&
                ld.gstack[valPtr(wa)] == builtin_functor("resource_error", 1) &&
                return EXCEPT_RESOURCE
            return EXCEPT_ERROR
        elseif f == builtin_functor("time_limit_exceeded", 1)
            return EXCEPT_TIMEOUT
        elseif f == builtin_functor("unwind", 1)
            ka, wa, _ = _deref_loc(ld, q + 1)
            ka == DU_WORD && isAtomW(wa) && wa == builtin_atom("abort") &&
                return EXCEPT_ABORT
            if ka == DU_WORD && _is_gcompound(wa)
                fa = ld.gstack[valPtr(wa)]
                fa == builtin_functor("halt", 1) &&
                    return EXCEPT_HALT
                fa == builtin_functor("thread_exit", 1) && return EXCEPT_THREAD_EXIT
            end
            return EXCEPT_UNWIND
        end
    end
    return EXCEPT_OTHER
end

# PORT: pl-fli.c PL_get_atom
# DIVERGES: returns the atom, or `nothing`, where upstream writes it through `a` and returns a Bool;
# on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): an atom word its symbol (`_atom_value`).
"The atom term reference `t` holds — a text atom or a reserved symbol such as `[]` — or `nothing` (pl-fli.c)."
function PL_get_atom(ld::PL_local_data{T}, t::term_t)::Union{Nothing, T} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD
        isAtomW(w) && return _atom_value(ld, w)             # isAtom(w)
    end
    return nothing
end

# ORIGINAL (R2 LB4 b2): the integer a `DU_VALUE` word that is not tagged holds, on a term type that tags no
# integer. Upstream keeps every integer of the tagged range tagged, so its `int` and `unsigned int` readers
# (swipl-devel cbf4e189 src/pl-fli.c:2004-2040) test the tag alone; a term type with no `Int64` payload
# (`_tagged_int_word`: the fixture `Term{Union{BigInt, Float64, String}}` of the D-0231 rows) writes even 0 as
# a value-table word, so on it the boot files' `:- meta_predicate` masks (`PL_cvt_i_uint`) read as no integer
# and five init.pl directives failed. `nothing` on every other type (`_holds_payload` is a compile-time
# constant: the branch folds away), and for a value that is not an integer of `Int64`'s range.
"The integer an untagged value word `w` holds on a term type that tags no integer, else `nothing` (see above)."
@inline function _untagged_int(
    ld::PL_local_data{T}, w::word
)::Union{Nothing, Int64} where {T}
    _holds_payload(T, Int64) && return nothing
    v = _indirect_value(ld, w)
    (isInteger(v) && integer_is_int64(v)) || return nothing
    return int64_value(v)
end

# PORT: pl-fli.c PL_get_integer
# (swipl-devel cbf4e189, src/pl-fli.c:2003-2016)
# DIVERGES: returns the value, or `nothing`, where upstream writes it through `i`; on the WORDS (L1e e2):
# a tagged integer's value (`valInt(w)`), or on a term type that tags no integer the value-table word's
# (`_untagged_int`).
"The C `int` term reference `t` holds — a tagged integer in `int`'s range — or `nothing` (pl-fli.c)."
function PL_get_integer(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    k == DU_VALUE || return nothing
    val = isTaggedIntW(w) ? valInt(w) : _untagged_int(ld, w)    # isTaggedInt(w); sword val = valInt(w)
    val === nothing && return nothing
    (val > typemax(Int32) || val < typemin(Int32)) && return nothing
    return Int(val)
end

# PORT: pl-fli.c PL_get_uint
# (pl-fli.c:2027-2039 at the pin, since MOD4)
# DIVERGES: returns the value, or `nothing`, where upstream writes it through `i`; on the WORDS, as
# `PL_get_integer` above (the untagged branch too).
"The C `unsigned int` term reference `t` holds — a tagged integer in `0..UINT_MAX` — or `nothing` (pl-fli.c)."
function PL_get_uint(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    k == DU_VALUE || return nothing
    val = isTaggedIntW(w) ? valInt(w) : _untagged_int(ld, w)    # isTaggedInt(w); sword val = valInt(w)
    val === nothing && return nothing
    (val < 0 || val > typemax(UInt32)) && return nothing   # val < 0 || val > UINT_MAX
    return Int(val)
end

# PORT: pl-fli.c PL_cvt_i_uint
# (pl-fli.c:1252-1263 at the pin, since MOD4)
# DIVERGES: returns the value, or `nothing` after the error, where upstream writes it through `c`;
# SYNC: 10.1.21 (`int_range_error`).
"""
The C `unsigned int` term reference `t` holds, or `nothing` after raising `representation_error(uint(T))`
(an integer above the range), `domain_error(not_less_than_zero, T)` or `type_error(integer, T)` (pl-fli.c).
"""
function PL_cvt_i_uint(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    c = PL_get_uint(ld, t)
    c === nothing || return c                               # if ( PL_get_uint(t, c) ) return true
    if PL_is_integer(ld, t)
        int_range_error(ld, t, mk_sym(T, :uint), true)
        return nothing
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
    return nothing
end

# PORT: pl-fli.c PL_cvt_i_bool
# DIVERGES: returns the Boolean, or `nothing` after the error, where upstream writes an `int` through `s`.
"The Boolean term reference `t` holds, or `nothing` after raising `type_error(bool, T)` (pl-fli.c)."
PL_cvt_i_bool(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_bool_ex(ld, t)

# PORT: pl-fli.c PL_cvt_i_int
# DIVERGES: returns the value, or `nothing` after the error, where upstream writes it through `c`.
"The C `int` term reference `t` holds, or `nothing` after the error of `PL_get_integer_ex` (pl-fli.c)."
PL_cvt_i_int(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_integer_ex(ld, t)

# PORT: pl-fli.c PL_cvt_i_int32
# DIVERGES: as `PL_cvt_i_int` (a C `int` is `int32_t`).
"The `int32_t` term reference `t` holds, or `nothing` after the error of `PL_get_integer_ex` (pl-fli.c)."
PL_cvt_i_int32(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_integer_ex(ld, t)

# PORT: pl-fli.c PL_cvt_i_uint32
# DIVERGES: as `PL_cvt_i_uint` (a C `unsigned int` is `uint32_t`).
"The `uint32_t` term reference `t` holds, or `nothing` after the error of `PL_cvt_i_uint` (pl-fli.c)."
PL_cvt_i_uint32(ld::PL_local_data{T}, t::term_t) where {T} = PL_cvt_i_uint(ld, t)

# PORT: pl-fli.c PL_cvt_i_long
# DIVERGES: returns the value, or `nothing` after the error, where upstream writes it through `c`.
"The C `long` term reference `t` holds, or `nothing` after the error of `PL_get_long_ex` (pl-fli.c)."
PL_cvt_i_long(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_long_ex(ld, t)

# PORT: pl-fli.c PL_cvt_i_size_t
# DIVERGES: returns the value (a `UInt64`: `size_t`), or `nothing` after the error, where upstream writes it
# through `c`; the method of `PL_get_size_ex` that keeps the C `size_t` range.
"The `size_t` term reference `t` holds, or `nothing` after the error of `PL_get_size_ex` (pl-fli.c)."
PL_cvt_i_size_t(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_size_ex(ld, t, UInt64)

# PORT: pl-fli.c PL_cvt_i_float
# DIVERGES: returns the value, or `nothing` after the error, where upstream writes it through `c`.
"The C `double` term reference `t` holds, or `nothing` after the error of `PL_get_float_ex` (pl-fli.c)."
PL_cvt_i_float(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_float_ex(ld, t)

# PORT: pl-fli.c PL_cvt_i_single
# DIVERGES: returns the `Float32`, or `nothing` after the error, where upstream writes `(float)f` through `c`.
"The C `float` term reference `t` holds, or `nothing` after the error of `PL_get_float_ex` (pl-fli.c)."
function PL_cvt_i_single(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Float32} where {T}
    f = PL_get_float_ex(ld, t)                              # if ( PL_get_float_ex(p, &f) )
    f === nothing && return nothing
    return Float32(f)                                       # *c = (float)f
end

# PORT: pl-fli.c PL_cvt_i_atom
# DIVERGES: returns the atom, or `nothing` after the error, where upstream writes it through `c`.
"The atom term reference `t` holds, or `nothing` after the error of `PL_get_atom_ex` (pl-fli.c)."
PL_cvt_i_atom(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_atom_ex(ld, t)

# PORT: pl-fli.c PL_cvt_i_address
# DIVERGES: returns the address (an integer: see `PL_get_pointer_ex`), or `nothing` after the error, where upstream
# writes a `void *` through `address`.
# The reader holds no cell across the call: a second thread and GC are not involved.
"The address term reference `t` holds, or `nothing` after the error of `PL_get_pointer_ex` (pl-fli.c)."
PL_cvt_i_address(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_pointer_ex(ld, t)

# PORT: pl-fli.c PL_cvt_o_int64
# (the C argument order is kept: the value `c`, then the term `p`)
"Unify the term `p` references with the integer `c`; a non-integer is a type error (pl-fli.c)."
PL_cvt_o_int64(ld::PL_local_data{T}, c::Int, p::term_t) where {T} =
    unify_int64_ex(ld, p, c, true)

# PORT: pl-fli.c PL_cvt_o_float
"Unify the term `p` references with the float `c` (pl-fli.c)."
PL_cvt_o_float(ld::PL_local_data{T}, c::Float64, p::term_t) where {T} =
    PL_unify_float(ld, p, c)

# PORT: pl-fli.c PL_cvt_o_single
# DIVERGES: the `Float32` widens to `Float64` exactly (C `double d = c`, in the call of `PL_unify_float`).
"Unify the term `p` references with the C `float` `c` (pl-fli.c)."
PL_cvt_o_single(ld::PL_local_data{T}, c::Float32, p::term_t) where {T} =
    PL_unify_float(ld, p, Float64(c))

# PORT: pl-fli.c PL_cvt_o_address
# DIVERGES: the address is an integer (as `PL_unify_pointer`), and the engine the first argument.
"Unify the term `p` references with the address `address`, an integer (pl-fli.c)."
PL_cvt_o_address(ld::PL_local_data{T}, address::Int, p::term_t) where {T} =
    PL_unify_pointer(ld, p, address)

# PORT: pl-fli.c PL_cvt_o_atom
"Unify the term `p` references with the atom `c` (pl-fli.c)."
PL_cvt_o_atom(ld::PL_local_data{T}, c::T, p::term_t) where {T} = PL_unify_atom(ld, p, c)

# PORT: pl-fli.c _PL_cvt_i_char
# (static bool _PL_cvt_i_char(term_t p, char *c, int mn, int mx), pl-fli.c:1165-1195 at the pin)
# DIVERGES: returns the byte `(char)i` / `txt.text.t[0]` (a `UInt8`: the caller reads it as `char`'s signedness), or `nothing`
# after the error, where upstream writes it through `c`. `PL_get_text` returns a text that is not canonical (UTF-8), so it is
# canonicalised (`PL_canonicalise_text`) before upstream's test `txt.encoding == ENC_ISO_LATIN_1`: an atom or a string upstream
# keeps in ISO Latin-1 when every character fits, the same set.
"The byte the C character term reference `p` holds — an integer in `mn..mx` or a one-character text — or `nothing` after an error (pl-fli.c)."
function _PL_cvt_i_char(
    ld::PL_local_data{T}, p::term_t, mn::Int, mx::Int
)::Union{Nothing, UInt8} where {T}
    valid_term_t(ld, p)                                 # valid_term_t(p)
    i = PL_get_integer(ld, p)                               # PL_get_integer(p, &i)
    if i !== nothing && i >= mn && i <= mx
        return UInt8(i & 0xff)                              # *c = (char)i
    end
    mark = PL_STRINGS_MARK(ld)
    txt = PL_get_text(ld, p, CVT_ATOM | CVT_STRING | CVT_LIST)
    rc =
        txt !== nothing && PL_canonicalise_text(txt) == 1 &&
        txt.length == 1 && txt.encoding === ENC_ISO_LATIN_1
    PL_STRINGS_RELEASE(ld, mark)
    if txt !== nothing && rc
        return txt.text[1]                                  # *c = txt.text.t[0]
    end

    if PL_is_integer(ld, p)
        int_range_error(ld, p, mk_sym(T, mn < 0 ? :char : :uchar), mn == 0)     # SYNC: 10.1.21
        return nothing
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), p)
    return nothing
end

# PORT: pl-fli.c PL_cvt_i_schar
# DIVERGES: returns the `Int8`, or `nothing` after the error, where upstream writes it through `c`.
"The C `signed char` term reference `p` holds, or `nothing` after `representation_error(char(P))` or `type_error(integer, P)` (pl-fli.c)."
function PL_cvt_i_schar(ld::PL_local_data{T}, p::term_t)::Union{Nothing, Int8} where {T}
    b = _PL_cvt_i_char(ld, p, -128, 127)                    # SCHAR_MIN, SCHAR_MAX
    b === nothing && return nothing
    return reinterpret(Int8, b)
end

# PORT: pl-fli.c PL_cvt_i_uchar
# DIVERGES: returns the `UInt8`, or `nothing` after the error, where upstream writes it through `c`; the error of an
# integer above the range is `representation_error(uchar(P))`.
"The C `unsigned char` term reference `p` holds, or `nothing` after `representation_error(uchar(P))`, `domain_error(not_less_than_zero, P)` or `type_error(integer, P)` (pl-fli.c)."
function PL_cvt_i_uchar(ld::PL_local_data{T}, p::term_t)::Union{Nothing, UInt8} where {T}
    return _PL_cvt_i_char(ld, p, 0, 255)                    # 0, UCHAR_MAX
end

# PORT: pl-fli.c PL_cvt_i_char
# DIVERGES: returns the value as `Cchar` (the signedness of C's `char` on the platform), or `nothing` after the error, where
# upstream writes it through `c`; `((char) 255 == -1)` is `Cchar === Int8` (signed on x86, unsigned on ARM).
"The C `char` term reference `p` holds, or `nothing` after the error of `PL_cvt_i_schar` or `PL_cvt_i_uchar` (pl-fli.c)."
function PL_cvt_i_char(ld::PL_local_data{T}, p::term_t)::Union{Nothing, Cchar} where {T}
    return Cchar === Int8 ? PL_cvt_i_schar(ld, p) : PL_cvt_i_uchar(ld, p)
end

# PORT: pl-fli.c _PL_cvt_i_short
# (static bool _PL_cvt_i_short(term_t p, short *s, int mn, int mx), pl-fli.c:1214-1230 at the pin)
# DIVERGES: returns the integer (in `mn..mx`, the caller narrows it), or `nothing` after the error, where upstream writes
# `(short)i` through `s`.
"The C `short` term reference `p` holds as an `Int` in `mn..mx`, or `nothing` after the error (pl-fli.c)."
function _PL_cvt_i_short(
    ld::PL_local_data{T}, p::term_t, mn::Int, mx::Int
)::Union{Nothing, Int} where {T}
    valid_term_t(ld, p)                                 # valid_term_t(p)
    i = PL_get_integer(ld, p)                               # PL_get_integer(p, &i)
    if i !== nothing && i >= mn && i <= mx
        return i                                            # *s = (short)i
    end

    if PL_is_integer(ld, p)
        int_range_error(ld, p, mk_sym(T, mn < 0 ? :short : :ushort), mn == 0)   # SYNC: 10.1.21
        return nothing
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), p)
    return nothing
end

# PORT: pl-fli.c PL_cvt_i_short
# DIVERGES: returns the `Int16`, or `nothing` after the error, where upstream writes it through `s`.
"The C `short` term reference `p` holds, or `nothing` after `representation_error(short(P))` or `type_error(integer, P)` (pl-fli.c)."
function PL_cvt_i_short(ld::PL_local_data{T}, p::term_t)::Union{Nothing, Int16} where {T}
    i = _PL_cvt_i_short(ld, p, -32768, 32767)               # SHORT_MIN, SHORT_MAX
    i === nothing && return nothing
    return Int16(i)
end

# PORT: pl-fli.c PL_cvt_i_ushort
# DIVERGES: returns the `UInt16`, or `nothing` after the error, where upstream writes it through `s`.
"The C `unsigned short` term reference `p` holds, or `nothing` after `representation_error(ushort(P))`, `domain_error(not_less_than_zero, P)` or `type_error(integer, P)` (pl-fli.c)."
function PL_cvt_i_ushort(ld::PL_local_data{T}, p::term_t)::Union{Nothing, UInt16} where {T}
    i = _PL_cvt_i_short(ld, p, 0, 65535)                    # 0, USHORT_MAX
    i === nothing && return nothing
    return UInt16(i)
end

# PORT: pl-fli.c PL_cvt_i_int64
# DIVERGES: returns the value, or `nothing` after the error, where upstream writes it through `c`.
"The `int64_t` term reference `p` holds, or `nothing` after the error of `PL_get_int64_ex` (pl-fli.c)."
PL_cvt_i_int64(ld::PL_local_data{T}, p::term_t) where {T} = PL_get_int64_ex(ld, p)

# PORT: pl-fli.c PL_cvt_i_llong
# DIVERGES: as `PL_cvt_i_int64` (SIZEOF_LONG_LONG == 8): returns the value, or `nothing` after the error.
"The C `long long` term reference `p` holds, or `nothing` after the error of `PL_cvt_i_int64` (pl-fli.c)."
PL_cvt_i_llong(ld::PL_local_data{T}, p::term_t) where {T} = PL_cvt_i_int64(ld, p)

# PORT: pl-fli.c PL_cvt_i_uint64
# DIVERGES: returns the value (a `UInt64`), or `nothing` after the error, where upstream writes it through `c`.
# DIVERGES (TYPE/THREAD/MEMORY): no `GET_LD` (the engine `ld` is the argument, so a second thread passes its own and reads
# its own term references); the value is a Julia `UInt64`, owned by the GC: a collection moves no term reference and
# nothing is released.
"The `uint64_t` term reference `p` holds, or `nothing` after the error of `PL_get_uint64_ex` (pl-fli.c)."
PL_cvt_i_uint64(ld::PL_local_data{T}, p::term_t) where {T} = PL_get_uint64_ex(ld, p)

# PORT: pl-fli.c PL_cvt_i_ulong
# DIVERGES: returns the value, or `nothing` after the error; upstream's `#if SIZEOF_LONG == 8` is a test of the constant.
# DIVERGES (TYPE/THREAD/MEMORY): as `PL_cvt_i_uint64`: the engine is the argument, the value a GC-owned `UInt64`.
"The C `unsigned long` term reference `p` holds, or `nothing` after the error of `PL_cvt_i_uint64` (pl-fli.c)."
PL_cvt_i_ulong(ld::PL_local_data{T}, p::term_t) where {T} =
    sizeof(Culong) == 8 ? PL_cvt_i_uint64(ld, p) : PL_cvt_i_uint(ld, p)

# PORT: pl-fli.c PL_cvt_i_ullong
# DIVERGES: as `PL_cvt_i_uint64` (SIZEOF_LONG_LONG == 8): returns the value, or `nothing` after the error.
# DIVERGES (TYPE/THREAD/MEMORY): as `PL_cvt_i_uint64`: the engine is the argument, the value a GC-owned `UInt64`.
"The C `unsigned long long` term reference `p` holds, or `nothing` after the error of `PL_cvt_i_uint64` (pl-fli.c)."
PL_cvt_i_ullong(ld::PL_local_data{T}, p::term_t) where {T} = PL_cvt_i_uint64(ld, p)

# PORT: pl-fli.c PL_cvt_i_string
# DIVERGES: returns the text's bytes, or `nothing` after the error, where upstream writes a `char *` through `c`; the bytes are
# without the terminating NUL. `REP_SP` (a macro for `sp_encoding`) is `PL_cvt_encoding()`.
"The bytes, in the encoding `PL_cvt_set_encoding` set (UTF-8), of the atom or string term reference `p` holds, or `nothing` after the error of `PL_get_text` (pl-fli.c)."
function PL_cvt_i_string(
    ld::PL_local_data{T}, p::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    return PL_get_chars(ld, p, CVT_ATOM | CVT_STRING | CVT_EXCEPTION | PL_cvt_encoding())
end

# PORT: pl-fli.c PL_cvt_i_codes
# DIVERGES: as `PL_cvt_i_string`: the bytes of the code or character list `p` holds, or `nothing` after the error
# `PL_get_text` raises under CVT_EXCEPTION.
"The bytes, as `PL_cvt_i_string`'s, of the code or character list term reference `p` holds, or `nothing` after the error of `PL_get_text` (pl-fli.c)."
function PL_cvt_i_codes(
    ld::PL_local_data{T}, p::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    return PL_get_chars(ld, p, CVT_LIST | CVT_EXCEPTION | PL_cvt_encoding())
end

# PORT: pl-fli.c PL_unify_chars
# (pl-fli.c:3674-3706 at the pin)
# DIVERGES: `s` is a byte vector (upstream's `const char *`), `len == -1` is `(size_t)-1` (`strlen`). `flags` is the type
# (`PL_ATOM`, `PL_STRING`, `PL_CODE_LIST`, `PL_CHAR_LIST`) or-ed with `REP_UTF8` or `REP_MB` (`ENC_ANSI`), else ISO Latin-1.
# `PL_free_text` (src/os/pl-text.jl) frees nothing, Julia's GC owns the bytes: its call is left away.
"Unify the term `t` references with the text `s` (`len` bytes) made the type `flags` names (pl-fli.c)."
function PL_unify_chars(
    ld::PL_local_data{T}, t::term_t, flags::Int, len::Int, s::AbstractVector{UInt8}
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    len == -1 && (len = _c_strlen(s))                       # if ( len == (size_t)-1 ) len = strlen(s)
    enc = if (flags & Int(REP_UTF8)) != 0                   # text.encoding = REP_UTF8, REP_MB or Latin-1
        ENC_UTF8
    else
        ((flags & Int(REP_MB)) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)
    end
    text = PL_chars_t(Vector{UInt8}(s[1:len]), len, enc, false)    # text.length = len; text.canonical = false
    flags &= ~Int(REP_UTF8 | REP_MB)                        # flags &= ~(REP_UTF8|REP_MB|REP_ISO_LATIN_1)
    tail = 0
    if (flags & PL_DIFF_LIST) != 0                          # if ( (flags & PL_DIFF_LIST) )
        tail = t + 1
        flags &= ~PL_DIFF_LIST
    end
    return PL_unify_text(ld, t, tail, text, flags)
end

# PORT: pl-fli.c PL_cvt_o_string
# DIVERGES: `c` is a Julia `String` (upstream's `const char *`), its bytes read in the encoding `REP_SP` names; the term is an ATOM, as upstream's
# `PL_ATOM|REP_SP` (not a string: the name is upstream's).
"Unify the term `p` references with the atom whose text is `c` (pl-fli.c)."
PL_cvt_o_string(ld::PL_local_data{T}, c::String, p::term_t) where {T} =
    PL_unify_chars(ld, p, PL_ATOM | Int(PL_cvt_encoding()), -1, codeunits(c))

# PORT: pl-fli.c PL_cvt_o_codes
# DIVERGES: as `PL_cvt_o_string`: `c` a `String`, its bytes unified as the code list of its characters.
"Unify the term `p` references with the code list of the text `c` (pl-fli.c)."
PL_cvt_o_codes(ld::PL_local_data{T}, c::String, p::term_t) where {T} =
    PL_unify_chars(ld, p, PL_CODE_LIST | Int(PL_cvt_encoding()), -1, codeunits(c))

# PORT: pl-text.h PL_chars_alloc_t
# DIVERGES: an `Int` (the enum's six values are the constants below, in upstream's order).
"The storage class of a text (pl-text.h `PL_chars_alloc_t`)."
const PL_chars_alloc_t = Int
"Storage class: not initialised (pl-text.h)."
const PL_CHARS_VIRGIN = 0
"Storage class: malloced data, the text's own (pl-text.h)."
const PL_CHARS_MALLOC = 1
"Storage class: stored in the buffer ring (pl-text.h)."
const PL_CHARS_STACK = 2
"Storage class: stored in the program area, as an atom's text (pl-text.h)."
const PL_CHARS_HEAP = 3
"Storage class: stored on the global stack, as a string's text (pl-text.h)."
const PL_CHARS_PROLOG_STACK = 4
"Storage class: stored in the text's in-line buffer (pl-text.h)."
const PL_CHARS_LOCAL = 5
"`sizeof(text->buf)` of pl-text.h `PL_chars_t`: the bytes, with the terminating zero, a `PL_CHARS_LOCAL` text can have."
const PL_CHARS_BUFSIZE = 100

# PORT: pl-text.h PL_chars_t
# DIVERGES: the text is a byte vector in its encoding — ISO Latin-1, or UTF-8 (ENC_UTF8) where
# upstream holds `pl_wchar_t` (ENC_WCHAR), as the term interface's texts are UTF-8; no `buf` (Julia's GC owns the
# bytes): `storage` says where upstream would hold the text, which decides what takes a string buffer. A UTF-8 text is NEVER canonical, as
# upstream's never is: `PL_canonicalise_text` recodes it to ISO Latin-1 or `ENC_WCHAR` (since L1b
# stage A, an `ENC_WCHAR` text is upstream's buffer: native 4-byte `pl_wchar_t`s).
"A text, its encoding and its storage class (pl-text.h)."
mutable struct PL_chars_t
    text::Vector{UInt8}             # the text
    length::Int                     # its length, in characters
    encoding::IOENC                 # how it is encoded
    canonical::Bool                 # true: ENC_ISO_LATIN_1 or ENC_WCHAR, never ENC_UTF8
    storage::PL_chars_alloc_t       # how it is stored
end

# ORIGINAL: upstream's callers that fill a `PL_chars_t` by hand from bytes they hold set `PL_CHARS_HEAP`.
"A text of bytes the caller holds: storage class `PL_CHARS_HEAP`."
PL_chars_t(text::Vector{UInt8}, length::Int, encoding::IOENC, canonical::Bool)::PL_chars_t =
    PL_chars_t(text, length, encoding, canonical, PL_CHARS_HEAP)

# ORIGINAL (LEFTROWS8): upstream hands a `pl_wchar_t *` (a 32-bit `wchar_t` on Linux) and a length to its wide-text
# functions, which build a `PL_chars_t` of it by hand (`txt.text.w = s; txt.length = len; txt.encoding = ENC_WCHAR`);
# the text of the first `len` wide characters of `s` (`len == -1`: up to the first zero, `wcslen`), ENC_WCHAR as the
# 4-byte native `pl_wchar_t`s (see `PL_chars_t`), not canonical.
"The not canonical `ENC_WCHAR` text of the first `len` wide characters of `s`; `len == -1`: up to its first zero."
function _wchars_text(len::Int, s::AbstractVector{UInt32})::PL_chars_t
    if len == -1                                            # if ( len == (size_t)-1 ) len = wcslen(s)
        z = findfirst(iszero, s)
        len = z === nothing ? length(s) : z - 1
    end
    bytes = Vector{UInt8}(reinterpret(UInt8, s[1:len]))     # txt.text.w = s
    return PL_chars_t(bytes, len, ENC_WCHAR, false)         # txt.length = len; txt.canonical = false
end

# PORT: pl-fli.c PL_new_atom_wchars
# DIVERGES: `s` is a vector of wide characters (`pl_wchar_t`s) and the atom is returned as the term type's atom, or `nothing`
# where upstream returns 0 (`textToAtom` raised its error); as `PL_new_atom_nchars` the atom is entered in the
# table. NOT PORTED: `if (
# !GD->initialised ) initAtoms()` (the table of an engine is initialised when its database is built), `PL_free_text`
# (Julia's GC owns the bytes).
"The atom whose text is the first `len` wide characters of `s`; `len == -1` up to the first zero (pl-fli.c)."
function PL_new_atom_wchars(
    ld::PL_local_data{T}, len::Int, s::AbstractVector{UInt32}
)::Union{Nothing, T} where {T}
    txt = _wchars_text(len, s)                              # txt.text.w = s; txt.length = len; ENC_WCHAR
    a = textToAtom(ld, txt)                                 # a = textToAtom(&txt)
    a === nothing && return nothing
    _atom_word!(ld, a)                                      # lookupBlob(): the atom is in the table
    return a
end

# PORT: pl-fli.c PL_unify_wchars_diff
# DIVERGES: `s` is a vector of wide characters (`pl_wchar_t`s), `len == -1` is `(size_t)-1` (`wcslen`). The
# call of `PL_free_text`, which frees nothing here, is left away. `tail` is the term reference left holding a list's
# unbound end (0: none).
"Unify the term `t` references with the text of the first `len` wide characters of `s`, made the type `flags` names (pl-fli.c)."
function PL_unify_wchars_diff(
    ld::PL_local_data{T},
    t::term_t,
    tail::term_t,
    flags::Int,
    len::Int,
    s::AbstractVector{UInt32}
)::Bool where {T}
    valid_term_t(ld, t)                                     # valid_term_t(t)
    tail != 0 && valid_term_t(ld, tail)                     # if ( tail ) valid_term_t(tail)
    text = _wchars_text(len, s)                             # text.text.w = s; text.length = len; ENC_WCHAR
    return PL_unify_text(ld, t, tail, text, flags)          # rc = PL_unify_text(t, tail, &text, flags)
end

# PORT: pl-fli.c PL_unify_wchars
# DIVERGES: as `PL_unify_wchars_diff`.
"Unify the term `t` references with the text of the first `len` wide characters of `s`, made the type `flags` names (pl-fli.c)."
function PL_unify_wchars(
    ld::PL_local_data{T}, t::term_t, flags::Int, len::Int, s::AbstractVector{UInt32}
)::Bool where {T}
    return PL_unify_wchars_diff(ld, t, 0, flags, len, s)
end

# PORT: pl-fli.c PL_put_wchars
# DIVERGES: as `PL_unify_wchars_diff`.
"Make the term reference `t` hold the text of the first `len` wide characters of `s`, made the type `flags` names (pl-fli.c)."
function PL_put_wchars(
    ld::PL_local_data{T}, t::term_t, flags::Int, len::Int, s::AbstractVector{UInt32}
)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    return PL_put_variable(ld, t) && PL_unify_wchars_diff(ld, t, 0, flags, len, s)
end

# PORT: pl-fli.c nul_terminated_text
# SYNC: 10.1.21
# DIVERGES: the call of `PL_free_text`, which frees nothing here, is left away.
"""
Whether `text` has no 0 code, so that it may be passed as a 0-terminated string. If it has one the answer is false, with
`representation_error(nul_terminated_string(Culprit))` raised under `CVT_EXCEPTION` (pl-fli.c).
"""
function nul_terminated_text(
    ld::PL_local_data{T}, culprit::term_t, text::PL_chars_t, flags::UInt32
)::Bool where {T}
    nul = if text.encoding === ENC_WCHAR
        any(iszero, reinterpret(UInt32, text.text))         # while(w < e && *w) w++; nul = (w < e)
    else
        any(iszero, text.text)                              # memchr(text->text.t, 0, text->length) != NULL
    end
    nul || return true
    (flags & CVT_EXCEPTION) != 0 && return PL_error(
        ld, ERR_REPRESENTATION_CULPRIT, mk_sym(T, :nul_terminated_string), culprit
    )
    return false
end

# PORT: pl-fli.c PL_get_wchars
# SYNC: 10.1.21
# DIVERGES: returns the wide characters (`UInt32`, a `pl_wchar_t` is 32 bits), or `nothing` where upstream returns false (the
# error raised under `CVT_EXCEPTION`, as `PL_get_text`), where upstream writes `*length` and `*s`; the vector is the caller's own.
# `len` says whether the C's call passes a `length` pointer: false is upstream's NULL, and the text may hold no 0 code.
"The text term reference `l` holds, as `flags` (`CVT_*`) allow it, as wide characters; `nothing` if it holds none (pl-fli.c)."
function PL_get_wchars(
    ld::PL_local_data{T}, l::term_t, flags::UInt32, len::Bool=true
)::Union{Nothing, Vector{UInt32}} where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    mark = PL_STRINGS_MARK_IF_MALLOC(ld, flags)
    text = PL_get_text(ld, l, flags)
    rc =
        text !== nothing &&
        PL_promote_text(ld, text) &&
        (len || nul_terminated_text(ld, l, text, flags)) &&
        PL_save_text(ld, text, flags)
    PL_STRINGS_RELEASE_IF_MALLOC(ld, mark)
    (text === nothing || !rc) && return nothing
    return Vector{UInt32}(reinterpret(UInt32, text.text))   # *length = text.length; *s = text.text.w
end

# PORT: pl-fli.c PL_get_list_nchars
# SYNC: 10.1.21
# DIVERGES: returns the ISO Latin-1 bytes (their number is upstream's `*length`), or `nothing` where upstream returns false,
# where upstream writes `*length` and `*s`; the string buffer `flags` (`BUF_*`) names is taken and, for `BUF_MALLOC`, given back as
# upstream's, but the bytes are a vector of the caller's own (`codes_or_chars_to_buffer`): no `PL_malloc` copy.
# `len` says whether the C's call passes a `length` pointer: false is upstream's NULL, and the list may hold no 0 code.
"The ISO Latin-1 bytes of the code or character list term reference `l` holds, or `nothing` (pl-fli.c)."
function PL_get_list_nchars(
    ld::PL_local_data{T}, l::term_t, flags::UInt32=UInt32(BUF_DISCARDABLE), len::Bool=true
)::Union{Nothing, Vector{UInt8}} where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    b, _ = codes_or_chars_to_buffer(ld, l, Int(flags), false)   # b = codes_or_chars_to_buffer(l, flags, false, &result)
    b === nothing && return nothing
    nul = !len && any(iszero, b)                            # memchr(baseBuffer(b, char), 0, len)
    if nul || (flags & BUF_MALLOC) != 0                     # *s = PL_malloc(len+1); memcpy(*s, r, len+1)
        sb = currentBuffer(ld.fli.string_buffers)           # b, where `flags` has `BUF_STACK` too
        sb === nothing || unfindBuffer(ld.fli, sb.buf, Int(flags))  # unfindBuffer(b, flags)
    end
    if nul
        (flags & CVT_EXCEPTION) != 0 && PL_error(
            ld, ERR_REPRESENTATION_CULPRIT, mk_sym(T, :nul_terminated_string), l
        )
        return nothing
    end
    return b                                                # *s = r; NUL not kept
end

# PORT: pl-fli.c PL_get_list_chars
# DIVERGES: as `PL_get_list_nchars`.
"The ISO Latin-1 bytes of the code or character list term reference `l` holds, or `nothing` (pl-fli.c)."
function PL_get_list_chars(
    ld::PL_local_data{T}, l::term_t, flags::UInt32=UInt32(BUF_DISCARDABLE)
)::Union{Nothing, Vector{UInt8}} where {T}
    return PL_get_list_nchars(ld, l, flags, false)      # PL_get_list_nchars(l, NULL, s, flags)
end

# PORT: pl-fli.c PL_quote
# DIVERGES: `s` is a byte vector read as a C string (up to its first NUL byte) and the quoted text is returned as a fresh
# byte vector without the terminating NUL, where upstream returns a `char *` in a stack buffer (`BUF_STACK`).
"The bytes of `s` between two `chr` characters, each `chr` inside doubled (pl-fli.c)."
function PL_quote(ld::PL_local_data, chr::Int, s::AbstractVector{UInt8})::Vector{UInt8}
    findBuffer(ld, BUF_STACK)                               # Buffer b = findBuffer(BUF_STACK), left to the mark or the frame
    ch = UInt8(chr & 0xff)                                  # (char)chr
    b = UInt8[ch]                                           # addBuffer(b, (char)chr, char)
    for c in s
        c == 0x00 && break                                  # for(; *s; s++)
        (c % Cchar) == chr && push!(b, ch)                  # if ( *s == chr ) addBuffer(b, (char)chr, char)
        push!(b, c)                                         # addBuffer(b, *s, char)
    end
    push!(b, ch)                                            # addBuffer(b, (char)chr, char); EOS not kept
    return b
end

# PORT: pl-fli.c PL_get_long
# DIVERGES: returns the value, or `nothing`, where upstream writes it through `i`; `LONG_MIN` and `LONG_MAX` are `Clong`'s.
"The C `long` term reference `t` holds — an integer in `Clong`'s range — or `nothing` (pl-fli.c)."
function PL_get_long(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    i64 = PL_get_int64(ld, t)                               # valInt(w) of a tagged integer, or get_int64(w, &i64)
    i64 === nothing && return nothing
    (i64 > typemax(Clong) || i64 < typemin(Clong)) && return nothing    # i64 <= LONG_MAX && i64 >= LONG_MIN
    return i64
end

# PORT: pl-fli.c PL_get_int64
# DIVERGES: returns the value, or `nothing`, where upstream writes it through `i`; on the WORDS (`valHandle(t)`, `_deref_loc`,
# L1d step 7a): a tagged integer its value, a value-table integer that fits `Int64` (`get_int64`) its value (a slot's side value too).
"The `int64_t` term reference `t` holds — an integer in `Int64`'s range — or `nothing` (pl-fli.c)."
function PL_get_int64(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    k == DU_VALUE || return nothing
    isTaggedIntW(w) && return Int(valInt(w))                # isTaggedInt(w)
    v = _indirect_value(ld, w)
    (isInteger(v) && integer_is_int64(v)) && return Int(int64_value(v))   # get_int64(w, i)
    return nothing
end

# PORT: pl-fli.c atom_to_bool
# DIVERGES: `nothing` for neither, where upstream returns -1.
"The Boolean atom `a` names — `true`/`on` or `false`/`off` — or `nothing` (pl-fli.c)."
function atom_to_bool(ld::PL_local_data{T}, a::T)::Union{Nothing, Bool} where {T}
    k = sym_key(a)
    (k == sym_key(mk_sym(T, Symbol("true"))) || k == sym_key(mk_sym(T, :on))) && return true
    (k == sym_key(mk_sym(T, Symbol("false"))) || k == sym_key(mk_sym(T, :off))) &&
        return false
    return nothing
end

# PORT: pl-fli.c PL_get_stdbool
# DIVERGES: returns the Boolean, or `nothing`, where upstream writes it through `b`.
"The Boolean term reference `t` holds — `true`/`on`, `false`/`off`, `1` or `0` — or `nothing` (pl-fli.c)."
function PL_get_stdbool(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Bool} where {T}
    k, x, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t) (L1e e2: the words)
    k == DU_WORD && isAtomW(x) && return atom_to_bool(ld, _atom_value(ld, x))   # isAtom(w)
    if k == DU_VALUE                                        # w == consInt(0) / consInt(1)
        isTaggedIntW(x) && valInt(x) == 0 && return false
        isTaggedIntW(x) && valInt(x) == 1 && return true
    end
    return nothing
end

# PORT: pl-fli.c PL_get_functor
# DIVERGES: returns `(name, arity)`, or `nothing`, where upstream writes a `functor_t` (as
# `PL_get_name_arity`: an atom goal makes no functor-table entry). On the WORDS (`valHandle(t)`,
# `_deref_loc`): a compound word's functor from the functor table; an atom word (every kernel atom is
# a callable atom or a reserved symbol) as `name/0`. A compound whose head is no symbol (the kernel's
# `$expr/n`) has NO functor here — it names no predicate (query_answers, get_head_functor, callProlog
# refuse it).
"The functor of the term `t` references — `(name, arity)` of a compound or an atom — or `nothing` (pl-fli.c)."
function PL_get_functor(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD
        if _is_gcompound(w)                                 # isTerm(w): *f = functorTerm(w)
            f = ld.gstack[valPtr(w)]
            name = nameFunctor(ld.functors, f)
            name == ld.atom_dexpr && return nothing
            return (_atom_value(ld, name), arityFunctor(ld.functors, f))
        end
        a = _atom_value(ld, w)                              # a non-text blob has no functor
        (isCallableAtom(a) || is_reserved_symbol(a)) && return (a, 0)   # isCallableAtom(w) || isReservedSymbol(w)
    end
    return nothing
end

# PORT: pl-fli.c PL_get_intptr
# DIVERGES: upstream's `#if` takes `PL_get_int64` where a `long` is smaller than a 64-bit pointer (Windows) and `PL_get_long`
# elsewhere, where the two answer the same: `PL_get_int64` on every platform.
"The `intptr_t` term reference `t` holds, or `nothing` (pl-fli.c)."
PL_get_intptr(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_int64(ld, t)

# PORT: pl-fli.c PL_get_bool
# DIVERGES: as `PL_get_stdbool` (upstream writes an `int`).
"The Boolean term reference `t` holds, or `nothing` (pl-fli.c)."
PL_get_bool(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_stdbool(ld, t)

# PORT: pl-fli.c PL_get_name_arity_sz as PL_get_name_arity
# DIVERGES: returns `(name, arity)`, or `nothing`, where upstream writes them through pointers; a
# compound whose head is no symbol (the kernel's `$expr/n`) is named `$expr`, its arity the number
# of its children, as the writer writes it. On the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b —
# the FLI readers the writer calls, L1e done early): a compound word's functor from the functor table
# (`valueFunctor(functorTerm(w))`), the reserved `$expr` named as above; an atom word's symbol.
"The name and arity of the compound or the text atom term reference `t` holds, or `nothing` (pl-fli.c)."
function PL_get_name_arity(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD
        if _is_gcompound(w)                                 # isTerm(w)
            f = ld.gstack[valPtr(w)]                        # functorTerm(w)
            name = nameFunctor(ld.functors, f)
            arity = arityFunctor(ld.functors, f)
            name == ld.atom_dexpr && return (mk_sym(T, Symbol("\$expr")), arity)
            return (_atom_value(ld, name), arity)
        end
        a = _atom_value(ld, w)
        isTextAtom(a) && return (a, 0)                      # isTextAtom(w)
    end
    return nothing
end

# PORT: pl-fli.c PL_get_term_value
# DIVERGES: returns `(type, value)` — the value upstream writes into the `term_value_t` union through `val` — or `nothing`
# where upstream returns 0 (a number whose float promotion fails: the exception is pending). The value is `nothing` for
# `PL_VARIABLE` (the union is left unset), the `Int` for `PL_INT64` (`val->i`), the `Float64` for `PL_INTEGER`,
# `PL_RATIONAL` and `PL_FLOAT` (`val->f`), the `String` for `PL_STRING` (`val->s`: a fresh string, not the string's own
# buffer), the atom for `PL_ATOM`, `PL_NIL` and `PL_BLOB` (`val->a`), the `(name, arity)` of the functor for `PL_TERM`,
# `PL_LIST_PAIR` and `PL_DICT` (`val->t`; a compound whose head is no symbol, the kernel's `$expr/n`, is named `$expr`, as
# `PL_get_name_arity`'s). THREAD/MEMORY: none — a read of one term reference, nothing kept; a second thread cannot see the
# reference, and a collection moves only the words the reference holds. On the WORDS (`valHandle(t)`, `_deref_loc`): a tagged
# integer or a value-table word whose entry is an integer, a rational, a float or a string (upstream's tags TAG_INTEGER,
# TAG_FLOAT, TAG_STRING), an atom word, a compound word, an unbound cell or an attributed variable (TAG_VAR, TAG_ATTVAR).
"The coarse type of the term reference `t` holds and its value, as `(type, value)` (pl-fli.c; deprecated upstream); `nothing` if the number has no float promotion."
function PL_get_term_value(
    ld::PL_local_data{T}, t::term_t
)::Union{
    Nothing, Tuple{Int, Union{Nothing, Int, Float64, String, T, Tuple{T, Int}}}
} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t); rval = type_map[tag(w)]
    if k == DU_CELL || k == DU_ATTVAR
        return (PL_VARIABLE, nothing)                       # case PL_VARIABLE: break
    elseif k == DU_VALUE
        n = number()
        if isTaggedIntW(w)
            n.i = valInt(w)                                 # get_number(w, &n): a tagged integer
            n.type = V_INTEGER
        else
            v = _indirect_value(ld, w)
            isString(v) && return (PL_STRING, string_value(v))      # val->s = getCharsString(w, NULL)
            isFloat(v) && return (PL_FLOAT, float_value(v))         # val->f = valFloat(w)
            isRational(v) || error("PL_get_term_value: not a number or a string")     # default: assert(0)
            get_number(v, n)                                # case PL_INTEGER: /* == isRational() */
        end
        if n.type === V_INTEGER
            return (PL_INT64, Int(n.i))                     # val->i = n.value.i; return PL_INT64
        end
        t0 = n.type
        promoteToFloatNumber(ld, n) || return nothing       # return 0
        return (t0 === V_MPZ ? PL_INTEGER : PL_RATIONAL, n.f)   # val->f = n.value.f
    elseif k == DU_WORD
        if _is_gcompound(w)
            f = ld.gstack[valPtr(w)]                        # FunctorDef fd = valueFunctor(functorTerm(w))
            name = nameFunctor(ld.functors, f)
            arity = arityFunctor(ld.functors, f)
            nm = name == ld.atom_dexpr ? mk_sym(T, Symbol("\$expr")) : _atom_value(ld, name)
            f == ld.functor_dot2 && return (PL_LIST_PAIR, (nm, arity))   # fd->functor == FUNCTOR_dot2
            name == ATOM_dict && return (PL_DICT, (nm, arity))           # val->t.name == ATOM_dict
            return (PL_TERM, (nm, arity))                   # val->t.name = fd->name; val->t.arity = fd->arity
        elseif isAtomW(w)
            a = _atom_value(ld, w)                          # val->a = (atom_t)w
            isTextAtom(a) && return (PL_ATOM, a)
            w == ld.atom_nil_w && return (PL_NIL, a)        # val->a == ATOM_nil
            return (PL_BLOB, a)
        end
    end
    error("PL_get_term_value: unknown term word")           # default: assert(0)
end

# PORT: pl-fli.c is_text_value
# DIVERGES: the value is its type tag (`pl_value_t`'s `type`, as `PL_get_term_value` returns it first); `flags` are the `CVT_*`
# flags of `PL_get_nchars`.
"Whether a value of type `type` (`PL_STRING`, `PL_ATOM`, …) is text under the conversion flags `flags` (pl-fli.c)."
function is_text_value(type::Int, flags::UInt32)::Bool
    if type == PL_STRING
        return true
    elseif type == PL_ATOM
        return (flags & CVT_ATOM) != 0                          # !!(flags&CVT_ATOM)
    elseif type == PL_INTEGER || type == PL_RATIONAL
        return (flags & CVT_FLOAT) == 0                         # !(flags&CVT_FLOAT)
    else
        return false
    end
end

# PORT: pl-fli.c _PL_get_arg
# DIVERGES: a compound whose head is no symbol (`$expr/n`) has every child as an argument (see
# `PL_get_name_arity`), so its argument `index` is child `index`; else child `index + 1`.
# On the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): a compound word's argument cell into `a` as `linkValI` reads it
# (`_slot_from_cell!`: the cell's word, or a reference to it — an unbound cell, or a value-table word,
# which upstream copies as its indirect and a slot does not hold); on the cells a `$expr/n` compound
# has every child as an argument already. Not a compound: false (upstream's `PL_get_arg`).
# The `int` form with its check of a negative index; the work is `_PL_get_arg_sz` below.
"Put argument `index` (from 1) of the compound term reference `t` holds into `a` (pl-fli.c)."
function _PL_get_arg(ld::PL_local_data{T}, index::Int, t::term_t, a::term_t)::Bool where {T}
    if index < 0
        fatalError(ld, "_PL_get_arg(): negative index: $index")
        return false
    end
    return _PL_get_arg_sz(ld, index, t, a)
end

# PORT: pl-fli.c _PL_get_arg_sz
# DIVERGES: the index is an `Int`; a term that is no compound is false (upstream does not test it).
"Put argument `index` (from 1) of the compound term reference `t` holds into `a`, no test of the index (pl-fli.c)."
function _PL_get_arg_sz(
    ld::PL_local_data{T}, index::Int, t::term_t, a::term_t
)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD && _is_gcompound(w)
        _slot_from_cell!(ld, a + 1, valPtr(w) + index)      # setHandle(a, linkValI(&f->arguments[index-1]))
        return true
    end
    return false
end

# PORT: pl-fli.c PL_new_functor_sz
# DIVERGES: the name is the atom's symbol (`_atom_word!` makes its word); returns the functor word of
# `lookupFunctorDef`, created if new. No `if ( !GD->initialised ) initFunctors()` here: the
# functor table of an engine is initialised when its database is built (`initFunctors!`,
# src/pl-funct.jl).
"The functor word of `name/arity`, created if new (pl-fli.c)."
function PL_new_functor_sz(ld::PL_local_data{T}, name::T, arity::Int)::UInt64 where {T}
    return lookupFunctorDef(ld.functors, _atom_word!(ld, name), arity)    # lookupFunctorDef(f, arity)
end

# PORT: pl-fli.c PL_functor_name
# DIVERGES: returns the name's symbol (`_atom_value`, as `PL_atom_from_index`).
"The name of the functor word `f` (pl-fli.c)."
function PL_functor_name(ld::PL_local_data{T}, f::UInt64)::T where {T}
    valid_functor_t(ld, f)                              # valid_functor_t(f)
    return _atom_value(ld, nameFunctor(ld.functors, f))     # return nameFunctor(f)
end

# PORT: pl-fli.c PL_functor_arity_sz
"The arity of the functor word `f` (pl-fli.c)."
function PL_functor_arity_sz(ld::PL_local_data{T}, f::UInt64)::Int where {T}
    valid_functor_t(ld, f)                              # valid_functor_t(f)
    return arityFunctor(ld.functors, f)                     # return arityFunctor(f)
end

# PORT: pl-fli.h PL_is_functor
# DIVERGES: the functor is a name and an arity (upstream: a `functor_t`); on the WORDS
# (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e done early): a
# compound word's functor compared by arity and name (`hasFunctor`) — a `$expr/n` compound has no
# symbol head, so it is no `name/arity`.
"Whether term reference `t` holds a compound `name/arity` (pl-fli.h)."
function PL_is_functor(ld::PL_local_data{T}, t::term_t, name::T, arity::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD
        _is_gcompound(w) || return false                    # hasFunctor(w, f)
        f = ld.gstack[valPtr(w)]
        arityFunctor(ld.functors, f) == arity || return false
        n = nameFunctor(ld.functors, f)
        n == ld.atom_dexpr && return false
        return sym_key(_atom_value(ld, n)) == sym_key(name)
    end
    return false
end

# PORT: pl-fli.c PL_is_pair
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): a compound word whose functor is `'[|]'/2` (`FUNCTOR_dot2`).
"Whether term reference `t` holds a list cell (pl-fli.c)."
function PL_is_pair(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD
        return _is_gcompound(w) && ld.gstack[valPtr(w)] == ld.functor_dot2   # isList(w)
    end
    return false
end

# PORT: pl-fli.c PL_get_list
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): a list cell's head and tail cells into `h` and `t` as `linkValI` reads
# them (`_slot_from_cell!`) — the cell's position read first, so `PL_get_list(l, h, l)` holds.
"Put the head and the tail of the list cell term reference `l` holds into `h` and `t` (pl-fli.c); false if it holds none."
function PL_get_list(ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(l + 1))                      # word w = valHandle(l)
    if k == DU_WORD
        if _is_gcompound(w) && ld.gstack[valPtr(w)] == ld.functor_dot2   # isList(w)
            a = valPtr(w) + 1                               # Word a = argTermP(w, 0)
            _slot_from_cell!(ld, h + 1, a)                  # setHandle(h, linkValI(a++))
            _slot_from_cell!(ld, t + 1, a + 1)              # setHandle(t, linkValI(a))
            return true
        end
    end
    return false
end

# PORT: pl-fli.c PL_get_head
# DIVERGES: on the WORDS, as `PL_get_list` above: the list cell's head cell into `h` (`_slot_from_cell!`).
"Put the head of the list cell term reference `l` holds into `h` (pl-fli.c); false if it holds none."
function PL_get_head(ld::PL_local_data{T}, l::term_t, h::term_t)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    valid_user_term_t(ld, h)                            # valid_user_term_t(h)
    k, w, _ = _deref_loc(ld, -(l + 1))                      # word w = valHandle(l)
    if k == DU_WORD
        if _is_gcompound(w) && ld.gstack[valPtr(w)] == ld.functor_dot2   # isList(w)
            _slot_from_cell!(ld, h + 1, valPtr(w) + 1)      # Word a = argTermP(w, 0); setHandle(h, linkValI(a))
            return true
        end
    end
    return false
end

# PORT: pl-fli.c PL_get_tail
# DIVERGES: on the WORDS, as `PL_get_list` above: the list cell's tail cell into `t` (`_slot_from_cell!`).
"Put the tail of the list cell term reference `l` holds into `t` (pl-fli.c); false if it holds none."
function PL_get_tail(ld::PL_local_data{T}, l::term_t, t::term_t)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    k, w, _ = _deref_loc(ld, -(l + 1))                      # word w = valHandle(l)
    if k == DU_WORD
        if _is_gcompound(w) && ld.gstack[valPtr(w)] == ld.functor_dot2   # isList(w)
            _slot_from_cell!(ld, t + 1, valPtr(w) + 2)      # Word a = argTermP(w, 1); setHandle(t, linkValI(a))
            return true
        end
    end
    return false
end

# PORT: pl-fli.c PL_get_nil
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): the `[]` word (`ATOM_nil`).
"Whether term reference `l` holds `[]` (pl-fli.c)."
function PL_get_nil(ld::PL_local_data{T}, l::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(l + 1))                      # word w = valHandle(l)
    k == DU_WORD && return w == ld.atom_nil_w               # isNil(w)
    return false
end

# PORT: pl-fli.c PL_get_nchars
# SYNC: 10.1.21
# (pl-fli.c:2184 at the pin)
# DIVERGES: returns `(length, text)`, or `nothing`, where upstream writes `*length` and `*s`; the text is UTF-8 bytes, without a
# terminating NUL, and `length` their count (an `ENC_UTF8` text of `PL_get_text` counts its own `length` in characters, so the
# byte count is read from the vector). The target is the one `flags` names (`REP_UTF8`, `REP_MB`,
# else ISO Latin-1). `len` says whether the C's call passes a `length` pointer: false is upstream's NULL, and the text may hold
# no 0 code.
"The `(length, bytes)` of the text term reference `l` holds, as `flags` (`CVT_*`, with `REP_UTF8`) allow it, or `nothing` (pl-fli.c)."
function PL_get_nchars(
    ld::PL_local_data{T}, l::term_t, flags::UInt32, len::Bool=true
)::Union{Nothing, Tuple{Int, Vector{UInt8}}} where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    mark = PL_STRINGS_MARK_IF_MALLOC(ld, flags)
    txt = PL_get_text(ld, l, flags)                         # PL_get_text(l, &text, flags)
    rc =
        txt !== nothing &&
        PL_mb_text(ld, txt, flags) &&
        (len || nul_terminated_text(ld, l, txt, flags)) &&
        PL_save_text(ld, txt, flags)
    PL_STRINGS_RELEASE_IF_MALLOC(ld, mark)
    (txt === nothing || !rc) && return nothing
    return (length(txt.text), txt.text)                     # *length = text.length; *s = text.text.t
end

# PORT: pl-fli.c PL_get_chars
# DIVERGES: returns the bytes, or `nothing`; as `PL_get_nchars` with no length asked for (`PL_get_nchars(t, NULL, s, flags)`).
"The bytes of the text term reference `t` holds, as `flags` (`CVT_*`, with `REP_UTF8`) allow it, or `nothing` (pl-fli.c)."
function PL_get_chars(
    ld::PL_local_data{T}, t::term_t, flags::UInt32
)::Union{Nothing, Vector{UInt8}} where {T}
    r = PL_get_nchars(ld, t, flags, false)                  # PL_get_nchars(t, NULL, s, flags)
    r === nothing && return nothing
    return r[2]
end

# PORT: pl-fli.c PL_get_text_as_atom
# (pl-fli.c:2213 at the pin)
# DIVERGES: returns the atom, or `nothing`, where upstream writes it through `a`; an atom is the term type's symbol of the text
# (`textToAtom`).
"The atom term reference `t` holds, or the atom of the text it holds as `flags` (`CVT_*`) allow it, or `nothing` (pl-fli.c)."
function PL_get_text_as_atom(
    ld::PL_local_data{T}, t::term_t, flags::UInt32
)::Union{Nothing, T} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    a = PL_get_atom(ld, t)                                  # if ( isAtom(w) ) { *a = (atom_t) w; return true; }
    a === nothing || return a
    mark = PL_STRINGS_MARK(ld)
    txt = PL_get_text(ld, t, flags)                         # PL_get_text(t, &text, flags)
    ta = txt === nothing ? nothing : textToAtom(ld, txt)    # (ta=textToAtom(&text))
    PL_STRINGS_RELEASE(ld, mark)
    return ta                                               # *a = ta
end

# PORT: pl-fli.c PL_get_uint64
# (pl-fli.c:2346 at the pin)
# DIVERGES: returns the value, or `nothing`, where upstream writes `*i`; the body is `pl_get_uint64` of pl-error.jl with `ex`
# false (no error raised).
"The `uint64_t` term reference `t` holds, or `nothing`, with no error raised (pl-fli.c)."
function PL_get_uint64(ld::PL_local_data{T}, t::term_t)::Union{Nothing, UInt64} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return pl_get_uint64(ld, t, false)
end

# PORT: pl-fli.c PL_get_uintptr
# (pl-fli.c:2376 at the pin)
# DIVERGES: returns the value (a `UInt`), or `nothing`, where upstream writes `*i`; the branch of a 64-bit pointer
# (`SIZEOF_VOIDP == 8`: the `ULONG_MAX` bound of a 32-bit one does not exist).
"The `size_t` term reference `t` holds — an integer from 0 to `Int64`'s maximum — or `nothing` (pl-fli.c)."
function PL_get_uintptr(ld::PL_local_data{T}, t::term_t)::Union{Nothing, UInt} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    val = PL_get_int64(ld, t)                               # if ( !PL_get_int64(t, &val) ) return false
    val === nothing && return nothing
    val < 0 && return nothing                               # if ( val < 0 ) return false
    return UInt(val)                                        # *i = (size_t)val
end

# PORT: pl-fli.c PL_get_pointer
# (pl-fli.c af9e2e7e:2562-2582)
# DIVERGES: returns the integer, or `nothing`, where upstream writes `*ptr`; `intToPointer` is the identity. The O_BIG_ADDRESS
# arm (64-bit Android: a pointer that is a plain indirect integer) has no branch here.
"The pointer (an int64) of the pointer integer term reference `t` holds, or `nothing`: a plain integer is no pointer (pl-fli.c)."
function PL_get_pointer(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    _, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    isPtrInt(w) && return Int(valInt(w))                    # if ( isPtrInt(w) ) *ptr = intToPointer(valInt(w))
    return nothing
end

# PORT: pl-fli.c PL_get_compound_name_arity_sz
# (pl-fli.c:2521 at the pin)
# DIVERGES: returns `(name, arity)`, or `nothing`, where upstream writes `*name` and `*arity` (each optional there); as
# `PL_get_name_arity` a compound whose head is no symbol (the kernel's `$expr/n`) is named `$expr`, its arity the number of its
# children. A text atom is no compound (`isTerm(w)` only).
"The name and arity of the compound term reference `t` holds, or `nothing` (pl-fli.c)."
function PL_get_compound_name_arity_sz(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD && _is_gcompound(w)                     # isTerm(w)
        f = ld.gstack[valPtr(w)]                            # FunctorDef fd = valueFunctor(functorTerm(w))
        name = nameFunctor(ld.functors, f)
        arity = arityFunctor(ld.functors, f)
        name == ld.atom_dexpr && return (mk_sym(T, Symbol("\$expr")), arity)
        return (_atom_value(ld, name), arity)               # *name = fd->name; *arity = fd->arity
    end
    return nothing
end

# PORT: pl-fli.c PL_get_compound_name_arity
# (pl-fli.c:2540 at the pin)
# DIVERGES: as `PL_get_compound_name_arity_sz`; after `VALID_INT_ARITY`'s `fatalError` (an arity above `INT_MAX`) the answer is nothing, where the halt seam returned.
"The name and arity of the compound term reference `t` holds, the arity an `int`, or `nothing` (pl-fli.c)."
function PL_get_compound_name_arity(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    r = PL_get_compound_name_arity_sz(ld, t)                # PL_get_compound_name_arity_sz(t, name, &arity)
    r === nothing && return nothing
    if r[2] < 0 || r[2] > typemax(Int32)                    # VALID_INT_ARITY(arity)
        fatalError(ld, "Arity out of range: $(r[2])")
        return nothing
    end
    return r
end

# PORT: pl-fli.c PL_get_module
# (pl-fli.c:2588 at the pin)
# DIVERGES: returns the module, or `nothing`, where upstream writes `*m`; the module of the database the engine belongs to
# (`_query_gd`).
"The module the atom term reference `t` holds names (created if none), or `nothing` (pl-fli.c)."
function PL_get_module(ld::PL_local_data{T}, t::term_t) where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    a = PL_get_atom(ld, t)                                  # if ( PL_get_atom(t, &a) )
    a === nothing && return nothing
    return lookupModule(_query_gd(ld), a)                   # *m = lookupModule(a)
end

# PORT: pl-fli.c PL_get_arg_sz
# (pl-fli.c:2637 at the pin)
# DIVERGES: on the WORDS, as `_PL_get_arg`: argument `index` (from 1) of the compound word `t` holds into `a`
# (`_slot_from_cell!`: `linkValI`); a `$expr/n` compound has every child as an argument (see `PL_get_name_arity`).
"Put argument `index` (from 1) of the compound term reference `t` holds into `a`; false if `t` is no compound or `index` is out of range (pl-fli.c)."
function PL_get_arg_sz(
    ld::PL_local_data{T}, index::Int, t::term_t, a::term_t
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    valid_user_term_t(ld, a)                            # valid_user_term_t(a)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD && _is_gcompound(w) && index > 0        # isTerm(w) && index > 0
        f = ld.gstack[valPtr(w)]                            # Functor f = (Functor)valPtr(w)
        if index <= arityFunctor(ld.functors, f)            # --index < arity
            _slot_from_cell!(ld, a + 1, valPtr(w) + index)  # setHandle(a, linkValI(&f->arguments[index]))
            return true
        end
    end
    return false
end

# PORT: pl-fli.c PL_get_arg
# (pl-fli.c:2655 at the pin)
# DIVERGES: `index` is an `Int` (upstream's `int`); `ld` is an argument.
"As `PL_get_arg_sz`, for an `int` index; a negative one is a fatal error (pl-fli.c)."
function PL_get_arg(ld::PL_local_data{T}, index::Int, t::term_t, a::term_t)::Bool where {T}
    index >= 0 && return PL_get_arg_sz(ld, index, t, a)     # if ( index >= 0 ) return PL_get_arg_sz(index, t, a)
    fatalError(ld, "PL_get_arg() negative index: $index")       # fatalError("PL_get_arg() negative index: %d", index)
    return false
end

# PORT: SWI-Prolog.h pl_value_t
# DIVERGES: a `(type, value, length)` tuple, where upstream's is a struct of `type`, a union `value` and `length`. `type` is
# the `PL_*` type of `PL_get_arg_values` (an `Int`); `value` is `nothing` for `PL_VARIABLE` (the union is unset), the `Int`
# for `PL_INT64` (`value.i`), the `Float64` for `PL_FLOAT` and for a number read under `CVT_FLOAT` (`value.f`), the atom for
# `PL_ATOM`, `PL_NIL` and `PL_BLOB` (`value.a`), the `(name, arity)` of the functor for `PL_TERM`, `PL_LIST_PAIR` and
# `PL_DICT` (`value.t`: a functor is a name and an arity here), and the text's bytes (UTF-8, no terminating NUL; `value.s`)
# for a term converted to text; `length` is the byte count of that text, else 0.
"One value of `PL_get_arg_values`: `(type, value, length)` (SWI-Prolog.h `pl_value_t`)."
const pl_value_t{T} = Tuple{
    Int, Union{Nothing, Int, Float64, T, Tuple{T, Int}, Vector{UInt8}}, Int
}

# PORT: pl-fli.c get_value_text
# (pl-fli.c:1739 at the pin)
# DIVERGES: returns `(bytes, length)`, or `nothing` where upstream returns false, where upstream writes `v->value.s` and
# `v->length`; `length` is the byte count (as `PL_get_nchars`'s).
"The `(bytes, length)` of the text term reference `tmp` holds as `(flags & ~CVT_MASK) | cvt` allow it, or `nothing` (pl-fli.c)."
function get_value_text(
    ld::PL_local_data{T}, tmp::term_t, cvt::UInt32, flags::UInt32
)::Union{Nothing, Tuple{Vector{UInt8}, Int}} where {T}
    flags = (flags & ~CVT_MASK) | cvt                       # flags = (flags&~CVT_MASK)|cvt
    text = PL_get_text(ld, tmp, flags)                      # PL_get_text(tmp, &text, flags)
    text === nothing && return nothing
    (PL_mb_text(ld, text, flags) && PL_save_text(ld, text, flags)) || return nothing
    return (text.text, length(text.text))                   # v->value.s = text.text.t; v->length = text.length
end

# ORIGINAL: the classification of one argument cell `a` (a term reference) in `PL_get_arg_values`'s loop: `(type, value, cvt)`,
# `cvt` the `CVT_*` flags the text of the argument is to be read with (0: none), or `nothing` where the loop takes `goto error`.
function _arg_value(
    ld::PL_local_data{T}, a::term_t, flags::UInt32
)::Union{
    Nothing, Tuple{Int, Union{Nothing, Int, Float64, T, Tuple{T, Int}}, UInt32}
} where {T}
    k, w, _ = _deref_loc(ld, -(a + 1))                      # deRef2(ap, p); word a = *p
    if k == DU_CELL || k == DU_ATTVAR
        return (PL_VARIABLE, nothing, UInt32(0))            # case TAG_VAR, TAG_ATTVAR
    elseif k == DU_VALUE
        n = number()
        if isTaggedIntW(w)
            n.i = valInt(w)                                 # get_number(a, &n)
            n.type = V_INTEGER
        else
            v = _indirect_value(ld, w)
            isFloat(v) && return (PL_FLOAT, float_value(v), UInt32(0))      # case TAG_FLOAT
            if isString(v)
                return (PL_STRING, nothing, CVT_STRING)                     # case TAG_STRING
            end
            isRational(v) || error("PL_get_arg_values: not a number or a string")  # default: assert(0)
            get_number(v, n)
        end
        if n.type === V_INTEGER                             # case TAG_INTEGER
            (flags & CVT_FLOAT) != 0 && return (PL_INT64, Float64(n.i), UInt32(0))   # v->value.f = (double)n.value.i
            return (PL_INT64, Int(n.i), UInt32(0))          # v->value.i = n.value.i
        end
        type = n.type === V_MPZ ? PL_INTEGER : PL_RATIONAL
        if (flags & CVT_FLOAT) != 0
            if promoteToFloatNumber(ld, n)
                return (type, n.f, UInt32(0))               # v->value.f = n.value.f
            end
            (flags & CVT_EXCEPTION) == 0 && PL_clear_exception(ld)
            return nothing                                  # goto error
        elseif (flags & CVT_RATIONAL) != 0 ||
            (type == PL_INTEGER && (flags & CVT_INTEGER) != 0)
            return (type, nothing, flags & (CVT_XINTEGER | CVT_RATIONAL))   # cvt = flags&(CVT_XINTEGER|CVT_RATIONAL)
        end
        if (flags & CVT_EXCEPTION) != 0
            if type == PL_INTEGER
                int_range_error(ld, a, mk_sym(T, :int64_t), false)  # SYNC: 10.1.21
            else
                PL_error(ld, ERR_TYPE, mk_sym(T, :integer), a)
            end
        end
        return nothing                                      # goto error
    elseif k == DU_WORD
        if _is_gcompound(w)                                 # case TAG_COMPOUND
            f = ld.gstack[valPtr(w)]                        # FunctorDef fd = valueFunctor(functorTerm(a))
            name = nameFunctor(ld.functors, f)
            arity = arityFunctor(ld.functors, f)
            nm = name == ld.atom_dexpr ? mk_sym(T, Symbol("\$expr")) : _atom_value(ld, name)
            f == ld.functor_dot2 && return (PL_LIST_PAIR, (nm, arity), UInt32(0))
            name == ATOM_dict && return (PL_DICT, (nm, arity), UInt32(0))
            return (PL_TERM, (nm, arity), UInt32(0))
        elseif isAtomW(w)                                   # case TAG_ATOM
            at = _atom_value(ld, w)                         # v->value.a = word2atom(a)
            if !isTextAtom(at)
                return (w == ld.atom_nil_w ? PL_NIL : PL_BLOB, at, UInt32(0))
            end
            return (PL_ATOM, at, (flags & CVT_ATOM) != 0 ? CVT_ATOM : UInt32(0))
        end
    end
    error("PL_get_arg_values: unknown term word")           # default: assert(0)
end

# PORT: pl-fli.c PL_get_arg_values
# (pl-fli.c:1756 at the pin)
# DIVERGES: returns the `count` values (`pl_value_t`, a `(type, value, length)` tuple), or `nothing` where upstream returns
# false, where upstream fills the array `values`; an empty vector for `count == 0`. Each argument is read through one term
# reference (the cell as `linkValI` reads it, `_slot_from_cell!`), dropped before the return, where upstream pushes a
# term reference per text conversion (`pushWordAsTermRef`); a compound whose head is no symbol (`$expr/n`) has every child as
# an argument and its functor is named `$expr` (see `PL_get_name_arity`). A negative `count` is a huge `size_t`: false.
# The `PL_free` of the `BUF_MALLOC` texts already made, on the error path, is Julia's GC's. `PL_mb_text` recodes only to `REP_UTF8` (as `PL_get_nchars`).
"The `count` values of the arguments `from`... (from 1) of the compound term reference `t` holds, as `flags` (`CVT_*`) allow it; `nothing` on failure (pl-fli.c)."
function PL_get_arg_values(
    ld::PL_local_data{T}, t::term_t, from::Int, count::Int, flags::UInt32
)::Union{Nothing, Vector{pl_value_t{T}}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if !(k == DU_WORD && _is_gcompound(w))                  # !isTerm(w)
        (flags & CVT_EXCEPTION) != 0 && PL_error(ld, ERR_TYPE, mk_sym(T, :compound), t)
        return nothing
    end
    arity = arityFunctor(ld.functors, ld.gstack[valPtr(w)])     # size_t arity = arityTerm(w)
    if from < 1 || from > arity + 1 || count < 0 || count > arity + 1 - from
        return nothing
    end

    a = PL_new_term_ref(ld)
    a == 0 && return nothing
    mark = PL_STRINGS_MARK_IF_MALLOC(ld, flags)
    values = pl_value_t{T}[]
    rc = true
    for i in 0:(count - 1)
        _slot_from_cell!(ld, a + 1, valPtr(w) + from + i)   # Word ap = argTermP(w, from-1); deRef2(ap, p)
        r = _arg_value(ld, a, flags)
        if r === nothing
            rc = false                                      # goto error
            break
        end
        type, val, cvt = r
        if cvt != 0
            txt = get_value_text(ld, a, cvt, flags)         # get_value_text(pushWordAsTermRef(p), v, cvt, flags)
            if txt === nothing
                rc = false                                  # goto error
                break
            end
            push!(values, (type, txt[1], txt[2]))           # v->value.s = text; v->length = text.length
        else
            push!(values, (type, val, 0))                   # v->length = 0
        end
    end
    PL_STRINGS_RELEASE_IF_MALLOC(ld, mark)
    PL_reset_term_refs(ld, a)
    return rc ? values : nothing
end

# PORT: pl-fli.c SLICE_CYCLE_CHECK
"The number of list cells `PL_get_list_slice` passes before it starts to look for a cycle (pl-fli.c)."
const SLICE_CYCLE_CHECK = 1000

# PORT: pl-fli.c PL_get_list_slice
# (pl-fli.c:1894 at the pin)
# DIVERGES: `func(elem, n)` is a Julia callable (upstream's `pl_list_slice_f` with its `closure`, which a closure of Julia
# holds); `len == -1` is upstream's `(size_t)-1` (all the cells); a negative `start` is a huge `size_t`: no cell is passed. Returns
# `(rc, count)`, where upstream returns `rc` and writes `*count` (always, but after a failed `PL_new_term_refs`, where `count`
# is 0 here). The cell saved for the cycle test is a term reference, as upstream's, compared with `PL_same_compound`
# (both references hold the same list cell word).
"Call `func(elem, n)` on the list term reference `list` holds, for `len` elements from `start` (0 based); `(rc, count)` (pl-fli.c)."
function PL_get_list_slice(
    ld::PL_local_data{T}, list::term_t, start::Int, len::Int, func::F, flags::UInt32
)::Tuple{Bool, Int} where {T, F}
    valid_term_t(ld, list)                              # valid_term_t(list)
    start < 0 && (start = typemax(Int))                     # size_t start
    tail = PL_new_term_refs(ld, 3)
    tail == 0 && return (false, 0)                          # if ( !(tail = PL_new_term_refs(3)) ) return false
    elem = tail + 1
    saved = tail + 2
    PL_put_term(ld, tail, list)                             # setHandle(tail, linkValI(valTermRef(list)))
    i = 0
    n = 0
    power = 1
    lam = 0
    rc = true
    out = false
    k = DU_CELL
    w = word(0)
    while true
        k, w, _ = _deref_loc(ld, -(tail + 1))               # p = valTermRef(tail); deRef(p)
        if len != -1 && n == len
            out = true                                      # goto out
            break
        end
        (k == DU_WORD && _is_gcompound(w) && ld.gstack[valPtr(w)] == ld.functor_dot2) ||
            break   # !isList(*p)

        if i >= SLICE_CYCLE_CHECK
            if i == SLICE_CYCLE_CHECK
                PL_put_term(ld, saved, tail)                # setHandle(saved, *p)
            elseif PL_same_compound(ld, saved, tail)        # valHandle(saved) == *p
                (flags & CVT_EXCEPTION) != 0 &&
                    PL_error(ld, ERR_TYPE, mk_sym(T, :list), list)
                rc = false
                out = true
                break
            elseif (lam += 1) == power
                PL_put_term(ld, saved, tail)                # setHandle(saved, *p)
                power *= 2
                lam = 0
            end
        end

        if i >= start
            _slot_from_cell!(ld, elem + 1, valPtr(w) + 1)   # setHandle(elem, linkValI(argTermP(*p, 0)))
            if !func(elem, n)
                rc = false
                out = true
                break
            end
            n += 1
            k, w, _ = _deref_loc(ld, -(tail + 1))           # func may have moved the stacks
        end
        _slot_from_cell!(ld, tail + 1, valPtr(w) + 2)       # setHandle(tail, linkValI(argTermP(*p, 1)))
        i += 1
    end

    if !out
        if k == DU_WORD && w == ld.atom_nil_w               # isNil(*p)
            rc = (len == -1 && i >= start)                  # else beyond the end
        else
            if (flags & CVT_EXCEPTION) != 0
                if k == DU_CELL || k == DU_ATTVAR           # canBind(*p)
                    PL_error(ld, ERR_INSTANTIATION)
                else
                    PL_error(ld, ERR_TYPE, mk_sym(T, :list), list)
                end
            end
            rc = false
        end
    end

    PL_reset_term_refs(ld, tail)
    return (rc, n)
end

# PORT: pl-fli.c PL_get_atom_nchars
# DIVERGES: returns `(length, name)`, or `nothing`, where upstream writes `*len` and `*s`; `name` is the atom
# record's own byte vector (upstream: `a->name`, owned by the atom table), valid for `length` bytes.
# On the WORDS (`valHandle(t)`, `_deref_loc`): the atom record of the word `w` in the engine's table.
"The `(length, text)` of the text atom term reference `t` holds — the atom record's bytes — or `nothing` (pl-fli.c)."
function PL_get_atom_nchars(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{Int, Vector{UInt8}}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD && isAtomW(w)                           # isAtom(w)
        a = atomValue(ld.atoms, w)                          # Atom a = atomValue(w)
        a.type.flags & PL_BLOB_TEXT != 0 && return (a.length, a.name)   # ison(a->type, PL_BLOB_TEXT)
    end
    return nothing
end

# PORT: pl-fli.c PL_atom_mbchars
# (pl-fli.c:2075 at the pin)
# DIVERGES: returns `(length, bytes)`, or `nothing` where upstream returns false, where upstream writes `*len` and `*s`; the atom
# is its symbol `a` (its word in the table by `_atom_word!`); the bytes are in the encoding `flags` name (`PL_mb_text`: UTF-8,
# the locale's, else ISO Latin-1); `length` is their count. A non-text atom raises `type_error(atom, A)`
# under `CVT_EXCEPTION`.
"The `(length, bytes)` of the text of the atom `a`, recoded as `flags` (`REP_UTF8`, `REP_MB`, else ISO Latin-1) ask; `nothing` for a non-text atom (pl-fli.c)."
function PL_atom_mbchars(
    ld::PL_local_data{T}, a::T, flags::UInt32
)::Union{Nothing, Tuple{Int, Vector{UInt8}}} where {T}
    text = get_atom_text(ld.atoms, _atom_word!(ld, a))      # get_atom_text(a, &text)
    if text === nothing
        if (flags & CVT_EXCEPTION) != 0
            t = PL_new_term_ref(ld)                         # (t = PL_new_term_ref()) && PL_put_atom(t, a) && PL_type_error("atom", t)
            t != 0 && PL_put_atom(ld, t, a) && PL_type_error(ld, "atom", t)
        end
        return nothing
    end
    mark = PL_STRINGS_MARK_IF_MALLOC(ld, flags)
    rc = PL_mb_text(ld, text, flags) && PL_save_text(ld, text, flags)
    PL_STRINGS_RELEASE_IF_MALLOC(ld, mark)
    rc || return nothing
    return (length(text.text), text.text)                   # *len = text.length; *s = text.text.t
end

# PORT: pl-fli.c PL_atom_chars
# DIVERGES: returns the atom record's own byte vector (upstream: `stringAtom(a)`, a pointer to `a->name`, owned by the atom table;
# valid for `PL_atom_nchars`'s length); the atom is its symbol `a` (its word in the table by `_atom_word!`). No
# `valid_atom_t`: a symbol is no handle that can be bad.
"The bytes of the name of the atom `a`, the atom record's own (pl-fli.c)."
function PL_atom_chars(ld::PL_local_data{T}, a::T)::Vector{UInt8} where {T}
    return atomValue(ld.atoms, _atom_word!(ld, a)).name     # stringAtom(a)
end

# PORT: pl-fli.c PL_atom_nchars
# DIVERGES: returns `(length, name)`, or `nothing` where upstream returns NULL (a wide-character text atom), where upstream
# writes `*len` and returns the pointer; `name` is the atom record's own byte vector, valid for `length` bytes.
"The `(length, name)` of the atom `a`, unless it is a wide-character text atom (pl-fli.c)."
function PL_atom_nchars(
    ld::PL_local_data{T}, a::T
)::Union{Nothing, Tuple{Int, Vector{UInt8}}} where {T}
    x = atomValue(ld.atoms, _atom_word!(ld, a))             # Atom x = atomValue(a)
    x.type === ucs_atom && return nothing                   # x->type != &ucs_atom
    return (x.length, x.name)                               # *len = x->length; return x->name
end

# PORT: pl-fli.c PL_atom_wchars
# DIVERGES: returns `(length, chars)`, or `nothing` where upstream returns NULL (an atom that is no text), where upstream writes
# `*len` and returns the pointer; the characters are a fresh `UInt32` vector (a `wchar_t` is 32 bits), no terminating 0: those of a
# wide text atom (`length` its count of them), or each `char` of an ISO Latin-1 text atom converted to a `wchar_t` as C converts it
# (upstream's `BUF_STACK` buffer).
"The `(length, wide characters)` of the text atom `a` (pl-fli.c)."
function PL_atom_wchars(
    ld::PL_local_data{T}, a::T
)::Union{Nothing, Tuple{Int, Vector{UInt32}}} where {T}
    x = atomValue(ld.atoms, _atom_word!(ld, a))             # Atom x = atomValue(a)
    if x.type === ucs_atom
        n = x.length ÷ sizeof(UInt32)                       # *len = x->length / sizeof(pl_wchar_t)
        return (n, Vector{UInt32}(reinterpret(UInt32, x.name[1:(x.length)])))
    elseif (x.type.flags & PL_BLOB_TEXT) != 0               # ison(x->type, PL_BLOB_TEXT)
        findBuffer(ld, BUF_STACK)                           # Buffer b = findBuffer(BUF_STACK), left to the mark or the frame
        return (x.length, UInt32[(c % Cchar) % UInt32 for c in x.name[1:(x.length)]])   # addBuffer(b, *s, wchar_t) for each `char`
    end
    return nothing
end

# PORT: pl-fli.c PL_new_functor
# SYNC: 10.1.21
# DIVERGES: the functor is its word, as `PL_new_functor_sz`'s. Upstream's public `(PL_new_functor_sz)`, which this calls, adds a reference
# (`lookupFunctorRef`); the kernel's own `PL_new_functor_sz` makes the functor permanent, and has the one Julia name.
"As `PL_new_functor_sz`, with a reference that `PL_unregister_functor` gives back, for an `int` arity; a negative one is a fatal error (pl-fli.c)."
function PL_new_functor(ld::PL_local_data{T}, f::T, arity::Int)::UInt64 where {T}
    arity >= 0 && return lookupFunctorRef(ld.functors, _atom_word!(ld, f), arity, ld)   # if ( arity >= 0 ) return (PL_new_functor_sz)(f, arity)
    fatalError_noreturn(ld, "Arity out of range: $arity")                # fatalError("Arity out of range: %d", arity)
end

# PORT: pl-fli.c PL_register_functor
# DIVERGES: `valid_functor_t` (a fatal error upstream) is a test: a word that is no functor of the table is left alone.
"Add a reference to the functor `f` (pl-fli.c)."
function PL_register_functor(ld::PL_local_data, f::UInt64)::Nothing
    _valid_functor_t(ld.functors, f) && acquireFunctor(ld.functors, f)
    return nothing
end

# PORT: pl-fli.c PL_unregister_functor
# DIVERGES: as `PL_register_functor`.
"Give a reference of the functor `f` back (pl-fli.c)."
function PL_unregister_functor(ld::PL_local_data, f::UInt64)::Nothing
    _valid_functor_t(ld.functors, f) && releaseFunctor(ld.functors, f)
    return nothing
end

# ORIGINAL: the test behind upstream's `valid_functor_t` (`check_functor_t`), as an answer.
"Whether `f` is the word of a functor of the table."
function _valid_functor_t(functors::functors_t, f::UInt64)::Bool
    isFunctor(f) || return false
    index = Int(indexFunctor(f))
    1 <= index < functors.highest || return false
    idx = MSB(index)
    b = functors.array[idx + 1]
    b === nothing && return false
    fd = b[index - (1 << idx) + 1]
    return fd !== nothing && FUNCTOR_IS_VALID(fd.flags) && fd.functor == f
end

# PORT: pl-fli.c PL_same_compound
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`): both references hold a compound word, and it is the
# same word (the same global-stack address).
"Whether term references `t1` and `t2` hold the very same compound (pl-fli.c)."
function PL_same_compound(ld::PL_local_data{T}, t1::term_t, t2::term_t)::Bool where {T}
    valid_term_t(ld, t1)                                # valid_term_t(t1)
    valid_term_t(ld, t2)                                # valid_term_t(t2)
    k1, w1, _ = _deref_loc(ld, -(t1 + 1))                   # word w1 = valHandle(t1)
    k2, w2, _ = _deref_loc(ld, -(t2 + 1))                   # word w2 = valHandle(t2)
    return k1 == DU_WORD && k2 == DU_WORD && _is_gcompound(w1) && w1 == w2   # isTerm(w1) && w1==w2
end

# PORT: pl-fli.c PL_is_list
# DIVERGES: on the WORDS (L1e e2): a `'[|]'/2` compound word or ATOM_nil (`isList(w) || isNil(w)`).
"Whether term reference `t` holds a list cell or `[]` (pl-fli.c)."
function PL_is_list(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    return k == DU_WORD && (w == ld.atom_nil_w || _is_list_word(ld, k, w))
end

# ORIGINAL (L1e e2): pl-data.h `hasFunctor(w, FUNCTOR_colon2)` on a dereferenced location's word.
# The functor is the constant `FUNCTOR_colon2` (src/pl-prims.jl; pl-data.h:274 at the pin cbf4e189 compares
# against the generated constant), not a per-call lookup: a lookup boxed a `:` symbol on every test (MOD4).
"Whether `(k, w)` from `_deref_loc` is a `:/2` compound word."
@inline function _is_colon2_word(ld::PL_local_data{T}, k::UInt8, w::word)::Bool where {T}
    k == DU_WORD && _is_gcompound(w) || return false
    return ld.gstack[valPtr(w)] == FUNCTOR_colon2           # valueTerm(w)->definition == FUNCTOR_colon2
end

# PORT: pl-fli.c linkValNoG as _slot_link_loc!
# DIVERGES: on a dereferenced location `(k, w, p)` of `_deref_loc`, stored in slot `i`: a cell that
# `needsRef` (unbound, or an attributed variable) gives its reference (`makeRefG(p)`); a variable in a frame
# slot is globalised first, as linkValG (S13LV1; upstream's linkValNoG returns its word unlinked, "fine
# for use cases where a variable is an error": here the link is kept); any other word is itself, but a value-table word into a slot older than the innermost foreign
# frame is stored as its value (`_slot_store!`), and a slot's side value as its value wherever the
# slot lies. It is also `linkValI`'s and `linkValG`'s body for a location.
"Store in slot `i` what the dereferenced location `(k, w, p)` holds (`setHandle(h, linkValNoG(p))`)."
function _slot_link_loc!(
    ld::PL_local_data{T}, i::Int, (k, w, p)::Tuple{UInt8, word, Int}
)::Nothing where {T}
    if k == DU_CELL || k == DU_ATTVAR                   # needsRef(w)
        ld.slots[i] = makeRefG(p > 0 ? p : globaliseVar!(ld, -p))   # p > lBase: a new global cell
    elseif _is_side_word(w) || (_is_vword(w) && _slot_older_than_fli(ld, i))
        _slot_store!(ld, i, _indirect_value(ld, w))
    else
        ld.slots[i] = w
    end
    return nothing
end

# PORT: pl-fli.c linkValG
# DIVERGES: the location `(k, w, p)` of `_deref_loc` into slot `i`, as `_slot_link_loc!`, which globalises a
# local variable, trailed (S13LV1). It cannot fail: no `hasGlobalSpace` check and no `makeMoreStackSpace`, the stack grows on demand.
"Store in slot `i` what the dereferenced location `(k, w, p)` holds, linking a variable (`setHandle(h, linkValG(p))`)."
@inline function linkValG(
    ld::PL_local_data{T}, i::Int, loc::Tuple{UInt8, word, Int}
)::Nothing where {T}
    _slot_link_loc!(ld, i, loc)
    return nothing
end

# PORT: pl-fli.c linkValG
# DIVERGES: the method for a signed location `p` of `_deref_loc` (a global position, or `-(slot + 1)`): the answer
# is the word a global cell stores, a local variable globalised (`_link_val_loc!`, S13LV1); it cannot fail, as above.
"The word a global cell stores for what the location `p` refers to, linking a variable (pl-fli.c)."
function linkValG(ld::PL_local_data{T}, p::Int)::word where {T}
    return _link_val_loc!(ld, _deref_loc(ld, p))
end

# PORT: pl-fli.c linkValNoG
# DIVERGES: as `linkValG` for a signed location, but a local variable is answered unlinked, the word 0, as upstream's (S13LV1).
"The word a global cell stores for what the location `p` refers to, never growing the global stack (pl-fli.c)."
function linkValNoG(ld::PL_local_data{T}, p::Int)::word where {T}
    loc = _deref_loc(ld, p)
    loc[1] == DU_CELL && loc[3] < 0 && return loc[2]        # needsRef(w), p > lBase: return w
    return _link_val_loc!(ld, loc)
end

# PORT: pl-fli.c bindConsVal
# DIVERGES: `to` is a global position and `p` a slot index (`valHandleP`'s `+ 1`), as `_cell_link!`. As upstream, a
# variable above `to` - a younger cell, or any slot (`_loc_before`, S13LV3) - is bound to `to` untrailed (`to` is a cell of a
# compound being built).
"Store in the new global cell `to` what slot `p` refers to (`bindConsVal(to, p)`)."
@inline function bindConsVal(ld::PL_local_data{T}, to::Int, p::Int)::Nothing where {T}
    k, _, q = _deref_loc(ld, -p)                            # deRef(p)
    if k == DU_CELL && _loc_before(to, q)                   # canBind(*p) && to < p && !isAttVar(*p)
        ld.gstack[to] = word(0)                             # setVar(*to)
        _loc_store!(ld, q, makeRefG(to))                    # *p = makeRefG(to)
    else
        _cell_link!(ld, to, p)
    end
    return nothing
end

# PORT: pl-fli.c bArgVar
# DIVERGES: `ap` is a global position, `vp` a slot index; the answer is `_cell_link_lower!`, the B_ARGVAR rule: the
# younger of two unbound cells is bound to the older, an unbound slot is bound to `ap`, trailed (S13LV1), an attributed
# variable is referenced.
"Store in the argument cell `ap` what slot `vp` refers to, as B_ARGVAR does (pl-fli.c `bArgVar(ap, vp)`)."
@inline function bArgVar(ld::PL_local_data{T}, ap::Int, vp::Int)::Nothing where {T}
    _cell_link_lower!(ld, ap, vp)
    return nothing
end

# PORT: pl-fli.c pinnedContextModule
# SYNC: 11.1.0 77c3148da
# DIVERGES: the database and the local data are arguments; `fr` is a frame's position, 0 for upstream's NULL.
"The context module of `fr`, pinned as foreign code may keep it (see module GC); `user` without a frame (pl-fli.c)."
function pinnedContextModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, fr::Int
)::module_t{T} where {T}
    m = fr != 0 ? gd.modules[contextModule(gd, ld, fr)] : MODULE_user(gd)   # fr ? contextModule(fr) : MODULE_user

    if (@atomic m.gc_flags) & MG_PINNED == 0                # if ( unlikely(!(m->gc_flags&MG_PINNED)) )
        m = pinModulePtr(m)
    end

    return m
end

# PORT: pl-fli.c PL_strip_module_flags as PL_strip_module
# SYNC: 11.1.0 77c3148da
# DIVERGES: as `PL_strip_module_ex` — the module an index into `gd`'s table, passed in and returned
# (0 for upstream's NULL), an unqualified term getting the context module when none is given (since MOD2;
# `user` outside a frame); no `flags`
# (`SM_NOCREATE`: `PL_strip_module_nocreate`, src/pl-proc.jl, for its one caller).
"""
    PL_strip_module(gd, ld, raw, m, plain) -> (ok, m)

Put the term in `raw`, stripped of its atom `Module:` qualifiers, into `plain`, and return the
module they name (pl-fli.c): unlike `PL_strip_module_ex`, a qualifier that is no atom stays.
"""
function PL_strip_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, m::Int, plain::term_t
)::Tuple{Bool, Int} where {T}
    k, w, q = _deref_loc(ld, -(raw + 1))                    # p = valTermRef(raw); deRef(p)
    if _is_colon2_word(ld, k, w)                            # hasFunctor(*p, FUNCTOR_colon2)
        ok, rc, m2 = stripModule_cells(gd, ld, -(raw + 1))
        ok || return (false, m2)
        _slot_link_loc!(ld, plain + 1, rc)                  # setHandle(plain, linkValI(p))
        return (true, m2)
    end
    if m == 0                                               # if ( *m == NULL )
        m = pinnedContextModule(gd, ld, ld.environment_frame).index # *m = pinnedContextModule(environment_frame)
    end
    raw != plain && _slot_link_loc!(ld, plain + 1, (k, w, q))   # needsRef(*p) ? makeRefG(p) : *p
    return (true, m)
end

# PORT: pl-fli.c PL_strip_module_ref
# SYNC: 11.1.0 77c3148da
# DIVERGES: as `PL_strip_module`; `*ref` is the third value. `raw == plain` writes nothing; `linkValG` cannot run out of memory here.
"""
    PL_strip_module_ref(gd, ld, raw, m, plain, flags) -> (ok, m, ref)

As `PL_strip_module` with `flags` (`SM_*`), but do not pin the module (pl-fli.c); the caller calls `releaseModuleRef(ref)`. See
`stripModuleRef_cells`.
"""
function PL_strip_module_ref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, m::Int, plain::term_t,
    flags::Int
)::Tuple{Bool, Int, Union{Nothing, module_t{T}}} where {T}
    k, w, q = _deref_loc(ld, -(raw + 1))                    # p = valTermRef(raw); deRef(p)
    if _is_colon2_word(ld, k, w)                            # hasFunctor(*p, FUNCTOR_colon2)
        ok, rc, m2, ref = stripModuleRef_cells(gd, ld, -(raw + 1), flags)
        ok || return (false, m2, nothing)
        _slot_link_loc!(ld, plain + 1, rc)                  # setHandle(plain, linkValI(p))
        return (true, m2, ref)
    end
    if m == 0                                               # if ( *m == NULL )
        m = if ld.environment_frame != 0
            contextModule(gd, ld, ld.environment_frame)
        else
            MODULE_user(gd).index
        end
    end
    raw != plain && _slot_link_loc!(ld, plain + 1, (k, w, q))
    return (true, m, nothing)
end

# PORT: pl-fli.c charCode
# DIVERGES: the atom's text is its `sym_text` (since R1): ONE CHARACTER — one code point — gives its
# code, where upstream reads a one-byte ISO-Latin-1 atom or a one-`wchar_t` UCS atom (and, on a
# 2-byte `wchar_t`, a surrogate pair): the same characters, read from UTF-8.
"The character code of the one-character text atom `w`, else -1 (pl-fli.c): `[]` is not text."
function charCode(w)::Int
    if kind(w) === SYM                                      # isAtom(w)
        (is_reserved_symbol(w) || is_blob(w)) && return -1  # not PL_BLOB_TEXT
        s = sym_text(w)
        length(s) == 1 && return Int(s[1])
    end
    return -1
end

# PORT: pl-fli.c codeToAtom
# DIVERGES: no `GD->atoms.for_code` cache of the atoms of the codes below 2^15 (see `cleanupCodeToAtom`): a
# symbol is its text and costs no table lookup, so the page/entry branch is `uncachedCodeToAtom` itself, the
# same atom as the cache would hand back. `EOF` (-1) is `end_of_file`.
"The one-character atom of the code `chrcode`; `end_of_file` for -1 (pl-fli.c)."
function codeToAtom(::Type{T}, chrcode::Int)::T where {T}
    chrcode == -1 && return mk_sym(T, :end_of_file)         # EOF: ATOM_end_of_file
    @assert chrcode >= 0
    return uncachedCodeToAtom(T, chrcode)                   # the cache miss and the codes from 2^15 on
end

# PORT: pl-fli.c cleanupCodeToAtom
# DIVERGES: a no-op, as there is no `GD->atoms.for_code` page table to free (the cache of `codeToAtom` is
# absent: a representation difference, `codeToAtom` gives the same atom with or without it).
"Free the cache of the atoms of character codes; nothing here, there is none (pl-fli.c)."
function cleanupCodeToAtom()::Nothing
    return nothing
end

# PORT: pl-fli.c strip_module_ex
# DIVERGES: the module is an index (0: NULL) and comes back with the result, as the reference does (`ref` true: upstream's
# `Module *ref` is not NULL, so the qualifier's module is held by a reference and the context module is not pinned).
"The shared body of `PL_strip_module_ex` and `PL_strip_module_ex_ref`: `(ok, module index, referenced module)` (pl-fli.c)."
function strip_module_ex(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, m::Int, plain::term_t,
    ref::Bool
)::Tuple{Bool, Int, Union{Nothing, module_t{T}}} where {T}
    k, w, q = _deref_loc(ld, -(raw + 1))                    # p = valTermRef(raw); deRef(p)
    if _is_colon2_word(ld, k, w)                            # hasFunctor(*p, FUNCTOR_colon2)
        held::Union{Nothing, module_t{T}} = nothing
        if ref
            ok, rc, m2, held = stripModuleRef_cells(gd, ld, -(raw + 1), 0)
        else
            ok, rc, m2 = stripModule_cells(gd, ld, -(raw + 1))
        end
        ok || return (false, m2, nothing)
        if _is_colon2_word(ld, rc[1], rc[2])                # hasFunctor(*p, FUNCTOR_colon2)
            a1 = _deref_loc(ld, valPtr(rc[2]) + 1)          # Word a1 = argTermP(*p, 0); deRef(a1)
            _slot_link_loc!(ld, plain + 1, a1)              # setHandle(plain, linkValI(a1))
            ref && releaseModuleRef(held)
            return (PL_type_error(ld, "module", plain), m2, nothing)
        end
        _slot_link_loc!(ld, plain + 1, rc)                  # setHandle(plain, linkValI(p))
        return (true, m2, held)
    end
    if m == 0                                               # if ( *m == NULL )
        m = if !ref
            pinnedContextModule(gd, ld, ld.environment_frame).index
        elseif ld.environment_frame != 0
            contextModule(gd, ld, ld.environment_frame)
        else
            MODULE_user(gd).index
        end
    end
    linkValG(ld, plain + 1, (k, w, q))                      # setHandle(plain, linkValG(p))
    return (true, m, nothing)
end

# PORT: pl-fli.c PL_strip_module_ex
# SYNC: 11.1.0 77c3148da
# DIVERGES: the module is an INDEX into `gd`'s table (0 for upstream's NULL), passed in and returned
# with the result; with none given, an unqualified term gets the context module (since MOD2; see
# `stripModule_cells`). `globalizeTermRef` is `linkValG`'s and
# `_slot_link_loc!`'s arm for an unbound slot (S13LV1).
"""
    PL_strip_module_ex(gd, ld, raw, m, plain) -> (ok, m)

Put the term in `raw`, stripped of its `Module:` qualifiers, into `plain`, and return the module
they name — `m` if there are none and `m` is given, else the context module (pl-fli.c). A qualifier that is not
an atom raises `type_error(module, M)`, or `instantiation_error` when it is a variable.
"""
function PL_strip_module_ex(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, m::Int, plain::term_t
)::Tuple{Bool, Int} where {T}
    ok, m2, _ = strip_module_ex(gd, ld, raw, m, plain, false)
    return (ok, m2)
end

# No code: pl-fli.c's `linkVal` (`#if 0`: `linkValI` and `linkValNoG` took its place).
# PORT: pl-fli.c PL_strip_module_ex_ref
# SYNC: 11.1.0 77c3148da
# DIVERGES: as `PL_strip_module_ex`; `*ref` is the third value.
"""
    PL_strip_module_ex_ref(gd, ld, raw, m, plain) -> (ok, m, ref)

As `PL_strip_module_ex`, but do not pin the module. The caller must call `releaseModuleRef(ref)` (pl-fli.c).
"""
function PL_strip_module_ex_ref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, m::Int, plain::term_t
)::Tuple{Bool, Int, Union{Nothing, module_t{T}}} where {T}
    return @inline strip_module_ex(gd, ld, raw, m, plain, true)     # the triple in registers (C writes through pointers)
end

# PORT: pl-fli.c has_emergency_space as has_emergency_space_local
# DIVERGES: the local stack's (upstream: of the stack passed), in positions.
"""
Whether `needed` positions fit above `lTop` — taking what is lacking from the local stack's spare
(pl-fli.c).
"""
function has_emergency_space_local(ld::PL_local_data{T}, needed::Int)::Bool where {T}
    lacking = ld.lTop + needed - ld.lMax
    lacking <= 0 && return true
    if lacking < ld.local_spare
        ld.lMax += lacking
        ld.local_spare -= lacking
        return true
    end
    return false
end

# PORT: pl-fli.c has_emergency_space as has_emergency_space_global
# (pl-fli.c:4880-4894 at 18168e62; its caller copy_exception passes `5*sizeof(word)`, here 5 cells)
# DIVERGES (since L1f f1b; G1-D4): the global stack's, in cells: `lacking` is what `n` more cells take past the modelled
# size (`_globalMax`, src/pl-gc.jl: upstream's `s->max`), taken from the spare; lowering `global_spare` raises `_globalMax`
# by as much, upstream's `s->max += lacking`.
"Whether `n` more global cells fit, using the global stack's spare if needed (pl-fli.c `has_emergency_space`)."
function has_emergency_space_global(ld::PL_local_data, n::Int)::Bool
    lacking = ld.gTop + n - _globalMax(ld)          # ssize_t lacking = ((char*)s->top + needed) - (char*)s->max;
    lacking <= 0 && return true
    if lacking < ld.global_spare
        ld.global_spare -= lacking                  # s->max += lacking; s->spare -= lacking
        return true
    end
    return false
end

# PORT: pl-fli.c copy_exception as copy_exception!
# DIVERGES (L1e e5): `duplicate_term(ex, bin)` on the CELLS (`do_copy_term_cells`, share off; L1d step 6)
# into a fresh global cell that `bin` references, as upstream's copy at gTop; PL_raise_exception then
# freezes the global stack (`freezeGlobal!`), so no undo frees the ball — released when the outermost
# query ends (`_release_frozen!`, audit D-0029 option (b): the collector does not free a frozen ball). A copy that does
# not fit the modelled global size (`GLOBAL_OVERFLOW`, G1-D4: `allocGlobalNoShift`) is retried as duplicate_term's
# `copy_term_refs` retries it (pl-copyterm.c:840-849 at 18168e62): the frame rewound, `makeMoreStackSpace` (the spare first,
# PL_raise_exception has set `exception_processing`, then a growth), the copy again. DIVERGES: `ALLOW_SHIFT` alone, no
# collection (upstream's `ALLOW_SHIFT|ALLOW_GC`): PL_raise_exception runs at sites not ruled SAFE in docs/g1gc_safe_points.md.
# When no room is made (`makeMoreStackSpace` raised the overflow) it takes upstream's fallbacks in turn, each with its warning on `Serror`:
# an `error(F, _)` ball without its context, `error(resource_error(stack), global)` in the global spare, the stop-the-query atom.
# `PL_put_atom(bin, ...)` is the slot's store: `bin` is `exception_bin`, a reference of no foreign frame.
"Copy the ball `ex` references into `bin`, its cycles kept; what does not fit is reduced, with a warning on the error stream (pl-fli.c)."
function copy_exception!(ld::PL_local_data{T}, ex::term_t, bin::term_t)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    if fid != 0                                 # if ( (fid=PL_open_foreign_frame()) )
        while true                              # duplicate_term(ex, bin, 0, 0): copy_term_refs' for(;;)
            dest = allocGlobalCells!(ld, 1)     # (L1e e5) duplicate_term() onto the cells, `bin` its reference
            rc = do_copy_term_cells(ld, -(ex + 1), dest, cp_options(COPY_ATTRS))
            if rc == 1
                ld.slots[bin + 1] = makeRefG(dest)
                PL_close_foreign_frame(ld, fid) # ok:
                return true
            end
            PL_rewind_foreign_frame(ld, fid)    # PL_discard_foreign_frame(fid)  (copy_term_refs' own frame)
            makeMoreStackSpace(ld, GLOBAL_OVERFLOW, ALLOW_SHIFT) || break   # if ( !makeMoreStackSpace(rc, ALLOW_SHIFT|ALLOW_GC) ) return false;
        end
        PL_rewind_foreign_frame(ld, fid)
        PL_clear_exception(ld)
        ld.exception_processing = true
        if PL_is_functor(ld, ex, mk_sym(T, :error), 2)
            arg = PL_new_term_ref(ld)
            av = arg != 0 ? PL_new_term_refs(ld, 2) : 0
            if av != 0 && PL_get_arg(ld, 1, ex, arg) &&
                copy_term_refs(ld, arg, av, cp_options(COPY_ATTRS)) &&      # duplicate_term(arg, av+0, 0, 0)
                PL_cons_functor_v(
                    ld, bin,
                    lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2), av
                )
                _Serror_warning(
                    ld, "WARNING: Removed error context due to stack overflow\n"
                )
                PL_close_foreign_frame(ld, fid) # goto ok
                return true
            end
        elseif has_emergency_space_global(ld, 5)
            p = allocGlobalCells!(ld, 5)        # Word p = gTop; ... gTop += 5
            _Serror_warning(
                ld, "WARNING: cannot raise exception; raising global overflow\n"
            )
            ld.gstack[p] = lookupFunctorDef(
                ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2
            )
            ld.gstack[p + 1] = consPtr(p + 3, TAG_COMPOUND | STG_GLOBAL)
            ld.gstack[p + 2] = _atom_word!(ld, mk_sym(T, :global))
            ld.gstack[p + 3] = lookupFunctorDef(
                ld.functors, _atom_word!(ld, mk_sym(T, :resource_error)), 1
            )
            ld.gstack[p + 4] = _atom_word!(ld, mk_sym(T, :stack))
            ld.slots[bin + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)   # *valTermRef(bin) = consCompound(p)
            PL_close_foreign_frame(ld, fid)     # goto ok
            return true
        end
        PL_close_foreign_frame(ld, fid)
    end

    _Serror_warning(ld, "WARNING: mapped exception to abort due to stack overflow\n")
    ld.slots[bin + 1] = _atom_word!(ld, mk_sym(T, :abort))   # PL_put_atom(bin, ATOM_abort)
    return true
end

# ORIGINAL: `Sdprintf(text)` with `ld`'s `Serror`, for a text without a format; an engine whose `user_error` is closed (`nothing`) prints nothing
# (upstream's `Serror` is static storage and always there).
"Write the constant `text` on the error stream of `ld`, if it has one (pl-stream.c `Sdprintf`)."
function _Serror_warning(ld::PL_local_data, text::String)::Nothing
    s = Serror(ld)
    s === nothing || Sdprintf(s, text)
    return nothing
end

# PORT: pl-fli.c PL_raise
# DIVERGES: the local data is an argument (upstream's `GET_LD`).
"Raise signal `sig` in this engine (pl-fli.c `PL_raise`)."
PL_raise(ld::PL_local_data, sig::Int)::Bool = raiseSignal(ld, sig)

# PORT: pl-fli.c PL_raise_exception
# DIVERGES: the ball is copied by `copy_exception!` (see there: `duplicate_term`, its cycles kept as
# untrailed bindings); `freezeGlobal` is that copy's. `fatalError` ends the process; where the seam of `PL_abort_process` returns
# (`gd.halt_exit = false`) the answer is false. It is called through `Base.invokelatest` so that inference does not follow it: the
# process end runs `PL_cleanup`, which calls Prolog and so comes back to this function.
"Make the term `exception` references the pending exception, unless a more urgent one is pending; false (pl-fli.c)."
function PL_raise_exception(ld::PL_local_data{T}, exception::Int)::Bool where {T}
    valid_term_t(ld, exception)                         # valid_term_t(exception)
    @assert exception < ld.lTop                             # valTermRef(exception) < lTop
    if PL_is_variable(ld, exception)                        # internal error
        Base.invokelatest(fatalError, _query_gd(ld), ld, "Cannot throw variable exception")
        return false                                        # (the seam returned)
    end

    ld.exception_processing = true                          # LD->exception.processing = true
    if !PL_same_term(ld, exception, ld.exception_bin)       # re-throwing
        co = classify_exception(ld, ld.exception_bin)
        cn = classify_exception(ld, exception)
        if cn >= co
            if cn == EXCEPT_RESOURCE
                enableSpareStacks!(ld)
            end
            ld.slots[ld.exception_bin + 1] = word(0)        # setVar(*valTermRef(exception_bin))
            copy_exception!(ld, exception, ld.exception_bin)
            PL_is_atom(ld, ld.exception_bin) || freezeGlobal!(ld)   # if (!PL_is_atom(exception_bin)) freezeGlobal()
        end
    end
    ld.exception_term = ld.exception_bin

    return false
end

# ── the subset built-ins use (V5a2) ──────────────────────────────────────────────────────────────

# PORT: pl-fli.h PL_is_variable
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): an unbound cell or (AV1b) an attributed variable.
"Whether term reference `t` holds a variable, unbound or attributed (pl-fli.h; `canBind`)."
function PL_is_variable(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k, _, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    return k == DU_CELL || k == DU_ATTVAR                   # canBind(w) (AV1b)
end

# PORT: pl-fli.h PL_is_attvar
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`), as `PL_is_variable`; one function for upstream's
# two (this inline LD form and pl-fli.c's API stub, `PL_is_attvar_api`).
"Whether term reference `t` holds an attributed variable (pl-fli.h; `isAttVar`)."
function PL_is_attvar(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k, _, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    return k == DU_ATTVAR                                   # return isAttVar(w)
end

# The type tests on a term reference (V6b): `valHandle(t)` is the slot dereferenced through the
# bindings; each then asks pl-data.h's test (src/pl-incl.jl).

# PORT: pl-fli.c PL_is_integer
# SYNC: 11.1.0 f9f5f6231
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): a tagged integer, or a value-table word whose entry is an integer
# (upstream's indirect).
"Whether term reference `t` holds an integer (pl-fli.c)."
function PL_is_integer(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    return @inline _isInteger_p(ld, t)
end

# ORIGINAL: isInteger on the variable at a position. `PL_is_integer` and the `TYPE_TEST` instruction
# (pl-vmi.c: `deRef(p); if ( isInteger(*p) )`) share it: a frame slot is not a term reference, so the check stays out.
"Whether the dereferenced value at position `t` passes pl-incl.h `isInteger`."
function _isInteger_p(ld::PL_local_data{T}, t::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_VALUE                                        # isInteger(w)
        return isTaggedIntW(w) || isInteger(_indirect_value(ld, w))
    end
    return false
end

# PORT: pl-fli.c PL_is_float
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1e e2): a value-table word whose entry is a float
# (upstream's indirect, `isFloat(w)`).
"Whether term reference `t` holds a float (pl-fli.c)."
function PL_is_float(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return @inline _isFloat_p(ld, t)
end

# ORIGINAL: isFloat on the variable at a position. `PL_is_float` (after `valid_term_t`) and the `TYPE_TEST` instruction
# (pl-vmi.c: `deRef(p); if ( isFloat(*p) )`) share it: a frame slot is not a term reference, so the check stays out.
"Whether the dereferenced value at position `t` passes pl-incl.h `isFloat`."
function _isFloat_p(ld::PL_local_data{T}, t::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_VALUE                                        # isFloat(w)
        return !isTaggedIntW(w) && isFloat(_indirect_value(ld, w))
    end
    return false
end

# PORT: pl-fli.c PL_is_rational
# DIVERGES: on the WORDS (L1e e2): a tagged integer, or a value-table word whose entry is an integer or a
# rational (`isRational(w)`).
"Whether term reference `t` holds a rational number, an integer included (pl-fli.c)."
function PL_is_rational(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return @inline _isRational_p(ld, t)
end

# ORIGINAL: isRational on the variable at a position. `PL_is_rational` (after `valid_term_t`) and the `TYPE_TEST` instruction
# (pl-vmi.c: `deRef(p); if ( isRational(*p) )`) share it: a frame slot is not a term reference, so the check stays out.
"Whether the dereferenced value at position `t` passes pl-incl.h `isRational`."
function _isRational_p(ld::PL_local_data{T}, t::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_VALUE                                        # isRational(w)
        return isTaggedIntW(w) || isRational(_indirect_value(ld, w))
    end
    return false
end

# PORT: pl-fli.c PL_is_compound
# DIVERGES: on the WORDS (L1e e2): a compound word (`isTerm(w)`).
"Whether term reference `t` holds a compound term (pl-fli.c)."
function PL_is_compound(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return @inline _isTerm_p(ld, t)
end

# ORIGINAL: isTerm on the variable at a position. `PL_is_compound` (after `valid_term_t`) and the `TYPE_TEST` instruction
# (pl-vmi.c: `deRef(p); if ( isTerm(*p) )`) share it: a frame slot is not a term reference, so the check stays out.
"Whether the dereferenced value at position `t` passes pl-incl.h `isTerm`."
function _isTerm_p(ld::PL_local_data{T}, t::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    k == DU_WORD && return _is_gcompound(w)                 # isTerm(w)
    return false
end

# PORT: pl-fli.c isCallable
# DIVERGES: on a term, which leads to no database, so no closure blob (`PL_is_callable` asks for one). A compound with a non-symbol head (`$expr/n`, the kernel's) is not
# callable: its name is no text atom, as `lookupBodyProcedure` refuses it as a goal.
"Whether `t` is callable (pl-fli.c `isCallable`): a text atom, or a compound named by one or by `[]`."
function isCallable(t)::Bool
    if isTerm(t)
        h = child(t, 1)
        return kind(h) === SYM && ((!is_reserved_symbol(h) && !is_blob(h)) || is_nil(h))  # PL_BLOB_TEXT || ATOM_nil
    end
    return isTextAtom(t)
end

# PORT: pl-fli.c PL_is_callable
# DIVERGES: on the WORDS (L1e e2): a text atom's word, or a compound word whose functor is named by a text
# atom, by `[]`, or by a closure of its arity (`isCallable`; a `$expr/n` functor is not callable, as on terms).
"Whether term reference `t` holds a callable term (pl-fli.c)."
function PL_is_callable(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return @inline _isCallable_p(ld, t)
end

# ORIGINAL: isCallable on the variable at a position. `PL_is_callable` (after `valid_term_t`) and the `TYPE_TEST` instruction
# (pl-vmi.c: `deRef(p); if ( isCallable(*p) )`) share it: a frame slot is not a term reference, so the check stays out.
"Whether the dereferenced value at position `t` passes pl-incl.h `isCallable`."
function _isCallable_p(ld::PL_local_data{T}, t::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD
        isAtomW(w) && return isTextAtom(_atom_value(ld, w))
        name = nameFunctor(ld.functors, ld.gstack[valPtr(w)])   # a compound: its functor's name
        name == ld.atom_dexpr && return false
        h = _atom_value(ld, name)
        ((!is_reserved_symbol(h) && !is_blob(h)) || is_nil(h)) && return true   # PL_BLOB_TEXT || ATOM_nil
        c = is_blob(h) ? closure_of_word(_query_gd(ld), name) : nothing         # ap->type == &_PL_closure_blob
        return c !== nothing &&
               c.def.arity == arityFunctor(ld.functors, ld.gstack[valPtr(w)])  # c->def.functor->arity == fd->arity
    end
    return false
end

# PORT: pl-fli.c PL_is_string
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): a value-table word whose entry is a string (upstream's indirect).
"Whether term reference `t` holds a string (pl-fli.c)."
function PL_is_string(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return @inline _isString_p(ld, t)
end

# ORIGINAL: isString on the variable at a position. `PL_is_string` (after `valid_term_t`) and the `TYPE_TEST` instruction
# (pl-vmi.c: `deRef(p); if ( isString(*p) )`) share it: a frame slot is not a term reference, so the check stays out.
"Whether the dereferenced value at position `t` passes pl-incl.h `isString`."
function _isString_p(ld::PL_local_data{T}, t::Int)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_VALUE                                        # isString(w)
        return !isTaggedIntW(w) && isString(_indirect_value(ld, w))
    end
    return false
end

# PORT: pl-fli.c PL_get_string
# (#ifdef O_STRING bool PL_get_string(term_t t, char **s, size_t *len), pl-fli.c:2107-2122 at the pin)
# DIVERGES: returns the string's ISO Latin-1 bytes (a fresh vector; its length is upstream's `*len`) where upstream returns a
# bool and sets `*s` to the string's own bytes, and `nothing` where upstream returns false. A string is a value-table entry
# here (`_indirect_value`, as `PL_is_string` reads it), so `getCharsString` is the entry's text: upstream's "fails on
# wide-character string" (`getCharsString` returns NULL for a `W` string) is a string with a character above 0xff.
"The ISO Latin-1 bytes of the string term reference `t` holds; `nothing` if it holds no string or a wide one (pl-fli.c)."
function PL_get_string(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_VALUE && !isTaggedIntW(w)
        v = _indirect_value(ld, w)
        if isString(v)                                      # isString(w)
            s = string_value(v)                             # getCharsString(w, len)
            all(c -> c <= '\u00ff', s) || return nothing      # a wide string: NULL
            return UInt8[UInt8(c) for c in s]
        end
    end
    return nothing
end

# PORT: pl-fli.h PL_is_atom
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): an atom word whose symbol is text (`isTextAtom`).
"Whether term reference `t` holds a text atom — not `[]` (pl-fli.h)."
function PL_is_atom(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    k == DU_WORD && return isAtomW(w) && isTextAtom(_atom_value(ld, w))   # isTextAtom(w)
    return false
end

# PORT: pl-fli.c PL_is_blob
# DIVERGES: returns the NAME of the blob type (`nothing` when `t` holds no atom) where upstream returns a
# bool and sets `*type`; the type is read off the symbol: a blob's own type, `reserved_symbol`, else `text`
# (`ucs_text` for a text with a character above 0xFF, as `textToAtom` stores it).
"The blob type name of the atom term reference `t` holds, else `nothing` (pl-fli.c `PL_is_blob`)."
function PL_is_blob(ld::PL_local_data{T}, t::term_t)::Union{Nothing, String} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    (k == DU_WORD && isAtomW(w)) || return nothing
    a = _atom_value(ld, w)
    is_blob(a) && return string(blob_type(a))
    is_reserved_symbol(a) && return "reserved_symbol"
    is_text_blob(a) && return String(atomValue(ld.atoms, w).type.name)      # *type = atomValue(w)->type
    return _is_ucs_text(sym_text(a)) ? "ucs_text" : "text"
end

# PORT: pl-fli.c PL_term_type
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`), `type_map[tag(w)]` read as the tests above read the word: an
# unbound or attributed variable `PL_VARIABLE`; a value-table word (upstream's indirect) a float `PL_FLOAT`, a string
# `PL_STRING`, an integer `PL_INTEGER`, else `PL_RATIONAL` (`isInteger(w) ? PL_INTEGER : PL_RATIONAL`); an atom word a
# text atom `PL_ATOM`, `[]` `PL_NIL`, else `PL_BLOB`; a compound word `'[|]'/2` `PL_LIST_PAIR`, one named `dict`
# (whatever its arity: upstream tests only `fd->name == ATOM_dict`) `PL_DICT`, else `PL_TERM`.
"The term type of term reference `t` — `PL_VARIABLE`, `PL_ATOM`, `PL_INTEGER`, … `PL_DICT` (pl-fli.c)."
function PL_term_type(ld::PL_local_data{T}, t::term_t)::Int where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    (k == DU_CELL || k == DU_ATTVAR) && return PL_VARIABLE  # type_map[TAG_VAR], [TAG_ATTVAR]
    if k == DU_VALUE                                        # an integer, float or string
        isTaggedIntW(w) && return PL_INTEGER
        v = _indirect_value(ld, w)
        isFloat(v) && return PL_FLOAT
        isString(v) && return PL_STRING
        return isInteger(v) ? PL_INTEGER : PL_RATIONAL      # isInteger(w) ? PL_INTEGER : PL_RATIONAL
    end
    if isAtomW(w)                                           # case PL_ATOM
        isTextAtom(_atom_value(ld, w)) && return PL_ATOM    # isTextAtom(w)
        w == ld.atom_nil_w && return PL_NIL                 # w == ATOM_nil
        return PL_BLOB
    end
    f = ld.gstack[valPtr(w)]                                # case PL_TERM: functor_t f
    f == ld.functor_dot2 && return PL_LIST_PAIR             # f == FUNCTOR_dot2
    nameFunctor(ld.functors, f) == ATOM_dict && return PL_DICT  # fd->name == ATOM_dict
    return PL_TERM
end

# PORT: pl-atom.c blob as pl_blob2_va
# (PRED_IMPL("blob", 2, blob, 0))
# DIVERGES: placed after the FLI it calls (pl-atom.jl is loaded before `PL_local_data`); the type name is
# unified as the symbol of its text (upstream: `bt->atom_name`).
"""
`blob(@Term, ?Type)` (pl-atom.c): `Term` is an atom of blob type `Type`; a dead blob (`read_term/2,3` of
`<type>(...)` with `blob(dead)`) answers the type its text names, not `unavailable`.
"""
function pl_blob2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    name = PL_is_blob(ld, A1)
    name === nothing && return FFALSE
    if name == "unavailable"                                # PL_get_atom(A1, &a) && (a=deadBlobType(a))
        a = PL_get_atom(ld, A1)
        if a !== nothing && is_blob(a)
            dead = deadBlobType(ld.atoms, blob_handle(a))
            dead == 0 ||
                return if PL_unify_atom(
                    ld, A2, mk_sym(T, Symbol(_atom_word_string(ld.atoms, dead)))
                )
                    FTRUE
                else
                    FFALSE
                end
        end
    end
    return PL_unify_atom(ld, A2, mk_sym(T, Symbol(name))) ? FTRUE : FFALSE
end

# PORT: pl-atom.c blob_released as pl_blob_released1_va
# (PRED_IMPL("blob_released", 1, blob_released, 0))
# DIVERGES: a blob is released when `PL_free_blob` (below) freed it: `blob_name_is_null` (upstream's `!x->name`). A text atom is not
# (it has no `PL_BLOB_NOCOPY` data to release); `PL_get_atom(A1, &a)` is `PL_get_blob`, which holds for any blob, text included.
"`blob_released(@Term)` (pl-atom.c): `Term` is a blob whose data was released by `PL_free_blob`."
function pl_blob_released1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    b = PL_get_blob(ld, A1)                                 # PL_get_atom(A1, &a)
    b === nothing && return FFALSE
    return blob_name_is_null(b[3], b[2], b[1]) ? FTRUE : FFALSE   # !atomValue(a)->name
end

# PORT: pl-atom.c current_blob
# DIVERGES: placed after the FLI it calls (pl-atom.jl is loaded before `PL_local_data`); `type` is
# `nothing` for upstream's NULL (`current_atom/1`: the text types only, `[]` is a reserved symbol and
# no text). `call` and `state` are `PL_foreign_control` and `PL_foreign_context` of the call; the answer
# is the foreign return value (upstream returns an `atom_t` that stands for it). The type of an atom is
# its blob type's NAME, compared as text (upstream compares the name atoms); a type given as a blob or
# `[]` names no type (no blob type has an empty name, so `tname` = "" matches none). An atom
# made from bytes that has no interface symbol yet gets one (`_fli_blob_symbol!`). LEFT OUT: the DEBUG test `CHK_ATOM_GARBAGE_COLLECTED`.
"""
The worker of `current_blob/2` and `current_atom/1`: enumerate the atoms of the table by index, `state`
the next index to try (pl-atom.c).
"""
function current_blob(
    ld::PL_local_data{T}, a::term_t, type::Union{Nothing, term_t}, call::Int, state::Int
)::foreign_t where {T}
    index = 0
    if call == FRG_FIRST_CALL
        name = PL_is_blob(ld, a)
        if name !== nothing
            if type !== nothing
                return PL_unify_atom(ld, type, mk_sym(T, Symbol(name))) ? FTRUE : FFALSE
            end
            reg = PL_find_blob_type(ld.atoms, name)
            reg === nothing && return FFALSE
            reg.type.flags & PL_BLOB_TEXT == 0 && return FFALSE
            return FTRUE
        end
        PL_is_variable(ld, a) || return FFALSE
        index = 1
    elseif call == FRG_REDO
        index = state
    else
        return FTRUE                                        # FRG_CUTTED
    end

    have_type = false
    tname = ""
    if type !== nothing && !PL_is_variable(ld, type)
        tn = PL_get_atom_ex(ld, type)
        tn === nothing && return FFALSE
        have_type = true
        tname = (is_blob(tn) || is_reserved_symbol(tn)) ? "" : sym_text(tn)
    end

    atoms = ld.atoms
    i = MSB(index)
    last = false
    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]
        if upto >= high
            upto = high
            last = true
        end

        if b === nothing
            index = max(index, upto)
        else
            while index < upto
                at = b[index - (1 << i) + 1]
                refs = @atomic at.references
                btype = at.type
                if ATOM_IS_VALID(refs) && btype !== ATOM_TYPE_INVALID &&
                    (!have_type || tname == btype.name) &&
                    at.atom != ATOM_garbage_collected &&
                    bump_scanned_references(atoms, at, refs, btype, ld)     # SYNC: 10.1.21
                    if type !== nothing
                        if !have_type &&
                            !PL_unify_atom(ld, type, mk_sym(T, Symbol(btype.name)))
                            PL_unregister_atom(atoms, at.atom, ld)
                            return FFALSE
                        end
                    elseif btype.flags & PL_BLOB_TEXT == 0  # isoff(btype, PL_BLOB_TEXT)
                        PL_unregister_atom(atoms, at.atom, ld)
                        index += 1
                        continue
                    end
                    rc = PL_unify_atom(ld, a, _fli_blob_symbol!(ld, at.atom))
                    PL_unregister_atom(atoms, at.atom, ld)
                    return rc ? PL_retry(index + 1) : FFALSE    # ForeignRedoInt(index+1)
                end
                index += 1
            end
        end
        i += 1
    end

    return FFALSE
end

# PORT: pl-atom.c current_blob as pl_current_blob2_va
# (PRED_IMPL("current_blob", 2, current_blob, PL_FA_NONDETERMINISTIC))
"`current_blob(?Blob, ?Type)` (pl-atom.c): `Blob` is an atom of blob type `Type`, on backtracking every one."
function pl_current_blob2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return current_blob(
        ld, A1, A2, PL_foreign_control(PL__ctx), PL_foreign_context(PL__ctx)
    )
end

# ORIGINAL: `COMPARE_AND_SWAP_INT(&GD->atoms.gc_active, false, true)` of `pl_garbage_collect_atoms` (pl-atom.c:1431).
"Make the caller the one that collects atoms; false when another one does."
_agc_claim!(gd::PL_global_data)::Bool =
    (@atomicreplace gd.atoms.gc_active false => true).success

# ORIGINAL: what the sweep asks before it frees an atom of the word `w` whose type has no `release` (`collectAtoms`, argument `gc_hook`):
# upstream's `(*GD->atoms.gc_hook)(a->atom)`.
"Whether the hook of the atom GC lets the atom `w` go: there is none, or it does not answer 0."
function _agc_may_free(atoms::atoms_t, w::word)::Bool
    hook = atoms.gc_hook
    return hook == C_NULL || ccall(hook, Cint, (UInt64,), w) != 0
end

# ORIGINAL: the two questions of `invalidateAtom` (pl-atom.c:1231-1243) in one: the `release` of the atom's own type when it has one (not
# asked when the name is NULL: `PL_free_blob` has released it), else the hook; an answer false keeps the atom.
# The slot is called through `Base.invokelatest`, as in `PL_free_blob`.
# A `release` is right when every owner of the atom either counts a reference or forgets the atom in it. In the kernel:
# The mutex: `pl_mutex.id` and the key of `gd.thread.mutex_table` count none, as upstream's; `release_mutexref` deletes both.
# The message queue: the same of `message_queue.id` and `gd.thread.queue_table`; `release_message_queue_ref!` deletes both.
# The undo goal: the undo list is a global cell, which is marked, and the schedule counts one; the record's slot is emptied.
# The zipper: `zipper.symbol` counts none, as upstream's; `gd.zippers` and `gd.resources_DB` forget the zipper. `gd.resources_handle` counts one.
# The closure: a wrapper supervisor counts one (`$c_wrap_predicate`), the wrapper clause and the functor `Closure/N` count theirs; `gd.closure_refs`
# forgets the closure. The number in the copy (`impl_foreign_function`) is read by `S_WRAP` only, while the caller names the atom.
# The clause: a coverage record (`cov_obj.cref`), the queue of a monotonic dependency (`mdep_queue_answer`) and a compiled trie (`trie.clause`)
# count one each, as upstream's; `gd.clause_refs` and `gd.clause_serials` forget the clause.
# The trie: `trie.symbol` counts none. The first reference of a table's symbol (of its `lookupBlob`) is the variant table node's, of a variant
# table's the engine's or the database's; a droppable component, a transaction and a monotonic index count one each, as upstream's.
# `trie_new/1` keeps none. `gd.tries` forgets the trie; a table without a symbol is destroyed with its node.
# The record: nothing keeps the atom; `gd.record_refs` forgets the reference, `RecordRef.serial` is 0 again.
# The thread: `release_thread_handle` (src/pl-thread.jl) says who counts one; `gd.thread.handles` forgets the handle, an engine's in a task.
# The locale: `PL_locale_rec.symbol` counts none, as upstream's, and `release_locale_ref` forgets it; a stream, the table and the current
# locale count a reference on the object, not on its atom: the object of a freed blob gets a new one when it is asked for.
# The stream: no object keeps the atom. The stream table, the aliases, the standard streams and the output context stack hold the `IOSTREAM`;
# the payload is a table number, which is never given out twice. `unify_stream_ref`, `stream_pair/3` and `_stream_or_alias_term` make a new blob
# when one is asked for; what a program stores the blob in (clause, record, global variable, trie, message) counts or marks it as any atom.
"Whether the atom GC may free the atom `w`; the object of a blob has been released when it may."
function _agc_may_free(ld::PL_local_data, atoms::atoms_t, w::word)::Bool
    a = atomValue(atoms, w)
    type = a.type
    release = type.release
    if release !== nothing                                      # if ( a->type->release )
        blob_name_is_null(type, a.length, a.name) && return true    # a->name && ...
        return Base.invokelatest(release, ld, w)::Bool          # (*a->type->release)(a->atom)
    end
    return _agc_may_free(atoms, w)                              # else if ( GD->atoms.gc_hook )
end

# ORIGINAL: `printMessage(ATOM_informational, PL_FUNCTOR_CHARS, "agc", 1, PL_CHARS, "start")` of `pl_garbage_collect_atoms`.
"Print the message `agc(start)`; false when that raised."
function _agc_message_start(ld::PL_local_data{T})::Bool where {T}
    msg = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    return PL_unify_functor(ld, msg, mk_sym(T, :agc), 1) && _PL_get_arg(ld, 1, msg, a) &&
           PL_unify_atom(ld, a, mk_sym(T, :start)) &&
           printMessage(ld, :informational, msg)
end

# ORIGINAL: `printMessage(ATOM_informational, PL_FUNCTOR_CHARS, "agc", 1, PL_FUNCTOR_CHARS, "done", 3, ...)` of `pl_garbage_collect_atoms`.
"Print the message `agc(done(Collected, Remaining, Time))`; false when that raised."
function _agc_message_done(
    ld::PL_local_data{T}, collected::Int, remaining::Int, t::Float64
)::Bool where {T}
    msg = PL_new_term_ref(ld)
    done = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    return PL_unify_functor(ld, msg, mk_sym(T, :agc), 1) &&
           _PL_get_arg(ld, 1, msg, done) &&
           PL_unify_functor(ld, done, mk_sym(T, :done), 3) &&
           _PL_get_arg(ld, 1, done, a) && PL_unify_int64(ld, a, collected) &&
           _PL_get_arg(ld, 2, done, a) && PL_unify_int64(ld, a, remaining) &&
           _PL_get_arg(ld, 3, done, a) && PL_unify_float(ld, a, t) &&
           printMessage(ld, :informational, msg)
end

# ORIGINAL (S13JETPKG): the run of `pl_garbage_collect_atoms` between the claim of `gc_active` and its release, a function of its own.
"The body of `pl_garbage_collect_atoms`: false when a message raised, `nothing` when the first one did and nothing was collected."
function _agc_run(
    gd::PL_global_data{T}, ld::PL_local_data{T}, atoms::atoms_t, verbose::Bool
)::Union{Nothing, Bool} where {T}
    rc = true
    if verbose && !_agc_message_start(ld)
        return nothing                              # the caller clears gc_active
    end

    oldcollected = atoms.collected
    t = 0.0
    set = Ref(SigSet())
    ld.atoms_gc_active = true
    PL_LOCK(gd, L_REHASH_ATOMS)
    blockSignals(set)
    try
        t = CpuTime(ld, CPU_USER)
        unmarkAtoms(atoms)
        clear_header_cells!(ld)                     # (upstream's stack holds the headers)
        markAtomsOnStacks(ld)
        markAtomsHostEngines(gd, ld)                # see DIVERGES (3)
        markAtomsCreatedThreads(ld)                 # see DIVERGES (2)
        forThreadLocalDataUnsuspended(ld, (e, _) -> markAtomsOnStacks(e), nothing)
        markAtomsMessageQueues(gd)
        markAtomsInTries(gd)                        # after the stacks
        collectFunctors(gd, ld)                     # unregisters their names (SYNC: 10.1.21)
        reclaimed = collectAtoms(
            atoms, atoms.invalid_atoms, nothing, w -> _agc_may_free(ld, atoms, w),
            invalid -> clear_atom_holders!(atoms, gd.atom_symbols, invalid), gd
        )
        atoms.local_hole_scan = 0                       # see holeLocalChunk() (SYNC: 11.1.3 47959a7dc)
        atoms.collected += reclaimed
        @atomic atoms.statistics_atoms -= reclaimed         # ATOMIC_SUB(&GD->statistics.atoms, reclaimed)
        t = CpuTime(ld, CPU_USER) - t
        atoms.gc_time += t
        atoms.gc += 1
    finally
        unblockSignals(set)
        PL_UNLOCK(gd, L_REHASH_ATOMS)
        ld.atoms_gc_active = false
    end

    if verbose
        rc = _agc_message_done(
            ld, atoms.collected - oldcollected, (@atomic atoms.statistics_atoms), t
        )
    end
    return rc
end

# PORT: pl-atom.c pl_garbage_collect_atoms
# (pl-atom.c:1418-1477 at the pin 18168e629eab)
# DIVERGES: (1) the database and the local data are arguments. (2) Threads that run are marked as upstream does. The queue of
# a thread that is created and does not run yet is marked too (`markAtomsCreatedThreads`): more atoms are kept. (3) An
# engine the host made (`PL_local_data{T}(gd)`; upstream has one local data per thread) need not be named by a thread's record: all of
# them are marked, at rest or running (`markAtomsHostEngines`). (4) The states are put back in `finally`: a Julia exception has no C counterpart. A hook
# that raises does not reach it: its atom is kept and the sweep goes on (`_ask_agc_hook`).
# The atoms freed are forgotten by the holders upstream has not (`clear_atom_holders!`).
"Run the atom garbage collector: mark the atoms in use, free the others that have no reference; false when a message raised (pl-atom.c)."
function pl_garbage_collect_atoms(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Bool where {T}
    atoms = gd.atoms
    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0

    gd.halt_cleaning != CLN_NORMAL && return true       # Cleaning up

    ld.atoms_local.live != 0 && collectLocalAtoms(ld)   # SYNC: 10.1.21. our own thread-local blobs

    _agc_claim!(gd) || return true                      # COMPARE_AND_SWAP_INT(&GD->atoms.gc_active, false, true)

    rc = try
        _agc_run(gd, ld, atoms, verbose)
    finally
        @atomic atoms.gc_active = false
    end
    rc === nothing && return false
    freeZombieTrieChunks(gd)

    return rc
end

# PORT: pl-atom.c pl_garbage_collect_atoms as pl_garbage_collect_atoms0
# (FRG("garbage_collect_atoms", 0, pl_garbage_collect_atoms, 0), pl-ext.c:170)
# DIVERGES: the database is the query's (`_query_gd`); `pl_garbage_collect_atoms` is the Julia function. The words of the local stack no one
# reads are cleared first (`_clear_unread_words!`, src/pl-gcdriver.jl).
"`garbage_collect_atoms`: run the atom garbage collector (pl-atom.c)."
function pl_garbage_collect_atoms0(ld::PL_local_data{T})::foreign_t where {T}
    _clear_unread_words!(ld)
    return pl_garbage_collect_atoms(_query_gd(ld), ld) ? FTRUE : FFALSE
end

# PORT: pl-atom.c current_atom as pl_current_atom1_va
# (PRED_IMPL("current_atom", 1, current_atom, PL_FA_NONDETERMINISTIC))
"`current_atom(?Atom)` (pl-atom.c): `Atom` is a text atom, on backtracking every one."
function pl_current_atom1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return current_blob(
        ld, A1, nothing, PL_foreign_control(PL__ctx), PL_foreign_context(PL__ctx)
    )
end

# PORT: pl-atom.c $complete_atom as pl_complete_atom3_va
# (PRED_IMPL("$complete_atom", 3, complete_atom, 0))
# DIVERGES: `PL_get_nchars(prefix, …, CVT_ALL|CVT_EXCEPTION)` is `PL_get_text` plus the refusal of a wide
# text, `representation_error(encoding)` for ISO Latin-1 as upstream's `PL_mb_text`; the code list is
# `PL_unify_text` of a canonical ISO Latin-1 text.
"""
`'\$complete_atom'(+Prefix, -Common, -Unique)` (pl-atom.c): `Common` is the code list of `Prefix` and the
text all atoms with that prefix share, `Unique` is `unique` or `not_unique`.
"""
function pl_complete_atom3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    t = PL_get_text(ld, A1, CVT_ALL | CVT_EXCEPTION)
    t === nothing && return FFALSE
    PL_canonicalise_text_ex(ld, t) || return FFALSE
    t.encoding === ENC_WCHAR &&
        return text_representation_error(ld, ENC_ISO_LATIN_1) ? FTRUE : FFALSE
    t.length >= LINESIZ && return FFALSE                    # len >= sizeof(buf)
    z = findfirst(==(0x00), view(t.text, 1:(t.length)))     # strcpy(buf, p): up to the first NUL
    p = z === nothing ? t.text[1:(t.length)] : t.text[1:(z - 1)]

    found, u, cmm = extendAtom(ld.atoms, p)
    found || return FFALSE
    buf = vcat(p, cmm)                                      # strcat(buf, cmm)
    out = PL_chars_t(buf, length(buf), ENC_ISO_LATIN_1, true)
    return if PL_unify_text(ld, A2, 0, out, PL_CODE_LIST) &&
        PL_unify_atom(ld, A3, mk_sym(T, u ? :unique : :not_unique))
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-atom.c ALT_SIZ
"The maximum length of one completion alternative (pl-atom.c)."
const ALT_SIZ = 80

# PORT: pl-atom.c ALT_MAX
"The maximum number of completion alternatives (pl-atom.c)."
const ALT_MAX = 256

# PORT: pl-fli.c get_atom_ptr_text
# DIVERGES: THREAD/MEMORY: returns a copy of the atom's bytes as a canonical text, `nothing` for upstream's `false` (a
# `PL_chars_t` here owns a `Vector{UInt8}`; no `PL_CHARS_HEAP` storage tag, no pointer into `a->name`): a second thread or a GC
# moving the record does not change the copy, and the copy costs one allocation per call.
"The canonical text of the text atom record `a` (a wide one for `ucs_text`), or `nothing` for a non-text atom (pl-fli.c)."
function get_atom_ptr_text(a::atom)::Union{Nothing, PL_chars_t}
    a.type.flags & PL_BLOB_TEXT == 0 && return nothing      # isoff(a->type, PL_BLOB_TEXT): non-textual atom
    bytes = a.name[1:(a.length)]
    if a.type === ucs_atom
        return PL_chars_t(bytes, a.length ÷ sizeof(UInt32), ENC_WCHAR, true)
    end
    return PL_chars_t(bytes, a.length, ENC_ISO_LATIN_1, true)
end

# PORT: pl-atom.c compareMatch
# DIVERGES: the key of a match is its atom record; `strcmp(a->name, b->name)` reads up to the first NUL (a `ucs_text` atom,
# four bytes per code point, ends at its first zero byte), as unsigned bytes.
"The `strcmp` order of two atom records by `name` (pl-atom.c): -1, 0 or 1."
function compareMatch(m1::atom, m2::atom)::Int
    k1 = _strcmp_key(m1)
    k2 = _strcmp_key(m2)
    return k1 < k2 ? -1 : (k1 == k2 ? 0 : 1)
end

# ORIGINAL: the bytes `strcmp` reads of an atom's name: up to its first NUL.
function _strcmp_key(a::atom)::Vector{UInt8}
    z = findfirst(==(0x00), view(a.name, 1:(a.length)))
    return a.name[1:(z === nothing ? a.length : z - 1)]
end

# PORT: pl-atom.c $atom_completions as pl_atom_completions2_va
# (PRED_IMPL("$atom_completions", 2, atom_completions, 0))
# DIVERGES: an atom made from bytes that has no interface symbol yet gets one (`_fli_blob_symbol!`), as in `current_blob`. `PL_get_text` yields a
# non-canonical text for an atom or string: it is canonicalised before the comparison (upstream's text is canonical already).
"`'\$atom_completions'(+Prefix, -Alternatives)`: `Alternatives` is the sorted list of the identifier atoms that start with `Prefix` (pl-atom.c)."
function pl_atom_completions2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    alts = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)

    p_text = PL_get_text(ld, A1, CVT_ALL | CVT_EXCEPTION)
    p_text === nothing && return FFALSE
    PL_canonicalise_text_ex(ld, p_text) || return FFALSE
    altv = extend_alternatives(ld, p_text)
    altv === nothing && return FFALSE                       # interrupt

    for a in altv
        (
            PL_unify_list(ld, alts, head, alts) &&
            PL_unify_atom(ld, head, _fli_blob_symbol!(ld, a.atom))
        ) || return FFALSE
    end
    return PL_unify_nil(ld, alts) ? FTRUE : FFALSE
end

# PORT: pl-atom.c atom_generator
# (static; pl-atom.c:2617-2680 at the pin; the state of upstream's no-engine thread, `atom_generator_create_key`, is the same cell)
# DIVERGES: the matching text is the answer (`nothing` for upstream's `false`, an interrupt too: `PL_handle_signals() < 0`), where upstream
# writes `*hit`; the cell `LD->atoms.generator` (or, for a thread without an engine, a `pthread` key made by `atom_generator_create_key`)
# is the argument `generator`, the caller's cursor: `LD->atoms` of `PL_local_data` is the database's table here, not upstream's
# thread-local struct, and every call has its engine `ld`. The scan is over the index range `1:highest-1` one atom at a time (upstream:
# block by block, the same atoms in the same order). `hit` is a copy of the atom's text (see `get_atom_ptr_text`). A found atom sets
# `generator` to its index plus one; a scan that finds none leaves it as it was.
"""
The next text atom after the cursor `generator` whose text starts with `prefix` and is an identifier shorter than `ALT_SIZ` (pl-atom.c),
as its text; `state` false starts from the first atom. `nothing` when there is none left or a signal interrupts the scan.
"""
function atom_generator(
    ld::PL_local_data, prefix::PL_chars_t, state::Bool, generator::Base.RefValue{Int}
)::Union{Nothing, PL_chars_t}
    atoms = ld.atoms
    index = state ? generator[] : 1

    while index < (@atomic atoms.highest)
        a = fetchAtomArray(atoms, index)

        if is_signalled(ld)                             # Notably allow windows version
            PL_handle_signals(ld) < 0 && return nothing # to break out on ^C
        end

        if ATOM_IS_VALID(@atomic a.references) && global_atom(atoms, a)
            hit = get_atom_ptr_text(a)
            if hit !== nothing &&
                hit.length < ALT_SIZ &&
                PL_cmp_text(prefix, 0, hit, 0, prefix.length) == CMP_EQUAL &&
                is_identifier_text(hit)
                generator[] = index + 1
                return hit
            end
        end
        index += 1
    end

    return nothing
end

# PORT: pl-atom.c PL_atom_generator
# DIVERGES: `prefix` is the bytes of an ISO Latin-1 C string, read up to its first NUL (`strlen`); the answer is a copy of the hit's
# bytes without the terminating NUL (upstream: a pointer into the atom, valid while the atom lives), `nothing` for NULL; `ld` and the
# cursor `generator` are arguments (see `atom_generator`); `state` is a `Bool`. A hit that is a wide text is skipped, as upstream.
"The next ISO Latin-1 text atom starting with `prefix` that is an identifier (pl-atom.c `PL_atom_generator`), as bytes, or `nothing`."
function PL_atom_generator(
    ld::PL_local_data, prefix::AbstractVector{UInt8}, state::Bool,
    generator::Base.RefValue{Int}
)::Union{Nothing, Vector{UInt8}}
    z = findfirst(==(0x00), prefix)
    n = z === nothing ? Base.length(prefix) : z - 1
    txt = PL_chars_t(Vector{UInt8}(prefix[1:n]), n, ENC_ISO_LATIN_1, true)

    while (hit = atom_generator(ld, txt, state, generator)) !== nothing
        hit.encoding === ENC_ISO_LATIN_1 && return hit.text[1:(hit.length)]
        state = true
    end

    return nothing
end

# PORT: pl-atom.c PL_atom_generator_w
# DIVERGES: `prefix` is a vector of `pl_wchar_t` code units read up to its first 0 (`wcslen`); the answer is a new vector holding the
# hit and its terminating 0 (upstream copies into `buffer` of `buflen` units; `buflen` is kept and a hit that needs `hit.length+1 >=
# buflen` is skipped as upstream skips it, the buffer is allocated here); `nothing` for NULL; the prefix text is marked canonical though a
# text of code points below 256 would be canonical as ISO Latin-1: the comparison reads code points, never the flag; `ld` and the cursor
# `generator` are arguments (see `atom_generator`).
"The next text atom starting with the wide `prefix` that is an identifier and fits `buflen` units (pl-atom.c `PL_atom_generator_w`), or `nothing`."
function PL_atom_generator_w(
    ld::PL_local_data,
    prefix::AbstractVector{UInt32},
    buflen::Int,
    state::Bool,
    generator::Base.RefValue{Int}
)::Union{Nothing, Vector{UInt32}}
    z = findfirst(==(UInt32(0)), prefix)
    n = z === nothing ? Base.length(prefix) : z - 1
    txt = PL_chars_t(collect(reinterpret(UInt8, UInt32.(prefix[1:n]))), n, ENC_WCHAR, true)

    while true
        hit = atom_generator(ld, txt, state, generator)
        hit === nothing && return nothing
        if buflen > hit.length + 1
            buffer = if hit.encoding === ENC_WCHAR
                UInt32.(reinterpret(UInt32, hit.text[1:(4 * hit.length)]))
            else
                UInt32.(hit.text[1:(hit.length)])
            end
            push!(buffer, UInt32(0))
            return buffer
        end
        state = true
    end
end

# PORT: pl-atom.c blob_type_from_name
# DIVERGES: returns the registration (which holds the type); the type's name atom is compared as text
# (as `current_blob`); the error is `PL_error` with `ERR_EXISTENCE`.
"The registration of the blob type named by the atom term reference `t`, or `nothing` after raising an error (pl-atom.c)."
function blob_type_from_name(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, blob_registration} where {T}
    name = PL_get_atom_ex(ld, t)
    name === nothing && return nothing
    tname = (is_blob(name) || is_reserved_symbol(name)) ? "" : sym_text(name)
    reg = PL_find_blob_type(ld.atoms, tname)
    reg === nothing || return reg
    PL_error(ld, ERR_EXISTENCE, mk_sym(T, :blob_type), t)       # PL_existence_error("blob_type", t)
    return nothing
end

# PORT: pl-atom.c BT_NPROPS
"The number of properties of a blob type, in enumeration order (pl-atom.c)."
const BT_NPROPS = 11

# PORT: pl-atom.c unify_blob_property
# DIVERGES: `PL_unify_term(prop, PL_FUNCTOR, …, PL_INT64, value)` is `PL_unify_functor` of `Name/1` and the
# unification of its argument.
"Unify `prop` with property `i` (from 0) of the registration `reg`; false for a flag the type lacks (pl-atom.c)."
function unify_blob_property(
    ld::PL_local_data{T}, prop::term_t, reg::blob_registration, i::Int
)::Bool where {T}
    flags = reg.type.flags
    if i == 0
        return flags & PL_BLOB_UNIQUE != 0 && PL_unify_atom(ld, prop, mk_sym(T, :unique))
    elseif i == 1
        return flags & PL_BLOB_TEXT != 0 && PL_unify_atom(ld, prop, mk_sym(T, :text))
    elseif i == 2
        return flags & PL_BLOB_NOCOPY != 0 && PL_unify_atom(ld, prop, mk_sym(T, :nocopy))
    elseif i == 3
        return flags & PL_BLOB_WCHAR != 0 && PL_unify_atom(ld, prop, mk_sym(T, :wchar))
    end
    name, value = if i == 4
        :rank, reg.rank
    elseif i == 5
        :padding, reg.padding
    elseif i == 6
        :gc_margin, reg.gc_margin
    elseif i == 7
        :unregistered, (@atomic reg.unregistered)
    elseif i == 8
        :non_garbage, reg.non_garbage
    elseif i == 9
        :live, (@atomic reg.live)
    elseif i == 10
        :space, (@atomic reg.space)
    else
        error("unify_blob_property: no property $i")
    end
    PL_unify_functor(ld, prop, mk_sym(T, name), 1) || return false
    arg = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, prop, arg)
    return PL_unify_int64(ld, arg, value)
end

# PORT: pl-atom.c blob_type_property as pl_blob_type_property2_va
# (PRED_IMPL("blob_type_property", 2, blob_type_property, PL_FA_NONDETERMINISTIC))
"`blob_type_property(?Type, ?Property)` (pl-atom.c): the registered blob type `Type` has `Property`."
function pl_blob_type_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    state = 0
    call = PL_foreign_control(PL__ctx)

    if call == FRG_FIRST_CALL
        if !PL_is_variable(ld, A1) && !PL_is_variable(ld, A2)
            # Both given: answer once rather than leaving a choice point on the remaining properties.
            reg = blob_type_from_name(ld, A1)
            reg === nothing && return FFALSE
            for i in 0:(BT_NPROPS - 1)
                unify_blob_property(ld, A2, reg, i) && return FTRUE
            end
            return FFALSE
        end
    elseif call == FRG_REDO
        state = PL_foreign_context(PL__ctx)
    else
        return FTRUE
    end

    fid = PL_open_foreign_frame(ld)
    fid == 0 && return FFALSE
    types = ld.atoms.types
    while true
        ti = state ÷ BT_NPROPS
        ti >= length(types) && break
        reg = types[ti + 1]
        if PL_unify_atom(ld, A1, mk_sym(T, Symbol(reg.type.name))) &&
            unify_blob_property(ld, A2, reg, state % BT_NPROPS)
            PL_close_foreign_frame(ld, fid)
            return PL_retry(state + 1)                      # ForeignRedoInt(state+1)
        end
        PL_rewind_foreign_frame(ld, fid)
        state += 1
    end
    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# PORT: pl-atom.c set_blob_type as pl_set_blob_type2_va
# (PRED_IMPL("set_blob_type", 2, set_blob_type, 0))
"`set_blob_type(+Type, +Property)` (pl-atom.c): set `gc_margin(Units)` of the registered blob type `Type`."
function pl_set_blob_type2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    reg = blob_type_from_name(ld, A1)
    reg === nothing && return FFALSE

    na = PL_get_name_arity(ld, A2)
    if na === nothing || na[2] != 1
        return PL_type_error(ld, "blob_type_property", A2) ? FTRUE : FFALSE
    end
    pname = na[1]

    arg = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, A2, arg)

    if !(is_blob(pname) || is_reserved_symbol(pname)) && sym_text(pname) == "gc_margin"
        margin = _get_size_bits(ld, arg)
        margin === nothing && return FFALSE
        reg.gc_margin = margin
        return FTRUE
    end
    return PL_domain_error(ld, "blob_type_property", A2) ? FTRUE : FFALSE
end

# PORT: pl-atom.c PL_register_atom
# DIVERGES: the atom is its symbol, whose word `_atom_word!` finds; that lookup gives its own reference back (the word the engine's
# cache keeps holds none), so the reference taken here is the caller's alone.
"Take one more reference on the atom `a` (pl-atom.c); a built-in atom is not counted."
function PL_register_atom(ld::PL_local_data{T}, a::T)::Nothing where {T}
    index = indexAtom(_atom_word!(ld, a))

    if index >= ld.atoms.builtin
        p = fetchAtomArray(ld.atoms, index)

        register_atom(ld.atoms, p, true, ld)
    end
    return nothing
end

# PORT: pl-atom.c PL_unregister_atom
# DIVERGES: the atom is its symbol, as `PL_register_atom`; `unregister_atom`'s answer, whether it asked for an atom collection, is
# dropped (upstream: void).
"Drop one reference from the atom `a` (pl-atom.c); a built-in atom is not counted."
function PL_unregister_atom(ld::PL_local_data{T}, a::T)::Nothing where {T}
    index = indexAtom(_atom_word!(ld, a))

    if index >= ld.atoms.builtin
        p = fetchAtomArray(ld.atoms, index)
        unregister_atom(ld.atoms, p, ld)
    end
    return nothing
end

# ORIGINAL: `PL_register_atom` of an atom WORD, for the holders that keep the word (upstream's `atom_t`).
# `ld` is the local data where there is one: a local atom of its own that is promoted here no longer counts as live (`promoted_atom`).
"Take one more reference on the atom of word `a`; a built-in atom is not counted."
function PL_register_atom(atoms::atoms_t, a::word, ld::L=nothing)::Nothing where {L}
    index = indexAtom(a)
    if index >= atoms.builtin
        register_atom(atoms, fetchAtomArray(atoms, index), true, ld)
    end
    return nothing
end

# ORIGINAL: `PL_unregister_atom` of an atom WORD (as `PL_register_atom` of a word); `ld` is the local data where there is one.
"Drop one reference from the atom of word `a`; a built-in atom is not counted."
function PL_unregister_atom(atoms::atoms_t, a::word, ld::L=nothing)::Nothing where {L}
    index = indexAtom(a)
    if index >= atoms.builtin
        unregister_atom(atoms, fetchAtomArray(atoms, index), ld)
    end
    return nothing
end

# PORT: pl-fli.c _PL_unregister_keys
# DIVERGES: `keys` are atom words (upstream's `atom_t *`), the first `len` of them.
"Release the references the caller holds on the atom keys among `keys[1:len]` (pl-fli.c)."
function _PL_unregister_keys(
    ld::PL_local_data{T}, len::Int, keys::AbstractVector{word}
)::Nothing where {T}
    for i in 1:len
        if isAtomW(keys[i])                                 # isAtom(keys[i])
            PL_unregister_atom(ld.atoms, keys[i], ld)       # PL_unregister_atom(keys[i])
        end
    end
    return nothing
end

# PORT: pl-atom.c _PL_debug_register_atom
# DIVERGES: upstream compiles it with `O_DEBUG_ATOMGC` only; the line it writes to `atomLogFd` for the atom `track_atom/2` names is
# left out (no `atomLogFd`), so `file`, `line` and `func` have no reader. The atom is its symbol, as `PL_register_atom`.
"`PL_register_atom` of the debug build, with the place of the call (pl-atom.c)."
function _PL_debug_register_atom(
    ld::PL_local_data{T}, a::T, file::String, line::Int, func::String
)::Nothing where {T}
    i = indexAtom(_atom_word!(ld, a))
    mx = @atomic ld.atoms.highest

    @assert i >= 0 && i < mx
    if i >= ld.atoms.builtin
        register_atom(ld.atoms, fetchAtomArray(ld.atoms, i), true, ld)
    end
    return nothing
end

# PORT: pl-atom.c _PL_debug_unregister_atom
# DIVERGES: as `_PL_debug_register_atom`.
"`PL_unregister_atom` of the debug build, with the place of the call (pl-atom.c)."
function _PL_debug_unregister_atom(
    ld::PL_local_data{T}, a::T, file::String, line::Int, func::String
)::Nothing where {T}
    i = indexAtom(_atom_word!(ld, a))
    mx = @atomic ld.atoms.highest

    @assert i >= 0 && i < mx
    if i >= ld.atoms.builtin
        unregister_atom(ld.atoms, fetchAtomArray(ld.atoms, i), ld)
    end
    return nothing
end

# PORT: pl-atom.c pl_atom_hashstat
# (FRG("$atom_hashstat", 2, pl_atom_hashstat, 0), pl-ext.c:167 at the pin; pl-atom.c:1938-1958)
# DIVERGES: placed after the FLI it calls (pl-atom.jl is loaded before `PL_local_data`); the table is the database's
# (`ld.atoms`, upstream's `GD->atoms`); the chain of bucket `i` is walked as upstream walks it.
"`'\$atom_hashstat'(+Index, -Count)`: the length of the chain of hash bucket `Index` of the atom table (pl-atom.c)."
function pl_atom_hashstat(ld::PL_local_data{T}, idx::term_t, n::term_t)::foreign_t where {T}
    t = acquire_atom_table(ld.atoms, ld)

    i = PL_get_long(ld, idx)
    if i === nothing || i < 0 || i >= t.buckets
        release_atom_table(ld.atoms, ld)
        return FFALSE                                       # fail
    end
    m = 0
    a = @atomic :acquire t.table[i + 1]
    while a !== nothing
        m += 1
        a = @atomic :acquire a.next
    end
    release_atom_table(ld.atoms, ld)

    return PL_unify_integer(ld, n, m) ? FTRUE : FFALSE
end

# PORT: pl-atom.c $atom_references as pl_atom_references2_va
# (PRED_IMPL("$atom_references", 2, atom_references, 0), pl-atom.c:2336-2348 at the pin)
# DIVERGES: placed after the FLI it calls (pl-atom.jl is loaded before `PL_local_data`); `PL_get_atom_ex` returns the atom's
# symbol, so its word is read from the term again (`_deref_loc`): a lookup by text would take a reference itself. The count is higher
# than swipl's where a holder's unregister is not made yet: an atom fresh from `atom_codes/2` has 0 there and at least 1 here.
"`'\$atom_references'(+Atom, -Count)`: the reference count of `Atom` (pl-atom.c)."
function pl_atom_references2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    a = PL_get_atom_ex(ld, A1)
    if a !== nothing
        _, atom, _ = _deref_loc(ld, -(A1 + 1))
        av = atomValue(ld.atoms, atom)

        refs = Int(ATOM_REF_COUNT(@atomic av.references))
        return PL_unify_integer(ld, A2, refs) ? FTRUE : FFALSE
    end

    return FFALSE
end

# PORT: pl-atom.c local_test_blob
# SYNC: 10.1.21
"The blob type of `'\$local_test_blob'/1` (pl-atom.c)."
const local_test_blob = PL_blob_t(PL_BLOB_LOCAL, "local_test")

# ORIGINAL: `static int64_t serial` of `$local_test_blob/1`, and the stand-in for the address `malloc` answers in `$local_unique_test_blob/2`.
# The number of the last test blob made (a comment: a docstring would keep a second binding to the value).
const _LOCAL_TEST_SERIAL = Threads.Atomic{Int64}(0)

# PORT: pl-atom.c $local_test_blob as pl_local_test_blob1_va
# (PRED_IMPL("$local_test_blob", 1, local_test_blob, 0))
# SYNC: 10.1.21
"`'\$local_test_blob'(-Blob)` (pl-atom.c): make a thread-local blob for testing the local sweep."
function pl_local_test_blob1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = Threads.atomic_add!(_LOCAL_TEST_SERIAL, Int64(1)) + Int64(1)    # ATOMIC_INC(&serial)
    bytes = Vector{UInt8}(reinterpret(UInt8, [n]))

    return PL_unify_blob(ld, PL__t0, bytes, length(bytes), local_test_blob) ? FTRUE : FFALSE
end

# PORT: pl-atom.c release_local_unique_test
# SYNC: 10.1.21
# DIVERGES: the object is the byte vector of the atom: Julia's GC frees it once the atom no longer holds it.
"Release the object of a `local_unique_test` blob (pl-atom.c): true."
release_local_unique_test(ld::PL_local_data, a::word)::Bool = true

# PORT: pl-atom.c write_local_unique_test
# SYNC: 10.1.21
# DIVERGES: the `%p` of the object is the atom word, as in the other blob writers (`scanLiveBlobs` selects on it).
"Write a `local_unique_test` blob as `<local_unique_test>(0x...)` (pl-atom.c)."
function write_local_unique_test(
    ld::PL_local_data, s::IOSTREAM, a::word, flags::Int
)::Bool
    return Sfputs("<local_unique_test>(0x" * string(a; base=16) * ")", s) >= 0
end

# PORT: pl-atom.c local_unique_test_blob
# SYNC: 10.1.21
"The blob type of `'\$local_unique_test_blob'/2` (pl-atom.c)."
const local_unique_test_blob = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_NOCOPY | PL_BLOB_LOCAL,
    "local_unique_test",
    release_local_unique_test,
    nothing,                                                # compare
    write_local_unique_test,
    nothing,
    nothing,
    nothing
)

# PORT: pl-atom.c $local_unique_test_blob as pl_local_unique_test_blob2_va
# (PRED_IMPL("$local_unique_test_blob", 2, local_unique_test_blob, 0))
# SYNC: 10.1.21
# DIVERGES: the object is a new byte vector, whose identity is its address (`same_name`). It starts with its number and is as long as `Units` says,
# because the hash of a blob reads its `len` bytes; upstream's object is one `int64_t`. No memory to be had is Julia's error.
"""
`'\$local_unique_test_blob'(+Units, -Blob)` (pl-atom.c): make a blob as foreign code that references external objects does. `Units` is the length
of the blob, which counts towards the `gc_margin` of its type.
"""
function pl_local_unique_test_blob2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    units = PL_get_size_ex(ld, A1)
    units === nothing && return FFALSE
    obj = zeros(UInt8, max(sizeof(Int64), units))           # malloc(sizeof(*obj))
    n = Threads.atomic_add!(_LOCAL_TEST_SERIAL, Int64(1)) + Int64(1)
    copyto!(obj, reinterpret(UInt8, [n]))

    return PL_unify_blob(ld, A2, obj, units, local_unique_test_blob) ? FTRUE : FFALSE
end

# PORT: pl-atom.c $local_atom as pl_local_atom1_va
# (PRED_IMPL("$local_atom", 1, local_atom, 0))
# SYNC: 10.1.21
"`'\$local_atom'(@Atom)` (pl-atom.c): `Atom` is a local atom."
function pl_local_atom1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    if PL_get_blob(ld, A1) !== nothing                      # PL_get_atom(A1, &a)
        _, a, _ = _deref_loc(ld, -(A1 + 1))
        if indexAtom(a) >= ld.atoms.builtin
            refs = @atomic atomValue(ld.atoms, a).references
            return ATOM_IS_LOCAL(refs) ? FTRUE : FFALSE
        end
    end

    return FFALSE
end

# PORT: pl-atom.c $local_atoms as pl_local_atoms2_va
# (PRED_IMPL("$local_atoms", 2, local_atoms, 0))
# SYNC: 10.1.21; 11.1.0 d0eb49aa2: the keys `slots`, `empty` and `empty_slots`.
"""
`'\$local_atoms'(+Key, -Value)` (pl-atom.c): the statistics of the local atoms: `live`, `collected`, `sweeps`, `chunks`, `units` (of types with a
`gc_margin`), `slots` (the slots of its chunks), `empty` (chunks without local atoms) and `empty_slots` (the slots of these) for the calling thread,
`pool`, the number of chunks in the global pool, and `highest`, the size of the atom array.
"""
function pl_local_atoms2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    s = PL_get_chars(ld, A1, CVT_ATOM | CVT_EXCEPTION)
    s === nothing && return FFALSE
    key = String(copy(s))
    al = ld.atoms_local
    v = if key == "live"
        al.live
    elseif key == "collected"
        al.collected
    elseif key == "sweeps"
        al.sweeps
    elseif key == "chunks"
        length(al.chunks)
    elseif key == "units"
        al.units
    elseif key == "slots"
        countLocalSlots(ld.atoms, ld).slots
    elseif key == "empty"
        countLocalSlots(ld.atoms, ld).empty
    elseif key == "empty_slots"
        countLocalSlots(ld.atoms, ld).empty_slots
    elseif key == "pool"
        length(ld.atoms.local_pool)
    elseif key == "highest"
        Int(@atomic ld.atoms.highest)
    else
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :local_atoms_key), A1)   # PL_domain_error("local_atoms_key", A1)
        return FFALSE
    end

    return PL_unify_integer(ld, A2, v) ? FTRUE : FFALSE
end

# PORT: pl-atom.c track_atom as pl_track_atom2_va
# (PRED_IMPL("$track_atom", 2, track_atom, 0), pl-atom.c:1108-1131 at the pin)
# DIVERGES: compiled upstream only with `O_DEBUG_ATOMGC`, a debug build: the function is here and, as in a release build,
# NOT registered. The file statics `t_tracking` and `atomLogFd` are fields of the database's atom table (`ld.atoms`). The log
# lines that read them (pl-atom.c, under the same `#ifdef`) are not written.
"""
`'\$track_atom'(+Text, +Stream)`: remember the name `Text` and the stream `Stream` for the atom reference log; with
`Stream` `[]` only forget both (pl-atom.c, `O_DEBUG_ATOMGC`). `Text` is a string or a code/char list, not an atom.
"""
function pl_track_atom2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    which, stream = PL__t0, PL__t0 + 1                      # A1, A2
    atoms = ld.atoms

    remove_string(atoms.t_tracking)
    atoms.t_tracking = nothing
    atoms.atomLogFd = nothing

    PL_get_nil(ld, stream) && return FTRUE

    s = PL_get_chars(ld, which, UInt32(CVT_LIST | CVT_STRING | CVT_EXCEPTION))
    s === nothing && return FFALSE
    fd = PL_get_stream_handle(ld, stream)
    fd === nothing && return FFALSE
    atoms.atomLogFd = fd

    PL_release_stream(ld, fd)

    atoms.t_tracking = store_string(s)

    return FTRUE
end

# PORT: pl-atom.c BeginPredDefs as PL_predicates_from_atom
# DIVERGES: the entries ported, in upstream's order; `$track_atom/2` is registered in the debug build only (O_DEBUG_ATOMGC), so it
# is left out here (CLAATOM: `$atom_references/2` ported).
"pl-atom.c's registration table (`BeginPredDefs(atom)`): the ported entries."
const PL_predicates_from_atom = (
    PL_extension(
        "blob_type_property", 2, pl_blob_type_property2_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("set_blob_type", 2, pl_set_blob_type2_va, PL_FA_VARARGS),
    PL_extension(
        "current_blob", 2, pl_current_blob2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "current_atom", 1, pl_current_atom1_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("blob", 2, pl_blob2_va, PL_FA_VARARGS),
    PL_extension("blob_released", 1, pl_blob_released1_va, PL_FA_VARARGS),
    PL_extension("\$atom_references", 2, pl_atom_references2_va, PL_FA_VARARGS),     # CLAATOM
    PL_extension("\$local_test_blob", 1, pl_local_test_blob1_va, PL_FA_VARARGS),     # SYNC: 10.1.21, with the next three
    PL_extension(
        "\$local_unique_test_blob", 2, pl_local_unique_test_blob2_va, PL_FA_VARARGS
    ),
    PL_extension("\$local_atom", 1, pl_local_atom1_va, PL_FA_VARARGS),
    PL_extension("\$local_atoms", 2, pl_local_atoms2_va, PL_FA_VARARGS),
    PL_extension("\$atom_completions", 2, pl_atom_completions2_va, PL_FA_VARARGS),
    PL_extension("\$complete_atom", 3, pl_complete_atom3_va, PL_FA_VARARGS)
)

# PORT: pl-fli.h PL_is_atomic
# DIVERGES: on the WORDS (L1e e2): an atom word or a value word (`isAtomic(w)`: neither a variable nor a
# compound).
"Whether term reference `t` holds an atomic term (pl-fli.h)."
function PL_is_atomic(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    k == DU_VALUE && return true
    k == DU_WORD && return isAtomW(w)
    return false
end

# PORT: pl-fli.h PL_is_number
# DIVERGES: on the WORDS (`valHandle(t)`, `_deref_loc`; L1d step 7b — the FLI readers the writer calls, L1e
# done early): a tagged integer, or a value-table word whose entry is a number
# (upstream's indirect).
"Whether term reference `t` holds a number (pl-fli.h)."
function PL_is_number(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_VALUE                                        # isNumber(w)
        return isTaggedIntW(w) || isNumber(_indirect_value(ld, w))
    end
    return false
end

# PORT: pl-fli.c PL_is_inf
# DIVERGES: on the WORDS (as `PL_get_atom`): the atom word is compared with `ATOM_inf`'s and
# `ATOM_infinite`'s.
"Whether term reference `t` holds the atom `inf` or `infinite` (pl-fli.c)."
function PL_is_inf(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    k, w, _ = _deref_loc(ld, -(t + 1))                      # PL_get_atom(t, &a)
    (k == DU_WORD && isAtomW(w)) || return false
    return w == _atom_word!(ld, mk_sym(T, :inf)) ||         # a == ATOM_inf
           w == _atom_word!(ld, mk_sym(T, :infinite))       # a == ATOM_infinite
end

# PORT: pl-fli.c PL_unify
# DIVERGES: no `ALLOW_GC|ALLOW_SHIFT`: the kernel's `unify_ptrs` takes no flags, as the binding store
# and the trail cannot overflow during a unification (its DIVERGES). On the CELLS since L1c
# sub-commit 4: the two slots are locations (`unify_ptrs_cells`), as upstream's `valTermRef`s.
"Unify the terms `t1` and `t2` reference (pl-fli.c `PL_unify`); does not undo on failure."
PL_unify(ld::PL_local_data{T}, t1::term_t, t2::term_t) where {T} =
    unify_ptrs_cells(ld, -(t1 + 1), -(t2 + 1))

# PORT: pl-fli.c PL_unify_output
# DIVERGES: no `ALLOW_GC|ALLOW_SHIFT`; `hasGlobalSpace(0)` is `hasStackSpace(ld, 0)`; on the CELLS as `PL_unify`
# (`_deref_loc` of both references): the simple case binds the first, bindable, to the word of the second when that is an atom or
# a compound; a value-table word (a number, a string) takes `PL_unify`'s own route, which binds it the same way.
"Unify an output argument: an unbound `t1` with the bound `t2` is a plain binding, anything else is `PL_unify` (pl-fli.c)."
function PL_unify_output(ld::PL_local_data{T}, t1::term_t, t2::term_t)::Bool where {T}
    k1, _, p1 = _deref_loc(ld, -(t1 + 1))                   # deRef(p1)
    k2, c2, _ = _deref_loc(ld, -(t2 + 1))                   # deRef(p2)
    if (k1 == DU_CELL || k1 == DU_ATTVAR) && k2 == DU_WORD &&  # canBind(*p1) && !canBind(*p2) &&
        hasStackSpace(ld, 0)                                # hasGlobalSpace(0)
        bindConst(ld, p1, c2)                               # bindConst(p1, *p2)
        return true
    else
        return unify_ptrs_cells(ld, -(t1 + 1), -(t2 + 1))   # unify_ptrs(p1, p2, ALLOW_GC|ALLOW_SHIFT)
    end
end

# PORT: pl-fli.c PL_unify_atomic
# DIVERGES: `w` is an atomic TERM (no words); "the same word" and `equalIndirect` are the standard
# order's identity of two atomic terms (`compare_primitives` in equality mode) — `1` is not `1.0`.
"Unify the term `t` references with the atomic term `w` (pl-fli.c `PL_unify_atomic`)."
function PL_unify_atomic(ld::PL_local_data{T}, t::term_t, w::T)::Bool where {T}
    k, c, q = _deref_loc(ld, -(t + 1))                      # deRef2(valHandleP(t), p) (L1e e3: the cells)
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p) (an attributed variable: AV1)
        return bindConst(ld, q, _word_of!(ld, w))           # return bindConst(p, w): the word made only here
    elseif k == DU_WORD                                     # *p == w: an atom's word, never a compound's
        return isAtomW(c) && kind(w) === SYM && c == _atom_word!(ld, w)
    elseif k == DU_VALUE                                    # *p == w || equalIndirect(w, *p)
        return compare_primitives(_value_term(ld, c), w, CMP_MODE_EQUAL) == CMP_EQUAL
    end
    return false
end

# PORT: pl-fli.c PL_unify_atom
"Unify the term `t` references with the atom `a` (pl-fli.c `PL_unify_atom`)."
PL_unify_atom(ld::PL_local_data{T}, t::term_t, a::T) where {T} = PL_unify_atomic(ld, t, a)

# PORT: pl-fli.c PL_unify_bool
# DIVERGES: on the term reference's atom (`PL_get_atom`), where upstream compares the word with the words of
# `true`/`on` and `false`/`off`: the same atoms (`atom_to_bool`).
"Unify the term `t` references with the Boolean `val`: a variable gets `true` or `false`, an atom must say `val` (`true`/`on`, `false`/`off`) (pl-fli.c)."
function PL_unify_bool(ld::PL_local_data{T}, t::term_t, val::Bool)::Bool where {T}
    if PL_is_variable(ld, t)                                # canBind(*p): bindConst(p, val ? ATOM_true : ATOM_false)
        return PL_unify_atom(ld, t, mk_sym(T, val ? Symbol("true") : Symbol("false")))
    end
    a = PL_get_atom(ld, t)
    a === nothing && return false
    return atom_to_bool(ld, a) === val                      # w == ATOM_true || w == ATOM_on (or false/off)
end

# PORT: pl-fli.c PL_unify_float
# DIVERGES: on the WORDS (`valHandleP(t)`, `_deref_loc`); a NaN is stored as the canonical one, as `PL_put_float` stores it. A bound float
# is compared by C's `==`: `-0.0` unifies with `0.0`, a NaN with nothing.
"Unify the term `t` references with the float `f` (pl-fli.c)."
function PL_unify_float(ld::PL_local_data{T}, t::term_t, f::Float64)::Bool where {T}
    k, w, p = _deref_loc(ld, -(t + 1))                      # p = valHandleP(t); deRef(p)
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p)
        isnan(f) && (f = PL_nan())
        return bindConst(ld, p, _word_of!(ld, mk_gnd(T, f)))    # put_double(&w, f); return bindConst(p, w)
    end
    (k == DU_VALUE && !isTaggedIntW(w)) || return false
    v = _indirect_value(ld, w)
    return isFloat(v) && float_value(v) == f                # isFloat(*p) && valFloat(*p) == f
end

# PORT: pl-fli.c PL_unify_integer
# (upstream: `unify_int64_ex(t, i, false)` — on the cells since L1d step 7a; L1e e3 drops the term detour)
"Unify the term `t` references with the integer `i` (pl-fli.c `PL_unify_integer`)."
PL_unify_integer(ld::PL_local_data{T}, t::term_t, i::Int) where {T} =
    unify_int64_ex(ld, t, i, false)

# PORT: pl-fli.c unify_int64_ex
# DIVERGES: on the WORDS (`valHandleP(t)`, `_deref_loc`, L1d step 7a): an integer past the tagged range
# (or in a term type holding no `Int64`) is a value-table word (`put_int64`: upstream's indirect).
"Unify the term `t` references with the integer `i`; with `ex`, a non-integer is a type error (pl-fli.c)."
function unify_int64_ex(ld::PL_local_data{T}, t::term_t, i::Int, ex::Bool)::Bool where {T}
    k, w, p = _deref_loc(ld, -(t + 1))
    if k == DU_CELL || k == DU_ATTVAR                       # canBind(*p) (AV1b)
        if PLMINTAGGEDINT <= i <= PLMAXTAGGEDINT && _holds_payload(T, Int64)
            return bindConst(ld, p, consInt(i))             # valInt(w) == i: return bindConst(p, w)
        else
            return bindConst(ld, p, _gnd_word!(ld, mk_gnd(T, i)))   # put_int64(&w, i); return bindConst(p, w)
        end
    elseif k == DU_VALUE
        isTaggedIntW(w) && return valInt(w) == i            # w == *p && valInt(w) == i
        v = _indirect_value(ld, w)
        (isInteger(v) && integer_is_int64(v)) && return int64_value(v) == i   # get_int64
        isInteger(v) && return false
    end
    ex && return PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)   # !isInteger(*p)
    return false
end

# PORT: pl-fli.c PL_unify_int64
"Unify the term `t` references with the integer `i` (pl-fli.c `PL_unify_int64`)."
PL_unify_int64(ld::PL_local_data{T}, t::term_t, i::Int) where {T} =
    unify_int64_ex(ld, t, i, false)

# PORT: pl-fli.c PL_unify_int64_ex
"Unify the term `t` references with the integer `i`; a term that is no integer is a type error (pl-fli.c)."
PL_unify_int64_ex(ld::PL_local_data{T}, t::term_t, i::Int) where {T} =
    unify_int64_ex(ld, t, i, true)

# PORT: pl-fli.c PL_unify_pointer
# (pl-fli.c af9e2e7e:3940-3955)
# DIVERGES: as `PL_put_pointer`: the pointer is an integer, `pointerToInt` the identity.
"Unify the term `t` references with the pointer integer of `ptr`; `representation_error(address)` for one that does not fit the tagged word (pl-fli.c)."
function PL_unify_pointer(ld::PL_local_data{T}, t::term_t, ptr::Int)::Bool where {T}
    pw = consPtrInt(ptr)
    if valInt(pw) != ptr
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :address))   # return PL_representation_error("address")
        return false
    end
    k, w, p = _deref_loc(ld, -(t + 1))                      # PL_unify_atomic(t, w)
    (k == DU_CELL || k == DU_ATTVAR) && return bindConst(ld, p, pw)
    return w == pw
end

# PORT: pl-fli.c PL_unify_uint64
# DIVERGES: `i` is a `UInt64`; a value past `Int64` is the big integer `put_uint64` makes (`PL_unify_atomic` of the term),
# and one compared with is read through `PL_get_number` (an `mpz` by `mpz_to_uint64`).
"Unify the term `t` references with the unsigned integer `i` (pl-fli.c)."
function PL_unify_uint64(ld::PL_local_data{T}, t::term_t, i::UInt64)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    if (i % Int64) >= 0                                     # (int64_t)i >= 0
        return unify_int64_ex(ld, t, i % Int64, true)
    elseif PL_is_variable(ld, t)
        return PL_unify_atomic(ld, t, put_uint64(T, i))     # put_uint64(&w, i); PL_unify_atomic(t, w)
    else
        n = number()
        if PL_get_number(ld, t, n)
            if n.type == V_INTEGER
                return false                                # we have a too big integer
            elseif n.type == V_MPZ
                st, v = mpz_to_uint64(n.mpz)
                st == 0 && return v == i
            end
        end
        return false
    end
end

# PORT: pl-fli.c get_float
# DIVERGES: returns the value, or `nothing`, where upstream writes it through `f` and returns a Bool; the
# number is read into a `number` (`PL_get_number`), not from the word.
"""
The float term reference `t` holds — a float, or a rational (an integer included) promoted to one — or
`nothing`; with `ex`, a term that is neither raises `type_error(float, T)` first, and a rational too big for a
float keeps its `float_overflow` (pl-fli.c).
"""
function get_float(
    ld::PL_local_data{T}, t::term_t, ex::Bool
)::Union{Nothing, Float64} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    n = number()
    if PL_get_number(ld, t, n)
        n.type === V_FLOAT && return n.f                    # isFloat(w)
        if promoteToFloatNumber(ld, n)                      # isRational(w): promoteToFloatNumber(&n)
            return n.f
        end
        ex || PL_clear_exception(ld)
        return nothing
    end
    ex && PL_type_error(ld, "float", t)
    return nothing
end

# PORT: pl-fli.c PL_get_float
# DIVERGES: returns the value, or `nothing` (see `get_float`).
"The float term reference `t` holds (a rational is promoted), or `nothing` (pl-fli.c)."
PL_get_float(ld::PL_local_data{T}, t::term_t) where {T} = get_float(ld, t, false)

# PORT: pl-fli.c PL_get_float_ex
# DIVERGES: returns the value, or `nothing` after raising (see `get_float`).
"The float term reference `t` holds (a rational is promoted), or `nothing` after raising `type_error(float, T)` (pl-fli.c)."
PL_get_float_ex(ld::PL_local_data{T}, t::term_t) where {T} = get_float(ld, t, true)

# PORT: pl-fli.h PL_put_intptr
# DIVERGES: `PL_put_int64`'s work, inline: the reference holds the integer — its word since L1e e1 (a tagged
# integer, or a value-table word under `_slot_store!`'s older-slot rule).
"Make term reference `t` hold the integer `i` (pl-fli.h `PL_put_intptr`)."
function PL_put_intptr(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}
    setSlotValue!(ld, t + 1, mk_gnd(T, i))
    return true
end

# PORT: pl-fli.c PL_compare
# SYNC: 11.1.0 f9f5f6231
"The standard order of the terms `t1` and `t2` reference: -1, 0, 1 or `CMP_ERROR` (pl-fli.c `PL_compare`)."
function PL_compare(ld::PL_local_data{T}, t1::term_t, t2::term_t)::Int where {T}
    return compareStandard_cells(ld, -(t1 + 1), -(t2 + 1), false)    # on the cells (L1d step 1)
end

# PORT: pl-fli.c PL_clear_exception
"Drop the pending exception, if any (pl-fli.c `PL_clear_exception`)."
function PL_clear_exception(ld::PL_local_data{T})::Nothing where {T}
    if ld.exception_term != 0
        resumeAfterException(ld, true, ld.outofstack)
        ld.outofstack = nothing                     # LD->outofstack = NULL
    end
    return nothing
end

# PORT: pl-fli.c PL_clear_foreign_exception
# DIVERGES: `Serror` is the engine's `user_error`; an engine that has none (no streams yet) prints nothing. The `O_DEBUG` backtrace is a
# build option.
"A foreign predicate succeeded with an exception pending: say so on `user_error` and drop it (pl-fli.c)."
@noinline function PL_clear_foreign_exception(
    ld::PL_local_data{T}, fr::Int
)::Nothing where {T}
    gd = _query_gd(ld)
    ex = PL_exception(ld, 0)                                # term_t ex = PL_exception(0)
    serror = Serror(ld)
    def = ld.frames[fr].predicate

    if serror !== nothing && def !== nothing
        tid = PL_thread_self(ld)
        alias = PL_get_thread_alias(ld, tid)
        chars = alias === nothing ? nothing : PL_atom_wchars(ld, alias)
        name = chars === nothing ? Int32[] : Int32[c % Int32 for c in chars[2]]

        SdprintfX(
            serror, "Thread %d (%Ws): foreign predicate %s did not clear exception:\n\t",
            tid, name, _autoload_predicate_name(gd, def)    # predicateName(fr->predicate)
        )
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            PL_write_term(gd, ld, serror, ex, 1200, PL_WRT_NEWLINE)
            PL_close_foreign_frame(ld, fid)
        end
    end

    PL_clear_exception(ld)
    return nothing
end

# ── the return of a non-deterministic foreign predicate (pl-fli.c, pl-builtin.h; NF1) ──────────────
# PORT: pl-fli.c _PL_retry as PL_retry
# DIVERGES: returns the value (upstream's macro `PL_retry(n)` is `return _PL_retry(n)`).
"Succeed, to be called again with `FRG_REDO` and context `v` (pl-fli.c; `ForeignRedoInt`)."
PL_retry(v::Int)::foreign_t = (reinterpret(UInt, v) << FRG_REDO_BITS) | REDO_INT

# PORT: pl-fli.c _PL_retry_address as PL_retry_address
# DIVERGES: `i` is the index of a state in its built-in's pool (`foreign_state_pool`), where upstream's
# is an address — encoded the same way (`ForeignRedoPtr`); an index is never 0, as an address is not.
"Succeed, to be called again with `FRG_REDO` and the state at pool index `i` (pl-fli.c)."
function PL_retry_address(i::Int)::foreign_t
    @assert i >= 1 "PL_retry_address: no state"
    return UInt(i) << FRG_REDO_BITS             # ForeignRedoPtr(v): (uintptr_t)v|REDO_PTR
end

# PORT: pl-fli.c _PL_yield_address as PL_yield_address
# DIVERGES: `i` is the index of a state in its built-in's pool, as `PL_retry_address`'s: an index has no alignment, so
# upstream's `PL_fatal_error("PL_yield_address(%p): bad alignment")` for `v & FRG_REDO_MASK` is the same `@assert i >= 1` as
# its sibling's. The word carries `YIELD_PTR` (upstream's `ForeignYieldPtr`); the VM does not resume a yield (`YIELD_PTR`,
# decision 1: pl-wam.jl asserts on it), so a built-in returning this word is refused where the run loop reads it.
"Yield, to be resumed with `FRG_RESUME` and the state at pool index `i` (pl-fli.c); the word of a yield."
function PL_yield_address(i::Int)::foreign_t
    @assert i >= 1 "PL_yield_address: no state"
    return (UInt(i) << FRG_REDO_BITS) | YIELD_PTR       # ForeignYieldPtr(v): (uintptr_t)v|YIELD_PTR
end

# PORT: pl-fli.c PL_foreign_control
"How a non-deterministic foreign predicate is called: `FRG_FIRST_CALL`, `FRG_REDO` or `FRG_CUTTED` (pl-fli.c)."
PL_foreign_control(h::control_t)::Int = h.control

# PORT: pl-fli.c PL_foreign_context
"The integer a `PL_retry` gave (pl-fli.c; `ForeignContextInt`)."
PL_foreign_context(h::control_t)::Int = reinterpret(Int, h.context)

# PORT: pl-fli.c PL_foreign_context_address
# DIVERGES: the pool index a `PL_retry_address` gave, where upstream's is the address.
"The state index a `PL_retry_address` gave (pl-fli.c; `ForeignContextPtr`)."
PL_foreign_context_address(h::control_t)::Int = Int(h.context >> FRG_REDO_BITS)

# PORT: pl-fli.c PL_foreign_context_predicate
# DIVERGES: the database is an argument (`gd.modules[def.module_]`, as `GET_LD` reaches it); returns the procedure,
# or `nothing` where upstream's `isCurrentProcedure` returns NULL. A control record with no predicate set
# (`predicate === nothing`) is a TypeError, where upstream dereferences NULL.
"The procedure of the foreign predicate `h` is the control argument of (pl-fli.c)."
function PL_foreign_context_predicate(
    gd::PL_global_data{T}, h::control_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    def = h.predicate::definition{T}                        # Definition def = h->predicate
    return isCurrentProcedure(def.functor_name, def.arity, gd.modules[def.module_])
end

# ── dispatching: is there input on a stream (pl-fli.c; FLI2) ──────────────────────────────────────
# ORIGINAL: `struct pollfd` (poll.h) and its Linux event bits, as `poll(2)` takes them.
"The C `struct pollfd` of Linux: the descriptor, the events asked for and the events returned."
struct _PollFd
    fd::Cint
    events::Cshort
    revents::Cshort
end
const _POLLIN = Cshort(0x0001)
const _POLLERR = Cshort(0x0008)
const _POLLHUP = Cshort(0x0010)

# ORIGINAL: the `HAVE_POLL` body of `input_on_stream` on a descriptor number, so that it can be tried on a pipe: ask
# poll(2) about `fd` for `POLLIN` with timeout 0 and report that its count is not 0. As upstream, an error (-1) and a
# POLLHUP (peer closed) or a closed descriptor (an event in `revents`) count as "input"; a negative `fd` is skipped by poll(2): 0.
"Whether poll(2) reports an event for the descriptor `fd`, asking for input and waiting no time."
function _poll_input_ready(fd::Int)::Bool
    fds = Ref(_PollFd(fd % Cint, _POLLIN, Cshort(0)))
    return ccall(:poll, Cint, (Ref{_PollFd}, Culong, Cint), fds, 1, 0) != 0     # poll(fds, 1, 0) != 0
end

# PORT: pl-fli.c input_on_stream
# DIVERGES: the local data is an argument; the three standard streams hold no descriptor of their own (FILENO1): where `Sfileno` has
# none, theirs is `_std_fileno`'s, 0, 1 or 2. A stream with no descriptor is -1, as upstream, which poll(2) skips (no event: false).
# Of the bodies of a Unix build only the `HAVE_POLL` one is ported (the `select` body is its `#else`).
"Whether the input stream `in` has input to read now, or its descriptor reports an event (pl-fli.c)."
function input_on_stream(ld::PL_local_data, in::IOSTREAM)::Bool
    @static Sys.iswindows() && return win_input_ready(in)
    fd = Sfileno(in)                                    # int fd = Sfileno(in)
    fd < 0 && (fd = _std_fileno(ld, in))
    return _poll_input_ready(fd)
end

# ORIGINAL (NF1, design D3): upstream's `allocForeignState`/`freeForeignState` on a typed pool.
"A state record of `pool` for a new enumeration: its index (≥ 1); the record keeps its old values."
function alloc_foreign_state!(pool::foreign_state_pool{S})::Int where {S}
    pool.live += 1
    if !isdefined(pool, :states)                        # the pool's first state
        pool.free = Int[]
        pool.states = S[]
    end
    isempty(pool.free) || return pop!(pool.free)
    push!(pool.states, S())
    return length(pool.states)
end

"Give the state at index `i` back to `pool`."
function free_foreign_state!(pool::foreign_state_pool, i::Int)::Nothing
    @assert pool.live > 0 && i ∉ pool.free "free_foreign_state!: index $i is not live"
    push!(pool.free, i)
    pool.live -= 1
    return nothing
end

# ORIGINAL (S13ORDER2): `freeTableEnum(e)` for the walk at index `c` of `ld.table_enums`.
"End the table walk `c` and give its record back."
function _free_table_walk(ld::PL_local_data, c::Int)::Nothing
    s = ld.table_enums.states[c]
    freeTableEnum(s.e)
    s.e = nothing
    free_foreign_state!(ld.table_enums, c)
    return nothing
end

# ORIGINAL (NF1; audit D-0136 Q8): tests only, not exported — a leaked state (a missing
# `FRG_CUTTED`, an exception after a redo) shows as a count that does not return to 0.
"How many states of the non-deterministic built-ins are live in `ld` (a white-box count)."
live_states(ld::PL_local_data)::Int =
    ld.between_states.live + ld.retract_contexts.live + ld.clause_contexts.live +
    ld.op_enums.live +
    ld.prolog_flag_enums.live + ld.module_enums.live + ld.gvar_enums.live +
    ld.table_enums.live +
    ld.queue_enums.live +
    ld.recorded_states.live + ld.cur_pred_enums.live + ld.cur_enums.live +
    ld.uniname_iters.live +
    ld.trie_gens.live + ld.transaction_enums.live +
    ld.coverage.states.live

# ── the recorded database's C interface (pl-fli.c; F1a) ─────────────────────────────────────────
# PORT: pl-fli.c PL_record
"Record the term `t` references, so that it survives backtracking and the stacks (pl-fli.c)."
function PL_record(ld::PL_local_data{T}, t::term_t) where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return compileTermToHeap(ld, t, R_DUPLICATE)
end

# PORT: pl-fli.c PL_recorded
"Make term reference `t` hold the term of record `r`, its variables fresh; false, the overflow raised, when it does not fit (pl-fli.c)."
function PL_recorded(ld::PL_local_data{T}, r::record{T}, t::term_t) where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return copyRecordToGlobal(ld, t, r, ALLOW_GC)   # G1-GC safe point: copyRecordToGlobal
end

# PORT: pl-fli.c PL_erase
# DIVERGES: `db` is the local data, or the database where there is none (`freeRecord`, src/pl-rec.jl).
"Erase the record `r` (pl-fli.c): this holder's references on its atoms are given back."
function PL_erase(
    db::Union{PL_local_data{T}, PL_global_data{T}}, r::record{T}
)::Nothing where {T}
    freeRecord(db, r)
    return nothing
end

# PORT: pl-fli.c PL_duplicate_record
# DIVERGES: the record itself, as upstream returns it with its reference count raised: a record is immutable here, so the
# second holder takes its own references on the atoms and its `PL_erase` gives them back.
"A second reference to the record `r` (pl-fli.c); `nothing` for a record not made with `R_DUPLICATE`."
function PL_duplicate_record(
    db::Union{PL_local_data{T}, PL_global_data{T}}, r::record{T}
)::Union{Nothing, record{T}} where {T}
    (r.flags & R_DUPLICATE) != 0 || return nothing          # else return NULL
    _register_record_atoms!(db, r)                          # r->references++
    return r
end

# PORT: pl-fli.c PL_module_name
# DIVERGES: returns the module's name symbol (`atom`; upstream's `atom_t` is the word `m->name`).
"The name of module `m` as an atom (pl-fli.c)."
PL_module_name(m::module_t{T}) where {T} = m.atom

# PORT: pl-fli.c PL_qualify
# DIVERGES: the database and local data are arguments; the module is an index into `gd`'s table
# (`PL_strip_module`'s).
"Put `Module:Plain` into `qualified`: the term in `raw` stripped of its qualifiers and the module they name, or the context module, `user` (pl-fli.c)."
function PL_qualify(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, qualified::term_t
)::Bool where {T}
    valid_term_t(ld, raw)                               # valid_term_t(raw)
    valid_term_t(ld, qualified)                         # valid_term_t(qualified)
    mname = PL_new_term_ref(ld)
    mname == 0 && return false                          # !(mname = PL_new_term_ref())
    ok, m = PL_strip_module(gd, ld, raw, 0, qualified)
    ok || return false

    PL_put_atom(ld, mname, gd.modules[m].atom)          # setHandle(mname, m->name)

    colon2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2)
    return PL_cons_functor(ld, qualified, colon2, mname, qualified)   # FUNCTOR_colon2
end

# PORT: pl-fli.c PL_call_predicate
# DIVERGES: the database and local data are arguments, the context module a module or `nothing`
# (NULL).
"""
    PL_call_predicate(gd, ld, ctx, flags, pred, h0) -> Bool

Call procedure `pred` once on the term references `h0, h0+1, …` in a query of its own with `flags`,
keeping the bindings of its answer (pl-fli.c). False when it fails or raises.
"""
function PL_call_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ctx::Union{Nothing, module_t{T}},
    flags::UInt32, pred::Procedure{T}, h0::term_t
)::Bool where {T}
    arity = pred.definition.arity                       # size_t arity = pred->definition->functor->arity
    if arity > 0
        valid_term_t(ld, h0)                            # valid_term_t(h0)
        arity > 1 && valid_term_t(ld, h0 + arity - 1)   # valid_term_t(h0+arity-1)
    end

    qid = PL_open_query(gd, ld, ctx, flags, pred, h0)
    if qid != 0
        r1 = PL_next_solution(gd, ld, qid)
        r2 = PL_cut_query(ld, qid)

        rval = r1 != 0 && r2 != 0               # do not inline; we *must* execute PL_cut_query()
    else
        rval = false
    end

    return rval
end

# PORT: pl-fli.c PL_open_resource
# DIVERGES: the database and local data are arguments; the module is a module or `nothing` (NULL: `user`); returns the
# stream or `nothing` where upstream returns NULL, `errno` set to `ENOENT` as upstream; `rc_class` is unused,
# as upstream's `(void)rc_class`; `_PL_predicate`'s cached procedure pointer (`GD->procedures.c_open_resource3`) is a
# `lookupProcedure` each call. Needs `$rc:c_open_resource/3` of a BOOTED database
# (boot/rc.pl): without one the procedure is undefined and the call raises. THREAD/MEMORY: none — the foreign frame is
# discarded before returning, the stream is the engine's; a collection moves only the words the frame holds.
"Open the resource `name` of `mode` by `\$rc:c_open_resource/3`, as a stream, or `nothing` (pl-fli.c)."
function PL_open_resource(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::Union{Nothing, module_t{T}},
    name::String, rc_class::String, mode::String
)::Union{Nothing, IOSTREAM} where {T}
    m === nothing && (m = MODULE_user(gd))                  # if ( !m ) m = MODULE_user;
    pred = lookupProcedure(                                 # _PL_predicate("c_open_resource", 3, "$rc", …)
        mk_sym(T, :c_open_resource), 3, lookupModule(gd, mk_sym(T, Symbol("\$rc")))
    )

    fid = PL_open_foreign_frame(ld)
    if fid == 0
        Libc.errno(ENOENT)                                  # errno = ENOENT
        return nothing                                      # return s
    end
    t0 = PL_new_term_refs(ld, 3)
    PL_put_atom_chars(ld, t0, codeunits(name))              # PL_put_atom_chars(t0+0, name)
    PL_put_atom_chars(ld, t0 + 1, codeunits(mode))          # PL_put_atom_chars(t0+1, mode)

    s = nothing
    if PL_call_predicate(gd, ld, m, PL_Q_CATCH_EXCEPTION, pred, t0)
        s = PL_get_stream_handle(ld, t0 + 2)                # PL_get_stream_handle(t0+2, &s)
    end
    s === nothing && Libc.errno(ENOENT)                     # either failed: errno = ENOENT

    PL_discard_foreign_frame(ld, fid)
    return s
end

# PORT: pl-fli.c resolveModule
# SYNC: 11.1.0 77c3148da
# DIVERGES: the database and local data are arguments; the module named is created by `lookupModule` (upstream
# `PL_new_module(PL_new_atom(module))`, the same table); `initModules()` before `PL_initialise()` has no case (the database
# exists); `HAS_LD` is always true. Returns the module table's record.
"The module named `module_` (created if new), or with `nothing` the context module of the running frame, else `user` (pl-fli.c)."
function resolveModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::Union{Nothing, String}
)::module_t{T} where {T}
    module_ === nothing || return lookupModule(gd, mk_sym(T, Symbol(module_)))
    return pinnedContextModule(gd, ld, ld.environment_frame)
end

# PORT: pl-fli.c PL_new_nil_ref
# DIVERGES: the local data is an argument; the "No foreign environment" check is `_check_foreign_environment`'s. THREAD/MEMORY:
# a term reference is a position of the engine's own local stack; a collection moves the cell it holds, not the position.
"A new term reference holding `[]` (SICStus compatibility), or 0 (pl-fli.c)."
function PL_new_nil_ref(ld::PL_local_data{T})::Int where {T}
    _check_foreign_environment(ld, "PL_new_term_ref") || return 0   # if ( fli_context <= environment_frame ) fatalError()

    t = PL_new_term_ref(ld)
    if t != 0
        ld.slots[t + 1] = ld.atom_nil_w                     # setHandle(t, ATOM_nil)
    end
    return t
end

# PORT: pl-fli.c in_foreign_frame
# DIVERGES: the local data is an argument; a frame is an index into `ld.fliframes` and a position `p` is a slot position
# (the body of a frame spans `base + SIZEOF_FLIFRAME` for `size` positions); returns the frame's index, 0 for NULL.
"The foreign frame whose term references hold position `p`, or 0 (pl-fli.c)."
function in_foreign_frame(ld::PL_local_data{T}, p::Int)::Int where {T}
    fr = ld.fli_context
    while fr != 0                                           # for(fr = fli_context; fr; fr = fr->parent)
        f = ld.fliframes[fr]
        p0 = f.base + SIZEOF_FLIFRAME                       # (Word)(fr+1)
        p >= p0 && p < p0 + f.size && return fr
        f.base < p && break                                 # if ( (Word)fr < p ) break
        fr = f.parent
    end
    return 0
end

# PORT: pl-fli.c PL_free_term_ref
# DIVERGES: the local data is an argument; `(size_t)-1` of `no_free_before` is `-1` (greater than every index); the freed
# slot holds the built-in atom word `ATOM_term_t_free`; the API stub's
# `valid_user_term_t` is in `PL_free_term_ref_api`; a reference in no foreign frame is an assertion here (upstream dereferences NULL). THREAD/MEMORY: the
# reference is a position of the engine's own local stack; a collection leaves a freed slot alone (an atom word).
"Free term reference `ref`: the last one gives its position back, another is marked free (pl-fli.c)."
function PL_free_term_ref(ld::PL_local_data{T}, ref::Int)::Nothing where {T}
    p = ref                                                 # valTermRef(ref)
    if p + 1 == ld.lTop
        lowerLTop!(ld, p)                                   # lTop = (LocalFrame)p
        ld.fliframes[ld.fli_context].size -= 1              # fr->size--
    else
        fr = in_foreign_frame(ld, p)
        @assert fr != 0 "PL_free_term_ref: invalid term reference $ref (not in any foreign frame)"
        f = ld.fliframes[fr]
        i = p - (f.base + SIZEOF_FLIFRAME)
        if f.no_free_before < 0 || i < f.no_free_before     # i < fr->no_free_before, (size_t)-1 being the maximum
            f.no_free_before = i
        end
        ld.slots[p + 1] = word(builtin_atom("term_t_free")) # *p = ATOM_term_t_free
    end
    return nothing
end

# PORT: pl-fli.c PL_call
# DIVERGES: the database and local data are arguments; the module is an index into `gd`'s table (0 for
# NULL: the context module, as `callProlog`).
"Call the goal in term reference `t` once in module `m` (an index; 0 the context module), keeping its bindings and leaving an exception pending (pl-fli.c)."
function PL_call(gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, m::Int) where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return callProlog(gd, ld, m, t, PL_Q_PASS_EXCEPTION, nothing)
end

# PORT: pl-fli.c PL_warningX
# DIVERGES: the database and local data are arguments; the text arrives formatted (the caller builds the String; upstream
# takes a format and its arguments), as `vwarning`'s (src/pl-init.jl).
"Report `message` as `vwarning` does and return false (pl-fli.c)."
function PL_warningX(
    gd::PL_global_data{T}, ld::PL_local_data{T}, message::String
)::Bool where {T}
    vwarning(gd, ld, message)                               # vwarning(fm, args)
    return false
end

# PORT: pl-fli.c PL_warning
# DIVERGES: as `PL_warningX`: the database and local data are arguments, the text arrives formatted.
"Report `message` as `vwarning` does and return false (pl-fli.c)."
function PL_warning(
    gd::PL_global_data{T}, ld::PL_local_data{T}, message::String
)::Bool where {T}
    vwarning(gd, ld, message)                               # vwarning(fm, args)
    return false
end

# PORT: pl-fli.c PL_print_message
# DIVERGES: the variadic list is the tuple `args`, as `PL_unify_termv`'s; a message a term reference holds already is that reference
# (upstream's `PL_TERM, msg`).
"Print the message the tagged `args` describe, or the term reference `args` holds, of severity `severity`, by print_message/2 (pl-fli.c)."
function PL_print_message(
    ld::PL_local_data{T}, severity::T, args::A
)::Bool where {T, A <: Union{term_t, Tuple}}
    # (inference barrier, docs/architecture.md "The recursive group")
    return Base.invokelatest(
        printMessagev, ld, _sym_of_text(sym_text(severity)), args
    )::Bool
end

# PORT: pl-fli.c compareUCSAtom
# DIVERGES: the local data is an argument (the slot's form). The code units are code points (`pl_wchar_t` is 4 bytes on Linux:
# upstream's `get_wchar` is a plain read there); the tie is by the length in bytes, as upstream.
"Standard order of two wide-character atoms: by code points, then by length (pl-fli.c)."
function compareUCSAtom(ld::PL_local_data, h1::word, h2::word)::Int
    a1 = atomValue(ld.atoms, h1)
    a2 = atomValue(ld.atoms, h2)
    s1 = reinterpret(UInt32, view(a1.name, 1:(a1.length)))
    s2 = reinterpret(UInt32, view(a2.name, 1:(a2.length)))
    for i in 1:min(length(s1), length(s2))
        c1, c2 = s1[i], s2[i]
        c1 != c2 && return c1 < c2 ? CMP_LESS : CMP_GREATER     # SCALAR_TO_CMP(c1, c2)
    end
    return _sign(a1.length - a2.length)                         # SCALAR_TO_CMP(a1->length, a2->length)
end

# PORT: pl-fli.c saveUCSAtom
# (pl-fli.c:950-960)
# DIVERGES: `ld` is an argument (`atomValue`'s atom table); the text of the atom is its bytes read as 32-bit code points (`lookupUCSAtom`
# stores them as `reinterpret(UInt8, ...)`).
"Write the wide text of the `ucs_atom` word `w` to `fd`, as `qlfPutStringW` (pl-fli.c)."
function saveUCSAtom(ld::PL_local_data{T}, w::UInt64, fd::IOSTREAM)::Bool where {T}
    a = atomValue(ld.atoms, w)
    len = a.length ÷ sizeof(UInt32)                 # a->length/sizeof(pl_wchar_t)
    s = reinterpret(UInt32, a.name[1:(len * sizeof(UInt32))])

    qlfPutStringW(s, UInt(len), fd)
    return true
end

# PORT: pl-fli.c loadUCSAtom
# (pl-fli.c:962-975)
# DIVERGES: `ld` is an argument (the atom table); the buffer is the vector `qlfGetStringW` returns.
"Read the wide text `saveUCSAtom` wrote from `fd` and make its `ucs_atom` (pl-fli.c)."
function loadUCSAtom(ld::PL_local_data, fd::IOSTREAM)::word
    s = qlfGetStringW(ld, fd)                               # qlfGetStringW(fd, (Buffer)&buf)
    return lookupUCSAtom(ld.atoms, s, length(s), ld)
end

# PORT: pl-fli.c ucs_atom
# DIVERGES: the `compare`, `save` and `load` hooks are installed. Upstream's `write_ex` slot (`blob_write_usc_atom`) has no
# field here: the writer calls `writeUCSAtom` (pl-write.jl).
"The blob type of a wide-character text atom (pl-fli.c): unique, text, `pl_wchar_t` code points."
const ucs_atom = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_TEXT | PL_BLOB_WCHAR,
    "ucs_text",
    nothing,
    compareUCSAtom,
    nothing,
    nothing,
    saveUCSAtom,
    loadUCSAtom
)

# PORT: pl-fli.c lookupUCSAtom
# DIVERGES: the table is an argument (`GD->atoms`). The key is upstream's: the code points as
# `pl_wchar_t` — 4 bytes each on Linux, in the machine's byte order — and the length in BYTES
# (`len * sizeof(pl_wchar_t)`). `ld` is the engine, for `lookupBlob`.
"The wide text atom of the first `len` code points of `s` (pl-fli.c), created if new."
function lookupUCSAtom(
    atoms::atoms_t, s::AbstractVector{UInt32}, len::Int=length(s), ld::L=nothing
)::UInt64 where {L}
    bytes = Vector{UInt8}(reinterpret(UInt8, Vector{UInt32}(view(s, 1:len))))
    return first(lookupBlob(atoms, bytes, len * sizeof(UInt32), ucs_atom, nothing, ld))
end

# PORT: pl-fli.c lookupLocalUCSAtom
# SYNC: 10.1.21
# DIVERGES: as `lookupUCSAtom`. See `textToLocalAtom` for its callers.
"As `lookupUCSAtom`, creating a local atom of the engine `ld` (pl-fli.c). See `lookupLocalAtom`."
function lookupLocalUCSAtom(
    atoms::atoms_t, s::AbstractVector{UInt32}, len::Int, ld::L
)::UInt64 where {L}
    bytes = Vector{UInt8}(reinterpret(UInt8, Vector{UInt32}(view(s, 1:len))))
    return first(
        lookupBlobEx(atoms, bytes, len * sizeof(UInt32), ucs_atom, nothing, ld, true)
    )
end

# PORT: pl-fli.c initUCSAtoms
# DIVERGES: the table is an argument (`GD->atoms`); upstream's caller is `initForeign`, below.
"Register the blob type of the wide-character text atoms in the atom table `atoms` (pl-fli.c)."
function initUCSAtoms(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, ucs_atom)                  # PL_register_blob_type(&ucs_atom)
    return nothing
end

# PORT: pl-fli.c isUCSAtom
"Whether the atom record `a` is a wide-character text atom (pl-fli.c)."
isUCSAtom(a::atom)::Bool = a.type === ucs_atom

# PORT: pl-fli.c get_atom_text
# DIVERGES: the atom is its word in the table `atoms`; returns the text, or `nothing` where upstream returns false
# (`get_atom_ptr_text`'s).
"The canonical text of the atom with word `w` in `atoms`, or `nothing` for a non-text atom (pl-fli.c)."
get_atom_text(atoms::atoms_t, w::word)::Union{Nothing, PL_chars_t} =
    get_atom_ptr_text(atomValue(atoms, w))                  # Atom a = atomValue(atom)

# PORT: pl-fli.c compareUCSAtom
# DIVERGES: the atoms are their words in the table `atoms`; the code points are the `UInt32`s of the names (`get_wchar` is a
# plain dereference where `wchar_t` is 32-bit, as here); the length compared at the end is in bytes, as upstream's
# `a->length`.
"The order, -1, 0 or 1, of two wide text atoms: their code points, then their lengths (pl-fli.c)."
function compareUCSAtom(atoms::atoms_t, h1::word, h2::word)::Int
    a1 = atomValue(atoms, h1)
    a2 = atomValue(atoms, h2)
    s1 = reinterpret(UInt32, a1.name[1:(a1.length)])
    s2 = reinterpret(UInt32, a2.name[1:(a2.length)])
    for i in 1:min(length(s1), length(s2))
        c1 = s1[i]
        c2 = s2[i]
        c1 != c2 && return Int(c1 > c2) - Int(c1 < c2)      # SCALAR_TO_CMP(c1, c2)
    end
    return Int(a1.length > a2.length) - Int(a1.length < a2.length)   # SCALAR_TO_CMP(a1->length, a2->length)
end

# PORT: pl-fli.c PL_utf8_strlen
# DIVERGES: the bytes are a vector, indexed from 1 (`utf8_strlen(b, 1, len)`).
"The number of characters in the first `len` UTF-8 bytes of `s` (pl-fli.c)."
PL_utf8_strlen(s::AbstractVector{UInt8}, len::Int)::Int = utf8_strlen(s, 1, len)

# PORT: pl-fli.c _PL_utf8_code_point
# SYNC: 11.1.0 f9f297f26
# DIVERGES: the bytes are a vector and `i`, `e` are indices into it (`e` 0 for upstream's NULL), as in `_PL__utf8_code_point`, whose answer this
# is: `(n, next, cp)` where upstream moves `*in` and writes `*cp`. The inline form of SWI-Prolog.h (`PL_utf8_code_point`, ASCII decoded in
# the header) is C for foreign code; the function decodes ASCII too.
"Decode the UTF-8 sequence at index `i` of `b`, not reading at or beyond index `e`, as Prolog does (pl-fli.c)."
_PL_utf8_code_point(b::AbstractVector{UInt8}, i::Int, e::Int)::Tuple{Int, Int, Int} =
    _PL__utf8_code_point(b, i, e)

# PORT: pl-fli.c _PL_cons_small_int
# DIVERGES: returns the tagged-integer word (a `word`, upstream's `atom_t` cast of it), 0 where `v` does not fit
# the tagged range.
"The tagged-integer word of `v`, or 0 if `v` is outside the tagged range (pl-fli.c)."
function _PL_cons_small_int(v::Int64)::word
    w = consInt(v)                                          # word w = consInt(v)
    valInt(w) == v && return w
    return word(0)
end

# PORT: pl-fli.c PL_atom_index
# DIVERGES: the atom is its symbol; its word is `_atom_word!`'s (the atom is entered in the table if it is not).
"The index in the atom table of atom `a` (pl-fli.c)."
function PL_atom_index(ld::PL_local_data{T}, a::T)::Int where {T}
    return indexAtom(_atom_word!(ld, a))
end

# PORT: pl-fli.c PL_atom_from_index
# DIVERGES: returns the atom's symbol (`_atom_value`: every atom of a cell or a clause has one recorded).
"The atom at index `i` of the atom table (pl-fli.c)."
function PL_atom_from_index(ld::PL_local_data{T}, i::Int)::T where {T}
    return _atom_value(ld, fetchAtomArray(ld.atoms, i).atom)    # Atom a = fetchAtomArray(i); return a->atom
end

# PORT: pl-fli.c PL_new_atom_nchars
# DIVERGES: the `len` ISO Latin-1 bytes of `s` become the text of a symbol (upstream: `lookupAtom(s, len)`, which
# `_atom_word!` makes of the symbol; the atom is entered in the table); `len == -1` is upstream's `(size_t)-1`
# (`strlen`: `s` is read up to its first NUL). NOT PORTED: `if ( !GD->initialised ) initAtoms()` (the table of an engine is
# initialised when its database is built, src/pl-setup.jl); a NUL byte is a character of the atom (`_atom_from_text`).
"The atom whose text is the first `len` bytes of `s`, ISO Latin-1; `len == -1` its `strlen` (pl-fli.c)."
function PL_new_atom_nchars(
    ld::PL_local_data{T}, len::Int, s::AbstractVector{UInt8}
)::T where {T}
    len == -1 && (len = _c_strlen(s))                       # if ( len == (size_t)-1 ) len = strlen(s)
    a = _atom_from_text(T, String(Char[Char(s[i]) for i in 1:len]))
    _atom_word!(ld, a)                                      # lookupAtom(s, len): the atom is in the table
    return a
end

# PORT: pl-fli.c PL_new_atom
# DIVERGES: `s` is a byte vector, and the C string ends at its first NUL byte (`strlen`): the atom is the text of the bytes
# before it (the whole vector without one); as `PL_new_atom_nchars`,
# `if ( !GD->initialised ) initAtoms()` is left out here.
"The atom whose text is the ISO Latin-1 C string `s` (up to its first NUL byte) (pl-fli.c)."
function PL_new_atom(ld::PL_local_data{T}, s::AbstractVector{UInt8})::T where {T}
    z = findfirst(==(0x00), s)
    len = z === nothing ? length(s) : z - 1                 # strlen(s)
    return PL_new_atom_nchars(ld, len, s)                   # lookupAtom(s, strlen(s))
end

# PORT: pl-fli.c uncachedCodeToAtom
# DIVERGES: the atom is a term of the term type `T` (a symbol of its one character), as `codeToAtom`'s: upstream's one-byte
# atom for a code below 256 and its `ucs_text` blob above are both the symbol of the character here. The code is not
# checked (`put_wchar`); the code 0 has its atom too (`_atom_from_text`).
"The one-character atom of the code `chrcode`, made without the cache of the atoms of the small codes (pl-fli.c)."
function uncachedCodeToAtom(::Type{T}, chrcode::Int)::T where {T}
    return _atom_from_text(T, string(Char(chrcode)))
end

# PORT: pl-fli.c PL_get_atom_chars
# DIVERGES: returns the atom record's own byte vector (upstream: `*s = a->name`, owned by the atom table; valid for
# `PL_get_atom_nchars`'s length), or `nothing` where upstream returns false.
"The bytes of the text atom term reference `t` holds — the atom record's own — or `nothing` (pl-fli.c)."
function PL_get_atom_chars(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    r = PL_get_atom_nchars(ld, t)
    r === nothing && return nothing
    return r[2]                                             # *s = a->name
end

# ORIGINAL: what a caller of upstream's `PL_get_atom_chars` that reads its `char *` as a C string sees.
"The bytes `PL_get_atom_chars` gives up to the first 0 byte, one character for each; `nothing` for a term that is no text atom."
function _atom_cstring(ld::PL_local_data{T}, t::term_t)::Union{Nothing, String} where {T}
    s = PL_get_atom_chars(ld, t)
    s === nothing && return nothing
    z = findfirst(==(0x00), s)
    return String(Char[Char(s[i]) for i in 1:(z === nothing ? length(s) : z - 1)])
end

# PORT: pl-fli.c PL_unify_atom_chars
# DIVERGES: `chars` is a byte vector read up to its first NUL byte (`strlen`), as `PL_new_atom`'s; the reference the call drops
# is taken first (`PL_new_atom` gives none).
"Unify the term `t` references with the atom of the C string `chars` (pl-fli.c)."
function PL_unify_atom_chars(
    ld::PL_local_data{T}, t::term_t, chars::AbstractVector{UInt8}
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    a = PL_new_atom(ld, chars)                              # lookupAtom(chars, strlen(chars))
    PL_register_atom(ld, a)                                 # (lookupAtom's reference of the caller)
    rc = PL_unify_atom(ld, t, a)                            # PL_unify_atom(t, a)
    PL_unregister_atom(ld, a)                               # PL_unregister_atom(a)
    return rc
end

# PORT: pl-fli.c PL_unify_atom_nchars
# DIVERGES: the `len` bytes are those of the vector (`PL_new_atom_nchars`'s, where `len == -1` is `strlen`); the reference the
# call drops is taken first (as `PL_unify_atom_chars`).
"Unify the term `t` references with the atom of the first `len` bytes of `chars` (pl-fli.c)."
function PL_unify_atom_nchars(
    ld::PL_local_data{T}, t::term_t, len::Int, chars::AbstractVector{UInt8}
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    a = PL_new_atom_nchars(ld, len, chars)                  # lookupAtom(chars, len)
    PL_register_atom(ld, a)                                 # (lookupAtom's reference of the caller)
    rc = PL_unify_atom(ld, t, a)                            # PL_unify_atom(t, a)
    PL_unregister_atom(ld, a)                               # PL_unregister_atom(a)
    return rc
end

# PORT: pl-fli.c PL_new_blob
# DIVERGES: returns the blob's term where upstream returns the atom word. The term leads back to the same atom: a `text_atom` is
# the symbol of its text, a `reserved_symbol` the reserved symbol of its name, a `ucs_atom` the symbol of its text where the
# payload is the one `textToAtom` makes (`_fli_ucs_canonical`); any other text atom, one of a user's text type included, is a symbol
# of its text that carries the atom word (`mk_text_blob`), as upstream's `lookupBlob` makes an atom distinct from the text's own.
# `data` is what upstream's `blob` pointer points to where that is not the bytes themselves (the kernel's payloads are
# numbers of objects): the type's `acquire` hook gets it, as upstream's reads it with `PL_blob_data`; `nothing`: the
# atom's own bytes.
# NOT PORTED: `if ( !GD->initialised ) initAtoms()` (as `PL_new_atom_nchars`).
"The atom of blob type `type` whose data are the first `len` bytes of `blob`, created if new (pl-fli.c); `data` is for the `acquire` hook."
function PL_new_blob(
    ld::PL_local_data{T}, blob::AbstractVector{UInt8}, len::Int, type::PL_blob_t,
    data::D=nothing
)::T where {T, D}
    return first(_fli_lookupBlob(ld, blob, len, type, data))    # (atom_t)lookupBlob(blob, len, type, &new)
end

# ORIGINAL (S13ACQ): upstream's `lookupBlob(blob, len, type, &new)` as the three functions below call it, with the blob's term
# for the atom word (see `PL_new_blob`'s DIVERGES).
"`lookupBlob` for the blob functions of pl-fli.c: the blob's term and whether the atom was created."
function _fli_lookupBlob(
    ld::PL_local_data{T}, blob::AbstractVector{UInt8}, len::Int, type::PL_blob_t, data::D
)::Tuple{T, Bool} where {T, D}
    w, new = lookupBlob(ld.atoms, blob, len, type, data, ld)
    return _fli_blob_symbol!(ld, w), new
end

# ORIGINAL (S13FBLOB): whether the `len` bytes of `blob` are the payload of the `ucs_text` atom `textToAtom` makes of
# their text: whole `pl_wchar_t`s, Unicode scalar values, at least one above 255.
"Whether the atom `ucs_atom` makes of these bytes is the atom of their text (ORIGINAL)."
function _fli_ucs_canonical(blob::AbstractVector{UInt8}, len::Int)::Bool
    len % sizeof(UInt32) == 0 || return false
    codes = reinterpret(UInt32, Vector{UInt8}(view(blob, 1:len)))
    all(c -> c < 0xd800 || 0xdfff < c <= 0x10ffff, codes) || return false
    return any(>(0x000000ff), codes)
end

# PORT: pl-fli.c PL_unify_blob
# DIVERGES: as `PL_new_blob` (the blob is its term).
"Unify the term `t` references with the atom of blob type `type` whose data are the first `len` bytes of `blob` (pl-fli.c)."
function PL_unify_blob(
    ld::PL_local_data{T}, t::term_t, blob::AbstractVector{UInt8}, len::Int, type::PL_blob_t,
    data::D=nothing
)::Bool where {T, D}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    a, _ = _fli_lookupBlob(ld, blob, len, type, data)       # atom_t a = lookupBlob(blob, len, type, &new)
    rc = PL_unify_atom(ld, t, a)                            # PL_unify_atom(t, a)
    PL_unregister_atom(ld, a)                               # PL_unregister_atom(a)
    return rc
end

# PORT: pl-fli.c PL_put_blob
# DIVERGES: as `PL_unify_blob`.
"Make term reference `t` hold the atom of blob type `type` whose data are the first `len` bytes of `blob`; true where the atom is new (pl-fli.c)."
function PL_put_blob(
    ld::PL_local_data{T}, t::term_t, blob::AbstractVector{UInt8}, len::Int, type::PL_blob_t,
    data::D=nothing
)::Bool where {T, D}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    a, new = _fli_lookupBlob(ld, blob, len, type, data)     # atom_t a = lookupBlob(blob, len, type, &new)
    PL_put_atom(ld, t, a)                                   # setHandle(t, a)
    PL_unregister_atom(ld, a)                               # PL_unregister_atom(a)
    return new                                              # return new
end

# PORT: pl-fli.c PL_get_blob
# DIVERGES: returns `(data, length, type)` — the atom record's own byte vector, valid for `length` bytes — or `nothing`
# where upstream returns false (it writes `*blob`, `*len`, `*type`, each optional); on the WORDS (`valHandle(t)`,
# `_deref_loc`): the atom record of the word in the engine's table.
# DIVERGES (`API_STUB`, the macro of pl-builtin.h:276-280: `API_STUB(rtype)(fname)(adecls)(body)` expands to `rtype fname adecls
# {GET_LD body;}`): the pin's pl-fli.c has 50 such entries (the first at :544, the last at :4694), the C API's entry points; this
# one (:4467-4471, `valid_term_t(t)` and the call of the LD form) is the type of all but a few. A stub is the function `<name>_api`
# below, which makes the checks and calls the LD form, the function the kernel's own ports call without a check. The 50 names (the
# file in brackets where it is not this one): PL_new_term_refs, PL_new_term_ref (the stubs' foreign-environment check is
# `PL_new_term_refs_api` and `PL_new_term_ref_api` above), PL_free_term_ref, PL_reset_term_refs, PL_copy_term_ref,
# PL_new_functor_sz, PL_cons_functor, PL_cons_list, PL_get_bool, PL_get_stdbool, PL_get_atom, PL_get_integer, PL_get_long,
# PL_get_int64, PL_get_uint64_ex (pl-error.c), PL_get_intptr, PL_get_pointer, PL_get_name_arity_sz, PL_get_functor, PL_get_attr
# (pl-attvar.c), PL_get_list, PL_get_nil, PL_is_variable (pl-fli.h), PL_is_atom (pl-fli.h), PL_is_attvar (pl-fli.h), PL_is_functor
# (pl-fli.h), PL_is_list, PL_is_atomic (pl-fli.h), PL_is_number (pl-fli.h), PL_put_variable (pl-fli.h), PL_put_atom (pl-fli.h),
# PL_put_int64 (pl-fli.h), PL_put_integer, PL_put_term, PL_unify_atom, PL_unify_functor, PL_unify_integer, PL_unify_int64,
# PL_unify_pointer, PL_unify_float, PL_unify_bool, PL_unify_arg_sz, PL_unify_list, PL_unify_nil, PL_unify_termv, PL_unify_term,
# PL_unify_atomic, PL_get_blob, PL_unify, and PL_strip_module (its stub calls `PL_strip_module_flags(raw, m, plain, 0)`: the
# marker `PL_strip_module_flags as PL_strip_module`). Not forwards: PL_new_functor_sz calls `initFunctors()` while `!GD->initialised`
# (`initFunctors!` runs when the database is made, src/pl-setup.jl:728: the guard is left out), and PL_put_atom does `setHandle(t, a)` itself.
"The `(data, length, type)` of the atom (any blob, text included) term reference `t` holds, or `nothing` (pl-fli.c)."
function PL_get_blob(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{Vector{UInt8}, Int, PL_blob_t}} where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    if k == DU_WORD && isAtomW(w)                           # isAtom(w)
        a = atomValue(ld.atoms, w)                          # Atom a = atomValue(w)
        return (a.name, a.length, a.type)                   # *blob = a->name; *len = a->length; *type = a->type
    end
    return nothing
end

# ── FLI-API group 2 (pl-fli.c): atoms and functors ───────────────────────────────────────────────
# ORIGINAL (FLI-API): the interface symbol of the text atom `w`, recorded in the database's store (what
# `_atom_word!` does for a symbol it is given); the symbol is made of the characters of `text`.
"The interface symbol of the text atom `w` made of `text`, recorded in `ld.atom_symbols` where it is new."
function _record_atom_symbol!(
    ld::PL_local_data{T}, w::word, text::PL_chars_t
)::T where {T}
    v = mk_sym(T, _sym_of_text(_text_string(text)))
    i = indexAtom(w)
    atomSymbol(ld.atom_symbols, i) === nothing && setAtomSymbol!(ld.atom_symbols, i, v)
    return v
end

# PORT: pl-fli.c PL_new_atom_mbchars
# DIVERGES: the local data is an argument; the text is a byte vector, `len` -1 for `strlen`; `nothing` for
# upstream's 0 (`textToAtom` raised its error).
"The text atom of `len` bytes of `s` in the encoding `flags` names (`REP_UTF8`, `REP_MB`, else ISO Latin-1); its symbol (pl-fli.c)."
function PL_new_atom_mbchars(
    ld::PL_local_data{T}, flags::Int, len::Int, s::AbstractVector{UInt8}
)::Union{Nothing, T} where {T}
    len == -1 && (len = _c_strlen(s))
    enc = if (flags & REP_UTF8) != 0
        ENC_UTF8
    else
        ((flags & REP_MB) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)
    end
    text = PL_chars_t(Vector{UInt8}(view(s, 1:len)), len, enc, false)
    w = textToAtom(ld.atoms, text, ld)                          # a = textToAtom(&text)
    w == 0 && return nothing
    return _record_atom_symbol!(ld, w, text)
end

# PORT: pl-fli.c PL_functor_arity
# DIVERGES: the local data is an argument.
"The arity of functor word `f`, as an `int` (pl-fli.c `PL_functor_arity`; `PL_functor_arity_sz` is the same here)."
function PL_functor_arity(ld::PL_local_data, f::word)::Int
    valid_functor_t(ld, f)                              # valid_functor_t(f)
    arity = arityFunctor(ld.functors, f)
    if arity < 0 || arity > typemax(Int32)                  # VALID_INT_ARITY(arity)
        fatalError_noreturn(ld, "Arity out of range: $arity")
    end
    return arity
end

# ── FLI-API group D (pl-fli.c): the wide-atom blob type's hooks and the text of atoms, strings and values ────────────

# PORT: pl-fli.c get_string_text
# DIVERGES: the argument is the interface value of the string (upstream's string word); the answer is the text (upstream
# fills a `PL_chars_t` and returns true); the bytes are a COPY (no `PL_CHARS_PROLOG_STACK`); a value that is no string
# raises an error (upstream reads a cell it checked the caller for).
"The canonical text of the string `s`: ISO Latin-1 where every character is below 0x100, else `ENC_WCHAR` (pl-fli.c)."
function get_string_text(s::T)::PL_chars_t where {T}
    isString(s) || error("get_string_text: not a string")
    codes = UInt32[UInt32(c) for c in string_value(s)]
    if all(c -> c < 0x00000100, codes)                        # isBString(w)
        return PL_chars_t(
            UInt8[UInt8(c) for c in codes], length(codes), ENC_ISO_LATIN_1, true
        )
    end
    return PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, codes)), length(codes), ENC_WCHAR, true
    )
end

# PORT: pl-fli.c PL_blob_data
# DIVERGES: the atom is its word in the table `atoms`; returns `(data, length, type)` where upstream returns the data and
# writes `*len` and `*type`; the type of an atom without one (`ATOM_TYPE_INVALID`) is `nothing` and its data `nothing`, as
# upstream's NULLs. This form is for a caller that has the table but no engine (a `release` hook): `valid_atom_t`, whose flag is
# the engine's, is asked by the method below it, which takes the engine.
"The `(data, length, type)` of the atom with word `a` in `atoms`: its record's bytes, their number and its blob type (pl-fli.c)."
function PL_blob_data(
    atoms::atoms_t, a::word
)::Tuple{Union{Nothing, Vector{UInt8}}, Int, Union{Nothing, PL_blob_t}}
    x = atomValue(atoms, a)                                 # Atom x = atomValue(a)
    if x.type === ATOM_TYPE_INVALID                         # unlikely(x->type == ATOM_TYPE_INVALID)
        return (nothing, x.length, nothing)                 # *type = NULL; return NULL
    end
    return (x.name, x.length, x.type)                       # *len = x->length; *type = x->type; return x->name
end

"The `(data, length, type)` of the atom with word `a`, checked as an atom handle when `validate_api` is set (pl-fli.c)."
function PL_blob_data(
    ld::PL_local_data, a::word
)::Tuple{Union{Nothing, Vector{UInt8}}, Int, Union{Nothing, PL_blob_t}}
    valid_atom_t(ld, a)                                     # valid_atom_t(a)
    return PL_blob_data(ld.atoms, a)
end

# No upstream twin: upstream tests `x->name == NULL`. A name here is a `Vector{UInt8}` that cannot be NULL and the kernel has no module-level
# vector to mark one (tools/lint_globals.jl), so a NULL name is the EMPTY vector of an atom whose `length` is 0 and whose type is
# `PL_BLOB_NOCOPY` (only `PL_free_blob` frees a name and it acts on those alone). DIVERGES: a `PL_BLOB_NOCOPY` blob made with 0 bytes of
# data looks freed (upstream: a pointer to nothing is not NULL); no kernel blob is one (their data are encoded words, never empty).
"Is the data of a blob of type `type`, `length` bytes at `name`, released: a `PL_BLOB_NOCOPY` blob with no name (pl-fli.c)?"
blob_name_is_null(type::PL_blob_t, length::Int, name::AbstractVector{UInt8})::Bool =
    (type.flags & PL_BLOB_NOCOPY) != 0 && length == 0 && isempty(name)

# PORT: pl-fli.c PL_free_blob
# DIVERGES: the local data is an argument (upstream's `GET_LD`), the atom is its word `a` in `ld.atoms`; the type's `release` hook is the
# field of `PL_blob_t` (a Julia function `release(ld, a)` answering a Bool, called through `Base.invokelatest`: the callee is unknown at compile time, as
# upstream's indirect call; see the JET note in evidence/FLIGAP1/handoff.md); the statistics of the type are those of its registration
# (`PL_blob_gc_released(reg, x)`, none: left alone); the freed NAME is the empty vector (`blob_name_is_null`: upstream stores NULL).
"Free the data of a `PL_BLOB_NOCOPY` blob through its type's `release` hook: true when the hook released it (pl-fli.c)."
function PL_free_blob(ld::PL_local_data, a::word)::Bool
    valid_atom_t(ld, a)                                 # valid_atom_t(a)
    atoms = ld.atoms                                        # GD->atoms
    x = atomValue(atoms, a)                                 # Atom x = atomValue(a)
    type = x.type                                           # const PL_blob_t *type = x->type
    rel = type.release
    if (type.flags & PL_BLOB_NOCOPY) != 0 && rel !== nothing &&
        !blob_name_is_null(type, x.length, x.name)
        if Base.invokelatest(rel, ld, a)::Bool                  # (*type->release)(a)
            reg = _blob_registration(atoms, type)
            reg === nothing || PL_blob_gc_released(reg, x)  # PL_blob_gc_released(x): the resource is gone, stop counting it
            x.length = 0                                    # x->length = 0
            x.name = UInt8[]                                # x->name = NULL
            return true
        end
    end
    return false
end

# ── FLI-API group E1 (pl-fli.c): putting and unifying text — atoms, strings, code and character lists ──────────────

# ORIGINAL (FLI-API): the `PL_chars_t` of `len` bytes of `s` that `PL_put_chars` makes from its
# `flags` (pl-fli.c: the `text.encoding = REP_UTF8 ? ENC_UTF8 : REP_MB ? ENC_ANSI : ENC_ISO_LATIN_1` lines), and the
# `flags` left once the representation bits are cleared. `len` -1 is `strlen`.
"The not yet canonical text of `len` bytes of `s` as `flags` name its encoding, and the type bits of `flags` (pl-fli.c)."
function _fli_chars_text(
    flags::Int, len::Int, s::AbstractVector{UInt8}
)::Tuple{PL_chars_t, Int}
    if len == -1                                            # if ( len == (size_t)-1 )
        len = _c_strlen(s)                                  #   len = strlen(s)
    end
    enc = if (flags & REP_UTF8) != 0
        ENC_UTF8
    else
        ((flags & REP_MB) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)
    end
    text = PL_chars_t(Vector{UInt8}(view(s, 1:len)), len, enc, false)
    return (text, flags & ~(REP_UTF8 | REP_MB | REP_ISO_LATIN_1))  # flags &= ~(REP_UTF8|REP_MB|REP_ISO_LATIN_1)
end

# ── FLI-API group E2 (pl-fli.c): getting text, the cvt_i family, the code-to-atom cache (PL_get_wchars, PL_unify_wchars
# and PL_unify_wchars_diff are wip/clib-uri's) ─────────────────────────────────────────────────────────────────────

# ORIGINAL (FLI-API): the sp_encoding of pl-fli.c (`static int sp_encoding = REP_UTF8`).
const _sp_encoding = Ref{UInt32}(REP_UTF8)

# PORT: pl-fli.c PL_cvt_encoding
# DIVERGES: the value is a `UInt32`, the type of the `REP_*` constants.
"The encoding the `PL_cvt_i_string` family of conversions uses, `REP_UTF8` until `PL_cvt_set_encoding` (pl-fli.c)."
PL_cvt_encoding()::UInt32 = _sp_encoding[]

# PORT: pl-fli.c PL_cvt_set_encoding
# DIVERGES: `enc` is any integer (C's `int`) and the stored value a `UInt32`, the type of the `REP_*` constants.
"Set the encoding of the `PL_cvt_i_string` family to `REP_ISO_LATIN_1`, `REP_UTF8` or `REP_MB`; false for any other value (pl-fli.c)."
function PL_cvt_set_encoding(enc::Integer)::Bool
    if enc == REP_ISO_LATIN_1 || enc == REP_UTF8 || enc == REP_MB
        _sp_encoding[] = UInt32(enc)                    # sp_encoding = enc
        return true
    end
    return false
end

# ORIGINAL (FLI-API): pl-error.c `PL_get_uint64_ex`, which the kernel has not written; as `PL_get_size_ex` above it
# with the range of `uint64_t`: a non-negative integer up to `typemax(UInt64)`, else the error.
"The `uint64_t` term reference `t` holds, or `nothing` after `domain_error(not_less_than_zero, T)`, `representation_error(uint64_t(T))` or `type_error(integer, T)`."
function _fli_get_uint64_ex(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, UInt64} where {T}
    k, x, _ = _deref_loc(ld, -(t + 1))
    if k != DU_VALUE                                        # a variable, an atom, a compound
        PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
        return nothing
    end
    p = isTaggedIntW(x) ? nothing : _value_term(ld, x)
    v = if p === nothing
        BigInt(valInt(x))
    elseif isInteger(p)
        integer_is_int64(p) ? BigInt(int64_value(p)) : bigint_value(p)
    else
        PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
        return nothing
    end
    if v < 0
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
        return nothing
    elseif v > typemax(UInt64)
        int_range_error(ld, t, mk_sym(T, :uint64_t), true)  # SYNC: 10.1.21
        return nothing
    end
    return UInt64(v)
end

# ── modules and predicates (FLI-API group H): PL_context, PL_new_module, PL_pred, PL_predicate, PL_predicate_info
# (pl-fli.c; resolveModule is wip/clib1's) ───────────────────────────────────────────────────────────────────────────

# ── FLI-API group F (pl-fli.c): building terms from a tagged argument list, atomic words, the term type ───────────

# PORT: pl-fli.c _PL_get_atomic
# DIVERGES: the local data is an argument; the answer is the word of the dereferenced term (`_deref_loc`; 0 for an
# unbound variable, whose cell word is never read).
"The word the term reference `t` holds, dereferenced: `PL_atomic_t` (pl-fli.c)."
function _PL_get_atomic(ld::PL_local_data{T}, t::term_t)::word where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    _, w, _ = _deref_loc(ld, -(t + 1))                      # return valHandle(t)
    return w
end

# ORIGINAL (FLI-API): pl-fli.c's `xpceref_t` (SWI-Prolog.h): an XPCE object reference, an integer or an atom.
"An XPCE reference: `type` is `PL_INTEGER` (the integer `i`) or `PL_ATOM` (the atom `a`) (SWI-Prolog.h `xpceref_t`)."
struct xpceref_t{T}
    type::Int
    i::Int64
    a::Union{Nothing, T}
end

# ORIGINAL (FLI-API): pl-fli.c's agenda entry `work` of PL_unify_termv: `is_list` false is `w_term` (`ref` the
# term, `n` its arity, `arg` the current argument), true is `w_list` (`ref` the tail, `n` the elements left).
mutable struct _unify_work
    is_list::Bool
    ref::term_t
    n::Int
    arg::Int
end

# ORIGINAL (S13R5): Julia-only glue, no C twin: `va_arg` of the argument list of `PL_unify_termv`. The list holds values of any type; each helper
# narrows one to the closed set of types the callers pass, so the call it is handed to has a concrete method.
"The next argument read as C's `int`, `int64_t` or `intptr_t`."
function _va_int(@nospecialize(x))::Int
    x isa Int && return x
    x isa UInt && return Int(x)
    x isa Int32 && return Int(x)
    x isa UInt32 && return Int(x)
    x isa UInt8 && return Int(x)
    x isa Bool && return Int(x)
    throw(ArgumentError("PL_unify_termv: an integer argument expected"))
end

"The next argument read as a pointer, as `pointerToInt` gives it: one above `typemax(Int)` wraps."
_va_pointer(@nospecialize(x))::Int = x isa UInt ? x % Int : _va_int(x)

"The next argument read as C's `double`."
_va_float(@nospecialize(x))::Float64 = x isa Float64 ? x : Float64(_va_int(x))

"The next argument read as `const char *`: a byte vector or the code units of a string."
function _va_chars(@nospecialize(x))::Union{Vector{UInt8}, Base.CodeUnits{UInt8, String}}
    x isa Vector{UInt8} && return x
    return x::Base.CodeUnits{UInt8, String}
end

"The next argument read as `const pl_wchar_t *`: a vector of code points or a unit range of one (sgml's `ichars`)."
function _va_wchars(
    @nospecialize(x)
)::Union{Vector{UInt32}, SubArray{UInt32, 1, Vector{UInt32}, Tuple{UnitRange{Int}}, true}}
    x isa Vector{UInt32} && return x
    return x::SubArray{UInt32, 1, Vector{UInt32}, Tuple{UnitRange{Int}}, true}
end

# PORT: pl-fli.c PL_unify_termv
# DIVERGES: the argument list is the tuple of a variadic call holding each tag and its values in order (`va_arg`): atoms as the
# interface symbol, texts as byte vectors (`PL_NWCHARS`: `UInt32` code points), pointers `UInt`, floats
# `Float64`, a `PL_FUNCTOR` as the functor word, a `_PL_PREDICATE_INDICATOR` as the `Procedure`; the database is
# an argument; the multibyte tags (`PL_MBCHARS`...) call `PL_unify_chars` with `REP_MB`; the text
# tags call `PL_unify_chars` and the wide-text tags (`PL_NWCHARS`, `PL_NWCODES`, `PL_NWSTRING`) `PL_unify_wchars`;
# the agenda
# is a vector of `_unify_work`; the warning of an unknown tag ("Format error in PL_unify_term()") goes through
# `PL_warning` (group I) and the call fails; a `PL_LIST` whose `PL_unify_list` fails
# with elements left fails the call (forced: repeating the same call cannot end).
# `@nospecializeinfer`: the walker is inferred once for every argument list, as upstream's is compiled once for a `va_list`; inferred for
# one caller's argument types, each arm would see the types of the other tags' values.
"Unify the term `t` references with the term the tagged `args` describe (`PL_unify_term`'s variadic list) (pl-fli.c)."
Base.@constprop :none Base.@nospecializeinfer function PL_unify_termv(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, @nospecialize(args::Tuple)
)::Bool where {T}
    tsave = PL_new_term_refs(ld, 0)                         # save for reclaim
    agenda = _unify_work[]
    t = PL_copy_term_ref(ld, t)                             # if ( !(t = PL_copy_term_ref(t)) )
    t == 0 && return false
    ai = 0
    ok = true
    while true                                              # cont:
        op = _va_int(args[ai += 1])                    # switch((op=va_arg(args, int)))
        rval = true
        if op == PL_VARIABLE                                # rval = true
        elseif op == PL_ATOM
            rval = PL_unify_atom(ld, t, args[ai += 1]::T)
        elseif op == PL_BOOL
            v = args[ai += 1]
            b = v isa Bool ? v : _va_int(v) != 0                     # v ? ATOM_true : ATOM_false
            rval = PL_unify_atom(ld, t, mk_sym(T, b ? Symbol("true") : Symbol("false")))
        elseif op == PL_SHORT || op == PL_INT || op == PL_INTEGER || op == PL_LONG
            rval = PL_unify_integer(ld, t, _va_int(args[ai += 1]))
        elseif op == PL_INT64 || op == PL_INTPTR || op == PL_SWORD
            rval = PL_unify_int64(ld, t, _va_int(args[ai += 1]))
        elseif op == PL_POINTER
            rval = PL_unify_pointer(ld, t, _va_pointer(args[ai += 1]))   # (int64_t)pointerToInt(ptr): a pointer above typemax(Int) wraps
        elseif op == PL_FLOAT || op == PL_DOUBLE
            rval = PL_unify_float(ld, t, _va_float(args[ai += 1]))
        elseif op == PL_STRING
            rval = PL_unify_string_chars(ld, t, _va_chars(args[ai += 1]))
        elseif op == PL_TERM
            rval = PL_unify(ld, t, args[ai += 1]::term_t)
        elseif op == PL_CHARS
            rval = PL_unify_atom_chars(ld, t, _va_chars(args[ai += 1]))
        elseif op == PL_NCHARS
            len = _va_int(args[ai += 1])
            rval = PL_unify_atom_nchars(ld, t, len, _va_chars(args[ai += 1]))
        elseif op == PL_UTF8_CHARS || op == PL_UTF8_STRING
            rval = PL_unify_chars(                          # PL_unify_text(t, 0, &txt, PL_STRING or PL_ATOM)
                ld, t, (op == PL_UTF8_STRING ? PL_STRING : PL_ATOM) | Int(REP_UTF8), -1,
                _va_chars(args[ai += 1])
            )
        elseif op == PL_NUTF8_CHARS || op == PL_NUTF8_CODES || op == PL_NUTF8_STRING
            len = _va_int(args[ai += 1])
            ty = if op == PL_NUTF8_CHARS
                PL_ATOM
            elseif op == PL_NUTF8_CODES
                PL_CODE_LIST
            else
                PL_STRING
            end
            rval = PL_unify_chars(
                ld, t, ty | Int(REP_UTF8), len, _va_chars(args[ai += 1])
            )
        elseif op == PL_NWCHARS || op == PL_NWCODES || op == PL_NWSTRING
            len = _va_int(args[ai += 1])
            ty = if op == PL_NWCHARS
                PL_ATOM
            elseif op == PL_NWCODES
                PL_CODE_LIST
            else
                PL_STRING
            end
            rval = PL_unify_wchars(ld, t, ty, len, _va_wchars(args[ai += 1]))
        elseif op == PL_MBCHARS || op == PL_MBCODES || op == PL_MBSTRING
            ty = if op == PL_MBCHARS
                PL_ATOM
            elseif op == PL_MBCODES
                PL_CODE_LIST
            else
                PL_STRING
            end
            rval = PL_unify_chars(
                ld, t, ty | Int(REP_MB), -1, _va_chars(args[ai += 1])
            )
        elseif op == PL_FUNCTOR_CHARS || op == PL_FUNCTOR
            if op == PL_FUNCTOR_CHARS
                a = PL_new_atom(ld, _va_chars(args[ai += 1]))   # atom_t a = PL_new_atom(s)
                PL_register_atom(ld, a)                     # (PL_new_atom's reference of the caller)
                arity = _va_int(args[ai += 1])         # arity = va_arg(args, int)
                ft = PL_new_functor(ld, a, arity)           # ft = PL_new_functor(a, arity)
                PL_unregister_atom(ld, a)                   # PL_unregister_atom(a)
                name = _atom_value(ld, nameFunctor(ld.functors, ft))
            else
                ft = args[ai += 1]::word                    # ft = va_arg(args, functor_t)
                arity = arityFunctor(ld.functors, ft)       # arity = arityFunctor(ft)
                name = _atom_value(ld, nameFunctor(ld.functors, ft))    # nameFunctor(ft)
            end
            if PL_unify_functor(ld, t, name, arity)             # common_f: PL_unify_functor(t, ft)
                c = PL_copy_term_ref(ld, t)
                c == 0 && return false
                push!(agenda, _unify_work(false, c, arity, 0))
            else
                rval = false
            end
        elseif op == PL_LIST
            c = PL_copy_term_ref(ld, t)
            c == 0 && return false
            push!(agenda, _unify_work(true, c, _va_int(args[ai += 1]), 0))
        elseif op == _PL_PREDICATE_INDICATOR
            proc = args[ai += 1]::Procedure{T}
            rval = unify_definition(
                gd, ld, MODULE_user(gd), t, proc.definition, 0, GP_HIDESYSTEM | GP_NAMEARITY
            )
        else                                                # default: PL_warning("Format error in PL_unify_term()")
            PL_warning(gd, ld, "Format error in PL_unify_term()")
            rval = false                                    # goto failout
        end
        if !rval
            ok = false                                      # failout
            break
        end
        more = false
        while !isempty(agenda)                              # while( tos > 0 )
            w = agenda[end]
            if !w.is_list
                if w.arg < w.n                              # w->value.term.arg < w->value.term.arity
                    w.arg += 1
                    _PL_get_arg(ld, w.arg, w.ref, t)        # _PL_get_arg(++w->value.term.arg, w->value.term.term, t)
                    more = true                             # goto cont
                    break
                end
                pop!(agenda)                                # tos--
            elseif w.n > 0                                  # w->value.list.len > 0
                if PL_unify_list(ld, w.ref, t, w.ref)       # PL_unify_list(tail, t, tail)
                    w.n -= 1
                    more = true                             # goto cont
                    break
                end
                ok = false
                break
            elseif PL_unify_nil(ld, w.ref)                  # else if ( PL_unify_nil(w->value.list.tail) )
                pop!(agenda)                                # tos--
            else
                ok = false                                  # goto failout
                break
            end
        end
        ok || break
        more || break
    end
    PL_reset_term_refs(ld, tsave)                           # PL_reset_term_refs(tsave)
    return ok
end

# ORIGINAL (S13JETPKG): Julia-only glue, no C twin: an argument list collected in a vector is walked as the tuple of its elements.
PL_unify_termv(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, args::AbstractVector
) where {T} = PL_unify_termv(gd, ld, t, Tuple(args))

# PORT: pl-fli.c PL_unify_term
# DIVERGES: the tagged arguments are the rest of the call (see `PL_unify_termv`); the database is an argument.
"Unify the term `t` references with the term the tagged `args` describe (pl-fli.c)."
PL_unify_term(gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, args...) where {T} =
    PL_unify_termv(gd, ld, t, args)

# ── FLI-API group G (pl-fli.c): blobs ─────────────────────────────────────────────────────────────

# ORIGINAL (FLI-API): the interface symbol of the blob atom `w`: the one the database's store holds, else a text
# atom's symbol (made of its characters, as `_record_atom_symbol!` makes it; with the atom word, `mk_text_blob`, where the atom of
# those characters is another), else a reserved symbol of its name, else the blob term of the atom
# (`_blob_term!`: the handle is the word, the rank the type's registration rank).
"The interface symbol of the atom word `w` of a blob type, recorded in `ld.atom_symbols` where it is new."
function _fli_blob_symbol!(ld::PL_local_data{T}, w::word)::T where {T}
    v = atomSymbol(ld.atom_symbols, indexAtom(w))
    v === nothing || return v
    x = atomValue(ld.atoms, w)
    if (x.type.flags & PL_BLOB_TEXT) != 0
        text = get_atom_ptr_text(x)::PL_chars_t
        if (x.type.flags == text_atom.flags && x.type.name == text_atom.name) ||
            (x.type === ucs_atom && _fli_ucs_canonical(x.name, x.length))
            return _record_atom_symbol!(ld, w, text)
        end
        tb = mk_text_blob(T, w, _sym_of_text(_text_string(text)))
        setAtomSymbol!(ld.atom_symbols, indexAtom(w), tb)
        return tb
    end
    if x.type === reserved_symbol
        text = PL_chars_t(x.name[1:(x.length)], x.length, ENC_ISO_LATIN_1, true)
        r = mk_reserved_symbol(T, _sym_of_text(_text_string(text)))
        setAtomSymbol!(ld.atom_symbols, indexAtom(w), r)
        return r
    end
    return _blob_term!(ld.atoms, ld.atom_symbols, T, w)
end

# ── FLI-API group I (pl-fli.c): throwing, warnings and fatal errors ─────────────────────────────────────────────

# PORT: pl-fli.c PL_throw
# DIVERGES (forced, decision 1 of docs/architecture.md, "Exceptions crossing Julia"): the exception is raised and the call
# returns false; upstream's `longjmp` to the `setjmp` in `PL_next_solution` (`LD->exception.throw_environment`) is the false
# return, which the running foreign predicate hands to the VM with the exception pending. The local data is an argument.
"Raise the exception the term `exception` references; false, the exception pending (pl-fli.c)."
function PL_throw(ld::PL_local_data{T}, exception::term_t)::Bool where {T}
    PL_raise_exception(ld, exception)                       # PL_raise_exception(exception)
    return false                                            # no throw_environment: `return false`
end

# PORT: pl-fli.c PL_rethrow
# DIVERGES (forced): as `PL_throw`: the pending exception stays and the call returns false.
"Deliver the exception already pending again; false (pl-fli.c)."
PL_rethrow(ld::PL_local_data{T}) where {T} = false           # no throw_environment: `return false`

# ORIGINAL (FLI-API15): upstream's `Sfprintf(Suser_error, "%s", text)`: the code points of `text` on `s` (nothing: no stream).
function _fli_stream_text(s::Union{Nothing, IOSTREAM}, text::AbstractString)::Nothing
    s === nothing && return nothing
    for c in text
        Sputcode(Int(c), s)
    end
    return nothing
end

# PORT: pl-fli.c PL_fatal_error
# DIVERGES: the message is the formatted text (see `vfatalError`, src/pl-init.jl); the database and the local data are arguments.
"Report the fatal error `msg` on `user_error` and end the process (pl-fli.c:5374)."
PL_fatal_error(gd::PL_global_data{T}, ld::PL_local_data{T}, msg::AbstractString) where {T} =
    vfatalError(gd, ld, String(msg))

# ── halting (HALT1): PL_halt, haltProlog, PL_abort_process (pl-fli.c) ───────────────────────────
# PORT: pl-fli.c haltProlog
# DIVERGES: left out: the `GC_DEBUG`/`O_DEBUG`/ASAN line that keeps the memory reclaim (a build option). The database and the local
# data are arguments (the clean-up is `PL_cleanup`, src/pl-init.jl); the exit hooks are `gd.os_exit_hooks` (INIT3).
"Clean up for a halt: true where the halt goes ahead, false where a hook cancelled it or a clean-up runs already (pl-fli.c)."
function haltProlog(
    gd::PL_global_data{T}, ld::PL_local_data{T}, status::Int
)::Bool where {T}
    status |= PL_CLEANUP_NO_RECLAIM_MEMORY
    status &= ~PL_HALT_WITH_EXCEPTION

    # (inference barrier, docs/architecture.md "The recursive group")
    rc = Base.invokelatest(PL_cleanup, gd, ld, status)::Int
    if rc == PL_CLEANUP_CANCELED || rc == PL_CLEANUP_RECURSIVE
        return false
    end
    gd.halt_cleaning = CLN_ATEXIT
    run_on_halt!(ld, gd.os_exit_hooks, status)          # run_on_halt(&GD->os.exit_hooks, status)
    return true
end

# PORT: pl-fli.c PL_halt
# DIVERGES (HALT1, for the audit): upstream's `exit(status)` is `_halt_exit!(gd, status)`, the seam
# `gd.halt_exit` (src/pl-global.jl; true, the real `exit`); where the seam is off — a test that embeds the kernel —
# the halt state is reset (`CLN_NORMAL`, as after a cancel) and `PL_halt` returns false, where upstream never
# returns. The database and local data are arguments. Returns true where the halt was cancelled (`halt/1` then
# succeeds), false otherwise.
"""
    PL_halt(gd, ld, status) -> Bool

Halt the system with `status` (its low 16 bits the exit status; `PL_HALT_WITH_EXCEPTION` and `PL_CLEANUP_NO_CANCEL`
are flags). From a thread other than 1: signal thread 1 (`SIG_PLHALT`) and wait `halt_grace_time`; where that wait is
interrupted by the halt signal, return false, else clean up and end the process from here. On thread 1: raise
`unwind(halt(Status))` where the running query handles it (and return false, the exception pending); else clean up
and end the process through `gd.halt_exit`. True where a hook cancelled the halt (pl-fli.c).
"""
function PL_halt(gd::PL_global_data{T}, ld::PL_local_data{T}, status::Int)::Bool where {T}
    gd.halt_status = status
    gd.halt_thread = PL_thread_self(ld)

    if gd.halt_thread != 1                              # #ifdef O_PLMT
        PL_thread_raise(ld, 1, SIG_PLHALT)
        if Pause(ld, halt_grace_time(gd, ld))
            haltProlog(gd, ld, status)                  # Main thread does not acknowledge
            _halt_exit!(gd, status)                     # exit(status)
            gd.halt_cleaning = CLN_NORMAL               # the seam returned
            gd.halt_status = 0
            gd.halt_thread = 0
        end                                             # else: we are signalled, so all done
        return false
    end

    if (status & PL_HALT_WITH_EXCEPTION) != 0 && raise_halt_exception(ld, status, false)
        return false
    end

    if haltProlog(gd, ld, status)
        _halt_exit!(gd, status)                         # exit(status)
        gd.halt_cleaning = CLN_NORMAL                   # the seam returned (DIVERGES)
        gd.halt_status = 0
        gd.halt_thread = 0
        return false
    end

    gd.halt_status = 0                                  # cancelled
    gd.halt_thread = 0

    return true
end

# PORT: pl-fli.c PL_version_info
# DIVERGES: `PL_VERSION_VM` (`VM_SIGNATURE`) is `vm_signature()` over the kernel's instruction table and `PL_VERSION_BUILT_IN`
# (`GD->foreign.signature`) is `_foreign_signature()` over the kernel's built-in tables: both are computed as upstream computes
# them, over other tables, so both NUMBERS differ from upstream's. `PLVERSION` is src/os/pl-prologflag.jl's. The answer is a
# `UInt32`, as C's `unsigned int`.
"The version number `which` (`PL_VERSION_*`) names: the system, the foreign interface, the record, the QLF formats; 0 for another (pl-fli.c)."
function PL_version_info(which::Int)::UInt32
    which == PL_VERSION_SYSTEM && return PLVERSION              # return PLVERSION
    which == PL_VERSION_FLI && return PL_FLI_VERSION            # return PL_FLI_VERSION
    which == PL_VERSION_REC && return PL_REC_VERSION            # return PL_REC_VERSION
    which == PL_VERSION_QLF && return PL_QLF_VERSION            # return PL_QLF_VERSION
    which == PL_VERSION_QLF_LOAD && return PL_QLF_LOADVERSION   # return PL_QLF_LOADVERSION
    which == PL_VERSION_VM && return vm_signature()             # return VM_SIGNATURE
    which == PL_VERSION_BUILT_IN && return _foreign_signature() # return GD->foreign.signature
    return 0                                                    # default: return 0
end

# PORT: pl-fli.c PL_prompt_next
# DIVERGES: the local data is an argument (upstream's `LD`).
"The next read from `in` prompts, where `in` is `user_input` (pl-fli.c)."
function PL_prompt_next(ld::PL_local_data, in::IOSTREAM)::Nothing
    if in === Suser_input(ld)
        ld.prompt_next = true
    end
    return nothing
end

# PORT: pl-fli.c PL_ttymode
# (swipl-devel cbf4e189, src/pl-fli.c:5329-5341)
# DIVERGES: the local data is an argument (upstream's `LD`).
"The terminal mode of `s`: `PL_NOTTY` unless it is `user_input` with `tty_control` on, then `PL_RAWTTY` or `PL_COOKEDTTY` (pl-fli.c)."
function PL_ttymode(ld::PL_local_data, s::IOSTREAM)::Int
    if s === Suser_input(ld)
        truePrologFlag(ld, PLFLAG_TTY_CONTROL) || return PL_NOTTY   # -tty in effect
        Sttymode(s) == TTY_RAW && return PL_RAWTTY                  # get_single_char/1 and friends

        return PL_COOKEDTTY                                         # cooked (readline) input
    end

    return PL_NOTTY
end

# PORT: pl-fli.c PL_prompt_is_continuation
# (swipl-devel cbf4e189, src/pl-fli.c:5364-5371)
# DIVERGES: the local data is an argument (upstream's `LD`).
"Does the prompt that comes next continue an input started earlier: `in` is `user_input` and `prompt1/1`'s prompt was handed out (pl-fli.c)?"
function PL_prompt_is_continuation(ld::PL_local_data, in::IOSTREAM)::Bool
    return in === Suser_input(ld) && ld.prompt_first !== nothing && ld.prompt_first_used
end

# PORT: pl-fli.c PL_prompt_string
# (swipl-devel cbf4e189, src/pl-fli.c:5374-5398)
# DIVERGES: the local data is an argument (upstream's `LD`); the text is a `String` (UTF-8, `REP_UTF8`), `nothing` for
# upstream's NULL: there is no `char *` and no `PL_save_text` buffer (`PL_STRINGS_MARK_IF_MALLOC` has no counterpart).
"The text of the prompt for the next read from `in`, a `String`; `nothing` unless `in` is `user_input` and there is a prompt (pl-fli.c)."
function PL_prompt_string(
    ld::PL_local_data{T}, in::IOSTREAM
)::Union{Nothing, String} where {T}
    if in === Suser_input(ld)
        a = PrologPrompt(ld)
        if a !== nothing && isTextAtom(a)                           # get_atom_text(a, &text)
            return sym_text(a)
        end
    end

    return nothing
end

# PORT: pl-fli.c PL_dispatch_hook
# DIVERGES: the database is an argument (`GD`). The hook is `gd.foreign_dispatch_events` (`GD->foreign.dispatch_events`), a C
# function pointer `int (*)(IOSTREAM *)` (a `@cfunction` over `Ref{IOSTREAM}`, or one of a C extension), `C_NULL` for NULL; its
# answer is not read, as upstream's `PL_dispatch` does not read it.
"Install `hook` as the event dispatcher `PL_dispatch` calls while waiting for input, `C_NULL` removes it; the previous one (pl-fli.c)."
function PL_dispatch_hook(gd::PL_global_data{T}, hook::Ptr{Cvoid})::Ptr{Cvoid} where {T}
    old = gd.foreign_dispatch_events                        # PL_dispatch_hook_t old = GD->foreign.dispatch_events
    gd.foreign_dispatch_events = hook                       # GD->foreign.dispatch_events = hook
    return old
end

# PORT: pl-fli.c PL_dispatch
# (swipl-devel cbf4e189, src/pl-fli.c:5484-5506)
# DIVERGES: the no-hook form, for a caller with no database at hand: `GD->foreign.dispatch_events` is NULL, so `PL_DISPATCH_INSTALLED`
# answers false and every other mode returns true at once, as upstream does with no hook; the form with a hook is the method that
# takes the database and the local data (below).
"Dispatch events while waiting for input on `in`: with no hook installed, true at once (false for `PL_DISPATCH_INSTALLED`) (pl-fli.c)."
PL_dispatch(in::IOSTREAM, wait::Int)::Bool = wait != PL_DISPATCH_INSTALLED

# (the hook form of `PL_dispatch`, pl-fli.c:5739-5764 at the pin 18168e629eab)
# DIVERGES: the database and the local data are arguments (`GD`, `GET_LD`); the hook is `gd.foreign_dispatch_events`, called through
# `ccall` with the stream object as the `IOSTREAM *`; `PL_thread_self() <= 1` is `PL_thread_self(ld)`
# (the main thread's id is 1); `PL_exception(0)` is `PL_exception(ld, 0)`, a term reference or 0.
"""
Dispatch events while waiting for input on `in` (pl-fli.c): `PL_DISPATCH_INSTALLED` answers whether a hook is installed;
with a hook, on the main thread, `PL_DISPATCH_WAIT` calls it until `input_on_stream`, `PL_DISPATCH_NOWAIT` once. False when
a signal handler or the hook left an exception.
"""
function PL_dispatch(
    gd::PL_global_data{T}, ld::PL_local_data{T}, in::IOSTREAM, wait::Int
)::Bool where {T}
    hook = gd.foreign_dispatch_events
    wait == PL_DISPATCH_INSTALLED && return hook != C_NULL      # return GD->foreign.dispatch_events ? true : false

    if hook != C_NULL && PL_thread_self(ld) <= 1                # GD->foreign.dispatch_events && PL_thread_self() <= 1
        if wait == PL_DISPATCH_WAIT
            while !input_on_stream(ld, in)                      # while( !input_on_stream(in) )
                PL_handle_signals(ld) < 0 && return false       # if ( PL_handle_signals() < 0 ) return false
                ccall(hook, Cint, (Ref{IOSTREAM},), in)         # (*GD->foreign.dispatch_events)(in)
                PL_exception(ld, 0) != 0 && return false        # if ( PL_exception(0) ) return false
            end
        else
            ccall(hook, Cint, (Ref{IOSTREAM},), in)             # (*GD->foreign.dispatch_events)(in)
            if PL_handle_signals(ld) < 0 || PL_exception(ld, 0) != 0
                return false
            end
        end
    end

    return true
end

# PORT: pl-fli.c PL_abort_process
# DIVERGES: upstream's `abort()` (SIGABRT, exit 134 under a shell) is the call of the seam with 134 (`128+SIGABRT`);
# `PL_abort_process` returns where the seam does. `SIGABRT` is Linux's, 6.
"Clean up with status `128+SIGABRT` and no cancel, then end the process as `abort()` does (pl-fli.c)."
function PL_abort_process(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    haltProlog(gd, ld, (128 + 6) | PL_CLEANUP_NO_CANCEL)
    _halt_exit!(gd, 128 + 6)                            # abort()
    gd.halt_cleaning = CLN_NORMAL                       # the seam returned
    return nothing
end

# ── licenses (INIT7; pl-fli.c) ──────────────────────────────────────────────────────────────────
# The reset hooks and the initialise hooks of the same C region are with FLIGAP1, further down.

# PORT: pl-fli.c PL_license
# DIVERGES: the database and local data are arguments; the strings are Strings (`PL_put_atom_chars` is `PL_put_atom` of the atom of the name; `store_string`
# copies, the garbage collector frees); `PL_predicate("license", 2, "system")` is `lookupProcedure` in the system module (`_query_run_at_halt`'s way);
# `GD->initialised` is `gd.initialised`. Before the system is initialised the license is put at the head of the list `registerForeignLicenses` reads.
"Register the license restrictions that apply to the module `module_id`: call `system:license(license, module_id)` once the system is initialised, else remember them (pl-fli.c)."
function PL_license(
    gd::PL_global_data{T}, ld::PL_local_data{T}, license::String, module_id::String
)::Nothing where {T}
    if gd.initialised
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            pred = lookupProcedure(mk_sym(T, Symbol("license")), 2, MODULE_system(gd))
            av = PL_new_term_refs(ld, 2)

            PL_put_atom(ld, av, mk_sym(T, Symbol(license)))
            PL_put_atom(ld, av + 1, mk_sym(T, Symbol(module_id)))

            PL_call_predicate(gd, ld, nothing, PL_Q_NORMAL, pred, av)

            PL_discard_foreign_frame(ld, fid)
        end
    else
        pushfirst!(gd.foreign_pre_registered_licenses, ForeignLicense(license, module_id))
    end
    return nothing
end

# PORT: pl-fli.c registerForeignLicenses
# DIVERGES: the database and local data are arguments; `remove_string` and `freeHeap` are the garbage collector's.
"Register, through `PL_license`, every license kept before the system was initialised, the latest registration first, and forget them (pl-fli.c)."
function registerForeignLicenses(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    pending = copy(gd.foreign_pre_registered_licenses)
    for l in pending
        PL_license(gd, ld, l.license_id, l.module_id)
    end
    empty!(gd.foreign_pre_registered_licenses)
    return nothing
end

# ── registering a foreign predicate: notify_registered_foreign, bindForeign (pl-fli.c; FILESEX-1) ──
# Reached from a static extension's install function (src/pl-load.jl).
# PORT: pl-fli.c notify_registered_foreign
# DIVERGES: `_PL_predicate` would make the hook's procedure where there is none and the call then fails ("note that the hook may not be
# defined"); here such a call is skipped. `GD->initialised` is `_system_initialised(gd)` (src/pl-init.jl).
"Call `system:'\$foreign_registered'(Module, Head)` for the foreign predicate `name/arity` bound in `m` (pl-fli.c)."
function notify_registered_foreign(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Nothing where {T}
    _system_initialised(gd) || return nothing                   # if ( GD->initialised )
    sys = MODULE_system(gd)
    proc = isCurrentProcedure(sym_key(mk_sym(T, Symbol("\$foreign_registered"))), 2, sys)
    proc === nothing && return nothing
    cid = PL_open_foreign_frame(ld)
    cid == 0 && return nothing
    argv = PL_new_term_refs(ld, 2)
    PL_put_atom(ld, argv, m.atom)                               # PL_put_atom(argv+0, m->name)
    fd = lookupVolatileFunctor(ld, _atom_word!(ld, name), arity)    # def->functor->functor: `argv + 1` keeps it
    PL_put_functor(ld, argv + 1, fd) &&
        PL_call_predicate(gd, ld, sys, PL_Q_NODEBUG, proc, argv)    # failure ignored
    PL_discard_foreign_frame(ld, cid)
    return nothing
end

# PORT: pl-fli.c bindForeign
# DIVERGES: the function is its index in a dispatch table (`index`, src/pl-ext.jl), `flags` the `PL_FA_*`
# of the registration; `PL_linger` keeps C memory another thread may still read, which Julia's
# GC does; the refusal's warning goes through `warning`.
"Define the foreign predicate `name/arity` in `m` with dispatch index `index` (pl-fli.c `bindForeign`)."
function bindForeign!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, name::String, arity::Int,
    index::Int, flags::UInt8
)::Union{Nothing, Procedure{T}} where {T}
    aname = mk_sym(T, Symbol(name))
    proc = lookupProcedureToDefine(gd, ld, aname, arity, m)
    if proc === nothing
        warning(
            gd, ld,
            "PL_register_foreign(): attempt to redefine a system predicate: $(m.atom):$name/$arity"
        )
        return nothing
    end
    def = proc.definition
    if def.module_ != m.index || _impl_any_defined(def)
        abolishProcedure!(gd, ld, proc, m)
        def = proc.definition
    end

    if (def.flags & P_FOREIGN) != 0 && def.impl_foreign_function == 0   # ison(def, P_FOREIGN): predefined from saved state
        def.impl_foreign_function = index
    else
        def.impl_foreign_function = index
        def.flags &= ~(
            P_DYNAMIC | P_TRANSACT | P_THREAD_LOCAL | P_TRANSPARENT | P_NONDET | P_VARARG
        )
        def.flags |= (P_FOREIGN | TRACE_ME)
    end

    if m.index == MODULE_system(gd).index || SYSTEM_MODE(ld)
        set(def, (P_LOCKED | HIDE_CHILDS))
    end

    (flags & PL_FA_NOTRACE) != 0 && clear(def, TRACE_ME)
    (flags & PL_FA_TRANSPARENT) != 0 && set(def, P_TRANSPARENT)
    (flags & PL_FA_NONDETERMINISTIC) != 0 && set(def, P_NONDET)
    (flags & PL_FA_VARARGS) != 0 && set(def, P_VARARG)
    (flags & PL_FA_SIG_ATOMIC) != 0 && set(def, P_SIG_ATOMIC)

    createForeignSupervisor!(def, index, ld)
    notify_registered_foreign(gd, ld, aname, arity, m)

    return proc
end

# PORT: pl-fli.c bindExtensions
# DIVERGES: the table `ext` is a tuple of `PL_extension`s (its length ends it, no NULL entry), entry `k` bound with dispatch
# index `first + k` (as `registerBuiltins!` numbers a table: the function itself has no address to look up); the database and
# local data are arguments, the module is a name (`nothing` for upstream's NULL: `resolveModule`'s).
"Bind every entry of the registration table `ext` as a foreign predicate of the module named `module_`, entry `k` at dispatch index `first + k` (pl-fli.c)."
function bindExtensions(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::Union{Nothing, String},
    ext::Tuple, first::Int
)::Nothing where {T}
    m = resolveModule(gd, ld, module_)                          # Module m = resolveModule(module)
    for (k, (name, arity, flags)) in enumerate(_extension_sigs(ext))
        bindForeign!(gd, ld, m, name, arity, first + k, flags)  # bindForeign(m, ext->predicate_name, ext->arity, ext->function, ext->flags)
    end
    return nothing
end

# PORT: pl-fli.c PL_context
# SYNC: 11.1.0 77c3148da
# DIVERGES: the database is `_query_gd(ld)`'s; the module is the module table's record (`resolveModule`'s answer for no name).
"The context module of the running frame (the module `user` outside a frame) (pl-fli.c)."
function PL_context(ld::PL_local_data{T})::module_t{T} where {T}
    return pinnedContextModule(_query_gd(ld), ld, ld.environment_frame)
end

# PORT: pl-fli.c PL_new_module
# DIVERGES: the database is `_query_gd(ld)`'s.
"The module named by the atom `name`, created if there is none (pl-fli.c)."
function PL_new_module(ld::PL_local_data{T}, name::T)::module_t{T} where {T}
    return lookupModule(_query_gd(ld), name)                # lookupModule(name)
end

# PORT: pl-fli.c PL_pred
# DIVERGES: the functor is its word, the module the module table's record
# (`nothing` for upstream's NULL: the context module).
"The predicate of the functor `functor` in the module `module_` (the context module for `nothing`), created if there is none (pl-fli.c)."
function PL_pred(
    ld::PL_local_data{T}, functor::word, module_::Union{Nothing, module_t{T}}
)::Procedure{T} where {T}
    valid_functor_t(ld, functor)                        # valid_functor_t(functor)
    arity = arityFunctor(ld.functors, functor)          # arityFunctor(functor)
    if arity < 0 || arity > MAXARITY
        PL_api_error_noreturn(ld, "invalid arity $arity (out of range)")
    end
    m = module_ === nothing ? PL_context(ld) : module_      # if ( module == NULL ) module = PL_context()
    name = _atom_value(ld, nameFunctor(ld.functors, functor))
    return lookupProcedure(name, arity, m)              # lookupProcedure(functor, module)
end

# PORT: pl-fli.c PL_predicate
# DIVERGES: the name and the module name are Julia strings (upstream: UTF-8 `char *`), `nothing` for a NULL module name (the
# context module); a string that is no valid UTF-8 is upstream's `PL_new_atom_mbchars` failure; the atoms need no `PL_unregister_atom`.
"The predicate `module:name/arity`, created if there is none; the module defaults to the context module (pl-fli.c)."
function PL_predicate(
    ld::PL_local_data{T}, name::AbstractString, arity::Int,
    module_::Union{Nothing, AbstractString}
)::Procedure{T} where {T}
    if arity < 0 || arity > MAXARITY
        PL_api_error_noreturn(ld, "invalid arity $arity (out of range)")
    end
    isvalid(String, name) ||
        PL_api_error_noreturn(
            ld, "invalid predicate name $(name) (invalid UTF-8)"
        )
    f = PL_new_functor_sz(ld, mk_sym(T, Symbol(name)), arity)    # lookupFunctorDef(a, arity)
    if module_ !== nothing
        isvalid(String, module_) ||
            PL_api_error_noreturn(
                ld, "invalid module name $(module_) (invalid UTF-8)"
            )
        m = PL_new_module(ld, mk_sym(T, Symbol(module_)))   # m = lookupModule(a)
    else
        m = PL_context(ld)                                  # m = PL_context()
    end
    return PL_pred(ld, f, m)                                # PL_pred(f, m)
end

# PORT: pl-fli.c PL_predicate_info
# DIVERGES: the database is an argument (the definition holds its module as an index into `gd.modules`); returns
# `(name, arity, module)` where upstream writes `*name`, `*arity` and `*m` (each optional) and returns true.
"The `(name, arity, module)` of the predicate `pred`: its functor's name and arity, and the module of its definition (pl-fli.c)."
function PL_predicate_info(
    gd::PL_global_data{T}, pred::Procedure{T}
)::Tuple{T, Int, module_t{T}} where {T}
    def = pred.definition                                       # Definition def = pred->definition
    return (def.name, def.arity, gd.modules[def.module_])       # def->functor->name, def->functor->arity, def->module
end

# ── the API checks (pl-fli.c `#if O_VALIDATE_API`; FLIGAP1) ──
# The kernel is the build WITH `O_VALIDATE_API` (src/os/pl-prologflag.jl, the `validate_api` flag). The `valid_*_t` macros of pl-fli.h
# (`validateAPI()` and the `check_*` call) are in the `_api` stubs below and in the functions upstream has in one form only; the LD
# forms the kernel's own ports call have none, as upstream. These are the checks themselves; an invalid argument ends the process (`PL_api_error`, src/pl-init.jl).

# PORT: pl-fli.c in_foreign_argv
# DIVERGES: the local data is an argument; a position is an index into the slots, a frame an index into `ld.frames`; `ison(fr->predicate,
# P_FOREIGN)` reads the definition's flags (a frame without a predicate has none to read).
"Whether the position `p` is one of the arguments of a running foreign predicate's frame (pl-fli.c)."
function in_foreign_argv(ld::PL_local_data{T}, p::Int)::Bool where {T}
    fr = ld.environment_frame
    while fr != 0                                           # for(fr = environment_frame; fr; fr = parentFrame(fr))
        f = ld.frames[fr]
        def = f.predicate
        if def !== nothing && (def.flags & P_FOREIGN) != 0  # ison(fr->predicate, P_FOREIGN)
            arity = def.arity                               # fr->predicate->functor->arity
            p >= argFrameP(f.base, 0) && p < argFrameP(f.base, arity) && return true
        end
        f.base < p && break                                 # if ( (Word)fr < p ) break
        fr = parentFrame(ld, fr)
    end
    return false
end

# ── the API checks of `O_VALIDATE_API` (PORT-NEXT10) ─────────────────────────────────────────────────────────────────
# `check_term_t`, `check_user_term_t`, `check_functor_t`, `check_atom_t` and `check_dict_key` are what upstream's
# `valid_term_t()` & co. (pl-fli.h) call when the `validate_api` flag is set; they sit in pl-fli.c under `#if O_VALIDATE_API`.
# The `validateAPI` gate and the `valid_*` checks (the macros of pl-fli.h) are below; the `_api` stubs call them, and the functions
# upstream has in one form only call them themselves. A bad
# handle ends the process through `PL_api_error()` (pl-init.c `vsysError("API", ...)`), as upstream. The functions that call a check
# go on after it, so where the host has switched the process end off the check throws `ProcessEnded` (`PL_api_error_noreturn`, src/pl-init.jl).

# PORT: pl-fli.c in_query_arguments
# DIVERGES: the local data is an argument; a query frame is an index into `ld.queries`, its frame `qf.frame` an index into `ld.frames`
# (a frame without a predicate has no arguments to be in). The bound is `p > argFrameP(fr, 0)`, strict, as upstream's.
"Whether the position `p` is one of the arguments of a query's initial frame (pl-fli.c)."
function in_query_arguments(ld::PL_local_data{T}, p::Int)::Bool where {T}
    q = ld.query
    while q != 0                                            # for(QueryFrame qf = LD->query; qf; qf=qf->parent)
        qf = ld.queries[q]
        f = ld.frames[qf.frame]                             # LocalFrame fr = &qf->frame
        def = f.predicate
        if def !== nothing && p > argFrameP(f.base, 0)
            p < argFrameP(f.base, def.arity) && return true
        end
        q = qf.parent
    end
    return false
end

# PORT: pl-fli.c check_term_t
# DIVERGES: the local data is an argument; `valTermRef(t)` is the position `t`, `onStack(local, p)` is `0 <= p < ld.lTop`
# (pl-incl.h:2592: below the TOP, not the max, which `trim_stack` can leave below the top); the freed marker is the built-in atom word `ATOM_term_t_free` in the slot (see `PL_free_term_ref`); the error is
# `PL_api_error` with the text formatted here.
"End the process with an API error unless the term reference `t` is in range, not freed, and in a foreign argument vector, a foreign frame or a query's arguments (pl-fli.c)."
function check_term_t(ld::PL_local_data{T}, t::Int)::Nothing where {T}
    p = t                                                   # Word p = valTermRef(t)
    if !(p >= 0 && p < ld.lTop)                             # !onStack(local, p)
        PL_api_error_noreturn(ld, "invalid term_t $t (out of range)")
    end
    if ld.slots[p + 1] == word(builtin_atom("term_t_free")) # *p == ATOM_term_t_free
        PL_api_error_noreturn(ld, "invalid term_t $t (freed)")
    end

    (in_foreign_argv(ld, p) || in_foreign_frame(ld, p) != 0 || in_query_arguments(ld, p)) &&
        return nothing

    PL_api_error_noreturn(ld, "invalid term_t $t (not in any foreign frame)")
end

# PORT: pl-fli.c check_user_term_t
# DIVERGES: see `check_term_t`.
"End the process with an API error unless the term reference `t` is in range, not freed, and in a foreign frame (pl-fli.c)."
function check_user_term_t(ld::PL_local_data{T}, t::Int)::Nothing where {T}
    p = t                                                   # Word p = valTermRef(t)
    if !(p >= 0 && p < ld.lTop)                             # !onStack(local, p)
        PL_api_error_noreturn(ld, "invalid term_t $t (out of range)")
    end
    if ld.slots[p + 1] == word(builtin_atom("term_t_free")) # *p == ATOM_term_t_free
        PL_api_error_noreturn(ld, "invalid term_t $t (freed)")
    end

    in_foreign_frame(ld, p) != 0 && return nothing

    PL_api_error_noreturn(ld, "invalid term_t $t (not in any foreign frame)")
end

# PORT: pl-fli.c check_functor_t
# DIVERGES: a functor is the pair `(name, arity)` the API takes (see
# `PL_get_functor`); upstream's three tests (the tag, the index below
# `GD->functors.highest`, `VALID_F`) are tests of a word naming a table record: here the pair is checked for its parts, the name an
# atom and the arity in `0:MAXARITY`; a pair has no record to be freed.
"End the process with an API error unless `f` is a functor pair: an atom and an arity in range (pl-fli.c)."
function check_functor_t(ld::PL_local_data{T}, f::Tuple{T, Int})::Nothing where {T}
    isAtom(f[1]) || PL_api_error_noreturn(ld, "invalid functor_t $f (bad tag)")
    (f[2] < 0 || f[2] > MAXARITY) &&
        PL_api_error_noreturn(ld, "invalid functor_t $f (out of range)")
    return nothing
end

# The word form of `check_functor_t` (`atom_t`/`functor_t` as the cell's word), used by the `valid_*` gates of the `_api` stubs below.
"Check that the word `f` is a valid functor handle (pl-fli.c)."
function check_functor_t(ld::PL_local_data{T}, f::word)::Nothing where {T}
    if !isFunctor(f)
        PL_api_error_noreturn(ld, "invalid functor_t $(f) (bad tag)")
    end
    index = indexFunctor(f)
    functors = ld.functors
    if index > functors.highest
        PL_api_error_noreturn(ld, "invalid functor_t $(f) (out of range)")
    end
    fd = nothing
    if index >= 1
        idx = MSB(index)
        blk = idx + 1 <= length(functors.array) ? functors.array[idx + 1] : nothing
        i = index - (1 << idx) + 1
        if blk !== nothing && i <= length(blk)
            fd = blk[i]
        end
    end
    if fd === nothing || !FUNCTOR_IS_VALID(fd.flags)    # !ison(fd, VALID_F)
        PL_api_error_noreturn(ld, "invalid functor_t $(f) (no valid functor at this index)")
    end
    return nothing
end

# PORT: pl-fli.c check_atom_t
# DIVERGES: an atom is a value of the term type (a symbol, or a non-text blob), not a tagged word: the tag test is `isAtom`; the index
# range and the reference count of the record (`ATOM_IS_VALID`, `ATOM_PRE_DESTROY_REFERENCE`) have no case, the table makes the
# record of a symbol at its first use and no atom is destroyed.
"End the process with an API error unless `a` is an atom (pl-fli.c)."
function check_atom_t(ld::PL_local_data{T}, a::T)::Nothing where {T}
    isAtom(a) || PL_api_error_noreturn(ld, "invalid atom_t $a (bad tag)")
    return nothing
end

# The word form of `check_atom_t` (`atom_t`/`functor_t` as the cell's word), used by the `valid_*` gates of the `_api` stubs below.
"Check that the word `a` is a valid atom handle (pl-fli.c)."
function check_atom_t(ld::PL_local_data{T}, a::word)::Nothing where {T}
    if !isAtomW(a)
        PL_api_error_noreturn(ld, "invalid atom_t $(a) (bad tag)")
    end
    index = indexAtom(a)
    atoms = ld.atoms
    if index > (@atomic atoms.highest)
        PL_api_error_noreturn(ld, "invalid atom_t $(a) (out of range)")
    end
    atm = nothing
    if index >= 1
        idx = MSB(index)
        blk = if idx + 1 <= length(atoms.array.blocks)
            (@atomic atoms.array.blocks[idx + 1])
        else
            nothing
        end
        i = index - (1 << idx) + 1
        if blk !== nothing && i <= length(blk) && isassigned(blk, i)
            atm = blk[i]
        end
    end
    # ATOM_PRE_DESTROY_REFERENCE is (ATOM_DESTROY_REFERENCE|ATOM_RESERVED_REFERENCE) (pl-incl.h:1440)
    if atm === nothing || (
        !ATOM_IS_VALID(@atomic atm.references) &&
        (@atomic atm.references) != (ATOM_DESTROY_REFERENCE | ATOM_RESERVED_REFERENCE)
    )
        PL_api_error_noreturn(ld, "invalid atom_t $(a) (no valid atom at this index)")
    end
    return nothing
end

# PORT: pl-fli.c check_dict_key
# (as upstream: a tagged integer is checked as an atom, which fails; the C test reads `isTaggedInt(a)`, not its negation.)
"End the process with an API error for a dict key that is a tagged integer, as `check_atom_t` does for one (pl-fli.c)."
function check_dict_key(ld::PL_local_data{T}, a::T)::Nothing where {T}
    isTaggedInt(a) && check_atom_t(ld, a)
    return nothing
end

# ── RESET: the hooks `PL_abort_hook` registers for a thread (pl-fli.c; FLIGAP1) ──
# DIVERGES (the group): a hook is a Julia function, the C hook type (`void (*)(void)`) a function of no argument; the list is
# `ld.fli_unwind_hooks`, a vector oldest first, where upstream chains one heap record per hook, with a head and a tail (pl-fli.c:5446-5452)
# (no `allocHeapOrHalt`, no `freeHeap`). A hook is called through `Base.invokelatest`: the callee is unknown at compile time, as
# upstream's indirect call is (see the JET note in evidence/FLIGAP1/handoff.md). The identity of a hook is `===`.

# PORT: pl-fli.c PL_abort_hook
"Add `func` to the end of the hooks `PL_abort_hook` registers for this thread, which `resetForeign` calls (pl-fli.c)."
function PL_abort_hook(ld::PL_local_data{T}, func::Function)::Nothing where {T}
    push!(ld.fli_unwind_hooks, func)                        # append at the tail (pl-fli.c:5461-5465)
    return nothing
end

# PORT: pl-fli.c cleanAbortHooks
"Free the unwind hooks of the thread whose local data is `ld` (pl-fli.c)."
function cleanAbortHooks(ld::PL_local_data{T})::Nothing where {T}
    empty!(ld.fli_unwind_hooks)                             # freeHeap each; empty chain (pl-fli.c:5475-5479)
    return nothing
end

# PORT: pl-fli.c PL_abort_unhook
"Remove the oldest unwind hook that is `func`: true when there was one (pl-fli.c)."
function PL_abort_unhook(ld::PL_local_data{T}, func::Function)::Bool where {T}
    hooks = ld.fli_unwind_hooks
    for i in eachindex(hooks)                               # for(; h; h = h->next)
        if hooks[i] === func                                # h->function == func
            deleteat!(hooks, i)                             # unlink h, keep head and tail (pl-fli.c:5493-5497)
            return true
        end
    end
    return false
end

# PORT: pl-fli.c resetForeign
# DIVERGES: the group's (above). A hook that adds a hook is called for it too, as the chain is walked while it grows.
"Call every unwind hook of this thread, oldest first (pl-fli.c)."
function resetForeign(ld::PL_local_data{T})::Nothing where {T}
    hooks = ld.fli_unwind_hooks
    i = 1
    while i <= length(hooks)                                # for(; h; h = h->next)
        Base.invokelatest(hooks[i])                         # (*h->function)()
        i += 1
    end
    return nothing
end

# ── FOREIGN INITIALISE: the initialise hooks of the database (pl-fli.c; FLIGAP1) ──
# DIVERGES (the group): a `PL_initialise_hook_t` (`void (*)(int argc, char **argv)`) is a Julia function of `(argc::Int,
# argv::Vector{String})`; the list is `gd.foreign_initialise_hooks`, a vector oldest first (upstream: `GD->foreign.initialise_head`, a
# malloc'ed chain, `outOfCore()` on failure). A hook is called through `Base.invokelatest` as above.

# PORT: pl-fli.c PL_initialise_hook
"Add `func` to the end of the initialise hooks, unless it is there already (pl-fli.c)."
function PL_initialise_hook(gd::PL_global_data{T}, func::Function)::Nothing where {T}
    hooks = gd.foreign_initialise_hooks
    for h in hooks                                          # for(; h; h = h->next)
        h === func && return nothing                        # already there
    end
    push!(hooks, func)                                      # initialise_tail->next = h; initialise_tail = h
    return nothing
end

# PORT: pl-fli.c initialiseForeign
# DIVERGES: `argc` is the length of `argv` (the program's arguments, `GD->cmdline.os_argv`).
"Call every initialise hook with the program's arguments, oldest first (pl-fli.c)."
function initialiseForeign(gd::PL_global_data{T}, argv::Vector{String})::Nothing where {T}
    hooks = gd.foreign_initialise_hooks
    i = 1
    while i <= length(hooks)                                # for(; h; h = h->next)
        Base.invokelatest(hooks[i], length(argv), argv)     # (*h->function)(argc, argv)
        i += 1
    end
    return nothing
end

# PORT: pl-fli.c cleanupInitialiseHooks
"Free the initialise hooks (pl-fli.c)."
function cleanupInitialiseHooks(gd::PL_global_data{T})::Nothing where {T}
    empty!(gd.foreign_initialise_hooks)                     # free(h) for each; initialise_head = initialise_tail = NULL
    return nothing
end

# ── REGISTERING FOREIGNS: the extension registration of pl-fli.c (FLIGAP1) ──
# DIVERGES (the group): a foreign predicate's function is an entry of a dispatch table and is named by its INDEX (`impl_foreign_function`,
# src/pl-ext.jl: the table is a compile-time tuple, a Julia function has no address to look up), so each of these takes the index where
# upstream takes `Func f` (an extension table: its first index, entry `k` at `first + k`, see `bindExtensions`). The database is
# complete before a user can register (`PL_global_data{T}()` is a copy of the booted template), so `extensions_loaded` is always true:
# the other branch (`rememberExtensions`, the chain bound by `initBuildIns` after the system predicates, `cleanupExtensions`) has no
# case and no code yet.

# PORT: pl-fli.c PL_register_extensions_in_module
"Bind the foreign predicates of the registration table `e`, entry `k` at dispatch index `first + k`, in the module named `module_` (pl-fli.c)."
function PL_register_extensions_in_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::Union{Nothing, String}, e::Tuple,
    first::Int
)::Nothing where {T}
    bindExtensions(gd, ld, module_, e, first)               # if ( extensions_loaded ) bindExtensions(module, e)
    return nothing
end

# PORT: pl-fli.c PL_register_extensions
"Bind the foreign predicates of the registration table `e` in the context module (pl-fli.c)."
function PL_register_extensions(
    gd::PL_global_data{T}, ld::PL_local_data{T}, e::Tuple, first::Int
)::Nothing where {T}
    return PL_register_extensions_in_module(gd, ld, nothing, e, first)   # PL_register_extensions_in_module(NULL, e)
end

# PORT: pl-fli.c PL_load_extensions
# (deprecated upstream)
"The deprecated name of `PL_register_extensions` (pl-fli.c)."
function PL_load_extensions(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ext::Tuple, first::Int
)::Nothing where {T}
    return PL_register_extensions_in_module(gd, ld, nothing, ext, first)  # PL_register_extensions_in_module(NULL, ext)
end

# PORT: pl-fli.c register_foreignv
# DIVERGES: the group's, and `args` (the `va_list`: one `char *`, the meta-predicate spec, read only for `PL_FA_META`) is `meta`.
"Bind the foreign predicate `name/arity` at dispatch index `index` in the module named `module_`, with the spec `meta` for `PL_FA_META`; false where it was refused (pl-fli.c)."
function register_foreignv(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::Union{Nothing, String},
    name::String,
    arity::Int, index::Int, flags::UInt8, meta::Union{Nothing, String}
)::Bool where {T}
    m = resolveModule(gd, ld, module_)                      # Module m = resolveModule(module)
    p = bindForeign!(gd, ld, m, name, arity, index, flags)  # predicate_t p = bindForeign(m, name, arity, f, flags)

    if p !== nothing && (flags & PL_FA_META) != 0
        meta === nothing &&
            error("PL_register_foreign(): PL_FA_META needs a meta-predicate spec")   # no C site: `va_arg` reads whatever is there
        PL_meta_predicate(ld, p, meta)                      # PL_meta_predicate(p, va_arg(args, char*))
    end

    return p !== nothing                                    # return (p != NULL)
end

# PORT: pl-fli.c PL_register_foreign_in_module
"Bind the foreign predicate `name/arity` at dispatch index `index` in the module named `module_` (pl-fli.c)."
function PL_register_foreign_in_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::Union{Nothing, String},
    name::String,
    arity::Int, index::Int, flags::UInt8, meta::Union{Nothing, String}=nothing
)::Bool where {T}
    return register_foreignv(gd, ld, module_, name, arity, index, flags, meta)
end

# PORT: pl-fli.c PL_register_foreign
"Bind the foreign predicate `name/arity` at dispatch index `index` in the context module (pl-fli.c)."
function PL_register_foreign(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::String, arity::Int, index::Int,
    flags::UInt8, meta::Union{Nothing, String}=nothing
)::Bool where {T}
    return register_foreignv(gd, ld, nothing, name, arity, index, flags, meta)   # register_foreignv(NULL, name, arity, f, flags, args)
end

# ── INIT (pl-fli.c; FLIGAP1) ──
# PORT: pl-fli.c initForeign
# DIVERGES: the atom table is an argument (see `initUCSAtoms`). `setupProlog` calls it once the built-in atoms exist (pl-setup.c:120);
# `PL_register_blob_type` of a registered type answers the registration it has, so a second call changes nothing.
"Initialise the foreign interface: register the wide-text atom blob type (pl-fli.c)."
function initForeign(atoms::atoms_t)::Nothing
    initUCSAtoms(atoms)                                     # initUCSAtoms()
    return nothing
end

# ── state, actions, queries, version (FLI-API16): SP_set_state, SP_get_state, PL_action, PL_query, PL_version_info (pl-fli.c) ──

# PORT: pl-fli.c SP_set_state
# (swipl-devel 18168e62, src/pl-fli.c:1115-1120)
# DIVERGES: the local data is an argument (upstream's `GET_LD`).
"Store the Quintus/SICStus state `state` in the engine `ld` (`LD->fli.SP_state`, pl-fli.c)."
function SP_set_state(ld::PL_local_data, state::Int)::Nothing
    ld.fli_SP_state = state                             # LD->fli.SP_state = state
    return nothing
end

# PORT: pl-fli.c SP_get_state
# (swipl-devel 18168e62, src/pl-fli.c:1123-1128)
# DIVERGES: the local data is an argument (upstream's `GET_LD`).
"The Quintus/SICStus state stored in the engine `ld` (0 until `SP_set_state`; pl-fli.c)."
function SP_get_state(ld::PL_local_data)::Int
    return ld.fli_SP_state                              # return LD->fli.SP_state
end

# ORIGINAL (FLI-API16): pl-stream.c `Sfputs` (:2395-2402), which `PL_action(PL_ACTION_WRITE, ...)` calls: every byte of the text up to
# the first 0 is one code point (`*q&0xff`, so UTF-8 bytes are Latin-1 characters) written by `Sputcode`; 0, or -1 (`EOF`) on an
# error. DIVERGES: `nothing` for a missing stream is -1.
function _fli_sfputs(s::Union{Nothing, IOSTREAM}, text::AbstractString)::Int
    s === nothing && return -1
    for b in codeunits(text)
        b == 0x00 && break                                  # for( ; *q; q++)
        Sputcode(Int(b), s) < 0 && return -1                # if ( Sputcode(*q&0xff, s) < 0 ) return EOF
    end
    return 0
end

# PORT: pl-fli.c PL_action
# (swipl-devel 18168e62, src/pl-fli.c:5934-6039)
# DIVERGES: (a) the database, the local data and the varargs are arguments (`args...`: the one `int` or `char *` an action
# takes); the text of WRITE is a `String`. (b) PL_ACTION_BACKTRACE: `Serror` is the engine's (`Serror(ld)`). (c) PL_ACTION_GUIAPP:
# `GD->os.gui_app` is `gd.os_gui_app`; its one reader is pl-nt.c's `hasConsole`, which takes the value as an argument (src/pl-nt.jl).
# (d) PL_ACTION_TRADITIONAL is `setTraditional!` (src/pl-init.jl), which refuses a finished SWI-7 database (owner R2 LB7).
# (e) PL_GMP_SET_ALLOC_FUNCTIONS: `GD->gmp.initialised` is always true once a database exists (`initGMP` runs
# in `setupProlog`, pl-setup.c:166): false, as upstream's else-branch. (f) PL_ACTION_ATTACH_CONSOLE is `attachConsole()`
# (pl-thread.c:7027, the O_PLMT build the pin is) written in place. (g) The default arm is `sysError`; where the seam
# returns, the answer is false.
"""
    PL_action(gd, ld, action, args...) -> Bool

Perform `action` (`PL_ACTION_*`, `PL_GMP_SET_ALLOC_FUNCTIONS`): TRACE and DEBUG switch the modes, BACKTRACE (`depth`), BREAK runs a nested
toplevel, HALT (`status`) halts, the action after it raises `unwind(abort)`, WRITE (`text`) and FLUSH go to the current output, ATTACH_CONSOLE calls
`user:attach_console/0`; any other action is a system error (pl-fli.c).
"""
function PL_action(
    gd::PL_global_data{T}, ld::PL_local_data{T}, action::Int, args...
)::Bool where {T}
    rval = true

    if action == PL_ACTION_TRACE
        rval = tracemode(ld, true, nothing)                 # rval = (bool)pl_trace()
    elseif action == PL_ACTION_DEBUG
        debugmode(ld, true, nothing, DBG_ALL)               # debugmode(NULL, true, NULL, DBG_ALL)
    elseif action == PL_ACTION_BACKTRACE
        depth = Int(args[1])                                # int a = va_arg(args, int)
        if ld.gc.status.active                              # gc_status.active
            _fli_stream_text(
                Serror(ld),
                "\n[Cannot print stack while in $(ld.gc.stats.totals.collections)-th garbage collection]\n"
            )
            rval = false
        elseif gd.bootsession || !gd.initialised            # GD->bootsession || !GD->initialised
            _fli_stream_text(Serror(ld), "\n[Cannot print stack while initialising]\n")
            rval = false
        else
            PL_backtrace(ld, depth, 0)                      # PL_backtrace(a, 0)
        end
    elseif action == PL_ACTION_BREAK
        rval = pl_break(gd, ld)                             # rval = (bool)pl_break()
    elseif action == PL_ACTION_HALT
        PL_halt(gd, ld, Int(args[1]))                       # PL_halt(a)
        rval = false
    elseif action == PL_ACTION_ABORT
        rval = abortProlog(ld)                              # rval = abortProlog()
    elseif action == PL_ACTION_GUIAPP
        gd.os_gui_app = Int(args[1])                        # GD->os.gui_app = guiapp
    elseif action == PL_ACTION_TRADITIONAL              # KEPT (S13REFUS2): the reason is in `setTraditional!`
        setTraditional!(gd)                                 # setTraditional() (refuses a finished SWI-7 database)
    elseif action == PL_ACTION_WRITE
        rval = _fli_sfputs(Scurout(ld), args[1]) == 0       # rval = Sfputs(s, Scurout) == 0
    elseif action == PL_ACTION_FLUSH
        out = Scurout(ld)
        rval = out !== nothing && Sflush(out) == 0          # rval = Sflush(Scurout) == 0
    elseif action == PL_ACTION_ATTACH_CONSOLE
        fid = PL_open_foreign_frame(ld)                     # attachConsole() (pl-thread.c:7027)
        pred = PL_predicate(ld, "attach_console", 0, "user")
        rval = PL_call_predicate(gd, ld, nothing, PL_Q_NODEBUG, pred, 0)
        PL_discard_foreign_frame(ld, fid)
    elseif action == PL_GMP_SET_ALLOC_FUNCTIONS
        rval = false                                        # GD->gmp.initialised is true: `else { rval = false; }`
    else
        sysError(gd, ld, "PL_action(): Illegal action: $action")
        rval = false
    end

    return rval
end

# PORT: pl-fli.c PL_query
# (swipl-devel 18168e62, src/pl-fli.c:6045-6098)
# DIVERGES: (a) the database and the local data are arguments. (b) PL_QUERY_ARGV: C's `char **` cast to `intptr_t` is the
# vector itself here, `gd.cmdline.appl_argv` (no copy, no terminating NULL: its length is PL_QUERY_ARGC, `GD->cmdline.appl_argc`),
# so the return type is `Union{Int, Vector{String}}`. (c) PL_QUERY_GETC: `ttytab` is `gd.os_tty.tab`; -1 where the engine has no
# standard input (`nothing`). (d) PL_QUERY_ENCODING: the engine is always there (no `PL_local_data` of a main thread to fall back on).
# (e) The O_PLMT branch of PL_QUERY_MAX_THREADS. (f) The default arm is `sysError`; where the seam returns, 0.
"""
    PL_query(gd, ld, query) -> Union{Int, Vector{String}}

Information about the system: `PL_QUERY_ARGC`, `PL_QUERY_ARGV` (the argument vector), `PL_QUERY_MAX_TAGGED_INT` and `_MIN_`, `PL_QUERY_GETC`, `PL_QUERY_VERSION`,
`PL_QUERY_MAX_THREADS`, `PL_QUERY_ENCODING`, `PL_QUERY_USER_CPU` (milliseconds), `PL_QUERY_HALTING`; 0 for `_MAX_INTEGER` and
`_MIN_INTEGER` (not representable); any other query is a system error (pl-fli.c).
"""
function PL_query(
    gd::PL_global_data{T}, ld::PL_local_data{T}, query::Int
)::Union{Int, Vector{String}} where {T}
    if query == PL_QUERY_ARGC
        return length(gd.cmdline.appl_argv)                 # (intptr_t) GD->cmdline.appl_argc
    elseif query == PL_QUERY_ARGV
        return gd.cmdline.appl_argv                         # (intptr_t) GD->cmdline.appl_argv
    elseif query == PL_QUERY_MAX_INTEGER || query == PL_QUERY_MIN_INTEGER
        return 0                                            # return false; /* cannot represent (anymore) */
    elseif query == PL_QUERY_MAX_TAGGED_INT
        return PLMAXTAGGEDINT                               # (SIZEOF_WORD > SIZEOF_VOIDP is false)
    elseif query == PL_QUERY_MIN_TAGGED_INT
        return PLMINTAGGEDINT
    elseif query == PL_QUERY_GETC
        s = Sinput(ld)
        s === nothing && return -1
        PopTty(gd, ld, s, gd.os_tty.tab, false)             # restore terminal mode
        return Sgetc(s)                                     # (intptr_t) Sgetchar(): normal reading
    elseif query == PL_QUERY_VERSION
        return PLVERSION
    elseif query == PL_QUERY_MAX_THREADS
        _Serror_warning(ld, "PL_query(PL_QUERY_MAX_THREADS) is no longer supported\n")    # Sdprintf(...)
        return 100000
    elseif query == PL_QUERY_ENCODING
        return Int(ld.encoding)                             # return LD->encoding
    elseif query == PL_QUERY_USER_CPU
        return trunc(Int, CpuTime(ld, CPU_USER) * 1000.0)       # (intptr_t)(cpu*1000.0)
    elseif query == PL_QUERY_HALTING
        return gd.halt_cleaning != CLN_NORMAL ? 1 : 0       # (GD->halt.cleaning != CLN_NORMAL)
    end

    sysError(gd, ld, "PL_query: Illegal query: $query")
    return 0
end

# The word form of `check_dict_key` (`atom_t`/`functor_t` as the cell's word), used by the `valid_*` gates of the `_api` stubs below.
"Check a dict key word: an atom handle is checked, a small integer is not (pl-fli.c)."
function check_dict_key(ld::PL_local_data{T}, a::word)::Nothing where {T}
    if isTaggedIntW(a)
        check_atom_t(ld, a)
    end
    return nothing
end

# ---- pl-fli.h: the gate of the checks (`validateAPI` and the `valid_*` macros; FLI2 piece P0) ----
# Upstream's stubs (the `API_STUB` functions of pl-fli.c) call `valid_term_t(t)` & co. first; each is a macro that runs the
# `check_*` function above only when the Prolog flag `validate_api` is set (pl-fli.h:130-152, `O_VALIDATE_API` build). The flag
# is a bit of the local data's mask (`PLFLAG_VALIDATE_API`); with it clear the macros do nothing at all.

# PORT: pl-fli.h validateAPI
# DIVERGES: the local data is an argument (upstream's `LD`), the macro a function.
"Whether the API checks are on: the Prolog flag `validate_api` (pl-fli.h `validateAPI()`)."
validateAPI(ld::PL_local_data)::Bool = truePrologFlag(ld, PLFLAG_VALIDATE_API)

# PORT: pl-fli.h valid_term_t
# DIVERGES: the local data is an argument; the macro is a function that returns nothing.
"Check the term reference `t` when `validate_api` is set (pl-fli.h `valid_term_t`)."
function valid_term_t(ld::PL_local_data{T}, t::Int)::Nothing where {T}
    validateAPI(ld) && check_term_t(ld, t)              # do { if ( validateAPI() ) check_term_t(t); } while(0)
    return nothing
end

# PORT: pl-fli.h valid_user_term_t
# DIVERGES: as `valid_term_t`.
"Check the term reference `t` as the user made it when `validate_api` is set (pl-fli.h `valid_user_term_t`)."
function valid_user_term_t(ld::PL_local_data{T}, t::Int)::Nothing where {T}
    validateAPI(ld) && check_user_term_t(ld, t)         # if ( validateAPI() ) check_user_term_t(t)
    return nothing
end

# PORT: pl-fli.h valid_atom_t
# DIVERGES: as `valid_term_t`.
"Check the atom handle `a` when `validate_api` is set (pl-fli.h `valid_atom_t`)."
function valid_atom_t(ld::PL_local_data{T}, a::word)::Nothing where {T}
    validateAPI(ld) && check_atom_t(ld, a)              # if ( validateAPI() ) check_atom_t(a)
    return nothing
end

# PORT: pl-fli.h valid_functor_t
# DIVERGES: as `valid_term_t`.
"Check the functor handle `f` when `validate_api` is set (pl-fli.h `valid_functor_t`)."
function valid_functor_t(ld::PL_local_data{T}, f::word)::Nothing where {T}
    validateAPI(ld) && check_functor_t(ld, f)           # if ( validateAPI() ) check_functor_t(f)
    return nothing
end

# PORT: pl-fli.h valid_dict_key
# DIVERGES: as `valid_term_t`.
"Check the dict key `a` when `validate_api` is set (pl-fli.h `valid_dict_key`)."
function valid_dict_key(ld::PL_local_data{T}, a::word)::Nothing where {T}
    validateAPI(ld) && check_dict_key(ld, a)            # if ( validateAPI() ) check_dict_key(a)
    return nothing
end

# ---- pl-fli.c: the API stubs `<name>_api`, pieces S1 and S2 of the FLI1 plan (FLI3) ----
# Upstream defines each foreign-interface function twice under one name: the LD form (`DECL_LD`, what the kernel's own ports
# call) and the `API_STUB` (pl-builtin.h:277) a foreign package reaches, which runs the `valid_*` gate of pl-fli.h above and then
# calls the LD form. The kernel tells them apart as `<name>_api` (`PL_new_term_ref_api`, above). The gate is open under the
# Prolog flag `validate_api`; with it clear a stub is its LD form. The stubs are not called by the kernel's ports.

# PORT: pl-fli.c PL_reset_term_refs as PL_reset_term_refs_api
# (pl-fli.c:639-644, `API_STUB(void)(PL_reset_term_refs)(term_t r)`.)
# DIVERGES: a name of its own (the LDFUNC macro of pl-fli.h tells the two forms apart upstream); the local data is an argument (`GET_LD`).
"`PL_reset_term_refs` as a foreign caller reaches it: `r` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_reset_term_refs_api(ld::PL_local_data{T}, r::Int)::Nothing where {T}
    valid_term_t(ld, r)                                 # valid_term_t(r)
    return PL_reset_term_refs(ld, r)
end

# PORT: pl-fli.c PL_copy_term_ref as PL_copy_term_ref_api
# (pl-fli.c:645-650, `API_STUB(term_t)(PL_copy_term_ref)(term_t from)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_copy_term_ref` as a foreign caller reaches it: `from` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_copy_term_ref_api(ld::PL_local_data{T}, from::Int)::Int where {T}
    valid_term_t(ld, from)                              # valid_term_t(from)
    return PL_copy_term_ref(ld, from)
end

# PORT: pl-fli.c PL_new_functor_sz as PL_new_functor_sz_api
# (pl-fli.c:753-757, `API_STUB(functor_t)(PL_new_functor_sz)(atom_t f, size_t arity)`.)
# DIVERGES: as `PL_reset_term_refs_api`; `GD->initialised` is not asked: `initFunctors!` has a test of its own (an empty table) and does
# nothing on the table of an initialised database.
"`PL_new_functor_sz` as a foreign caller reaches it: the functor table is built first, if it is not (pl-fli.c)."
function PL_new_functor_sz_api(ld::PL_local_data{T}, name::T, arity::Int)::UInt64 where {T}
    initFunctors!(ld.functors)                          # if ( !GD->initialised ) initFunctors();
    return PL_new_functor_sz(ld, name, arity)
end

# PORT: pl-fli.c PL_cons_functor as PL_cons_functor_api
# (pl-fli.c:1511-1522, `API_STUB(bool)(PL_cons_functor)(term_t h, functor_t fd, ...)`: `h` first, then `fd`; the arguments are not checked.)
# DIVERGES: as `PL_reset_term_refs_api`; the arguments are a typed `Vararg` of term references, as `PL_cons_functor`'s.
"`PL_cons_functor` as a foreign caller reaches it: `h` as a term reference and `fd` as a functor when `validate_api` is set (pl-fli.c)."
function PL_cons_functor_api(
    ld::PL_local_data{T}, h::term_t, fd::word, a::Vararg{term_t, N}
)::Bool where {T, N}
    valid_term_t(ld, h)                                 # valid_term_t(h)
    valid_functor_t(ld, fd)                             # valid_functor_t(fd)
    return PL_cons_functor(ld, h, fd, a...)
end

# PORT: pl-fli.c PL_cons_list as PL_cons_list_api
# (pl-fli.c:1574-1580, `API_STUB(bool)(PL_cons_list)(term_t l, term_t head, term_t tail)`: `l`, `head`, `tail` in this order.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_cons_list` as a foreign caller reaches it: `l`, `head` and `tail` as term references when `validate_api` is set (pl-fli.c)."
function PL_cons_list_api(
    ld::PL_local_data{T}, l::term_t, head::term_t, tail::term_t
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    valid_term_t(ld, head)                              # valid_term_t(head)
    valid_term_t(ld, tail)                              # valid_term_t(tail)
    return PL_cons_list(ld, l, head, tail)
end

# PORT: pl-fli.c PL_get_bool as PL_get_bool_api
# (pl-fli.c:1979-1984, `API_STUB(bool)(PL_get_bool)(term_t t, int *b)`.)
# DIVERGES: as `PL_reset_term_refs_api`; the Boolean is the result, or `nothing` (as `PL_get_bool`).
"`PL_get_bool` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_bool_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Bool} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_bool(ld, t)
end

# PORT: pl-fli.c PL_get_stdbool as PL_get_stdbool_api
# (pl-fli.c:1985-1990, `API_STUB(bool)(PL_get_stdbool)(term_t t, bool *b)`.)
# DIVERGES: as `PL_get_bool_api`.
"`PL_get_stdbool` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_stdbool_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Bool} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_stdbool(ld, t)
end

# PORT: pl-fli.c PL_get_atom as PL_get_atom_api
# (pl-fli.c:2027-2032, `API_STUB(bool)(PL_get_atom)(term_t t, atom_t *a)`.)
# DIVERGES: as `PL_reset_term_refs_api`; the atom is the result, or `nothing` (as `PL_get_atom`).
"`PL_get_atom` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_atom_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, T} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_atom(ld, t)
end

# PORT: pl-fli.c PL_get_integer as PL_get_integer_api
# (pl-fli.c:2273-2278, `API_STUB(bool)(PL_get_integer)(term_t t, int *i)`.)
# DIVERGES: as `PL_get_bool_api`, for the integer.
"`PL_get_integer` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_integer_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_integer(ld, t)
end

# PORT: pl-fli.c PL_get_long as PL_get_long_api
# (pl-fli.c:2320-2325, `API_STUB(bool)(PL_get_long)(term_t t, long *i)`.)
# DIVERGES: as `PL_get_bool_api`, for the integer.
"`PL_get_long` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_long_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_long(ld, t)
end

# PORT: pl-fli.c PL_get_int64 as PL_get_int64_api
# (pl-fli.c:2339-2344, `API_STUB(bool)(PL_get_int64)(term_t t, int64_t *i)`.)
# DIVERGES: as `PL_get_bool_api`, for the integer.
"`PL_get_int64` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_int64_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_int64(ld, t)
end

# PORT: pl-fli.c PL_get_uint64_ex as PL_get_uint64_ex_api
# (pl-fli.c:2353-2358, `API_STUB(bool)(PL_get_uint64_ex)(term_t t, uint64_t *i)`: its body is `pl_get_uint64(t, i, true)`, pl-error.c's.)
# DIVERGES: as `PL_get_bool_api`, for the unsigned integer; the error is raised as `pl_get_uint64` raises it.
"`PL_get_uint64_ex` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_uint64_ex_api(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, UInt64} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return pl_get_uint64(ld, t, true)
end

# PORT: pl-fli.c PL_get_intptr as PL_get_intptr_api
# (pl-fli.c:2369-2374, `API_STUB(bool)(PL_get_intptr)(term_t t, intptr_t *i)`.)
# DIVERGES: as `PL_get_bool_api`, for the integer.
"`PL_get_intptr` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_intptr_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_intptr(ld, t)
end

# PORT: pl-fli.c PL_get_pointer as PL_get_pointer_api
# (pl-fli.c:2480-2485, `API_STUB(bool)(PL_get_pointer)(term_t t, void **ptr)`.)
# DIVERGES: as `PL_get_bool_api`, for the address (an integer, see `PL_get_pointer`).
"`PL_get_pointer` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_pointer_api(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_pointer(ld, t)
end

# PORT: pl-fli.c PL_get_name_arity_sz as PL_get_name_arity_sz_api
# (pl-fli.c:2513-2518, `API_STUB(bool)(PL_get_name_arity_sz)(term_t t, atom_t *name, size_t *arity)`; the kernel's LD form is `PL_get_name_arity`.)
# DIVERGES: as `PL_get_bool_api`, for `(name, arity)`.
"`PL_get_name_arity_sz` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_name_arity_sz_api(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_name_arity(ld, t)
end

# ---- pl-fli.c: the API stubs `<name>_api`, piece S3 of the FLI1 plan and PL_is_list of S4 (FLI5) ----
# The same shape as the stubs above: the checks of the arguments, then the LD form. (`PL_is_functor_api`, FLI6, decodes its
# functor word first: the kernel's LD form `PL_is_functor` takes a name and an arity.)

# PORT: pl-fli.c PL_get_functor as PL_get_functor_api
# (pl-fli.c:2581-2586, `API_STUB(bool)(PL_get_functor)(term_t t, functor_t *f)`.)
# DIVERGES: as `PL_get_bool_api`, for the functor, which the kernel's `PL_get_functor` returns as `(name, arity)`.
"`PL_get_functor` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_functor_api(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_functor(ld, t)
end

# PORT: pl-fli.c PL_get_attr as PL_get_attr_api
# (pl-fli.c:2667-2672, `API_STUB(bool)(PL_get_attr)(term_t t, term_t a)`, under `O_ATTVAR`: `t` first as a term
# reference, then `a` as a term reference the user made.)
# DIVERGES: as `PL_reset_term_refs_api`; the LD form is pl-attvar.c's `PL_get_attr`.
"`PL_get_attr` as a foreign caller reaches it: `t` as a term reference and `a` as a user's term reference when `validate_api` is set (pl-fli.c)."
function PL_get_attr_api(ld::PL_local_data{T}, t::term_t, a::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    valid_user_term_t(ld, a)                            # valid_user_term_t(a)
    return PL_get_attr(ld, t, a)
end

# PORT: pl-fli.c PL_get_list as PL_get_list_api
# (pl-fli.c:2693-2699, `API_STUB(bool)(PL_get_list)(term_t l, term_t h, term_t t)`: `l` as a term reference, `h` and `t` as
# the user made them, in this order.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_get_list` as a foreign caller reaches it: `l` as a term reference, `h` and `t` as user's term references when `validate_api` is set (pl-fli.c)."
function PL_get_list_api(
    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    valid_user_term_t(ld, h)                            # valid_user_term_t(h)
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    return PL_get_list(ld, l, h, t)
end

# PORT: pl-fli.c PL_get_nil as PL_get_nil_api
# (pl-fli.c:2741-2745, `API_STUB(bool)(PL_get_nil)(term_t l)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_get_nil` as a foreign caller reaches it: `l` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_nil_api(ld::PL_local_data{T}, l::term_t)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    return PL_get_nil(ld, l)
end

# PORT: pl-fli.c PL_is_variable as PL_is_variable_api
# (pl-fli.c:2822-2828, `API_STUB(bool)(PL_is_variable)(term_t t)`: its own body, `canBind(valHandle(t))`, which the
# kernel's `PL_is_variable` is.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_is_variable` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_is_variable_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_is_variable(ld, t)
end

# PORT: pl-fli.c PL_is_atom as PL_is_atom_api
# (pl-fli.c:2834-2838, `API_STUB(bool)(PL_is_atom)(term_t t)`; the LD form is pl-fli.h's.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_is_atom` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_is_atom_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_is_atom(ld, t)
end

# PORT: pl-fli.c PL_is_attvar as PL_is_attvar_api
# (pl-fli.c:2859-2863, `API_STUB(bool)(PL_is_attvar)(term_t t)`; the LD form is pl-fli.h's.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_is_attvar` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_is_attvar_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_is_attvar(ld, t)
end

# PORT: pl-fli.c PL_is_list as PL_is_list_api
# (pl-fli.c:2957-2961, `API_STUB(bool)(PL_is_list)(term_t t)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_is_list` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_is_list_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_is_list(ld, t)
end

# ---- pl-fli.c: the API stubs `<name>_api`, the rest of piece S4 and PL_put_term of S5 (FLI6) ----

# PORT: pl-fli.c PL_is_functor as PL_is_functor_api
# (pl-fli.c:2937-2946, `API_STUB(bool)(PL_is_functor)(term_t t, functor_t f)`: `valid_term_t(t)`, then `hasFunctor(w, f)`; `f` is
# not checked.)
# DIVERGES: as `PL_reset_term_refs_api`; the kernel's LD form `PL_is_functor` takes a name and an arity, so `f` (the functor
# word, as `PL_cons_functor_api`'s `fd`) is decoded with `PL_functor_name` and `PL_functor_arity_sz` behind an `isFunctor(f)`-style
# guard: a word that is no functor of the table (a wrong tag, an index beyond the table or a hole, the cases `check_functor_t`
# names) answers `false`, where upstream compares the word with the term's functor word and so also answers `false`. The LD form
# compares name and arity, so the functor `$expr/n` (a name the kernel keeps for its own compounds) is no `name/n` here.
"`PL_is_functor` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set; `f` is a functor word (pl-fli.c)."
function PL_is_functor_api(ld::PL_local_data{T}, t::term_t, f::word)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    isFunctor(f) || return false                        # the decode below needs a functor word
    functors = ld.functors
    index = indexFunctor(f)
    (index >= 1 && index <= functors.highest) || return false
    idx = MSB(index)
    blk = idx + 1 <= length(functors.array) ? functors.array[idx + 1] : nothing
    i = index - (1 << idx) + 1
    blk === nothing && return false
    i <= length(blk) || return false
    fd = blk[i]
    (fd !== nothing && FUNCTOR_IS_VALID(fd.flags)) || return false
    return PL_is_functor(ld, t, PL_functor_name(ld, f), PL_functor_arity_sz(ld, f))    # hasFunctor(w, f)
end

# PORT: pl-fli.c PL_is_atomic as PL_is_atomic_api
# (pl-fli.c:2977-2984, `API_STUB(bool)(PL_is_atomic)(term_t t)`: its own body, `isAtomic(valHandle(t))`, which the kernel's
# `PL_is_atomic` (pl-fli.h's) is.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_is_atomic` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_is_atomic_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_is_atomic(ld, t)
end

# PORT: pl-fli.c PL_is_number as PL_is_number_api
# (pl-fli.c:2986-2991, `API_STUB(bool)(PL_is_number)(term_t t)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_is_number` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_is_number_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_is_number(ld, t)
end

# PORT: pl-fli.c PL_put_variable as PL_put_variable_api
# (pl-fli.c:3034-3039, `API_STUB(bool)(PL_put_variable)(term_t t)`: `t` as a term reference the user made.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_put_variable` as a foreign caller reaches it: `t` is checked as a user's term reference when `validate_api` is set (pl-fli.c)."
function PL_put_variable_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    return PL_put_variable(ld, t)
end

# PORT: pl-fli.c PL_put_atom as PL_put_atom_api
# (pl-fli.c:3043-3049, `API_STUB(bool)(PL_put_atom)(term_t t, atom_t a)`: `t` as a term reference the user made, then `a` as an
# atom, then `setHandle(t, a)`, its own body.)
# DIVERGES: as `PL_reset_term_refs_api`; `a` is the atom WORD (as `PL_cons_functor_api`'s `fd` is a functor word, so that
# `valid_atom_t` can find a bad handle: the kernel's atom_t is a symbol, whose check could not fail), stored as it is, as
# upstream's `setHandle(t, a)` does; the LD form `PL_put_atom` takes the symbol and stores its word.
"`PL_put_atom` as a foreign caller reaches it: `t` as a user's term reference and the atom word `a` as an atom when `validate_api` is set (pl-fli.c)."
function PL_put_atom_api(ld::PL_local_data{T}, t::term_t, a::word)::Bool where {T}
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    valid_atom_t(ld, a)                                 # valid_atom_t(a)
    ld.slots[t + 1] = a                                 # setHandle(t, a)
    return true
end

# PORT: pl-fli.c PL_put_int64 as PL_put_int64_api
# (pl-fli.c:3237-3242, `API_STUB(bool)(PL_put_int64)(term_t t, int64_t i)`: `t` as a term reference, NOT the user's, though the
# function writes it.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_put_int64` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_put_int64_api(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_put_int64(ld, t, i)
end

# PORT: pl-fli.c PL_put_integer as PL_put_integer_api
# (pl-fli.c:3256-3261, `API_STUB(bool)(PL_put_integer)(term_t t, long i)`: as `PL_put_int64`, `t` as a term reference.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_put_integer` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_put_integer_api(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_put_integer(ld, t, i)
end

# PORT: pl-fli.c PL_put_term as PL_put_term_api
# (pl-fli.c:3362-3368, `API_STUB(bool)(PL_put_term)(term_t t1, term_t t2)`: `t1` as a term reference the user made, then `t2` as a
# term reference.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_put_term` as a foreign caller reaches it: `t1` as a user's term reference, `t2` as a term reference when `validate_api` is set (pl-fli.c)."
function PL_put_term_api(ld::PL_local_data{T}, t1::term_t, t2::term_t)::Bool where {T}
    valid_user_term_t(ld, t1)                           # valid_user_term_t(t1)
    valid_term_t(ld, t2)                                # valid_term_t(t2)
    return PL_put_term(ld, t1, t2)
end

# PORT: pl-fli.c PL_unify_atom as PL_unify_atom_api
# (pl-fli.c:3414-3418, `API_STUB(bool)(PL_unify_atom)(term_t t, atom_t a)`: the atom is not checked.)
# DIVERGES: as `PL_reset_term_refs_api`; `a` is the atom's symbol, as `PL_unify_atom`'s.
"`PL_unify_atom` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_atom_api(ld::PL_local_data{T}, t::term_t, a::T)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_atom(ld, t, a)
end

# PORT: pl-fli.c PL_unify_functor as PL_unify_functor_api
# (pl-fli.c:3498-3502, `API_STUB(bool)(PL_unify_functor)(term_t t, functor_t f)`: the functor is not checked.)
# DIVERGES: as `PL_reset_term_refs_api`; the functor is its name and arity, as `PL_unify_functor`'s.
"`PL_unify_functor` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_functor_api(
    ld::PL_local_data{T}, t::term_t, name::T, arity::Int
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_functor(ld, t, name, arity)
end

# PORT: pl-fli.c PL_unify_integer as PL_unify_integer_api
# (pl-fli.c:3797-3801, `API_STUB(bool)(PL_unify_integer)(term_t t, intptr_t i)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_unify_integer` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_integer_api(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_integer(ld, t, i)
end

# PORT: pl-fli.c PL_unify_int64 as PL_unify_int64_api
# (pl-fli.c:3803-3807, `API_STUB(bool)(PL_unify_int64)(term_t t, int64_t i)`: it calls `unify_int64_ex` itself, no type error.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_unify_int64` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_int64_api(ld::PL_local_data{T}, t::term_t, i::Int)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return unify_int64_ex(ld, t, i, false)
end

# PORT: pl-fli.c PL_unify_pointer as PL_unify_pointer_api
# (pl-fli.c:3817-3821, `API_STUB(bool)(PL_unify_pointer)(term_t t, void *ptr)`.)
# DIVERGES: as `PL_reset_term_refs_api`; the pointer is an integer, as `PL_unify_pointer`'s.
"`PL_unify_pointer` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_pointer_api(ld::PL_local_data{T}, t::term_t, ptr::Int)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_pointer(ld, t, ptr)
end

# PORT: pl-fli.c PL_unify_float as PL_unify_float_api
# (pl-fli.c:3842-3846, `API_STUB(bool)(PL_unify_float)(term_t t, double f)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_unify_float` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_float_api(ld::PL_local_data{T}, t::term_t, f::Float64)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_float(ld, t, f)
end

# PORT: pl-fli.c PL_unify_bool as PL_unify_bool_api
# (pl-fli.c:3863-3867, `API_STUB(bool)(PL_unify_bool)(term_t t, int val)`.)
# DIVERGES: as `PL_reset_term_refs_api`; `val` is a `Bool`, as `PL_unify_bool`'s.
"`PL_unify_bool` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_bool_api(ld::PL_local_data{T}, t::term_t, val::Bool)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_bool(ld, t, val)
end

# PORT: pl-fli.c PL_unify_arg_sz as PL_unify_arg_api
# (pl-fli.c:3885-3890, `API_STUB(bool)(PL_unify_arg_sz)(size_t index, term_t t, term_t a)`: `t`, then `a`.)
# DIVERGES: as `PL_reset_term_refs_api`; the LD form is `PL_unify_arg` here.
"`PL_unify_arg_sz` as a foreign caller reaches it: `t` and `a` are checked as term references when `validate_api` is set (pl-fli.c)."
function PL_unify_arg_api(
    ld::PL_local_data{T}, index::Int, t::term_t, a::term_t
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    valid_term_t(ld, a)                                 # valid_term_t(a)
    return PL_unify_arg(ld, index, t, a)
end

# PORT: pl-fli.c PL_unify_list as PL_unify_list_api
# (pl-fli.c:3940-3946, `API_STUB(bool)(PL_unify_list)(term_t l, term_t h, term_t t)`: `h` and `t` as references the user made.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_unify_list` as a foreign caller reaches it: `l` as a term reference, `h` and `t` as user's term references when `validate_api` is set (pl-fli.c)."
function PL_unify_list_api(
    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    valid_user_term_t(ld, h)                            # valid_user_term_t(h)
    valid_user_term_t(ld, t)                            # valid_user_term_t(t)
    return PL_unify_list(ld, l, h, t)
end

# PORT: pl-fli.c PL_unify_nil as PL_unify_nil_api
# (pl-fli.c:3954-3958, `API_STUB(bool)(PL_unify_nil)(term_t t)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_unify_nil` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_nil_api(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_nil(ld, t)
end

# PORT: pl-fli.c PL_unify_termv as PL_unify_termv_api
# (pl-fli.c:4243-4247, `API_STUB(bool)(PL_unify_termv)(term_t t, va_list args)`.)
# DIVERGES: as `PL_reset_term_refs_api`; the database is an argument and `args` a tuple or vector, as `PL_unify_termv`'s.
"`PL_unify_termv` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_termv_api(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t,
    @nospecialize(args::Union{Tuple, AbstractVector})
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_termv(gd, ld, t, args)
end

# PORT: pl-fli.c PL_unify_term as PL_unify_term_api
# (pl-fli.c:4263-4274, `API_STUB(bool)(PL_unify_term)(term_t t, ...)`: it calls `PL_unify_termv` itself.)
# DIVERGES: as `PL_unify_termv_api`; upstream's `va_list` is the tuple of the arguments.
"`PL_unify_term` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_term_api(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, args...
)::Bool where {T}
    valid_term_t(ld, t)                                 # va_start(args, t); valid_term_t(t)
    return PL_unify_termv(gd, ld, t, args)              # rval = PL_unify_termv(t, args)
end

# PORT: pl-fli.c PL_unify_atomic as PL_unify_atomic_api
# (pl-fli.c:4354-4358, `API_STUB(bool)(PL_unify_atomic)(term_t t, PL_atomic_t a)`.)
# DIVERGES: as `PL_reset_term_refs_api`; `a` is an atomic term, as `PL_unify_atomic`'s.
"`PL_unify_atomic` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_unify_atomic_api(ld::PL_local_data{T}, t::term_t, a::T)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_atomic(ld, t, a)
end

# PORT: pl-fli.c PL_get_blob as PL_get_blob_api
# (pl-fli.c:4422-4426, `API_STUB(bool)(PL_get_blob)(term_t t, void **blob, size_t *len, PL_blob_t **type)`.)
# DIVERGES: as `PL_reset_term_refs_api`; the result is `PL_get_blob`'s.
"`PL_get_blob` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_get_blob_api(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{Vector{UInt8}, Int, PL_blob_t}} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_blob(ld, t)
end

# PORT: pl-fli.c PL_unify as PL_unify_api
# (pl-fli.c:4587-4592, `API_STUB(bool)(PL_unify)(term_t t1, term_t t2)`: `t1`, then `t2`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_unify` as a foreign caller reaches it: `t1` and `t2` are checked as term references when `validate_api` is set (pl-fli.c)."
function PL_unify_api(ld::PL_local_data{T}, t1::term_t, t2::term_t) where {T}
    valid_term_t(ld, t1)                                # valid_term_t(t1)
    valid_term_t(ld, t2)                                # valid_term_t(t2)
    return PL_unify(ld, t1, t2)
end

# PORT: pl-fli.c PL_compare as PL_compare_api
# SYNC: 11.1.0 f9f5f6231
# (pl-fli.c:1479 at the target, `API_STUB(int)(PL_compare)(term_t t1, term_t t2)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_compare` as a foreign caller reaches it: `t1` and `t2` are checked as term references when `validate_api` is set (pl-fli.c)."
function PL_compare_api(
    ld::PL_local_data{T}, t1::term_t, t2::term_t
)::Int where {T}
    valid_term_t(ld, t1)                                # valid_term_t(t1)
    valid_term_t(ld, t2)                                # valid_term_t(t2)
    return PL_compare(ld, t1, t2)
end

# PORT: pl-fli.c PL_cons_functor_v as PL_cons_functor_v_api
# SYNC: 11.1.0 f9f5f6231
# (pl-fli.c:1604 at the target, `API_STUB(bool)(PL_cons_functor_v)(term_t h, functor_t fd, term_t a0)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_cons_functor_v` as a foreign caller reaches it: `h` is checked as a term reference and `fd` as a functor when `validate_api` is set (pl-fli.c)."
function PL_cons_functor_v_api(
    ld::PL_local_data{T}, h::term_t, fd::word, a0::term_t
)::Bool where {T}
    valid_term_t(ld, h)                                 # valid_term_t(h)
    valid_functor_t(ld, fd)                             # valid_functor_t(fd)
    return PL_cons_functor_v(ld, h, fd, a0)
end

# PORT: pl-fli.c PL_skip_list as PL_skip_list_api
# SYNC: 11.1.0 f9f5f6231
# (pl-fli.c:2881 at the target, `API_STUB(int)(PL_skip_list)(term_t list, term_t tail, size_t *len)`.)
# DIVERGES: as `PL_reset_term_refs_api`; the result is `(type, length)`, as `PL_skip_list`'s.
"`PL_skip_list` as a foreign caller reaches it: `list` and, unless 0, `tail` are checked as term references when `validate_api` is set (pl-fli.c)."
function PL_skip_list_api(
    ld::PL_local_data{T}, list::term_t, tail::term_t=0
)::Tuple{Int, Int} where {T}
    valid_term_t(ld, list)                              # valid_term_t(list)
    tail != 0 && valid_user_term_t(ld, tail)            # if ( tail ) valid_user_term_t(tail)
    return PL_skip_list(ld, list, tail)
end

# PORT: pl-fli.c PL_is_integer as PL_is_integer_api
# SYNC: 11.1.0 f9f5f6231
# (pl-fli.c:2986 at the target, `API_STUB(bool)(PL_is_integer)(term_t t)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_is_integer` as a foreign caller reaches it: `t` is checked as a term reference when `validate_api` is set (pl-fli.c)."
function PL_is_integer_api(
    ld::PL_local_data{T}, t::term_t
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_is_integer(ld, t)
end

# PORT: pl-fli.c PL_put_nil as PL_put_nil_api
# SYNC: 11.1.0 f9f5f6231
# (pl-fli.c:3474 at the target, `API_STUB(bool)(PL_put_nil)(term_t l)`.)
# DIVERGES: as `PL_reset_term_refs_api`.
"`PL_put_nil` as a foreign caller reaches it: `l` is checked as the user's term reference when `validate_api` is set (pl-fli.c)."
function PL_put_nil_api(
    ld::PL_local_data{T}, l::term_t
)::Bool where {T}
    valid_user_term_t(ld, l)                            # valid_user_term_t(l)
    return PL_put_nil(ld, l)
end

# PORT: pl-fli.c PL_strip_module as PL_strip_module_api
# (pl-fli.c:4648-4653, `API_STUB(bool)(PL_strip_module)(term_t raw, module_t *m, term_t plain)`: `raw`, then `plain`, both as term
# references, then `PL_strip_module_flags(raw, m, plain, 0)`.)
# DIVERGES: as `PL_reset_term_refs_api`; the database is an argument, `m` an index and the result `(Bool, module)`, as `PL_strip_module`'s.
"`PL_strip_module` as a foreign caller reaches it: `raw` and `plain` are checked as term references when `validate_api` is set (pl-fli.c)."
function PL_strip_module_api(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, m::Int, plain::term_t
)::Tuple{Bool, Int} where {T}
    valid_term_t(ld, raw)                               # valid_term_t(raw)
    valid_term_t(ld, plain)                             # valid_term_t(plain)
    return PL_strip_module(gd, ld, raw, m, plain)
end
