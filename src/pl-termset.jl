# UPSTREAM: swipl-devel src/pl-termset.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-termset.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# allow-new-artifact: a port of the pin's src/pl-termset.c, read in full from the pin (git show 18168e62) for this file
#
# TERM SETS (pl-termset.c): a set of term references ordered by the ADDRESS of the cell each names (`valTermRef(t)`), kept as an AA tree
# (Arne Andersson's balanced tree: `skew` and `split` after each insertion) whose nodes come from chunks of 256.
#
# DIVERGES (file-wide): `keyval(t)` is `valTermRef(t)` as an integer; a term reference is an index into the local slots here
# (`ld.slots[t + 1]`), injective and in the order of the cells' addresses, so the key is `t` itself. `malloc` cannot fail here, so `alloc_node`
# always gives a node. `free(c)` of a chunk is dropping the link (the collector owns it). Upstream's `pl-write.c` includes `pl-termset.h`
# and calls none of these at the pin.

const TERMNODE_CHUNK = 256

# PORT: pl-termset.c TermNode
"A node of the AA tree of a `term_set` (pl-termset.c `TermNode`)."
mutable struct TermNode
    key::term_t
    left::Union{Nothing, TermNode}
    right::Union{Nothing, TermNode}
    level::Int
end
TermNode() = TermNode(0, nothing, nothing, 0)

# PORT: pl-termset.c TermNodeChunk
"A chunk of `TERMNODE_CHUNK` nodes (pl-termset.c `TermNodeChunk`)."
mutable struct TermNodeChunk
    nodes::Vector{TermNode}
    used::Int
    next::Union{Nothing, TermNodeChunk}
end
TermNodeChunk(next::Union{Nothing, TermNodeChunk}) =
    TermNodeChunk([TermNode() for _ in 1:TERMNODE_CHUNK], 0, next)

# PORT: pl-termset.h term_set
"A set of term references (pl-termset.h `term_set`)."
mutable struct term_set
    root::Union{Nothing, TermNode}
    chunks::Union{Nothing, TermNodeChunk}
end
term_set() = term_set(nothing, nothing)

# PORT: pl-termset.c keyval
"The ordering key of term reference `t`: the address of its cell (pl-termset.c `keyval`)."
@inline keyval(t::term_t)::Int = t

# PORT: pl-termset.c alloc_node
"A fresh node for `t`, taken from the first chunk with room, else from a new chunk (pl-termset.c `alloc_node`)."
function alloc_node(s::term_set, t::term_t)::TermNode
    c = s.chunks
    if c === nothing || c.used >= TERMNODE_CHUNK            # if ( !c || c->used >= TERMNODE_CHUNK )
        c = TermNodeChunk(s.chunks)                         # c = malloc(sizeof(*c)); c->used = 0; c->next = s->chunks;
        s.chunks = c
    end
    c.used += 1
    n = c.nodes[c.used]                                     # TermNode *n = &c->nodes[c->used++];
    n.key = t
    n.left = nothing
    n.right = nothing
    n.level = 1

    return n
end

# PORT: pl-termset.c skew
"Remove a left horizontal link by a right rotation (pl-termset.c `skew`)."
function skew(n::Union{Nothing, TermNode})::Union{Nothing, TermNode}
    if n !== nothing && n.left !== nothing && n.left.level == n.level
        L = n.left
        n.left = L.right
        L.right = n
        return L
    end
    return n
end

# PORT: pl-termset.c split as termset_split
# DIVERGES: the name; `split` is `Base.split`'s, a new method here would hide it in the module.
"Remove two consecutive right horizontal links by a left rotation (pl-termset.c `split`)."
function termset_split(n::Union{Nothing, TermNode})::Union{Nothing, TermNode}
    if n !== nothing && n.right !== nothing && n.right.right !== nothing &&
            n.right.right.level == n.level
        R = n.right
        n.right = R.left
        R.left = n
        R.level += 1
        return R
    end
    return n
end

# PORT: pl-termset.c insert_node
# DIVERGES: `inserted` is the result's second element (upstream's `bool *inserted`).
"Insert `t` below `n`; the new subtree root and whether `t` was new (pl-termset.c `insert_node`)."
function insert_node(
    s::term_set, n::Union{Nothing, TermNode}, t::term_t
)::Tuple{Union{Nothing, TermNode}, Bool}
    if n === nothing
        return (alloc_node(s, t), true)
    end

    k, nk = keyval(t), keyval(n.key)

    if k < nk
        n.left, inserted = insert_node(s, n.left, t)
    elseif k > nk
        n.right, inserted = insert_node(s, n.right, t)
    else
        return (n, false)
    end

    n = skew(n)
    n = termset_split(n)

    return (n, inserted)
end

# PORT: pl-termset.c contains_node
"Whether the tree `n` holds `t` (pl-termset.c `contains_node`)."
function contains_node(n::Union{Nothing, TermNode}, t::term_t)::Bool
    k = keyval(t)
    while n !== nothing
        nk = keyval(n.key)
        if k < nk
            n = n.left
        elseif k > nk
            n = n.right
        else
            return true
        end
    end
    return false
end

# PORT: pl-termset.c new_term_set
"Make `s` an empty set (pl-termset.c `new_term_set`)."
function new_term_set(s::term_set)::Nothing
    s.root = nothing
    s.chunks = nothing
    return nothing
end

# PORT: pl-termset.c term_set_destroy
"Release the chunks of `s` and empty it (pl-termset.c `term_set_destroy`)."
function term_set_destroy(s::term_set)::Nothing
    c = s.chunks
    while c !== nothing
        next = c.next
        c.next = nothing                                    # free(c)
        c = next
    end
    s.chunks = nothing
    s.root = nothing
    return nothing
end

# PORT: pl-termset.c term_set_insert
"Add `t` to `s`; true if it was not in the set (pl-termset.c `term_set_insert`)."
function term_set_insert(s::term_set, t::term_t)::Bool
    s.root, inserted = insert_node(s, s.root, t)

    return inserted
end

# PORT: pl-termset.c term_set_contains
"Whether `t` is in `s` (pl-termset.c `term_set_contains`)."
function term_set_contains(s::term_set, t::term_t)::Bool
    return contains_node(s.root, t)
end
