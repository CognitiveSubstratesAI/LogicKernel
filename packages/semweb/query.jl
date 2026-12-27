# UPSTREAM: swipl-devel packages/semweb/query.c @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/query.h @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/buffer.h @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2017, VU University Amsterdam
# Also (query.h): Copyright (c)  2011-2015, VU University Amsterdam
#
# The queries, transactions and generations of the database. The records are in rdf_db_types.jl.
# S13RDF13: gen_name. S13RDF14: the rest. The functions of rdf_db.c that add, erase and broadcast triples are in the
# rdf_db_*.jl files.
#
# LOCK ORDER, as query.c takes them:
#   * `queries.query_lock` (query.lock: the per-thread tables) and `query_stack.lock` (the blocks of one stack)
#     are leaves: nothing else is taken while one of them is held.
#   * `queries.generation_lock` comes BEFORE `queries.write_lock` (del_triples, update_triples,
#     commit_transaction).
#   * add_triples takes `write_lock` and releases it before it takes `generation_lock`: never nested that way.

# PORT: query.c rdf_thread_info
"The data of thread `tid` in `db`, made on first use (query.c)."
function rdf_thread_info(db::rdf_db, tid::Int)::thread_info
    qa = db.queries
    idx = rdf_MSB(tid)

    block = qa.per_thread[idx + 1]
    if block === nothing
        lock(qa.query_lock)
        try
            block = qa.per_thread[idx + 1]
            if block === nothing
                block = Union{Nothing, thread_info}[nothing for _ in 1:BLOCKLEN(idx)]
                qa.per_thread[idx + 1] = block
            end
        finally
            unlock(qa.query_lock)
        end
    end

    at = _thread_slot(idx, tid)
    ti = block[at]
    if ti === nothing
        lock(qa.query_lock)
        try
            ti = block[at]
            if ti === nothing
                ti = thread_info(init_query_stack(tid))
                Base.Threads.atomic_fence()
                block[at] = ti
                if tid > qa.thread_max
                    qa.thread_max = tid
                end
            end
        finally
            unlock(qa.query_lock)
        end
    end

    return ti
end

# ORIGINAL: C indexes block `idx` with `tid` itself, its pointer rebased.
_thread_slot(idx::Int, tid::Int)::Int = idx == 0 ? tid + 1 : tid - BLOCKLEN(idx) + 1

# PORT: query.c oldest_query_geneneration
# DIVERGES: answers the two generations, where C writes the second into `reindex_gen`.
"The oldest generation an open query or a snapshot reads, and the oldest reindex generation (query.c)."
function oldest_query_geneneration(db::rdf_db)::Tuple{gen_t, gen_t}
    gen = db.snapshots.keep
    ren = RDF_GEN_MAX
    qa = db.queries

    rdf_debuglevel(db) >= 20 && db.snapshots.keep != RDF_GEN_MAX &&
        _rdf_dprintf(db, "Oldest snapshot gen = %s\n", gen_name(db.snapshots.keep))

    for tid in 1:qa.thread_max
        tis = qa.per_thread[rdf_MSB(tid) + 1]
        tis === nothing && continue
        ti = tis[_thread_slot(rdf_MSB(tid), tid)]
        ti === nothing && continue
        qs = ti.queries

        if qs.top > 0
            q = qs.preallocated[1]

            rdf_debuglevel(db) >= 10 &&
                _rdf_dprintf(db, "Thread %d: %d queries; oldest gen %s\n",
                    tid, qs.top, gen_name(q.rd_gen))

            if q.rd_gen < gen
                gen = q.rd_gen
            end
            if q.reindex_gen < ren
                ren = q.reindex_gen
            end
        elseif rdf_debuglevel(db) >= 11
            _rdf_dprintf(db, "Thread %d: no queries\n", tid)
        end
    end

    return (gen, ren)
end

# PORT: query.c preinit_query
"Set the fields of a new query record that stay (query.c)."
function preinit_query(q::rdf_query, parent::Union{Nothing, rdf_query}, depth::Int)::Nothing
    q.parent = q
    q.depth = depth
    return nothing
