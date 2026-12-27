# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/deferfree.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/query.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF5: the functions of deferfree.h; of rdf_db.c the locks, the index tables, the lists, the sets of atoms,
# the prefixes and the constructor of a database. S13RDF6: the hashes, the sets of triples, the triple array and the walker.
# NOT PORTED: `aliasedFree` (debug.c, a `free` that hides its pointer from the C compiler).
# The debug printing helpers are in debug.jl. DIVERGES: no code for the temporary store (tmp_store is an allocator, which Julia's is),
# S13RDF15: the predicate table, the predicate clouds,
# the reachability matrices, the leaf records and the branching factors; what query.h and query.c define is called by
# its C name.
# The records are in rdf_db_types.jl. C's allocation and release of a record are the constructor and dropping the
# last reference.
# NOT PORTED: `rdf_malloc` and `rdf_free`, which are malloc() and free(): a record is a Julia object and the collector frees it.

#=******************************
                 *          DEFERRED FREE        *
                 ******************************=#

# PORT: deferfree.h new_cells
# DIVERGES: returns `(first, last)`, where C writes `*lastp`; the cells are one object each, not one block, and
# the allocation does not answer NULL.
"A chain of `FREE_CHUNK_SIZE` new cells and its last one (deferfree.h)."
function new_cells(df::defer_free)::Tuple{defer_cell, defer_cell}
    last = defer_cell(nothing, nothing, false)
    first = last
    for _ in 2:FREE_CHUNK_SIZE
        first = defer_cell(first, nothing, false)
    end
    df.allocated += FREE_CHUNK_SIZE                             # not locked; but just stats
    return (first, last)
end

# PORT: deferfree.h free_defer_list
"Put the cells from `list` to `last` back on the list of free cells (deferfree.h)."
function free_defer_list(df::defer_free, list::defer_cell, last::defer_cell)::Nothing
    while true
        o = @atomic df.free_cells
        last.next = o
        (@atomicreplace df.free_cells o => list).success && return nothing
    end
end

# PORT: deferfree.h alloc_defer_cell
"Take a cell from the list of free cells, filling that first if it is empty (deferfree.h)."
function alloc_defer_cell(df::defer_free)::defer_cell
    while true
        c = @atomic df.free_cells
        if c === nothing
            fl, last = new_cells(df)
            free_defer_list(df, fl, last)
        elseif (@atomicreplace df.free_cells c => c.next).success
            return c
        end
    end
end

# ORIGINAL: the loop deferred_free and deferred_finalize share: push a cell on the list of freed objects.
"Push `c` on the list of objects waiting for the readers (deferfree.h)."
function _push_freed(df::defer_free, c::defer_cell)::Nothing
    while true
        o = @atomic df.freed
        c.next = o
        (@atomicreplace df.freed o => c).success && return nothing
    end
end

# PORT: deferfree.h deferred_free
"Release `data` once there are no readers (deferfree.h)."
function deferred_free(
    df::defer_free, data::Union{triple, literal, predicate_cloud{predicate}, graph}
)::Nothing
    c = alloc_defer_cell(df)
    c.mem = data
    c.finalize = false
    return _push_freed(df, c)
end

# PORT: deferfree.h deferred_finalize
# DIVERGES: no finalizer and client data: exit_scan calls finalize_deferred, chosen by the type of `data`.
"Finalize and release `data` once there are no readers (deferfree.h)."
function deferred_finalize(
    df::defer_free, data::Union{triple, literal, predicate_cloud{predicate}, graph}
)::Nothing
    c = alloc_defer_cell(df)
    c.mem = data
    c.finalize = true
    return _push_freed(df, c)
end

# PORT: deferfree.h enter_scan
"Register a reader (deferfree.h)."
function enter_scan(df::defer_free)::Nothing
    @atomic df.active += UInt32(1)
    return nothing
end

# PORT: deferfree.h exit_scan
# DIVERGES: takes the engine and the database, the client data of the finalizers; releasing `mem` is dropping
# the cell's reference to it.
"Unregister a reader; the last one releases what was freed meanwhile (deferfree.h)."
function exit_scan(df::defer_free, ld::PL_local_data, db::rdf_db)::Nothing
    o = @atomic df.freed
    if (@atomic df.active -= UInt32(1)) == 0
        if o !== nothing && (@atomicreplace df.freed o => nothing).success
            fl = o
            while true
                mem = o.mem
                o.finalize && mem !== nothing && finalize_deferred(ld, db, mem)
                o.mem = nothing
                o.finalize = false
                next = o.next
                if next !== nothing
                    o = next
                else
                    free_defer_list(df, fl, o)
                    break
                end
            end
        end
    end
    return nothing
end

#=******************************
                 *            LOCKING            *
                 ******************************=#

# INIT_LOCK (rdf_db.c) has no counterpart: the constructor makes the database's locks.

# PORT: rdf_db.c rdf_lock
const rdf_lock = ReentrantLock()

#=******************************
                 *         INDEX TABLES          *
                 ******************************=#

# PORT: rdf_db.c index_col
# DIVERGES: C's ~0 (no index for this pattern) is -1. Indexed by a BY_* mask plus one.
const index_col = (
    0,                                          # BY_NONE
    1,                                          # BY_S
    2,                                          # BY_P
    3,                                          # BY_SP
    4,                                          # BY_O
    -1,                                         # BY_SO
    5,                                          # BY_PO
    6,                                          # BY_SPO
    7,                                          # BY_G
    8,                                          # BY_SG
    9,                                          # BY_PG
    -1,                                         # BY_SPG
    -1,                                         # BY_OG
    -1,                                         # BY_SOG
    -1,                                         # BY_POG
    -1                                          # BY_SPOG
)

# PORT: rdf_db.c col_index
const col_index = (BY_NONE, BY_S, BY_P, BY_SP, BY_O, BY_PO, BY_SPO, BY_G, BY_SG, BY_PG)

# PORT: rdf_db.c col_name
const col_name = ("-", "s", "p", "sp", "o", "po", "spo", "g", "sg", "pg")

# PORT: rdf_db.c col_avg_len
const col_avg_len = (0, 2, 2, 2, 4, 2, 2, 1, 2, 2)

# PORT: rdf_db.c col_opt_threshold
const col_opt_threshold = (0, 2, 2, 2, 2, 2, 2, 2, 2, 2)

# PORT: rdf_db.c alt_index
const alt_index = (
    BY_NONE,                                    # BY_NONE
    BY_S,                                       # BY_S
    BY_P,                                       # BY_P
    BY_SP,                                      # BY_SP
    BY_O,                                       # BY_O
    BY_S,                                       # BY_SO
    BY_PO,                                      # BY_PO
    BY_SPO,                                     # BY_SPO
    BY_G,                                       # BY_G
    BY_SG,                                      # BY_SG
    BY_PG,                                      # BY_PG
    BY_SP,                                      # BY_SPG
    BY_O,                                       # BY_OG
    BY_S,                                       # BY_SOG
    BY_PO,                                      # BY_POG
    BY_SPO                                      # BY_SPOG
)

# PORT: rdf_db.c by_inverse
const by_inverse = (
    BY_NONE,                                    # BY_NONE
    BY_O,                                       # BY_S
    BY_P,                                       # BY_P
    BY_PO,                                      # BY_SP
    BY_S,                                       # BY_O
    BY_SO,                                      # BY_SO
    BY_SP,                                      # BY_PO
    BY_SPO                                      # BY_SPO
)

# PORT: rdf_db.c check_index_tables
# DIVERGES: answers whether the tables agree, where C asserts.
"Whether index_col, col_index and alt_index agree (rdf_db.c)."
function check_index_tables()::Bool
    for i in 0:15
        ic = index_col[i + 1]
        ic == -1 || col_index[ic + 1] == i || return false
    end
    for i in 0:15
        index_col[alt_index[i + 1] + 1] == -1 && return false
    end
    for i in 0:(INDEX_TABLES - 1)
        ic = col_index[i + 1]
        alt_index[ic + 1] == ic || return false
    end
    return true
end

#=******************************
                 *             LISTS             *
                 ******************************=#

# PORT: rdf_db.c add_list
# DIVERGES: C's `db` is for its allocation accounting; Bool where C answers TRUE or FALSE.
"Append `value` to `list` unless it is a member; whether it was added (rdf_db.c)."
function add_list(db::rdf_db, list::rdf_list{V}, value::V)::Bool where {V}
    c = @atomic list.head
    while c !== nothing
        c.value === value && return false                       # already a member
        c = @atomic c.next
    end
    c = cell{V}(value, nothing)
    tail = @atomic list.tail
    if tail !== nothing
        @atomic tail.next = c
    else
        @atomic list.head = c
    end
    @atomic list.tail = c
    return true
end

# PORT: rdf_db.c del_list
"Remove `value` from `list`; whether it was a member (rdf_db.c)."
function del_list(db::rdf_db, list::rdf_list{V}, value::V)::Bool where {V}
    p::Union{Nothing, cell{V}} = nothing
    c = @atomic list.head
    while c !== nothing
        if c.value === value
            following = @atomic c.next
            if p !== nothing
                @atomic p.next = following
            else
                @atomic list.head = following
            end
            if following === nothing
                @atomic list.tail = p
            end
            return true
        end
        p = c
        c = @atomic c.next
    end
    return false                                                # not a member
