# UPSTREAM: swipl-devel src/pl-btree.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# SYNC: 11.1.0 af9e2e7ed (the whole file: be868ba1c, d2b8f2392 and af9e2e7ed)
#
# BTREE SUPPORT (pl-btree.c): `'$btree_avl_put'/4` and `'$btree_avl_get'/3`, the insertion into and the search of the AVL trees of
# library(assoc) (library/assoc.pl: `put_assoc/4` runs its Prolog definition when the first fails). A tree is the atom `t` or a term
# `t(Key, Value, Balance, Left, Right)` with a balance of `<`, `-` or `>`. `'$btree_find_node'/5` went with af9e2e7ed.

# PORT: pl-btree.c AVL_MAX_DEPTH
"No AVL tree gets this deep (pl-btree.c)."
const AVL_MAX_DEPTH = 128

# PORT: pl-btree.c AVL_KEY
"The offset of the key in a node (pl-btree.c; the functor is at 0)."
const AVL_KEY = 1
# PORT: pl-btree.c AVL_VALUE
"The offset of the value in a node (pl-btree.c)."
const AVL_VALUE = 2
# PORT: pl-btree.c AVL_BALANCE
"The offset of the balance in a node (pl-btree.c)."
const AVL_BALANCE = 3
# PORT: pl-btree.c AVL_LEFT
"The offset of the left subtree in a node (pl-btree.c)."
const AVL_LEFT = 4
# PORT: pl-btree.c AVL_RIGHT
"The offset of the right subtree in a node (pl-btree.c)."
const AVL_RIGHT = 5
# PORT: pl-btree.c AVL_NODE_SIZE
"The cells of a node with its functor (pl-btree.c)."
const AVL_NODE_SIZE = 6

# ORIGINAL: upstream's `atom2word(ATOM_smaller)`, `ATOM_larger` and `ATOM_minus`: the balances of a node.
const _AVL_SMALLER = word(builtin_atom("smaller"))
const _AVL_LARGER = word(builtin_atom("larger"))
const _AVL_MINUS = word(builtin_atom("minus"))
# ORIGINAL: upstream's `atom2word(ATOM_t)`, the empty tree, and `FUNCTOR_t5`, the functor of a node.
const _AVL_T = word(builtin_atom("t"))
const _AVL_T5 = word(builtin_functor("t", 5))

# PORT: pl-btree.c AVL_HEAVY
"The balance of a node whose `side` is the deeper one (pl-btree.c)."
@inline AVL_HEAVY(side::Int)::word = side == AVL_LEFT ? _AVL_SMALLER : _AVL_LARGER
# PORT: pl-btree.c AVL_OTHER
"The other side of a node (pl-btree.c)."
@inline AVL_OTHER(side::Int)::Int = AVL_LEFT + AVL_RIGHT - side

# PORT: pl-btree.c avl_path
"A step of the path to a key (pl-btree.c `avl_path`): the node, a global position, and the side taken."
struct avl_path
    node::Int                                               # node in Tree0
    dir::Int                                                # AVL_LEFT or AVL_RIGHT
end

# PORT: pl-btree.c avl_copy_node
# DIVERGES: positions.
"Copy node `from` of Tree0 to `to` on the global stack (pl-btree.c)."
@inline function avl_copy_node(ld::PL_local_data, to::Int, from::Int)::Nothing
    ld.gstack[to] = _AVL_T5                                 # to[0] = FUNCTOR_t5
    for i in 1:(AVL_NODE_SIZE - 1)
        w = ld.gstack[from + i]
        ld.gstack[to + i] = needsRef(w) ? makeRefG(from + i) : w    # to[i] = linkValI(&from[i])
    end
    return nothing
end

