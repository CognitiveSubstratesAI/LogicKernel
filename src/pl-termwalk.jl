# UPSTREAM: swipl-devel src/pl-termwalk.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2016, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# TERM WALKING — the explicit agendas SWI-Prolog's term primitives walk terms with, instead of
# recursing (a deep term would overflow the C stack; here, Julia's). Upstream is a file of
# variants that a client `#include`s after defining which it wants; ported here:
#   * the plain one (`term_agenda`, compiled when `AC_TERM_WALK` is NOT defined) — the arguments of
#     compounds, which pl-prims.c's `var_occurs_in` walks: on the CELLS (`cell_agenda`, below);
#   * `AC_TERM_WALK` (`ac_term_agenda`), which pl-termhash.c uses — a pre-order walk of every
#     subterm, compound arguments left to right;
#   * `AC_TERM_WALK_LR` (`term_agendaLR`) — the arguments of TWO compounds in step, which
#     pl-prims.c's `do_unify` walks: on the CELLS (`cell_agendaLR`, below);
#   * `AC_TERM_WALK_POP` (`term_agenda_P`) — one-sided like the plain one, and it also reports where each compound
#     ends (a pop count), which pl-trie.c's `trie_lookup_abstract` needs: on the CELLS (`cell_agenda_P`, last section).
#
# DIVERGES (`ac_term_agenda`, on terms): a C agenda walks a `Word*` into a compound's argument array;
# here a node is the compound, the child index of its next argument and how many are left (see
# `_comp_shape`). Upstream marks each compound it enters (`set_marked` on its functor cell)
# so that a cyclic term is refused instead of walked forever, and clears the marks as it leaves
# (`ac_clearTermAgenda`). Interface terms are finite trees with no cells to mark: `ac_pushTermAgenda`
# never meets a cycle, and there is nothing to clear. (A cyclic term exists on the cells only, whose
# walks keep upstream's marks.) Nor does `ac_nextTermAgenda`
# dereference a subterm, as upstream's does: it walks resolved terms, which have no bindings
# (`variant_hash_walk`). The segstack is a Vector.

# ── AC_TERM_WALK ─────────────────────────────────────────────────────────────────────────────────

# PORT: pl-termwalk.c acNode
"A compound whose arguments are being walked (pl-termwalk.c `acNode`)."
struct acNode{T}
    term::T             # the compound; the root term itself in the initial node
    location::Int       # child index of the next argument; 0: the root term itself
    size::Int           # arguments still to walk
end

# PORT: pl-termwalk.c ac_term_agenda
"The walk's agenda (pl-termwalk.c `ac_term_agenda`)."
mutable struct ac_term_agenda{T}
    work::acNode{T}                 # current work
    stack::Vector{acNode{T}}
end

# PORT: pl-termwalk.c ac_initTermAgenda
"An agenda that walks `t` and all its subterms (pl-termwalk.c)."
function ac_initTermAgenda(t)
    T = term_type(t)
    return ac_term_agenda{T}(acNode{T}(t, 0, 1), acNode{T}[])
end

# PORT: pl-termwalk.c ac_nextTermAgenda
"The next subterm in pre-order, or `nothing` when the walk is done (pl-termwalk.c)."
function ac_nextTermAgenda(a::ac_term_agenda{T})::Union{Nothing, T} where {T}
    while a.work.size == 0
        isempty(a.stack) && return nothing
        a.work = pop!(a.stack)
    end
    w = a.work
    a.work = acNode{T}(w.term, w.location + 1, w.size - 1)
    if w.location == 0                  # the initial node: the term itself
        return w.term
    end
    return child(w.term, w.location)
end

# PORT: pl-termwalk.c ac_pushTermAgenda
# DIVERGES: returns the compound's `(offset of argument 0, arity)` (see `_comp_shape`) where
# upstream returns its functor through `fp`; never refuses (no cycles).
"Walk the arguments of compound `t` next; its `(off, arity)` (pl-termwalk.c)."
function ac_pushTermAgenda(a::ac_term_agenda{T}, t::T)::Tuple{Int, Int} where {T}
    off, arity = _comp_shape(t)
    push!(a.stack, a.work)
    a.work = acNode{T}(t, off, arity)
    return (off, arity)
end