end

# PORT: rdf_db.c free_list
"Empty `list` (rdf_db.c)."
function free_list(db::rdf_db, list::rdf_list)::Nothing
    @atomic list.head = nothing
    @atomic list.tail = nothing
    return nothing
end

#=******************************
                 *           ATOM SETS           *
                 ******************************=#

# alloc_atomset (rdf_db.c) allocates from the temporary store; here a cell is its constructor, in add_atomset.
# destroy_atomset has no counterpart either: the set is dropped.

# PORT: rdf_db.c init_atomset
# DIVERGES: one table, no `entries0` inside the record and no temporary store.
"Make `as` the empty set (rdf_db.c)."
function init_atomset(as::atomset)::Nothing
    as.entries = fill(nothing, ATOMSET_INITIAL_ENTRIES)
    as.size = ATOMSET_INITIAL_ENTRIES
    as.count = 0
    return nothing
end

# PORT: rdf_db.c rehash_atom_set
"Double the table of `as` (rdf_db.c)."
function rehash_atom_set(as::atomset)::Nothing
    newsize = as.size * 2
    new = Vector{Union{Nothing, atom_cell}}(nothing, newsize)
    for i in 1:as.size
        c = as.entries[i]
        while c !== nothing
            inew = (rdf_atom_hash(c.atom, UInt32(MURMUR_SEED)) % Int) & (newsize - 1)
            n = c.next
            c.next = new[inew + 1]
            new[inew + 1] = c
            c = n
        end
    end
    as.entries = new
    as.size = newsize
    return nothing
end

# PORT: rdf_db.c add_atomset
# DIVERGES: Bool where C answers 1 or 0.
"Add `atom` to `as`; whether it was not there (rdf_db.c)."
function add_atomset(as::atomset, atom::word)::Bool
    h = rdf_atom_hash(atom, UInt32(MURMUR_SEED)) % Int
    i = h & (as.size - 1)
    c = as.entries[i + 1]
    while c !== nothing
        c.atom == atom && return false
        c = c.next
    end
    as.count += 1
    if as.count > 2 * as.size
        rehash_atom_set(as)
        i = h & (as.size - 1)
    end
    as.entries[i + 1] = atom_cell(as.entries[i + 1], atom)
    return true
end

# PORT: rdf_db.c for_atomset
# DIVERGES: no closure argument: `func` closes over it.
"Call `func` on each atom of `as` until it answers false; whether it never did (rdf_db.c)."
function for_atomset(func::F, as::atomset)::Bool where {F}
    for key in 1:as.size
        c = as.entries[key]
        while c !== nothing
            func(c.atom) || return false
            c = c.next
        end
    end
    return true
end

#=******************************
                 *           PREFIXES            *
                 ******************************=#

# PORT: rdf_db.c new_prefix_table
"A prefix table without entries (rdf_db.c)."
new_prefix_table()::prefix_table =
    prefix_table(fill(nothing, PREFIX_INITIAL_ENTRIES), PREFIX_INITIAL_ENTRIES, 0)

# PORT: rdf_db.c empty_prefix_table
"Remove all prefixes of `db` and give up their atoms (rdf_db.c)."
function empty_prefix_table(ld::PL_local_data, db::rdf_db)::Nothing
    t = db.prefixes::prefix_table
    @lock db.lock_prefixes begin
        for i in 1:t.size
            p = t.entries[i]
            t.entries[i] = nothing
            while p !== nothing
                following = p.next
                _rdf_unregister(ld, p.alias)
                _rdf_unregister(ld, p.uri.handle)
                p = following
            end
        end
    end
    t.count = 0

    flush_prefix_cache(ld, db.prefix_caches)
    return nothing
end

# PORT: rdf_db.c resize_prefix_table
"Double the prefix table `t` (rdf_db.c)."
function resize_prefix_table(t::prefix_table)::Nothing
    new_size = t.size * 2
    new_entries = Vector{Union{Nothing, prefix}}(nothing, new_size)
    for i in 1:t.size
        p = t.entries[i]
        while p !== nothing
            key = (rdf_atom_hash(p.alias, UInt32(MURMUR_SEED)) % Int) & (new_size - 1)
            following = p.next
            p.next = new_entries[key + 1]
            new_entries[key + 1] = p
            p = following
        end
    end
    t.size = new_size
    t.entries = new_entries
    return nothing
end

# PORT: rdf_db.c add_prefix
# DIVERGES: the allocation does not answer NULL.
"Add the prefix `alias` for `uri` to `db` (rdf_db.c)."
function add_prefix(ld::PL_local_data, db::rdf_db, alias::word, uri::word)::prefix
    t = db.prefixes::prefix_table
    key = (rdf_atom_hash(alias, UInt32(MURMUR_SEED)) % Int) & (t.size - 1)

    if t.count > t.size
        resize_prefix_table(t)
    end

    p = prefix(alias, rdf_atom_info(uri), nothing)
    PL_register_atom(ld.atoms, alias)
    PL_register_atom(ld.atoms, uri)
    fill_atom_info(ld, p.uri)

    p.next = t.entries[key + 1]
    t.entries[key + 1] = p
    t.count += 1

    return p
end

# PORT: rdf_db.c lookup_prefix
# DIVERGES: the predicate is looked up in each call (no `static`).
"The prefix of the alias `a`, asked from rdf_current_prefix/2 if unknown; `nothing` with the error (rdf_db.c)."
function lookup_prefix(
    ld::PL_local_data{T}, db::rdf_db, a::word
)::Union{Nothing, prefix} where {T}
    @lock db.lock_prefixes begin
        t = db.prefixes::prefix_table
        pl = t.entries[((rdf_atom_hash(a, UInt32(MURMUR_SEED)) % Int) & (t.size - 1)) + 1]
        while pl !== nothing
            pl.alias == a && return pl
            pl = pl.next
        end

        pred = PL_predicate(ld, "rdf_current_prefix", 2, "rdf_db")

        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 2)

            PL_put_atom(ld, av + 0, _atom_value(ld, a))
            uri_atom = nothing
            if PL_call_predicate(
                _query_gd(ld), ld, nothing, UInt32(PL_Q_PASS_EXCEPTION), pred, av
            )
                uri_atom = PL_get_atom_ex(ld, av + 1)
            end
            if uri_atom !== nothing
                pl = add_prefix(ld, db, a, _atom_word!(ld, uri_atom))
            elseif PL_exception(ld, 0) == 0
                PL_existence_error(ld, "rdf_prefix", av + 0)
            end

            PL_close_foreign_frame(ld, fid)
        end

        return pl
    end
end

# PORT: rdf_db.c add_text
# DIVERGES: appends to `w`, where C answers the next position; rdf_fetch reads both kinds of text.
"Append the characters of `t` to the wide text `w` (rdf_db.c)."
function add_text(w::Vector{UInt32}, t::rdf_text)::Vector{UInt32}
    for i in 0:(t.length - 1)
        push!(w, rdf_fetch(t, i))
    end
    return w
end

# PORT: rdf_db.c expand_prefix
"The atom of the IRI of `alias:loc` with a reference, which its callers do not give back, or 0 (rdf_db.c)."
function expand_prefix(ld::PL_local_data, db::rdf_db, alias::word, loc::word)::word
    p = lookup_prefix(ld, db, alias)

    if p !== nothing
        ai = rdf_atom_info(loc)
        fill_atom_info(ld, ai)

        if !ai.text.wide && !p.uri.text.wide
            len = ai.text.length + p.uri.text.length
            len == 0 && return word(0)
            a = Vector{UInt8}(undef, len)
            copyto!(a, 1, p.uri.text.bytes, 1, p.uri.text.length)
            copyto!(a, p.uri.text.length + 1, ai.text.bytes, 1, ai.text.length)

            uri = _atom_word!(ld, PL_new_atom_nchars(ld, len, a))
            PL_register_atom(ld.atoms, uri, ld)                 # PL_new_atom_nchars' reference
            return uri
        else
            len = ai.text.length + p.uri.text.length
            len == 0 && return word(0)
            w = sizehint!(UInt32[], len)
            add_text(w, p.uri.text)
            add_text(w, ai.text)

            iri = PL_new_atom_wchars(ld, len, w)
            iri === nothing && return word(0)
            uri = _atom_word!(ld, iri)
            PL_register_atom(ld.atoms, uri, ld)                 # PL_new_atom_wchars' reference
            return uri
        end
    end

    return word(0)
end

#=******************************
                 *           DATABASE            *
                 ******************************=#

# PORT: rdf_db.c init_triple_hash
# DIVERGES: C's blocks all point into the one block of `count` buckets; here they are that one vector. The
# allocation does not answer NULL, so nothing is answered.
"Make the hash of the index column `index` with `count` buckets (rdf_db.c)."
function init_triple_hash(db::rdf_db, index::Int, count::Int)::Nothing
    t = [triple_bucket() for _ in 1:count]
    blocks = Vector{Union{Nothing, Vector{triple_bucket}}}(nothing, MAX_TBLOCKS)
    for i in 1:rdf_MSB(count)
        blocks[i] = t
    end

    db.hash[index + 1] = triple_hash(
        blocks, count, count, count, false, index, UInt32(0),
        UInt32(col_opt_threshold[index + 1]), UInt32(col_avg_len[index + 1])
    )
    return nothing