end

# ORIGINAL: C's memset() of a query record.
_new_query(qs::query_stack)::rdf_query = rdf_query(
    gen_t(0),
    gen_t(0),
    gen_t(0),
    gen_t(0),
    nothing,
    qs,
    Q_NORMAL,
    0,
    nothing,
    transaction_data(nothing, nothing, nothing, term_t(0), rdf_list{lifespan}())
)

# PORT: query.c init_query_stack
# DIVERGES: answers the stack, and takes the thread id of the caller, which C asks PL_thread_self() for.
"A new query stack for thread `tid` (query.c)."
function init_query_stack(tid::Int)::query_stack
    qs = query_stack(
        Union{Nothing, Vector{rdf_query}}[nothing for _ in 1:MAX_QBLOCKS],
        rdf_query[],
        ReentrantLock(),
        nothing,
        gen_t(0),
        gen_t(0),
        0
    )
    qs.tr_gen_base = RDF_GEN_TBASE + gen_t(tid) * RDF_GEN_TNEST
    qs.tr_gen_max = qs.tr_gen_base + (RDF_GEN_TNEST - 1)

    parent = nothing
    for i in 0:3
        q = _new_query(qs)
        push!(qs.preallocated, q)
        preinit_query(q, parent, i)
        parent = q
    end

    return qs
end

# PORT: query.c alloc_query
# DIVERGES: takes the engine, for the resource error; the allocation does not answer NULL.
"The record for the next depth of `qs`; `nothing` with a resource error beyond MAX_QBLOCKS (query.c)."
function alloc_query(ld::PL_local_data, qs::query_stack)::Union{Nothing, rdf_query}
    depth = qs.top
    b = rdf_MSB(depth)

    if b >= MAX_QBLOCKS
        PL_resource_error(ld, "open_rdf_queries")
        return nothing
    end

    b < 3 && return qs.preallocated[depth + 1]

    first = BLOCKLEN(b)                           # the depth the block starts at
    block = qs.blocks[b + 1]
    block !== nothing && return block[depth - first + 1]

    lock(qs.lock)
    try
        if qs.blocks[b + 1] === nothing
            ql = rdf_query[_new_query(qs) for _ in 1:first]
            parent = b == 3 ? qs.preallocated[4] : (qs.blocks[b]::Vector{rdf_query})[end]
            for i in first:(2 * first - 1)
                q = ql[i - first + 1]
                preinit_query(q, parent, i)
                parent = q
            end
            Base.Threads.atomic_fence()
            qs.blocks[b + 1] = ql
        end
    finally
        unlock(qs.lock)
    end

    return (qs.blocks[b + 1]::Vector{rdf_query})[depth - first + 1]
end

# PORT: query.c push_query
"Put `q` on its stack and register it as a reader (query.c)."
function push_query(db::rdf_db, q::rdf_query)::Nothing
    enter_scan(db.defer_all)
    q.stack.top += 1
    return nothing
end

# PORT: query.c pop_query
"Take `q` off its stack and unregister the reader (query.c)."
function pop_query(ld::PL_local_data, db::rdf_db, q::rdf_query)::Nothing
    q.stack.top -= 1
    exit_scan(db.defer_all, ld, db)
    return nothing
end

# PORT: query.c open_query
# DIVERGES: takes the engine, for the thread id and errors.
"Open a query on `db`, seeing the current generation or that of the transaction (query.c)."
function open_query(ld::PL_local_data, db::rdf_db)::Union{Nothing, rdf_query}
    tid = PL_thread_self(ld)
    ti = rdf_thread_info(db, tid)
    q = alloc_query(ld, ti.queries)

    q === nothing && return nothing
    q.type_ = Q_NORMAL
    q.transaction = ti.queries.transaction
    q.reindex_gen = gen_t(db.reindexed)
    tr = q.transaction
    if tr !== nothing                             # Query inside a transaction
        q.rd_gen = tr.rd_gen
        q.tr_gen = tr.wr_gen
        q.wr_gen = tr.wr_gen
    else
        q.rd_gen = @atomic db.queries.generation
        q.tr_gen = RDF_GEN_TBASE
        q.wr_gen = RDF_GEN_UNDEF
    end

    push_query(db, q)

    return q