# PORT: pl-termwalk.c ac_clearTermAgenda
# DIVERGES: the C walks the whole agenda, from the current work down the stack, and calls `clear_marked` on the functor cell of
# each compound being walked (`a->work.term->definition`): the marks `ac_pushTermAgenda` set. Interface terms carry no
# marks (file header), so there is no cell to clear and the walk only drains the stack: the current work is the bottom node
# when the function returns, as in the C's `do { … } while(popSegStack(&a->stack, &a->work, acNode))`.
"Leave the agenda `a` with an empty stack, as pl-termwalk.c `ac_clearTermAgenda` does after clearing the marks."
function ac_clearTermAgenda(a::ac_term_agenda{T})::Nothing where {T}
    while true                                          # do { … } while(popSegStack(&a->stack, &a->work, acNode))
        # if ( a->work.term ) clear_marked((Word)&a->work.term->definition): no mark on an interface term
        isempty(a.stack) && break
        a.work = pop!(a.stack)
    end
    return nothing
end

# ── the LR agenda on CELLS (L1c sub-commit 4: do_unify over the global stack) ─────────────────────
# PORT: pl-termwalk.c term_agendaLR as cell_agendaLR
# DIVERGES: the two terms are global POSITIONS (the functor cell of each compound; an argument pair
# is `left + i`, `right + i`), so the walk reads cells, not terms. Reused by the local data: one
# allocation-free walk after the first.
"The two-term agenda over the argument cells of two compounds (pl-termwalk.c `term_agendaLR`)."
mutable struct cell_agendaLR
    left::Int                       # current work: the left compound's base position
    right::Int                      # … the right one's
    location::Int                   # the next pair's offset from the bases
    size::Int                       # pairs still to walk
    stack::Vector{NTuple{4, Int}}   # the work pushed aside: (left, right, location, size)
end

# PORT: pl-termwalk.c initTermAgendaLR as initCellAgendaLR!
"Start walking `count` argument pairs of the compounds at `left` and `right`, from offset `location` (pl-termwalk.c)."
function initCellAgendaLR!(
    a::cell_agendaLR, count::Int, left::Int, right::Int, location::Int
)::Nothing
    empty!(a.stack)
    a.left = left
    a.right = right
    a.location = location
    a.size = count
    return nothing
end

# PORT: pl-termwalk.c initTermAgendaLR0 as initCellAgendaLR0!
# DIVERGES: re-initialises an existing agenda, as `initCellAgendaLR!`; upstream sets `work.size` only (the other fields of the
# work are read after a push only), here the positions are left as they are.
"Start an agenda that walks nothing yet: the pairs come from `pushWorkCellAgendaLR!` (pl-termwalk.c `initTermAgendaLR0`)."
function initCellAgendaLR0!(a::cell_agendaLR)::Nothing
    empty!(a.stack)
    a.size = 0
    return nothing
end

# PORT: pl-termwalk.c clearTermAgendaLR as clearCellAgendaLR!
"Drop what is left of the walk (pl-termwalk.c)."
function clearCellAgendaLR!(a::cell_agendaLR)::Nothing
    empty!(a.stack)
    a.size = 0
    return nothing
end

# PORT: pl-termwalk.c nextTermAgendaLR as nextCellAgendaLR!
# DIVERGES: returns `(found, left, right)` — two POSITIONS — where upstream returns found and
# writes the pair through `lp`/`rp`, so no pair is boxed.
"The next pair of argument cells: `(true, p1, p2)`, or `(false, 0, 0)` when done (pl-termwalk.c)."
function nextCellAgendaLR!(a::cell_agendaLR)::Tuple{Bool, Int, Int}
    if a.size == 0
        isempty(a.stack) && return (false, 0, 0)
        a.left, a.right, a.location, a.size = pop!(a.stack)
    end
    i = a.location
    a.location += 1
    a.size -= 1
    return (true, a.left + i, a.right + i)
end

# PORT: pl-termwalk.c pushWorkAgendaLR as pushWorkCellAgendaLR!
"Walk `amount` argument pairs of the compounds at `left` and `right` from offset `location` next (pl-termwalk.c)."
function pushWorkCellAgendaLR!(
    a::cell_agendaLR, amount::Int, left::Int, right::Int, location::Int
)::Bool
    if a.size > 0
        push!(a.stack, (a.left, a.right, a.location, a.size))
    end
    a.left = left
    a.right = right
    a.location = location
    a.size = amount
    return true
end