end

# PORT: rdf_db.c init_pred_table
"Give `db` its empty table of predicates (rdf_db.c)."
function init_pred_table(db::rdf_db)::Nothing
    count = INITIAL_PREDICATE_TABLE_SIZE
    p = Vector{Union{Nothing, predicate}}(nothing, count)
    for i in 1:rdf_MSB(count)
        db.predicates.blocks[i] = p
    end

    @atomic db.predicates.bucket_count = count
    db.predicates.bucket_count_epoch = count
    db.predicates.count = 0
    return nothing
end

# PORT: rdf_db.c init_graph_table
"Give `db` its empty table of graphs (rdf_db.c)."
function init_graph_table(db::rdf_db)::Nothing
    count = INITIAL_GRAPH_TABLE_SIZE
    p = Vector{Union{Nothing, graph}}(nothing, count)
    for i in 1:rdf_MSB(count)
        db.graphs.blocks[i] = p
    end

    @atomic db.graphs.bucket_count = count
    db.graphs.bucket_count_epoch = count
    db.graphs.count = 0
    db.graphs.erased = 0
    return nothing
end

# PORT: rdf_db.c init_tables
# DIVERGES: the constructor of the database makes the resource database and the literal table; nothing is
# answered, since no allocation answers NULL.
"Make the hashes and tables of `db` (rdf_db.c)."
function init_tables(db::rdf_db)::Nothing
    db.hash[index_col[BY_NONE + 1] + 1] = triple_hash(
        Union{Nothing, Vector{triple_bucket}}[
            i == 1 ? [db.by_none] : nothing for
            i in 1:MAX_TBLOCKS
        ],
        1, 1, 0, true, 0, UInt32(0), UInt32(0), UInt32(0)
    )

    for ic in BY_S:(INDEX_TABLES - 1)
        init_triple_hash(db, ic, INITIAL_TABLE_SIZE)
    end

    init_pred_table(db)
    init_graph_table(db)
    return nothing
end

# PORT: query.c init_query_admin
# DIVERGES: answers the record, which the constructor puts in the database.
"The query administration of a new database (query.c)."
init_query_admin()::query_admin =
    query_admin(
        0,
        ReentrantLock(),
        0,
        Union{Nothing, Vector{Union{Nothing, thread_info}}}[
            nothing for _ in 1:RDF_MAX_BLOCKS
        ],
        ReentrantLock(),
        ReentrantLock()
    )

# PORT: rdf_db.c new_db
"A new, empty database (rdf_db.c)."
function new_db()::rdf_db
    misc = ReentrantLock()                        # db.locks.misc, shared with db.resources
    db = rdf_db(
        triple_bucket(),
        Vector{triple_hash}(undef, INDEX_TABLES),
        triple_array(
            Vector{Union{Nothing, Vector{triple_element}}}(nothing, MAX_TBLOCKS), nothing, 0
        ),
        0, 0, 0, 0,                               # created, erased, reindexed, lingering
        zeros(Int, 16),
        pred_hash(
            Vector{Union{Nothing, Vector{Union{Nothing, predicate}}}}(nothing, MAX_PBLOCKS),
            0, 0, 0
        ),
        0,                                        # agenda_created
        graph_hash_table(
            Vector{Union{Nothing, Vector{Union{Nothing, graph}}}}(nothing, MAX_GBLOCKS),
            0, 0, 0, 0
        ),
        nothing,                                  # last_graph
        nothing,                                  # prefixes
        prefix_caches(),
        resource_db(
            resource_hash(
                Vector{Union{Nothing, Vector{Union{Nothing, resource}}}}(
                    nothing, MAX_RBLOCKS
                ),
                0, 0, 0
            ),
            misc, rdf_state_pool{res_enum}()
        ),
        snapshot_list(nothing, nothing, RDF_GEN_MAX, Union{Nothing, snapshot}[]),
        init_query_admin(),
        0, false, false, 0,                       # duplicates
        defer_free(),
        false,                                    # resetting
        0, false, false, 0.0, 0, 0, 0, 0, 0,      # gc
        ReentrantLock(), misc, ReentrantLock(), ReentrantLock(), ReentrantLock(),
        ReentrantLock(),
        rdf_state_pool{enum_graph}(),
        rdf_state_pool{enum_pred}(),
        rdf_state_pool{predprop_state}(),
        rdf_state_pool{agenda}(),
        rdf_state_pool{cl_state}(),
        rdf_state_pool{search_state}(),
        init_literal_table(),
        0, nothing, nothing,                      # broadcast
        0, nothing                                # debug
    )

    init_tables(db)
    init_resource_db(db, db.resources)
    init_triple_array(db)
    db.prefixes = new_prefix_table()

    db.duplicate_admin_threshold = DUPLICATE_ADMIN_THRESHOLD
    @atomic db.queries.generation = RDF_GEN_EPOCH

    return db
end

#=******************************
                 *             HASHES           *
                 ******************************=#

# PORT: rdf_db.c predicate_hash
"The hash key of the predicate `p` (rdf_db.c)."
predicate_hash(p::predicate)::UInt32 = p.hash

# PORT: rdf_db.c literal_hash
# DIVERGES: takes the engine, for atom_hash_case; the integer and the double are two fields where C hashes the
# union's bytes, so each objtype hashes its own field.
"The hash of the literal `lit`, kept in the record; never 0 (rdf_db.c)."
function literal_hash(ld::PL_local_data, lit::literal)::UInt32
    lit.hash != 0 && return lit.hash
    hash = if lit.objtype == OBJ_STRING
        atom_hash_case(ld, lit.string)
    elseif lit.objtype == OBJ_INTEGER
        rdf_murmer_hash((reinterpret(UInt64, lit.integer),), 8, MURMUR_SEED)
    elseif lit.objtype == OBJ_DOUBLE
        rdf_murmer_hash((reinterpret(UInt64, lit.real),), 8, MURMUR_SEED)
    elseif lit.objtype == OBJ_TERM
        rdf_murmer_hash(lit.record, length(lit.record), MURMUR_SEED)
    else
        throw(ErrorException("literal_hash: objtype $(lit.objtype)"))
    end
    hash == 0 && (hash = UInt32(1))               # cannot be 0
    lit.hash = hash
    return hash
end

# PORT: rdf_db.c object_hash
"The hash of the object of `t` (rdf_db.c)."
function object_hash(ld::PL_local_data, t::triple)::UInt32
    lit = t.object_literal
    if t.object_is_literal && lit !== nothing
        return literal_hash(ld, lit)
    end
    return rdf_atom_hash(t.object_resource, OBJ_MURMUR_SEED)
end

# PORT: rdf_db.c subject_hash
"The hash of the subject of `t` (rdf_db.c)."
subject_hash(t::triple)::UInt32 = rdf_atom_hash(ID_ATOM(t.subject_id), SUBJ_MURMUR_SEED)

# PORT: rdf_db.c graph_hash
"The hash of the graph of `t` (rdf_db.c)."
graph_hash(t::triple)::UInt32 = rdf_atom_hash(ID_ATOM(t.graph_id), GRAPH_MURMUR_SEED)

# PORT: rdf_db.c triple_hash_key
# DIVERGES: takes the engine, for the hash of a literal; C asserts that the predicate is resolved.
"The hash of `t` on the index `which` (BY_*), to be taken modulo the table size (rdf_db.c)."
function triple_hash_key(ld::PL_local_data, t::triple, which::Int)::Int
    v = 0
    (which & BY_S) != 0 && (v ⊻= Int(subject_hash(t)))
    if (which & BY_P) != 0
        p = t.predicate_r
        p === nothing && throw(ErrorException("triple_hash_key: predicate not resolved"))
        v ⊻= Int(predicate_hash(p))
    end
    (which & BY_O) != 0 && (v ⊻= Int(object_hash(ld, t)))
    (which & BY_G) != 0 && (v ⊻= Int(graph_hash(t)))
    return v
end

#=******************************
                 *           TRIPLE SETS        *
                 ******************************=#

# PORT: rdf_db.c MATCH_EXACT
const MATCH_EXACT = 0x01                         # exact triple match
# PORT: rdf_db.c MATCH_SUBPROPERTY
const MATCH_SUBPROPERTY = 0x02                   # Use subPropertyOf relations
# PORT: rdf_db.c MATCH_SRC
const MATCH_SRC = 0x04                           # Match graph location
# PORT: rdf_db.c MATCH_INVERSE
const MATCH_INVERSE = 0x08                       # use symmetric match too
# PORT: rdf_db.c MATCH_QUAL
const MATCH_QUAL = 0x10                          # Match qualifiers too
# PORT: rdf_db.c MATCH_NUMERIC
const MATCH_NUMERIC = 0x20                       # Match typed objects numerically
# PORT: rdf_db.c MATCH_DUPLICATE
const MATCH_DUPLICATE = MATCH_EXACT | MATCH_QUAL

# alloc_tripleset (rdf_db.c) has no counterpart: a cell is a Julia object, so there is no temporary store.