# PORT: pl-btree.c btree_avl_put as pl_btree_avl_put4_va
# (PRED_IMPL("$btree_avl_put", 4, btree_avl_put, 0))
# DIVERGES: positions. The path is a vector that grows, with upstream's limit. The cells are taken before they are written
# (`allocGlobalCells!`) and given back where the insertion fails (upstream sets `gTop` when all is written). The first pass also
# makes room when a collection is forced (`ld.gc_force`).
"""
    '\$btree_avl_put'(+Key, +Tree0, +Value, -Tree)

Fast path for `put_assoc/4` of library(assoc) (pl-btree.c): insert or replace `Key` in the AVL tree `Tree0`. It succeeds only if it does what
the Prolog definition does and fails if it finds anything else: something on the path is no node, a node that gets deeper has a balance that
cannot be, the path is longer than `AVL_MAX_DEPTH`, or the flag `occurs_check` is not `false`.
"""
function pl_btree_avl_put4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    tmp = 0

    ld.prolog_flag_occurs_check == OCCURS_CHECK_FALSE || return FFALSE

    ko, _, _ = _deref_loc(ld, -(A4 + 1))                    # out = valTermRef(A4); deRef(out)
    if ko != DU_CELL                                        # !isVar(*out): may shift, so before we take pointers
        tmp = PL_new_term_ref(ld)
    end

    path = sizehint!(avl_path[], 24)
    found = false
    need = 0
    gc = true
    while true                                              # retry:
        kt, wt, _ = _deref_loc(ld, -(A2 + 1))               # t = valTermRef(A2); deRef(t)
        empty!(path)                                        # depth = 0
        found = false

        while !(kt == DU_WORD && wt == _AVL_T)              # while( *t != ATOM_t )
            if !(kt == DU_WORD && _is_gcompound(wt)) ||
                ld.gstack[valPtr(wt)] != _AVL_T5 || length(path) == AVL_MAX_DEPTH
                return FFALSE                               # !hasFunctor(*t, FUNCTOR_t5) || depth == AVL_MAX_DEPTH
            end

            n = valPtr(wt)                                  # n = (Word)valueTerm(*t)
            d = compareStandard_cells(ld, -(A1 + 1), n + AVL_KEY, false)
            d == CMP_ERROR && return FFALSE
            if d == CMP_EQUAL
                push!(path, avl_path(n, 0))                 # path[depth].node = n; the depth is not raised
                found = true
                break
            end
            dir = d < 0 ? AVL_LEFT : AVL_RIGHT
            push!(path, avl_path(n, dir))                   # depth++
            kt, wt, _ = _deref_loc(ld, n + dir)             # t = &n[dir]; deRef(t)
        end

        need = (length(path) + (found ? 0 : 1)) * AVL_NODE_SIZE     # (depth+1)*AVL_NODE_SIZE
        fits =
            _hasGlobalSpace(ld, need + BIND_GLOBAL_SPACE) &&
            _hasTrailSpace(ld, 3 + BIND_TRAIL_SPACE)        # hasStackSpace(need, 3)
        fits && !(gc && ld.gc_force) && break
        ensureStackSpace_ex(ld, need, 3, ALLOW_GC, :btree_avl_put) || return FFALSE   # G1-GC safe point: btree_avl_put
        gc = false
    end                                                     # goto retry: the stacks may have moved

    depth = length(path) - (found ? 1 : 0)
    g0 = ld.gTop
    g = allocGlobalCells!(ld, need)                         # g = gTop
    cur = g
    g += AVL_NODE_SIZE
    vcell = cur + AVL_VALUE
    kcell = 0                                               # kcell = NULL
    changed = false
    if found
        avl_copy_node(ld, cur, path[depth + 1].node)
    else
        ld.gstack[cur] = _AVL_T5                            # cur[0] = FUNCTOR_t5
        kcell = cur + AVL_KEY
        ld.gstack[cur + AVL_BALANCE] = _AVL_MINUS
        ld.gstack[cur + AVL_LEFT] = _AVL_T
        ld.gstack[cur + AVL_RIGHT] = _AVL_T
        changed = true                                      # the subtree got deeper
    end

    for i in depth:-1:1
        dir = path[i].dir
        other = AVL_OTHER(dir)
        n = g

        g += AVL_NODE_SIZE
        avl_copy_node(ld, n, path[i].node)
        ld.gstack[n + dir] = consPtr(cur, TAG_COMPOUND | STG_GLOBAL)    # n[dir] = consCompound(cur)

        if changed
            b0 = ld.gstack[n + AVL_BALANCE]                 # a reference if unbound

            if b0 == _AVL_MINUS
                ld.gstack[n + AVL_BALANCE] = AVL_HEAVY(dir)
            elseif b0 == AVL_HEAVY(other)
                ld.gstack[n + AVL_BALANCE] = _AVL_MINUS
                changed = false
            elseif b0 == AVL_HEAVY(dir)
                cb = ld.gstack[cur + AVL_BALANCE]

                changed = false
                if cb == b0                                 # single rotation: cur is the root
                    ld.gstack[n + AVL_BALANCE] = _AVL_MINUS
                    ld.gstack[n + dir] = ld.gstack[cur + other]
                    ld.gstack[cur + AVL_BALANCE] = _AVL_MINUS
                    ld.gstack[cur + other] = consPtr(n, TAG_COMPOUND | STG_GLOBAL)
                    continue
                elseif cb == AVL_HEAVY(other)               # double rotation: x is root
                    x = valPtr(ld.gstack[cur + other])
                    b1 = ld.gstack[x + AVL_BALANCE]

                    ld.gstack[n + dir] = ld.gstack[x + other]
                    ld.gstack[cur + other] = ld.gstack[x + dir]
                    ld.gstack[n + AVL_BALANCE] =
                        b1 == AVL_HEAVY(dir) ? AVL_HEAVY(other) : _AVL_MINUS
                    ld.gstack[cur + AVL_BALANCE] =
                        b1 == AVL_HEAVY(other) ? AVL_HEAVY(dir) : _AVL_MINUS
                    ld.gstack[x + AVL_BALANCE] = _AVL_MINUS
                    ld.gstack[x + other] = consPtr(n, TAG_COMPOUND | STG_GLOBAL)
                    ld.gstack[x + dir] = consPtr(cur, TAG_COMPOUND | STG_GLOBAL)
                    cur = x
                    continue
                else                                        # not an AVL tree
                    ld.gTop = g0
                    return FFALSE
                end
            else                                            # not a balance
                ld.gTop = g0
                return FFALSE
            end
        end
        cur = n
    end

    kcell != 0 && bArgVar(ld, kcell, A1 + 1)                # a reference to the new cell
    bArgVar(ld, vcell, A3 + 1)
    tree = consPtr(cur, TAG_COMPOUND | STG_GLOBAL)          # tree = consCompound(cur)

    if tmp != 0
        ld.slots[tmp + 1] = tree                            # *valTermRef(tmp) = tree
        return PL_unify(ld, A4, tmp) ? FTRUE : FFALSE
    end

    _, _, out = _deref_loc(ld, -(A4 + 1))                   # out = valTermRef(A4); deRef(out)
    _bind_const!(ld, out, tree)                             # varBindConst(out, tree)
    return FTRUE