# ── the LRD agenda on CELLS (copy_term: the depth of each pair, for size_abstract_term/3) ─────────
# PORT: pl-termwalk.c term_agendaLRD as cell_agendaLRD
# DIVERGES: as `cell_agendaLR` (positions, a vector for the segstack) with the `depth` of upstream's `aNodeLRD`; a
# type of its own so `do_unify`'s `cell_agendaLR` carries no depth.
"The two-term agenda with depth over the argument cells of two compounds (pl-termwalk.c `term_agendaLRD`)."
mutable struct cell_agendaLRD
    left::Int                       # current work: the left compound's base position
    right::Int                      # … the right one's
    location::Int                   # the next pair's offset from the bases
    size::Int                       # pairs still to walk
    depth::Int                      # work.depth: the nesting of the compound the pairs are arguments of
    stack::Vector{NTuple{5, Int}}   # the work pushed aside: (left, right, location, size, depth)
end

# PORT: pl-termwalk.c initTermAgendaLRD as initCellAgendaLRD!
"Start walking `count` argument pairs of the compounds at `left` and `right`, from offset `location`, at depth 0 (pl-termwalk.c)."
function initCellAgendaLRD!(
    a::cell_agendaLRD, count::Int, left::Int, right::Int, location::Int
)::Nothing
    empty!(a.stack)
    a.left = left
    a.right = right
    a.location = location
    a.size = count
    a.depth = 0
    return nothing
end

# PORT: pl-termwalk.c initTermAgendaLRD0 as initCellAgendaLRD0!
# DIVERGES: re-initialises an existing agenda (as `initCellAgendaLRD!`), whose `left`, `right`, `location` and `depth`
# are left as they were (the C struct is stack-allocated): the first work comes from `pushWorkCellAgendaLRD!`.
"Start an agenda with no pair to walk; the work comes from `pushWorkCellAgendaLRD!` (pl-termwalk.c `initTermAgendaLRD0`)."
function initCellAgendaLRD0!(a::cell_agendaLRD)::Nothing
    empty!(a.stack)
    a.size = 0
    return nothing
end

# PORT: pl-termwalk.c clearTermAgendaLRD as clearCellAgendaLRD!
"Drop what is left of the walk (pl-termwalk.c)."
function clearCellAgendaLRD!(a::cell_agendaLRD)::Nothing
    empty!(a.stack)
    a.size = 0
    return nothing
end

# PORT: pl-termwalk.c nextTermAgendaLRD as nextCellAgendaLRD!
# DIVERGES: as `nextCellAgendaLR!`; the pair's depth is `a.depth` after the call (upstream: `agenda.work.depth`).
"The next pair of argument cells: `(true, p1, p2)`, or `(false, 0, 0)` when done (pl-termwalk.c)."
function nextCellAgendaLRD!(a::cell_agendaLRD)::Tuple{Bool, Int, Int}
    if a.size == 0
        isempty(a.stack) && return (false, 0, 0)
        a.left, a.right, a.location, a.size, a.depth = pop!(a.stack)
    end
    i = a.location
    a.location += 1
    a.size -= 1
    return (true, a.left + i, a.right + i)
end

# PORT: pl-termwalk.c pushWorkAgendaLRD as pushWorkCellAgendaLRD!
"Walk `amount` argument pairs of the compounds at `left` and `right` from offset `location` next, one level deeper (pl-termwalk.c)."
function pushWorkCellAgendaLRD!(
    a::cell_agendaLRD, amount::Int, left::Int, right::Int, location::Int
)::Bool
    if a.size > 0
        push!(a.stack, (a.left, a.right, a.location, a.size, a.depth))
    end
    a.left = left
    a.right = right
    a.location = location
    a.size = amount
    a.depth += 1
    return true
end

# PORT: pl-termwalk.c term_agenda as cell_agenda
# DIVERGES: `work` is a LOCATION (`_deref_loc`'s: a global position, or `-i` for slot `i` — a slot
# only as the one-cell start) and a count, advanced one cell per argument; the segstack a vector,
# reused (L1d step 5). Location 0 is upstream's NULL.
"A one-sided cell agenda (pl-termwalk.c `term_agenda` on locations)."
mutable struct cell_agenda
    loc::Int                            # work.location
    size::Int                           # work.size
    const stack::Vector{NTuple{2, Int}} # stack
end