# PORT: rdf_db.c init_tripleset
# DIVERGES: `entries0` is not a field: the first table is a new vector.
"Make `ts` an empty set of triples (rdf_db.c)."
function init_tripleset(ts::tripleset)::Nothing
    ts.entries = Vector{Union{Nothing, triple_cell}}(nothing, TRIPLESET_INITIAL_ENTRIES)
    ts.size = TRIPLESET_INITIAL_ENTRIES
    ts.count = 0
    return nothing
end

# PORT: rdf_db.c destroy_tripleset
"Release the table of `ts`; an empty `entries` is C's NULL (rdf_db.c)."
function destroy_tripleset(ts::tripleset)::Nothing
    ts.entries = Union{Nothing, triple_cell}[]
    return nothing
end

# PORT: rdf_db.c rehash_triple_set
# DIVERGES: takes the engine, for triple_hash_key.
"Double the table of `ts` (rdf_db.c)."
function rehash_triple_set(ld::PL_local_data, ts::tripleset)::Nothing
    newsize = ts.size * 2
    entries = Vector{Union{Nothing, triple_cell}}(nothing, newsize)
    for i in 1:ts.size
        c = ts.entries[i]
        while c !== nothing
            n = c.next
            inew = (triple_hash_key(ld, c.triple, BY_SPO) & (newsize - 1)) + 1
            c.next = entries[inew]
            entries[inew] = c
            c = n
        end
    end
    ts.entries = entries
    ts.size = newsize
    return nothing
end

# PORT: rdf_db.c add_tripleset
# DIVERGES: the database and the query of C's search_state are two arguments (search_state is declared in
# rdf_db_cursor.jl, included after this file); takes the engine, for triple_hash_key.
"Add `t` to `ts`; false when a duplicate of it is in the set (rdf_db.c)."
function add_tripleset(
    ld::PL_local_data, db::rdf_db, query, ts::tripleset, t::triple
)::Bool
    isempty(ts.entries) && init_tripleset(ts)

    i = (triple_hash_key(ld, t, BY_SPO) & (ts.size - 1)) + 1
    c = ts.entries[i]
    while c !== nothing
        match_triples(ld, db, t, c.triple, query, MATCH_DUPLICATE) && return false
        c = c.next
    end

    if (ts.count += 1) > 2 * ts.size
        rehash_triple_set(ld, ts)
        i = (triple_hash_key(ld, t, BY_SPO) & (ts.size - 1)) + 1
    end

    ts.entries[i] = triple_cell(ts.entries[i], t)
    return true
end

#=******************************
                 *           TRIPLE ARRAY       *
                 ******************************=#

# PORT: rdf_db.c alloc_array_slice
# DIVERGES: the slots carry their id (triple_element), so the slice takes the id of its first slot; answers
# `(slice, last)`, where C writes `*last`; the allocation does not answer NULL.
"`count` free slots with the ids from `first_id` on, chained, and the last of them (rdf_db.c)."
function alloc_array_slice(
    count::Int, first_id::Int
)::Tuple{Vector{triple_element}, triple_element}
    slice = [triple_element(triple_id(first_id + k - 1), nothing, nothing) for k in 1:count]
    for i in 1:(count - 1)
        slice[i].fnext = slice[i + 1]
    end
    return slice, slice[count]
end

# PORT: rdf_db.c free_array_slice
"Put the chain `list` .. `last` on the free list of `a` (rdf_db.c)."
function free_array_slice(
    a::triple_array, list::triple_element, last::triple_element
)::Nothing
    while true
        o = @atomic a.freelist
        last.fnext = o
        (@atomicreplace a.freelist o => list).success && return nothing
    end
end

# PORT: rdf_db.c init_triple_array
# DIVERGES: nothing is answered, since no allocation answers NULL.
"Give `db` its first slice of TRIPLE_ARRAY_PREINIT slots (rdf_db.c)."
function init_triple_array(db::rdf_db)::Nothing
    a = db.triple_array
    slice, _ = alloc_array_slice(TRIPLE_ARRAY_PREINIT, 0)

    for i in 1:rdf_MSB(TRIPLE_ARRAY_PREINIT)
        a.blocks[i] = slice
    end

    @atomic a.freelist = slice[1].fnext           # simply ignore the first for id>0
    @atomic a.size = TRIPLE_ARRAY_PREINIT
    return nothing
end

# PORT: rdf_db.c destroy_triple_array
# DIVERGES: releasing a block is dropping the reference to it.
"Release the triple array of `db` (rdf_db.c)."
function destroy_triple_array(db::rdf_db)::Nothing
    a = db.triple_array
    fill!(a.blocks, nothing)
    @atomic a.freelist = nothing
    @atomic a.size = 0
    return nothing
end

# PORT: rdf_db.c reset_triple_array
"Empty the triple array of `db` (rdf_db.c)."
function reset_triple_array(db::rdf_db)::Nothing
    destroy_triple_array(db)
    init_triple_array(db)
    return nothing
end

# PORT: rdf_db.c resize_triple_array
"Double the triple array of `db` (rdf_db.c)."
function resize_triple_array(db::rdf_db)::Nothing
    a = db.triple_array
    size = @atomic a.size
    i = rdf_MSB(size)
    slice, last = alloc_array_slice(size, size)
    a.blocks[i + 1] = slice
    @atomic a.size = size * 2
    free_array_slice(a, slice[1], last)
    return nothing
end

# PORT: rdf_db.c fetch_triple_element
# DIVERGES: takes the array, which a walker holds without the database; a block after the preinitialised ones
# holds its own ids only, where C's block pointer is offset to be indexed by the id.
"The slot of the id `id` (rdf_db.c)."
function fetch_triple_element(a::triple_array, id::triple_id)::triple_element
    m = rdf_MSB(id)
    block = a.blocks[m + 1]
    block === nothing && throw(ErrorException("fetch_triple_element: no block for id $id"))
    first_id = m < rdf_MSB(TRIPLE_ARRAY_PREINIT) ? 0 : 1 << (m - 1)
    return block[Int(id) - first_id + 1]
end

# PORT: rdf_db.c fetch_triple
# DIVERGES: takes the array, as fetch_triple_element does.
"The triple of the id `id`; nothing for TRIPLE_NO_ID (rdf_db.c)."
function fetch_triple(a::triple_array, id::triple_id)::Union{Nothing, triple}
    return @atomic fetch_triple_element(a, id).triple
end

# PORT: rdf_db.c register_triple
# DIVERGES: the slot knows its id, where C computes it from the slot's address.
"Give `t` a slot of the triple array and answer its id (rdf_db.c)."
function register_triple(db::rdf_db, t::triple)::triple_id
    a = db.triple_array

    while true
        e = @atomic a.freelist
        if e === nothing
            lock(db.lock_misc)
            try
                while true
                    e = @atomic a.freelist
                    e !== nothing && break
                    resize_triple_array(db)
                end
            finally
                unlock(db.lock_misc)
            end
        end
        if (@atomicreplace a.freelist e => e.fnext).success
            @atomic e.triple = t
            @atomic t.id = e.id
            return e.id
        end
    end
end

# PORT: rdf_db.c unregister_triple
"Give the slot of `t` back (rdf_db.c)."
function unregister_triple(db::rdf_db, t::triple)::Nothing
    id = @atomic t.id
    if id != TRIPLE_NO_ID
        e = fetch_triple_element(db.triple_array, id)

        @atomic t.id = TRIPLE_NO_ID
        free_array_slice(db.triple_array, e, e)
    end
    return nothing
end

# PORT: rdf_db.c triple_follow_hash
# DIVERGES: takes the array, as fetch_triple does.
"The triple after `t` in the chain of the index column `icol` (rdf_db.c)."
function triple_follow_hash(a::triple_array, t::triple, icol::Int)::Union{Nothing, triple}
    nid = @atomic t.tp_next[icol + 1]

    return fetch_triple(a, nid)
end

# PORT: rdf_db.c T_ID
"The id of `t`; TRIPLE_NO_ID for no triple (rdf_db.c)."
T_ID(t::Union{Nothing, triple})::triple_id = t === nothing ? TRIPLE_NO_ID : @atomic t.id

#=******************************
                 *          TRIPLE WALKER       *
                 ******************************=#

# init_triple_walker() and next_triple() walk the indexed triples:
# init_triple_walker(ld, tw, db, pattern, index); while (t = next_triple(tw)) !== nothing ... end.

# ORIGINAL: C writes `hash->blocks[MSB(entry)][entry]`, its block pointers offset by the entries before them.
"The bucket `entry` (counted from 0) of the table `hash`."
function triple_hash_bucket(hash::triple_hash, entry::Int)::triple_bucket
    m = rdf_MSB(entry)
    block = hash.blocks[m + 1]
    block === nothing &&
        throw(ErrorException("triple_hash_bucket: no block for entry $entry"))
    first_entry = (entry < hash.bucket_preinit || m == 0) ? 0 : 1 << (m - 1)
    return block[entry - first_entry + 1]
end