end

# PORT: pl-btree.c btree_avl_get as pl_btree_avl_get3_va
# (PRED_IMPL("$btree_avl_get", 3, btree_avl_get, 0))
# DIVERGES: positions; the value is handed to `unify_ptrs_cells` as the cell that holds it, as upstream passes the `Word`.
"""
    '\$btree_avl_get'(+Key, +Tree, -Value)

Look-up for `get_assoc/3` of library(assoc) (pl-btree.c). Fails if `Tree` is the atom `t` and raises a type error if it is not a compound
with at least five arguments. Below `Tree` a node is a term with the same functor as `Tree`; anything else is the end of the path. A key
that is a small integer is compared with small integer keys here.
"""
function pl_btree_avl_get3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    kk, wk, _ = _deref_loc(ld, -(A1 + 1))                   # k = valTermRef(A1); deRef(k)
    kt, wt, _ = _deref_loc(ld, -(A2 + 1))                   # t = valTermRef(A2); deRef(t)

    if kt == DU_WORD && wt == _AVL_T
        return FFALSE                                       # *t == ATOM_t
    end
    if !(kt == DU_WORD && _is_gcompound(wt))                # !isTerm(*t)
        PL_error(ld, ERR_TYPE, mk_sym(T, :btree), A2)
        return FFALSE
    end
    f = valPtr(wt)                                          # f = valueTerm(*t)
    fd = ld.gstack[f]                                       # fd = f->definition
    if arityFunctor(ld.functors, fd) < AVL_RIGHT
        PL_error(ld, ERR_TYPE, mk_sym(T, :btree), A2)
        return FFALSE
    end

    kint = kk == DU_VALUE && isTaggedIntW(wk)               # isTaggedInt(*k)

    while true
        a = f + AVL_KEY                                     # a = &f->arguments[AVL_KEY-1]

        if kint
            ka, wa, _ = _deref_loc(ld, a)                   # deRef(a)
            # Two small integers with the same value that are not the same word: one is a pointer integer (isPtrInt()). We leave that to
            # compareStandard().
            d =
                if ka == DU_VALUE && isTaggedIntW(wa) &&
                    (wa == wk || valInt(wa) != valInt(wk))
                    cmp(valInt(wk), valInt(wa))                 # SCALAR_TO_CMP(valInt(*k), valInt(*a))
                else
                    compareStandard_cells(ld, -(A1 + 1), a, false)
                end
        else
            d = compareStandard_cells(ld, -(A1 + 1), a, false)
        end

        d == CMP_ERROR && return FFALSE
        if d == CMP_EQUAL
            rc = unify_ptrs_cells(ld, f + AVL_VALUE, -(A3 + 1), ALLOW_GC | ALLOW_SHIFT)
            return rc ? FTRUE : FFALSE
        end

        kn, wn, _ = _deref_loc(ld, f + (d < 0 ? AVL_LEFT : AVL_RIGHT))  # n = &f->arguments[..]; deRef(n)
        kn == DU_WORD && _is_gcompound(wn) || return FFALSE # !isTerm(*n)
        f = valPtr(wn)                                      # f = valueTerm(*n)
        ld.gstack[f] == fd || return FFALSE                 # f->definition != fd
    end
end

# PORT: pl-btree.c BeginPredDefs as PL_predicates_from_btree
"pl-btree.c's registration table (`BeginPredDefs(btree)`)."
const PL_predicates_from_btree = (
    PL_extension("\$btree_avl_put", 4, pl_btree_avl_put4_va, PL_FA_VARARGS),
    PL_extension("\$btree_avl_get", 3, pl_btree_avl_get3_va, PL_FA_VARARGS)
)
