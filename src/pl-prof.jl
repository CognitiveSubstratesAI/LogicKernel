# UPSTREAM: swipl-devel src/pl-prof.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-prof.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of the pin's src/pl-prof.c, read from the pin (git show 18168e62) for this file
#
# PROF1 and S13PROF1 (pl-prof.c): the profiler: the call tree (`call_node`, src/pl-incl.jl), its builders, called at the VM's call,
# exit and fail ports (src/pl-wam.jl), the clocks, `startProfiler` and `stopProfiler`, and the predicates that run it (profiler/2,
# '$profile'/4), read it ('$prof_sibling_of'/2, '$prof_node'/8, '$prof_procedure_data'/9, '$prof_procedures'/1,
# '$prof_statistics'/9) or reset it. SYNC: 11.1.0 5cb4b79f8, e1347f87a.
#
# DIVERGES (file-wide):
#   1. NODE POINTERS: see src/pl-incl.jl (an `Int` index into `ld.profile.node_table`).
#   2. NO SIGNAL HANDLER: the sampling modes take their ticks from a timer that posts a semaphore, read at the ports (see
#      `_drain_ticks`, below).
#   3. `resetProfiler`'s two `assert`s on `LD->gc._local_frames` and `_choice_count` are not made: the walks keep no such
#      counter (as `unmark_environments`, src/pl-gcwalk.jl).
#   4. A NODE THAT WAS FREED: the index a choice point keeps from before `reset_profiler` names no node: `lookback` ends there and
#      `profFail` leaves no current node, so the next call makes a root.
#   5. MEMORY: no `allocHeap`; the `prof_ref` chains are vectors (new references are pushed at the end and unified from the end,
#      upstream's order of `r->next = callers; callers = r`), so `free_relatives` empties a vector where C `freeHeap`s each link; `free_prof_index` has no twin.
#   6. THE MODULE REFERENCE (PROF1, third piece; read at the pin 18168e62): `profCall` takes a reference on the definition's module
#      with `acquireModulePtr` (pl-prof.c:1731), and `freeProfileNode` gives it back through the default profile type's `release`
#      entry, `prof_release_def` (`releaseModule(def->module)`, pl-prof.c:1345, 1925); both are ported. As upstream, a ROOT node's
#      references are never released (only the children of a freed node are: `freeProfileData` frees the roots without the release),
#      and a call that finds its node again takes a reference too. A foreign type's `release` gets the node's handle at the same
#      place. NOT PORTED: `node_name` exists under `#ifdef O_DEBUG` only, for `DEBUG(MSG_PROF_CALL, ..)` lines.
#   7. THE TIMER OF THE OTHER SYSTEMS (S13PLAT4): Windows' is `timeSetEvent`, as upstream, but it sets an event the ports read in the place
#      of calling `callTimer`, which has no twin; macOS has no `timer_create`, so it is a libdispatch timer. See `_setitimer`.

# No upstream twin: upstream's `allocHeapOrHalt` + `memset` of a node; its pointer is the index `ld.profile.node_table` gives it.
"Allocate a call node for `handle` of profile type `type`; its pointer (an `Int` index, never 0)."
function new_call_node!(
    ld::PL_local_data{T}, handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}, type::Int
)::Int where {T}
    push!(ld.profile.node_table, call_node{T}(handle, type))
    ld.profile.nodes += 1
    return length(ld.profile.node_table)
end

# ORIGINAL: `n->magic == PROFNODE_MAGIC` on a pointer: the node at `ptr`, or `nothing` (0, out of range, freed).
"The live call node a pointer indexes, or `nothing`."
function prof_node_at(
    ld::PL_local_data{T}, ptr::Int
)::Union{Nothing, call_node{T}} where {T}
    (ptr < 1 || ptr > length(ld.profile.node_table)) && return nothing
    n = ld.profile.node_table[ptr]
    (n === nothing || n.magic != PROFNODE_MAGIC) && return nothing
    return n
end

# PORT: pl-prof.c get_prof_status
"The `prof_status` the atom `t` names (`false`, `true`, `cputime`, `walltime`, `exact_walltime`, `exact_cputime`), or `nothing` with an error raised (pl-prof.c)."
function get_prof_status(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    k = sym_key(a)
    k == sym_key(mk_sym(T, Symbol("false"))) && return PROF_INACTIVE
    (k == sym_key(mk_sym(T, Symbol("true"))) || k == sym_key(mk_sym(T, :cputime))) &&
        return PROF_CPU
    k == sym_key(mk_sym(T, :walltime)) && return PROF_WALL
    k == sym_key(mk_sym(T, :exact_walltime)) && return PROF_WALL_EXACT
    k == sym_key(mk_sym(T, :exact_cputime)) && return PROF_CPU_EXACT
    PL_domain_error(ld, "profile_status", t)
    return nothing
end

# PORT: pl-prof.c prof_status_atom
"The atom naming the `prof_status` `s` (pl-prof.c)."
function prof_status_atom(::Type{T}, s::Int)::T where {T}
    s == PROF_CPU && return mk_sym(T, :cputime)
    s == PROF_WALL && return mk_sym(T, :walltime)
    s == PROF_WALL_EXACT && return mk_sym(T, :exact_walltime)
    s == PROF_CPU_EXACT && return mk_sym(T, :exact_cputime)
    return mk_sym(T, Symbol("false"))
end

# PORT: pl-prof.c get_node
"The node pointer in `'\$profile_node'(Ptr)` (`t`), or `nothing` with `type_error(profile_node, T)` raised (pl-prof.c)."
function get_node(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    if PL_is_functor(ld, t, mk_sym(T, Symbol("\$profile_node")), 1)     # FUNCTOR_dprof_node1 (ATOMS: `$profile_node`)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, t, a)
        ptr = PL_get_pointer(ld, a)                     # PL_get_pointer(a, &ptr)
        if ptr !== nothing && prof_node_at(ld, ptr) !== nothing
            return ptr
        end
    end
    PL_type_error(ld, "profile_node", t)               # PL_error(NULL, 0, NULL, ERR_TYPE, ATOM_profile_node, t)
    return nothing
end

# PORT: pl-prof.c unify_node
"Unify `t` with `'\$profile_node'(Ptr)` for the node `ptr` (pl-prof.c)."
function unify_node(ld::PL_local_data{T}, t::term_t, ptr::Int)::Bool where {T}
    PL_unify_functor(ld, t, mk_sym(T, Symbol("\$profile_node")), 1) || return false
    a = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, t, a)
    return PL_unify_pointer(ld, a, ptr)                 # PL_POINTER, node
end

# PORT: pl-prof.c $prof_sibling_of as pl_prof_sibling_of2_va
# (PRED_IMPL("$prof_sibling_of", 2, prof_sibling_of, PL_FA_NONDETERMINISTIC))
# DIVERGES: file-wide 1: the REDO pointer is the sibling's node pointer.
"""
`'\$prof_sibling_of'(?Child, ?Parent)`: generate the call hierarchy; with Parent `-`, the roots (pl-prof.c).
"""
function pl_prof_sibling_of2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    ctl = PL_foreign_control(PL__ctx)
    sibling = 0
    if ctl == FRG_FIRST_CALL
        if !PL_is_variable(ld, A1)
            s = get_node(ld, A1)
            if s !== nothing
                par = prof_node_at(ld, s)::call_node{T}
                if par.parent != 0
                    return unify_node(ld, A2, par.parent) ? FTRUE : FFALSE
                end
            end
            return FFALSE
        else
            a = PL_get_atom(ld, A2)
            if a !== nothing && sym_key(a) == sym_key(mk_sym(T, :(-)))
                sibling = ld.profile.roots
            else
                p = get_node(ld, A2)
                p === nothing && return FFALSE
                sibling = (prof_node_at(ld, p)::call_node{T}).siblings
            end
        end
        sibling == 0 && return FFALSE
    elseif ctl == FRG_REDO
        sibling = PL_foreign_context_address(PL__ctx)   # CTX_PTR
    else                                                # FRG_CUTTED
        return FTRUE
    end
    unify_node(ld, A1, sibling) || return FFALSE
    nxt = (prof_node_at(ld, sibling)::call_node{T}).next
    nxt != 0 && return PL_retry_address(nxt)            # ForeignRedoPtr(sibling->next)
    return FTRUE
end

# PORT: pl-prof.c identify_def
"Unify `t` with the definition `handle` as `Module:Name/Arity` (pl-prof.c: the type's `unify`)."
function identify_def(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, handle::Definition{T}
)::Bool where {T}
    return unify_definition(
        gd, ld, MODULE_user(gd), t, handle, 0, GP_QUALIFY | GP_NAMEARITY
    )
end

# ORIGINAL: `(*type->unify)(t, handle)` for the type at index `type`: the default type's function is `identify_def`, a foreign type's
# a C function (pl-prof.c:1049, 1300).
# The node (or the caller/callee entry) `n` is passed and not its handle: the type at `n.type` says what the handle is.
"Unify `t` with the identity of the handle of `n`, by the function of its profile type."
function _prof_type_unify(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, n::N
)::Bool where {T, N}
    ty = gd.profile.types[n.type]::PL_prof_type_t
    ty.builtin && return identify_def(gd, ld, t, n.handle::Definition{T})
    return ccall(ty.unify, Bool, (term_t, Ptr{Cvoid}), t, n.handle::Ptr{Cvoid})
end

# PORT: pl-prof.c unify_node_id
"Unify `t` with the identity of the node `n` (pl-prof.c)."
function unify_node_id(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, n::call_node{T}
)::Bool where {T}
    if (gd.profile.types[n.type]::PL_prof_type_t).magic == PROFTYPE_MAGIC
        return _prof_type_unify(gd, ld, t, n)    # (*n->type->unify)(t, n->handle)
    end
    return PL_unify_pointer(ld, t, UInt(n.handle::Ptr{Cvoid}) % Int)    # a type nobody registered
end

# PORT: pl-prof.c $prof_node as pl_prof_node8_va
# (PRED_IMPL("$prof_node", 8, prof_node, 0))
"`'\$prof_node'(+Node, -Pred, -Calls, -Redos, -Exits, -Recursive, -Ticks, -SiblingTicks)` (pl-prof.c)."
function pl_prof_node8_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    ptr = get_node(ld, PL__t0)
    ptr === nothing && return FFALSE
    n = prof_node_at(ld, ptr)::call_node{T}
    collectSiblingsTime(ld)
    return if (
        unify_node_id(gd, ld, PL__t0 + 1, n) &&
        PL_unify_uint64(ld, PL__t0 + 2, n.calls % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 3, (n.exits + n.fails - n.calls) % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 4, n.exits % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 5, n.recur % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 6, n.ticks % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 7, n.sibling_ticks % UInt64)
    )
        FTRUE
    else
        FFALSE
    end
end

# The kinds of a reference: a real definition, or one of the two special handles (pl-prof.c: `(Definition)0` and
# `(Definition)1`); the `handle` of the last two is `nothing`. `PROF_REF_DEF` has no upstream twin.
const PROF_REF_DEF = 0
# PORT: pl-prof.c DEF_SPONTANEOUS as PROF_REF_SPONTANEOUS
# DIVERGES: the special handle is a kind of a reference, its `handle` being `nothing` then.
const PROF_REF_SPONTANEOUS = 1
# PORT: pl-prof.c DEF_RECURSIVE as PROF_REF_RECURSIVE
# DIVERGES: the special handle is a kind of a reference, its `handle` being `nothing` then.
const PROF_REF_RECURSIVE = 2

# ORIGINAL: upstream tells the two special handles by their value (`r->handle == DEF_SPONTANEOUS`), so a foreign handle of the value 0 or 1
# is listed as they are.
"The kind of a reference to the node `n`."
function _prof_ref_kind(n::call_node{T})::Int where {T}
    handle = n.handle
    handle isa Ptr{Cvoid} || return PROF_REF_DEF
    handle == C_NULL && return PROF_REF_SPONTANEOUS
    return handle == Ptr{Cvoid}(1) ? PROF_REF_RECURSIVE : PROF_REF_DEF
end

# PORT: pl-prof.c add_prof_mem
"The sum of two memory records (pl-prof.c; SYNC: 11.1.0 e1347f87a)."
add_prof_mem(to::prof_mem, from::prof_mem)::prof_mem =
    prof_mem(to.allocated + from.allocated, to.discarded + from.discarded)

# PORT: pl-prof.c sub_prof_mem
"The memory record `to` less `from` (pl-prof.c; SYNC: 11.1.0 e1347f87a)."
sub_prof_mem(to::prof_mem, from::prof_mem)::prof_mem =
    prof_mem(to.allocated - from.allocated, to.discarded - from.discarded)

# PORT: pl-prof.c prof_ref
"A caller or callee of a procedure in the summary (pl-prof.c `struct prof_ref`)."
mutable struct prof_ref{T}
    kind::Int                                   # PROF_REF_DEF, _SPONTANEOUS or _RECURSIVE
    handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}       # Procedure handle
    type::Int
    cycle::Int
    ticks::Int
    sibling_ticks::Int
    mem::prof_mem
    sibling_mem::prof_mem
    calls::Int                                  # calls to/from this predicate
    redos::Int                                  # redos to/from this predicate
    exits::Int                                  # exits to/from this predicate