# PORT: rdf_db.c init_triple_walker
# DIVERGES: takes the engine, for triple_hash_key; `tw` holds the array and the column's table, where C holds `db`.
"Start a walk over the triples that may match `pattern` on the index `which` (rdf_db.c)."
function init_triple_walker(
    ld::PL_local_data, tw::triple_walker, db::rdf_db, pattern::triple, which::Int
)::Nothing
    init_triple_literal_walker(
        ld, tw, db, pattern, which, triple_hash_key(ld, pattern, which)
    )
    return nothing
end

# PORT: rdf_db.c init_triple_literal_walker
"Start a walk on the index `which` with the hash `hash` (rdf_db.c)."
function init_triple_literal_walker(
    ld::PL_local_data, tw::triple_walker, db::rdf_db, pattern::triple, which::Int, hash::Int
)::Nothing
    tw.unbounded_hash = hash
    tw.current = nothing
    tw.icol = index_col[which + 1]
    tw.array = db.triple_array
    db.hash[tw.icol + 1].created || create_triple_hashes(ld, db, 1, [tw.icol])
    h = db.hash[tw.icol + 1]
    tw.hash = h
    tw.bcount = h.bucket_count_epoch
    return nothing
end

# PORT: rdf_db.c rewind_triple_walker
"Start the walk `tw` again (rdf_db.c)."
function rewind_triple_walker(tw::triple_walker)::Nothing
    h = tw.hash
    h === nothing && throw(ErrorException("rewind_triple_walker: walker not started"))
    tw.bcount = h.bucket_count_epoch
    tw.current = nothing
    return nothing
end

# PORT: rdf_db.c next_hash_triple
"The head of the next non-empty chain that may hold the walk's hash; nothing at the end (rdf_db.c)."
function next_hash_triple(tw::triple_walker)::Union{Nothing, triple}
    hash = tw.hash
    array = tw.array
    (hash === nothing || array === nothing) &&
        throw(ErrorException("next_hash_triple: walker not started"))
    rc = nothing

    if tw.bcount <= (@atomic hash.bucket_count)
        while true
            entry = tw.unbounded_hash % tw.bcount
            bucket = triple_hash_bucket(hash, entry)

            rc = fetch_triple(array, @atomic bucket.head)
            while true
                tw.bcount *= 2
                (
                    tw.bcount <= (@atomic hash.bucket_count) &&
                    tw.unbounded_hash % tw.bcount == entry
                ) || break
            end
            (rc === nothing && tw.bcount <= (@atomic hash.bucket_count)) || break
        end

        if rc !== nothing
            tw.current = triple_follow_hash(array, rc, tw.icol)
        end
    end

    return rc
end

# PORT: rdf_db.c next_triple
"The next triple of the walk; nothing at the end (rdf_db.c)."
function next_triple(tw::triple_walker)::Union{Nothing, triple}
    rc = tw.current
    rc === nothing && return next_hash_triple(tw)
    array = tw.array
    array === nothing && throw(ErrorException("next_triple: walker not started"))
    tw.current = triple_follow_hash(array, rc, tw.icol)

    return rc
end

# PORT: rdf_db.c destroy_triple_walker
"End the walk `tw`; nothing to release (rdf_db.c)."
destroy_triple_walker(db::rdf_db, tw::triple_walker)::Nothing = nothing

# S13RDF15: rdf_db.c predicates and clouds.

# ORIGINAL: C writes `db->predicates.blocks[MSB(entry)][entry]`, its block pointers offset by the entries before them.
"The block that holds the bucket `entry` (counted from 0) of the predicate table, and the entry's place in it."
function pred_hash_slot(
    table::pred_hash, entry::Int
)::Tuple{Vector{Union{Nothing, predicate}}, Int}
    m = rdf_MSB(entry)
    block = table.blocks[m + 1]
    block === nothing && throw(ErrorException("pred_hash_slot: no block for entry $entry"))
    first_entry = (entry < INITIAL_PREDICATE_TABLE_SIZE || m == 0) ? 0 : 1 << (m - 1)
    return block, entry - first_entry + 1
end

# PORT: rdf_db.c resize_pred_table
"Double the buckets of the predicate table of `db` (rdf_db.c)."
function resize_pred_table(db::rdf_db)::Nothing
    count = @atomic db.predicates.bucket_count
    i = rdf_MSB(count)
    db.predicates.blocks[i + 1] = Vector{Union{Nothing, predicate}}(nothing, count)
    @atomic db.predicates.bucket_count = count * 2
    rdf_debuglevel(db) >= 1 &&
        _rdf_dprintf(db, "Resized predicate table to %ld\n", count * 2)
    return nothing
end

# PORT: rdf_db.c pred_walker
"A walk over the predicates that may have a name (rdf_db.c)."
mutable struct pred_walker
    const db::rdf_db                              # RDF DB
    name::word                                    # name of the predicate
    unbounded_hash::UInt32                        # atom's hash
    bcount::Int                                   # current bucket count
    current::Union{Nothing, predicate}            # current location
end

# PORT: rdf_db.c init_predicate_walker
"Start a walk over the predicates of `db` that may be named `name` (rdf_db.c)."
init_predicate_walker(db::rdf_db, name::word)::pred_walker = pred_walker(
    db, name, rdf_atom_hash(name, UInt32(MURMUR_SEED)),
    db.predicates.bucket_count_epoch, nothing
)

# PORT: rdf_db.c next_predicate
"The next predicate of the walk; nothing at the end (rdf_db.c)."
function next_predicate(pw::pred_walker)::Union{Nothing, predicate}
    p = pw.current
    if p !== nothing
        pw.current = @atomic p.next
    elseif pw.bcount <= (@atomic pw.db.predicates.bucket_count)
        while true
            entry = Int(pw.unbounded_hash % pw.bcount)
            block, slot = pred_hash_slot(pw.db.predicates, entry)
            p = block[slot]
            pw.bcount *= 2
            (p === nothing && pw.bcount <= (@atomic pw.db.predicates.bucket_count)) || break
        end
        if p !== nothing
            pw.current = @atomic p.next
        end
    else
        return nothing
    end

    return p
end

# PORT: rdf_db.c existing_predicate
"The predicate of `db` named `name`; nothing if there is none (rdf_db.c)."
function existing_predicate(db::rdf_db, name::word)::Union{Nothing, predicate}
    pw = init_predicate_walker(db, name)
    while true
        p = next_predicate(pw)
        p === nothing && return nothing
        p.name == name && return p
    end
end

# PORT: rdf_db.c lookup_predicate
# DIVERGES: the allocation does not answer NULL; memset() of
# the record is the constructor's zeros.
"The predicate of `db` named `name`, made if there is none (rdf_db.c)."
function lookup_predicate(ld::PL_local_data, db::rdf_db, name::word)::predicate
    found = existing_predicate(db, name)
    found === nothing || return found

    lock(db.lock_misc)
    try
        found = existing_predicate(db, name)
        found === nothing || return found

        p = predicate(
            name, nothing, rdf_list{predicate}(), rdf_list{predicate}(), nothing, nothing,
            nothing, UInt32(0), UInt32(0), false, 0, [0, 0], [0, 0], [0, 0], [0, 0]
        )
        cp = new_predicate_cloud(db, [p], 1)
        p.hash = cp.hash
        PL_register_atom(ld.atoms, name)
        if db.predicates.count > (@atomic db.predicates.bucket_count)
            resize_pred_table(db)
        end
        entry = Int(
            rdf_atom_hash(name, UInt32(MURMUR_SEED)) %
            (@atomic db.predicates.bucket_count)
        )
        block, slot = pred_hash_slot(db.predicates, entry)
        @atomic p.next = block[slot]
        block[slot] = p
        db.predicates.count += 1
        rdf_debuglevel(db) >= 5 && _rdf_dprintf(
            ld, "Pred %s (count = %zd)\n", _rdf_atom_chars(ld, name),
            db.predicates.count
        )

        return p
    finally
        unlock(db.lock_misc)
    end
end

# PORT: rdf_db.c pname
# DIVERGES: a predicate without a name shows the objectid of its record, where C shows its address; no ring of
# copies is kept.
"The name of `p` for messages (rdf_db.c)."
function pname(ld::PL_local_data, p::predicate)::String
    p.name != 0 && return String(_rdf_atom_chars(ld, p.name))
    return string("__D", string(objectid(p); base=16))
end

# PORT: rdf_db.c register_predicate
"Count the triple `t` on its predicate (rdf_db.c)."
function register_predicate(db::rdf_db, t::triple)::Nothing
    p = t.predicate_r::predicate
    @atomic p.triple_count += 1
    return nothing
end

# PORT: rdf_db.c unregister_predicate
"Take the triple `t` off the count of its predicate (rdf_db.c)."
function unregister_predicate(db::rdf_db, t::triple)::Nothing
    p = t.predicate_r::predicate
    @atomic p.triple_count -= 1
    return nothing
end

# PORT: rdf_db.c new_predicate_cloud
# DIVERGES: the hash is over the objectid of the record, where C hashes its address; `p` holds `count` predicates
# and the cloud keeps a copy of them.
"A new cloud of the `count` predicates `p` (rdf_db.c)."
function new_predicate_cloud(
    db::rdf_db, p::Vector{predicate}, count::Int
)::predicate_cloud{predicate}
    cloud = predicate_cloud{predicate}(
        nothing, nothing, predicate[], 0, 0, 0, UInt32[], UInt32(0), 0
    )
    cloud.hash = rdf_murmer_hash((objectid(cloud) % word,), 8, PRED_MURMUR_SEED)
    if count != 0
        cloud.size = count
        cloud.members = p[1:count]

        for i in 1:cloud.size
            p2 = cloud.members[i]
            p2.cloud = cloud
            p2.label = UInt32(i - 1)
        end
    end

    return cloud