end

# PORT: query.c open_transaction
# DIVERGES: takes the engine, for the thread id and errors.
"Open a transaction on `db`, optionally from the snapshot `ss`; it collects the changes (query.c)."
function open_transaction(
    ld::PL_local_data,
    db::rdf_db,
    added::triple_buffer,
    deleted::triple_buffer,
    updated::triple_buffer,
    ss::Union{Nothing, snapshot}
)::Union{Nothing, rdf_query}
    tid = PL_thread_self(ld)
    ti = rdf_thread_info(db, tid)
    q = alloc_query(ld, ti.queries)

    q === nothing && return nothing
    q.type_ = Q_TRANSACTION
    q.transaction = ti.queries.transaction
    q.reindex_gen = RDF_GEN_MAX                   # should not get this down

    tr = q.transaction
    if ss !== nothing && ss !== SNAPSHOT_ANONYMOUS
        ss_tid = snapshot_thread(ss)
        @assert ss_tid == 0 || ss_tid == tid

        q.rd_gen = ss.rd_gen
        q.tr_gen = ss.tr_gen
    elseif tr !== nothing                         # nested transaction
        q.rd_gen = tr.rd_gen
        q.tr_gen = tr.wr_gen
    else
        q.rd_gen = @atomic db.queries.generation
        q.tr_gen = ti.queries.tr_gen_base
    end

    q.wr_gen = q.tr_gen
    ti.queries.transaction = q

    init_triple_buffer(added)
    init_triple_buffer(deleted)
    init_triple_buffer(updated)
    q.transaction_data.added = added
    q.transaction_data.deleted = deleted
    q.transaction_data.updated = updated

    push_query(db, q)

    return q
end

# PORT: query.c close_query
# DIVERGES: takes the engine and the database, which the query does not hold.
"Close the query `q` (query.c)."
function close_query(ld::PL_local_data, db::rdf_db, q::rdf_query)::Nothing
    pop_query(ld, db, q)
    return nothing
end

# PORT: query.c empty_transaction
"Has the transaction `q` changed nothing (query.c)?"
function empty_transaction(q::rdf_query)::Bool
    td = q.transaction_data
    return is_empty_buffer(td.added::triple_buffer) &&
           is_empty_buffer(td.deleted::triple_buffer) &&
           is_empty_buffer(td.updated::triple_buffer)
end

# PORT: buffer.h init_triple_buffer
"Empty the buffer `b` (buffer.h)."
function init_triple_buffer(b::triple_buffer)::Nothing
    empty!(b.items)
    return nothing
end

# PORT: buffer.h is_empty_buffer
"Is the buffer `b` empty (buffer.h)?"
is_empty_buffer(b::triple_buffer)::Bool = isempty(b.items)

# PORT: buffer.h buffer_triple
"Add `t` to the buffer `b` (buffer.h)."
function buffer_triple(b::triple_buffer, t::triple)::Bool
    push!(b.items, t)
    return true
end

# PORT: buffer.h free_triple_buffer
"Release what the buffer `b` holds (buffer.h)."
function free_triple_buffer(b::triple_buffer)::Nothing
    empty!(b.items)
    return nothing
end

# PORT: query.c gen_name
# DIVERGES: answers a new string, where C writes into `buf` or a static one.
"The name of the generation `gen` (query.c)."
function gen_name(gen::gen_t)::String
    gen == RDF_GEN_UNDEF && return "GEN_UNDEF"
    gen == RDF_GEN_MAX && return "GEN_MAX"
    gen == RDF_GEN_PREHIST && return "GEN_PREHIST"
    if gen >= RDF_GEN_TBASE
        tid = ((gen - RDF_GEN_TBASE) ÷ RDF_GEN_TNEST) % Int32
        r = (gen - RDF_GEN_TBASE) % RDF_GEN_TNEST

        if r == RDF_GEN_TNEST - 1
            return string("T", tid, "+GEN_TNEST")
        end
        return string("T", tid, "+", r % Int64)
    end
    return string(gen % Int64)
