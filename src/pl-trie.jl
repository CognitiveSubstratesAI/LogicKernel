# UPSTREAM: swipl-devel src/pl-trie.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-trie.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-indirect.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-tabling.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-table.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2016-2025, VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a 1:1 port of swipl-devel src/pl-trie.c (the upstream file was read at the pin; the design and the line ranges are in evidence/TAB1/tr1_partA_status.md and tr1_state.md)
# PIN1 ledger (V10.1.20): pl-trie.c at 18168e62 (the first port: no earlier pin).
# TRIES (pl-trie.c), TAB1 step TR1, part A: the trie, its children blocks, its node allocation and its life, the indirect table,
# the lookup and the statistics. This file holds, in the order of pl-trie.c: the reserved keys, `trie_create`, `trie_destroy`,
# `trie_empty`, `trie_empty_take`, `trie_clean`, the children (`get_child`, `next_child!`, `is_leaf_trie_node`,
# `trie_single_value_node`), the blocks (`block_find` ... `delete_child`), the node allocation and the chunks, `clear_node`,
# `prune_node`, `prune_trie`, `insert_child`, `follow_node`, `prune_error`, the indirect table (`new_indirect_table`,
# `intern_indirect`, `trie_intern_indirect`), the lookup (`trie_lookup_abstract`, `trie_lookup_flat`, `trie_insert_flat`), the
# walk and the statistics (`is_ground_trie_node`, `map_trie_node`, `stat_trie`, `trie_table_size`), and the trie blob
# (`trie_blob`, `initTries!`, `trie_symbol`, `symbol_trie`, `get_trie`, `trie_error`). The PRED_IMPLs and the value helpers are part B.
#
# REPRESENTATION (DIVERGES, audit D-0453 Q3, owner TR1): a node, a children block and a node chunk are Julia records; a node
# is named by its id in `trie.nodes` (id 1 is the root; 0 is upstream's NULL), a block by its id in `trie.blocks`, and
# `trie_node.children` holds 0, `(id<<1)|1` (a single child: upstream's TRIE_SINGLE_CHILD tag) or `bid<<1` (a block).
# `trie_node.parent` is a node id. A freed chunk node stays in the arena on the head chunk's free list (linked through
# `parent` as upstream); a freed individual node's id goes on `trie.free_ids`. The positions in a block are 1-based, and
# `block_find` returns 0 where upstream returns -1.
#
# The atoms of the keys of individual nodes, of the values and of the compiled clause are reference counted as upstream (`acquire_key`,
# `release_key`, `release_value`, `register_trie_clause_atom`).
# The keys of chunk nodes are not: atom-GC scans the chunks of all tries (`gd.trie_chunks`, `markAtomsInTries`), as upstream.
# Write locking (IDG2): `lock_children` and `unlock_children`
# take the stripe of the node from `gd.tries_stripes` (the stripes of the IDG sets, src/pl-idgset.jl `lock_set`) in a TRIE_CONCURRENT trie;
# the TRIE_CONCURRENT flag also decides how nodes are allocated
# (individually, no chunks: `trie_new/1` sets it) and whether a replaced block lingers (`trie.lingering`).
# NOT PORTED (read at the pin 18168e62, LEFTROWS14c): `print_key` and `print_keys` are inside `#if 0 /* debugging help */` (:2124-2149:
# nothing is compiled upstream);
# `grow_codes`, `start_trie_code` and `clean_trie_compile_state` are the buffer half of the two-pass compile (see `trie_compile_state`:
# one pass into growing vectors, so there is no code buffer to grow, start or free);
# `trie_clause_cref` (pl-trie.h) finds the clause reference that is allocated behind the code of a compiled trie: here it is a record of its own;
# `move_buffer` (:4048) moves the three `TmpBuffer`s of a `trie_gen_state` to the heap copy made at the first retry: here the state is
# a record of `ld.trie_gens` from the first call (`alloc_foreign_state!`, `trie_gen_raw`) and its buffers are Vectors, so nothing moves.
# TAB1 batch 3 ported `trie_discard_nodes` (tabling calls it on every completed table) and with it
# `trie_restore_nodes` (`get_trie_nodes` restores a discarded trie by running its clause). The compiled clause is TR4's
# (`compile_trie`, `trie_discard_clause`, the database an argument of every function that can discard it).

# PORT: pl-trie.c RESERVED_TRIE_VAL
"A reserved trie key `n` (pl-trie.c `RESERVED_TRIE_VAL`)."
RESERVED_TRIE_VAL(n::Integer)::word = consTagged(n, TAGEX_TRIE_RESERVED)
# PORT: pl-trie.c TRIE_ERROR_VAL
"The key that marks a node to prune after an error (pl-trie.c)."
const TRIE_ERROR_VAL = RESERVED_TRIE_VAL(1)
# PORT: pl-trie.c TRIE_KEY_ABSENT
"The key of no stored value (pl-trie.c)."
const TRIE_KEY_ABSENT = RESERVED_TRIE_VAL(2)
# PORT: pl-trie.c TRIE_KEY_POP
"The key that pops `n` levels (pl-trie.c `TRIE_KEY_POP`)."
TRIE_KEY_POP(n::Integer)::word = RESERVED_TRIE_VAL(10 + n)
# PORT: pl-trie.c IS_TRIE_KEY_POP
"The number of levels a pop key `w` pops, or 0 when `w` is no pop key (pl-trie.c `IS_TRIE_KEY_POP`)."
IS_TRIE_KEY_POP(w::word)::Int =
    (tagex(w) == TAGEX_TRIE_RESERVED && valTagged(w) > 10) ? Int(valTagged(w)) - 10 : 0
# PORT: pl-trie.c NVARS_FAST
"The number of variables the lookup holds in its fast buffer (pl-trie.c); the lookup grows a vector here."
const NVARS_FAST = 100

# PORT: pl-trie.h CHUNK_ZOMBIE
"`trie_node_chunk.flags`: freed during atom-GC (pl-trie.h)."
const CHUNK_ZOMBIE = UInt16(0x1)
# PORT: pl-trie.h CHUNK_REGISTERED
"`trie_node_chunk.flags`: the nodes registered their keys (pl-trie.h)."
const CHUNK_REGISTERED = UInt16(0x2)

# PORT: pl-trie.c CN_DEALLOC
"`clear_node` flag: free the node (pl-trie.c)."
const CN_DEALLOC = 1
# PORT: pl-trie.c CN_ALL
"`clear_node` flag: the trie is cleared (pl-trie.c)."
const CN_ALL = 2
# PORT: pl-trie.c TRIE_LINEAR_MAX
"Blocks of up to this many entries are searched linearly (pl-trie.c)."
const TRIE_LINEAR_MAX = 8
# PORT: pl-trie.c VMASKBITS
"The bits of a variable mask (pl-trie.c)."
const VMASKBITS = 32
# PORT: pl-trie.c VMASK_SCAN
"The variable-mask bit that stands for every variable number from `VMASKBITS` on (pl-trie.c)."
const VMASK_SCAN = UInt32(1) << (VMASKBITS - 1)
# PORT: pl-trie.c TRIE_SINGLE_NODES
"The first nodes of a trie without chunks are allocated individually (pl-trie.c)."
const TRIE_SINGLE_NODES = 8
# PORT: pl-trie.c TRIE_CHUNK_MIN
"The bytes of the first chunk (pl-trie.c)."
const TRIE_CHUNK_MIN = 1024
# PORT: pl-trie.c TRIE_CHUNK_MAX
"The most bytes of a chunk (pl-trie.c)."
const TRIE_CHUNK_MAX = 16384
# PORT: pl-trie.c TRIE_SWEEP_MIN
"The fewest free nodes at which a sweep of the chunks starts (pl-trie.c)."
const TRIE_SWEEP_MIN = 1024
# PORT: pl-trie.c TRIE_REGISTER_SCANS
"Atom-GC registers the keys of a chunk it finds full after this many scans that found it full (pl-trie.c)."
const TRIE_REGISTER_SCANS = 1
# PORT: pl-trie.c chunk_is_full
"Whether every node of the chunk `c` has been handed out (pl-trie.c `chunk_is_full`)."
chunk_is_full(c::trie_node_chunk)::Bool = (@atomic :acquire c.used) == c.size

# ORIGINAL (named refusals of TR1): the error of a function this step leaves to the step that owns it. A refusal is an
# exception of this type naming the function and its owner, never a wrong answer.
"The error of a named refusal: `what` is the function left out and `owner` the step that owns it."
struct TrieRefusal <: Exception
    what::String
    owner::String
end

# PORT: pl-trie.h trie_has_children
"Whether the node `n` has children (pl-trie.h `trie_has_children`)."
trie_has_children(n::trie_node)::Bool = n.children != 0

# ORIGINAL: upstream's `TRIE_SINGLE_CHILD` tag and `single_child` / `children_block` casts (pl-trie.c is_single_child).
"Whether the children code `c` is a single child (pl-trie.c `is_single_child`)."
is_single_child(c::Int)::Bool = (c & 1) != 0
"The node id of the single child coded `c` (pl-trie.c `single_child`)."
single_child(c::Int)::Int = c >> 1
"The children code of the single child `id` (pl-trie.c: `child|TRIE_SINGLE_CHILD`)."
single_child_code(id::Int)::Int = (id << 1) | 1
"The block id of the block coded `c` (pl-trie.c `children_block`)."
children_block_id(c::Int)::Int = c >> 1
"The children code of the block `bid`."
block_code(bid::Int)::Int = bid << 1

# ORIGINAL: the arena accessors (upstream dereferences a pointer).
"The block `bid` of `tr`."
@inline function block_at(tr::trie{T}, bid::Int)::trie_children_block where {T}
    return tr.blocks[bid]::trie_children_block
end

# ---- THE TRIE (trie_create, trie_destroy, trie_empty) ----