end

# PORT: rdf_db.c finalize_cloud
# DIVERGES: the members need no free.
"Let go of the reachability matrices of `cloud` (rdf_db.c)."
function finalize_cloud(cloud::predicate_cloud{predicate}, db::rdf_db)::Nothing
    rm = cloud.reachable
    while rm !== nothing
        rm2 = rm.older
        free_reachability_matrix(db, rm)
        rm = rm2
    end
    return nothing
end

# PORT: rdf_db.c free_predicate_cloud
"Free the cloud `cloud` (rdf_db.c)."
free_predicate_cloud(db::rdf_db, cloud::predicate_cloud{predicate})::Nothing =
    finalize_cloud(cloud, db)

# PORT: rdf_db.c triples_in_predicate_cloud
"The triples of all members of `cloud` (rdf_db.c)."
function triples_in_predicate_cloud(cloud::predicate_cloud{predicate})::Int
    triples = 0
    for i in 1:cloud.size
        p = cloud.members[i]
        triples += @atomic p.triple_count
    end
    return triples
end

# PORT: rdf_db.c gc_cloud
# DIVERGES: the matrix stays with its record, which Julia collects once no reader holds it; C frees it and defers
# the record.
"Unlink the reachability matrices of `cloud` that died before `gen` (rdf_db.c)."
function gc_cloud(db::rdf_db, cloud::predicate_cloud{predicate}, gen::gen_t)::Nothing
    prev::Union{Nothing, sub_p_matrix} = nothing
    rm = cloud.reachable
    while rm !== nothing
        older = rm.older

        if rm.lifespan.died < gen
            if prev !== nothing
                prev.older = older
            else
                lock(db.lock_misc)                  # sync with
                cloud.reachable = older             # create_reachability_matrix()
                unlock(db.lock_misc)
            end

            rm.lifespan.born = 0
            rm.lifespan.died = 0
        else
            prev = rm
        end
        rm = older
    end
    return nothing
end

# PORT: rdf_db.c gc_clouds
"Collect the old matrices and leaf records of all predicates; -1 if a signal raised an exception (rdf_db.c)."
function gc_clouds(ld::PL_local_data, db::rdf_db, gen::gen_t)::Int
    gc_id = db.gc_count + 1

    enter_scan(db.defer_all)
    i = 0
    while i < (@atomic db.predicates.bucket_count)
        block, slot = pred_hash_slot(db.predicates, i)
        p = block[slot]
        while p !== nothing
            cloud = p.cloud::predicate_cloud{predicate}
            if cloud.last_gc != gc_id
                cloud.last_gc = gc_id

                gc_cloud(db, cloud, gen)
                if PL_handle_signals(ld) < 0
                    return -1
                end
            end
            gc_is_leaf(db, p, gen)
            p = @atomic p.next
        end
        i += 1
    end
    exit_scan(db.defer_all, ld, db)

    return 0
end

# PORT: rdf_db.c invalidateReachability
# DIVERGES: the database is an argument (`queryWriteGen` takes it).
"End the lifespan of the live matrices of `cloud` at the query's write generation (rdf_db.c)."
function invalidateReachability(
    db::rdf_db, cloud::predicate_cloud{predicate}, q::Q
)::Nothing where {Q}
    gen_max = query_max_gen(q)

    rm = cloud.reachable
    while rm !== nothing
        if rm.lifespan.died == gen_max
            rm.lifespan.died = queryWriteGen(db, q)
        end
        rm = rm.older
    end
    return nothing
end

# PORT: rdf_db.c append_clouds
# DIVERGES: the old arrays are collected by Julia; `update_hash` is a Bool. The new array of alternative hashes is
# filled before it is published, and its count after it, for a reader beside the writer (C's MEMORY_BARRIER()).
"Move the members of `c2` into `c1` and release `c2`; `c1` (rdf_db.c)."
function append_clouds(
    db::rdf_db, c1::predicate_cloud{predicate}, c2::predicate_cloud{predicate},
    update_hash::Bool
)::predicate_cloud{predicate}
    c1.members = vcat(c1.members[1:(c1.size)], c2.members[1:(c2.size)])

    for i in (c1.size + 1):(c1.size + c2.size)          # re-label the new ones
        p = c1.members[i]

        p.cloud = c1
        p.label = UInt32(i - 1)
        if update_hash
            p.hash = c1.hash
        end
    end
    c1.size += c2.size

    if !update_hash
        newc = 0

        if c1.alt_hash_count != 0
            newc += c1.alt_hash_count
        else
            newc += 1
        end

        if c2.alt_hash_count != 0
            newc += c2.alt_hash_count
        else
            newc += 1
        end

        rdf_debuglevel(db) >= 1 &&
            _rdf_dprintf(db, "Cloud %p: %zd alt-hashes\n", _rdf_address(c1), newc)

        new_hashes = Vector{UInt32}(undef, newc)
        oldc = c1.alt_hash_count
        if oldc != 0
            copyto!(new_hashes, 1, c1.alt_hashes, 1, oldc)
        else
            new_hashes[1] = c1.hash
            oldc = 1
        end

        if c2.alt_hash_count != 0
            copyto!(new_hashes, oldc + 1, c2.alt_hashes, 1, c2.alt_hash_count)
        else
            new_hashes[oldc + 1] = c2.hash
        end
        Base.Threads.atomic_fence()
        c1.alt_hashes = new_hashes
        Base.Threads.atomic_fence()
        c1.alt_hash_count = newc
    end

    deferred_finalize(db.defer_all, c2)

    return c1
end

# ORIGINAL: the method of finalize_deferred (deferfree.h) for a cloud: finalize_cloud is its finalizer.
"Finalize a released cloud."
finalize_deferred(ld::PL_local_data, db::rdf_db, mem::predicate_cloud{predicate})::Nothing =
    finalize_cloud(mem, db)

# PORT: rdf_db.c merge_clouds
"Make one cloud of `c1` and `c2`, keeping the hash of the one with most triples (rdf_db.c)."
function merge_clouds(
    db::rdf_db, c1::predicate_cloud{predicate}, c2::predicate_cloud{predicate}, q::Q
)::predicate_cloud{predicate} where {Q}
    cloud = c1

    if c1 !== c2
        tc1 = triples_in_predicate_cloud(c1)
        if tc1 == 0
            cloud = append_clouds(db, c2, c1, true)
        else
            tc2 = triples_in_predicate_cloud(c2)
            if tc2 == 0
                cloud = append_clouds(db, c1, c2, true)
            else
                keep, reindex = tc2 < tc1 ? (c1, c2) : (c2, c1)
                cloud = append_clouds(db, keep, reindex, false)
            end
        end
    end

    invalidateReachability(db, cloud, q)

    return cloud
end

# PORT: rdf_db.c addSubPropertyOf
"Record that the subject of `t` is a sub property of its object (rdf_db.c)."
function addSubPropertyOf(
    ld::PL_local_data, db::rdf_db, t::triple, q::Q
)::Nothing where {Q}
    sub = lookup_predicate(ld, db, ID_ATOM(t.subject_id))
    super = lookup_predicate(ld, db, t.object_resource)

    rdf_debuglevel(db) >= 3 && _rdf_dprintf(
        ld, "addSubPropertyOf(%s, %s)\n", pname(ld, sub), pname(ld, super))

    invalidate_is_leaf(db, super, q, true)

    if add_list(db, sub.subPropertyOf, super)
        add_list(db, super.siblings, sub)
        merge_clouds(
            db, sub.cloud::predicate_cloud{predicate},
            super.cloud::predicate_cloud{predicate}, q
        )
    else
        cloud = super.cloud::predicate_cloud{predicate}
        cloud === sub.cloud || throw(ErrorException("addSubPropertyOf: two clouds"))

        invalidateReachability(db, cloud, q)
    end
    return nothing
end

# PORT: rdf_db.c delSubPropertyOf
"Remove the sub property relation of `t`; the cloud stays whole (rdf_db.c)."
function delSubPropertyOf(
    ld::PL_local_data, db::rdf_db, t::triple, q::Q
)::Nothing where {Q}
    sub = lookup_predicate(ld, db, ID_ATOM(t.subject_id))
    super = lookup_predicate(ld, db, t.object_resource)

    rdf_debuglevel(db) >= 3 && _rdf_dprintf(
        ld, "delSubPropertyOf(%s, %s)\n", pname(ld, sub), pname(ld, super))

    invalidate_is_leaf(db, super, q, false)

    if del_list(db, sub.subPropertyOf, super)
        del_list(db, super.siblings, sub)
    end

    cloud = super.cloud::predicate_cloud{predicate}
    cloud === sub.cloud || throw(ErrorException("delSubPropertyOf: two clouds"))

    invalidateReachability(db, cloud, q)
    return nothing
end