# PORT: pl-termwalk.c initTermAgenda as initCellAgenda!
# DIVERGES: re-initialises an existing agenda.
"Start agenda `a` at `size` cells from location `loc` (pl-termwalk.c)."
function initCellAgenda!(a::cell_agenda, size::Int, loc::Int)::Nothing
    empty!(a.stack)
    a.loc = loc
    a.size = size
    return nothing
end

# PORT: pl-termwalk.c clearTermAgenda as clearCellAgenda!
"Discard agenda `a`'s pending work (pl-termwalk.c)."
function clearCellAgenda!(a::cell_agenda)::Nothing
    empty!(a.stack)
    a.size = 0
    return nothing
end

# PORT: pl-termwalk.c nextTermAgendaNoDeRef as nextCellAgendaNoDeRef!
"The next location of agenda `a`, not dereferenced; 0 when it is done (pl-termwalk.c)."
@inline function nextCellAgendaNoDeRef!(a::cell_agenda)::Int
    if a.size == 0
        isempty(a.stack) && return 0
        a.loc, a.size = pop!(a.stack)
    end
    a.size -= 1
    l = a.loc
    a.loc = l + 1
    return l
end

# PORT: pl-termwalk.c pushWorkAgenda as pushWorkCellAgenda!
"Walk the `amount` cells from global position `start` next, keeping the current work (pl-termwalk.c)."
@inline function pushWorkCellAgenda!(a::cell_agenda, amount::Int, start::Int)::Nothing
    if amount > 0
        a.size > 0 && push!(a.stack, (a.loc, a.size))
        a.loc = start
        a.size = amount
    end
    return nothing
end

# ── AC_TERM_WALK_POP ──────────────────────────────────────────────────────────────

# PORT: pl-termwalk.c term_agenda_P as cell_agenda_P
# DIVERGES: as `cell_agenda` (locations, a count, the segstack a vector). `aNode_P` is the triple (location, size, depth);
# `depth` counts the compounds that end when `size` reaches 0 (the POP markers `nextTermAgenda_P` returns). Used by
# `trie_lookup_abstract` (src/pl-trie.jl).
"A one-sided cell agenda that reports where compounds end (pl-termwalk.c `term_agenda_P`, `AC_TERM_WALK_POP`)."
mutable struct cell_agenda_P
    loc::Int                            # work.location
    size::Int                           # work.size
    depth::Int                          # work.depth
    const stack::Vector{NTuple{3, Int}} # stack
end

# PORT: pl-termwalk.c initTermAgenda_P as initCellAgenda_P
# DIVERGES: a function returning a new agenda (upstream initialises a struct in place).
"A new agenda over `size` cells from location `loc` (pl-termwalk.c `initTermAgenda_P`)."
initCellAgenda_P(size::Int, loc::Int)::cell_agenda_P =
    cell_agenda_P(loc, size, 0, NTuple{3, Int}[])

# PORT: pl-termwalk.c clearTermAgenda_P as clearCellAgenda_P!
"Discard agenda `a`'s pending work (pl-termwalk.c `clearTermAgenda_P`)."
function clearCellAgenda_P!(a::cell_agenda_P)::Nothing
    empty!(a.stack)
    a.size = 0
    a.depth = 0
    return nothing
end

# PORT: pl-termwalk.c nextTermAgenda_P as nextCellAgenda_P!
# DIVERGES: the result is the pair `(location, popn)`: `(l, 0)` the next cell, not dereferenced (the caller does `deRef`);
# `(0, n)` upstream's `AC_TERM_POP(n)`, n compounds ended (`IS_AC_TERM_POP`); `(0, 0)` upstream's NULL, the agenda is done.
"The next location of agenda `a`, or the number of compounds that ended, or `(0, 0)` when done (pl-termwalk.c)."
@inline function nextCellAgenda_P!(a::cell_agenda_P)::Tuple{Int, Int}
    while a.size == 0
        popn = a.depth
        if popn > 0
            a.depth = 0
            return (0, popn)                            # return AC_TERM_POP(popn)
        end
        isempty(a.stack) && return (0, 0)               # !popSegStack
        a.loc, a.size, a.depth = pop!(a.stack)
    end
    a.size -= 1
    l = a.loc
    a.loc = l + 1
    return (l, 0)
end