# ORIGINAL: the charge of a trie's bytes to its pool, for every allocation site below (upstream calls `alloc_from_pool(trie->alloc_pool, n)`).
# Without a pool nothing is counted and cannot fail (a trie of `trie_new/1`). `ld` raises the resource error of `alloc_from_pool`; a
# caller that has none (the prune and delete path, whose callers hold the database only) gets the same answer without the error.
"Charge `bytes` to the pool of `tr`; false (the error raised when `ld` is given) when that exceeds its limit (pl-allocpool.c `alloc_from_pool`)."
function trie_alloc_from_pool(
    tr::trie{T}, bytes::Int, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    pool = tr.alloc_pool
    pool === nothing && return true
    ld !== nothing && return alloc_from_pool(ld, pool, bytes)
    return pool_charge!(pool, bytes)
end

# PORT: pl-trie.c trie_alloc_bytes
# SYNC 11.0.4: 40ffd489f
"Account `bytes` allocated for the non-concurrent trie `t` (pl-trie.c). If the trie is orphaned, its memory is reclaimable garbage of the pool (see `release_local_trie`)."
@inline function trie_alloc_bytes(t::trie, bytes::Int)::Nothing
    if t.flags & TRIE_CONCURRENT == 0
        t.bytes += bytes
        pool = t.alloc_pool
        t.flags & TRIE_ORPHANED != 0 && pool !== nothing &&
            pool_add_reclaimable(pool, bytes)
    end
    return nothing
end

# PORT: pl-trie.c trie_free_bytes
# SYNC 11.0.4: 40ffd489f
"Undo `trie_alloc_bytes` for `bytes` that are freed (pl-trie.c)."
@inline function trie_free_bytes(t::trie, bytes::Int)::Nothing
    if t.flags & TRIE_CONCURRENT == 0
        @assert bytes <= t.bytes
        t.bytes -= bytes
        pool = t.alloc_pool
        t.flags & TRIE_ORPHANED != 0 && pool !== nothing &&
            pool_sub_reclaimable(pool, bytes)
    end
    return nothing
end

# PORT: pl-trie.c trie_create
# DIVERGES: the term type is the argument; the root is node 1; this method is for a trie without a pool (`trie_new/1` passes NULL),
# the next one takes the pool.
"A new, empty trie of terms `T` without an allocation pool (pl-trie.c)."
function trie_create(::Type{T})::trie{T} where {T}
    nodes = trie_arena{trie_node}()
    push!(nodes, trie_node(UInt64(0), UInt64(0), 0, 0, UInt32(0), nothing))
    return trie{T}(
        UInt64(0), TRIE_MAGIC, 0, 1, 0, UInt32(0),             # symbol, magic, references, node_count (the root), value_count, flags
        nodes, trie_arena{Union{Nothing, trie_children_block}}(), Int[], Int[],
        nothing, UInt64(0), nothing, nothing, Int[],            # indirects, clause, clause_cref, chunks, lingering
        0, 0, nothing, 0, nothing, nothing, 0,                  # lookups, gen_call, worklist, variant, IDG, predicate, serial
        trie_arena{Union{Nothing, record{T}}}(), Int[],           # records, free_records
        trie_table{trie{T}}(),                                  # registry (TB1: set to `gd.tries` by variant_table / get_answer_table)
        nothing, 0,                                             # alloc_pool, bytes
        0, 0, 0                                                 # tid, stats_wait, stats_deadlock (TABWAIT1)
    )
end

# PORT: pl-trie.c trie_create
# DIVERGES: the term type is the argument, the local data raises the resource error; the answer is `nothing` where upstream's is NULL
# (pl-trie.c:238: `alloc_from_pool(pool, sizeof(*trie))` failed, the error is raised).
"A new, empty trie of terms `T` whose nodes are charged to `pool`; `nothing` if the pool cannot hold the trie itself (pl-trie.c)."
function trie_create(
    ld::PL_local_data{T}, ::Type{T}, pool::Union{Nothing, alloc_pool}
)::Union{Nothing, trie{T}} where {T}
    alloc_from_pool(ld, pool, SIZEOF_TRIE) || return nothing   # pl-trie.c:238
    tr = trie_create(T)
    tr.alloc_pool = pool                                        # pl-trie.c:242
    return tr
end

# PORT: pl-trie.c release_node
# DIVERGES: the node is a node id.
"Release the tabling data of node `nid` of `tr` (pl-trie.c `release_node`)."
function release_node(
    gd::PL_global_data{T}, tr::trie{T}, nid::Int,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    n = tr.nodes[nid]
    release = if (tr.flags & TRIE_ISTABLE) != 0
        (n.flags & TN_DELAYINFO) != 0
    else
        (tr.flags & TRIE_ISVARIANT) != 0
    end
    if release
        tbl_release_node(gd, tr, nid, ld)
    end
    return nothing
end

# `tbl_release_node` (pl-tabling.c) is TB1's, src/pl-tabling.jl.

# PORT: pl-trie.c release_trie_value
# (pl-trie.c:2451-2461 at the pin: a `TRIE_LOCAL` trie goes to `release_local_trie`, one with a symbol is `PL_unregister_atom`ed,
# any other is `trie_destroy`ed)
# DIVERGES: the database is an argument (`trie_destroy` takes it). The symbol's reference is dropped: the atom collector destroys the trie
# when nothing else names it (`release_trie_ref`).
# SYNC: 10.1.21 (`TRIE_LOCAL`)
"Release the reference of a variant table node to the answer trie `t`: a trie with a symbol is left to the atom collector, any other is destroyed (pl-trie.c `release_trie_value`)."
function release_trie_value(
    gd::PL_global_data{T}, t::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if t.flags & TRIE_LOCAL != 0
        release_local_trie(gd, t, ld)
        return nothing
    end
    symbol = t.symbol

    if symbol != 0
        PL_unregister_atom(gd.atoms, symbol, ld)             # PL_unregister_atom(symbol)
    else
        trie_destroy(gd, t, ld)
    end
    return nothing
end

# PORT: pl-trie.c release_local_trie
# SYNC: 10.1.21
# DIVERGES: as `release_trie_value`; the compare and swap of `symbol` is `_trie_symbol_cas!`.
"""
As `release_trie_value` for a private answer trie (pl-trie.c). If the trie has a symbol, the symbol now owns it: the owner's sweep or the atom
collector destroys the trie when the symbol is reclaimed. Otherwise the trie is destroyed, after making sure no other thread installs a
symbol for it.
"""
function release_local_trie(
    gd::PL_global_data{T}, t::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    set(t, TRIE_ORPHANED)
    pool = t.alloc_pool                                         # see pool_add_reclaimable(). SYNC 11.0.4: 40ffd489f
    pool === nothing || pool_add_reclaimable(pool, t.bytes + SIZEOF_TRIE)

    while true
        symbol = t.symbol

        if symbol != 0
            disownBlob(gd.atoms, symbol, ld)
            return nothing
        end
        if _trie_symbol_cas!(gd, t, word(0), ATOM_nil)
            trie_destroy(gd, t, ld)
            return nothing
        end
    end
end

# PORT: pl-trie.c release_value
# DIVERGES: the trie is an argument (a record is a slot of `tr.records`, see `isRecord`); it erases a record (`erase_value!`) and releases the answer trie of a variant table node
# (`isTriePtrValue`, TB1: `release_trie_value`, the trie is found by number in `tr.registry`).
"Release the value `value` of a node of `tr` (pl-trie.c `release_value`): a record is erased, a trie pointer destroys a symbol-less answer trie, an atom loses the node's reference, an integer needs nothing."
function release_value(
    gd::PL_global_data{T}, tr::trie{T}, value::word,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if isAtomW(value)
        # !isBuiltInAtom: PL_unregister_atom(word2atom(value))
        release_key(gd.atoms, value, ld)
    elseif isRecord(value)
        erase_value!(gd, tr, value)
    elseif isTriePtrValue(value)
        release_trie_value(gd, valueTriePtr(tr.registry, value), ld)
    end
    return nothing
end

# PORT: pl-trie.c trie_discard_clause
# (swipl-devel 18168e62, src/pl-trie.c:273-291) DIVERGES: the database is an argument (TR4: every caller passes it on); the
# reference is `_trie_clause_cref`'s, upstream's `clause_clref(dbref)` (none for `fail`). The retract asks for a clause GC when
# one is due, as upstream's, also from the sweep of an atom GC (`release_trie_ref`). The erased size is counted, so the next
# retract asks when this one has no engine.
"Discard the compiled clause of `tr`, if any: clear `tr.clause` and retract the clause from trie_gen_compiled/2,3 (pl-trie.c)."
function trie_discard_clause(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    dbref = tr.clause
    # only the thread that takes the word out retracts the clause
    if dbref != 0 && COMPARE_AND_SWAP_ATOM(tr, Val(:clause), dbref, word(0))
        normal = gd.halt_cleaning == CLN_NORMAL                 # otherwise reclaims clause
        cref = normal ? _trie_clause_cref(gd, tr, dbref) : nothing      # ClauseRef cref = clause_clref(dbref)
        tr.clause_cref = nothing
        if normal
            if cref !== nothing
                cl = cref.clause::Clause{T}                     # cref->value.clause
                set_trie_clause_general_undefined(gd, cl)           # TBD: only if undefined
                def = cl.predicate::Definition{T}
                if ld === nothing
                    retractClauseDefinition!(gd, def, cl, false)
                else
                    retractClauseDefinition!(gd, ld, def, cl, false)
                end
            end
            # PL_unregister_atom(dbref): `lookup_clref`'s, see `compile_trie`
            PL_unregister_atom(gd.atoms, dbref, ld)
        end
    end
    return nothing
end

# PORT: pl-trie.c trie_clause_refers_to_nodes
# (pl-trie.c:352-368 at the pin.)
"Whether the clause of `tr` refers to its nodes: a `T_DELAY` with a node operand (pl-trie.c)."
function trie_clause_refers_to_nodes(gd::PL_global_data{T}, tr::trie{T})::Bool where {T}
    cref = _trie_clause_cref(gd, tr, tr.clause)                 # ClauseRef cref = clause_clref(trie->clause)
    if cref !== nothing
        cl = cref.clause::Clause{T}
        PC = Code(cl, 1)
        ep = length(cl.codes)
        while PC.pc <= ep
            fetchop(gd, PC) == T_DELAY && cl.codes[PC.pc + 1] != code(0) && return true   # PC[1]
            PC = stepPC(gd, PC)
        end
    end
    return false
end

# PORT: pl-trie.c trie_discard_nodes
# DIVERGES: the database is an argument (`trie_clear_nodes`).
"Discard the nodes of a compiled trie, whose clause holds all its keys (pl-trie.c)."
function trie_discard_nodes(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    @assert tr.clause != 0 && (@atomic tr.references) == 0

    clear(tr, TRIE_DISCARDABLE)
    trie_clause_refers_to_nodes(gd, tr) && return nothing
    trie_clear_nodes(gd, tr, ld)
    set(tr, TRIE_DISCARDED)
    return nothing
end

# PORT: pl-trie.h trie_maybe_discard_nodes
# DIVERGES: the database is an argument (`trie_discard_nodes`).
"Discard the nodes of a compiled trie if this is allowed (pl-trie.h:340); see `trie_discard_nodes`."
function trie_maybe_discard_nodes(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if (tr.flags & TRIE_DISCARDABLE) != 0 && tr.clause != 0 && (@atomic tr.references) == 0
        trie_discard_nodes(gd, tr, ld)
    end
    return nothing
end

# PORT: pl-trie.c trie_restore_nodes
# DIVERGES: the database and local data are arguments; the nodes come back by running `trie_gen_compiled/2` on the trie's clause
# (`gd.procedures_trie_gen_compiled2`) in a query that passes its exception, as upstream; the clause atom is `_atom_value(ld, tr.clause)`.
"Restore the nodes of a discarded trie by enumerating its clause; false (nodes cleared, `TRIE_DISCARDED` set again) after an error (pl-trie.c)."
function trie_restore_nodes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, tr::trie{T}
)::Bool where {T}
    dbref = tr.clause
    values = tr.value_count
    rc = false
    @assert dbref != 0 && (tr.flags & TRIE_ISMAP) == 0
    clear(tr, TRIE_DISCARDED)
    tr.value_count = 0

    fid = PL_open_foreign_frame(ld)
    if fid != 0 &&
        (av = PL_new_term_refs(ld, 2)) != 0 &&
        PL_put_atom(ld, av, _atom_value(ld, dbref)) &&
        (
            qid = PL_open_query(
                gd, ld, nothing, PL_Q_PASS_EXCEPTION, gd.procedures_trie_gen_compiled2, av
            )
        ) != 0
        while PL_next_solution(gd, ld, qid) != 0
            lrc, nid = trie_lookup(ld, tr, 0, -(av + 1 + 1), true, nothing)
            if lrc != 1
                trie_error(ld, lrc, av + 1)
                @goto out
            end
            n = tr.nodes[nid]
            if n.value == 0                     # not set_trie_value_word(): keep the clause
                n.value = ATOM_trienode
                set(n, TN_PRIMARY)
                tr.value_count += 1
            end
        end
        rc = PL_exception(ld, qid) == 0
        @label out
        PL_cut_query(ld, qid)
    end
    fid != 0 && PL_close_foreign_frame(ld, fid)

    if !rc
        trie_clear_nodes(gd, tr, ld)
        tr.value_count = values
        set(tr, TRIE_DISCARDED)
    end

    return rc
end

# PORT: pl-trie.c trie_ensure_nodes
# DIVERGES: the database and local data are arguments (`trie_restore_nodes`).
"Make sure the nodes of `tr` are present (pl-trie.c), restoring them from its clause if they were discarded."
function trie_ensure_nodes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, tr::trie{T}
)::Bool where {T}
    (tr.flags & TRIE_DISCARDED) != 0 && return trie_restore_nodes(gd, ld, tr)
    return true
end

# PORT: pl-trie.c clear_nodes
# DIVERGES: after `clear_node` (CN_ALL) the arenas are reset: the root stays as node 1, the other nodes and the blocks go.
"Clear all nodes of `tr`; `vt` (or `nothing`) takes over the values (pl-trie.c `clear_nodes`)."
function clear_nodes(
    gd::PL_global_data{T}, tr::trie{T}, vt::Union{Nothing, Function},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    clear_node(gd, tr, 1, CN_ALL, vt, ld)
    free_lingering_blocks(tr)
    free_node_chunks(tr, gd, ld)
    tr.indirects = nothing                                      # destroy_indirect_table
    m = lock_arena(tr)
    try
        resize!(tr.nodes, 1)                                    # the arenas: nothing of the nodes is kept
        empty!(tr.free_ids)
        empty!(tr.blocks)
        empty!(tr.free_blocks)
        if vt === nothing                                       # (a taker keeps the records of the values it took)
            empty!(tr.records)
            empty!(tr.free_records)
        end
    finally
        unlock_children(m)
    end
    tr.node_count = 1
    return nothing
end

# PORT: pl-trie.c trie_clear_nodes
"Clear all nodes of `tr` (pl-trie.c)."
trie_clear_nodes(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
) where {T} =
    clear_nodes(gd, tr, nothing, ld)

# PORT: pl-trie.c empty_trie
"Empty `tr` unless it is in use; whether it was emptied (pl-trie.c `empty_trie`)."
function empty_trie(
    gd::PL_global_data{T}, tr::trie{T}, vt::Union{Nothing, Function},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    trie_discard_clause(gd, tr, ld)
    if (@atomic tr.references) == 0
        clear_nodes(gd, tr, vt, ld)
        tr.value_count = 0
        clear(tr, TRIE_DISCARDABLE | TRIE_DISCARDED)
        return true
    end
    return false
end

# PORT: pl-trie.c trie_empty
"Empty `tr` (pl-trie.c)."
function trie_empty(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    empty_trie(gd, tr, nothing, ld)
    return nothing
end

# PORT: pl-trie.c trie_empty_take
# DIVERGES: `take` is a function of the value (upstream: a function and a context pointer).
"As `trie_empty`, but pass each value to `take(value)`, which takes over its reference; false if `tr` is in use (pl-trie.c)."
function trie_empty_take(
    gd::PL_global_data{T}, tr::trie{T}, take::Function,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    return empty_trie(gd, tr, take, ld)
end

# PORT: pl-trie.c free_trie_struct
# DIVERGES: the pointer is the trie, nothing is freed (the garbage collector); only its `sizeof(*trie)` goes back to the pool.
"Return the bytes of the trie struct to `pool` (pl-trie.c `free_trie_struct`, the deferred free of an answer table)."
function free_trie_struct(tr::trie{T}, pool::Union{Nothing, alloc_pool})::Nothing where {T}
    trie_forget!(tr.registry, tr.serial, tr)                    # no number names it any more
    free_to_pool(pool, SIZEOF_TRIE)                             # pl-trie.c:257
    return nothing
end

# PORT: pl-trie.c trie_destroy
# DIVERGES: nothing frees the record (Julia's garbage collector); its entry of `gd.tries` is emptied where the C frees the struct; the
# struct's bytes go back to the pool (pl-trie.c:267/:269), an answer table's through `idg_free_or_defer` as upstream.
"Destroy `tr`: mark it destroyed, empty it, free its lingering blocks and return its bytes to the pool (pl-trie.c)."
function trie_destroy(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    tr.magic = TRIE_CMAGIC
    trie_empty(gd, tr, ld)
    free_lingering_blocks(tr)
    pool = tr.alloc_pool                                        # SYNC 11.0.4: 40ffd489f
    if tr.flags & TRIE_ORPHANED != 0 && pool !== nothing
        pool_sub_reclaimable(pool, tr.bytes + SIZEOF_TRIE)      # see release_local_trie()
    end
    if (tr.flags & TRIE_ISTABLE) != 0
        idg_free_or_defer(free_trie_struct, tr, tr.alloc_pool)  # pl-trie.c:267
    else
        trie_forget!(gd.tries, tr.serial, tr)
        free_to_pool(tr.alloc_pool, SIZEOF_TRIE)                # pl-trie.c:269
    end
    return nothing
end

# PORT: pl-trie.c trie_clean
# SYNC 11.0.4: a7ed11c0f
"Empty `tr` if it is destroyed; prune it if nodes were deleted while it was in use (pl-trie.c)."
function trie_clean(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if tr.magic == TRIE_CMAGIC
        trie_empty(gd, tr, ld)
    elseif (tr.flags & TRIE_NEEDS_PRUNE) != 0
        clear(tr, TRIE_NEEDS_PRUNE)
        prune_trie(gd, tr, 1, nothing, ld)
    end
    return nothing
end

# PORT: pl-trie.h acquire_trie
"Take a reference on `tr`: `trie_delete` does not prune while it is held (pl-trie.h macro `acquire_trie`)."
function acquire_trie(tr::trie{T})::Nothing where {T}
    @atomic tr.references += 1
    return nothing
end

# PORT: pl-trie.h release_trie
# DIVERGES: the database is an argument (`trie_clean`).
"Drop a reference on `tr`; the last one empties it when it is destroyed meanwhile (pl-trie.h macro `release_trie`)."
function release_trie(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    (@atomic tr.references -= 1) == 0 && trie_clean(gd, tr, ld)
    return nothing
end

# ---- CHILDREN (get_child, next_child!, is_leaf_trie_node) ----

# PORT: pl-trie.c child_hash
# (TAG1 C2, swipl-devel bb4ccf71: the key is shifted by `CELL_VAL_SHIFT` first. No divergence: a trie key is a kernel word built by
# `consTagged`, an indirect key's value its handle number in the trie's table: no thread, memory or GC state is read.)
"The slot a block with `bits` index bits starts the search for `key` at, 0-based (pl-trie.c): the key without its cell mask bits (`CELL_VAL_SHIFT`)."
@inline child_hash(key::word, bits::Int)::Int =
    Int((UInt64(key >> CELL_VAL_SHIFT) * 0x9e3779b97f4a7c15) >> (64 - bits))

# PORT: pl-trie.c block_size
"The bytes upstream's block of `capacity` entries and `index_bits` index bits takes (pl-trie.c `block_size`)."
function block_size(capacity::Int, index_bits::Int)::Int
    size = SIZEOF_TRIE_CHILDREN_BLOCK + capacity * SIZEOF_TRIE_CHILD
    index_bits != 0 && (size += (1 << index_bits) * sizeof(UInt32))
    return size
end

# PORT: pl-trie.c sizeof_block
"The bytes upstream's block `b` takes (pl-trie.c `sizeof_block`)."
sizeof_block(b::trie_children_block)::Int = block_size(b.capacity, b.index_bits)

# PORT: pl-trie.h TRIE_COUNT_INC
# DIVERGES (representation only): the counter `c` is `Val(:node_count)` or `Val(:value_count)`.
"Add 1 to the counter `c` of `tr`, atomically if other threads may change the trie too (pl-trie.h)."
@inline function TRIE_COUNT_INC(tr::trie, c::Val{F})::Nothing where {F}
    if (tr.flags & TRIE_CONCURRENT) != 0
        ATOMIC_ADD(tr, c, 1)
    else
        setfield!(tr, F, getfield(tr, F) + 1)
    end
    return nothing
end

# PORT: pl-trie.h TRIE_COUNT_DEC
# DIVERGES (representation only): as `TRIE_COUNT_INC`.
"Take 1 from the counter `c` of `tr`, atomically if other threads may change the trie too (pl-trie.h)."
@inline function TRIE_COUNT_DEC(tr::trie, c::Val{F})::Nothing where {F}
    if (tr.flags & TRIE_CONCURRENT) != 0
        ATOMIC_SUB(tr, c, 1)
    else
        setfield!(tr, F, getfield(tr, F) - 1)
    end
    return nothing
end

# PORT: pl-trie.c load_children
# DIVERGES: the node is named by its id in `tr.nodes`.
"The children word of node `nid`; what it names is seen as its writer left it (pl-trie.c `load_children`)."
function load_children(tr::trie, nid::Int)::Int
    c = tr.nodes[nid].children
    MEMORY_ACQUIRE()
    return c
end

# PORT: pl-trie.c publish_children
# DIVERGES: as `load_children`.
"Store the children word `c` in node `nid`, after everything it names (pl-trie.c `publish_children`)."
function publish_children!(tr::trie, nid::Int, c::Int)::Nothing
    MEMORY_RELEASE()
    tr.nodes[nid].children = c
    return nothing
end

# PORT: pl-trie.c block_index
# (pl-trie.c:544-548 at the pin: `return (uint32_t*)&b->entries[b->capacity];`)
# DIVERGES: the index is a vector of its own (see `trie_children_block`, audit D-0453 Q3), not the words after the entries: the
# accessor returns that vector, whose slot `h + 1` is upstream's `index[h]`.
"The open-addressing index of block `b` (pl-trie.c `block_index`): `1 << b.index_bits` slots, each an entry position or 0."
@inline block_index(b::trie_children_block)::Vector{UInt32} = b.index

# PORT: pl-trie.c block_find
# DIVERGES: the position is 1-based and 0 stands for upstream's -1.
"The position of the entry for `key` in `b`, or 0 (pl-trie.c)."
function block_find(b::trie_children_block, key::word)::Int
    if b.index_bits == 0
        count = b.count
        MEMORY_ACQUIRE()
        for i in 1:count
            b.entries[i].key == key && return i
        end
    else
        mask = (1 << b.index_bits) - 1
        h = child_hash(key, b.index_bits)
        index = block_index(b)
        while true
            pos = Int(index[h + 1])
            MEMORY_ACQUIRE()
            pos == 0 && break
            b.entries[pos].key == key && return pos
            h = (h + 1) & mask
        end
    end
    return 0
end

# PORT: pl-trie.c get_child
# DIVERGES: the node and the result are node ids (0: none).
"The child of node `nid` with key `key`, or 0 (pl-trie.c)."
function get_child(tr::trie{T}, nid::Int, key::word)::Int where {T}
    c = load_children(tr, nid)
    c == 0 && return 0
    if is_single_child(c)
        child = single_child(c)
        return tr.nodes[child].key == key ? child : 0
    else
        b = block_at(tr, children_block_id(c))
        pos = block_find(b, key)
        return pos > 0 ? b.entries[pos].child : 0
    end
end

# `child_iter` moved to pl-incl.jl (TR2: the enumeration's `trie_branch` holds one).

# PORT: pl-trie.c init_child_iter
"A new iterator over the children of node `parent` (pl-trie.c `init_child_iter`)."
init_child_iter(parent::Int)::child_iter = child_iter(parent, 0)

# PORT: pl-trie.c next_child
# DIVERGES: returns `(child id, key)`, `(0, 0)` at the end (upstream returns the node or NULL and writes `*keyp`).
"The next child of the iterator `it` and its key, `(0, 0)` at the end (pl-trie.c)."
function next_child!(tr::trie{T}, it::child_iter)::Tuple{Int, word} where {T}
    c = load_children(tr, it.parent)
    c == 0 && return (0, UInt64(0))
    if is_single_child(c)
        p = it.pos
        it.pos += 1
        if p == 0
            child = single_child(c)
            return (child, tr.nodes[child].key)
        end
    else
        b = block_at(tr, children_block_id(c))
        count = b.count
        MEMORY_ACQUIRE()
        while it.pos < count
            it.pos += 1
            e = b.entries[it.pos]
            e.child != 0 && return (e.child, e.key)
        end
    end
    return (0, UInt64(0))
end

# PORT: pl-trie.c is_leaf_trie_node
"Whether node `nid` has no live children (pl-trie.c)."
function is_leaf_trie_node(tr::trie{T}, nid::Int)::Bool where {T}
    c = load_children(tr, nid)
    if c != 0 && !is_single_child(c)
        b = block_at(tr, children_block_id(c))
        return b.count == b.dead
    end
    return c == 0
end

# PORT: pl-trie.c trie_single_value_node
# DIVERGES: returns a node id (0: NULL).
"The node holding the value of a trie with exactly one value, or 0 (pl-trie.c)."
function trie_single_value_node(tr::trie{T})::Int where {T}
    n = 1
    tr.value_count != 1 && return 0
    while tr.nodes[n].value == 0
        c = load_children(tr, n)
        is_single_child(c) || return 0
        n = single_child(c)
    end
    return n
end

# ---- BLOCKS (new_block, block_append, add_child, delete_child) ----

# PORT: pl-trie.c free_block
# DIVERGES: the slot is reused; the bytes of the block go back to the pool (pl-trie.c:729).
"Free the block `bid` (pl-trie.c `free_block`): its bytes go back to the pool, its slot is reused."
function free_block(tr::trie{T}, bid::Int)::Nothing where {T}
    size = sizeof_block(block_at(tr, bid))
    trie_free_bytes(tr, size)                                   # SYNC 11.0.4: 40ffd489f
    free_to_pool(tr.alloc_pool, size)                           # pl-trie.c:729
    m = lock_arena(tr)
    try
        tr.blocks[bid] = nothing
        push!(tr.free_blocks, bid)
    finally
        unlock_children(m)
    end
    return nothing
end

# PORT: pl-trie.c retire_block
# DIVERGES: the lingering list is `trie.lingering`, a vector of block ids, changed under `lock_arena` (upstream: a compare-and-swap).
"A block was replaced in its node: free it, or keep it lingering in a TRIE_CONCURRENT trie (pl-trie.c)."
function retire_block(tr::trie{T}, bid::Int)::Nothing where {T}
    if (tr.flags & TRIE_CONCURRENT) != 0
        m = lock_arena(tr)
        try
            push!(tr.lingering, bid)
        finally
            unlock_children(m)
        end
    else
        free_block(tr, bid)
    end
    return nothing
end

# PORT: pl-trie.c free_lingering_blocks
"Free the lingering blocks of a TRIE_CONCURRENT trie (pl-trie.c)."
function free_lingering_blocks(tr::trie{T})::Nothing where {T}
    (tr.flags & TRIE_CONCURRENT) == 0 && return nothing
    m = lock_arena(tr)
    try
        for bid in tr.lingering
            free_block(tr, bid)
        end
        empty!(tr.lingering)
    finally
        unlock_children(m)
    end
    return nothing
end

# PORT: pl-trie.c new_block
# DIVERGES: returns the id of the new block in `tr.blocks`, 0 where upstream's is NULL (the pool cannot hold it, pl-trie.c:772).
"A new, empty block of `capacity` entries in `tr`, charged to its pool; its id or 0 (pl-trie.c)."
function new_block(
    tr::trie{T}, capacity::Int, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Int where {T}
    bits = capacity <= TRIE_LINEAR_MAX ? 0 : MSB(capacity) + 1
    size = block_size(capacity, bits)
    trie_alloc_from_pool(tr, size, ld) || return 0              # pl-trie.c:772
    trie_alloc_bytes(tr, size)                                  # SYNC 11.0.4: 40ffd489f
    b = trie_children_block(
        0, capacity, 0, UInt32(0), UInt32(0), bits,
        fill(trie_child(UInt64(0), 0), capacity),
        bits == 0 ? UInt32[] : zeros(UInt32, 1 << bits)
    )
    m = lock_arena(tr)
    try
        if isempty(tr.free_blocks)
            push!(tr.blocks, b)
            return length(tr.blocks)
        end
        bid = pop!(tr.free_blocks)
        tr.blocks[bid] = b
        return bid
    finally
        unlock_children(m)
    end
end

# PORT: pl-trie.c update_var_mask
"Record the variable number of the key `key` in the masks of `b` (pl-trie.c)."
function update_var_mask(b::trie_children_block, key::word)::Nothing
    tx = tagex(key)
    if tx == TAGEX_VAR
        vn = valTagged(key)                                     # 1..
        b.var_mask |= vn < VMASKBITS ? UInt32(1) << (vn - 1) : VMASK_SCAN
    elseif tx == TAGEX_TRIE_ATTVAR
        vn = valTagged(key)
        b.attvar_mask |= vn < VMASKBITS ? UInt32(1) << (vn - 1) : VMASK_SCAN
    end
    return nothing
end

# PORT: pl-trie.c index_entry
# DIVERGES: `pos` is 1-based and the slot holds it as is (0: empty).
"Enter the entry at position `pos` of `b` in its index (pl-trie.c)."
function index_entry(b::trie_children_block, pos::Int)::Nothing
    mask = (1 << b.index_bits) - 1
    h = child_hash(b.entries[pos].key, b.index_bits)
    index = block_index(b)
    while index[h + 1] != 0
        h = (h + 1) & mask
    end
    MEMORY_RELEASE()
    index[h + 1] = UInt32(pos)
    return nothing
end

# PORT: pl-trie.c block_append
"Append an entry to `b`; the caller ensures there is space (pl-trie.c)."
function block_append(b::trie_children_block, key::word, child::Int)::Nothing
    pos = b.count + 1
    b.entries[pos] = trie_child(key, child)
    update_var_mask(b, key)
    b.index_bits != 0 && index_entry(b, pos)
    MEMORY_RELEASE()
    b.count = pos
    return nothing
end

# PORT: pl-trie.c block_copy
"Copy the entries of `from` to the new block `to`: with `compact` false they keep their position, else dead ones go (pl-trie.c)."
function block_copy(
    to::trie_children_block, from::trie_children_block, compact::Bool
)::Nothing
    if !compact
        copyto!(to.entries, 1, from.entries, 1, from.count)
        to.count = from.count
        to.dead = from.dead
        to.var_mask = from.var_mask
        to.attvar_mask = from.attvar_mask
        if to.index_bits != 0
            for i in 1:to.count
                index_entry(to, i)
            end
        end
    else
        for i in 1:from.count
            e = from.entries[i]
            e.child != 0 && block_append(to, e.key, e.child)
        end
    end
    return nothing
end

# PORT: pl-trie.c add_child
# DIVERGES: nodes are ids; no write lock; false when a block cannot be charged to the pool (pl-trie.c:869/:886), the node unchanged.
"Add the node `child` to node `nid`, which has no live child with the same key (pl-trie.c)."
function add_child(
    tr::trie{T}, nid::Int, child::Int, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    n = tr.nodes[nid]
    c = n.children
    key = tr.nodes[child].key
    if c == 0
        publish_children!(tr, nid, single_child_code(child))
    elseif is_single_child(c)
        old = single_child(c)
        bid = new_block(tr, 2, ld)
        bid == 0 && return false                                # pl-trie.c:869
        b = block_at(tr, bid)
        block_append(b, tr.nodes[old].key, old)
        block_append(b, key, child)
        publish_children!(tr, nid, block_code(bid))
    else
        bid = children_block_id(c)
        b = block_at(tr, bid)
        pos = 0
        if b.dead != 0 && (pos = block_find(b, key)) > 0
            MEMORY_RELEASE()                                    # revive the entry
            b.entries[pos] = trie_child(key, child)
            b.dead -= 1
        elseif b.count == b.capacity
            nbid = new_block(tr, b.capacity * 2, ld)
            nbid == 0 && return false                           # pl-trie.c:886
            nb = block_at(tr, nbid)
            block_copy(nb, b, false)
            block_append(nb, key, child)
            publish_children!(tr, nid, block_code(nbid))
            retire_block(tr, bid)
        else
            block_append(b, key, child)
        end
    end
    return true
end

# PORT: pl-trie.c replace_block
# DIVERGES: `ld` raises the pool's error; the callers that hold the database only pass none, then the old block stays without the error.
"Replace the block `bid` of node `nid` by a compacted one, a single child or nothing (pl-trie.c)."
function replace_block(
    tr::trie{T}, nid::Int, bid::Int, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    b = block_at(tr, bid)
    live = b.count - b.dead
    if live == 0
        publish_children!(tr, nid, 0)
    elseif live == 1
        for i in 1:b.count
            if b.entries[i].child != 0
                publish_children!(tr, nid, single_child_code(b.entries[i].child))
                break
            end
        end
    else
        capacity = 2
        while capacity < live
            capacity *= 2
        end
        nbid = new_block(tr, capacity, ld)
        nbid == 0 && return nothing                             # keep the old one (pl-trie.c:921)
        block_copy(block_at(tr, nbid), b, true)
        publish_children!(tr, nid, block_code(nbid))
    end
    retire_block(tr, bid)
    return nothing
end

# PORT: pl-trie.c compact_children
# DIVERGES: the children lock is taken only with `ld` (see `lock_children`); released on every path, an error of the pool included (try/finally).
"Compact the children of node `nid` if many of them are deleted (pl-trie.c)."
function compact_children(
    tr::trie{T}, nid::Int, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    m = lock_children(ld, tr, nid)
    try
        c = tr.nodes[nid].children
        if c != 0 && !is_single_child(c)
            bid = children_block_id(c)
            b = block_at(tr, bid)
            if b.dead == b.count || b.dead * 2 > b.count
                replace_block(tr, nid, bid, ld)
            end
        end
    finally
        unlock_children(m)
    end
    return nothing
end

# PORT: pl-trie.c delete_child
# DIVERGES: nodes are ids; the children lock is taken only with `ld` (see `lock_children`); released on every path (try/finally).
"Delete `child` from its parent `pid`, compacting the block if `compact` and many are deleted; true if `pid` has no children left (pl-trie.c)."
function delete_child(
    tr::trie{T}, pid::Int, child::Int, compact::Bool,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    m = lock_children(ld, tr, pid)
    empty = true
    try
        p = tr.nodes[pid]
        c = p.children
        if c != 0
            if is_single_child(c)
                if single_child(c) == child
                    publish_children!(tr, pid, 0)
                else
                    empty = false
                end
            else
                bid = children_block_id(c)
                b = block_at(tr, bid)
                key = tr.nodes[child].key
                pos = block_find(b, key)
                if pos > 0 && b.entries[pos].child == child
                    b.entries[pos] = trie_child(key, 0)
                    b.dead += 1
                end
                empty = (b.dead == b.count)
                if compact && (empty || b.dead * 2 > b.count)
                    replace_block(tr, pid, bid, ld)
                end
            end
        end
    finally
        unlock_children(m)
    end
    return empty
end

# ---- NODE ALLOCATION (alloc_trie_node, new_trie_node, free_trie_node, sweep_node_chunks) ----
# Upstream allocates the nodes of a trie without concurrent writers from chunks that grow geometrically, the first
# TRIE_SINGLE_NODES individually; a deleted chunk node is kept on a free list, the chunks of the list that hold no node in
# use are freed by a sweep. A TRIE_CONCURRENT trie allocates every node individually. The model is kept (the sizes the oracle
# observes: `stat_trie`, and the free-list discipline), over the arena: an individual node is a slot of `trie.nodes`
# (a freed one: its id on `trie.free_ids`), a chunk node is a slot too and is recycled through the head chunk's free list.

# ORIGINAL: upstream takes a node from the pool; here a slot of the arena: a freed id, else a new one at the end.
"The id of a new slot of `tr.nodes` holding `n`."
function new_node_slot!(tr::trie{T}, n::trie_node)::Int where {T}
    m = lock_arena(tr)
    try
        if isempty(tr.free_ids)
            push!(tr.nodes, n)
            return length(tr.nodes)
        end
        id = pop!(tr.free_ids)
        tr.nodes[id] = n
        return id
    finally
        unlock_children(m)
    end
end

# PORT: pl-trie.c alloc_trie_node
# DIVERGES: returns `(id, chunk, bump)`: `id` is the id of a recycled chunk node (a slot already of the arena), or 0 for
# "a new slot" (`new_trie_node` makes it); `chunk` is `nothing` for an individual node; `bump` says a new node in `chunk`
# (upstream's out parameters `*cp` and `*bump`). `nothing` is upstream's NULL: the pool cannot hold the node or chunk (the error is raised
# when `ld` is given); an individual node's bytes (`sizeof(trie_node)`) and a chunk's `bytes` are charged (pl-trie.c:1087/:1105/:1113).
"Allocate a node of `tr`: `(id or 0, chunk or nothing, bump)`, or `nothing` (pl-trie.c `alloc_trie_node`)."
function alloc_trie_node(
    tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Union{Nothing, Tuple{Int, Union{Nothing, trie_node_chunk}, Bool}} where {T}
    if (tr.flags & TRIE_CONCURRENT) != 0
        trie_alloc_from_pool(tr, SIZEOF_TRIE_NODE, ld) || return nothing    # pl-trie.c:1087
        return (0, nothing, false)
    end
    c = tr.chunks
    if c !== nothing
        if c.free != 0
            id = c.free
            n = tr.nodes[id]
            c.free = n.parent
            c.nfree -= 1
            cc = n.chunk::trie_node_chunk                       # node_chunk(n)
            cc.live += 1
            return (id, cc, false)
        end
        if (@atomic :monotonic c.used) < c.size
            c.live += 1
            return (0, c, true)
        end
    elseif tr.node_count <= TRIE_SINGLE_NODES
        trie_alloc_from_pool(tr, SIZEOF_TRIE_NODE, ld) || return nothing    # pl-trie.c:1105
        trie_alloc_bytes(tr, SIZEOF_TRIE_NODE)                  # SYNC 11.0.4: 40ffd489f
        return (0, nothing, false)
    end
    bytes = c !== nothing ? Int(c.bytes) * 2 : TRIE_CHUNK_MIN
    bytes > TRIE_CHUNK_MAX && (bytes = TRIE_CHUNK_MAX)
    trie_alloc_from_pool(tr, bytes, ld) || return nothing                   # pl-trie.c:1113
    trie_alloc_bytes(tr, bytes)                                 # SYNC 11.0.4: 40ffd489f
    size = (bytes - OFFSETOF_TRIE_NODE_CHUNK_NODES) ÷ SIZEOF_TRIE_NODE
    nc = trie_node_chunk(
        c, 0, nothing, nothing, tr.alloc_pool, UInt16(0), UInt16(0), UInt32(bytes),
        UInt32(size),
        UInt32(0), UInt32(1), UInt32(0),                         # used, live, nfree
        c !== nothing ? c.sweep_at : UInt32(TRIE_SWEEP_MIN),
        zeros(word, size)
    )
    ld === nothing || link_chunk(_query_gd(ld).trie_chunks, nc)
    tr.chunks = nc
    return (0, nc, true)
end

# PORT: pl-trie.c new_trie_node
# DIVERGES: returns the node's id, 0 where upstream's is NULL; the key of a chunk node is written in its chunk too
# (`trie_node_chunk.keys`). The atom table and the chunk list are those of `ld`: without one (no caller in the kernel) the key is neither
# counted nor marked and a new chunk is not linked.
"A new node with key `key` in `tr`; its id, or 0 when the pool cannot hold it (pl-trie.c)."
function new_trie_node(
    tr::trie{T}, key::word, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Int where {T}
    ld !== nothing && isFunctor(key) && permanentFunctor(ld.functors, key)  # see src/pl-funct.jl (SYNC: 10.1.21)
    r = alloc_trie_node(tr, ld)
    r === nothing && return 0
    id, c, bump = r
    TRIE_COUNT_INC(tr, Val(:node_count))
    if c === nothing
        ld === nothing || acquire_key(ld.atoms, key, ld)
        n = trie_node(UInt64(0), key, 0, 0, UInt32(0), nothing)
    else
        idx = if bump
            Int(@atomic :monotonic c.used)
        else
            Int(tr.nodes[id].flags >> TN_CHUNK_INDEX_SHIFT)
        end
        n = trie_node(
            UInt64(0), key, 0, 0, TN_CHUNKED | (UInt32(idx) << TN_CHUNK_INDEX_SHIFT), c
        )
        if bump
            c.keys[idx + 1] = key
            ld === nothing || mark_new_key(ld.atoms, key, ld)
            @atomic :release c.used = UInt32(idx + 1)           # publish after initialising
        elseif ld !== nothing && chunk_is_full(c)               # may be registered
            @lock _query_gd(ld).trie_chunks.mutex begin
                if (c.flags & CHUNK_REGISTERED) != 0
                    acquire_key(ld.atoms, key, ld)                  # an unregistered key here is neither scanned nor counted
                else
                    mark_new_key(ld.atoms, key, ld)
                end
                c.keys[idx + 1] = key
            end
        else
            c.keys[idx + 1] = key
            ld === nothing || mark_new_key(ld.atoms, key, ld)
        end
    end
    if id == 0
        id = new_node_slot!(tr, n)
    else
        tr.nodes[id] = n
    end
    return id
end

# PORT: pl-trie.c free_trie_node
# DIVERGES: the node of an id that was freed stays a node, with its key, until the id is given out again, where the C frees its memory
# (pl-trie.c `free_trie_node`, reached by `trie_delete` through `prune_node`, pl-trie.c:1485-1497 at af9e2e7e). Effect: a thread that
# still has the id reads a node. The order of a deletion is the C's. Pinned in test/core_lang/test_s13ruled1_wb.jl.
# DIVERGES: the node is an id; an individual node's id goes on `free_ids`. Here and in the three functions below `gd` is the database that
# holds the chunk list and the atom table (upstream's `GD`); without it (no caller in the kernel) the chunks of `tr` are in no list.
"Free the node `nid` of `tr` (pl-trie.c)."
function free_trie_node(
    tr::trie{T}, nid::Int, gd::Union{Nothing, PL_global_data{T}}=nothing,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    n = tr.nodes[nid]
    if (n.flags & TN_CHUNKED) != 0
        c = n.chunk::trie_node_chunk
        head = tr.chunks::trie_node_chunk
        idx = Int(n.flags >> TN_CHUNK_INDEX_SHIFT)
        if gd !== nothing && chunk_is_full(c) &&
            (c.scans != 0 || (c.flags & CHUNK_REGISTERED) != 0)
            @lock gd.trie_chunks.mutex begin                    # may be registered
                (c.flags & CHUNK_REGISTERED) != 0 && release_key(gd.atoms, n.key, ld)
                n.key = 0
                c.keys[idx + 1] = 0
            end
        else
            n.key = 0                                           # do not mark it
            c.keys[idx + 1] = 0
        end
        c.live -= 1
        n.parent = head.free
        head.free = nid
        head.nfree += 1
        if head.nfree >= head.sweep_at && head.nfree > tr.node_count
            sweep_node_chunks(tr, gd, ld)
        end
    else
        trie_free_bytes(tr, SIZEOF_TRIE_NODE)                   # SYNC 11.0.4: 40ffd489f
        free_to_pool(tr.alloc_pool, SIZEOF_TRIE_NODE)           # pl-trie.c:1200
        m = lock_arena(tr)
        try
            push!(tr.free_ids, nid)
        finally
            unlock_children(m)
        end
    end
    return nothing
end

# PORT: pl-trie.c free_chunk_list
# DIVERGES: freeing a chunk is returning its `bytes` to its pool; the memory is Julia's garbage collector's.
"Free the chunks of the list `all`, linked through `next`, that `tr` no longer uses (pl-trie.c `free_chunk_list`)."
function free_chunk_list(
    tr::trie{T}, all::Union{Nothing, trie_node_chunk},
    gd::Union{Nothing, PL_global_data{T}}=nothing,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    tofree = all
    if gd !== nothing
        l = gd.trie_chunks
        @lock l.mutex begin
            c = all
            while c !== nothing
                if @atomic gd.atoms.gc_active
                    c.flags |= CHUNK_ZOMBIE                     # atom-GC ignores it
                else
                    unlink_chunk(l, c)
                end
                c = c.next
            end
        end

        tofree = nothing
        c = all
        while c !== nothing                                     # no longer seen by atom-GC
            next = c.next
            zombie = false
            (c.flags & CHUNK_REGISTERED) != 0 && release_chunk_keys(gd.atoms, c, ld)
            if (c.flags & CHUNK_ZOMBIE) != 0
                @lock l.mutex begin
                    if @atomic gd.atoms.gc_active
                        c.next = l.zombies
                        l.zombies = c
                        zombie = true
                    else
                        unlink_chunk(l, c)
                    end
                end
            end
            if !zombie
                c.next = tofree
                tofree = c
            end
            c = next
        end
    end

    c = tofree
    while c !== nothing
        free_to_pool(c.pool, Int(c.bytes))                      # pl-trie.c:1268
        c = c.next
    end
    return nothing
end

# PORT: pl-trie.c free_node_chunks
# DIVERGES: nothing is freed (Julia's garbage collector); the chunks are dropped and their bytes go back to the pool (`free_chunk_list`).
# `clear_nodes` resets the arena.
"Drop the chunks of a trie that is cleared (pl-trie.c `free_node_chunks`)."
function free_node_chunks(
    tr::trie{T}, gd::Union{Nothing, PL_global_data{T}}=nothing,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    (tr.flags & TRIE_CONCURRENT) != 0 && return nothing
    all = tr.chunks
    all === nothing && return nothing
    tr.chunks = nothing
    c = all
    while c !== nothing                                         # SYNC 11.0.4: 40ffd489f
        trie_free_bytes(tr, Int(c.bytes))
        c = c.next
    end
    free_chunk_list(tr, all, gd, ld)
    return nothing
end

# PORT: pl-trie.c sweep_node_chunks
# DIVERGES: the dropped chunks go to the garbage collector; the ids of the nodes of a dropped
# chunk (every one is on the free list, as its chunk has no live node) go on `trie.free_ids`.
"Drop the chunks of `tr` that have no nodes in use, the newest excepted (pl-trie.c)."
function sweep_node_chunks(
    tr::trie{T}, gd::Union{Nothing, PL_global_data{T}}=nothing,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    head = tr.chunks::trie_node_chunk
    keep = 0
    kept = 0
    id = head.free
    while id != 0
        n = tr.nodes[id]
        nnext = n.parent
        c = n.chunk::trie_node_chunk
        if c.live == 0 && c !== head
            push!(tr.free_ids, id)                              # its chunk goes
        else
            n.parent = keep
            keep = id
            kept += 1
        end
        id = nnext
    end
    head.free = keep
    head.nfree = UInt32(kept)
    head.sweep_at = UInt32(kept * 2 > TRIE_SWEEP_MIN ? kept * 2 : TRIE_SWEEP_MIN)

    prev = head
    c = head.next
    empty = nothing                                             # the chunks with no live node, linked through `next`
    while c !== nothing
        next = c.next
        if c.live == 0
            prev.next = next
            c.next = empty
            empty = c
            trie_free_bytes(tr, Int(c.bytes))                   # SYNC 11.0.4: 40ffd489f
        else
            prev = c
        end
        c = next
    end
    empty === nothing || free_chunk_list(tr, empty, gd, ld)         # free_chunk_list(empty)
    return nothing
end

# ---- CLEARING AND PRUNING (clear_node, destroy_node, prune_node, prune_trie) ----

# PORT: pl-trie.c clear_node
# DIVERGES: `vt` is a function of the value (upstream: a `value_taker`); the node is an id; an iteration where upstream uses
# `goto next`.
"Clear node `nid` and its descendants; with CN_ALL the whole trie is cleared (pl-trie.c)."
function clear_node(
    gd::PL_global_data{T}, tr::trie{T}, nid::Int, flags::Int, vt::Union{Nothing, Function},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    while true
        n = tr.nodes[nid]
        children = n.children
        if vt !== nothing
            if n.value != 0
                vt(n.value)                                     # takes over the value
                n.value = 0
            end
        else
            release_node(gd, tr, nid, ld)
        end
        (n.flags & TN_CHUNKED) == 0 && release_key(gd.atoms, n.key, ld)
        n.value != 0 && release_value(gd, tr, n.value, ld)
        if (flags & CN_DEALLOC) != 0
            TRIE_COUNT_DEC(tr, Val(:node_count))
            if (flags & CN_ALL) == 0 || (n.flags & TN_CHUNKED) == 0
                free_trie_node(tr, nid, gd, ld)
            end
        else
            n.children = 0
            clear(n, TN_PRIMARY | TN_SECONDARY)
        end
        children == 0 && return nothing
        if is_single_child(children)
            nid = single_child(children)
            flags |= CN_DEALLOC
        else
            bid = children_block_id(children)
            b = block_at(tr, bid)
            for i in 1:b.count
                child = b.entries[i].child
                child != 0 && clear_node(gd, tr, child, flags | CN_DEALLOC, vt, ld)
            end
            free_block(tr, bid)
            return nothing
        end
    end
end

# PORT: pl-trie.c destroy_node
"Free node `nid` and its descendants (pl-trie.c)."
destroy_node(
    gd::PL_global_data{T}, tr::trie{T}, nid::Int,
    ld::Union{Nothing, PL_local_data{T}}=nothing
) where {T} =
    clear_node(gd, tr, nid, CN_DEALLOC, nothing, ld)

# PORT: pl-trie.c prune_node
# DIVERGES: the trie is an argument and not optional (a node does not know its trie: `get_trie_from_node` is left out).
"Prune the branch of the trie that does not end in a node, from node `nid` up (pl-trie.c)."
function prune_node(
    gd::PL_global_data{T}, tr::trie{T}, nid::Int,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    nid == 0 && return nothing                                  # prune_error's node when the pool refused it (upstream reads it)
    empty = true
    while empty
        n = tr.nodes[nid]
        (n.parent != 0 && (n.flags & (TN_PRIMARY | TN_SECONDARY | TN_PINNED)) == 0) || break
        p = n.parent
        empty = delete_child(tr, p, nid, true, ld)
        destroy_node(gd, tr, nid, ld)
        nid = p
    end
    return nothing
end

# PORT: pl-trie.c prune_trie
# DIVERGES: the stack is a vector of `(parent, pos, active)` (upstream: a `segstack` of `prune_state`); `free` is a function
# of the node id (upstream: a function and a context pointer); `@goto` stands for upstream's labels `prune` and `next_choice`.
"Prune all branches below `root` that do not end in a value; `free(id)` is called for each removed leaf (pl-trie.c)."
function prune_trie(
    gd::PL_global_data{T}, tr::trie{T}, root::Int, free::Union{Nothing, Function}=nothing,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    stack = Tuple{Int, Int, Bool}[]
    n = root
    ps_it = child_iter(0, 0)
    ps_active = false
    while true
        children = load_children(tr, n)
        if children != 0
            if is_single_child(children)
                n = single_child(children)
                continue
            else
                it = init_child_iter(n)
                c, _ = next_child!(tr, it)
                if c != 0
                    push!(stack, (ps_it.parent, ps_it.pos, ps_active))
                    ps_it = it
                    ps_active = true
                    n = c
                    continue
                end
            end
        else
            free === nothing || free(n)
        end

        @label prune
        while n != root &&
              (tr.nodes[n].flags & (TN_PRIMARY | TN_SECONDARY | TN_PINNED)) == 0
            p = tr.nodes[n].parent
            pc = tr.nodes[p].children
            choice = (pc != 0 && !is_single_child(pc))          # we are enumerating p
            delete_child(tr, p, n, false, ld)
            destroy_node(gd, tr, n, ld)
            choice && break
            n = p
        end

        @label next_choice
        if ps_active
            c, _ = next_child!(tr, ps_it)
            if c != 0
                n = c
                continue
            else
                n = ps_it.parent
                pp, ppos, pact = pop!(stack)
                ps_it = child_iter(pp, ppos)
                ps_active = pact
                compact_children(tr, n, ld)
                trie_has_children(tr.nodes[n]) || @goto prune
                @goto next_choice
            end
        else
            break
        end
    end
    return nothing
end

# PORT: pl-trie.c insert_child
# DIVERGES: nodes are ids; 0 where upstream's is NULL; the children lock is taken only with `ld` (see `lock_children`), released on every path
# (try/finally; upstream's two `unlock_children(m)` sites :1568 and :1580). The failure path (`destroy_node(trie, child)` after a failed
# `add_child`) takes the database from `ld`, which a failing pool charge implies (a trie without a pool never fails).
"Insert a new child with key `key` under node `nid`; its id, or 0 when the pool cannot hold it (pl-trie.c)."
function insert_child(
    tr::trie{T}, nid::Int, key::word, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Int where {T}
    m = lock_children(ld, tr, nid)
    try
        if m !== nothing
            c = get_child(tr, nid, key)                             # pl-trie.c:1566 inserted concurrently
            c != 0 && return c
        end
        child = new_trie_node(tr, key, ld)
        child == 0 && return 0
        tr.nodes[child].parent = nid
        if !add_child(tr, nid, child, ld)
            # pl-trie.c:1575 (a failing pool charge implies `ld`)
            ld === nothing || destroy_node(_query_gd(ld), tr, child, ld)
            child = 0
        end
        return child
    finally
        unlock_children(m)
    end
end

# PORT: pl-trie.c follow_node
"The child of node `nid` with key `value`; if there is none and `add`, a new one; else 0 (pl-trie.c)."
function follow_node(
    tr::trie{T}, nid::Int, value::word, add::Bool,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Int where {T}
    child = get_child(tr, nid, value)
    child != 0 && return child
    add && return insert_child(tr, nid, value, ld)
    return 0
end

# PORT: pl-trie.c prune_error
"Prune the part of the trie an error leaves: first add a node under `nid`, then prune from it (pl-trie.c)."
function prune_error(
    gd::PL_global_data{T}, tr::trie{T}, nid::Int,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    prune_node(gd, tr, follow_node(tr, nid, TRIE_ERROR_VAL, true, ld), ld)
    return nothing
end

# ---- INDIRECTS (trie_intern_indirect, pl-indirect.c) ----

# PORT: pl-indirect.c new_indirect_table
"A new, empty table of interned indirects of terms `T` (pl-indirect.c)."
new_indirect_table(::Type{T}) where {T} =
    indirect_table{T}(trie_arena{T}(), Dict{UInt64, Vector{Int}}(), Int[], ReentrantLock())

# PORT: pl-indirect.c destroy_indirect_table
# DIVERGES: nothing is freed (Julia's garbage collector): the trie drops the table.
# `clean_block`, which frees the data of every slot of a block, goes with it.
"Drop the table of interned indirects of `tr` (pl-indirect.c `destroy_indirect_table`)."
function destroy_indirect_table(tr::trie{T})::Nothing where {T}
    tr.indirects = nothing
    return nothing
end

# PORT: pl-indirect.c rehash_indirect_table
# DIVERGES: the buckets are a Julia `Dict`, which grows by itself, so no lookup needs this; it builds the buckets (and the wildcard list) again from
# `values`, in index order, as `intern_indirect` fills them, which is what upstream's function does with the chains it moves to the larger table.
# Upstream's `TIGHT` test (more entries than the bucket count allows) is not made: there is no size to outgrow.
"Build the buckets of `tab` again from its values (pl-indirect.c `rehash_indirect_table`)."
function rehash_indirect_table(tab::indirect_table{T})::Nothing where {T}
    empty!(tab.buckets)
    empty!(tab.wild)
    for i in eachindex(tab.values)
        k = gnd_key(tab.values[i])
        if k === nothing
            push!(tab.wild, i)
        else
            push!(get!(() -> Int[], tab.buckets, k), i)
        end
    end
    return nothing
end

# ORIGINAL: upstream's handle takes the `tagex` of the indirect it was created from (pl-indirect.c `create_indirect` af9e2e7e:321,
# `consTagged(index, tagex(val))`: TAGEX_INDIRECT_FLOAT, _INT, _MPQ since bb4ccf71, or _STRING); the value is a term-interface value,
# whose kind says which: a rational has the variant bit's kind, an integer past the tagged range the integer's. No second thread or
# GC state is read: the answer is a function of `v` alone.
"The extended tag of the handle of the indirect value `v`: float, string, rational, else integer (pl-indirect.c `create_indirect`)."
function indirect_tagex(v::T)::word where {T}
    k = number_kind(v)
    k == NUM_FLOAT && return TAGEX_INDIRECT_FLOAT
    k == NUM_RATIONAL && return TAGEX_INDIRECT_MPQ
    k == NUM_STRING && return TAGEX_INDIRECT_STRING
    return TAGEX_INDIRECT_INT
end

# PORT: pl-indirect.c create_indirect
# DIVERGES: the slot `index` is made at the end of `tab.values` (it is the next one: see `reserve_indirect`) and holds the value
# `v` itself (upstream copies the header and the data words); the result is the HANDLE, the index with the extended tag of
# `v` (`indirect_tagex`; upstream: the `indirect *`, whose `handle` field holds it).
"Make slot `index` of `tab` hold the indirect `v`; its handle (pl-indirect.c)."
function create_indirect(tab::indirect_table{T}, index::Int, v::T)::word where {T}
    @assert index == length(tab.values) + 1
    push!(tab.values, v)
    return consTagged(index, indirect_tagex(v))
end

# PORT: pl-indirect.c reserve_indirect
# DIVERGES: no holes to search and no compare-and-swap: a slot is never freed (no reference counts; the table dies with its
# trie), so the slot is always upstream's second case, the one past the highest (`tab->highest`); `no_hole_before`,
# `highest` and `allocate_indirect_block` are not kept (the vector grows). The result is the handle (see `create_indirect`).
# `allocate_indirect_block(tab, idx)` (pl-indirect.c:243-257, called at :296): under `tab->mutex`, when `tab->array.blocks[idx]` is
# NULL, `PL_malloc`s a zeroed block of `1<<idx` slots (the table is a dynamic array of power-of-two blocks); here `push!` on
# `tab.values` grows the one vector, so no block is made and no lock is taken (GAP-W2, result 2: inlined into the growth).
"Reserve the next slot of `tab` for the indirect `v`; its handle (pl-indirect.c)."
function reserve_indirect(tab::indirect_table{T}, v::T)::word where {T}
    return create_indirect(tab, length(tab.values) + 1, v)
end

# PORT: pl-indirect.c intern_indirect
# DIVERGES: the table holds the values themselves (see `indirect_table`): found by `gnd_key` and `gnd_equal` where upstream hashes the
# bytes and compares header and data; all of it under `tab.mutex`, where upstream walks its buckets without a lock (a `Dict` that
# another thread changes cannot be read); no reference counts (the handle is the index of the value, 1-based as upstream's).
# So `bump_ref`, which counts one more user of a slot unless the slot was freed meanwhile, has no code.
"The handle of the indirect `v` in `tab`: its index with the extended tag `tx`; a new one if `create`, else 0 when it is not there (pl-indirect.c)."
function intern_indirect(tab::indirect_table{T}, v::T, create::Bool)::word where {T}
    lock(tab.mutex)
    try
        k = gnd_key(v)
        if k === nothing                                            # a wildcard: compare with every value
            for i in eachindex(tab.values)
                gnd_equal(tab.values[i], v) &&
                    return consTagged(i, indirect_tagex(tab.values[i]))
            end
        else
            b = get(tab.buckets, k, nothing)
            if b !== nothing
                for i in b
                    gnd_equal(tab.values[i], v) && return consTagged(i, indirect_tagex(v))
                end
            end
            for i in tab.wild
                gnd_equal(tab.values[i], v) && return consTagged(i, indirect_tagex(v))
            end
        end
        create || return word(0)
        h = reserve_indirect(tab, v)                                # indirect *h = reserve_indirect(tab, val)
        i = Int(valTagged(h))
        if k === nothing
            push!(tab.wild, i)
        else
            push!(get!(() -> Int[], tab.buckets, k), i)
        end
        return h
    finally
        unlock(tab.mutex)
    end
end

# PORT: pl-indirect.c extern_indirect
# DIVERGES: returns the value (upstream builds the indirect on the global stack and returns its word); the caller makes the cell
# from the value (`_vword!`).
"The value the handle `w` of an interned indirect names in `tab` (pl-indirect.c `extern_indirect`)."
function extern_indirect(tab::indirect_table{T}, w::word)::T where {T}
    return tab.values[Int(valTagged(w))]
end

# PORT: pl-indirect.c extern_indirect_no_shift
# DIVERGES: the same as `extern_indirect`, which already builds nothing on a stack: upstream's two differ in whether the global stack
# may be shifted (`ensureGlobalSpace` against `allocGlobalNoShift`, 0 when the space is not there); the value is returned, so there is
# no such answer.
"The value the handle `w` of an interned indirect names in `tab`, for a caller that must not shift the stacks (pl-indirect.c)."
function extern_indirect_no_shift(tab::indirect_table{T}, w::word)::T where {T}
    return extern_indirect(tab, w)
end

# PORT: pl-indirect.c gsize_indirect
# DIVERGES: the size is that of the VALUE the handle names (`_value_cells`, src/pl-prims.jl: the cells swipl lays the value out in,
# its `wsizeofInd` plus the two guard cells), where upstream reads `wsizeofInd(h->header)` of the stored header; an `Int`.
"The cells on the global stack the indirect the handle `w` names in `tab` takes: its size plus the two guards (pl-indirect.c)."
function gsize_indirect(tab::indirect_table{T}, w::word)::Int where {T}
    return _value_cells(tab.values[Int(valTagged(w))])
end

# PORT: pl-trie.c trie_intern_indirect
# DIVERGES: the value `v` of the indirect (a term-interface value) replaces its word; the table is
# set under `lock_arena`, where upstream swaps it in and drops the loser's.
"The handle of the indirect `v` in `tr`'s table: made if `add`, else 0 when it is not there (pl-trie.c)."
function trie_intern_indirect(tr::trie{T}, v::T, add::Bool)::word where {T}
    tab = tr.indirects
    if tab === nothing
        add || return word(0)
        m = lock_arena(tr)
        try
            tab = tr.indirects                                  # another thread may have come first
            if tab === nothing
                tab = new_indirect_table(T)
                MEMORY_RELEASE()                                # COMPARE_AND_SWAP_PTR(&trie->indirects, NULL, newtab): a reader takes no lock
                tr.indirects = tab
            end
        finally
            unlock_children(m)
        end
    end
    return intern_indirect(tab, v, add)
end

# ---- LOOKUP (trie_lookup_abstract, trie_lookup_flat, trie_insert_flat) ----

# ORIGINAL: upstream's `deRef(p)` on a location (pl-data.h), as pl-rec.jl `compile_term_to_heap` does it: a slot (`loc < 0`) holds
# an atom, a compound, a value word or a reference; a cell that holds a numbered trie variable is a final word like an unbound
# variable (`_deref_loc` would take it for no known kind). The result is `(location, word)`; the location is 0 for a slot that
# holds a value itself (nothing to write), and the slot's own (`-i`) when it is a variable, unbound or numbered (S13LV3).
"The dereferenced `(position, word)` of the location `loc` (a global position, or `-i` for slot `i`)."
@inline function trie_deref(ld::PL_local_data{T}, loc::Int)::Tuple{Int, word} where {T}
    if loc < 0
        @label deref
        w = ld.slots[-loc]
        w == SLOT_VALUE && return (0, _side_word(-loc))
        isRef(w) || return (tag(w) == TAG_VAR ? loc : 0, w)      # an unbound local variable: its slot (S13LV3)
        if storage(w) == STG_LOCAL                               # a reference to a slot: deRef goes on there (S13LVFOL)
            loc = -unRef(w)
            @goto deref
        end
        p = unRef(w)
        w = ld.gstack[p]
    else
        p = loc
        w = ld.gstack[p]
    end
    while isRef(w)
        p = unRef(w)
        w = ld.gstack[p]
    end
    return (p, w)
end

# ORIGINAL: whether `w` is an indirect (pl-data.h `isIndirect`), as the kernel's words keep them (a value-table word or a slot's side word).
"Whether the dereferenced word `w` is an indirect: a value-table word or a side word."
@inline is_indirect_word(w::word)::Bool = _is_vword(w) || _is_side_word(w)

# PORT: pl-trie.c trie_lookup_abstract
# DIVERGES: `k` is a location (a slot `-i` or a global position) and the dereference is `trie_deref`; the result is
# `(rc, node id)` with `rc` 1 (true), 0 (false), TRIE_ABSTRACTED, TRIE_LOOKUP_CYCLIC; `vars` receives the (dereferenced) locations of the
# variables, or is `nothing`; an unbound slot's location is the slot itself (`-i`), numbered and restored like a cell (S13LV3);
# `abstract` is `abstraction`. An ATTRIBUTED VARIABLE is upstream's O_TRIE_ATTVAR branch (defined at the pin, pl-incl.h:256, TR3): it
# is numbered like a variable, its cell is overwritten with `consTagged(n, TAGEX_TRIE_ATTVAR)`, BOTH its location and the location of its
# attribute list go into `vars` (a pair), and the attribute list is walked as a compound (`pushWorkCellAgenda_P0!`) that ends with
# the keys POP and `consTagged(n, TAGEX_TRIE_ATTVAR_END)`; `attvars` is upstream's `attvar_mark` buffer, a vector of
# `(compound depth, attvar location)` made on the first attributed variable. TRIE_LOOKUP_CONTAINS_ATTVAR is never returned
# (upstream returns it only without O_TRIE_ATTVAR).
"""
    trie_lookup_abstract(ld, tr, node, k, add, abstraction, vars) -> (rc, node)

Look up the term at location `k` in `tr` from node `node` (0: the root) and give the leaf node it is represented by; `add` adds it
when it is not there. Variables are numbered and bound to their number while the lookup runs (pl-trie.c).
"""
function trie_lookup_abstract(
    ld::PL_local_data{T}, tr::trie{T}, node::Int, k::Int, add::Bool,
    abstraction::Union{Nothing, size_abstract}, vars::Union{Nothing, Vector{Int}}
)::Tuple{Int, Int} where {T}
    var_number = 0
    rc = 1
    compounds = 0                                               # nesting depth
    from_depth = 1
    sz = typemax(Int)
    aleft = typemax(Int)
    attvars::Union{Nothing, Vector{Tuple{Int, Int}}} = nothing  # upstream's attvar_mark buffer
    vl = vars === nothing ? Int[] : vars
    v0 = length(vl)

    tr.lookups += 1
    node == 0 && (node = 1)
    if abstraction !== nothing
        from_depth = abstraction.from_depth
        sz = abstraction.size
    end

    agenda = initCellAgenda_P(1, k)
    while node != 0
        l, popn = nextCellAgenda_P!(agenda)
        l == 0 && popn == 0 && break
        if popn > 0
            compounds -= popn
            if compounds > 0
                node = follow_node(tr, node, TRIE_KEY_POP(popn), add, ld)
                node == 0 && break
                if attvars !== nothing && !isempty(attvars) && attvars[end][1] == compounds
                    w = consTagged(
                        valTagged(ld.gstack[attvars[end][2]]), TAGEX_TRIE_ATTVAR_END
                    )
                    pop!(attvars)
                    node = follow_node(tr, node, w, add, ld)        # finished the attvar
                    node == 0 && break
                end
                continue
            else
                if attvars !== nothing && !isempty(attvars) && attvars[end][1] == compounds
                    w = consTagged(
                        valTagged(ld.gstack[attvars[end][2]]), TAGEX_TRIE_ATTVAR_END
                    )
                    node = follow_node(tr, node, TRIE_KEY_POP(popn), add, ld)
                    node == 0 || (node = follow_node(tr, node, w, add, ld))
                end
                break                                           # finished toplevel
            end
        end

        if compounds == from_depth
            aleft = sz
        end

        p, w = trie_deref(ld, l)
        isvar = false
        if tag(w) == TAG_VAR
            isvar = isVar(w)
            isvar || (node = follow_node(tr, node, w, add, ld))     # a numbered variable
        elseif isAttVar(w)
            if tagex(w) != TAGEX_TRIE_ATTVAR                    # the first encounter: open the attvar
                ap = valPtr(w)                                  # valPAttVar(w): the attribute list
                var_number += 1
                push!(vl, p)
                push!(vl, ap)
                w = consTagged(var_number, TAGEX_TRIE_ATTVAR)
                ld.gstack[p] = w
                node = follow_node(tr, node, w, add, ld)
                if node != 0
                    attvars === nothing && (attvars = Tuple{Int, Int}[])
                    push!(attvars, (compounds, p))
                    compounds += 1
                    pushWorkCellAgenda_P0!(agenda, 1, ap)
                end
            else                                                # a shared attvar
                node = follow_node(tr, node, w, add, ld)
            end
        elseif _is_gcompound(w)
            if aleft == 0
                rc = TRIE_ABSTRACTED
                isvar = true                                    # goto add_var
            else
                f = valPtr(w)
                fd = ld.gstack[f]
                arity = arityFunctor(ld.functors, fd)
                aleft != typemax(Int) && (aleft -= 1)
                compounds += 1
                if compounds == 1000 && add && !is_acyclic_cells(ld, l)
                    rc = TRIE_LOOKUP_CYCLIC
                    prune_error(_query_gd(ld), tr, node, ld)
                    node = 0
                else
                    node = follow_node(tr, node, fd, add, ld)
                    pushWorkCellAgenda_P!(agenda, arity, f + 1)
                end
            end
        elseif is_indirect_word(w)
            i = trie_intern_indirect(tr, _indirect_value(ld, w), add)
            node = i != 0 ? follow_node(tr, node, i, add, ld) : 0
        else
            node = follow_node(tr, node, w, add, ld)
        end

        if isvar                                                # add_var:
            var_number += 1
            push!(vl, p == 0 ? l : p)
            w2 = consTagged(var_number, TAGEX_VAR)
            tag(w) == TAG_VAR && _loc_store!(ld, p, w2)         # *p = w2, a cell or a slot (S13LV3); otherwise abstracted
            node = follow_node(tr, node, w2, add, ld)
        end
    end
    clearCellAgenda_P!(agenda)

    i = v0 + 1                                                  # restore the variables (an attvar's entry is followed by its attributes')
    while i <= length(vl)
        vp = vl[i]                                              # a cell, or the root's slot (S13LV3)
        c = _loc_word(ld, vp)
        if tag(c) == TAG_VAR
            _loc_store!(ld, vp, word(0))                        # setVar(*vp)
        elseif tagex(c) == TAGEX_TRIE_ATTVAR
            i += 1
            ld.gstack[vp] = consPtr(vl[i], TAG_ATTVAR | STG_GLOBAL)     # consAttVar(ap)
        end
        i += 1
    end
    vars === nothing && empty!(vl)
    if rc > 0 && node == 0
        rc = 0
    end
    return (rc, node)
end

# PORT: pl-trie.c follow_node_add
# `@constprop :none` as `_err_functor` (src/pl-error.jl): a new node can raise a resource error, which leads here again.
"As `follow_node` with `add` true, the lookup first (pl-trie.c)."
Base.@constprop :none @inline function follow_node_add(
    tr::trie{T}, nid::Int, key::word, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Int where {T}
    child = get_child(tr, nid, key)
    child != 0 && return child
    return insert_child(tr, nid, key, ld)
end

# PORT: pl-trie.c trie_lookup_flat
# DIVERGES: the arguments are the locations `argv` (upstream: a `Word` to the argument array); `start` and the result are node ids
# (0: NULL), the result is `(rc, start node, node)` with `rc` 1 (true), 0 (false) or TRIE_LOOKUP_NOT_FLAT; the database and the
# local data are arguments (the names of the module and of the predicate, the functors); `vars` is the buffer of the dereferenced
# locations of the variables, the numbering is the position in it.
"""
    trie_lookup_flat(gd, ld, tr, start, def, argv, vars) -> (rc, start, node)

Look up `M:Head` of the predicate `def` with the argument locations `argv` in `tr` without creating anything; only flat calls (pl-trie.c).
"""
function trie_lookup_flat(
    gd::PL_global_data{T}, ld::PL_local_data{T}, tr::trie{T}, start::Int,
    def::Definition{T}, argv::Vector{Int}, vars::Vector{Int}
)::Tuple{Int, Int, Int} where {T}
    arity = def.arity
    tr.lookups += 1
    node = start
    if node == 0
        colon = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2)
        mname = _atom_word!(ld, gd.modules[def.module_].atom)
        (node = get_child(tr, 1, colon)) == 0 && return (0, start, 0)
        (node = get_child(tr, node, mname)) == 0 && return (0, start, 0)
        if arity > 0
            fw = lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), arity)
            (node = get_child(tr, node, fw)) == 0 && return (0, start, 0)
        end
        start = node
    end

    if arity == 0
        (node = get_child(tr, node, _atom_word!(ld, def.name))) == 0 && return (0, start, 0)
    else
        for i in 1:arity
            p, w = trie_deref(ld, argv[i])
            if tag(w) == TAG_VAR
                n = 0
                for j in eachindex(vars)
                    if vars[j] == p
                        n = j
                        break
                    end
                end
                if n == 0
                    push!(vars, p)
                    n = length(vars)
                end
                w = consTagged(n, TAGEX_VAR)
            elseif isAttVar(w) || _is_gcompound(w)
                return (TRIE_LOOKUP_NOT_FLAT, start, 0)
            elseif is_indirect_word(w)
                w = trie_intern_indirect(tr, _indirect_value(ld, w), false)
                w == 0 && return (0, start, 0)
            end
            (node = get_child(tr, node, w)) == 0 && return (0, start, 0)
        end
    end
    return (1, start, node)
end

# PORT: pl-trie.c FLAT_MAX_VARS
"The most variables `trie_insert_flat` numbers (pl-trie.c)."
const FLAT_MAX_VARS = 32
# PORT: pl-trie.c FLAT_MAX_ARGS
"The arguments `trie_insert_flat` dereferences once (pl-trie.c)."
const FLAT_MAX_ARGS = 16

# PORT: pl-trie.c trie_insert_flat
# DIVERGES: `k` is a location; the result is `(rc, node)` with `rc` 1 (true), 0 (false) or TRIE_LOOKUP_NOT_FLAT. A cell that holds
# a variable is bound to its number meanwhile and restored at the end, as upstream (the vector of the variables is local).
"""
    trie_insert_flat(ld, tr, k) -> (rc, node)

Insert the flat term at location `k` (an atom, or a compound whose arguments are atomic or plain variables) into `tr` (pl-trie.c).
"""
function trie_insert_flat(
    ld::PL_local_data{T}, tr::trie{T}, k::Int
)::Tuple{Int, Int} where {T}
    _, w = trie_deref(ld, k)
    if isAtomW(w)
        tr.lookups += 1
        node = follow_node_add(tr, 1, w, ld)
        node == 0 && return (0, 0)
        return (1, node)
    end
    _is_gcompound(w) || return (TRIE_LOOKUP_NOT_FLAT, 0)

    f = valPtr(w)
    fd = ld.gstack[f]
    arity = arityFunctor(ld.functors, fd)
    args = Tuple{Int, word}[]                                   # the first FLAT_MAX_ARGS arguments, dereferenced once
    nvars = 0
    for i in 1:arity                                            # verify it is flat
        p, aw = trie_deref(ld, f + i)
        i <= FLAT_MAX_ARGS && push!(args, (p, aw))
        if tag(aw) == TAG_VAR
            (nvars += 1) > FLAT_MAX_VARS && return (TRIE_LOOKUP_NOT_FLAT, 0)
        elseif isAttVar(aw) || _is_gcompound(aw)
            return (TRIE_LOOKUP_NOT_FLAT, 0)
        end
    end

    tr.lookups += 1
    node = follow_node_add(tr, 1, fd, ld)
    vars = Int[]
    i = 1
    while node != 0 && i <= arity
        if i <= FLAT_MAX_ARGS
            p, aw = args[i]
        else
            p, aw = trie_deref(ld, f + i)
        end
        w = p > 0 ? ld.gstack[p] : aw                           # a variable numbered meanwhile
        if tag(w) == TAG_VAR
            if isVar(w)
                push!(vars, p)
                w = consTagged(length(vars), TAGEX_VAR)
                ld.gstack[p] = w
            end
        elseif is_indirect_word(w)
            w = trie_intern_indirect(tr, _indirect_value(ld, w), true)
            if w == 0
                node = 0
                break
            end
        end
        node = follow_node_add(tr, node, w, ld)
        i += 1
    end

    for p in vars
        ld.gstack[p] = word(0)
    end
    node == 0 && return (0, 0)
    return (1, node)
end

# PORT: pl-trie.c is_ground_trie_node
# DIVERGES: the trie is an argument (nodes are ids).
"Whether the path from the root to node `nid` holds no variable key (pl-trie.c)."
function is_ground_trie_node(tr::trie{T}, nid::Int)::Bool where {T}
    while tr.nodes[nid].parent != 0
        tx = tagex(tr.nodes[nid].key)
        (tx == TAGEX_VAR || tx == TAGEX_TRIE_ATTVAR) && return false
        nid = tr.nodes[nid].parent
    end
    return true
end

# PORT: pl-trie.c map_trie_node
# DIVERGES: `map(tr, id, ctx)` returns `nothing` to go on, any other value stops and is returned (upstream: `map(node, ctx)` returning NULL
# or a pointer); nodes are ids. A caller inside the engine's recursive group (docs/architecture.md, "The recursive group") passes a named
# function and a `ctx` whose type is in its own signature: a closure's type is new at each call site, and inference widens a new type
# in a recursive call, which loses the term type of everything below it (JET; see `update_subsuming_answers`).
"Call `map(tr, id, ctx)` for node `nid` and its descendants, until it returns a value other than `nothing`, which is returned (pl-trie.c)."
function map_trie_node(tr::trie{T}, nid::Int, map::F, ctx::C) where {T, F <: Function, C}
    while true
        children = load_children(tr, nid)
        rc = map(tr, nid, ctx)
        rc === nothing || return rc
        children == 0 && return nothing
        if is_single_child(children)
            nid = single_child(children)
        else
            it = init_child_iter(nid)
            while true
                n2, _ = next_child!(tr, it)
                n2 == 0 && return nothing
                rc = map_trie_node(tr, n2, map, ctx)
                rc === nothing || return rc
            end
        end
    end
end

# ORIGINAL: `map_trie_node` for a map function without a context (upstream passes NULL, or here the closure holds what it needs): the
# function itself is the context.
"Call `map(tr, id)` for node `nid` and its descendants, until it returns a value other than `nothing`, which is returned."
map_trie_node(tr::trie{T}, nid::Int, map::F) where {T, F <: Function} =
    map_trie_node(tr, nid, _map_without_context, map)

# ORIGINAL: the map function of the form above.
"Call `map(tr, id)`: a map function without a context, passed as the context of `map_trie_node`."
@inline _map_without_context(tr::trie{T}, nid::Int, map::F) where {T, F <: Function} =
    map(tr, nid)

# PORT: pl-trie.c trie_stats
"What `stat_trie` counts (pl-trie.c `trie_stats`): the bytes upstream's trie takes, its nodes, its hashed blocks and its values."
mutable struct trie_stats
    bytes::Int
    nodes::Int
    hashes::Int
    values::Int
end

# PORT: pl-trie.c stat_node
# DIVERGES: a function of the trie and the node id; `stats` is the context; the sizes are upstream's (`SIZEOF_TRIE_NODE`, `sizeof_block`).
"Count node `nid` in `stats` (pl-trie.c `stat_node`); `nothing` (go on)."
function stat_node(stats::trie_stats, tr::trie{T}, nid::Int)::Nothing where {T}
    n = tr.nodes[nid]
    children = n.children
    stats.nodes += 1
    (n.flags & TN_CHUNKED) == 0 && (stats.bytes += SIZEOF_TRIE_NODE)   # chunks are added by stat_trie
    n.value != 0 && (n.flags & TN_PRIMARY) != 0 && (stats.values += 1)
    if children != 0 && !is_single_child(children)
        b = block_at(tr, children_block_id(children))
        stats.bytes += sizeof_block(b)
        b.index_bits != 0 && (stats.hashes += 1)
    end
    return nothing
end

# PORT: pl-trie.c stat_trie
# DIVERGES: the bytes are upstream's, from its sizes (the records here are not that big); the database is an argument (`release_trie`);
# returns the statistics (upstream fills `*stats`).
"The statistics of `tr` (pl-trie.c `stat_trie`): the bytes of upstream's trie, nodes, hashed blocks and values."
function stat_trie(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::trie_stats where {T}
    stats = trie_stats(SIZEOF_TRIE - SIZEOF_TRIE_NODE, 0, 0, 0)

    acquire_trie(tr)                                            # another thread may delete nodes
    map_trie_node(tr, 1, (t, id) -> stat_node(stats, t, id))
    if (tr.flags & TRIE_CONCURRENT) == 0
        c = tr.chunks
        while c !== nothing
            stats.bytes += Int(c.bytes)
            c = c.next
        end
    end
    release_trie(gd, tr, ld)

    return stats
end

# PORT: pl-trie.c trie_table_size
# DIVERGES: the clause's size is `sizeofClause` (positions) in bytes, 8 per position; its reference is the one `compile_trie`
# kept (`clause_cref`), upstream's `clause_clref(dbref)`.
"The bytes upstream's answer trie `tr` takes, with its compiled clause, for an estimate of the memory abolishing it frees (pl-trie.c)."
function trie_table_size(tr::trie{T})::Int where {T}
    size = SIZEOF_TRIE + tr.node_count * SIZEOF_TRIE_NODE
    cref = tr.clause_cref                                       # (dbref=atrie->clause) && dbref != ATOM_fail: clause_clref(dbref)
    if cref !== nothing
        size += 8 * sizeofClause(length(cref.clause.codes))     # sizeofClause(cref->value.clause->code_size)
    end
    return size
end

# ---- THE TRIE BLOB (trie_symbol, symbol_trie, get_trie, trie_error) ----

# PORT: pl-trie.c initTries
# DIVERGES: two methods, as the database is made in two halves: this one, with the database's atom table, registers the blob
# type, called by the database's constructor in pl-setup.c's order; the method with `gd` is the tail (the two procedures of
# trie_gen_compiled/2,3), called by `setupProlog` once the database exists. The mutex stripes are made with the database (`tries_stripes`).
"Register the trie blob type in `atoms` (pl-trie.c `initTries`)."
function initTries!(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, trie_blob)
    return nothing
end

# PORT: pl-trie.c initTries
# (swipl-devel 18168e62, src/pl-trie.c:5233-5243: the tail) `PL_predicate(..., "system")` is the system module's
# `lookupProcedure`, as `initBuildIns!`'s LOOKUPPROC.
"Make system:trie_gen_compiled/2,3 run the shared `S_TRIE_GEN` supervisor (pl-trie.c `initTries`, its tail)."
function initTries!(gd::PL_global_data{T})::Nothing where {T}
    m = MODULE_system(gd)
    proc = lookupProcedure(mk_sym(T, :trie_gen_compiled), 2, m)   # PL_predicate("trie_gen_compiled", 2, "system")
    def = proc.definition
    set(def, P_LOCKED_SUPERVISOR | P_VOLATILE)
    def.codes = gd.code_data.trie_gen                           # SUPERVISOR(trie_gen)
    gd.procedures_trie_gen_compiled2 = proc

    proc = lookupProcedure(mk_sym(T, :trie_gen_compiled), 3, m)   # PL_predicate("trie_gen_compiled", 3, "system")
    def = proc.definition
    set(def, P_LOCKED_SUPERVISOR | P_VOLATILE)
    def.codes = gd.code_data.trie_gen                           # SUPERVISOR(trie_gen)
    gd.procedures_trie_gen_compiled3 = proc
    return nothing
end

# ORIGINAL: the payload of a trie blob (upstream: the pointer to the trie, `PL_BLOB_NOCOPY` data).
"The 8 bytes of a trie blob: the trie's number in `gd.tries`, little-endian."
_trie_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))

# ORIGINAL: upstream's `PL_blob_data(symbol, NULL, &type)` of a trie blob with its type test, as `closure_of_word`.
"The trie the blob atom word `w` names, whatever its magic, or `nothing` when `w` is no trie blob or its trie was destroyed with it."
function trie_of_word(gd::PL_global_data{T}, w::word)::Union{Nothing, trie{T}} where {T}
    at = atomValue(gd.atoms, w)
    at.type === trie_blob || return nothing
    name = at.name
    blob_name_is_null(at.type, length(name), name) && return nothing     # PL_blob_data answers NULL: `PL_free_blob`, `trie_symbol`'s loser
    serial = reinterpret(Int64, name[1:8])[1]
    return trie_entry(gd.tries, Int(serial))
end

# The method of `write_trie_ref` that writes to the stream, as upstream does (pl-trie.c; the marker is on the text-returning
# method below, which `save_trie` calls). It is the body of the `write` slot of `trie_blob`. The `%p` of
# upstream's trie pointer is the trie's number in `gd.tries` (`tr.serial`), printed in hex with `0x` as `%p` does; the database is an
# argument; `aref` is the blob atom WORD; `flags` is unused, as upstream. `Sfprintf` is the port of pl-stream.c's (LEFTROWS14).
"Write the trie blob `aref` as `<trie>(0x...)` to `s` (pl-trie.c `write_trie_ref`); true."
function write_trie_ref(
    gd::PL_global_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    tr = trie_of_word(gd, aref)::trie{T}                        # PL_blob_data(aref, NULL, NULL)
    Sfprintf(s, "<trie>(%p)", tr.serial)
    return true
end

# PORT: pl-trie.c trie_symbol
# DIVERGES: the database is an argument; the trie gets its number in `gd.tries` with its first symbol; the result is the atom
# WORD (`unify_trie` makes the blob term of it). The blob term is recorded in `gd.atom_symbols` with the first symbol: the
# callers put the raw word in term slots, the global stack and node values, and `_atom_value` reads it back from the record
# (the payload of a trie blob holds zero bytes, so it cannot be made from the atom's text).
# SYNC: 10.1.21. `ld` is the calling engine. Without it a private answer trie (`TRIE_LOCAL`) gets, or its symbol becomes, a shared atom, as for a call by
# another thread: only a caller that puts the word on the stacks, or registers it, at once may give `ld`.
"The atom (handle) of `tr`, created on first use (pl-trie.c)."
function trie_symbol(
    gd::PL_global_data{T}, tr::trie{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::word where {T}
    tr.flags & TRIE_LOCAL != 0 && return local_trie_symbol(gd, tr, ld)
    tr.symbol != 0 && return tr.symbol
    bytes = _trie_bytes(trie_serial!(gd, tr))   # a table's trie is registered without a symbol first (TB1)
    w = newSharedBlob(gd.atoms, bytes, length(bytes), trie_blob, nothing)
    _blob_term!(gd.atoms, gd.atom_symbols, T, w)        # once per trie, before `symbol` is set: every holder of the word can read it as a term
    return _trie_symbol_set!(gd, tr, w)
end

# PORT: pl-trie.c local_trie_symbol
# SYNC: 10.1.21
# DIVERGES: the data of the blob is the trie's number, so the vector the atom holds is compared with the number's bytes before `shareLocalBlob`
# tests that the atom still holds that vector; `GET_LD` is the argument `ld`, `nothing` for a caller that is not known to be the owner.
"""
The symbol of a private answer trie (`TRIE_LOCAL`) (pl-trie.c). Its owner creates a local blob without a reference. Another thread, for example one
that follows an IDG edge into the tables of the owner, needs a shared symbol: it promotes the owner's symbol or creates a shared one, which
holds the reference of the trie. Meanwhile the owner's sweep may reclaim the symbol and reuse its slot, so the other thread validates
the atom and tries again. If the trie was destroyed its symbol is `ATOM_nil` and the answer is a discarded blob.
"""
function local_trie_symbol(
    gd::PL_global_data{T}, t::trie{T}, ld::Union{Nothing, PL_local_data{T}}
)::word where {T}
    atoms = gd.atoms
    owner = ld !== nothing && t.alloc_pool === ld.tabling.node_pool

    while true
        symbol = t.symbol

        if symbol == ATOM_nil
            bytes = _trie_bytes(t.serial)
            a = newSharedBlob(atoms, bytes, length(bytes), trie_blob, nothing, ld)
            _blob_term!(atoms, gd.atom_symbols, T, a)
            discardBlob(atoms, a)
            PL_unregister_atom(atoms, a, ld)
            return a
        elseif symbol != 0
            owner && return symbol
            name = fetchAtomArray(atoms, indexAtom(symbol)).name
            if name == _trie_bytes(t.serial) &&
                shareLocalBlob(atoms, symbol, trie_blob, name, ld) && t.symbol == symbol
                return symbol
            end
            GC.safepoint()
        else                                            # see release_local_trie()
            bytes = _trie_bytes(trie_serial!(gd, t))
            a = if owner
                newLocalBlob(atoms, bytes, length(bytes), trie_blob, nothing, ld)
            else
                newSharedBlob(atoms, bytes, length(bytes), trie_blob, nothing, ld)
            end
            _blob_term!(atoms, gd.atom_symbols, T, a)   # before `symbol` is set, as in `trie_symbol`

            _trie_symbol_cas!(gd, t, word(0), a) && return a
            discardBlob(atoms, a)
            owner || PL_unregister_atom(atoms, a, ld)   # the reference of the trie
        end
    end
end

# ORIGINAL: `COMPARE_AND_SWAP_ATOM(&trie->symbol, old, new)`: `symbol` is a plain field, so the test and the store are one step under the lock of
# `gd.tries`. A release hook takes that lock: nothing that makes or releases an atom runs under it.
"Make `new` the symbol of `tr` if it is `old`; whether it was."
function _trie_symbol_cas!(
    gd::PL_global_data{T}, tr::trie{T}, old::word, new::word
)::Bool where {T}
    lock(gd.tries.lock)
    try
        tr.symbol == old || return false
        tr.symbol = new
        return true
    finally
        unlock(gd.tries.lock)
    end
end

# ORIGINAL: the compare-and-swap of `trie_symbol` (`symbol` is a plain field: the test and the store are one step under the lock of `gd.tries`)
# and its loser's branch: the atom `w` of a thread that came second must not destroy the trie when it is reclaimed, so it loses its data.
"Make `w` the symbol of `tr`, or drop `w` if `tr` has one; the symbol."
function _trie_symbol_set!(gd::PL_global_data{T}, tr::trie{T}, w::word)::word where {T}
    lock(gd.tries.lock)
    try
        if tr.symbol == 0                               # COMPARE_AND_SWAP_ATOM(&trie->symbol, 0, a)
            tr.symbol = w
            return w
        end
    finally
        unlock(gd.tries.lock)
    end
    discardBlob(gd.atoms, w)                            # SYNC: 10.1.21
    PL_unregister_atom(gd.atoms, w)                     # PL_unregister_atom(a)
    return tr.symbol
end

# PORT: pl-trie.c symbol_trie
# DIVERGES: the atom word is the argument; `nothing` is NULL.
"The live trie the atom word `symbol` names, or `nothing` (pl-trie.c)."
function symbol_trie(gd::PL_global_data{T}, symbol::word)::Union{Nothing, trie{T}} where {T}
    t = trie_of_word(gd, symbol)
    (t !== nothing && t.magic == TRIE_MAGIC) && return t
    return nothing
end

# PORT: pl-trie.c unify_trie
"Unify the term reference `t` with the symbol of `tr` (pl-trie.c)."
function unify_trie(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, tr::trie{T}
)::Bool where {T}
    a = _blob_term!(gd.atoms, gd.atom_symbols, T, trie_symbol(gd, tr, ld))
    return PL_unify_atomic(ld, t, a)
end

# PORT: pl-trie.c get_trie
# DIVERGES: returns the trie or `nothing` after the error (upstream: a Bool and `*tp`); the database and the local data
# are arguments.
"The trie in `t`; else raise `type_error(trie, T)`, or `existence_error(trie, T)` for a destroyed one, and `nothing` (pl-trie.c)."
function get_trie(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, trie{T}} where {T}
    a = PL_get_atom(ld, t)
    tr = (a === nothing || !is_blob(a)) ? nothing : trie_of_word(gd, blob_handle(a))
    if tr !== nothing
        tr.magic == TRIE_MAGIC && return tr
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :trie), t)
    else
        PL_type_error(ld, "trie", t)
    end
    return nothing
end

# PORT: pl-trie.c get_trie_noex
# DIVERGES: returns the trie or `nothing` (upstream: a Bool and `*tp`).
"The trie in `t`, whatever its magic, or `nothing`; no error (pl-trie.c)."
function get_trie_noex(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, trie{T}} where {T}
    a = PL_get_atom(ld, t)
    (a === nothing || !is_blob(a)) && return nothing
    return trie_of_word(gd, blob_handle(a))
end

# PORT: pl-trie.c trie_error
"Raise the error for the lookup result `rc` on `culprit`; false (pl-trie.c)."
function trie_error(ld::PL_local_data{T}, rc::Int, culprit::term_t)::Bool where {T}
    if rc == TRIE_LOOKUP_CONTAINS_ATTVAR
        return PL_type_error(ld, "free_of_attvar", culprit)
    elseif rc == TRIE_LOOKUP_CYCLIC
        return PL_type_error(ld, "acyclic_term", culprit)
    end
    return false
end

# PORT: pl-trie.c trie_trie_error
"As `trie_error` with the symbol of `tr` as the culprit (pl-trie.c)."
function trie_trie_error(
    gd::PL_global_data{T}, ld::PL_local_data{T}, rc::Int, tr::trie{T}
)::Bool where {T}
    t = PL_new_term_ref(ld)
    return t != 0 &&
           PL_put_atom(
               ld, t, _blob_term!(gd.atoms, gd.atom_symbols, T, trie_symbol(gd, tr, ld))
           ) &&
           trie_error(ld, rc, t)
end

# ---- THE VALUES (isRecord, intern_value, equal_value, unify_value, put_trie_value, set_trie_value, trie_delete) (part B) ----

# PORT: pl-trie.c isRecord
# DIVERGES: upstream tells a record (a pointer) from an atom or a tagged integer by the low two bits of the word being 0 (an atom
# and an integer have a nonzero tag there); a record is a slot of `tr.records` here and its word is `index << 2` (index >= 1), so the
# same test holds. 0 is "no value" and is never asked. (swipl-devel af9e2e7e, bb4ccf71, tests `(w & 0x7) == 0 && !isAtom(w)`: its records are
# 8-aligned pointers; this word is `index << 2`, so the 3-bit test would drop every odd slot. The atom, integer and pointer-integer words
# keep a nonzero tag in the low two bits (TAG_ATOM 5, TAG_INTEGER 3 with either the storage or the variant bit above), so 0x3 stays right.)
"Whether the node value word `w` is a record (pl-trie.c `isRecord`)."
@inline isRecord(w::word)::Bool = (w & word(0x3)) == 0

# ORIGINAL: the recorded value `r` kept in `tr` (upstream keeps the pointer in the node); its value word.
"Keep the record `r` in `tr`; its value word `index << 2`."
function new_record_value!(tr::trie{T}, r::record{T})::word where {T}
    m = lock_arena(tr)
    try
        if isempty(tr.free_records)
            push!(tr.records, r)
            idx = length(tr.records)
        else
            idx = pop!(tr.free_records)
            tr.records[idx] = r
        end
        return word(idx) << 2
    finally
        unlock_children(m)
    end
end

# ORIGINAL: the record a value word `w` stands for.
"The record of the value word `w` of `tr` (an `isRecord` word)."
function record_of_value(tr::trie{T}, w::word)::record{T} where {T}
    r = tr.records[Int(w >> 2)]
    r === nothing && error("record_of_value: the record of value word $w is erased")
    return r
end

# ORIGINAL: upstream's `PL_erase(word2ptr(record_t, value))` of a node value; the slot is free again.
"Erase the record of the value word `w` of `tr` (`PL_erase`)."
function erase_value!(gd::PL_global_data{T}, tr::trie{T}, w::word)::Nothing where {T}
    idx = Int(w >> 2)
    m = lock_arena(tr)
    r = try
        x = tr.records[idx]
        if x !== nothing
            tr.records[idx] = nothing
            push!(tr.free_records, idx)
        end
        x
    finally
        unlock_children(m)
    end
    r === nothing || PL_erase(gd, r)
    return nothing
end

# PORT: pl-trie.c intern_value
# DIVERGES: the database's `ld` and the trie are arguments (a record lives in `tr.records`); `value` 0 is upstream's NULL (a set: the
# reserved atom `trienode`, the atom word the reserved symbol has in every database); the dereference is `trie_deref`.
"The value word for the term `value` (0: none): an atom or a tagged integer is its own word, anything else a record of `tr` (pl-trie.c)."
function intern_value(ld::PL_local_data{T}, tr::trie{T}, value::term_t)::word where {T}
    if value != 0
        _, w = trie_deref(ld, -(value + 1))
        (isAtomW(w) || isTaggedIntW(w)) && return w
        return new_record_value!(tr, PL_record(ld, value))
    end
    return _atom_word!(ld, mk_reserved_symbol(T, :trienode))
end

# PORT: pl-trie.c equal_value
# DIVERGES: the trie is an argument (it holds the records); `variantRecords` compares the codes.
"Whether the node values `v1` and `v2` of `tr` are equal: the same word, or two variant records (pl-trie.c)."
function equal_value(tr::trie{T}, v1::word, v2::word)::Bool where {T}
    v1 == v2 && return true
    if isRecord(v1) && isRecord(v2)
        return variantRecords(record_of_value(tr, v1), record_of_value(tr, v2))
    end
    return false
end

# PORT: pl-trie.c unify_value
# DIVERGES: the value of a variant table node (`isTriePtrValue`, TB1) is unified with the symbol of the answer trie it names (found
# by number in `tr.registry`); the reserved atom `trienode` is the reserved symbol (its symbol is not cached by a database that
# never made the word).
"Unify the term reference `t` with the node value `value` of `tr` (pl-trie.c)."
function unify_value(
    ld::PL_local_data{T}, tr::trie{T}, t::term_t, value::word
)::Bool where {T}
    isTriePtrValue(value) &&
        return unify_trie(_query_gd(ld), ld, t, valueTriePtr(tr.registry, value))
    if !isRecord(value)
        v = if value == ATOM_trienode
            mk_reserved_symbol(T, :trienode)
        else
            (isAtomW(value) ? _atom_value(ld, value) : _value_term(ld, value))
        end
        return PL_unify_atomic(ld, t, v)
    end
    t2 = PL_new_term_ref(ld)
    return t2 != 0 && PL_recorded(ld, record_of_value(tr, value), t2) && PL_unify(ld, t, t2)
end

# PORT: pl-trie.c put_trie_value
# DIVERGES: the node is a node id of `tr`; `*valTermRef(t) = node->value` is the slot's word.
"Put the value of node `nid` of `tr` into the term reference `t` (pl-trie.c)."
function put_trie_value(
    ld::PL_local_data{T}, tr::trie{T}, t::term_t, nid::Int
)::Bool where {T}
    v = tr.nodes[nid].value
    if !isRecord(v)
        ld.slots[t + 1] = v
        return true
    end
    return PL_recorded(ld, record_of_value(tr, v), t)
end

# PORT: pl-trie.c set_trie_value_word
# DIVERGES: node id.
"Give node `nid` of `tr` the value word `val`; whether the value changed (pl-trie.c)."
function set_trie_value_word(
    gd::PL_global_data{T}, tr::trie{T}, nid::Int, val::word,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    n = tr.nodes[nid]
    if n.value != 0
        if !equal_value(tr, n.value, val)
            old = n.value
            acquire_key(gd.atoms, val, ld)
            n.value = val
            set(n, TN_PRIMARY)
            release_value(gd, tr, old, ld)
            trie_discard_clause(gd, tr, ld)
            return true
        else
            return false
        end
    else
        acquire_key(gd.atoms, val, ld)
        n.value = val
        set(n, TN_PRIMARY)
        TRIE_COUNT_INC(tr, Val(:value_count))
        trie_discard_clause(gd, tr, ld)
        return true
    end
end

# PORT: pl-trie.c set_trie_value
# DIVERGES: the database and the local data are arguments and the node a node id; a new record that equals the old value is erased as upstream
# does (`PL_erase`).
"Set the value of node `nid` of `tr` to the term `value`; true (pl-trie.c)."
function set_trie_value(
    gd::PL_global_data{T}, ld::PL_local_data{T}, tr::trie{T}, nid::Int, value::term_t
)::Bool where {T}
    val = intern_value(ld, tr, value)
    if !set_trie_value_word(gd, tr, nid, val, ld) && isRecord(val)
        erase_value!(gd, tr, val)
    end
    return true
end

# PORT: pl-trie.c trie_release_value
"Release the value `value` of a node of `tr` (pl-trie.c): see `release_value`."
trie_release_value(
    gd::PL_global_data{T}, tr::trie{T}, value::word,
    ld::Union{Nothing, PL_local_data{T}}=nothing
) where {T} =
    release_value(gd, tr, value, ld)

# PORT: pl-trie.c trie_delete
# DIVERGES: the database is an argument (for `trie_discard_clause`); node id; `prune_node` takes the trie.
# SYNC 11.0.4: a7ed11c0f
# If pruning a private variant table is asked for while it is in use (references > 0, e.g. while tables are abolished from trie_gen/3 on
# the variant trie), TRIE_NEEDS_PRUNE is set and `trie_clean` prunes the trie on the last `release_trie`. Removing the value has already
# released the answer table (`release_variant_table_node`), so no reference to the deleted nodes remains. Not done for answer tries, whose
# deleted nodes may still be in the delay lists of a worklist.
"Delete the value of node `nid` of `tr`: with `prune` the branch leading to it is pruned up to the next node still in use (pl-trie.c)."
function trie_delete(
    gd::PL_global_data{T}, tr::trie{T}, nid::Int, prune::Bool,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    n = tr.nodes[nid]
    if n.value != 0
        (n.flags & TN_PRIMARY) != 0 && TRIE_COUNT_DEC(tr, Val(:value_count))
        clear(n, TN_PRIMARY | TN_SECONDARY)
        if prune && (@atomic tr.references) == 0
            prune_node(gd, tr, nid, ld)
        else
            if prune && (tr.flags & TRIE_ISVARIANT) != 0 &&
                (tr.flags & TRIE_CONCURRENT) == 0
                set(tr, TRIE_NEEDS_PRUNE)                       # prune on last release_trie()
            end
            release_node(gd, tr, nid, ld)
            v = n.value
            if v != 0
                n.value = 0
                release_value(gd, tr, v, ld)
            end
        end
        trie_discard_clause(gd, tr, ld)
    end
    return nothing
end

# PORT: pl-trie.c get_trie_nodes
# DIVERGES: the database and local data are arguments.
"The trie in `t` with its nodes present, or `nothing` after the error (pl-trie.c)."
function get_trie_nodes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, trie{T}} where {T}
    tr = get_trie(gd, ld, t)
    tr === nothing && return nothing
    trie_ensure_nodes(gd, ld, tr) || return nothing
    return tr
end

# PORT: pl-trie.h trie_lookup
# DIVERGES: the result is `(rc, node id)`, see `trie_lookup_abstract`.
"As `trie_lookup_abstract` with no abstraction (pl-trie.h)."
trie_lookup(
    ld::PL_local_data{T}, tr::trie{T}, node::Int, k::Int, add::Bool,
    vars::Union{Nothing, Vector{Int}}
) where {T} = trie_lookup_abstract(ld, tr, node, k, add, nothing, vars)

# ---- UNIFYING A TERM WITH THE KEYS OF A NODE (ukey_state, unify_key, unify_trie_term) (part B) ----

# ORIGINAL (pl-trie.c `ukey_state`, `varinfo`): the state `unify_key` steps. Upstream keeps the argument stack on the engine's
# (`pushArgumentStack`, `aTop`, `a_offset`); the state OWNS its stack here (`astack`: the `(next location, write mode)` pairs upstream
# packs into one word with the `uwrite` bit), so no `destroy_ukey_state` is needed. `ptr` is a location: a global position, or `-(t+1)`
# for the slot of the term reference `t`; `vars` holds the location of numbered variable `i` at index `i` (0: not seen yet; upstream's
# `varinfo.address`; `attrs` is upstream's `varinfo.attributes`, the location of the attributes of a `TAGEX_TRIE_ATTVAR` variable, TR3).
"The state of unifying a term with a sequence of trie keys: the location in the term, the mode, the argument stack and the variables."
mutable struct ukey_state{T}
    tr::trie{T}
    ptr::Int                                                    # where we are in the term (a location)
    write::Bool                                                 # umode == uwrite
    astack::Vector{Tuple{Int, Bool}}                            # the argument stack: (location, write mode) to return to
    vars::Vector{Int}                                           # the location of the numbered variables, 0: unset
    attrs::Vector{Int}                                          # the attvar cell made for a numbered attributed variable, 0: none
end

# PORT: pl-trie.c init_ukey_state as ukey_state
# DIVERGES: the state is made, not initialised in place; `reinit` belongs to the retry loop `unify_trie_term` does not have.
"A new `ukey_state` for `tr` at location `p`, in read mode (pl-trie.c `init_ukey_state`)."
ukey_state(tr::trie{T}, p::Int) where {T} =
    ukey_state{T}(tr, p, false, Tuple{Int, Bool}[], Int[], Int[])

# PORT: pl-trie.c destroy_ukey_state
# (pl-trie.c:3046-3050 at the pin: `discardBuffer(&state->vars); aTop = aBase + state->a_offset;`)
# DIVERGES: the state's variable vectors are emptied, and its own argument stack (upstream's is the engine's, cut back to the height
# `init_ukey_state` saw: here it started empty, so empty is that height). The state is dropped to Julia's collector afterwards; this
# makes it one that holds nothing, and a second call finds it so.
"Discard what a `ukey_state` holds: the variables met and the argument stack (pl-trie.c `destroy_ukey_state`)."
function destroy_ukey_state(st::ukey_state)::Nothing
    empty!(st.vars)                                     # discardBuffer(&state->vars)
    empty!(st.attrs)
    empty!(st.astack)                                   # aTop = aBase + state->a_offset
    return nothing
end

# PORT: pl-trie.c find_var
# DIVERGES: the index is a position in `vars` (and `attrs`), grown with 0 (an unseen variable) up to it; returned as the index.
"Make sure the numbered variable `index` (1..) of `st` has an entry (pl-trie.c `find_var`)."
@inline function find_var!(st::ukey_state, index::Int)::Int
    while length(st.vars) < index
        push!(st.vars, 0)
        push!(st.attrs, 0)
    end
    return index
end

# PORT: pl-trie.c unify_key
# DIVERGES: the argument stack is the state's (`astack`); a functor key allocates with `allocGlobalNoShift` and returns
# GLOBAL_OVERFLOW past the modelled size (G1-D4; the callers `Undo`, make room and retry, as upstream's); a
# variable cell is bound with `_bind_const!` (which trails below the mark bar); an attributed variable met where a functor key must
# make a compound (`assignAttVar` of the new compound: the wakeup is registered), and the keys `TAGEX_TRIE_ATTVAR` and
# `TAGEX_TRIE_ATTVAR_END` (upstream's O_TRIE_ATTVAR branches, TR3), are ported with the attvar made in place of `register_attvar(gp)`
# `gTop += 3` (`allocGlobalCells!` and `register_attvar`; no `hasGlobalSpace(0)`: the stacks grow on demand, the room is
# `allocGlobalNoShift`'s), the dereferenced location of the old term by `_deref_loc` (`!isVar(*p2)` is `k != DU_CELL`) and `unify_ptrs`
# by `unify_ptrs_cells` (a Bool); `assignAttVar` takes the dereferenced location `(k, w, p)`; the table case (`TRIE_ISTABLE`,
# `TrailAssignment` of the cell) is ported as upstream and reached from TB1 on (an attributed variable met by an atom or integer key is
# bound by `bindConst`, which wakes it as `h_const` does);
# an indirect key (TAGEX_INDIRECT_INT, _MPQ since bb4ccf71, _STRING, _FLOAT: af9e2e7e:3287-3290) is `extern_indirect` of the
# trie's table, written by `_vword_at!` in write mode and unified by `_unify_const_loc` in read mode (upstream compares `equalIndirect`); the first occurrence of a variable in read mode records the dereferenced cell
# where it is one, so that a later write-mode `makeRefG` has a global position.
"""
    unify_key(ld, st, key) -> boolex_t

Take one step in unifying a term with a sequence of trie keys: `st.ptr` is where we are in the term and `key` the key of the next node.
`BOOLEX_TRUE`, `BOOLEX_FALSE` or `GLOBAL_OVERFLOW` (pl-trie.c).
"""
function unify_key(ld::PL_local_data{T}, st::ukey_state{T}, key::word)::boolex_t where {T}
    p = st.ptr
    tx = tagex(key)
    if tx == TAGEX_TRIE_RESERVED                                # a pop key
        popn = IS_TRIE_KEY_POP(key)
        @assert popn > 0 "unify_key: a reserved key that pops nothing"
        e = st.astack[end - popn + 1]
        resize!(st.astack, length(st.astack) - popn)
        st.ptr, st.write = e
        return BOOLEX_TRUE
    elseif isFunctor(key)
        arity = arityFunctor(ld.functors, key)
        push!(st.astack, (p > 0 ? p + 1 : p, st.write))
        if st.write
            t = allocGlobalNoShift(ld, arity + 1)
            t == 0 && return GLOBAL_OVERFLOW
            ld.gstack[t] = key
            ld.gstack[p] = consPtr(t, TAG_COMPOUND | STG_GLOBAL)
            st.ptr = t + 1
            return BOOLEX_TRUE
        end
        pp, w = trie_deref(ld, p)
        if isVar(w)
            st.write = true
            t = allocGlobalNoShift(ld, arity + 1)
            t == 0 && return GLOBAL_OVERFLOW
            ld.gstack[t] = key
            _bind_const!(ld, pp, consPtr(t, TAG_COMPOUND | STG_GLOBAL))
            st.ptr = t + 1
            return BOOLEX_TRUE
        elseif isAttVar(w)
            st.write = true
            t = allocGlobalNoShift(ld, arity + 1)
            t == 0 && return GLOBAL_OVERFLOW
            ld.gstack[t] = key                                  # the arguments are fresh variables (allocGlobalCells! made them 0)
            assignAttVar(ld, pp, (DU_WORD, consPtr(t, TAG_COMPOUND | STG_GLOBAL), 0))
            st.ptr = t + 1
            return BOOLEX_TRUE
        elseif _is_gcompound(w)
            f = valPtr(w)
            if ld.gstack[f] == key
                st.ptr = f + 1
                return BOOLEX_TRUE
            end
        end
        return BOOLEX_FALSE
    elseif tx == TAGEX_VAR                                      # a numbered variable
        index = find_var!(st, Int(valTagged(key)))
        if st.write
            if st.vars[index] == 0
                ld.gstack[p] = word(0)                          # setVar
                st.vars[index] = p
            else
                ld.gstack[p] = makeRefG(st.vars[index])
            end
        else
            pp, _ = trie_deref(ld, p)
            if st.vars[index] == 0
                st.vars[index] = pp != 0 ? pp : p
            else
                unify_ptrs_cells(ld, p, st.vars[index]) || return BOOLEX_FALSE
            end
        end
    elseif tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ ||
        tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT
        v = extern_indirect_no_shift(st.tr.indirects::indirect_table{T}, key)    # pl-trie.c :3290
        if st.write
            _vword_at!(ld, v, p)
        else
            _unify_const_loc(ld, p, v) || return BOOLEX_FALSE
        end
        # `isTaggedIntW` holds a pointer integer too (`case TAGEX_PTRINT:`); `w != key` keeps it apart from the plain integer.
    elseif isAtomW(key) || isTaggedIntW(key)
        isAtomW(key) && pushVolatileAtom(ld, key)               # case TAG_ATOM
        if st.write
            ld.gstack[p] = key
        else
            pp, w = trie_deref(ld, p)
            if isVar(w) || isAttVar(w)
                bindConst(ld, pp, key)
            elseif w != key
                return BOOLEX_FALSE
            end
        end
    elseif tx == TAGEX_TRIE_ATTVAR
        index = find_var!(st, Int(valTagged(key)))
        if st.vars[index] == 0                                  # the first occurrence: make the attributed variable
            push!(st.astack, (p > 0 ? p + 1 : p, st.write))
            gp = allocGlobalCells!(ld, 3)                       # the link cell, the attvar cell, the attribute list
            register_attvar(ld, gp)
            ld.gstack[gp + 1] = consPtr(gp + 2, TAG_ATTVAR | STG_GLOBAL)    # consAttVar(&gp[2])
            st.ptr = gp + 2
            st.vars[index] = p
            st.attrs[index] = gp + 1
            if st.write
                ld.gstack[p] = makeRefG(gp + 1)
            else
                st.write = true                                 # wait for the TAGEX_TRIE_ATTVAR_END key
            end
            return BOOLEX_TRUE
        elseif st.write                                         # a later occurrence
            ld.gstack[p] = makeRefG(st.attrs[index])
        else
            unify_ptrs_cells(ld, st.vars[index], p) || return BOOLEX_FALSE
        end
    elseif tx == TAGEX_TRIE_ATTVAR_END
        if !st.write
            index = find_var!(st, Int(valTagged(key)))
            k, w, p2 = _deref_loc(ld, st.vars[index])
            if k != DU_CELL
                if (st.tr.flags & TRIE_ISTABLE) != 0
                    @assert p2 > 0 "unify_key: the value of a table's attributed variable is a cell"
                    TrailAssignment!(ld, p2)
                    ld.gstack[p2] = makeRefG(st.attrs[index])
                else
                    assignAttVar(ld, st.attrs[index], (k, w, p2))
                end
            else
                unify_ptrs_cells(ld, st.attrs[index], st.vars[index]) || return BOOLEX_FALSE
            end
        end
        return BOOLEX_TRUE                                      # consumes no cell of the term
    else
        error("unify_key: not a trie key: $key")
    end
    st.ptr = p > 0 ? p + 1 : p
    return BOOLEX_TRUE
end

# PORT: pl-trie.c unify_trie_term
# DIVERGES: the trie `tr` and the node id `nid` are arguments (upstream finds the trie from the node, `get_trie_from_node`); the
# result is `(rc, parent)` where `parent` is the node the walk stopped at (0: none; upstream's `*parent`); the keys are a `Vector`
# (no 256-word fast buffer); the state is made per pass (upstream's `init_ukey_state(…, reinit)`) and owns its argument stack. The
# retry loop is upstream's (pl-trie.c:2195-2226 at 18168e62; G1-D4: a functor key's cells are `allocGlobalNoShift`'s, which fail past
# the modelled size): `Undo` to the pass's `Mark`, `makeMoreStackSpace` with `ALLOW_GC`, the keys again (collected again: a pass is
# `unify_trie_term_pass`).
# Upstream reads the shared variant table without a lock; here a pass reads its nodes and indirect keys under the shared-table mutex (no Prolog
# runs below: a wakeup is only registered), which is free again when the stacks are collected. An answer trie takes no lock.
"""
    unify_trie_term(ld, tr, nid, term) -> (rc, parent)

Unify the term reference `term` with the term the keys from the root of `tr` to node `nid` represent; for a secondary node
(`TN_SECONDARY`) only the keys up to the nearest primary node, which is `parent` (pl-trie.c).
"""
function unify_trie_term(
    ld::PL_local_data{T}, tr::trie{T}, nid::Int, term::term_t
)::Tuple{Bool, Int} where {T}
    while true                                                  # for(;;)
        m = Mark(ld)                                            # retry: Mark(m);
        rcu, parent = unify_trie_term_pass(ld, tr, nid, term)
        rcu == BOOLEX_TRUE && return (true, parent)
        rcu == BOOLEX_FALSE && return (false, parent)           # rc = false; goto out;
        Undo!(ld, m)                                            # Undo(m);
        makeMoreStackSpace(ld, rcu, ALLOW_GC) || return (false, parent)   # if ( (rc=makeMoreStackSpace(rcu, ALLOW_GC)) ) goto retry;
    end
end

# PORT: pl-trie.c unify_trie_term as unify_trie_term_pass
# DIVERGES: one pass of the retry loop of `unify_trie_term` (see the note above it), under the mutex for the shared variant table.
"One pass of `unify_trie_term`: `BOOLEX_TRUE`, `BOOLEX_FALSE` or the overflow code, and the parent node (pl-trie.c)."
function unify_trie_term_pass(
    ld::PL_local_data{T}, tr::trie{T}, nid::Int, term::term_t
)::Tuple{boolex_t, Int} where {T}
    shared_variants = TRIE_ISSHARED | TRIE_ISVARIANT
    (tr.flags & shared_variants) != shared_variants &&
        return unify_trie_term_nolock(ld, tr, nid, term)
    gd = _query_gd(ld)
    lock(gd.tabling_cvar)
    try
        return unify_trie_term_nolock(ld, tr, nid, term)
    finally
        unlock(gd.tabling_cvar)
    end
end

# PORT: pl-trie.c unify_trie_term as unify_trie_term_nolock
# DIVERGES: the body of the loop of `unify_trie_term` (see the note above it).
"As `unify_trie_term_pass`; takes no lock (pl-trie.c)."
function unify_trie_term_nolock(
    ld::PL_local_data{T}, tr::trie{T}, nid::Int, term::term_t
)::Tuple{boolex_t, Int} where {T}
    keys = word[]
    parent = 0
    is_secondary = (tr.nodes[nid].flags & TN_SECONDARY) != 0
    n = nid
    while tr.nodes[n].parent != 0
        nd = tr.nodes[n]
        if is_secondary && (nd.flags & TN_PRIMARY) != 0
            parent = n
            break
        end
        push!(keys, nd.key)
        n = nd.parent
    end

    st = ukey_state(tr, -(term + 1))                            # init_ukey_state(&ustate, trie_ptr, valTermRef(term), …)
    rcu = BOOLEX_TRUE
    for i in length(keys):-1:1
        rcu = unify_key(ld, st, keys[i])
        rcu != BOOLEX_TRUE && break
    end
    destroy_ukey_state(st)                                      # destroy_ukey_state(&ustate);
    return (rcu, parent)
end

# ---- THE PREDICATES (pl-trie.c PRED_IMPLs of TR1) (part B) ----

# PORT: pl-trie.c trie_insert
# DIVERGES: the database and the local data are arguments; `Value` is a term reference or 0 (upstream's NULL); the result is
# `(inserted, node id)` (upstream: the bool and `*nodep`); `abstraction` is the `size_abstract` or `nothing`; the permission errors
# are `PL_error` with `ERR_PERMISSION`; a new
# record that equals the old value is erased as upstream does (`PL_erase`).
"""
    trie_insert(gd, ld, Trie, Key, Value, update, abstraction) -> (inserted, node)

Add the term `Key` with the optional `Value` (0: none) to the trie `Trie` and give the node; with `update` an existing different value
is replaced, else it is a permission error (pl-trie.c).
"""
function trie_insert(
    gd::PL_global_data{T}, ld::PL_local_data{T}, Trie::term_t, Key::term_t, Value::term_t,
    update::Bool, abstraction::Union{Nothing, size_abstract}
)::Tuple{Bool, Int} where {T}
    tr = get_trie_nodes(gd, ld, Trie)
    tr === nothing && return (false, 0)

    if (tr.flags & (TRIE_ISMAP | TRIE_ISSET)) == 0
        set(tr, Value != 0 ? TRIE_ISMAP : TRIE_ISSET)
    elseif (Value != 0 && (tr.flags & TRIE_ISMAP) == 0) ||
        (Value == 0 && (tr.flags & TRIE_ISSET) == 0)
        PL_error(ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :insert), mk_sym(T, :trie), Trie)
        return (false, 0)
    end

    rc, nid = trie_lookup_abstract(ld, tr, 0, -(Key + 1), true, abstraction, nothing)
    rc == 1 || return (trie_error(ld, rc, Key), 0)

    val = intern_value(ld, tr, Value)
    n = tr.nodes[nid]
    if n.value != 0
        if update
            if !equal_value(tr, n.value, val)
                old = n.value
                acquire_key(gd.atoms, val, ld)
                n.value = val
                set(n, TN_PRIMARY)
                release_value(gd, tr, old, ld)
                trie_discard_clause(gd, tr, ld)
            elseif isRecord(val)
                erase_value!(gd, tr, val)
            end
            return (true, nid)
        else
            if !equal_value(tr, n.value, val)
                PL_error(
                    ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :modify), mk_sym(T, :trie_key),
                    Key
                )
            end
            isRecord(val) && erase_value!(gd, tr, val)
            return (false, nid)
        end
    end
    acquire_key(gd.atoms, val, ld)
    n.value = val
    set(n, TN_PRIMARY)
    TRIE_COUNT_INC(tr, Val(:value_count))
    trie_discard_clause(gd, tr, ld)
    return (true, nid)
end

# ORIGINAL: the node handle `trie_insert/4` gives and `trie_term/2` takes. Upstream's handle is the node POINTER
# (`PL_unify_pointer`); the kernel has no `PL_unify_pointer` and a node is an id in `tr.nodes`, so the handle is the integer
# `(trie's serial << 32) | node id`.
"The integer handle of node `nid` of `tr` (`trie_insert/4`, `trie_term/2`)."
function trie_node_handle(tr::trie{T}, nid::Int)::Int where {T}
    return (tr.serial << 32) | nid
end

# PORT: pl-trie.c trie_new as pl_trie_new1_va
# (PRED_IMPL("trie_new", 1, trie_new, 0))
# DIVERGES: the trie lives as long as its atom, as upstream; `gd.tries` forgets it when the collector releases the atom.
"`trie_new(-Trie)`: create a new trie (pl-trie.c)."
function pl_trie_new1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    tr = trie_create(T)
    set(tr, TRIE_CONCURRENT)
    symbol = trie_symbol(gd, tr)
    rc = unify_trie(gd, ld, PL__t0, tr)
    PL_unregister_atom(gd.atoms, symbol, ld)                 # PL_unregister_atom(symbol): the reference of `trie_symbol`'s lookup
    return rc ? FTRUE : FFALSE
end

# PORT: pl-trie.c is_trie as pl_is_trie1_va
# (PRED_IMPL("is_trie", 1, is_trie, 0))
# DIVERGES: `get_trie_noex` is `PL_get_blob` with the type test.
"`is_trie(@Trie)`: `Trie` is a trie that was not destroyed (pl-trie.c)."
function pl_is_trie1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    tr = get_trie_noex(gd, ld, PL__t0)
    return (tr !== nothing && tr.magic == TRIE_MAGIC) ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_destroy as pl_trie_destroy1_va
# (PRED_IMPL("trie_destroy", 1, trie_destroy, 0))
"`trie_destroy(+Trie)`: destroy `Trie` and its nodes (pl-trie.c)."
function pl_trie_destroy1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    tr = get_trie(gd, ld, PL__t0)
    tr === nothing && return FFALSE
    tr.magic = TRIE_CMAGIC
    # DIVERGES (representation, see `reset_answer_table`): the engine arms of a variant table run here, before the release chain
    (tr.flags & TRIE_ISVARIANT) != 0 && map_trie_node(tr, 1, reset_variant_tables(ld))
    trie_empty(gd, tr, ld)
    return FTRUE
end

# PORT: pl-trie.c trie_insert as pl_trie_insert3_va
# (PRED_IMPL("trie_insert", 3, trie_insert, 0))
"`trie_insert(+Trie, +Key, +Value)`: add `Key` with `Value`; fails when it is there with that value, permission error when with another (pl-trie.c)."
function pl_trie_insert3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    rc, _ = trie_insert(gd, ld, A1, A2, A3, false, nothing)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_insert as pl_trie_insert2_va
# (PRED_IMPL("trie_insert", 2, trie_insert, 0))
"`trie_insert(+Trie, +Key)`: add `Key` to the set; fails when it is there (pl-trie.c)."
function pl_trie_insert2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    rc, _ = trie_insert(gd, ld, A1, A2, 0, false, nothing)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_insert_abstract as pl_trie_insert_abstract3_va
# (PRED_IMPL("$trie_insert_abstract", 3, trie_insert_abstract, 0))
"`'\$trie_insert_abstract'(+Trie, +Size, +Key)`: insert the size-abstracted version of `Key` (pl-trie.c)."
function pl_trie_insert_abstract3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    sz = PL_get_size_ex(ld, A2)
    sz === nothing && return FFALSE
    rc, _ = trie_insert(gd, ld, A1, A3, 0, false, size_abstract(1, sz))
    return rc ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_update as pl_trie_update3_va
# (PRED_IMPL("trie_update", 3, trie_update, 0))
"`trie_update(+Trie, +Key, +Value)`: as `trie_insert/3` but replace the value of `Key` (pl-trie.c)."
function pl_trie_update3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    rc, _ = trie_insert(gd, ld, A1, A2, A3, true, nothing)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_insert as pl_trie_insert4_va
# (PRED_IMPL("trie_insert", 4, trie_insert, 0))
# DIVERGES: the handle is the integer `trie_node_handle` (upstream: `PL_unify_pointer`).
"`trie_insert(+Trie, +Term, +Value, -Handle)`: add `Term` and unify `Handle` with a handle of its node (pl-trie.c)."
function pl_trie_insert4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    rc, nid = trie_insert(gd, ld, A1, A2, A3, false, nothing)
    rc || return FFALSE
    tr = get_trie_noex(gd, ld, A1)::trie{T}
    return PL_unify_pointer(ld, A4, trie_node_handle(tr, nid)) ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_delete as pl_trie_delete3_va
# (PRED_IMPL("trie_delete", 3, trie_delete, 0))
"`trie_delete(+Trie, +Key, ?Value)`: remove `Key` if its value unifies with `Value` (pl-trie.c)."
function pl_trie_delete3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    tr = get_trie_nodes(gd, ld, A1)
    tr === nothing && return FFALSE

    rc, nid = trie_lookup(ld, tr, 0, -(A2 + 1), false, nothing)
    if rc == 1
        v = tr.nodes[nid].value
        if v != 0 && unify_value(ld, tr, A3, v)
            reset_variant_node(ld, tr, nid)     # DIVERGES (representation): the engine arms of the release chain, see `reset_answer_table`
            trie_delete(gd, tr, nid, true, ld)
            return FTRUE
        end
        return FFALSE
    end
    return trie_error(ld, rc, A2) ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_lookup as pl_trie_lookup3_va
# (PRED_IMPL("trie_lookup", 3, trie_lookup, 0))
"`trie_lookup(+Trie, +Key, -Value)`: `Value` is the value of `Key` in `Trie` (pl-trie.c)."
function pl_trie_lookup3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    tr = get_trie_nodes(gd, ld, A1)
    tr === nothing && return FFALSE

    rc, nid = trie_lookup(ld, tr, 0, -(A2 + 1), false, nothing)
    if rc == 1
        v = tr.nodes[nid].value
        return (v != 0 && unify_value(ld, tr, A3, v)) ? FTRUE : FFALSE
    end
    return trie_error(ld, rc, A2) ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_term as pl_trie_term2_va
# (PRED_IMPL("trie_term", 2, trie_term, 0))
# DIVERGES: the handle is the integer of `trie_node_handle` (upstream: the node pointer, read by the same `PL_get_pointer_ex`:
# a non-integer is `type_error(address, X)`); a
# handle naming no live trie or no node is an `existence_error(trie_node, Handle)` (upstream dereferences the pointer).
"`trie_term(+Handle, -Term)`: retrieve the term of a handle `trie_insert/4` returned (pl-trie.c)."
function pl_trie_term2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    h = PL_get_pointer_ex(ld, A1)
    h === nothing && return FFALSE
    serial = h >> 32
    nid = h & 0xffffffff
    tr = trie_entry(gd.tries, serial)                           # an old handle may name a destroyed trie
    if tr === nothing || tr.magic != TRIE_MAGIC || !(1 <= nid <= length(tr.nodes))
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :trie_node), A1)
        return FFALSE
    end
    rc, _ = unify_trie_term(ld, tr, nid, A2)
    return rc ? FTRUE : FFALSE
end

# ---- THE ENUMERATION: trie_gen/2,3 (pl-trie.c :3260-4245), TR2 ----
#
# The machine walks the trie depth first with a stack of choices (`st.choices[1:st.nch]`), one for each node on the path, and a pruning
# query cursor (`qcursor`) through the query; the final answer is always decided by `unify_trie_path!`, so the pruning only skips
# paths. All of it is pl-trie.c's, one function to one function; the DIVERGES that apply to every function here:
# - a node is its id and a `trie_choice` its index `chi` in `st.choices` (0 is upstream's NULL); `ch->child` is a node id;
# - the query's locations are global positions (0: NULL) or `-(t+1)` for the slot of the term reference `t` (the root's query);
# - `st` is a record of `ld.trie_gens` (a `foreign_state_pool`), the buffers are Vectors (`choices` and `branches` hold records made
#   once, used up to `nch` and `nbr`), so a step allocates nothing;
# - `acquire_trie` (first call) and `release_trie` (`clear_trie_state!`) are pl-trie.h's, unconditional; no `DEBUG` prints.

# PORT: pl-trie.c query_token as Q_DONE
"What `peek_query` finds at the cursor (pl-trie.c `query_token`): `Q_DONE` the frame has no argument left, `Q_VAR` a variable, `Q_KEY` a nonvar with its trie key."
const Q_DONE = 0
const Q_VAR = 1
const Q_KEY = 2

# ORIGINAL (audit D-0475, TR2): no shift moves a global position in the kernel, so `check_epoch!` sees a new epoch only after a
# collection (G1: `ld.gc.stats.totals.collections` changed, as upstream's `LD->gc.stats.totals.collections`; upstream adds a moved `gBase`). To exercise `restore_cursor!`'s replay path a test
# sets `ld.trie_gen_force_epoch` to true: `check_epoch!` then starts a new epoch at every call; the answers must not change.
# (A field of the engine, not a module-level `Ref`: test/test_lint_globals.jl refuses module-level mutable state.)

# ORIGINAL: pl-trie.c copies a qcursor by value (`*c = ubr->cursor`, `br->cursor = *c`); this is that copy.
"Copy the seven fields of the cursor `from` into `to` (pl-trie.c copies the struct by value)."
@inline function copy_cursor!(to::qcursor, from::qcursor)::Nothing
    to.term = from.term
    to.size = from.size
    to.last = from.last
    to.frame = from.frame
    to.need = from.need
    to.open = from.open
    to.prune = from.prune
    return nothing
end

# PORT: pl-trie.c init_trie_state
# DIVERGES: the local data is an argument (upstream: `GET_LD`); the record is `st` of the pool; the root is a node id (`TN_PRIMARY` when it is the trie's root, id 1); `gc_seen` is the collections count
# so far (`LD->gc.stats.totals.collections`; see `check_epoch!`).
"Make `st` the state of a new enumeration of `tr` below `root` for the query `key` (pl-trie.c `init_trie_state`)."
function init_trie_state!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, tr::trie{T}, root::Int, key::term_t
)::Nothing where {T}
    st.tr = tr
    st.vflags = root == 1 ? TN_PRIMARY : TN_SECONDARY
    st.epoch = 1
    st.gc_seen = ld.gc.stats.totals.collections
    st.key = key
    st.resume = false
    st.nch = 0
    st.nbr = 0
    empty!(st.frames)
    return nothing
end

# PORT: pl-trie.c add_branch
"Give the choice `chi` a branch, making it one that can advance (pl-trie.c `add_branch`)."
function add_branch!(st::trie_gen_state{T}, chi::Int, mode::Int)::trie_branch where {T}
    ch = st.choices[chi]
    ch.mode = mode
    nb = st.nbr + 1
    nb > length(st.branches) && push!(st.branches, trie_branch())
    st.nbr = nb
    ch.branch = nb
    br = st.branches[nb]
    br.cursor.prune = false
    return br
end

# ORIGINAL: upstream's `allocFromBuffer(&state->choicepoints, ...)` for a choice with one child.
"Push a new choice of mode `CH_ONE` on the path and return its index."
@inline function push_choice!(st::trie_gen_state{T})::Int where {T}
    n = st.nch + 1
    n > length(st.choices) && push!(st.choices, trie_choice())
    st.nch = n
    ch = st.choices[n]
    ch.mode = CH_ONE
    ch.branch = 0
    return n
end

# PORT: pl-trie.c pop_choice
"Pop the choice `chi` and the choices above it (pl-trie.c `pop_choice`)."
@inline function pop_choice!(st::trie_gen_state{T}, chi::Int)::Nothing where {T}
    ch = st.choices[chi]
    ch.mode != CH_ONE && (st.nbr = ch.branch - 1)
    st.nch = chi - 1
    return nothing
end

# PORT: pl-trie.c clear_trie_state
# DIVERGES: idempotent (the state is freed, and its trie released, only while it holds a trie); the buffers are kept for the next use of
# the record; the database is an argument (`release_trie` runs `trie_clean`).
"Release the state at index `k` of `pool` and its reference on the trie (pl-trie.c `clear_trie_state`)."
function clear_trie_state!(
    gd::PL_global_data{T}, pool::foreign_state_pool{trie_gen_state{T}}, k::Int,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    st = pool.states[k]
    tr = st.tr
    if tr !== nothing
        st.tr = nothing
        st.nch = 0
        st.nbr = 0
        empty!(st.frames)
        free_foreign_state!(pool, k)
        release_trie(gd, tr, ld)
    end
    return nothing
end

# PORT: pl-trie.c clear_trie_gen_state
# (pl-trie.c:3536-3542 at the pin: the foreign context's cleanup, `clear_trie_state(ctx); return true;`)
# DIVERGES: the state is named by its pool and index (`PL_foreign_context_address`), not by a pointer; it is the `FRG_CUTTED` call of `trie_gen_raw`.
"The `FRG_CUTTED` cleanup of a `trie_gen` enumeration: release the state at index `k` of `pool` and return true (pl-trie.c `clear_trie_gen_state`)."
function clear_trie_gen_state(
    gd::PL_global_data{T}, pool::foreign_state_pool{trie_gen_state{T}}, k::Int,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::foreign_t where {T}
    clear_trie_state!(gd, pool, k, ld)
    return FTRUE
end

# PORT: pl-trie.c gen_state_leaf
# (pl-trie.c:4099-4104 at the pin: `trie_choice *top = top_choice(state); return top[-1].child;`)
# DIVERGES: the node is its id, and the top choice is `choices[nch]` (upstream's `top[-1]`, `top` being one past it).
"The node at the end of the path `trie_gen` is on, the child of its top choice (pl-trie.c `gen_state_leaf`)."
@inline gen_state_leaf(st::trie_gen_state)::Int = st.choices[st.nch].child

# PORT: pl-trie.c check_epoch
# DIVERGES: `gBase` never moves (no stack shift moves a global position), so only the collections count is compared (`gbase_seen` is not kept); the epoch
# also advances under `ld.trie_gen_force_epoch` (ORIGINAL, above).
"Start a new epoch if the global stack moved since this one started (pl-trie.c `check_epoch`)."
function check_epoch!(ld::PL_local_data{T}, st::trie_gen_state{T})::Nothing where {T}
    gcs = ld.gc.stats.totals.collections            # int64_t gcs = LD->gc.stats.totals.collections
    if gcs != st.gc_seen || ld.trie_gen_force_epoch
        st.gc_seen = gcs
        st.epoch += 1
    end
    return nothing
end

# PORT: pl-trie.c root_cursor
"Set `c` to the cursor before the root key (pl-trie.c `root_cursor`)."
function root_cursor!(c::qcursor, prune::Bool)::Nothing
    c.term = 0
    c.size = 1
    c.last = 0
    c.frame = 0
    c.need = 0
    c.open = 0
    c.prune = prune
    return nothing
end

# PORT: pl-trie.c skip_query
"Step the cursor over the query subterm it is at (pl-trie.c `skip_query`)."
function skip_query!(c::qcursor)::Nothing
    c.size -= 1
    c.term = c.size != 0 ? c.term + 1 : 0
    return nothing
end

# PORT: pl-trie.c drop_frames
"Drop the frames pushed after the first `count` (pl-trie.c `drop_frames`)."
function drop_frames!(st::trie_gen_state{T}, count::Int)::Nothing where {T}
    count < length(st.frames) && resize!(st.frames, count)
    return nothing
end

# PORT: pl-trie.c enter_query_compound
# DIVERGES: `f` is the position of the functor cell of the compound (upstream: the pointer `p` to the term, `valueTerm(*p)`).
"Step the cursor into the query compound whose functor cell is at `f` (pl-trie.c `enter_query_compound`)."
function enter_query_compound!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, c::qcursor, f::Int
)::Nothing where {T}
    arity = arityFunctor(ld.functors, ld.gstack[f])
    if c.size > 1                                       # not the last argument
        rest = (c.last != 0 && c.last > c.term) || (c.frame != 0 && st.frames[c.frame].rest)
        push!(st.frames, qframe(c.term + 1, c.size - 1, c.last, rest, c.frame))
        c.frame = length(st.frames)
    end
    c.term = arity != 0 ? f + 1 : 0
    c.size = arity
    c.last = 0
    for a in (f + arity):-1:(f + 1)
        _, w = trie_deref(ld, a)
        if !(isVar(w) || isAttVar(w))
            c.last = a
            break
        end
    end
    return nothing
end

# PORT: pl-trie.c pop_query_frame
"Pop the cursor to the frame it was pushed from; false when there is none (pl-trie.c `pop_query_frame`)."
function pop_query_frame!(st::trie_gen_state{T}, c::qcursor)::Bool where {T}
    if c.frame != 0
        fr = st.frames[c.frame]
        c.term = fr.term
        c.size = fr.size
        c.last = fr.last
        c.frame = fr.parent
        return true
    end
    return false
end

# PORT: pl-trie.c concrete_ahead
"True if a nonvar is left in the query after the cursor (pl-trie.c `concrete_ahead`)."
function concrete_ahead(st::trie_gen_state{T}, c::qcursor)::Bool where {T}
    return (c.size != 0 && c.last != 0 && c.term <= c.last) ||
           (c.frame != 0 && st.frames[c.frame].rest)
end

# PORT: pl-trie.c peek_query
# DIVERGES: returns `(token, key, f)` (upstream: the token, `*kp` and `*pp`); `f` is the functor cell position of a compound, else 0;
# the root's query is read through its slot (`-(st.key+1)`) when `c.term` is 0.
"Read the query subterm at the cursor: `(Q_DONE|Q_VAR|Q_KEY, its trie key, the compound's functor position)` (pl-trie.c `peek_query`)."
function peek_query(
    ld::PL_local_data{T}, st::trie_gen_state{T}, c::qcursor
)::Tuple{Int, word, Int} where {T}
    c.size == 0 && return (Q_DONE, word(0), 0)
    p = c.term != 0 ? c.term : -(st.key + 1)
    _, w = trie_deref(ld, p)
    (isVar(w) || isAttVar(w)) && return (Q_VAR, word(0), 0)
    if _is_gcompound(w)
        f = valPtr(w)
        return (Q_KEY, ld.gstack[f], f)
    elseif !is_indirect_word(w)
        return (Q_KEY, w, 0)
    end
    k = trie_intern_indirect(st.tr::trie{T}, _indirect_value(ld, w), false)
    return (Q_KEY, k == 0 ? TRIE_KEY_ABSENT : k, 0)     # no stored constant equals it
end

# PORT: pl-trie.c align_pruning_key
# DIVERGES: `@goto` for upstream's `goto`; the `switch` is an `if` on the token.
"""
    align_pruning_key!(ld, st, c, skey) -> Bool

Step the cursor over the stored key `skey` (pl-trie.c table): false, the cursor as it was, if no path through `skey` can unify with the
query; true otherwise (pruning stops when the query has no nonvar left or `skey` starts an attributed variable).
"""
function align_pruning_key!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, c::qcursor, skey::word
)::Bool where {T}
    skey == 0 && return true                            # the root is the leaf
    popn = IS_TRIE_KEY_POP(skey)
    functor = isFunctor(skey)
    tok = Q_DONE
    qkey = word(0)
    qf = 0
    tag(skey) == TAG_ATTVAR && @goto stop
    if c.open != 0                                      # skipping stored arguments
        if c.need != 0
            if popn != 0
                popn > c.open && @goto stop
                c.open -= popn
            else
                c.need -= 1
                if functor
                    c.need += arityFunctor(ld.functors, skey)
                    c.open += 1
                end
            end
            return true
        end
        popn < c.open && @goto stop                     # only a POP can end the skip
        popn -= c.open
        c.open = 0
        if popn != 0 && (c.size != 0 || !pop_query_frame!(st, c))
            @goto stop
        end
        @goto stepped
    end

    tok, qkey, qf = peek_query(ld, st, c)
    if tok == Q_DONE
        popn != 0 && pop_query_frame!(st, c) && @goto stepped
        @goto stop
    elseif tok == Q_VAR
        popn != 0 && @goto stop
        skip_query!(c)
        if functor
            c.need = arityFunctor(ld.functors, skey)
            c.open = 1
        end
        @goto stepped
    else                                                # Q_KEY
        popn != 0 && @goto stop
        if tagex(skey) == TAGEX_VAR || skey == qkey
            if functor
                enter_query_compound!(ld, st, c, qf)
            else
                skip_query!(c)
            end
            @goto stepped
        end
        return false                                    # cut
    end

    @label stepped
    concrete_ahead(st, c) && return true
    @label stop
    c.prune = false
    return true
end

# PORT: pl-trie.c align_key
"A cursor that no longer prunes accepts every key without a call (pl-trie.c `align_key`)."
@inline align_key!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, c::qcursor, skey::word
) where {T} =
    !c.prune || align_pruning_key!(ld, st, c, skey)

# PORT: pl-trie.c keep_cursor
"Keep in the branch `br` the cursor before its node, if it prunes (pl-trie.c `keep_cursor`)."
@inline function keep_cursor!(
    st::trie_gen_state{T}, br::trie_branch, c::qcursor
)::Nothing where {T}
    if c.prune
        br.epoch = st.epoch
        br.frames = length(st.frames)
        copy_cursor!(br.cursor, c)
    end
    return nothing
end

# PORT: pl-trie.c advance_node
# DIVERGES: the choice is an index; the children come from `get_child(tr, parent, key)` and `next_child!(tr, iter)`.
"Move the choice `chi` to its next child; false when it has none (pl-trie.c `advance_node`)."
function advance_node!(st::trie_gen_state{T}, chi::Int)::Bool where {T}
    tr = st.tr::trie{T}
    ch = st.choices[chi]
    if ch.mode == CH_ENUM
        br = st.branches[ch.branch]
        child, k = next_child!(tr, br.iter)
        if child != 0
            ch.key = k
            ch.child = child
            return true
        end
    elseif ch.mode == CH_VARS
        br = st.branches[ch.branch]
        if br.novar != 0
            novar = br.novar
            br.novar = word(0)
            child = get_child(tr, br.iter.parent, novar)
            if child != 0
                ch.child = child
                ch.key = novar
                return true
            end
        end
        while true
            while br.var_index != 0 && br.var_index < VMASKBITS
                if (br.var_mask & (UInt32(1) << (br.var_index - 1))) != 0
                    key = consTagged(br.var_index, br.var_tag)
                    child = get_child(tr, br.iter.parent, key)
                    if child != 0
                        ch.child = child
                        ch.key = key
                        br.var_index += 1
                        return true
                    end
                end
                br.var_index += 1
            end
            br.attvar_mask == 0 && break
            br.var_mask = br.attvar_mask
            br.attvar_mask = UInt32(0)
            br.var_tag = TAGEX_TRIE_ATTVAR
            br.var_index = 1
        end
    end
    return false
end

# PORT: pl-trie.c add_choice
# DIVERGES: returns the index of the choice, 0 for NULL (the choice is popped then); `goto none` is `pop_choice!` and `return 0`.
"""
    add_choice!(ld, st, c, node) -> Int

Push the choice for `node` and step the cursor `c` over the key of the child it takes first; 0 if no child can match (pl-trie.c).
"""
function add_choice!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, c::qcursor, node::Int
)::Int where {T}
    tr = st.tr::trie{T}
    nd = tr.nodes[node]
    children = load_children(tr, node)
    chi = push_choice!(st)
    ch = st.choices[chi]
    if children == 0 || (nd.flags & st.vflags) != 0
        ch.key = word(0)
        ch.child = node
        return chi
    end

    if is_single_child(children)
        child = single_child(children)
        ckey = tr.nodes[child].key
        if !align_key!(ld, st, c, ckey)
            pop_choice!(st, chi)
            return 0
        end
        ch.key = ckey
        ch.child = child
        return chi
    end

    b = block_at(tr, children_block_id(children))
    vmask = b.var_mask
    amask = b.attvar_mask
    k = word(0)
    tok = Q_DONE
    if c.prune && c.open == 0
        tok, k, _ = peek_query(ld, st, c)
    end
    if c.prune && c.open == 0 && tok == Q_KEY && ((vmask | amask) & VMASK_SCAN) == 0
        if (vmask | amask) == 0
            child = get_child(tr, node, k)
            if child == 0
                pop_choice!(st, chi)
                return 0
            end
            ch.child = child
            ch.key = k
        else
            br = add_branch!(st, chi, CH_VARS)
            keep_cursor!(st, br, c)
            br.iter.parent = node
            br.iter.pos = 0
            br.var_mask = vmask
            br.attvar_mask = amask
            br.var_tag = TAGEX_VAR
            br.var_index = 1
            br.novar = k
            if !advance_node!(st, chi)
                pop_choice!(st, chi)
                return 0
            end
        end
        align_key!(ld, st, c, ch.key)                   # k or a variable: no cut
        return chi
    end

    # A root keeps its children when trie_delete/3 prunes its last key (prune_node destroys every other node that empties), so the
    # enumeration may produce no child at all.
    br = add_branch!(st, chi, CH_ENUM)
    keep_cursor!(st, br, c)
    br.iter.parent = node
    br.iter.pos = 0
    while true
        child, ck = next_child!(tr, br.iter)
        if child == 0
            pop_choice!(st, chi)
            return 0
        end
        if align_key!(ld, st, c, ck)
            ch.key = ck
            ch.child = child
            return chi
        end
    end
end

# PORT: pl-trie.c descent_node
"Descend from the choice `chi` while its child has children and no value; the top choice, 0 if a choice found no child (pl-trie.c `descent_node`)."
function descent_node!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, c::qcursor, chi::Int
)::Int where {T}
    tr = st.tr::trie{T}
    while chi != 0
        cn = tr.nodes[st.choices[chi].child]
        (cn.children != 0 && (cn.flags & st.vflags) == 0) || break
        children = load_children(tr, st.choices[chi].child)
        if is_single_child(children) && !c.prune
            child = single_child(children)                      # fast path
            chi = push_choice!(st)
            ch = st.choices[chi]
            ch.key = tr.nodes[child].key
            ch.child = child
            ch.mode = CH_ONE
        else
            chi = add_choice!(ld, st, c, st.choices[chi].child)
        end
    end
    return chi
end

# PORT: pl-trie.c restore_cursor
"Set `c` to the cursor before the node of the choice `upto`: copy a kept one of this epoch, else replay from the root (pl-trie.c `restore_cursor`)."
function restore_cursor!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, upto::Int, c::qcursor
)::Nothing where {T}
    ubr = st.branches[st.choices[upto].branch]
    if !ubr.cursor.prune
        c.prune = false
        return nothing
    end
    if ubr.epoch == st.epoch
        drop_frames!(st, ubr.frames)
        copy_cursor!(c, ubr.cursor)
        return nothing
    end
    drop_frames!(st, 0)
    root_cursor!(c, true)
    for i in 1:upto
        ch = st.choices[i]
        if ch.mode != CH_ONE
            br = st.branches[ch.branch]
            br.epoch = st.epoch
            br.frames = length(st.frames)
            copy_cursor!(br.cursor, c)
        end
        i == upto && break
        align_key!(ld, st, c, ch.key) || (c.prune = false)
    end
    return nothing
end

# PORT: pl-trie.c next_choice0
# DIVERGES: returns the index of the choice (0: NULL); `goto next` is `skip_pop`; `before` and `c` are the state's two scratch
# cursors (no allocation); no re-reading of the buffer bounds (the choices are records, not moved by a reallocation).
"Backtrack to the next candidate leaf; with `bound` stop at the first advanced choice whose kept cursor prunes (pl-trie.c `next_choice0`)."
function next_choice0!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, bound::Bool
)::Int where {T}
    ch = st.nch
    advanced = st.resume                                # ch was advanced by the last call
    @assert !(advanced && bound)
    st.resume = false
    while ch >= 1
        skip_pop = false
        if advanced || advance_node!(st, ch)
            advanced = false
            if bound && st.branches[st.choices[ch].branch].cursor.prune
                st.resume = true                        # restoring it would read Key
                return ch
            end
            restore_cursor!(ld, st, ch, st.before)
            while true
                cp = st.before                          # only a pruning cursor changes
                if st.before.prune
                    copy_cursor!(st.cur, st.before)
                    cp = st.cur
                end
                if align_key!(ld, st, cp, st.choices[ch].key)
                    leaf = descent_node!(ld, st, cp, ch)
                    leaf != 0 && return leaf
                    ch = st.nch
                    skip_pop = true
                    break
                end
                advance_node!(st, ch) || break
            end
        end
        skip_pop && continue
        pop_choice!(st, ch)
        ch -= 1
    end
    return 0
end

# PORT: pl-trie.c next_choice
"Backtrack to the next candidate leaf whose child has a value of this state's kind (pl-trie.c `next_choice`)."
function next_choice!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, bound::Bool
)::Int where {T}
    tr = st.tr::trie{T}
    bound || check_epoch!(ld, st)                           # else no kept cursor is read
    ch = 0
    while true
        ch = next_choice0!(ld, st, bound)
        (
            ch != 0 && !st.resume && (tr.nodes[st.choices[ch].child].flags & st.vflags) == 0
        ) || break
    end
    return ch
end

# PORT: pl-trie.c unify_trie_path
# DIVERGES: the state `ukey_state` is made, not initialised in place (see `unify_trie_term`); the result is the `boolex_t`.
"Unify the term reference `term` with the term the keys of the choices on the path represent; `BOOLEX_TRUE`, `BOOLEX_FALSE` or an overflow (pl-trie.c)."
function unify_trie_path!(
    ld::PL_local_data{T}, st::trie_gen_state{T}, term::term_t
)::boolex_t where {T}
    ustate = ukey_state(st.tr::trie{T}, -(term + 1))
    rc = BOOLEX_TRUE
    for i in 1:st.nch
        rc = unify_key(ld, ustate, st.choices[i].key)
        rc != BOOLEX_TRUE && break
    end
    destroy_ukey_state(ustate)
    return rc
end

# ORIGINAL: pl-trie.c `unify_data` (a function pointer and a context in upstream) as a data kind: 1 unifies `Data` with the node's
# handle (`unify_node_id`, `PL_unify_pointer`), `TRIE_GEN_DELAY_INFO` (2, TB3) with the answer's condition (`unify_delay_info`,
# `skel` is upstream's `ctx.skel`), `TRIE_GEN_DELAY_INFO_AC` (5) the same with `ctx.tries`, `TRIE_GEN_UPDATE_DL` (4, TB4) pushes the answer's delay on the global delay list
# (`answer_update_delay_list`, `Data` is the wrapper); the two constants are src/pl-tabling.jl's.
"The data step of `trie_gen_raw` for the answer `nid` of `tr` (see the kinds above)."
function trie_gen_unify_data(
    ld::PL_local_data{T}, tr::trie{T}, nid::Int, skel::term_t, Data::term_t, data_kind::Int
)::Bool where {T}
    data_kind == TRIE_GEN_DELAY_INFO &&
        return unify_delay_info(ld, Data, tr, nid, skel, false)
    data_kind == TRIE_GEN_DELAY_INFO_AC &&
        return unify_delay_info(ld, Data, tr, nid, skel, true)
    data_kind == TRIE_GEN_UPDATE_DL && return answer_update_delay_list(ld, Data, tr, nid)
    data_kind == TRIE_GEN_DELAY_INFO_DL && return unify_delay_info_dl(ld, Data, tr, nid)
    return unify_node_id(ld, Data, tr, nid, nothing)
end

# PORT: pl-trie.c trie_gen_raw
# DIVERGES: the trie, the root (a node id) and the data kind are arguments (`Data` is a term reference or 0; `data_kind` selects what it
# is unified with, see `trie_gen_unify_data`: 1 the node's handle `trie_node_handle`, upstream's `unify_node_id` through `unify_data`: `PL_unify_pointer`); the state is a record
# of `ld.trie_gens` from the first call on (upstream: a C-stack copy until the first retry); `Mark`/`Undo` are a foreign frame
# (`PL_rewind_foreign_frame`), closed before a retry (as nb_current/2); a GLOBAL_OVERFLOW from `unify_trie_path!` (G1-D4: past the
# modelled size) is upstream's loop: `makeMoreStackSpace`, then the same leaf again (after a collection the cursors are made again, see
# `check_epoch!`); an exception (a `TrieRefusal` of `unify_key`)
# releases the state and is rethrown; `gd` is the query's database (`clear_trie_state!`). On the first call `tr` is the trie, on a
# redo or a cut it is ignored (the state holds it). `skel` is the skeleton of upstream's `answer_ctx`, given again at each redo as `Key` is.
"""
    trie_gen_raw(ld, tr, root, Key, Value, Data, data_kind, PL__ctx, skel=Key) -> foreign_t

Enumerate the leaves below node `root` of `tr` whose path unifies with `Key`, unifying `Value` with the node's value when it is not 0
(and `Data` with its handle when `data_kind` is 1). After an answer `next_choice!` positions the choice stack on the next candidate;
an answer after which it finds none leaves no choice point (pl-trie.c).
"""
function trie_gen_raw(
    ld::PL_local_data{T}, tr::Union{Nothing, trie{T}}, root::Int, Key::term_t,
    Value::term_t, Data::term_t,
    data_kind::Int, PL__ctx::control_t{T}, skel::term_t=Key
)::foreign_t where {T}
    pool = ld.trie_gens
    gd = _query_gd(ld)
    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        tr === nothing && error("trie_gen_raw: a first call needs the trie")     # (a typeassert on the `nothing` method is a JET-invalid call)
        trf = tr
        trf.gen_call += 1                               # TRIE_STAT_INC(trie, gen_call)
        acquire_trie(trf)
        k = alloc_foreign_state!(pool)
        st = pool.states[k]
        init_trie_state!(ld, st, trf, root, Key)
        try
            root_cursor!(st.cur, true)
            chi = add_choice!(ld, st, st.cur, root)
            chi != 0 && (chi = descent_node!(ld, st, st.cur, chi))
            if !(chi != 0 && (trf.nodes[st.choices[chi].child].flags & st.vflags) != 0) &&
                next_choice!(ld, st, false) == 0
                clear_trie_state!(gd, pool, k, ld)
                return FFALSE
            end
        catch
            clear_trie_state!(gd, pool, k, ld)
            rethrow()
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
        st = pool.states[k]
        st.key = Key                                    # this activation's reference
        try
            if st.resume && next_choice!(ld, st, false) == 0
                clear_trie_state!(gd, pool, k, ld)
                return FFALSE
            end
        catch
            clear_trie_state!(gd, pool, k, ld)
            rethrow()
        end
    else                                                # FRG_CUTTED
        return clear_trie_gen_state(gd, pool, PL_foreign_context_address(PL__ctx), ld)
    end

    trs = st.tr::trie{T}
    fid = PL_open_foreign_frame(ld)                     # Mark(fli_context->mark)
    try
        while st.nch != 0
            nid = gen_state_leaf(st)
            n = trs.nodes[nid]
            if (n.flags & st.vflags) == 0               # deleted after it was found
                next_choice!(ld, st, false)
                continue
            end

            rc = unify_trie_path!(ld, st, Key)
            if rc != BOOLEX_TRUE
                PL_rewind_foreign_frame(ld, fid)        # Undo(fli_context->mark)
                if rc != BOOLEX_FALSE
                    makeMoreStackSpace(ld, rc, ALLOW_GC | ALLOW_SHIFT) && continue
                    clear_trie_state!(gd, pool, k, ld)
                    PL_close_foreign_frame(ld, fid)
                    return FFALSE                       # resource error
                end
                next_choice!(ld, st, false)
                continue
            end

            if (Value == 0 || unify_value(ld, trs, Value, n.value)) &&
                (Data == 0 || trie_gen_unify_data(ld, trs, nid, skel, Data, data_kind))
                if next_choice!(ld, st, true) != 0      # Key is bound to the answer
                    PL_close_foreign_frame(ld, fid)
                    return PL_retry_address(k)
                else
                    clear_trie_state!(gd, pool, k, ld)
                    PL_close_foreign_frame(ld, fid)
                    return FTRUE
                end
            else
                PL_rewind_foreign_frame(ld, fid)
            end
            next_choice!(ld, st, false)                 # Undo() unbound Key
        end
    catch
        clear_trie_state!(gd, pool, k, ld)
        rethrow()
    end

    clear_trie_state!(gd, pool, k, ld)
    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# PORT: pl-trie.c trie_gen
# DIVERGES: `Root` is a node id, 0 for upstream's NULL (the trie's root; only the tabling callers of TB1 pass a node: upstream reads it
# with `PL_get_pointer_ex`); `Value` and `Data` are term references or 0; `data_kind` 1 selects `unify_node_id`'s handle; the database
# and the local data are arguments.
"The common body of `trie_gen/2,3` and `\$trie_gen_node/3` (pl-trie.c `trie_gen`)."
function trie_gen(
    gd::PL_global_data{T}, ld::PL_local_data{T}, Trie::term_t, Root::Int, Key::term_t,
    Value::term_t, Data::term_t,
    data_kind::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    if PL_foreign_control(PL__ctx) == FRG_FIRST_CALL
        tr = get_trie_nodes(gd, ld, Trie)
        tr === nothing && return FFALSE
        root = Root == 0 ? 1 : Root
        trie_has_children(tr.nodes[root]) || return FFALSE
        return trie_gen_raw(ld, tr, root, Key, Value, Data, data_kind, PL__ctx)
    end
    return trie_gen_raw(ld, nothing, 0, Key, Value, Data, data_kind, PL__ctx)
end

# PORT: pl-trie.c trie_gen as pl_trie_gen3_va
# (PRED_IMPL("trie_gen", 3, trie_gen, PL_FA_NONDETERMINISTIC))
"`trie_gen(+Trie, ?Key, -Value)`: the keys and values of `Trie` that unify with `Key` (pl-trie.c)."
function pl_trie_gen3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return trie_gen(_query_gd(ld), ld, PL__t0, 0, PL__t0 + 1, PL__t0 + 2, 0, 0, PL__ctx)
end

# PORT: pl-trie.c trie_gen as pl_trie_gen2_va
# (PRED_IMPL("trie_gen", 2, trie_gen, PL_FA_NONDETERMINISTIC))
"`trie_gen(+Trie, ?Key)`: the keys of `Trie` that unify with `Key` (pl-trie.c)."
function pl_trie_gen2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return trie_gen(_query_gd(ld), ld, PL__t0, 0, PL__t0 + 1, 0, 0, 0, PL__ctx)
end

# PORT: pl-trie.c trie_gen_node as pl_trie_gen_node3_va
# (with `unify_node_id`; PRED_IMPL("$trie_gen_node", 3, trie_gen_node, PL_FA_NONDETERMINISTIC))
# DIVERGES: `Node` is unified with the integer handle `trie_node_handle` (upstream: `PL_unify_pointer`, `unify_node_id`).
"`\$trie_gen_node(+Trie, ?Key, -Node)`: as `trie_gen/2`, with the node handle of each answer (pl-trie.c)."
function pl_trie_gen_node3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return trie_gen(_query_gd(ld), ld, PL__t0, 0, PL__t0 + 1, 0, PL__t0 + 2, 1, PL__ctx)
end

# PORT: pl-table.h sizeofTablePP
# (os/pl-table.c sizeofTable)
# DIVERGES: upstream's is `sizeof(struct table) + sizeof(struct kvs) + ht->kvs->len * sizeof(struct symbol)` (32, 48 and 16 bytes at af9e2e7e);
# the kernel's table is a `name_table` whose slots differ from `kvs->len`, so the capacity is modelled: `newHTablePP(4)` (pl-tabling.c:8267, :10117), doubled
# while the table holds more than half of it; upstream's `len` follows its resize and reprobe history (os/pl-table.c:259-272 `htable_resize`, :334 and
# :380 the reprobe limit), the kernel's follows the rule above. The ONE row that compares it with swipl's pins a table of one entry, 144 bytes
# (test/core_lang/test_trie_property_idg_swipl.jl tp05): beyond one entry no row compares the number.
"`sizeofTablePP(ht)`: the bytes a pointer table takes, with the capacity modelled (pl-table.h)."
function sizeofTablePP(ht::name_table)::Int
    len = 4
    while 2 * length(ht) > len
        len <<= 1
    end
    return SIZEOF_TABLE + SIZEOF_KVS + len * SIZEOF_SYMBOL
end

# PORT: pl-trie.c $trie_property as pl_trie_property2_va
# (PRED_IMPL("$trie_property", 2, trie_property, 0))
# DIVERGES: the names are compared by `sym_key` (as set_module/3); `compiled_size` is
# `8 * sizeofClause(length(codes))` bytes (upstream `sizeofClause(code_size)`: `sizeofClause` of the kernel counts positions, src/pl-incl.jl; the
# number is the kernel's, as `trie_table_size`);
# `idg_size` is upstream's sum (pl-trie.c:4336-4346): `sizeof(*idg)` + `idg_set_sizeof` of the two edge sets + (`sizeof(*idg->mono)` + `sizeofTablePP`
# of `idg->mono->deps` when there are any). The number EQUALS SWIPL'S (the pins of test/core_lang/test_tabling_tb6rows_swipl.jl TRIEKEYS k01-k03: 80, and of
# test/core_lang/test_trie_property_idg_swipl.jl tp01-tp03: 80 and 136) when the trie has no `idg->mono->deps` table: `SIZEOF_IDG_NODE` is 80 as the
# C struct (src/pl-incl.jl:3030; pl-tabling.h:225-254); `idg_set_sizeof` is 0 for a set of no or of ONE pointer (the `single` slot, no block:
# src/pl-idgset.jl:302-308, pl-idgset.c:393-403), so one dependent gives exactly 80; a set with a block gives `sizeof_block(capacity, index_bits)`, the
# ported formula (src/pl-idgset.jl:19-22, pl-idgset.c:54-59) with the ported growth (`new_block(4)` at the second pointer, doubling, index above
# `IDG_SET_LINEAR_MAX` 8: pl-idgset.jl:171, :204, pl-idgset.c:245, :284), 56 bytes for a block of four (80 + 56 = 136, pinned); `SIZEOF_IDG_MONO` (24) is
# charged for an `idg->mono` without deps as upstream. THE ONLY MODELLED PART is the capacity inside `sizeofTablePP` of the monotonic dependency
# table `mono.deps` (see there): swipl's capacity follows its reprobe history, the kernel's a doubling rule; the match is pinned for ONE entry
# (240 = 80 + 24 + 136, tp05) and is not claimed for more. Larger edge sets are not pinned by any row (no test grows a set past a block of four);
# `wait` and `deadlock` (`trie->stats.wait`, `.deadlock`, O_PLMT) are `tr.stats_wait` and `tr.stats_deadlock` (TABWAIT1: `is_deadlock` counts the second; `claim_answer_table`, TH1, the first, so 0 until then). `invalidated`, `reevaluated`
# (O_TRIE_STATS, defined at the pin) and the `idg_*` names fail for a trie without an IDG node, as upstream: `(idg=trie->data.IDG)` is false.
"`\$trie_property(+Trie, ?Property)`: one statistic of `Trie`, the property named by `Property`'s functor with one argument (pl-trie.c)."
function pl_trie_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    tr = get_trie(gd, ld, A1)
    tr === nothing && return FFALSE
    na = PL_get_name_arity(ld, A2)
    (na === nothing || na[2] != 1) && return FFALSE
    arg = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, A2, arg)
    name = sym_key(na[1])

    if name == sym_key(mk_sym(T, :node_count))
        return PL_unify_integer(ld, arg, tr.node_count) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :value_count))
        return PL_unify_integer(ld, arg, tr.value_count) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :discarded))
        return PL_unify_bool(ld, arg, (tr.flags & TRIE_DISCARDED) != 0) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :size))
        stats = stat_trie(gd, tr, ld)
        # Only a private trie of this thread cannot change while we count.
        if tr.alloc_pool !== nothing && tr.alloc_pool === ld.tabling.node_pool
            if stats.nodes != tr.node_count
                Sdprintf(
                    Serror(ld)::IOSTREAM,
                    "OOPS: trie_property/2: counted %zd nodes, admin says %zd\n",
                    stats.nodes, tr.node_count
                )
            end
            if stats.values != tr.value_count && (tr.flags & TRIE_DISCARDED) == 0  # values are in the clause
                Sdprintf(
                    Serror(ld)::IOSTREAM,
                    "OOPS: trie_property/2: counted %zd values, admin says %zd\n",
                    stats.values, tr.value_count
                )
            end
        end
        return PL_unify_int64(ld, arg, stats.bytes) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :compiled_size))
        if (cref = _trie_clause_cref(gd, tr, tr.clause)) !== nothing    # (dbref = trie->clause) && (cref = clause_clref(dbref))
            return if PL_unify_int64(ld, arg, 8 * sizeofClause(length(cref.clause.codes)))
                FTRUE
            else
                FFALSE
            end
        end
        return FFALSE
    elseif name == sym_key(mk_sym(T, :hashed))
        return PL_unify_int64(ld, arg, stat_trie(gd, tr, ld).hashes) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :lookup_count))
        return PL_unify_int64(ld, arg, tr.lookups) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :gen_call_count))
        return PL_unify_int64(ld, arg, tr.gen_call) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :wait))
        return PL_unify_int64(ld, arg, tr.stats_wait) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :deadlock))
        return PL_unify_int64(ld, arg, tr.stats_deadlock) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :invalidated)) && (idg = tr.IDG) !== nothing
        return PL_unify_int64(ld, arg, idg.stats_invalidated) ? FTRUE : FFALSE
    elseif name == sym_key(mk_sym(T, :reevaluated)) && (idg = tr.IDG) !== nothing
        return PL_unify_int64(ld, arg, idg.stats_reevaluated) ? FTRUE : FFALSE
    elseif (idg = tr.IDG) !== nothing
        if name == sym_key(mk_sym(T, :idg_affected_count))
            return PL_unify_int64(ld, arg, idg_set_size(idg.affected)) ? FTRUE : FFALSE
        elseif name == sym_key(mk_sym(T, :idg_dependent_count))
            return PL_unify_int64(ld, arg, idg_set_size(idg.dependent)) ? FTRUE : FFALSE
        elseif name == sym_key(mk_sym(T, :idg_size))
            size = SIZEOF_IDG_NODE                      # size_t size = sizeof(*idg)
            size += idg_set_sizeof(idg.affected)
            size += idg_set_sizeof(idg.dependent)
            if (mono = idg.mono) !== nothing
                size += SIZEOF_IDG_MONO                 # sizeof(*idg->mono)
                mdeps = mono.deps
                if mdeps !== nothing
                    size += sizeofTablePP(mdeps)        # sizeofTablePP(idg->mono->deps)
                end
            end
            return PL_unify_int64(ld, arg, size) ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# HIERARCHICAL TRIES (pl-trie.c :4350-4452, inside `#if O_NESTED_TRIES`). NOT COMPILED AT THE PIN (swipl 10.1.20, pl-trie.c @ 18168e62,