end

# PORT: pl-prof.c node_sum
"The summary of one procedure over the call tree (pl-prof.c `node_sum`)."
mutable struct node_sum{T}
    ticks::Int
    sibling_ticks::Int
    mem::prof_mem
    sibling_mem::prof_mem
    calls::Int
    redos::Int
    exits::Int
    recur::Int
    callers::Vector{prof_ref{T}}
    callees::Vector{prof_ref{T}}
end
node_sum{T}() where {T} = node_sum{T}(
    0, 0, prof_mem(), prof_mem(), 0, 0, 0, 0, prof_ref{T}[], prof_ref{T}[]
)

# PORT: pl-prof.c free_relatives
# DIVERGES: file-wide 5: the chain is a Vector, emptied where C walks `r->next` and `freeHeap`s each link.
"Free a chain of callers or callees (pl-prof.c)."
function free_relatives(refs::Vector{prof_ref{T}})::Nothing where {T}
    empty!(refs)
    return nothing
end

# PORT: pl-prof.c node_redos
"The redos of a node: its exits and fails beyond its calls (a call still running counts none; pl-prof.c)."
function node_redos(n::call_node{T})::Int where {T}
    left = n.exits + n.fails
    return left > n.calls ? left - n.calls : 0
end

# PORT: pl-prof.c add_parent_ref
"Add the node `self` to the callers of `sum`: `handle` (`kind`) its parent (pl-prof.c)."
function add_parent_ref!(
    sum::node_sum{T}, self::call_node{T}, kind::Int,
    handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}, type::Int, cycle::Int
)::Nothing where {T}
    sum.calls += self.calls
    sum.redos += node_redos(self)
    sum.exits += self.exits

    for r in sum.callers
        if r.kind == kind && r.handle === handle && r.cycle == cycle
            r.calls += self.calls
            r.redos += node_redos(self)
            r.exits += self.exits
            r.ticks += self.ticks
            r.sibling_ticks += self.sibling_ticks
            r.mem = add_prof_mem(r.mem, self.mem)
            r.sibling_mem = add_prof_mem(r.sibling_mem, self.sibling_mem)
            return nothing
        end
    end

    push!(
        sum.callers,
        prof_ref{T}(
            kind,
            handle,
            type,
            cycle,
            self.ticks,
            self.sibling_ticks,
            self.mem,
            self.sibling_mem,
            self.calls,
            node_redos(self),
            self.exits
        )
    )
    return nothing
end

# PORT: pl-prof.c add_recursive_ref
"Add `count` recursive calls to the callers of `sum` (pl-prof.c)."
function add_recursive_ref!(sum::node_sum{T}, count::Int, cycle::Int)::Nothing where {T}
    for r in sum.callers
        if r.kind == PROF_REF_RECURSIVE && r.cycle == cycle
            r.calls += count
            return nothing
        end
    end
    push!(
        sum.callers,
        prof_ref{T}(
            PROF_REF_RECURSIVE, nothing, 0, cycle, 0, 0, prof_mem(), prof_mem(), count, 0, 0
        )
    )
    return nothing
end

# PORT: pl-prof.c add_sibling_ref
"Add the node `sibling` to the callees of `sum` (pl-prof.c)."
function add_sibling_ref!(
    sum::node_sum{T}, sibling::call_node{T}, cycle::Int
)::Nothing where {T}
    kind = _prof_ref_kind(sibling)
    handle = kind == PROF_REF_DEF ? sibling.handle : nothing
    for r in sum.callees
        if r.kind == kind && r.handle === handle && r.cycle == cycle
            r.calls += sibling.calls
            r.redos += node_redos(sibling)
            r.exits += sibling.exits
            r.ticks += sibling.ticks
            r.sibling_ticks += sibling.sibling_ticks
            r.mem = add_prof_mem(r.mem, sibling.mem)
            r.sibling_mem = add_prof_mem(r.sibling_mem, sibling.sibling_mem)
            return nothing
        end
    end
    push!(
        sum.callees,
        prof_ref{T}(
            kind, handle, sibling.type, cycle, sibling.ticks,
            sibling.sibling_ticks, sibling.mem, sibling.sibling_mem,
            sibling.calls, node_redos(sibling), sibling.exits
        )
    )
    return nothing
end

# pl-prof.c on the index: $prof_procedure_data/9 sums the nodes of one handle. Walking the whole call tree for each predicate makes
# collecting all data quadratic, so we index the tree once: for each handle the nodes in depth-first order and, for each node, the number
# of its ancestors with the same handle (`seen`, the cycle). The index only depends on the shape of the tree, which only changes when a
# node is added or all nodes are freed. It is thus valid as long as LD->profile.nodes is unchanged. (SYNC: 11.1.0 5cb4b79f8)
const PROF_INDEX_SIGNAL_CHECK = 0xffff          # check signals every 64K nodes

# PORT: pl-prof.c handle_nodes
"The nodes of `handle` in the index `idx`, a new empty record when there is none (pl-prof.c)."
function handle_nodes(
    idx::prof_index{T}, handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}
)::prof_handle_nodes{T} where {T}
    h = get(idx.table, handle, nothing)
    if h === nothing
        h = prof_handle_nodes{T}(idx.all, 0, prof_occurrence{T}[])
        idx.all = h
        idx.table[handle] = h
    end
    return h
end

# PORT: pl-prof.c add_occurrence
# DIVERGES: no `false` for a failing `realloc`: `push!` throws.
"Add the node `n` to the nodes `h` of its handle (pl-prof.c)."
function add_occurrence(h::prof_handle_nodes{T}, n::call_node{T})::Nothing where {T}
    push!(h.occurrences, prof_occurrence{T}(n, h.depth))
    return nothing
end

# PORT: pl-prof.c get_prof_index
# DIVERGES: no `free_prof_index`: an index nobody refers to is the garbage collector's.
"The index of the call tree, built if the tree changed; `nothing` with an exception on a signal (pl-prof.c)."
function get_prof_index(ld::PL_local_data{T})::Union{Nothing, prof_index{T}} where {T}
    idx = ld.profile.index
    visited = 0

    idx !== nothing && idx.nodes == ld.profile.nodes && return idx

    ld.profile.index = nothing
    idx = prof_index{T}()

    rootp = ld.profile.roots
    while rootp != 0
        root = prof_node_at(ld, rootp)::call_node{T}
        n = root
        while true
            visited += 1                                # enter n
            if (visited & PROF_INDEX_SIGNAL_CHECK) == 0 && PL_handle_signals(ld) < 0
                return nothing
            end
            h = handle_nodes(idx, n.handle)
            add_occurrence(h, n)
            h.depth += 1
            if n.siblings != 0
                n = prof_node_at(ld, n.siblings)::call_node{T}
                continue
            end

            while true                                  # leave n
                h = idx.table[n.handle]
                h.depth -= 1
                n === root && @goto next_root
                if n.next != 0
                    n = prof_node_at(ld, n.next)::call_node{T}
                    break
                end
                n = prof_node_at(ld, n.parent)::call_node{T}
            end
        end
        @label next_root
        rootp = root.next
    end

    idx.nodes = ld.profile.nodes
    ld.profile.index = idx
    return idx
end

# PORT: pl-prof.c sum_node
"Add the node `n`, which has `seen` ancestors of the same handle, to `sum` (pl-prof.c)."
function sum_node(
    ld::PL_local_data{T}, n::call_node{T}, sum::node_sum{T}, seen::Int
)::Nothing where {T}
    sum.ticks += n.ticks
    sum.mem = add_prof_mem(sum.mem, n.mem)
    if seen == 0
        sum.sibling_ticks += n.sibling_ticks
        sum.sibling_mem = add_prof_mem(sum.sibling_mem, n.sibling_mem)
    else                                                # nested: n's ticks are in the outer siblings
        sum.sibling_ticks -= n.ticks
        sum.sibling_mem = sub_prof_mem(sum.sibling_mem, n.mem)
    end

    if n.parent != 0
        p = prof_node_at(ld, n.parent)::call_node{T}
        kind = _prof_ref_kind(p)
        add_parent_ref!(
            sum, n, kind, kind == PROF_REF_DEF ? p.handle : nothing, p.type, seen
        )
    else
        add_parent_ref!(sum, n, PROF_REF_SPONTANEOUS, nothing, 0, seen)
    end

    n.recur != 0 && add_recursive_ref!(sum, n.recur, seen)

    s = n.siblings
    while s != 0
        sn = prof_node_at(ld, s)::call_node{T}
        add_sibling_ref!(sum, sn, seen)
        s = sn.next
    end
    return nothing
end

# ORIGINAL: `PL_unify_term(t, PL_FUNCTOR, FUNCTOR_mem4, PL_INT64, .., PL_INT64, .., PL_INT64, .., PL_INT64, ..)`, three times in pl-prof.c.
"Unify `t` with `mem(a1, a2, a3, a4)`."
function _unify_mem4(
    ld::PL_local_data{T}, t::term_t, a1::Int, a2::Int, a3::Int, a4::Int
)::Bool where {T}
    PL_unify_functor(ld, t, mk_sym(T, :mem), 4) || return false
    a = PL_new_term_ref(ld)
    vals = (a1, a2, a3, a4)
    for i in 1:4
        _PL_get_arg(ld, i, t, a)
        PL_unify_int64(ld, a, vals[i]) || return false
    end
    return true