end

# PORT: query.c alive_lifespan
# DIVERGES: takes the database, which the query does not hold.
"Is `span` visible to the query `q` (query.c)?"
function alive_lifespan(db::rdf_db, q::rdf_query, span::lifespan)::Bool
    rdf_debuglevel(db) >= 2 &&
        _rdf_dprintf(db, "q: rd_gen=%s; tr_gen=%s; t: %s..%s\n", gen_name(q.rd_gen),
            gen_name(q.tr_gen), gen_name(span.born), gen_name(span.died))

    if q.rd_gen >= span.born && q.rd_gen < span.died
        is_wr_transaction_gen(q, span.died) && q.tr_gen >= span.died && return false
        return true
    else                                          # created/died in transaction
        if is_wr_transaction_gen(q, span.born)
            q.tr_gen >= span.born && q.tr_gen < span.died && return true
        end
    end
    return false
end

# PORT: query.c born_lifespan
"Was `span` born as far as the query `q` sees (query.c)?"
function born_lifespan(q::rdf_query, span::lifespan)::Bool
    q.rd_gen >= span.born && return true
    is_wr_transaction_gen(q, span.born) && q.tr_gen >= span.born && return true
    return false
end

# PORT: query.h deref_triple
"The current version of a triple that was reindexed (query.h)."
function deref_triple(db::rdf_db, t::triple)::triple
    while true
        r = @atomic t.reindexed
        r == 0 && return t
        t = fetch_triple(db.triple_array, r)::triple
    end
end

# PORT: query.h alive_triple
# DIVERGES: takes the database, which the query does not hold.
"The current version of `t` if it is alive for `q`, else `nothing` (query.h)."
function alive_triple(db::rdf_db, q::rdf_query, t::triple)::Union{Nothing, triple}
    while true
        r = @atomic t.reindexed
        r == 0 && break
        t.lifespan.died < q.reindex_gen && return nothing
        t = fetch_triple(db.triple_array, r)::triple
    end
    return alive_lifespan(db, q, t.lifespan) ? t : nothing
end

# PORT: query.h overlap_lifespan
"Do the two lifespans share a generation (query.h)?"
function overlap_lifespan(l1::lifespan, l2::lifespan)::Bool
    (l1.died < l2.born || l2.died < l1.born) && return false
    return true
end

# PORT: query.h queryWriteGen
# DIVERGES: takes the database, which the query does not hold.
"The generation `q` writes in (query.h)."
function queryWriteGen(db::rdf_db, q::rdf_query)::gen_t
    tr = q.transaction
    tr !== nothing && return tr.wr_gen
    return @atomic db.queries.generation
end

# PORT: query.h setWriteGen
# DIVERGES: takes the database, which the query does not hold.
"Set the generation `q` writes in (query.h)."
function setWriteGen(db::rdf_db, q::rdf_query, gen::gen_t)::Nothing
    tr = q.transaction
    if tr !== nothing
        tr.wr_gen = gen
    else
        @atomic db.queries.generation = gen
    end
    return nothing
end

# PORT: query.h query_max_gen
"The newest generation of where `q` writes (query.h)."
query_max_gen(q::rdf_query)::gen_t =
    q.transaction !== nothing ? q.stack.tr_gen_max : RDF_GEN_MAX

# PORT: query.h transaction_max_gen
"The newest transaction generation of the thread of `q` (query.h)."
transaction_max_gen(q::rdf_query)::gen_t = q.stack.tr_gen_max

# PORT: query.h is_wr_transaction_gen
"Is `gen` a transaction generation of the thread of `q` (query.h)?"
is_wr_transaction_gen(q::rdf_query, gen::gen_t)::Bool =
    gen >= q.stack.tr_gen_base && gen <= q.stack.tr_gen_max