# TR2 finding): that macro is defined nowhere at the pin, so the build has no `trie_insert_insert/3`, `trie_lookup_gen/3` or
# `trie_lookup_delete/3` (`predicate_property(system:H, defined)` fails for all three). The three PRED_IMPLs are ported as functions
# (SURGE-S24) and NOT registered in `PL_predicates_from_trie`, so the predicate table stays upstream's at the pin; the oracle cannot
# be asked about them (tests call them directly). Upstream quirks kept: `trie_insert_insert` sets `TN_PRIMARY` on the two nodes without
# counting them in `value_count`; the culprit of every `trie_error` here is `A1` (the trie), not the key.

# PORT: pl-trie.c trie_insert_insert as pl_trie_insert_insert3_va
# (PRED_IMPL("trie_insert_insert", 3, trie_insert_insert, 0), under O_NESTED_TRIES)
# DIVERGES: the variables the lookups number are held in a vector (upstream: `tmp_buffer vars`, `discardBuffer` is the vector going away).
"`trie_insert_insert(+Trie, +Index, +Value)`: add `Index` to `Trie`, then `Value` below the node of `Index`, both nodes get the value `trienode` (pl-trie.c, O_NESTED_TRIES)."
function pl_trie_insert_insert3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    tr = get_trie_nodes(gd, ld, A1)
    tr === nothing && return FFALSE

    vars = Int[]                                                # initBuffer(&vars)
    rc, root = trie_lookup(ld, tr, 0, -(A2 + 1), true, vars)
    if rc == 1
        rc, node = trie_lookup(ld, tr, root, -(A3 + 1), true, vars)
        if rc == 1
            set(tr.nodes[root], TN_PRIMARY)                  # set(root, TN_PRIMARY)
            tr.nodes[root].value = ATOM_trienode
            set(tr.nodes[node], TN_SECONDARY)                # set(node, TN_SECONDARY)
            tr.nodes[node].value = ATOM_trienode
            return FTRUE
        end
    end
    return trie_error(ld, rc, A1) ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_lookup_gen as pl_trie_lookup_gen3_va