end

# PORT: pl-prof.c unify_relatives
"Unify the list `list` with the `node/8` terms of the references `refs` (pl-prof.c)."
function unify_relatives(
    gd::PL_global_data{T}, ld::PL_local_data{T}, list::term_t, refs::Vector{prof_ref{T}}
)::Bool where {T}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    for r in Iterators.reverse(refs)                    # upstream's chain: the last added first
        PL_unify_list(ld, tail, head, tail) || return false

        PL_put_variable(ld, tmp)
        rc = if r.kind == PROF_REF_SPONTANEOUS
            PL_unify_atom(ld, tmp, mk_sym(T, Symbol("<spontaneous>")))
        elseif r.kind == PROF_REF_RECURSIVE
            PL_unify_atom(ld, tmp, mk_sym(T, Symbol("<recursive>")))
        else
            _prof_type_unify(gd, ld, tmp, r)         # (*r->type->unify)(tmp, r->handle)
        end

        rc || return false
        PL_unify_functor(ld, head, mk_sym(T, :node), 8) || return false
        a = PL_new_term_ref(ld)
        vals = (nothing, r.cycle, r.ticks, r.sibling_ticks, r.calls, r.redos, r.exits)
        for i in 1:7
            _PL_get_arg(ld, i, head, a)
            ok = i == 1 ? PL_unify(ld, a, tmp) : PL_unify_int64(ld, a, vals[i]::Int)
            ok || return false
        end
        _PL_get_arg(ld, 8, head, a)
        _unify_mem4(
            ld, a, r.mem.allocated, r.sibling_mem.allocated, r.mem.discarded,
            r.sibling_mem.discarded
        ) || return false
    end

    return PL_unify_nil(ld, tail)
end

# PORT: pl-prof.c get_def
# DIVERGES: the handle is the answer, `nothing` where upstream answers false. Quiet: `get_handle` offers the term to the other types next.
"The definition the `Name/Arity` or the head in `t` names, or `nothing` (a failure; pl-prof.c)."
function get_def(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Definition{T}} where {T}
    proc = get_procedure(gd, ld, t, GP_FIND | GP_NAMEARITY | GP_TYPE_QUIET)
    proc === nothing && return nothing                  # a bad name or arity keeps its error, as upstream's get_functor
    return proc.definition
end

# PORT: pl-prof.c get_handle
# DIVERGES: the handle is the answer, `nothing` when no type knows the term.
"The profile handle `t` names, offered to every registered type in turn (pl-prof.c)."
function get_handle(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Definition{T}, Ptr{Cvoid}} where {T}
    for i in 1:MAX_PROF_TYPES
        ty = gd.profile.types[i]
        ty === nothing && continue
        if ty.builtin
            def = get_def(gd, ld, t)
            def === nothing || return def
        elseif ty.get != C_NULL
            handle = Ref{Ptr{Cvoid}}(C_NULL)
            ccall(ty.get, Bool, (term_t, Ptr{Ptr{Cvoid}}), t, handle) && return handle[]
        end
    end
    return nothing
end