#=******************************
                 *      REACHABILITY MATRIX      *
                 ******************************=#

# PORT: rdf_db.c WBITSIZE
const WBITSIZE = 8 * sizeof(UInt32)

# PORT: rdf_db.c alloc_bitmatrix
# (`byte_size_bitmatrix`, the size of the C's block, is the length of the vector made here.)
"A cleared bit matrix of `w` by `h` (rdf_db.c)."
alloc_bitmatrix(db::rdf_db, w::Int, h::Int)::bitmatrix =
    bitmatrix(w, h, zeros(UInt32, (w * h + WBITSIZE - 1) ÷ WBITSIZE))

# PORT: rdf_db.c free_bitmatrix
"Nothing to do: Julia collects the matrix (rdf_db.c)."
free_bitmatrix(db::rdf_db, bm::bitmatrix)::Nothing = nothing

# PORT: rdf_db.c setbit
"Set the bit (`i`, `j`), counted from 0 (rdf_db.c)."
function setbit(m::bitmatrix, i::Int, j::Int)::Nothing
    ij = m.width * i + j
    w = ij ÷ WBITSIZE
    bit = ij % WBITSIZE

    m.bits[w + 1] |= UInt32(1) << bit
    return nothing
end

# PORT: rdf_db.c testbit
"Whether the bit (`i`, `j`), counted from 0, is set (rdf_db.c)."
function testbit(m::bitmatrix, i::Int, j::Int)::Bool
    ij = m.width * i + j
    w = ij ÷ WBITSIZE
    bit = ij % WBITSIZE

    return (m.bits[w + 1] & (UInt32(1) << bit)) != 0
end

# PORT: rdf_db.c check_labels_predicate_cloud
"Check that each member's label is its place in `cloud`; the size (rdf_db.c)."
function check_labels_predicate_cloud(cloud::predicate_cloud{predicate})::Int
    for i in 1:(cloud.size)
        cloud.members[i].label == i - 1 ||
            throw(ErrorException("check_labels_predicate_cloud: wrong label"))
    end
    return cloud.size
end

# PORT: rdf_db.c update_valid
"Lower the end of `valid` to `change` where both are of one kind of generation (rdf_db.c)."
function update_valid(valid::lifespan, change::gen_t)::Nothing
    if change < valid.died
        if valid.died <= RDF_GEN_MAX ||           # both non-transaction
            change > RDF_GEN_MAX                   # both in transaction
            valid.died = change
        end
    end
    return nothing
end

# PORT: rdf_db.c matching_object_triple_until
"The live triple that matches `p` and has a resource object; `valid` ends where the answer changes (rdf_db.c)."
function matching_object_triple_until(
    ld::PL_local_data, db::rdf_db, t::triple, p::triple, q::Q, flags::UInt8, valid::lifespan
)::Union{Nothing, triple} where {Q}
    t2 = alive_triple(db, q, t)
    if t2 !== nothing
        if match_triples(ld, db, t2, p, q, UInt8(0)) && !t2.object_is_literal
            if t2.lifespan.died != query_max_gen(q)
                if rdf_debuglevel(db) >= 1
                    _rdf_dprintf(ld, "Limit lifespan due to dead: ")
                    print_triple(ld, t2, PRT_GEN | PRT_NL)
                end
                update_valid(valid, t2.lifespan.died)
            end

            return t2
        end
    else
        t3 = deref_triple(db, t)                    # Dubious

        if match_triples(ld, db, t3, p, q, UInt8(0)) && !t3.object_is_literal
            if !t3.erased && !born_lifespan(q, t3.lifespan)
                if rdf_debuglevel(db) >= 1
                    _rdf_dprintf(ld, "Limit lifespan due to new born: ")
                    print_triple(ld, t3, PRT_GEN | PRT_NL)
                end
                update_valid(valid, t3.lifespan.born)
            end
        end
    end

    return nothing
end

# PORT: rdf_db.c fill_reachable
"Set in `bm` the predicates reachable from `p0` through `p` (rdf_db.c)."
function fill_reachable(
    ld::PL_local_data{T}, db::rdf_db, cloud::predicate_cloud{predicate}, bm::bitmatrix,
    p0::predicate, p::predicate, q::Q, valid::lifespan
)::Nothing where {T, Q}
    if !testbit(bm, Int(p0.label), Int(p.label))
        pattern = triple()

        rdf_debuglevel(db) >= 3 && _rdf_dprintf(
            ld, "    Reachable [%s (%d)]\n", pname(ld, p), Int(p.label))
        setbit(bm, Int(p0.label), Int(p.label))
        pattern.subject_id = ATOM_ID(p.name)
        pattern.predicate_r = existing_predicate(
            db, _atom_word!(ld, mk_sym(T, Symbol(URL_subPropertyOf)))
        )
        tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
        init_triple_walker(ld, tw, db, pattern, BY_SP)
        while true
            t = next_triple(tw)
            t === nothing && break

            t2 = matching_object_triple_until(ld, db, t, pattern, q, UInt8(0), valid)
            if t2 !== nothing
                super = lookup_predicate(ld, db, t2.object_resource)
                super.cloud === cloud ||
                    throw(ErrorException("fill_reachable: predicate of another cloud"))
                fill_reachable(ld, db, cloud, bm, p0, super, q, valid)
            end
        end
    end
    return nothing
end

# PORT: rdf_db.c is_transaction_start_gen
"Whether `gen` is the first generation of a transaction (rdf_db.c)."
is_transaction_start_gen(gen::gen_t)::Bool = (gen - RDF_GEN_TBASE) % RDF_GEN_TNEST == 0

# PORT: rdf_db.c init_valid_lifespan
"The lifespan of what is computed now for the query `q` (rdf_db.c)."
function init_valid_lifespan(db::rdf_db, span::lifespan, q::Q)::Nothing where {Q}
    if q.transaction !== nothing && !is_transaction_start_gen(q.tr_gen)
        span.born = q.tr_gen
        span.died = query_max_gen(q)
        add_list(db, q.transaction.transaction_data.lifespans, span)
    else
        span.born = q.rd_gen
        span.died = RDF_GEN_MAX
    end
    return nothing
end

# PORT: rdf_db.c create_reachability_matrix
# DIVERGES: the record is made after the matrix is filled, its lifespan first.
"Compute and publish the reachability matrix of `cloud` for `q` (rdf_db.c)."
function create_reachability_matrix(
    ld::PL_local_data, db::rdf_db, cloud::predicate_cloud{predicate}, q::Q
)::sub_p_matrix where {Q}
    m = alloc_bitmatrix(db, cloud.size, cloud.size)
    span = lifespan(0, 0)

    init_valid_lifespan(db, span, q)

    rdf_debuglevel(db) >= 1 &&
        _rdf_dprintf(ld, "Create matrix for q at %s/%s, valid %s..%s\n",
            gen_name(q.rd_gen), gen_name(q.tr_gen), gen_name(span.born), gen_name(
                span.died
            ))

    check_labels_predicate_cloud(cloud)
    for i in 1:(cloud.size)
        p = cloud.members[i]
        rdf_debuglevel(db) >= 2 && _rdf_dprintf(
            ld, "Reachability for %s (%d)\n", pname(ld, p), Int(p.label))
        fill_reachable(ld, db, cloud, m, p, p, q, span)
    end

    rdf_debuglevel(db) >= 1 && _rdf_dprintf(
        ld, "Created matrix, valid %s..%s\n", gen_name(span.born), gen_name(span.died))

    lock(db.lock_misc)                              # sync with gc_cloud()
    rm = sub_p_matrix(cloud.reachable, span, m)
    cloud.reachable = rm
    unlock(db.lock_misc)

    return rm
end

# PORT: rdf_db.c free_reachability_matrix
"Release the matrix of `rm` (rdf_db.c)."
free_reachability_matrix(db::rdf_db, rm::sub_p_matrix)::Nothing =
    free_bitmatrix(db, rm.matrix)

# PORT: rdf_db.c cloud_of
# DIVERGES: answers the cloud and the label, where C writes the label through a pointer.
"The cloud of `p` and its label there (rdf_db.c)."
function cloud_of(p::predicate)::Tuple{predicate_cloud{predicate}, Int}
    pc = p.cloud::predicate_cloud{predicate}

    pc.merged_into === nothing && return pc, Int(p.label)

    while pc.merged_into === nothing
        pc = pc.merged_into::predicate_cloud{predicate}
    end

    for i in 1:(pc.size)
        if pc.members[i] === p
            return pc, i - 1
        end
    end

    throw(ErrorException("cloud_of: predicate not in its cloud"))
end

# PORT: rdf_db.c isSubPropertyOf
"Whether `sub` is rdfs:subPropertyOf `p`, directly or not, as `q` sees it (rdf_db.c)."
function isSubPropertyOf(
    ld::PL_local_data, db::rdf_db, sub::predicate, p::predicate, q::Q
)::Bool where {Q}
    sub !== p || throw(ErrorException("isSubPropertyOf: a predicate with itself"))

    pc, sub_label = cloud_of(sub)
    other, p_label = cloud_of(p)
    if pc === other
        max_label = sub_label > p_label ? sub_label : p_label

        rm = pc.reachable
        while rm !== nothing
            if alive_lifespan(db, q, rm.lifespan) && max_label < rm.matrix.width
                return testbit(rm.matrix, sub_label, p_label)
            end
            rm = rm.older
        end

        made = create_reachability_matrix(ld, db, pc, q)
        # assert(alive_lifespan(q, &rm->lifespan)): from debug level 2 on the call writes its line
        alive_lifespan(db, q, made.lifespan) ||
            throw(ErrorException("isSubPropertyOf: the new matrix is not alive"))
        return testbit(made.matrix, sub_label, p_label)
    end

    return false