# (PRED_IMPL("trie_lookup_gen", 3, trie_lookup_gen, PL_FA_NONDETERMINISTIC), under O_NESTED_TRIES)
# DIVERGES: a redo or a cut goes straight to `trie_gen_raw`, which takes the trie from the state it kept (upstream looks the trie and
# the index up again, then calls `trie_gen_raw`, which ignores both on a redo; here that lookup would count once more in `tr.lookups`).
"`trie_lookup_gen(+Trie, +Index, -Value)`: enumerate the keys below the node of `Index` that unify with `Value` (pl-trie.c, O_NESTED_TRIES)."
function pl_trie_lookup_gen3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    if PL_foreign_control(PL__ctx) != FRG_FIRST_CALL
        return trie_gen_raw(ld, nothing, 0, A3, 0, 0, 0, PL__ctx)
    end
    tr = get_trie_nodes(gd, ld, A1)
    tr === nothing && return FFALSE

    rc, root = trie_lookup(ld, tr, 0, -(A2 + 1), false, nothing)
    if rc == 1
        return trie_gen_raw(ld, tr, root, A3, 0, 0, 0, PL__ctx)
    end
    return trie_error(ld, rc, A1) ? FTRUE : FFALSE
end

# PORT: pl-trie.c trie_lookup_delete as pl_trie_lookup_delete3_va
# (PRED_IMPL("trie_lookup_delete", 3, trie_lookup_delete, 0), under O_NESTED_TRIES)
"`trie_lookup_delete(+Trie, +Index, +Value)`: delete the node of `Value` below the node of `Index` (pl-trie.c, O_NESTED_TRIES)."
function pl_trie_lookup_delete3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    tr = get_trie_nodes(gd, ld, A1)
    tr === nothing && return FFALSE

    rc, root = trie_lookup(ld, tr, 0, -(A2 + 1), false, nothing)
    if rc == 1
        rc, node = trie_lookup(ld, tr, root, -(A3 + 1), false, nothing)
        if rc == 1
            reset_variant_node(ld, tr, node)    # DIVERGES (representation): see `reset_answer_table`
            trie_delete(gd, tr, node, true, ld)
            return FTRUE
        end
    end
    return trie_error(ld, rc, A1) ? FTRUE : FFALSE