# PORT: pl-prof.c prof_release_def
# DIVERGES: the database and the local data are arguments (`releaseModule` frees a destroyed module through `unallocModule`, which
# resets the source and typein modules); `def->module` is the index `def.module_` into the database's module table.
"Give back the module reference `profCall` took for `def`: the default profile type's `release` (pl-prof.c)."
function prof_release_def(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Nothing where {T}
    releaseModule(gd, ld, gd.modules[def.module_])
    return nothing
end

# PORT: pl-prof.c $prof_procedure_data as pl_prof_procedure_data9_va
# (PRED_IMPL("$prof_procedure_data", 9, prof_procedure_data, PL_FA_TRANSPARENT)) SYNC: 11.1.0 5cb4b79f8, e1347f87a
"""
`'\$prof_procedure_data'(+PI, -Ticks, -TicksSiblings, -Calls, -Redos, -Exits, -Callers, -Callees, -Memory)`: Memory is
`mem(Allocated, AllocatedSiblings, Discarded, DiscardedSiblings)`, in bytes of global stack (pl-prof.c).
"""
function pl_prof_procedure_data9_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    handle = get_handle(gd, ld, PL__t0)
    handle === nothing && return FFALSE
    collectSiblingsTime(ld)
    idx = get_prof_index(ld)
    idx === nothing && return FFALSE
    h = get(idx.table, handle, nothing)
    h === nothing && return FFALSE                      # nothing known about this one

    sum = node_sum{T}()
    for i in 0:(length(h.occurrences) - 1)
        if (i & PROF_INDEX_SIGNAL_CHECK) == PROF_INDEX_SIGNAL_CHECK &&
            PL_handle_signals(ld) < 0
            free_relatives(sum.callers)
            free_relatives(sum.callees)
            return FFALSE
        end
        o = h.occurrences[i + 1]
        sum_node(ld, o.node, sum, o.seen)
    end

    rc = (
        PL_unify_uint64(ld, PL__t0 + 1, sum.ticks % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 2, sum.sibling_ticks % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 3, sum.calls % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 4, sum.redos % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 5, sum.exits % UInt64) &&
        unify_relatives(gd, ld, PL__t0 + 6, sum.callers) &&
        unify_relatives(gd, ld, PL__t0 + 7, sum.callees) &&
        _unify_mem4(
            ld, PL__t0 + 8, sum.mem.allocated, sum.sibling_mem.allocated, sum.mem.discarded,
            sum.sibling_mem.discarded
        )
    )

    free_relatives(sum.callers)
    free_relatives(sum.callees)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-prof.c $prof_procedures as pl_prof_procedures1_va
# (PRED_IMPL("$prof_procedures", 1, prof_procedures, 0)) SYNC: 11.1.0 5cb4b79f8
"""
`'\$prof_procedures'(-Ids)`: the list of the identifier of each procedure or other profiled object that has a node in the call tree, in
no particular order (pl-prof.c).
"""
function pl_prof_procedures1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    tail = PL_copy_term_ref(ld, PL__t0)
    head = PL_new_term_ref(ld)

    idx = get_prof_index(ld)
    idx === nothing && return FFALSE

    h = idx.all
    while h !== nothing
        if !PL_unify_list(ld, tail, head, tail) ||
            !unify_node_id(gd, ld, head, h.occurrences[1].node)
            return FFALSE
        end
        h = h.next
    end

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: pl-prof.c $prof_statistics as pl_prof_statistics9_va
# (PRED_IMPL("$prof_statistics", 9, prof_statistics, 0)) SYNC: 11.1.0 e1347f87a
"""
`'\$prof_statistics'(-Samples, -Ticks, -AccountingTicks, -Time, -Nodes, -Period, -Ports, -Mode, -Memory)`: Memory is `mem(Allocated,
Discarded, GCReclaimed, GCCount)`, the global stack (bytes) allocated, discarded by backtracking and reclaimed by GC while profiling and
the number of garbage collections (pl-prof.c).
"""
function pl_prof_statistics9_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p = ld.profile
    ports = if p.ports_control == PROFC_FALSE
        Symbol("false")
    elseif p.ports_control == PROFC_TRUE
        Symbol("true")
    else
        :classic
    end
    return if (
        PL_unify_uint64(ld, PL__t0, p.samples % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 1, p.ticks % UInt64) &&
        PL_unify_uint64(ld, PL__t0 + 2, p.accounting_ticks % UInt64) &&
        PL_unify_float(ld, PL__t0 + 3, p.time) &&
        PL_unify_uint64(ld, PL__t0 + 4, p.nodes % UInt64) &&
        PL_unify_integer(ld, PL__t0 + 5, p.sample_period) &&
        PL_unify_atom(ld, PL__t0 + 6, mk_sym(T, ports)) &&
        PL_unify_atom(ld, PL__t0 + 7, prof_status_atom(T, p.mode)) &&
        _unify_mem4(
            ld, PL__t0 + 8, p.mem.allocated, p.mem.discarded, p.mem.gc_reclaimed,
            p.mem.gc_count
        )
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-prof.c collectSiblingsNode
# SYNC: 11.1.0 5cb4b79f8 (no recursion)
"""
Compute `sibling_ticks` and `sibling_mem` of the tree below `root`: the sums of the ticks and memory of all nodes below a node. A
depth-first walk without recursion: each node adds its totals to its parent when we leave it (pl-prof.c).
"""
function collectSiblingsNode(
    ld::PL_local_data{T}, root::call_node{T}
)::Nothing where {T}
    n = root

    root.sibling_ticks = 0
    root.sibling_mem = prof_mem()

    while true
        if n.siblings != 0                              # enter the first child
            n = prof_node_at(ld, n.siblings)::call_node{T}
            n.sibling_ticks = 0
            n.sibling_mem = prof_mem()
            continue
        end

        while true                                      # leave n
            n === root && return nothing
            p = prof_node_at(ld, n.parent)::call_node{T}
            p.sibling_ticks += n.ticks + n.sibling_ticks
            p.sibling_mem = add_prof_mem(p.sibling_mem, n.mem)
            p.sibling_mem = add_prof_mem(p.sibling_mem, n.sibling_mem)
            if n.next != 0                              # enter the next child of p
                n = prof_node_at(ld, n.next)::call_node{T}
                n.sibling_ticks = 0
                n.sibling_mem = prof_mem()
                break
            end
            n = p
        end
    end
end

# PORT: pl-prof.c collectSiblingsTime
"Propagate the leaf ticks up the tree, once until the tree changes (pl-prof.c)."
function collectSiblingsTime(ld::PL_local_data{T})::Nothing where {T}
    if !ld.profile.sum_ok
        n = ld.profile.roots
        while n != 0
            nn = prof_node_at(ld, n)::call_node{T}
            collectSiblingsNode(ld, nn)
            n = nn.next
        end
        ld.profile.sum_ok = true
    end
    return nothing
end

# PORT: pl-prof.c freeProfileNode
# DIVERGES: the node's slot keeps `nothing`. A child whose `handle` is `nothing` (a node `new_call_node!` made without a definition: no
# C node of the default type has no handle) has no module to release and is skipped; the profile type is its index (0: NULL).
"Free the node `ptr` and its subtree, releasing the handle of each child by its profile type (pl-prof.c)."
function freeProfileNode(ld::PL_local_data{T}, ptr::Int)::Nothing where {T}
    node = prof_node_at(ld, ptr)::call_node{T}
    n = node.siblings
    while n != 0
        nn = prof_node_at(ld, n)::call_node{T}
        nxt = nn.next

        h = nn.handle
        if nn.type == PROF_TYPE_DEFAULT && h isa Definition{T}
            prof_release_def(_query_gd(ld), ld, h)              # (*n->type->release)(n->handle)
        elseif nn.type != 0 && h isa Ptr{Cvoid}
            release = (_query_gd(ld).profile.types[nn.type]::PL_prof_type_t).release
            release == C_NULL || ccall(release, Cvoid, (Ptr{Cvoid},), h)
        end

        freeProfileNode(ld, n)
        n = nxt
    end
    node.magic = 0
    ld.profile.node_table[ptr] = nothing
    ld.profile.nodes -= 1
    return nothing
end

# PORT: pl-prof.c free_prof_index
# DIVERGES: the index is the collector's once nothing holds it; the field that holds it is emptied.
"Drop the index of the profiler's nodes by handle (pl-prof.c `free_prof_index`)."
function free_prof_index(ld::PL_local_data{T})::Nothing where {T}
    ld.profile.index = nothing
    return nothing
end

# PORT: pl-prof.c freeProfileData
"Free the whole call tree (pl-prof.c)."
function freeProfileData(ld::PL_local_data{T})::Nothing where {T}
    n = ld.profile.roots
    ld.profile.roots = 0
    ld.profile.current = 0
    free_prof_index(ld)                                 # free_prof_index(LD->profile.index)

    while n != 0
        nxt = (prof_node_at(ld, n)::call_node{T}).next
        freeProfileNode(ld, n)
        n = nxt
    end

    @assert ld.profile.nodes == 0
    empty!(ld.profile.node_table)                       # (no pointer is live: a stale one is a type error)
    return nothing
end

# PORT: pl-prof.c stopProfiler
# DIVERGES: `WITH_LD_IF_PROFILING_AND(LD->profile.active)` is the local `p`, the profiled thread's local data; an engine without a
# database has no profiled thread. `ThreadCPUTime` is the profiled thread's clock, as upstream: another thread may stop a CPU profile
# (`PL_cleanup`, a `$profile/4` whose goal ended its own profile). There is no signal handler to reset.
"Stop the profiler of the thread that is profiled, whichever thread calls; always true (pl-prof.c)."
function stopProfiler(ld::PL_local_data{T})::Bool where {T}
    gd = ld.GD
    gd === nothing && return true
    p = gd.profile.thread
    p === nothing && return true
    p = p::PL_local_data{T}
    if p.profile.active != PROF_INACTIVE
        tend = if !PROF_IS_CPU(p.profile.active)
            WallTime(ld)
        elseif p === ld
            ThreadCPUTime(CPU_USER)
        else
            ThreadCPUTime(gd, p.thread_info, CPU_USER)
        end

        p.profile.time += tend - p.profile.time_at_start

        if PROF_IS_EXACT(p.profile.active)
            prof_charge(p, p.profile.current, false)
            if p.profile.active == PROF_CPU_EXACT
                prof_close_window(p, p.profile.clock.last, nothing, 0)
            else
                prof_convert_clock(p)
            end
        else
            p === ld && p.profile.statics.itimer != -1 && _drain_ticks(p)   # (the ticks since the last port)
            stopItimer(p)
        end
        prof_mem_charge(p, p.profile.current, p.profile.current)
        p.profile.mem.gc_reclaimed +=
            p.gc.stats.totals.global_gained - p.profile.mem.gc_start
        p.profile.mem.gc_count +=
            p.gc.stats.totals.collections - p.profile.mem.gc_count_start
        activateProfiler(p, PROF_INACTIVE)
    end
    return true
end

# PORT: pl-prof.c activateProfiler
"Set the profiler's state of this thread: refused while another profile runs, and for `exact_cputime` without a precise CPU clock (pl-prof.c)."
function activateProfiler(ld::PL_local_data{T}, active::Int)::Bool where {T}
    gd = _query_gd(ld)
    if active == PROF_CPU_EXACT
        ok, why = precise_thread_cpu_clock(ld)
        ok || return PL_not_implemented_feature(ld, why, "exact_cputime")
    end

    active != PROF_INACTIVE && disableProcedureGC(gd)       # we keep Definition pointers (SYNC: 11.1.0 ff01f74d8)

    p = ld.profile
    refused = false
    tid::term_t = 0
    msg = ""
    PL_LOCK(gd, L_THREAD)
    try
        profiling = gd.profile.thread
        refused = active != PROF_INACTIVE && profiling !== nothing
        if refused
            tid = PL_new_term_ref(ld)

            PL_unify_thread_id(ld, tid, ld.thread_info.pl_tid)
            msg = string(
                "Already profiling thread ",
                (profiling::PL_local_data{T}).thread_info.pl_tid
            )
        else
            p.active = active
            for i in 1:MAX_PROF_TYPES
                ty = gd.profile.types[i]
                if ty !== nothing && ty.activate != C_NULL
                    ccall(ty.activate, Cvoid, (Bool,), active != PROF_INACTIVE)
                end
            end

            if active != PROF_INACTIVE
                p.mode = active
                p.mem.last = prof_mem_clock(ld)
                p.mem.gc_start = ld.gc.stats.totals.global_gained
                p.mem.gc_count_start = ld.gc.stats.totals.collections
                p.time_at_start =
                    PROF_IS_CPU(active) ? ThreadCPUTime(CPU_USER) : WallTime(ld)
                p.time_at_last_tick = 0
                if PROF_IS_EXACT(active)
                    period = p.sample_period

                    invariant_tsc(ld)
                    period == 0 && (period = DEFAULT_SAMPLE_PERIOD)
                    c = p.clock
                    c.win_length = trunc(
                        Int, prof_clock_per_ns(ld) * Float64(period) * 1000.0
                    )
                    c.long_interval = trunc(
                        Int, prof_clock_per_ns(ld) * PROF_LONG_INTERVAL_NS
                    )
                    c.start_ns = prof_mono_ns(ld)
                    c.win_cpu = prof_thread_cpu_ns(ld)
                    c.start = prof_clock(ld)
                    c.last = c.start
                    c.win_start = c.start
                    c.raw = 0
                    c.accounting = 0
                    c.win_accounting = 0
                    c.win_nodes = 0
                end

                gd.profile.thread = ld
            else
                gd.profile.thread = nothing
            end
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    if refused
        return PL_error(
            ld, "", 0, msg, ERR_PERMISSION, mk_sym(T, :profile), mk_sym(T, :thread), tid
        )
    end

    updateAlerted(ld)

    p.sum_ok = false

    return true
end

# PORT: pl-prof.c startProfiler
# DIVERGES: no `set_sighandler`: `_setitimer` arms a timer that raises no signal (see `_drain_ticks`), and `timer_signal` has no twin.
"Start the profiler in mode `how`: the exact modes only activate it, the sampling modes arm the interval timer too (pl-prof.c)."
function startProfiler(ld::PL_local_data{T}, how::Int)::Bool where {T}
    PROF_IS_EXACT(how) && return activateProfiler(ld, how)  # no sampling
    if ld.profile.sample_period == 0                        # profiler/2 without $profile/4
        ld.profile.sample_period = DEFAULT_SAMPLE_PERIOD
    end

    @static if Sys.iswindows()                              # its startProfiler() samples the CPU time in both modes
        how = PROF_CPU
    end
    timer = how == PROF_CPU ? ITIMER_PROF : ITIMER_REAL

    activateProfiler(ld, how) || return false               # e.g., already profiling

    errno = _setitimer(ld, timer, ld.profile.sample_period) # period in usecs.
    if errno != 0
        activateProfiler(ld, PROF_INACTIVE)
        @static if Sys.iswindows()
            return PL_error(ld, "", 0, "", ERR_SYSCALL, "timeSetEvent", errno)
        end
        return PL_error(ld, "", 0, MSG_ERRNO, ERR_SYSCALL, "setitimer", errno)
    end

    ld.profile.statics.itimer = timer

    return true
end

# PORT: pl-prof.c prof_clear_environments
# DIVERGES: the frame is an index into `ld.frames` and the query an index into `ld.queries` (0 for NULL, as in `unmark_environments`,
# src/pl-gcwalk.jl); the debug counter
# `LD->gc._local_frames++` is not kept (the same as `unmark_environments`).
"Mark `fr` and its parents `FR_MARKED` while unmarked; the query the chain ends in, or 0 (pl-prof.c)."
function prof_clear_environments(ld::PL_local_data{T}, fr::Int)::Int where {T}
    fr == 0 && return 0
    while true
        f = ld.frames[fr]
        (f.flags & UInt32(FR_MARKED)) != 0 && return 0
        f.flags |= UInt32(FR_MARKED)
        f.prof_node = 0                                 # fr->prof_node = NULL
        f.parent != 0 || return queryOfFrame(ld, fr)    # Prolog --> C --> Prolog calls
        fr = f.parent
    end
end

# PORT: pl-prof.c prof_clear_choicepoints
# DIVERGES: the choice point is an index into `ld.choices` (0 for NULL); `LD->gc._choice_count++` is not kept.
"Mark the frames of the choice points `ch` and their parents (pl-prof.c)."
function prof_clear_choicepoints(ld::PL_local_data{T}, ch::Int)::Nothing where {T}
    while ch != 0
        c = ld.choices[ch]
        # LD->gc._choice_count++: not kept
        prof_clear_environments(ld, c.frame)
        ch = c.parent
    end
    return nothing
end

# PORT: pl-prof.c prof_clear_stacks
# DIVERGES: the frame, the choice point and the queries are indexes (0 for NULL, as `unmark_stacks`, src/pl-gcwalk.jl); the
# `assert(qf->magic == QID_MAGIC)` becomes a return when the walk ends in no query.
"Mark with `FR_MARKED` all the frames reachable from `fr` and `ch`, through the parent queries (pl-prof.c)."
function prof_clear_stacks(ld::PL_local_data{T}, fr::Int, ch::Int)::Nothing where {T}
    while fr != 0
        qf = prof_clear_environments(ld, fr)
        qf == 0 && return nothing                       # (upstream asserts a query here)
        prof_clear_choicepoints(ld, ch)
        q = ld.queries[qf]
        q.parent == 0 && break
        pq = ld.queries[q.parent]
        fr = pq.registers_fr != 0 ? pq.registers_fr : q.saved_environment
        ch = q.saved_bfr
    end
    return nothing
end

# PORT: pl-prof.c resetProfiler
# DIVERGES: file-wide 3 (the `LD->gc` counters' asserts are not made).
"Reset the profiler: stop it, free the call tree and the counters (pl-prof.c); true."
function resetProfiler(ld::PL_local_data{T})::Bool where {T}
    if ld.profile.active != PROF_INACTIVE                   # do not stop another thread
        stopProfiler(ld)
    end

    prof_clear_stacks(ld, ld.environment_frame, ld.BFR)
    unmark_stacks(ld, ld.environment_frame, ld.BFR, UInt32(FR_MARKED))

    freeProfileData(ld)
    ld.profile.samples = 0
    ld.profile.ticks = 0
    ld.profile.accounting_ticks = 0
    ld.profile.time = 0.0
    ld.profile.mem = ld_profile_mem()                   # memset(&LD->profile.mem, 0, ..)
    ld.profile.mode = PROF_INACTIVE
    ld.profile.accounting = false

    return true
end

# PORT: pl-prof.c reset_profiler as pl_reset_profiler0_va
# (PRED_IMPL("reset_profiler", 0, reset_profiler, 0))
"`reset_profiler`: free the profile data (pl-prof.c); true."
function pl_reset_profiler0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    resetProfiler(ld)
    return FTRUE
end

# PORT: pl-prof.c profile
# DIVERGES: `HAS_LD` is true: the caller has the profiled thread's local data.
"Tick the profiler by `count` nanoseconds: the leaf node of the call tree gets them, or the accounting (pl-prof.c `profile`)."
function profile!(ld::PL_local_data{T}, count::Int)::Nothing where {T}
    ld.profile.samples += 1
    ld.profile.ticks += count

    if ld.profile.accounting                            # we are updating nodes
        ld.profile.accounting_ticks += count
    else
        node = prof_node_at(ld, ld.profile.current)
        if node !== nothing
            node.ticks += count
        end
    end
    return nothing
end

# PORT: pl-prof.c profiler as pl_profiler2_va
# (PRED_IMPL("profiler", 2, profiler, 0))
"`profiler(-Old, +New)`: unify Old with the state of the profiler and set it to New (pl-prof.c)."
function pl_profiler2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    PL_unify_atom(ld, A1, prof_status_atom(T, ld.profile.active)) || return FFALSE
    rc = PL_compare(ld, A1, A2)
    rc == CMP_EQUAL && return FTRUE
    rc == CMP_ERROR && return FFALSE
    val = get_prof_status(ld, A2)
    val === nothing && return FFALSE
    val == ld.profile.active && return FTRUE

    if val != PROF_INACTIVE
        return startProfiler(ld, val) ? FTRUE : FFALSE
    else
        return stopProfiler(ld) ? FTRUE : FFALSE
    end
end

# ORIGINAL: C's `(unsigned int)x` as x86-64 compiles it: the double truncated to 64 bits, of which the low 32 are kept; an infinite,
# undefined or bigger one is the 64-bit minimum, whose low half is 0.
"The double `x` as an `unsigned int` of the pin's x86-64 build."
_uint_period(x::Float64)::Int =
    abs(x) < 9.223372036854775e18 ? Int(trunc(Int, x) % UInt32) : 0

# PORT: pl-prof.c $profile as pl_profile4_va
# (PRED_IMPL("$profile", 4, profile, PL_FA_TRANSPARENT))
# (a period out of `unsigned int` is undefined in C: `_uint_period` takes the value of the pin's x86-64 build)
"`'\$profile'(:Goal, +Status, +Ports, +Rate)`: run Goal under the profiler (pl-prof.c)."
function pl_profile4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    val = get_prof_status(ld, A2)
    val === nothing && return FFALSE

    ports_opt = PL_get_atom_ex(ld, A3)
    ports_opt === nothing && return FFALSE
    pk = sym_key(ports_opt)
    ld.profile.ports_control =
        if pk == sym_key(mk_sym(T, Symbol("false")))
            PROFC_FALSE
        elseif pk == sym_key(mk_sym(T, Symbol("true")))
            PROFC_TRUE
        else
            PROFC_CLASSIC
        end

    ld.profile.sample_period = DEFAULT_SAMPLE_PERIOD
    rate = PL_get_float_ex(ld, A4)
    rate === nothing && return FFALSE
    ld.profile.sample_period = _uint_period(1000000 / rate::Float64)

    resetProfiler(ld)
    startProfiler(ld, val) || return FFALSE
    rc = callProlog(_query_gd(ld), ld, 0, A1, PL_Q_PASS_EXCEPTION)
    stopProfiler(ld)

    return rc ? FTRUE : FFALSE
end

const PROF_LONG_INTERVAL_NS = 10000.0   # 10 usec
const PROF_EXACT_MAX_CLOCK_NS = 40.0    # auto: max cost of prof_clock()

# PORT: pl-prof.c prof_clock_cost_ns
# DIVERGES: the static `cost` is a field of the engine's `prof_statics`.
"The cost of one `prof_clock()` in nsec, measured once: the best of 3 runs of 1000 reads (pl-prof.c)."
function prof_clock_cost_ns(ld::PL_local_data{T})::Float64 where {T}
    st = ld.profile.statics
    if st.cost < 0.0
        sink = 0

        invariant_tsc(ld)
        for _ in 1:3                                    # min of 3 to avoid preemption
            t0 = prof_mono_ns(ld)
            for _ in 1:1000
                sink = xor(sink, prof_clock(ld))
            end
            c = Float64(prof_mono_ns(ld) - t0) / 1000.0
            if st.cost < 0.0 || c < st.cost
                st.cost = c
            end
        end
        Base.donotdelete(sink)                          # (`volatile` upstream)
    end
    return st.cost
end

# PORT: pl-prof.c precise_thread_cpu_clock
# DIVERGES: the result is (ok, why); the statics `ok` and `msg` are fields of the engine's `prof_statics`.
"Is `prof_thread_cpu_ns()` precise: does it advance twice within 3 ms, in steps below 0.1 ms? With the text that says why (pl-prof.c)."
function precise_thread_cpu_clock(ld::PL_local_data{T})::Tuple{Bool, String} where {T}
    st = ld.profile.statics
    if st.cpu_ok == -1
        step = 0
        changes = 0

        @static if Sys.iswindows()
            check_thread_cycles(st, _thread_cycles, () -> prof_mono_ns(ld))
        end
        start = prof_mono_ns(ld)                        # after check_thread_cycles()
        t0 = prof_thread_cpu_ns(ld)
        while changes < 2 && prof_mono_ns(ld) - start < 3000000
            t = prof_thread_cpu_ns(ld)
            if t != t0
                step = t - t0
                t0 = t
                changes += 1
            end
        end
        st.cpu_ok = (changes == 2 && step > 0 && step < 100000) ? 1 : 0
        msg = string(
            "thread CPU clock: ", changes, " changes in 3ms, last step ", step,
            " ns (need 2 changes, step < 100000 ns)"
        )
        @static if Sys.iswindows()
            msg = string(msg, _cycles_why(st))
        end
        @static if Sys.ARCH === :x86_64                 # #ifdef PROF_CLOCK_TSC
            msg = string(msg, "; invariant TSC: ", invariant_tsc(ld) ? "yes" : "no")
        end
        st.cpu_msg = msg
    end
    return (st.cpu_ok == 1, st.cpu_msg)
end

# PORT: pl-prof.c $prof_exact_ok as pl_prof_exact_ok1_va
# (PRED_IMPL("$prof_exact_ok", 1, prof_exact_ok, 0))
"`'\$prof_exact_ok'(+Clock)`: the atom check, true if the clock is cheap enough and, for `cpu`, the thread CPU clock is precise (pl-prof.c)."
function pl_prof_exact_ok1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    clock = PL_get_atom_ex(ld, PL__t0)
    clock === nothing && return FFALSE
    prof_clock_cost_ns(ld) > PROF_EXACT_MAX_CLOCK_NS && return FFALSE
    if sym_key(clock) == sym_key(mk_sym(T, :cpu))
        return precise_thread_cpu_clock(ld)[1] ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: pl-prof.c $prof_clock_cost as pl_prof_clock_cost1_va
# (PRED_IMPL("$prof_clock_cost", 1, prof_clock_cost, 0))
"`'\$prof_clock_cost'(-Nsec)`: the cost of reading the exact clock (pl-prof.c)."
function pl_prof_clock_cost1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return PL_unify_float(ld, PL__t0, prof_clock_cost_ns(ld)) ? FTRUE : FFALSE
end

# ── SECOND HALF of pl-prof.c: the dynamic call tree's builders (the VM's call, exit and fail ports) and the charge functions ──────
#
# `profCall`, `profResumeParent`, `profExit`, `profFail` and `prof_call` build the tree and count calls, exits, fails and recursion; the
# VM calls them while `ld.profile.active` is set (src/pl-wam.jl). The charge functions read the clocks below (pl-prof.c:57-153, 274-400).

# ORIGINAL: `CLOCK_MONOTONIC` (<time.h>).
"`CLOCK_MONOTONIC` of this system."
const CLOCK_MONOTONIC = Cint(os_number_ex(:CLOCK_MONOTONIC))

# PORT: pl-prof.c prof_mono_ns
# DIVERGES: on Windows the static `freq` is not kept: `QueryPerformanceFrequency` is asked each time (it is fixed while the system runs).
"The OS monotonic clock in nsec (pl-prof.c)."
function prof_mono_ns(ld::PL_local_data{T})::Int where {T}
    @static if Sys.iswindows()
        now, freq = Ref(Int64(0)), Ref(Int64(0))
        ccall((:QueryPerformanceFrequency, "kernel32"), stdcall, Cint, (Ref{Int64},), freq)
        ccall((:QueryPerformanceCounter, "kernel32"), stdcall, Cint, (Ref{Int64},), now)
        return trunc(Int, Float64(now[]) * (1.0e9 / Float64(freq[])))
    end
    ts = Ref((Int64(0), Int64(0)))
    ccall((:clock_gettime, LIBC), Cint, (Cint, Ref{NTuple{2, Int64}}), CLOCK_MONOTONIC, ts)
    return ts[][1] * 1000000000 + ts[][2]
end

# PORT: pl-prof.c prof_clock
# DIVERGES: the reading is an `Int` (`uint64_t` upstream), as every clock field of `ld_profile_clock`.
"The cheapest monotonic counter: the invariant TSC, ARM64's virtual counter, or the OS monotonic clock; its unit is unknown (pl-prof.c)."
@inline function prof_clock(ld::PL_local_data{T})::Int where {T}
    @static if Sys.ARCH === :x86_64                     # PROF_CLOCK_TSC
        if ld.profile.statics.tsc_ok == 1
            return ccall("llvm.readcyclecounter", llvmcall, UInt64, ()) % Int   # __rdtsc()
        end
    elseif Sys.ARCH === :aarch64                        # PROF_CLOCK_CNTVCT
        return Base.llvmcall(
            """
            %v = call i64 asm sideeffect "mrs \$0, cntvct_el0", "=r"()
            ret i64 %v
            """,
            UInt64, Tuple{}
        ) % Int
    end
    return prof_mono_ns(ld)
end

# PORT: pl-prof.c check_thread_cycles
# (swipl-devel af9e2e7e, src/pl-prof.c:263-293; `#ifdef __WINDOWS__`)
# DIVERGES: the three statics are fields of the engine's `prof_statics`; `QueryThreadCycleTime(GetCurrentThread(), &c)` is `query()`, `nothing`
# where the call fails, and `prof_mono_ns()` is `mono()`, so the calibration runs on any system. A second reading that fails gives no
# rate (upstream leaves it unset).
"""
    check_thread_cycles(st, query, mono) -> Nothing

Calibrate the thread's cycle counter against the monotonic clock: the best rate of 3 runs of 1 ms, taken as good between 0.1 and 100
cycles per nsec (pl-prof.c).
"""
function check_thread_cycles(st::prof_statics, query::Q, mono::M)::Nothing where {Q, M}
    best = 0.0

    for _ in 1:3                                        # max of 3 to avoid preemption
        c0 = query()
        c0 === nothing && break
        ns0 = mono()
        ns1 = mono()
        while ns1 - ns0 < 1000000                       # 1 ms
            ns1 = mono()
        end
        c1 = query()
        if c1 !== nothing && c1 > c0
            rate = Float64(c1 - c0) / Float64(ns1 - ns0)
            rate > best && (best = rate)
        end
    end

    st.cycles_rate = best
    if best > 0.1 && best < 100.0                       # 100 MHz .. 100 GHz
        st.cycles_per_ns = best
        st.cycles_ok = 1
    else
        st.cycles_ok = 0
    end
    return nothing
end

# ORIGINAL: the `Ssnprintf` of `precise_thread_cpu_clock` for Windows (pl-prof.c:343-347).
"What `check_thread_cycles` found, for the text of `precise_thread_cpu_clock`."
_cycles_why(st::prof_statics)::String = string(
    "; QueryThreadCycleTime(): ", st.cycles_ok == 1 ? "used" : "rejected", ", ",
    Base.Ryu.writefixed(st.cycles_rate, 3), " cycles/ns"
)

@static if Sys.iswindows()
    # ORIGINAL: `QueryThreadCycleTime(GetCurrentThread(), &c)` (<realtimeapiset.h>).
    "The cycles the calling thread has used, or `nothing` when the call fails."
    function _thread_cycles()::Union{Nothing, UInt64}
        c = Ref(UInt64(0))
        me = ccall((:GetCurrentThread, "kernel32"), stdcall, Ptr{Cvoid}, ())
        rc = ccall(
            (:QueryThreadCycleTime, "kernel32"), stdcall, Cint, (Ptr{Cvoid}, Ref{UInt64}),
            me, c
        )
        return rc == 0 ? nothing : c[]
    end
end

# PORT: pl-prof.c prof_thread_cpu_ns
"The CPU time of the calling thread in nsec (pl-prof.c)."
function prof_thread_cpu_ns(ld::PL_local_data{T})::Int where {T}
    @static if Sys.iswindows()
        st = ld.profile.statics
        if st.cycles_ok == 1
            c = _thread_cycles()
            return trunc(Int, Float64(c === nothing ? UInt64(0) : c) / st.cycles_per_ns)
        end
    end
    return _llround(ThreadCPUTime(CPU_USER) * 1e9)
end

# PORT: pl-prof.c prof_clock_per_ns
# DIVERGES: the static `per_ns` is a field of the engine's `prof_statics`.
"A rough estimate of the `prof_clock()` units per nsec, measured once over 1 ms (pl-prof.c)."
function prof_clock_per_ns(ld::PL_local_data{T})::Float64 where {T}
    st = ld.profile.statics
    if st.per_ns == 0.0
        ns0 = prof_mono_ns(ld)
        r0 = prof_clock(ld)
        ns1 = ns0
        r1 = r0
        while true
            ns1 = prof_mono_ns(ld)
            r1 = prof_clock(ld)
            ns1 - ns0 < 1000000 || break                # 1 ms
        end
        st.per_ns = Float64(r1 - r0) / Float64(ns1 - ns0)
    end
    return st.per_ns
end

# PORT: pl-prof.c thread_prof_ticks
# (the `DEBUG(MSG_PROF_TICKS, ..)` line is left out: the pin's build has no O_DEBUG)
"The nanoseconds since the last tick; the ticks add up to the profiled time (pl-prof.c)."
function thread_prof_ticks(ld::PL_local_data{T})::Int where {T}
    now = PROF_IS_CPU(ld.profile.active) ? ThreadCPUTime(CPU_USER) : WallTime(ld)
    t0 = ld.profile.time_at_last_tick
    t1 = _llround((now - ld.profile.time_at_start) * 1e9)

    t1 < t0 && return 0                                 # clock went backwards
    ld.profile.time_at_last_tick = t1

    return t1 - t0                                      # nanoseconds
end

# PORT: pl-prof.c invariant_tsc
# DIVERGES: the static `tsc_ok` is a field of the engine's `prof_statics`; `__get_cpuid` (the test of the highest leaf, then the leaf) is
# libjulia's `jl_cpuid`. Upstream has the function on x86 only; here it is false elsewhere, where nothing asks.
"Has the CPU an invariant TSC (CPUID leaf 0x80000007, EDX bit 8)? Asked once (pl-prof.c)."
function invariant_tsc(ld::PL_local_data{T})::Bool where {T}
    st = ld.profile.statics
    if st.tsc_ok == -1
        st.tsc_ok = 0
        @static if Sys.ARCH === :x86_64
            r = _cpuid(0x80000000)
            if (r[1] % UInt32) >= 0x80000007
                r = _cpuid(0x80000007)
                st.tsc_ok = (r[4] & (Int32(1) << 8)) != 0 ? 1 : 0
            end
        end
    end
    return st.tsc_ok == 1
end

@static if Sys.ARCH === :x86_64
    # ORIGINAL: `__cpuid(r, leaf)` through libjulia-internal's `jl_cpuid(int32_t[4], int32_t)`.
    "EAX, EBX, ECX and EDX of the CPUID leaf `leaf`."
    function _cpuid(leaf::UInt32)::NTuple{4, Int32}
        r = Ref((Int32(0), Int32(0), Int32(0), Int32(0)))
        ccall(:jl_cpuid, Cvoid, (Ref{NTuple{4, Int32}}, Int32), r, leaf % Int32)
        return r[]
    end
end

# ── The sampling tick ─────────────────────────────────────────────────────────────────────────────────────────────────────────
#
# DIVERGES (forced; S13PROF1): upstream's `setitimer` raises SIGPROF or SIGALRM, and the handler `sig_profile` ticks the profiler at once,
# in the profiled thread. A Julia function cannot be a signal handler: the signal may reach any thread of the process, those of
# the Julia runtime too, at a point where no Julia code may run. So the timer (`timer_create` on the clock that belongs to the ITIMER_*)
# notifies by SIGEV_THREAD, and the notified function is libc's own `sem_post`: no signal is raised and no Julia code runs outside the
# profiled thread. That thread takes the posts at its next port (`prof_accounting_begin`) and calls `sig_profile` once for each.
# `ld.profile.current` changes at the ports only, so a tick is charged to the node that was current when the timer expired. What
# differs: a tick never falls inside the profiler's own work, so `accounting_ticks` stays 0 in the sampling modes, and the expiries of
# one long interval arrive together: the first gets its time, the others count as samples of about 0 nsec.

# On Windows upstream's `timeSetEvent` calls `callTimer` on a thread of the system. Here it gets TIME_CALLBACK_EVENT_SET and an event, which
# Windows sets at each expiry, and the ports read the event. Expiries between two ports are one tick then, which gets the whole time.
# macOS has neither `timer_create` nor unnamed semaphores. Its timer is libdispatch's, whose handler is `dispatch_semaphore_signal`
# itself. It counts wall time in both modes, as the timer of Windows does; what a tick is worth is still read from the mode's clock.

# ORIGINAL: `ITIMER_*` (<sys/time.h>), the numbers of Linux and macOS.
"`ITIMER_REAL`: wall time."
const ITIMER_REAL = 0
"`ITIMER_PROF`: the CPU time of the process."
const ITIMER_PROF = 2

# ORIGINAL: Linux's `SIGALRM` (<signal.h>); `SIGPROF` is in src/pl-setup.jl.
"`SIGALRM` (Linux)."
const SIGALRM = 14

# ORIGINAL: `sizeof(sem_t)` of 64-bit glibc.
const _SIZEOF_SEM_T = 32

# ORIGINAL: upstream's `setitimer(timer, &value, &ovalue)` with the interval and the first value `usec`, by `timer_create` (see above).
# The `sem_t` is made once per engine and never freed: a notification that is on its way when the timer is deleted may still post it.
@static if Sys.iswindows()
    # `timeSetEvent(10, round(sample_period/1000), .., TIME_PERIODIC)`: the delay is 10 ms whatever the period is, which is the resolution
    # (<mmiscapi2.h>: TIME_PERIODIC 1, TIME_CALLBACK_EVENT_SET 0x10).
    "Arm the multimedia timer; 0, or the error number when Windows makes none."
    function _setitimer(ld::PL_local_data{T}, timer::Int, usec::Int)::Int where {T}
        st = ld.profile.statics
        if st.sem == C_NULL                             # an event that `WaitForSingleObject` resets
            st.sem = ccall(
                (:CreateEventW, "kernel32"), stdcall, Ptr{Cvoid},
                (Ptr{Cvoid}, Cint, Cint, Ptr{UInt16}), C_NULL, 0, 0, C_NULL
            )
            st.sem == C_NULL && return Int(Libc.GetLastError())
        end
        _sem_trywait(st.sem)                            # an expiry of an earlier timer
        id = ccall(
            (:timeSetEvent, "winmm"), stdcall, UInt32,
            (UInt32, UInt32, Ptr{Cvoid}, UInt, UInt32), 10, div(usec, 1000), st.sem, 0, 0x11
        )
        id == 0 && return Int(Libc.GetLastError())
        st.timerid = Ptr{Cvoid}(UInt(id))
        return 0
    end

    # ORIGINAL: `timeKillEvent(timer)`, whose answer `stopItimer` does not read.
    "Stop the multimedia timer `id`; true."
    function _timer_delete(id::Ptr{Cvoid})::Bool
        ccall((:timeKillEvent, "winmm"), stdcall, UInt32, (UInt32,), UInt(id) % UInt32)
        return true
    end

    # ORIGINAL: WAIT_OBJECT_0 is 0.
    "Reset the event `sem`; false when it was not set."
    _sem_trywait(sem::Ptr{Cvoid})::Bool =
        ccall(
            (:WaitForSingleObject, "kernel32"), stdcall, UInt32, (Ptr{Cvoid}, UInt32), sem,
            0
        ) == 0
elseif Sys.isapple()
    # <dispatch/source.h>, <dispatch/semaphore.h>, <dispatch/time.h>: DISPATCH_TIME_NOW is 0; the queue is the default global one.
    "Arm a libdispatch timer that expires each `usec` microseconds; 0, or EINVAL as `setitimer` answers for 1 second or more."
    function _setitimer(ld::PL_local_data{T}, timer::Int, usec::Int)::Int where {T}
        st = ld.profile.statics
        0 <= usec < 1000000 || return Int(Libc.EINVAL)
        usec == 0 && return 0                           # `setitimer` with a zero value arms none
        if st.sem == C_NULL
            st.sem = ccall(:dispatch_semaphore_create, Ptr{Cvoid}, (Int,), 0)
            st.sem == C_NULL && return Int(Libc.ENOMEM)
        end
        while _sem_trywait(st.sem)                      # posts of an earlier timer
        end
        queue = ccall(:dispatch_get_global_queue, Ptr{Cvoid}, (Int, UInt), 0, 0)
        src = ccall(
            :dispatch_source_create, Ptr{Cvoid}, (Ptr{Cvoid}, UInt, UInt, Ptr{Cvoid}),
            cglobal(:_dispatch_source_type_timer), 0, 0, queue
        )
        src == C_NULL && return Int(Libc.ENOMEM)
        ccall(:dispatch_set_context, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}), src, st.sem)
        ccall(
            :dispatch_source_set_event_handler_f, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}), src,
            cglobal(:dispatch_semaphore_signal)
        )
        nsec = usec * 1000
        start = ccall(:dispatch_time, UInt64, (UInt64, Int64), 0, nsec)
        ccall(
            :dispatch_source_set_timer, Cvoid, (Ptr{Cvoid}, UInt64, UInt64, UInt64), src,
            start, nsec, 0
        )
        ccall(:dispatch_resume, Cvoid, (Ptr{Cvoid},), src)
        st.timerid = src
        return 0
    end

    "Cancel the timer `id` and give it back; true."
    function _timer_delete(id::Ptr{Cvoid})::Bool
        id == C_NULL && return true                     # a period of 0 made none
        ccall(:dispatch_source_cancel, Cvoid, (Ptr{Cvoid},), id)
        ccall(:dispatch_release, Cvoid, (Ptr{Cvoid},), id)
        return true
    end

    "Take one post of the semaphore `sem`; false when there is none."
    _sem_trywait(sem::Ptr{Cvoid})::Bool =
        ccall(:dispatch_semaphore_wait, Int, (Ptr{Cvoid}, UInt64), sem, 0) == 0