end

# PORT: rdf_db.c is_leaf_predicate
# DIVERGES: the answer of a new record starts as true, the value when the walk meets no live sub property; C does
# not set it before the walk. The record is made before its lifespan is set, as in C.
"Whether `p` has no sub properties, as `q` sees it (rdf_db.c)."
function is_leaf_predicate(
    ld::PL_local_data{T}, db::rdf_db, p::predicate, q::Q
)::Bool where {T, Q}
    pattern = triple()

    data = p.is_leaf
    while data !== nothing
        if alive_lifespan(db, q, data.lifespan)
            return data.is_leaf
        end
        data = data.older
    end

    made = is_leaf(nothing, lifespan(0, 0), true)
    init_valid_lifespan(db, made.lifespan, q)

    pattern.predicate_r = existing_predicate(
        db, _atom_word!(ld, mk_sym(T, Symbol(URL_subPropertyOf)))
    )
    if pattern.predicate_r !== nothing
        pattern.object_resource = p.name

        tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
        init_triple_walker(ld, tw, db, pattern, BY_PO)
        while true
            t = next_triple(tw)
            t === nothing && break

            t2 = matching_object_triple_until(
                ld, db, t, pattern, q, UInt8(0), made.lifespan
            )
            if t2 !== nothing
                made.is_leaf = false
                break
            else
                made.is_leaf = true
            end
        end
    else                                          # rdfs:subPropertyOf doesn't exist
        made.is_leaf = true                       # so all preds are leafs
    end

    lock(db.lock_misc)
    made.older = p.is_leaf
    p.is_leaf = made
    unlock(db.lock_misc)

    return made.is_leaf
end

# PORT: rdf_db.c invalidate_is_leaf
# DIVERGES: the database is an argument (`queryWriteGen` takes it).
"End the live leaf records of `p` when a sub property is added (`add`) or deleted (rdf_db.c)."
function invalidate_is_leaf(db::rdf_db, p::predicate, q::Q, add::Bool)::Nothing where {Q}
    gen_max = query_max_gen(q)

    il = p.is_leaf
    while il !== nothing
        if il.lifespan.died == gen_max
            if !(add && !il.is_leaf)
                il.lifespan.died = queryWriteGen(db, q)
            end
        end
        il = il.older
    end
    return nothing
end

# PORT: rdf_db.c gc_is_leaf
# DIVERGES: Julia collects the unlinked record; C defers its release.
"Unlink the leaf records of `p` that died before `gen` (rdf_db.c)."
function gc_is_leaf(db::rdf_db, p::predicate, gen::gen_t)::Nothing
    prev::Union{Nothing, is_leaf} = nothing
    il = p.is_leaf
    while il !== nothing
        older = il.older

        if il.lifespan.died < gen
            if prev !== nothing
                prev.older = older
            else
                lock(db.lock_misc)                  # sync with
                p.is_leaf = older                   # is_leaf_predicate()
                unlock(db.lock_misc)
            end

            il.lifespan.born = 0
            il.lifespan.died = 0
        else
            prev = il
        end
        il = older
    end
    return nothing
end

# PORT: rdf_db.c free_is_leaf
"Drop all leaf records of `p` (rdf_db.c)."
function free_is_leaf(db::rdf_db, p::predicate)::Nothing
    p.is_leaf = nothing
    return nothing
end

# PORT: rdf_db.c check_predicate_cloud
# DIVERGES: the engine is an argument, for its error stream.
"The number of inconsistencies between `c` and its members (rdf_db.c)."
function check_predicate_cloud(
    ld::PL_local_data, c::predicate_cloud{predicate}
)::Int
    errors = 0

    for i in 1:(c.size)
        p = c.members[i]

        if p.label != i - 1
            _rdf_dprintf(ld, "Wrong label for %s (%d != %d\n", pname(ld, p), i - 1,
                Int(p.label))
            errors += 1
        end
        if p.hash != c.hash
            _rdf_dprintf(ld, "Hash of %s doesn't match cloud hash\n", pname(ld, p))
            errors += 1                             # this is now normal!
        end
        if p.cloud !== c
            _rdf_dprintf(ld, "Wrong cloud of %s\n", pname(ld, p))
            errors += 1
        end
    end

    return errors
end

#=******************************
                 *       BRANCHING FACTORS       *
                 ******************************=#

# PORT: rdf_db.c update_predicate_counts
"Recompute the distinct subjects and objects of `p` if they are dirty (rdf_db.c)."
function update_predicate_counts(
    ld::PL_local_data, db::rdf_db, p::predicate, which::Int, q::Q
)::Bool where {Q}
    total = 0
    direct = DISTINCT_DIRECT + 1

    if which == DISTINCT_DIRECT
        triple_count = @atomic p.triple_count
        changed = if triple_count >= p.distinct_updated[direct]
            triple_count - p.distinct_updated[direct]
        else
            p.distinct_updated[direct] - triple_count
        end

        changed < p.distinct_updated[direct] && return true

        if triple_count == 0
            p.distinct_count[which + 1] = 0
            p.distinct_subjects[which + 1] = 0
            p.distinct_objects[which + 1] = 0

            return true
        end
    else
        changed =
            Int(@atomic db.queries.generation) - p.distinct_updated[DISTINCT_SUB + 1]

        changed < p.distinct_count[DISTINCT_SUB + 1] && return true
    end

    subject_set = atomset(Union{Nothing, atom_cell}[], 0, 0)
    object_set = atomset(Union{Nothing, atom_cell}[], 0, 0)
    t = triple()

    t.predicate_r = p
    t.indexed |= BY_P

    init_atomset(subject_set)
    init_atomset(object_set)
    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
    init_triple_walker(ld, tw, db, t, Int(t.indexed))
    while true
        byp = next_triple(tw)
        byp === nothing && break

        if byp.lifespan.died == RDF_GEN_MAX && !byp.is_duplicate
            bp = byp.predicate_r::predicate
            if bp === p ||
                (which != DISTINCT_DIRECT && isSubPropertyOf(ld, db, bp, p, q))
                total += 1
                add_atomset(subject_set, ID_ATOM(byp.subject_id))
                add_atomset(object_set, word(object_hash(ld, byp)))    # NOTE: not exact!
            end
        end
    end

    p.distinct_count[which + 1] = total
    p.distinct_subjects[which + 1] = subject_set.count
    p.distinct_objects[which + 1] = object_set.count

    if which == DISTINCT_DIRECT
        p.distinct_updated[direct] = total
    else
        p.distinct_updated[DISTINCT_SUB + 1] = Int(@atomic db.queries.generation)
    end

    rdf_debuglevel(db) >= 1 &&
        _rdf_dprintf(ld, "%s: distinct subjects (%s): %ld, objects: %ld\n",
            _rdf_atom_chars(ld, p.name), which == DISTINCT_DIRECT ? "rdf" : "rdfs",
            p.distinct_subjects[which + 1], p.distinct_objects[which + 1])

    return true
end

# PORT: rdf_db.c invalidate_distinct_counts
"Make the rdfs counts of all predicates dirty (rdf_db.c)."
function invalidate_distinct_counts(db::rdf_db)::Nothing
    i = 0
    while i < (@atomic db.predicates.bucket_count)
        block, slot = pred_hash_slot(db.predicates, i)
        p = block[slot]

        while p !== nothing
            p.distinct_updated[DISTINCT_SUB + 1] = 0
            p.distinct_count[DISTINCT_SUB + 1] = 0
            p.distinct_subjects[DISTINCT_SUB + 1] = 0
            p.distinct_objects[DISTINCT_SUB + 1] = 0
            p = @atomic p.next
        end
        i += 1
    end
    return nothing
end

# PORT: rdf_db.c subject_branch_factor
"The average number of triples of `p` for each subject (rdf_db.c)."
function subject_branch_factor(
    ld::PL_local_data, db::rdf_db, p::predicate, q::Q, which::Int
)::Float64 where {Q}
    update_predicate_counts(ld, db, p, which, q) || return 0.0

    p.distinct_subjects[which + 1] == 0 && return 0.0           # 0 --> 0

    return p.distinct_count[which + 1] / p.distinct_subjects[which + 1]
end

# PORT: rdf_db.c object_branch_factor
"The average number of triples of `p` for each object (rdf_db.c)."
function object_branch_factor(
    ld::PL_local_data, db::rdf_db, p::predicate, q::Q, which::Int
)::Float64 where {Q}
    update_predicate_counts(ld, db, p, which, q) || return 0.0

    p.distinct_objects[which + 1] == 0 && return 0.0            # 0 --> 0

    return p.distinct_count[which + 1] / p.distinct_objects[which + 1]
end