end

# ---- COMPILED TRIES (compile_trie and its emitters, pl-trie.c :4462-5190 at 18168e62) ----

# PORT: pl-trie.c trie_compile_state
# DIVERGES: ONE pass into growing vectors. Upstream compiles twice, a sizing pass and a pass into a buffer of the size it found
# (`sizing`, `elses`, `grow_codes`, `start_trie_code`, `clean_trie_compile_state`, :4483-4565, a C memory device); the kernel takes
# the non-sizing branch of `add_else`/`fixup_else` only. `codes` is the clause's code, `literals` its literal table (the operands of
# T_FLOAT/T_MPZ/T_STRING, see the OPERANDS note in src/pl-vmi.jl); `try_` is upstream's `try`; `tr` is upstream's `trie`; `else_loc`
# is a 0-based code index as upstream's `entriesCodes` (0: none; code 0 is always T_TRIE_GEN2/3, never an else slot).
"The state of compiling a trie into a clause (pl-trie.c `trie_compile_state`)."
mutable struct trie_compile_state{T}
    tr::trie{T}                                                 # the trie we are compiling
    try_::Bool                                                  # try (alternatives follow)
    last_is_fail::Bool                                          # the last instruction is I_FAIL
    has_attvars::Bool                                           # the trie holds attributed variables
    else_loc::Int                                               # the else chain (0-based code index, 0: none)
    maxvar::Int                                                 # the highest variable number
    codes::Vector{code}                                         # the code
    literals::Vector{T}                                         # the literal table of the code