else
    "Arm a timer of the ITIMER_* `timer` that expires each `usec` microseconds; 0, or the errno of the call that failed."
    function _setitimer(ld::PL_local_data{T}, timer::Int, usec::Int)::Int where {T}
        st = ld.profile.statics
        if st.sem == C_NULL
            sem = Base.Libc.malloc(_SIZEOF_SEM_T)
            sem == C_NULL && return Int(Base.Libc.errno())
            ccall((:sem_init, LIBC), Cint, (Ptr{Cvoid}, Cint, Cuint), sem, 0, 0)
            st.sem = sem
        end
        while _sem_trywait(st.sem)                          # posts of an earlier timer
        end

        clock = timer == ITIMER_PROF ? CLOCK_PROCESS_CPUTIME_ID : CLOCK_REALTIME
        # struct sigevent (64 bytes): sigev_value, sigev_signo and sigev_notify (SIGEV_THREAD = 2), the function, its attributes (NULL)
        sev = Ref((
            UInt64(UInt(st.sem)), UInt64(2) << 32,
            UInt64(UInt(cglobal((:sem_post, LIBC)))), UInt64(0),
            UInt64(0), UInt64(0), UInt64(0), UInt64(0)
        ))
        id = Ref{Ptr{Cvoid}}(C_NULL)
        rc = ccall(
            (:timer_create, LIBC), Cint, (Cint, Ref{NTuple{8, UInt64}}, Ref{Ptr{Cvoid}}),
            clock, sev, id
        )
        rc == 0 || return Int(Base.Libc.errno())

        # struct itimerspec: it_interval and it_value; as `setitimer`, 1 second or more in the sub-second field is EINVAL
        nsec = Int64(usec) * 1000
        value = Ref((Int64(0), nsec, Int64(0), nsec))
        rc = ccall(
            (:timer_settime, LIBC), Cint,
            (Ptr{Cvoid}, Cint, Ref{NTuple{4, Int64}}, Ptr{Cvoid}), id[], 0, value, C_NULL
        )
        if rc != 0
            errno = Int(Base.Libc.errno())
            _timer_delete(id[])
            return errno
        end
        st.timerid = id[]
        return 0
    end

    # ORIGINAL: `timer_delete(id)`, which disarms the timer too.
    "Delete the timer `id`; true when the call succeeds."
    _timer_delete(id::Ptr{Cvoid})::Bool =
        ccall((:timer_delete, LIBC), Cint, (Ptr{Cvoid},), id) == 0

    # ORIGINAL: `sem_trywait(sem) == 0`.
    "Take one post of the semaphore `sem`; false when there is none."
    _sem_trywait(sem::Ptr{Cvoid})::Bool =
        ccall((:sem_trywait, LIBC), Cint, (Ptr{Cvoid},), sem) == 0