# PORT: query.c ADD_CHUNK_SIZE
const ADD_CHUNK_SIZE = 50

# PORT: query.c add_triples
# DIVERGES: takes the engine, to broadcast, and the database, which the query does not hold.
"Add the first `count` of `triples`, all visible from one new generation (query.c)."
function add_triples(
    ld::PL_local_data, db::rdf_db, q::rdf_query, triples::Vector{triple}, count::Int
)::Bool
    for i in 1:count                              # pre-lock phase
        prelink_triple(ld, db, triples[i], q)
    end
    consider_triple_rehash(ld, db, count)

    gen_max = query_max_gen(q)                    # Add the triples in the future
    i = 1
    while i <= count
        echunk = min(i + ADD_CHUNK_SIZE, count + 1)

        lock(db.queries.write_lock)
        try
            while i < echunk
                t = triples[i]

                t.lifespan.born = gen_max
                t.lifespan.died = gen_max
                link_triple(ld, db, t, q)
                i += 1
            end
        finally
            unlock(db.queries.write_lock)
        end
    end

    lock(db.queries.generation_lock)              # generation update
    try
        gen = queryWriteGen(db, q) + 1
        for j in 1:count
            triples[j].lifespan.born = gen
        end
        setWriteGen(db, q, gen)
    finally
        unlock(db.queries.generation_lock)
    end

    tr = q.transaction
    if tr !== nothing
        added = tr.transaction_data.added::triple_buffer
        for j in 1:count
            postlink_triple(ld, db, triples[j], q)
            buffer_triple(added, triples[j])
        end
    else
        for j in 1:count
            postlink_triple(ld, db, triples[j], q)
        end

        if rdf_is_broadcasting(db, UInt32(EV_ASSERT) | UInt32(EV_ASSERT_LOAD))
            for j in 1:count
                t = triples[j]
                id = t.loaded ? EV_ASSERT_LOAD : EV_ASSERT

                rdf_broadcast(ld, db, id, t, nothing) || return false
            end
        end
    end

    return true
end

# PORT: query.c del_triples
# DIVERGES: takes the engine and the database.
"Delete the first `count` of `triples` in one new generation (query.c)."
function del_triples(
    ld::PL_local_data, db::rdf_db, q::rdf_query, triples::Vector{triple}, count::Int
)::Bool
    count == 0 && return true
    rdf_create_gc_thread(ld, db)

    lock(db.queries.generation_lock)
    try
        lock(db.queries.write_lock)
        try
            gen = queryWriteGen(db, q) + 1

            for i in 1:count
                t = deref_triple(db, triples[i])
                t.lifespan.died = gen
                del_triple_consequences(ld, db, t, q)
                tr = q.transaction
                if tr !== nothing
                    buffer_triple(tr.transaction_data.deleted::triple_buffer, t)
                else
                    erase_triple(ld, db, t, q)
                end
            end

            setWriteGen(db, q, gen)
        finally
            unlock(db.queries.write_lock)
        end
    finally
        unlock(db.queries.generation_lock)
    end

    if q.transaction === nothing && rdf_is_broadcasting(db, UInt32(EV_RETRACT))
        for i in 1:count
            t = deref_triple(db, triples[i])

            rdf_broadcast(ld, db, EV_RETRACT, t, nothing) || return false
        end
    end

    return true
end