end

# PORT: pl-trie.c init_trie_compile_state
"A new compile state for `tr` (pl-trie.c `init_trie_compile_state`)."
init_trie_compile_state(tr::trie{T}) where {T} =
    trie_compile_state{T}(tr, false, false, false, 0, 0, code[], T[])

# PORT: pl-trie.c add_vmi
"Add the instruction `c` (pl-trie.c `add_vmi`)."
add_vmi!(st::trie_compile_state, c::code)::Nothing = (push!(st.codes, c); nothing)

# PORT: pl-trie.c add_vmi_d
"Add the instruction `c` with the operand `d` (pl-trie.c `add_vmi_d`)."
function add_vmi_d!(st::trie_compile_state, c::code, d::code)::Nothing
    push!(st.codes, c)
    push!(st.codes, d)
    return nothing
end

# PORT: pl-trie.c add_vmi_w
# DIVERGES: a word and a code are both 64 bits (CODES_PER_WORD == 1): `add_vmi_d`.
"Add the instruction `c` with the word operand `d` (pl-trie.c `add_vmi_w`)."
add_vmi_w!(st::trie_compile_state, c::code, d::word)::Nothing = add_vmi_d!(st, c, code(d))

# PORT: pl-trie.c add_else
"Add the else slot of a T_TRY_* instruction and push it on the else chain; `fixup_else!` fills it (pl-trie.c `add_else`)."
function add_else!(st::trie_compile_state)::Nothing
    el = length(st.codes)                                       # entriesCodes(state), 0-based
    push!(st.codes, code(st.else_loc))
    st.else_loc = el
    return nothing