# PORT: pl-termwalk.c pushWorkAgenda_P as pushWorkCellAgenda_P!
"Walk the `amount` cells from global position `start` next; when they are done a POP is reported (pl-termwalk.c)."
@inline function pushWorkCellAgenda_P!(a::cell_agenda_P, amount::Int, start::Int)::Nothing
    if a.size > 0
        push!(a.stack, (a.loc, a.size, a.depth))
        a.depth = 1
    else
        a.depth += 1
    end
    a.loc = start
    a.size = amount
    return nothing
end

# PORT: pl-termwalk.c pushWorkAgenda_P0 as pushWorkCellAgenda_P0!
"As `pushWorkCellAgenda_P!`, but never merges with the POP of the last argument (pl-termwalk.c)."
@inline function pushWorkCellAgenda_P0!(a::cell_agenda_P, amount::Int, start::Int)::Nothing
    push!(a.stack, (a.loc, a.size, a.depth))
    a.depth = 1
    a.loc = start
    a.size = amount
    return nothing
end

# ── AC_TERM_WALK_LRS ─────────────────────────────────────────────────────────────────────────────────────────────
# THE LRS AGENDA (DIVERGES): the two compounds are global POSITIONS (the functor cell of each, as
# `cell_agendaLR`); `popLRS` (`void (*)(Functor left, Functor right, void *data)`) is the agenda's type parameter `P`, a callable
# of the two positions and the data; `data` (`void *`) has the type parameter `D`. The agenda is built by `initCellAgendaLRS` and
# its arity is an argument (`arityFunctor(left->definition)` reads the functor table of the local data, which pl-global.jl defines
# after this file). Upstream compiles this variant only where `AC_TERM_WALK_LRS` is defined, which no file at the pin does.

# PORT: pl-termwalk.c aNodeLRS
"A pair of compounds whose arguments are being walked in step (pl-termwalk.c `aNodeLRS`)."
struct aNodeLRS{D}
    left::Int           # left compound: the position of its functor cell
    right::Int          # right compound
    arg::Int            # the next argument pair, 0-based; -1: the pop was called
    arity::Int          # arguments of the two compounds
    data::D             # void *data: handed to the pop function
end

# PORT: pl-termwalk.c term_agendaLRS as cell_agendaLRS
"The agenda of two compounds walked in step, with a pop function (pl-termwalk.c `term_agendaLRS`)."
mutable struct cell_agendaLRS{D, P}
    work::aNodeLRS{D}                   # current work
    pop::P                              # popLRS
    const stack::Vector{aNodeLRS{D}}    # stack
end

# PORT: pl-termwalk.c initTermAgendaLRS as initCellAgendaLRS
# DIVERGES: see the block's comment: a function returning a new agenda (upstream initialises a struct in place), with the arity
# of the two compounds as an argument.
"A new agenda that walks the compounds at `left` and `right` (of `arity` arguments) in step, calling `pop` after their last pair (pl-termwalk.c `initTermAgendaLRS`)."
function initCellAgendaLRS(
    left::Int, right::Int, arity::Int, pop::P, data::D
)::cell_agendaLRS{D, P} where {D, P}
    work = aNodeLRS{D}(left, right, 0, arity, data)
    return cell_agendaLRS{D, P}(work, pop, aNodeLRS{D}[])
end

# PORT: pl-termwalk.c pushWorkAgendaLRS as pushWorkCellAgendaLRS!
# DIVERGES: see the block's comment (`arity`); the push cannot fail (upstream's `pushSegStack` fails on no memory).
"Walk the compounds at `left` and `right` (of `arity` arguments) next, keeping the current work (pl-termwalk.c)."
function pushWorkCellAgendaLRS!(
    a::cell_agendaLRS{D, P}, left::Int, right::Int, arity::Int, data::D
)::Bool where {D, P}
    push!(a.stack, a.work)
    a.work = aNodeLRS{D}(left, right, 0, arity, data)
    return true
end

# PORT: pl-termwalk.c clearTermAgendaLRS as clearCellAgendaLRS!
# DIVERGES: see the block's comment.
"End the walk early: call `pop` for every pair of compounds whose `pop` was not called yet, the innermost first (pl-termwalk.c `clearTermAgendaLRS`)."
function clearCellAgendaLRS!(a::cell_agendaLRS{D, P})::Nothing where {D, P}
    while true                                              # do
        if a.work.arg != -1
            a.pop(a.work.left, a.work.right, a.work.data)
        end
        isempty(a.stack) && return nothing                  # while(popSegStack(&a->stack, &a->work, aNodeLRS))
        a.work = pop!(a.stack)
    end
end