end

# ORIGINAL: the delivery of the timer's expiries (see above).
"Tick the profiler once for each expiry of the interval timer since the last port."
function _drain_ticks(ld::PL_local_data{T})::Nothing where {T}
    st = ld.profile.statics
    sig = st.itimer == ITIMER_PROF ? SIGPROF : SIGALRM
    while _sem_trywait(st.sem)
        sig_profile(ld, sig)
    end
    return nothing
end

# PORT: pl-prof.c stopItimer
# DIVERGES: the timer is deleted (`timer_delete`), where upstream sets it to zero.
"Stop the interval timer, if one is armed (pl-prof.c)."
function stopItimer(ld::PL_local_data{T})::Nothing where {T}
    st = ld.profile.statics
    if st.itimer != -1
        if !_timer_delete(st.timerid)
            warning(
                _query_gd(ld), ld, string("Failed to stop interval timer: ", OsError())
            )
            return nothing
        end

        st.timerid = C_NULL
        st.itimer = -1
    end
    return nothing
end

# PORT: pl-prof.c sig_profile
# DIVERGES: file-wide 2: upstream first FORWARDS the signal with `pthread_kill` when `GD->profile.thread` is another thread than
# the one the process signal reached; here the profiled thread itself takes the ticks (`_drain_ticks`). `WITH_LD_IF_PROFILING()` is
# `if ( GD->profile.thread )`, which `activateProfiler` sets exactly while `active` is not PROF_INACTIVE, so it is that test on `ld`.
"The sampler's signal handler: tick the profiler by the profiled thread's clock while it is active (pl-prof.c `sig_profile`)."
function sig_profile(ld::PL_local_data{T}, sig::Int)::Nothing where {T}
    if ld.profile.active != PROF_INACTIVE                   # WITH_LD_IF_PROFILING()
        profile!(ld, thread_prof_ticks(ld))
    end
    return nothing