end

# PORT: pl-trie.c add_vmi_else_d
"Add the T_TRY_* instruction `c`, its else slot and the operand `d` (pl-trie.c `add_vmi_else_d`)."
function add_vmi_else_d!(st::trie_compile_state, c::code, d::code)::Nothing
    push!(st.codes, c)
    add_else!(st)
    push!(st.codes, d)
    return nothing
end

# PORT: pl-trie.c add_vmi_else_w
"Add the T_TRY_* instruction `c`, its else slot and the word operand `d` (pl-trie.c `add_vmi_else_w`)."
add_vmi_else_w!(st::trie_compile_state, c::code, d::word)::Nothing =
    add_vmi_else_d!(st, c, code(d))

# PORT: pl-trie.c fixup_else
"Fill the innermost open else slot with the distance to the end of the code and pop it (pl-trie.c `fixup_else`)."
function fixup_else!(st::trie_compile_state)::Nothing
    pc = length(st.codes)                                       # entriesCodes(state)
    el = st.else_loc
    st.else_loc = Int(st.codes[el + 1])                         # state->else_loc = base[el]
    st.codes[el + 1] = code(pc - el - 1)                        # base[el] = pc-el-1
    return nothing
end

# ORIGINAL: the kernel's operand of T_FLOAT/T_MPZ/T_STRING: the index of the value in the clause's literal table (1-based, as H_FLOAT's
# `PCl[PCc[PC]]`), where upstream writes the indirect's header and data inline in the code.
"Add `v` to the literal table of the code and give its index."
function add_literal!(st::trie_compile_state{T}, v::T)::code where {T}
    push!(st.literals, v)
    return code(length(st.literals))
end

# PORT: pl-trie.c add_indirect
# DIVERGES: the operand is the literal index of the value `v` (`add_literal!`), not the indirect's header and data.
"Add the instruction `op` with the indirect value `v` (pl-trie.c `add_indirect`)."
add_indirect!(st::trie_compile_state{T}, op::code, v::T) where {T} =
    add_vmi_d!(st, op, add_literal!(st, v))

# PORT: pl-trie.c add_int
# (pl-trie.c af9e2e7e:4752-4759)
# DIVERGES: the operand is the tagged word, as `add_smallint!`'s.
"Add the integer word `w`: a pointer integer as `T_PTRINT`, else a small integer (pl-trie.c `add_int`)."
function add_int!(st::trie_compile_state, w::word)::Nothing
    isPtrInt(w) && return add_vmi_d!(st, T_PTRINT, code(w))
    add_smallint!(st, T_SMALLINT, T_SMALLINT, w)
    return nothing
end

# PORT: pl-trie.c add_smallint
# DIVERGES: CODES_PER_WORD == 1, so always `c1` (`c2`, the W form, is never emitted: the kernel declares no T_SMALLINTW); the operand
# is the TAGGED word `w` (as H_SMALLINT's, see the OPERANDS note in src/pl-vmi.jl), where upstream writes `valInt(w)`.
"Add the small integer `w` with the instruction `c1` (pl-trie.c `add_smallint`)."
add_smallint!(st::trie_compile_state, c1::code, c2::code, w::word)::Nothing =
    add_vmi_d!(st, c1, code(w))

# PORT: pl-trie.c add_vmi_else_i
# DIVERGES: as `add_smallint!`: always `c1`, the operand is the tagged word.
"Add the T_TRY_* small-integer instruction `c1`, its else slot and the integer `w` (pl-trie.c `add_vmi_else_i`)."
function add_vmi_else_i!(st::trie_compile_state, c1::code, c2::code, w::word)::Nothing
    push!(st.codes, c1)
    add_else!(st)
    push!(st.codes, code(w))
    return nothing
end

# PORT: pl-trie.c compile_trie_value
# DIVERGES: the value is the term reference `t` (upstream: a dereferenced `Word`), walked from its location `-(t+1)` with the cell
# agenda and `trie_deref` (as `trie_lookup_abstract`); `attvars` is upstream's `attvar_mark` buffer as `(compound depth, location)`
# pairs; an unbound slot is numbered and restored like a cell (S13LV3); an indirect is the value
# `_indirect_value` gives (`add_indirect!`); the cell of an attributed variable is restored with `consPtr(ap, TAG_ATTVAR|STG_GLOBAL)`
# (`consAttVar`). The `index > maxvar` test of an attributed variable stores `var_number` (sic, :4749): copied as is.
"Translate the map value at the term reference `t` into T_* instructions (pl-trie.c `compile_trie_value`)."
function compile_trie_value(
    ld::PL_local_data{T}, t::term_t, st::trie_compile_state{T}
)::Bool where {T}
    var_number = 0
    voffset = st.maxvar
    varb = Int[]
    rc = 1
    compounds = 0
    attvars::Union{Nothing, Vector{Tuple{Int, Int}}} = nothing  # upstream's attvar_mark buffer
    avm = 0                                                     # the index of the last mark (0: avm == NULL)

    agenda = initCellAgenda_P(1, -(t + 1))
    while true
        l, popn = nextCellAgenda_P!(agenda)
        l == 0 && popn == 0 && break
        if popn > 0
            compounds -= popn
            popn == 1 ? add_vmi!(st, T_POP) : add_vmi_d!(st, T_POPN, code(popn))
            if avm != 0 && (attvars::Vector{Tuple{Int, Int}})[avm][1] == compounds
                index = Int(
                    valTagged(ld.gstack[(attvars::Vector{Tuple{Int, Int}})[avm][2]])
                )
                add_vmi_d!(st, T_ATTVARZ, code(index))
            end
            continue
        end
        p, w = trie_deref(ld, l)
        if tag(w) == TAG_VAR
            if isVar(w)
                var_number += 1
                index = var_number + voffset
                index > st.maxvar && (st.maxvar = index)
                push!(varb, p)
                _loc_store!(ld, p, consTagged(index, TAGEX_VAR))    # *p = w, a cell or a slot (S13LV3)
            else
                index = Int(valTagged(w))
            end
            add_vmi_d!(st, T_VAR, code(index))
        elseif isAttVar(w)
            if tagex(w) != TAGEX_TRIE_ATTVAR
                ap = valPtr(w)                                  # valPAttVar(w)
                var_number += 1
                index = var_number + voffset
                index > st.maxvar && (st.maxvar = var_number)   # sic (:4749)
                st.has_attvars = true
                push!(varb, p)
                push!(varb, ap)
                ld.gstack[p] = consTagged(index, TAGEX_TRIE_ATTVAR)
                add_vmi_d!(st, T_ATTVARA, code(index))
                attvars === nothing && (attvars = Tuple{Int, Int}[])
                push!(attvars::Vector{Tuple{Int, Int}}, (compounds, p))
                avm = length(attvars::Vector{Tuple{Int, Int}})
                compounds += 1
                pushWorkCellAgenda_P0!(agenda, 1, ap)
            else                                                # a shared attvar
                add_vmi_d!(st, T_ATTVARA, code(valTagged(w)))
            end
        elseif _is_gcompound(w)
            f = valPtr(w)
            fd = ld.gstack[f]
            arity = arityFunctor(ld.functors, fd)
            compounds += 1
            if compounds == 1000 && !is_acyclic_cells(ld, l)
                rc = TRIE_LOOKUP_CYCLIC
                break
            end
            add_vmi_d!(st, T_FUNCTOR, code(fd))
            pushWorkCellAgenda_P!(agenda, arity, f + 1)
        elseif is_indirect_word(w)
            v = _indirect_value(ld, w)
            tx = indirect_tagex(v)
            op = if tx == TAGEX_INDIRECT_FLOAT
                T_FLOAT
            elseif tx == TAGEX_INDIRECT_STRING
                T_STRING
            else
                T_MPZ
            end
            add_indirect!(st, op, v)
        elseif isAtomW(w)                                       # TBD: register
            add_vmi_d!(st, T_ATOM, code(w))
        elseif isTaggedIntW(w)
            add_int!(st, w)
        else
            error("compile_trie_value: no trie value word: $w")
        end
    end
    clearCellAgenda_P!(agenda)

    i = 1                                                       # restore the variables (an attvar's entry is followed by its attributes')
    while i <= length(varb)
        vp = varb[i]                                            # a cell, or the value's slot (S13LV3)
        c = _loc_word(ld, vp)
        if tag(c) == TAG_VAR
            _loc_store!(ld, vp, word(0))                        # setVar(*vp)
        elseif tagex(c) == TAGEX_TRIE_ATTVAR
            i += 1
            ld.gstack[vp] = consPtr(varb[i], TAG_ATTVAR | STG_GLOBAL)  # consAttVar(ap)
        end
        i += 1
    end

    rc != 1 && return trie_error(ld, rc, t)
    return true
end