# PORT: query.c update_triples
# DIVERGES: takes the engine and the database; C's `new` is `new_`.
"Replace each of the `old` triples that has a partner in `new_`, in one new generation (query.c)."
function update_triples(
    ld::PL_local_data,
    db::rdf_db,
    q::rdf_query,
    old::Vector{triple},
    new_::Vector{Union{Nothing, triple}},
    count::Int
)::Bool
    count == 0 && return true
    rdf_create_gc_thread(ld, db)

    for i in 1:count
        t = new_[i]
        t !== nothing && prelink_triple(ld, db, t, q)
    end

    lock(db.queries.generation_lock)
    try
        lock(db.queries.write_lock)
        try
            gen = queryWriteGen(db, q) + 1
            gen_max = query_max_gen(q)

            for i in 1:count
                n = new_[i]                       # new, cannot be reindexed
                n === nothing && continue
                o = deref_triple(db, old[i])

                o.lifespan.died = gen
                n.lifespan.born = gen
                n.lifespan.died = gen_max
                link_triple(ld, db, n, q)
                del_triple_consequences(ld, db, o, q)
                tr = q.transaction
                if tr !== nothing
                    updated = tr.transaction_data.updated::triple_buffer
                    buffer_triple(updated, old[i])
                    buffer_triple(updated, n)
                else
                    erase_triple(ld, db, old[i], q)
                end
            end

            setWriteGen(db, q, gen)
        finally
            unlock(db.queries.write_lock)
        end
    finally
        unlock(db.queries.generation_lock)
    end

    consider_triple_rehash(ld, db, 1)

    if q.transaction === nothing && rdf_is_broadcasting(db, UInt32(EV_UPDATE))
        for i in 1:count
            t = new_[i]
            if t !== nothing
                postlink_triple(ld, db, t, q)

                rdf_broadcast(ld, db, EV_UPDATE, old[i], t) || return false
            end
        end
    else
        for i in 1:count
            t = new_[i]
            t !== nothing && postlink_triple(ld, db, t, q)
        end
    end

    return true
end

# PORT: query.c invalidate_lifespans_transaction
"Kill the lifespans the transaction `q` made and empty its list (query.c)."
function invalidate_lifespans_transaction(q::rdf_query)::Nothing
    lifespans = q.transaction_data.lifespans
    c = @atomic lifespans.head

    while c !== nothing
        c.value.died = RDF_GEN_PREHIST
        c = @atomic c.next
    end

    @atomic lifespans.head = nothing
    @atomic lifespans.tail = nothing
    return nothing
end

# PORT: query.c close_transaction
# DIVERGES: takes the engine and the database.
"Drop what the transaction `q` collected and close it (query.c)."
function close_transaction(ld::PL_local_data, db::rdf_db, q::rdf_query)::Nothing
    @assert q.type_ == Q_TRANSACTION

    free_triple_buffer(q.transaction_data.added::triple_buffer)
    free_triple_buffer(q.transaction_data.deleted::triple_buffer)
    free_triple_buffer(q.transaction_data.updated::triple_buffer)
    invalidate_lifespans_transaction(q)

    q.stack.transaction = q.transaction

    close_query(ld, db, q)
    return nothing
end

# PORT: query.c commit_add
# DIVERGES: takes the database.
"Make the triple `t` added by the transaction `q` visible to its parent in `gen` (query.c)."
function commit_add(
    ld::PL_local_data, db::rdf_db, q::rdf_query, gen_max::gen_t, gen::gen_t, t::triple
)::Nothing
    t = deref_triple(db, t)

    if t.lifespan.died == gen_max
        t.lifespan.born = gen
        add_triple_consequences(ld, db, t, q)
        tr = q.transaction
        if tr !== nothing
            buffer_triple(tr.transaction_data.added::triple_buffer, t)
        else
            t.lifespan.died = RDF_GEN_MAX
        end
    end
    return nothing
end

# PORT: query.c commit_del
# DIVERGES: takes the database.
"Carry the deletion of `t` by the transaction `q` to its parent in `gen` (query.c)."
function commit_del(
    ld::PL_local_data, db::rdf_db, q::rdf_query, gen::gen_t, t::triple)::Nothing
    t = deref_triple(db, t)

    if is_wr_transaction_gen(q, t.lifespan.died)
        t.lifespan.died = gen
        tr = q.transaction
        if tr !== nothing
            del_triple_consequences(ld, db, t, q)
            buffer_triple(tr.transaction_data.deleted::triple_buffer, t)
        else
            erase_triple(ld, db, t, q)
        end
    end
    return nothing
end