end

# ORIGINAL: C's `llround` (half away from zero) on a double.
_llround(x::Float64)::Int = round(Int, x, RoundNearestTiesAway)

# PORT: pl-prof.c prof_close_window
# DIVERGES: `lnode` is the node or `nothing` (a NULL pointer); the window's node chain holds node indexes.
"Close the CPU-exact accounting window: charge the CPU time to the nodes that ran in it (pl-prof.c)."
function prof_close_window(
    ld::PL_local_data{T}, now::Int, lnode::Union{Nothing, call_node{T}}, ldelta::Int
)::Nothing where {T}
    p = ld.profile
    cpu = prof_thread_cpu_ns(ld)
    dcpu = cpu - p.clock.win_cpu
    raw = (now - p.clock.win_start - ldelta) % UInt64  # (uint64_t: wraps when the counter went back)
    scale = 0.0                                         # nsec per prof_clock() unit

    dcpu < 0 && (dcpu = 0)
    if lnode !== nothing
        per_ns = prof_clock_per_ns(ld)
        short_ns = Float64(raw) / per_ns

        if Float64(dcpu) >= short_ns
            long_ns = Float64(dcpu) - short_ns
            max_ns = Float64(ldelta) / per_ns

            long_ns > max_ns && (long_ns = max_ns)
            lnode.ticks += _llround(long_ns)
            scale = 1.0 / per_ns
        else                                            # short intervals were preempted
            scale = Float64(dcpu) / Float64(raw)
        end
    else
        scale = raw != 0 ? Float64(dcpu) / Float64(raw) : 0.0
    end

    n = p.clock.win_nodes
    while n != 0
        nn = prof_node_at(ld, n)::call_node{T}
        nxt = nn.win_next
        nn.ticks += _llround(Float64(nn.raw) * scale)
        nn.raw = 0
        nn.win_next = 0
        nn.in_window = false
        n = nxt
    end
    p.accounting_ticks += _llround(Float64(p.clock.win_accounting) * scale)
    p.ticks += dcpu

    p.clock.win_nodes = 0
    p.clock.win_accounting = 0
    p.clock.win_start = now
    p.clock.win_cpu = cpu
    return nothing
end

# PORT: pl-prof.c prof_charge
# DIVERGES: `node` is a node pointer (an index; 0 = NULL, as upstream's `node && node->magic != PROFNODE_MAGIC` -> NULL).
"Charge the time since the last clock reading to the node at `ptr` or, if `accounting`, to the profiler's accounting (pl-prof.c)."
function prof_charge(ld::PL_local_data{T}, ptr::Int, accounting::Bool)::Nothing where {T}
    p = ld.profile
    now = prof_clock(ld)
    delta = now - p.clock.last

    delta < 0 && (delta = 0)                            # unsynchronised counters?
    p.clock.last = now
    node = prof_node_at(ld, ptr)                        # nothing when 0 or not a live node

    if p.active == PROF_CPU_EXACT
        if delta >= p.clock.long_interval && node !== nothing && !accounting
            prof_close_window(ld, now, node, delta)
            return nothing
        end
        if accounting
            p.clock.win_accounting += delta
        elseif node !== nothing
            if !node.in_window
                node.in_window = true
                node.win_next = p.clock.win_nodes
                p.clock.win_nodes = ptr
            end
            node.raw += delta
        end
        if (now - p.clock.win_start) % UInt64 >= p.clock.win_length % UInt64    # (uint64_t: true when the counter went back)
            prof_close_window(ld, now, nothing, 0)
        end
    else
        p.clock.raw += delta
        if accounting
            p.clock.accounting += delta
        elseif node !== nothing
            node.raw += delta
        end
    end
    return nothing
end

# pl-prof.c on the global stack accounting (SYNC: 11.1.0 e1347f87a): like the exact time modes, we read a clock each time the current
# node of the call tree changes and charge the difference to the node we leave. The clock is the global stack in use plus what GC has
# reclaimed, such that GC does not make it go back. It does go back if backtracking discards global stack. On backtracking we read the
# clock before the stacks are reset (`profBacktrack`), charging what was allocated to the current node, and after (`profFail`), charging
# what was discarded to the node that created the choicepoint. E.g., for p :- \+ \+ q, q allocated X and p discarded X. Other events that
# make the clock go back, such as exceptions, charge the discarded memory to the current node.

# PORT: pl-prof.c prof_mem_clock
"The bytes of global stack in use plus those the collector reclaimed (pl-prof.c)."
prof_mem_clock(ld::PL_local_data)::Int =
    _used_stack(ld, :global) + Int(ld.gc.stats.totals.global_gained)

# PORT: pl-prof.c prof_mem_charge
"Charge the global stack allocated since the last call to `alloc_node`, or what was discarded to `discard_node` (pl-prof.c)."
function prof_mem_charge(
    ld::PL_local_data{T}, alloc_node::Int, discard_node::Int
)::Nothing where {T}
    now = prof_mem_clock(ld)
    mem = ld.profile.mem
    last = mem.last

    mem.last = now
    if now > last
        delta = now - last

        mem.allocated += delta
        node = prof_node_at(ld, alloc_node)
        if node !== nothing
            node.mem = prof_mem(node.mem.allocated + delta, node.mem.discarded)
        end
    elseif now < last
        delta = last - now

        mem.discarded += delta
        node = prof_node_at(ld, discard_node)
        if node !== nothing
            node.mem = prof_mem(node.mem.allocated, node.mem.discarded + delta)
        end
    end
    return nothing
end

# PORT: pl-prof.c prof_accounting_begin
"Start counting the profiler's own work (pl-prof.c)."
function prof_accounting_begin(ld::PL_local_data{T})::Nothing where {T}
    if PROF_IS_EXACT(ld.profile.active)
        ld.profile.samples += 1
        prof_charge(ld, ld.profile.current, false)
    elseif ld.profile.statics.itimer != -1              # (the ticks since the last port: `_drain_ticks`)
        _drain_ticks(ld)
    end
    prof_mem_charge(ld, ld.profile.current, ld.profile.current)
    ld.profile.accounting = true
    return nothing