# PORT: pl-trie.c compile_trie_node
# DIVERGES: the node is its id `n` in `st.tr` (the root is 1) and `goto next` is the `while` loop; an indirect key's value is
# `extern_indirect` of the trie's table, the operand its literal index (upstream inlines the header and data, :4925-4955; the keys
# TAGEX_INDIRECT_INT and _MPQ share its `case TAG_INTEGER`: T_MPZ, af9e2e7e:5033-5043); a
# conditional answer (`answer_is_conditional`, pl-tabling.c, TB4) gets `T_DELAY` with the node's handle `trie_node_handle(tr, n)`
# for upstream's `ptr2code(n)`.
"Compile the node `n` of the trie and everything below it (pl-trie.c `compile_trie_node`)."
function compile_trie_node(
    ld::PL_local_data{T}, n::Int, st::trie_compile_state{T}
)::Bool where {T}
    tr = st.tr
    while true                                                  # next:
        node = tr.nodes[n]
        children = node.children
        if n != 1                                               # n == &state->trie->root: goto children
            key = node.key
            tx = tagex(key)
            if tx == TAGEX_TRIE_RESERVED                        # RESERVED_TRIE_VAL
                popn = IS_TRIE_KEY_POP(key)
                @assert popn > 0 "compile_trie_node: a reserved key that pops nothing"
                popn == 1 ? add_vmi!(st, T_POP) : add_vmi_d!(st, T_POPN, code(popn))
            elseif isFunctor(key)                               # functor
                if st.try_
                    add_vmi_else_d!(st, T_TRY_FUNCTOR, code(key))
                else
                    add_vmi_d!(st, T_FUNCTOR, code(key))
                end
            elseif tx == TAGEX_VAR || tx == TAGEX_TRIE_ATTVAR || tx == TAGEX_TRIE_ATTVAR_END
                tx == TAGEX_VAR || (st.has_attvars = true)      # FALLTHROUGH
                index = Int(valTagged(key))
                index > st.maxvar && (st.maxvar = index)
                istable = (tr.flags & TRIE_ISTABLE) != 0
                if st.try_
                    c = if tx == TAGEX_VAR
                        T_TRY_VAR
                    elseif tx == TAGEX_TRIE_ATTVAR
                        T_TRY_ATTVARA
                    elseif istable
                        T_TRY_ATTVARZT
                    else
                        T_TRY_ATTVARZ
                    end
                    add_vmi_else_d!(st, c, code(index))
                else
                    c = if tx == TAGEX_VAR
                        T_VAR
                    elseif tx == TAGEX_TRIE_ATTVAR
                        T_ATTVARA
                    elseif istable
                        T_ATTVARZT
                    else
                        T_ATTVARZ
                    end
                    add_vmi_d!(st, c, code(index))
                end
            elseif tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ ||
                tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT
                v = extern_indirect(tr.indirects::indirect_table{T}, key)
                lit = add_literal!(st, v)
                if tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ    # case TAG_INTEGER: both kinds are T_MPZ
                    if st.try_
                        add_vmi_else_d!(st, T_TRY_MPZ, lit)
                    else
                        add_vmi_d!(st, T_MPZ, lit)
                    end
                elseif tx == TAGEX_INDIRECT_STRING
                    if st.try_
                        add_vmi_else_d!(st, T_TRY_STRING, lit)
                    else
                        add_vmi_d!(st, T_STRING, lit)
                    end
                else
                    if st.try_
                        add_vmi_else_d!(st, T_TRY_FLOAT, lit)
                    else
                        add_vmi_d!(st, T_FLOAT, lit)
                    end
                end
            elseif isAtomW(key)
                if st.try_
                    add_vmi_else_d!(st, T_TRY_ATOM, code(key))
                else
                    add_vmi_d!(st, T_ATOM, code(key))
                end
            elseif isPtrInt(key)                               # case TAGEX_PTRINT
                if st.try_
                    add_vmi_else_d!(st, T_TRY_PTRINT, code(key))
                else
                    add_int!(st, key)
                end
            elseif isTaggedIntW(key)
                if st.try_
                    add_vmi_else_i!(st, T_TRY_SMALLINT, T_TRY_SMALLINT, key)
                else
                    add_smallint!(st, T_SMALLINT, T_SMALLINT, key)
                end
            else
                error("compile_trie_node: no trie key: $key")   # assert(0)
            end
        end

        # children:
        if children != 0 && (node.flags & (TN_PRIMARY | TN_SECONDARY)) == 0
            if is_single_child(children)
                st.try_ = false
                n = single_child(children)
                continue                                        # goto next
            end
            it = init_child_iter(n)
            nxt, _ = next_child!(tr, it)
            nxt == 0 && return true                             # empty path
            while true
                n = nxt
                nxt, _ = next_child!(tr, it)
                st.try_ = nxt != 0
                st.try_ || break                                # goto next
                compile_trie_node(ld, n, st) || return false
                fixup_else!(st)
            end
            continue
        end

        if node.value != 0                                      # what if we have none?
            if (node.flags & TN_DELAYINFO) != 0 &&
                answer_is_conditional(_query_gd(ld), tr, n)   # answer_is_conditional(n)
                trie_serial!(_query_gd(ld), tr)                 # the handle names the trie by its number in gd.tries (a table's is set)
                add_vmi_d!(st, T_DELAY, code(trie_node_handle(tr, n)))      # add_vmi_d(state, T_DELAY, ptr2code(n))
            end
            if (tr.flags & TRIE_ISMAP) != 0
                add_vmi!(st, T_VALUE)
                v = node.value
                if !isRecord(v)
                    if isAtomW(v)
                        add_vmi_d!(st, T_ATOM, code(v))
                    else
                        add_int!(st, v)
                    end
                else
                    t2 = PL_new_term_ref(ld)
                    (t2 != 0 && PL_recorded(ld, record_of_value(tr, v), t2)) || return false
                    compile_trie_value(ld, t2, st) || return false
                    PL_reset_term_refs(ld, t2)
                end
            end
            add_vmi!(st, T_CHECKWAKEUP)
            add_vmi!(st, I_EXIT)
            st.last_is_fail = false
        else
            add_vmi!(st, I_FAIL)
            st.last_is_fail = true
        end
        return true
    end
end

# PORT: pl-trie.c fixup_last_fail
"Make sure the code ends with I_EXIT (pl-trie.c `fixup_last_fail`)."
function fixup_last_fail!(st::trie_compile_state)::Bool
    st.last_is_fail && add_vmi!(st, I_EXIT)
    return true
end

# PORT: pl-trie.c create_trie_clause
# DIVERGES: the database is an argument (for its atom table); the clause is made from the state's code and literals (no buffer to take over); created at generation 0 and never
# erased as `initVM`'s clause, the generations are set by `assertDefinition!`.
"The unit clause of `def` holding the compiled trie code of `st` (pl-trie.c `create_trie_clause`)."
function create_trie_clause(
    gd::PL_global_data{T}, def::Definition{T}, st::trie_compile_state{T}
)::Clause{T} where {T}
    nvars = clsize_t(TRIE_VAR_OFFSET + st.maxvar)
    cl = Clause{T}(
        def,                            # cl->predicate = def
        gen_t(0),
        ~gen_t(0),
        nvars,                          # cl->variables = cl->prolog_vars (2: pseudo arity)
        nvars,                          # cl->prolog_vars = TRIE_VAR_OFFSET + maxvar
        UNIT_CLAUSE,                    # set(cl, UNIT_CLAUSE): no body
        st.codes,
        st.literals,
        Procedure{T}[],
        UInt32(0), UInt32(0), UInt32(0),  # no source
        clsize_t(0)                     # no shared slots
    )
    forAtomsAndFunctorsInClause(                        # SYNC: 10.1.21; 11.1.0: no `pfunc` and `mfunc` (NULL, NULL): unit clause
        a -> register_trie_clause_atom(a, gd.atoms), gd, cl,
        f -> acquireFunctor(gd.functors, f)
    )
    ATOMIC_ADD(gd, Val(:statistics_codes), length(cl.codes))    # ATOMIC_ADD(&GD->statistics.codes, cl->code_size)
    ATOMIC_ADD(gd, Val(:statistics_clauses), 1)                 # ATOMIC_INC(&GD->statistics.clauses)
    return cl
end

# PORT: pl-trie.c compile_trie_code
"Compile `tr` with the generator instruction `gen` into `st` (pl-trie.c `compile_trie_code`)."
function compile_trie_code(
    ld::PL_local_data{T}, tr::trie{T}, gen::code, st::trie_compile_state{T}
)::Bool where {T}
    add_vmi!(st, gen)
    return compile_trie_node(ld, 1, st) && fixup_last_fail!(st)
end

# PORT: pl-trie.c compile_trie
# (swipl-devel 18168e62, src/pl-trie.c:5104-5151)
# DIVERGES: the database `gd` and the local data are arguments; one pass (see `trie_compile_state`); the result is an atom word: the
# clause blob's (`blob_handle` of `lookup_clref`'s term), `fail` or `error`; 0 when `assertDefinition!` refuses the clause (upstream
# returns its `dbref`, still 0, then). `goto retry` is the next turn of the loop. The winner also keeps its reference for
# `_trie_clause_cref`; a reader that comes before that makes one from the word.
"The clause reference atom of the compiled form of `tr` as a clause of `def` (`fail` for an empty trie), made once (pl-trie.c)."
function compile_trie(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, tr::trie{T}
)::word where {T}
    while true                                                  # retry:
        dbref = tr.clause
        dbref != 0 && return dbref
        if tr.value_count == 0
            dbref = _atom_word!(ld, mk_sym(T, :fail))
            COMPARE_AND_SWAP_ATOM(tr, Val(:clause), word(0), dbref) && return dbref
            continue                                            # goto retry
        end
        gen = def.arity == 2 ? T_TRIE_GEN2 : T_TRIE_GEN3
        st = init_trie_compile_state(tr)
        fid = PL_open_foreign_frame(ld)
        if fid != 0 && compile_trie_code(ld, tr, gen, st)
            cl = create_trie_clause(gd, def, st)
            cref = assertDefinition!(gd, ld, def, cl, CL_END)
            if cref !== nothing
                dbref = blob_handle(lookup_shared_clref(gd, cl, ld))    # SYNC: 10.1.21
                if !COMPARE_AND_SWAP_ATOM(tr, Val(:clause), word(0), dbref)
                    PL_unregister_atom(gd.atoms, dbref, ld)     # another thread published its clause first: drop ours
                    retractClauseDefinition!(gd, ld, def, cl, false)
                    PL_close_foreign_frame(ld, fid)
                    continue                                    # goto retry
                end
                tr.clause_cref = cref                           # (kept for S_TRIE_GEN's TRUST_CLAUSE)
            end
        else
            dbref = _atom_word!(ld, mk_sym(T, :error))
        end
        fid != 0 && PL_close_foreign_frame(ld, fid)
        @assert st.else_loc == 0 "compile_trie: an open else slot"
        return dbref
    end
end

# PORT: pl-trie.c trie_compile as pl_trie_compile2_va
# (PRED_IMPL("$trie_compile", 2, trie_compile, 0); swipl-devel 18168e62, src/pl-trie.c:5154-5169)
# DIVERGES: `compile_trie` returns 0 when `assertDefinition!` refused the clause and raised; then this fails with the error
# pending (upstream unifies `A2` with the still-zero `dbref`).
"`'\$trie_compile'(+Trie, -ClauseRef)`: compile `Trie` into a clause of trie_gen_compiled/2,3, `fail` when empty (pl-trie.c)."
function pl_trie_compile2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    tr = get_trie(gd, ld, A1)
    if tr !== nothing
        proc = if (tr.flags & TRIE_ISMAP) != 0
            gd.procedures_trie_gen_compiled3
        else
            gd.procedures_trie_gen_compiled2
        end
        clref = compile_trie(gd, ld, proc.definition, tr)
        clref == 0 && return FFALSE
        return PL_unify_atomic(ld, A2, _atom_value(ld, clref)) ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-trie.c set_trie_clause_general_undefined
"Clear the node operand of every T_DELAY of the trie clause `cl` (pl-trie.c `set_trie_clause_general_undefined`)."
function set_trie_clause_general_undefined(
    gd::PL_global_data{T}, cl::Clause{T}
)::Nothing where {T}
    PC = Code(cl, 1)
    ep = length(cl.codes)
    while PC.pc <= ep
        fetchop(gd, PC) == T_DELAY && (cl.codes[PC.pc + 1] = code(0))   # PC[1] = ptr2code(NULL)
        PC = stepPC(gd, PC)
    end
    return nothing
end

# ---- THE CHILDREN ACCESSORS AND THE WRITE LOCK (pl-trie.c :515-531, :692-716 at 18168e62) ----

# PORT: pl-trie.c lock_children
# (pl-trie.c:697-710 at 18168e62, the `#ifdef O_PLMT` branch, the one the Linux build compiles; IDG2)
# DIVERGES (representation): (1) the stripes are `gd.tries_stripes` (upstream's `GD->tries.stripes`), reached through `ld`, which upstream's
# global needs no argument for: `ld` is the first parameter, as in `lock_set`; a call with `ld` `nothing` (no database: only the callers
# that pass none, a test or a database-less build of a trie) takes no lock. (2) the address of the node is `objectid(tr.nodes[nid])` (a node
# is a mutable struct in the arena). (3) the lock is a `ReentrantLock` (see `trie_stripes`). The stripe is the one upstream selects: the top
# 8 bits of the product with 0x9e3779b97f4a7c15 (`h >> (64-8)`, `TRIE_STRIPES == 256`), the very hash `lock_set` uses; only a TRIE_CONCURRENT trie locks.
"The write lock of node `nid`'s children: in a TRIE_CONCURRENT trie the stripe of the node, locked (the handle to give `unlock_children`); `nothing` else (pl-trie.c `lock_children`)."
function lock_children(
    ld::Union{Nothing, PL_local_data{T}}, tr::trie{T}, nid::Int
)::Union{Nothing, ReentrantLock} where {T}
    (tr.flags & TRIE_CONCURRENT) == 0 && return nothing
    ld === nothing && return nothing
    h = (objectid(tr.nodes[nid]) % UInt64) * 0x9e3779b97f4a7c15
    m = _query_gd(ld).tries_stripes.locks[Int(h >> (64 - 8)) + 1]

    lock(m)

    return m
end

# PORT: pl-trie.c unlock_children
"Release the stripe `m` taken by `lock_children` (pl-trie.c `unlock_children`: `if ( m ) simpleMutexUnlock(m)`)."
unlock_children(m::ReentrantLock)::Nothing = unlock(m)

# (the second method of `unlock_children`: the NULL arm)
"The handle `nothing` of `lock_children` (no lock was taken): nothing to release (pl-trie.c `unlock_children`)."
unlock_children(m::Nothing)::Nothing = nothing

# ORIGINAL (S13TRIECAS): upstream allocates a node, a block and a record with `malloc`, which any number of threads may call; here they are
# slots of the trie's arenas and free lists, which writers under different stripes share. The lock is that of the trie's table
# (`trie.registry`), the innermost: nothing below takes another, but `free_block` the same one again.
"The lock of the arenas of `tr`, taken if it is TRIE_CONCURRENT (the handle to give `unlock_children`); `nothing` else."
function lock_arena(tr::trie{T})::Union{Nothing, ReentrantLock} where {T}
    (tr.flags & TRIE_CONCURRENT) == 0 && return nothing
    m = tr.registry.lock
    lock(m)
    return m
end

# ---- THE ATOM-KEY BOOKKEEPING (pl-trie.c at 18168e62) ----
# The atoms of a trie's keys and of a trie's clause are reference counted so the atom garbage collector keeps them
# (`acquire_key`/`release_key`); the keys of chunk nodes are marked, or registered per chunk, by the collector.

# PORT: pl-trie.c acquire_key
# DIVERGES: the atom table is an argument; `!isBuiltInAtom` is the test of `PL_register_atom`.
"Take a reference on the key or value `key` when it is an atom that is not built in (pl-trie.c)."
function acquire_key(atoms::atoms_t, key::word, ld::L=nothing)::Nothing where {L}
    isAtomW(key) && PL_register_atom(atoms, key, ld)
    return nothing
end

# PORT: pl-trie.c release_key
# DIVERGES: as `acquire_key`.
"Drop the reference on the key or value `key` when it is an atom that is not built in (pl-trie.c)."
function release_key(atoms::atoms_t, key::word, ld::L=nothing)::Nothing where {L}
    isAtomW(key) && PL_unregister_atom(atoms, key, ld)
    return nothing
end

# PORT: pl-trie.c mark_new_key
# DIVERGES: the atom table is an argument (also of the two functions below).
# SYNC: 10.1.21 (`promoteAtomIfLocal`)
"""
Mark the key `key` of a new chunk node when it is an atom and atom-GC is active (pl-trie.c). Such a key is not registered: the collector marks it,
but the local sweep of a thread does not, so a local atom is promoted.
"""
@inline function mark_new_key(
    atoms::atoms_t, key::word, ld::L=nothing
)::Nothing where {L}
    if isAtomW(key)
        promoteAtomIfLocal(atoms, key, ld)
        (@atomic atoms.gc_active) && markAtom(atoms, key)
    end
    return nothing
end

# PORT: pl-trie.c release_chunk_keys
"Drop the references a registered chunk `c` holds on its keys (pl-trie.c)."
function release_chunk_keys(
    atoms::atoms_t, c::trie_node_chunk, ld::L=nothing
)::Nothing where {L}
    for i in 1:Int(@atomic :acquire c.used)
        release_key(atoms, c.keys[i], ld)
    end
    return nothing
end

# PORT: pl-trie.c register_chunk_keys
"Take a reference on the keys of the full chunk `c`; called by atom-GC, holding the lock (pl-trie.c)."
function register_chunk_keys(atoms::atoms_t, c::trie_node_chunk)::Nothing
    for i in 1:Int(c.size)
        key = c.keys[i]
        isAtomW(key) && PL_register_atom(atoms, key)
    end
    c.flags |= CHUNK_REGISTERED
    return nothing
end

# PORT: pl-trie.c link_chunk
# DIVERGES: the list (upstream's `GD->trie_chunks`) is an argument.
"Put the new chunk `c` at the head of the list of all chunks (pl-trie.c)."
function link_chunk(l::trie_chunk_list, c::trie_node_chunk)::Nothing
    @lock l.mutex begin
        head = l.chunks
        c.gprev = nothing
        c.gnext = head
        head === nothing || (head.gprev = c)
        l.chunks = c                                            # atom-GC may be reading
    end
    return nothing
end

# PORT: pl-trie.c unlink_chunk
# DIVERGES: the list is an argument; a chunk made without a database (`new_trie_node`) is in no list and is left alone.
"Take the chunk `c` out of the list of all chunks; the caller holds the lock (pl-trie.c)."
function unlink_chunk(l::trie_chunk_list, c::trie_node_chunk)::Nothing
    prev = c.gprev
    next = c.gnext
    if prev !== nothing
        prev.gnext = next
    elseif l.chunks === c
        l.chunks = next
    else
        return nothing
    end
    next === nothing || (next.gprev = prev)
    return nothing
end

# PORT: pl-trie.c markAtomsInTries
# DIVERGES: the database is an argument (also of `freeZombieTrieChunks`).
"Mark the atom keys of all trie chunks; called by atom-GC, after the stacks (pl-trie.c)."
function markAtomsInTries(gd::PL_global_data)::Nothing
    atoms = gd.atoms
    l = gd.trie_chunks
    c = @lock l.mutex l.chunks

    while c !== nothing
        if (c.flags & (CHUNK_ZOMBIE | CHUNK_REGISTERED)) == 0
            used = @atomic :acquire c.used
            register = false
            if used == c.size
                register = c.scans >= TRIE_REGISTER_SCANS
                if register
                    @lock l.mutex begin
                        (c.flags & (CHUNK_ZOMBIE | CHUNK_REGISTERED)) == 0 &&
                            register_chunk_keys(atoms, c)
                    end
                else
                    c.scans += UInt16(1)
                end
            end
            if !register
                for i in 1:Int(used)
                    key = c.keys[i]
                    isAtomW(key) && markAtom(atoms, key)
                end
            end
        end
        c = c.gnext
    end
    return nothing
end

# PORT: pl-trie.c freeZombieTrieChunks
"Free the chunks of tries that were cleared while atom-GC was active; called after atom-GC has completed (pl-trie.c)."
function freeZombieTrieChunks(gd::PL_global_data)::Nothing
    l = gd.trie_chunks
    zombies = @lock l.mutex begin
        z = l.zombies
        l.zombies = nothing
        c = z
        while c !== nothing
            unlink_chunk(l, c)
            c = c.next
        end
        z
    end

    while zombies !== nothing
        free_to_pool(zombies.pool, Int(zombies.bytes))          # pl-trie.c:1391
        zombies = zombies.next
    end
    return nothing
end

# PORT: pl-trie.c register_trie_clause_atom
# DIVERGES: `ctx` (upstream's unused `void *`) is the atom table.
"The callback of `create_trie_clause` that registers an atom of the clause: true (pl-trie.c)."
function register_trie_clause_atom(a::word, ctx::atoms_t)::Bool
    PL_register_atom(ctx, a)
    return true
end

# ---- THE HOOKS OF THE TRIE BLOB (pl-trie.c :133-173 at 18168e62) ----
# The slots of `trie_blob` take these functions in their own form (below).

# PORT: pl-trie.c write_trie_ref
# DIVERGES: the text is returned (upstream writes it to the stream `s`, `Sfprintf(s, "<trie>(%p)", t)`) and `flags` is dropped
# (`(void)flags`); the pointer `%p` is the trie's number in `gd.tries`, in hex, as `trie_node_handle` stands in for a node pointer.
"The text `<trie>(0x...)` of the trie blob `aref` (pl-trie.c `write_trie_ref`)."
function write_trie_ref(gd::PL_global_data{T}, aref::word)::String where {T}
    t = trie_of_word(gd, aref)::trie{T}                         # trie *t = PL_blob_data(aref, NULL, NULL)
    return "<trie>(0x" * string(t.serial; base=16) * ")"
end

# PORT: pl-trie.c release_trie_ref
# DIVERGES: the database is an argument; `trie_destroy(gd, tr)` empties the entry of `gd.tries` where the C frees the struct.
# SYNC: 10.1.21 (`TRIE_LOCAL`: a symbol that does not own its trie is forgotten, `trie_symbol` makes a new one on demand)
"Destroy the trie of the blob `aref`, as the atom garbage collector does upstream (pl-trie.c `release_trie_ref`)."
function release_trie_ref(
    gd::PL_global_data{T}, aref::word, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Bool where {T}
    t = trie_of_word(gd, aref)::trie{T}                         # trie *t = PL_blob_data(aref, NULL, NULL)
    if t.flags & TRIE_LOCAL == 0
        trie_destroy(gd, t, ld)
    elseif t.flags & TRIE_ORPHANED != 0
        t.symbol = ATOM_nil                                     # see local_trie_symbol()
        trie_destroy(gd, t, ld)
    else
        _trie_symbol_cas!(gd, t, aref, word(0))
    end
    return true
end

# PORT: pl-trie.c save_trie
# DIVERGES: the database and local data are arguments, there is no stream `fd` (`(void)fd`); the warning text is the one of
# `write_trie_ref`.
"Refuse to save the trie blob `aref` to a saved state: the warning, then false (pl-trie.c `save_trie`)."
function save_trie(gd::PL_global_data{T}, ld::PL_local_data{T}, aref::word)::Bool where {T}
    return PL_warningX(gd, ld, "Cannot save reference to " * write_trie_ref(gd, aref))
end

# PORT: pl-trie.c load_trie
# DIVERGES: the local data is an argument; `fd` is not read (`(void)fd`).
"The atom `<saved-trie-ref>` that stands for a trie read from a saved state (pl-trie.c `load_trie`)."
function load_trie(ld::PL_local_data, fd::IOSTREAM)::word
    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-trie-ref>")))   # PL_new_atom
end

# ORIGINAL: `write_trie_ref` and `save_trie` in the form of the `write` and `save` slots of `PL_blob_t`.
"The `write` slot of `trie_blob`."
function write_trie_ref(ld::PL_local_data, s::IOSTREAM, aref::word, flags::Int)::Bool
    return write_trie_ref(_query_gd(ld), s, aref, flags)
end

"The `save` slot of `trie_blob`."
function save_trie(ld::PL_local_data, aref::word, fd::IOSTREAM)::Bool
    return save_trie(_query_gd(ld), ld, aref)
end

"The `release` slot of `trie_blob`: `release_trie_ref` of the trie the atom word `aref` names; true."
function release_trie_ref(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    trie_of_word(gd, aref) === nothing && return true           # destroyed before
    return release_trie_ref(gd, aref, ld)
end

# PORT: pl-trie.c trie_blob
# `compare` and `acquire` are NULL upstream. SYNC: 10.1.21 (`PL_BLOB_LOCAL|PL_BLOB_OWNED`)
"The blob type of a trie (pl-trie.c `trie_blob`): not unique (one atom per trie, made by `trie_symbol`), non-text, named `trie`."
const trie_blob = PL_blob_t(
    PL_BLOB_LOCAL | PL_BLOB_OWNED | PL_BLOB_NOCOPY,
    "trie",
    release_trie_ref,
    nothing,
    write_trie_ref,
    nothing,
    save_trie,
    load_trie
)

# ---- THE NODE HANDLE (pl-trie.c :4234) ----

# PORT: pl-trie.c unify_node_id
# DIVERGES: the node is named by its id in `tr.nodes`, the handle is the integer `trie_node_handle` (upstream: `PL_unify_pointer(t,
# answer)`); `ctx` is unused as upstream's `(void) ctx`.
"Unify `t` with the handle of node `nid` of `tr` (pl-trie.c `unify_node_id`, the `unify_data` of `trie_gen`)."
function unify_node_id(
    ld::PL_local_data{T}, t::term_t, tr::trie{T}, nid::Int, ctx::Nothing
)::Bool where {T}
    return PL_unify_pointer(ld, t, trie_node_handle(tr, nid))
end

# ---- THE COMPILE STATE'S TWO ENDS (pl-trie.c :4542-4563) ----

# PORT: pl-trie.c start_trie_code
# DIVERGES: one pass (see `trie_compile_state`): there is no sizing pass to end and no clause to allocate, so what the second
# pass starts from is an empty code and literal table (upstream: `ctop = 0`, a `memset` clause) and the flags it resets.
"Prepare `st` for the pass that emits the code: empty tables, no pending else, the flags reset (pl-trie.c `start_trie_code`)."
function start_trie_code(st::trie_compile_state)::Bool
    st.else_loc == 0 || error("start_trie_code: an else is pending")   # assert(state->else_loc == 0)
    empty!(st.codes)
    empty!(st.literals)
    st.try_ = false
    st.last_is_fail = false
    st.maxvar = 0
    st.has_attvars = false
    return true
end

# PORT: pl-trie.c clean_trie_compile_state
# DIVERGES: nothing is freed by hand (Julia's garbage collector): the clause and the `elses` buffer are what the tables and
# `else_loc` hold, so they are emptied and reset.
"Release what the compile state holds: the code, the literal table and the else chain (pl-trie.c `clean_trie_compile_state`)."
function clean_trie_compile_state(st::trie_compile_state)::Nothing
    empty!(st.codes)
    empty!(st.literals)
    st.else_loc = 0
    return nothing
end

# PORT: pl-trie.c BeginPredDefs as PL_predicates_from_trie
# DIVERGES: the entries TR1, TR2 and TR4 port (`$trie_compile/2`; `trie_gen_compiled/2,3` are no foreign predicates: their supervisor
# is `S_TRIE_GEN`, set by `initTries!(gd)`); the registration order of upstream's table is kept for the entries here. Not registered,
# as not defined at the pin: `trie_insert_insert/3`, `trie_lookup_gen/3` and `trie_lookup_delete/3` (O_NESTED_TRIES, see above).
"pl-trie.c's registration table (`BeginPredDefs(trie)`): the ported entries."
const PL_predicates_from_trie = (
    PL_extension("is_trie", 1, pl_is_trie1_va, PL_FA_VARARGS),
    PL_extension("trie_new", 1, pl_trie_new1_va, PL_FA_VARARGS),
    PL_extension("trie_destroy", 1, pl_trie_destroy1_va, PL_FA_VARARGS),
    PL_extension("trie_insert", 2, pl_trie_insert2_va, PL_FA_VARARGS),
    PL_extension("trie_insert", 3, pl_trie_insert3_va, PL_FA_VARARGS),
    PL_extension("trie_insert", 4, pl_trie_insert4_va, PL_FA_VARARGS),
    PL_extension("\$trie_insert_abstract", 3, pl_trie_insert_abstract3_va, PL_FA_VARARGS),
    PL_extension("trie_update", 3, pl_trie_update3_va, PL_FA_VARARGS),
    PL_extension("trie_lookup", 3, pl_trie_lookup3_va, PL_FA_VARARGS),
    PL_extension("trie_delete", 3, pl_trie_delete3_va, PL_FA_VARARGS),
    PL_extension("trie_term", 2, pl_trie_term2_va, PL_FA_VARARGS),
    PL_extension("trie_gen", 3, pl_trie_gen3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("trie_gen", 2, pl_trie_gen2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension(
        "\$trie_gen_node", 3, pl_trie_gen_node3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("\$trie_property", 2, pl_trie_property2_va, PL_FA_VARARGS),
    PL_extension("\$trie_compile", 2, pl_trie_compile2_va, PL_FA_VARARGS)
)