# PORT: query.c commit_transaction
# DIVERGES: takes the engine and the database.
# When a broadcast fails (a monitor raised) `q` stays open, as in C (test/library/test_s13rdfmon_wb.jl).
"Commit the transaction `q` into its parent and broadcast the changes at the outer level (query.c)."
function commit_transaction(ld::PL_local_data, db::rdf_db, q::rdf_query)::Bool
    added = q.transaction_data.added::triple_buffer
    deleted = q.transaction_data.deleted::triple_buffer
    updated = q.transaction_data.updated::triple_buffer
    gen = RDF_GEN_UNDEF

    lock(db.queries.generation_lock)
    try
        lock(db.queries.write_lock)
        try
            gen = queryWriteGen(db, q) + 1
            gen_max = transaction_max_gen(q)

            for t in added.items                  # added triples
                commit_add(ld, db, q, gen_max, gen, t)
            end
            for t in deleted.items                # deleted triples
                commit_del(ld, db, q, gen, t)
            end
            for i in 1:2:length(updated.items)    # updated triples
                to = updated.items[i]
                tn = updated.items[i + 1]
                commit_del(ld, db, q, gen, to)
                commit_add(ld, db, q, gen_max, gen, tn)
            end

            setWriteGen(db, q, gen)
        finally
            unlock(db.queries.write_lock)
        end
    finally
        unlock(db.queries.generation_lock)
    end

    q.stack.transaction = q.transaction           # do not nest monitor calls inside the transaction

    if q.transaction === nothing                  # Broadcast new triples
        if rdf_is_broadcasting(db, UInt32(EV_RETRACT))
            for t in deleted.items
                if t.lifespan.died == gen
                    rdf_broadcast(ld, db, EV_RETRACT, t, nothing) || return false
                end
            end
        end
        if rdf_is_broadcasting(db, UInt32(EV_ASSERT) | UInt32(EV_ASSERT_LOAD))
            for t in added.items
                if t.lifespan.born == gen
                    id = t.loaded ? EV_ASSERT_LOAD : EV_ASSERT
                    rdf_broadcast(ld, db, id, t, nothing) || return false
                end
            end
        end
        if rdf_is_broadcasting(db, UInt32(EV_UPDATE))
            for i in 1:2:length(updated.items)
                to = updated.items[i]
                tn = updated.items[i + 1]
                if to.lifespan.died == gen && tn.lifespan.born == gen
                    rdf_broadcast(ld, db, EV_UPDATE, to, tn) || return false
                end
            end
        end
    end

    close_transaction(ld, db, q)

    return true
end

# PORT: query.c discard_transaction
# DIVERGES: takes the engine and the database.
"Revert what the transaction `q` did and close it (query.c)."
function discard_transaction(ld::PL_local_data, db::rdf_db, q::rdf_query)::Bool
    gen_max = transaction_max_gen(q)
    updated = q.transaction_data.updated::triple_buffer

    for t in (q.transaction_data.added::triple_buffer).items
        if is_wr_transaction_gen(q, t.lifespan.born)          # revert creation of new
            t = deref_triple(db, t)
            t.lifespan.died = RDF_GEN_PREHIST
            erase_triple(ld, db, t, q)
        end
    end
    for t in (q.transaction_data.deleted::triple_buffer).items
        if is_wr_transaction_gen(q, t.lifespan.died)          # revert deletion of old
            t = deref_triple(db, t)
            t.lifespan.died = gen_max
        end
    end
    for i in 1:2:length(updated.items)
        to = updated.items[i]
        tn = updated.items[i + 1]
        if is_wr_transaction_gen(q, to.lifespan.died)         # revert deletion of old
            to = deref_triple(db, to)
            to.lifespan.died = gen_max
        end
        if is_wr_transaction_gen(q, tn.lifespan.born) && tn.lifespan.died == gen_max
            tn = deref_triple(db, tn)                         # revert creation of new
            tn.lifespan.died = RDF_GEN_PREHIST
            erase_triple(ld, db, tn, q)
        end
    end

    close_transaction(ld, db, q)

    return true
end