end

# PORT: pl-prof.c prof_accounting_end
"Stop counting the profiler's own work (pl-prof.c)."
function prof_accounting_end(ld::PL_local_data{T})::Nothing where {T}
    if PROF_IS_EXACT(ld.profile.active)
        prof_charge(ld, 0, true)
    end
    ld.profile.accounting = false
    return nothing
end

# PORT: pl-prof.c prof_convert_clock
"Convert the `prof_clock()` counts collected since activation to nsec (pl-prof.c)."
function prof_convert_clock(ld::PL_local_data{T})::Nothing where {T}
    p = ld.profile
    ns = prof_mono_ns(ld) - p.clock.start_ns
    raw = (p.clock.last - p.clock.start) % UInt64
    scale = raw != 0 ? Float64(ns) / Float64(raw) : 0.0
    n = p.roots

    while n != 0                                        # depth-first walk of the tree
        nn = prof_node_at(ld, n)::call_node{T}
        nn.ticks += _llround(Float64(nn.raw) * scale)
        nn.raw = 0
        if nn.siblings != 0
            n = nn.siblings
        else
            while n != 0 && (prof_node_at(ld, n)::call_node{T}).next == 0
                n = (prof_node_at(ld, n)::call_node{T}).parent
            end
            if n != 0
                n = (prof_node_at(ld, n)::call_node{T}).next
            end
        end
    end

    p.ticks += _llround(Float64(p.clock.raw) * scale)
    p.accounting_ticks += _llround(Float64(p.clock.accounting) * scale)
    p.clock.raw = 0
    p.clock.accounting = 0
    return nothing
end

# PORT: pl-prof.c prof_call
# DIVERGES: file-wide 1 and 5 (`handle` is a `Definition`, a C pointer or `nothing`; the node pointer is an index; no `allocHeapOrHalt`); returns the pointer.
"A call was made from the current node to `handle`: build the dynamic call tree and return the node's pointer (pl-prof.c)."
function prof_call(
    ld::PL_local_data{T}, handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}, type::Int
)::Int where {T}
    p = ld.profile
    node = p.current

    prof_accounting_begin(ld)

    if node == 0                                        # root-node of the profile
        n = p.roots
        while n != 0
            nn = prof_node_at(ld, n)::call_node{T}
            if nn.handle === handle
                nn.calls += 1
                p.current = n
                prof_accounting_end(ld)
                return n
            end
            n = nn.next
        end

        ptr = new_call_node!(ld, handle, type)
        nn = prof_node_at(ld, ptr)::call_node{T}
        nn.calls += 1
        nn.next = p.roots
        p.roots = ptr
        p.current = ptr
        prof_accounting_end(ld)
        return ptr
    end

    cur = prof_node_at(ld, node)::call_node{T}
    if cur.handle === handle                            # straight recursion
        cur.recur += 1
        prof_accounting_end(ld)
        return node
    elseif p.ports_control != PROFC_TRUE
        parent = cur.handle

        n = cur.parent
        while n != 0
            nn = prof_node_at(ld, n)::call_node{T}
            if nn.handle === handle && nn.parent != 0 &&
                (prof_node_at(ld, nn.parent)::call_node{T}).handle === parent
                nn.recur += 1
                p.current = n
                prof_accounting_end(ld)
                return n
            end
            n = nn.parent
        end
    end

    s = cur.siblings
    while s != 0
        sn = prof_node_at(ld, s)::call_node{T}
        if sn.handle === handle
            p.current = s
            sn.calls += 1
            prof_accounting_end(ld)
            return s
        end
        s = sn.next
    end

    ptr = new_call_node!(ld, handle, type)
    nn = prof_node_at(ld, ptr)::call_node{T}
    nn.parent = p.current
    nn.calls += 1
    nn.next = cur.siblings
    cur.siblings = ptr
    p.current = ptr
    prof_accounting_end(ld)
    return ptr
end

# PORT: pl-prof.c profCall
# DIVERGES: `def->module` is the index `def.module_` into the database's module table.
"A call to `def`: the node's pointer (the current node's, for a predicate not profiled), taking a reference on its module (pl-prof.c)."
@noinline function profCall(
    ld::PL_local_data{T}, def::Definition{T}
)::Int where {T}
    (def.flags & P_NOPROFILE) != 0 && return ld.profile.current

    acquireModulePtr(_query_gd(ld), _query_gd(ld).modules[def.module_])

    return prof_call(ld, def, PROF_TYPE_DEFAULT)
end

# PORT: pl-prof.c profResumeParent
"Exit, resuming execution in the node at `node` (a stale pointer is ignored; pl-prof.c)."
function profResumeParent(ld::PL_local_data{T}, node::Int)::Nothing where {T}
    if node != 0 && prof_node_at(ld, node) === nothing  # node && node->magic != PROFNODE_MAGIC
        return nothing
    end

    prof_accounting_begin(ld)

    if ld.profile.ports_control != PROFC_FALSE
        n = ld.profile.current
        while n != 0 && n != node
            nn = prof_node_at(ld, n)::call_node{T}
            nn.exits += 1
            n = nn.parent
        end
    end
    ld.profile.current = node

    prof_accounting_end(ld)
    return nothing
end

# PORT: pl-prof.c profExit
"Exit to the parent of `node`: every node from the current one back to `node` has exited (pl-prof.c)."
function profExit(ld::PL_local_data{T}, node::Int)::Nothing where {T}
    nn = prof_node_at(ld, node)
    nn === nothing && return nothing
    profResumeParent(ld, nn.parent)
    return nothing
end

# PORT: pl-prof.c lookback
# DIVERGES: file-wide 4: a node that is no live node ends the walk.
"Is `to_node` on the parent chain of `from_node`? (pl-prof.c)"
function lookback(ld::PL_local_data{T}, from_node::Int, to_node::Int)::Bool where {T}
    node = from_node
    while node != 0
        node == to_node && return true
        n = prof_node_at(ld, node)
        n === nothing && return false
        node = n.parent
    end
    return false
end

# PORT: pl-prof.c profFailToCP
# DIVERGES: a node that is no live node ends the walk (upstream reads its `parent` from freed memory).
"Fail every node from `current` back to a common ancestor with `cp_node` (pl-prof.c)."
function profFailToCP(ld::PL_local_data{T}, current::Int, cp_node::Int)::Nothing where {T}
    while current != 0 && !lookback(ld, cp_node, current)
        n = prof_node_at(ld, current)
        n === nothing && break
        n.fails += 1
        current = n.parent
    end
    return nothing
end

# PORT: pl-prof.c profBacktrack
"Called on backtracking before the stacks are reset (pl-prof.c; see `profFail`)."
function profBacktrack(ld::PL_local_data{T})::Nothing where {T}
    prof_mem_charge(ld, ld.profile.current, 0)
    return nothing
end

# PORT: pl-prof.c profFail
# DIVERGES: file-wide 4: a choice point whose node was freed leaves no current node.
"Fail to the choicepoint's node: the nodes of the branch from the current one back to the common ancestor have failed (pl-prof.c)."
function profFail(ld::PL_local_data{T}, cp_node::Int)::Nothing where {T}
    prof_mem_charge(ld, ld.profile.current, cp_node)
    prof_accounting_begin(ld)

    if ld.profile.ports_control != PROFC_FALSE
        profFailToCP(ld, ld.profile.current, cp_node)
    end
    ld.profile.current = prof_node_at(ld, cp_node) === nothing ? 0 : cp_node

    prof_accounting_end(ld)
    return nothing
end

# PORT: pl-prof.c profSetHandle
"Set the handle of a node (pl-prof.c)."
function profSetHandle(
    node::call_node{T}, handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}
)::Nothing where {T}
    node.handle = handle
    return nothing
end

# PORT: pl-prof.c PL_register_profile_type
# DIVERGES: the engine is an argument, the type table being its database's.
"Register the profile type `type` (again: no change); more than `MAX_PROF_TYPES` types are an assertion error (pl-prof.c)."
function PL_register_profile_type(
    ld::PL_local_data{T}, type::PL_prof_type_t
)::Bool where {T}
    types = _query_gd(ld).profile.types
    for i in 1:MAX_PROF_TYPES
        types[i] === type && return true
    end
    for i in 1:MAX_PROF_TYPES
        if types[i] === nothing
            types[i] = type
            type.magic = PROFTYPE_MAGIC
            return true
        end
    end

    @assert false "PL_register_profile_type: more than $MAX_PROF_TYPES profile types"
    return false
end

# PORT: pl-prof.c PL_prof_call
# DIVERGES: the node pointer is an index. A node keeps its type as an index too, so a type that was never registered gets a place after
# the slots of the registered ones; its nodes are written as pointers (`unify_node_id`), as upstream's, whose `magic` is not set.
"A call to the foreign `handle` of the profile type `type`: the node's pointer, for `PL_prof_exit` (pl-prof.c)."
function PL_prof_call(
    ld::PL_local_data{T}, handle::Ptr{Cvoid}, type::PL_prof_type_t
)::Int where {T}
    types = _query_gd(ld).profile.types
    i = findfirst(ty -> ty === type, types)
    if i === nothing
        push!(types, type)
        i = length(types)
    end
    return prof_call(ld, handle, i)
end

# PORT: pl-prof.c PL_prof_exit
# DIVERGES: a pointer whose node was freed (the profile was reset inside the foreign call) is ignored; upstream reads `n->parent` in the
# freed node.
"Exit from the foreign call that `PL_prof_call` gave the node `node` (pl-prof.c)."
function PL_prof_exit(ld::PL_local_data{T}, node::Int)::Nothing where {T}
    n = prof_node_at(ld, node)
    n === nothing && return nothing
    profResumeParent(ld, n.parent)
    return nothing
end

# PORT: pl-prof.c BeginPredDefs as PL_predicates_from_profile
"pl-prof.c's registration table (`BeginPredDefs(profile)`, under `O_PROFILE`; the pin's swipl has it)."
const PL_predicates_from_profile = (
    PL_extension("\$profile", 4, pl_profile4_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("profiler", 2, pl_profiler2_va, PL_FA_VARARGS),
    PL_extension("\$prof_exact_ok", 1, pl_prof_exact_ok1_va, PL_FA_VARARGS),
    PL_extension("\$prof_clock_cost", 1, pl_prof_clock_cost1_va, PL_FA_VARARGS),
    PL_extension("reset_profiler", 0, pl_reset_profiler0_va, PL_FA_VARARGS),
    PL_extension("\$prof_node", 8, pl_prof_node8_va, PL_FA_VARARGS),
    PL_extension(
        "\$prof_sibling_of",
        2,
        pl_prof_sibling_of2_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "\$prof_procedure_data",
        9,
        pl_prof_procedure_data9_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$prof_procedures", 1, pl_prof_procedures1_va, PL_FA_VARARGS),
    PL_extension("\$prof_statistics", 9, pl_prof_statistics9_va, PL_FA_VARARGS)
)
