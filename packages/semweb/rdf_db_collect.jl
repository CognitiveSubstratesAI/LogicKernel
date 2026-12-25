# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# packages/semweb/rdf_db.c — reindexing, garbage collection of triples and the GC thread (S13RDF26).
# NOT PORTED: TMAGIC(), for a debugging build.

                 #=******************************
                 *          REINDEXING          *
                 ******************************=#

# PORT: rdf_db.c reindex_triple
# DIVERGES: the engine is an argument; C copies the struct, here field by field (the new cell's chain links
# start empty, as after C's memset, and its id is given by register_triple).
"Copy `t` into the chains of its new hash buckets; `t` stays for the old queries (rdf_db.c)."
function reindex_triple(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    t2 = alloc_triple()

    t2.lifespan.born = t.lifespan.born
    t2.lifespan.died = t.lifespan.died
    t2.subject_id = t.subject_id
    t2.graph_id = t.graph_id
    t2.predicate_r = t.predicate_r
    t2.predicate_u = t.predicate_u
    t2.object_literal = t.object_literal
    t2.object_resource = t.object_resource
    @atomic t2.reindexed = @atomic t.reindexed
    t2.tp_end = t.tp_end
    t2.line = t.line
    t2.object_is_literal = t.object_is_literal
    t2.resolve_pred = t.resolve_pred
    t2.indexed = t.indexed
    t2.match_ = t.match_
    t2.inversed = t.inversed
    t2.is_duplicate = t.is_duplicate
    t2.allocated = t.allocated
    t2.atoms_locked = t.atoms_locked
    t2.linked = t.linked
    t2.loaded = t.loaded
    t2.erased = t.erased
    t2.lingering = t.lingering
    t2.has_reindex_prev = true
    register_triple(db, t2)
    lock(db.queries.write_lock)
    try
        link_triple_hash(ld, db, t2)
        @atomic t.reindexed = T_ID(t2)
        t.lifespan.died = gen_t(db.reindexed)
        db.reindexed += 1
        lit = t2.object_literal
        if t2.object_is_literal && lit !== nothing   # do not deallocate lit twice
            lock(db.lock_literal)
            try
                lit.references += UInt32(1)
                lit.references != 0 || throw(ErrorException("reindex_triple: references"))
            finally
                unlock(db.lock_literal)
            end
        end
        t.atoms_locked = false                       # same for unlock_atoms()
    finally
        unlock(db.queries.write_lock)
    end
    return nothing
end

# PORT: rdf_db.c optimizable_triple_hash
"How many times the hash of column `icol` should still be rehashed (rdf_db.c)."
function optimizable_triple_hash(db::rdf_db, icol::Int)::Int
    hash = db.hash[icol + 1]
    opt = 0

    hash.created || return 0

    epoch = hash.bucket_count_epoch
    while epoch < (@atomic hash.bucket_count)
        opt += 1
        epoch *= 2
    end

    opt -= Int(hash.optimize_threshold)
    if opt < 0
        opt = 0
    end

    return opt
end

# PORT: rdf_db.c optimizable_hashes
"The number of possible optimizations of all hash tables (rdf_db.c)."
function optimizable_hashes(db::rdf_db)::Int
    optimizable = 0

    for icol in 1:(INDEX_TABLES - 1)
        optimizable += optimizable_triple_hash(db, icol)
    end

    return optimizable
end

# PORT: rdf_db.c optimize_triple_hash
# DIVERGES: the engine is an argument, for triple_hash_key.
"Rehash the triples of column `icol` one epoch further: it doubles `bucket_count_epoch` only (rdf_db.c)."
function optimize_triple_hash(ld::PL_local_data, db::rdf_db, icol::Int, gen::gen_t)::Int
    hash = db.hash[icol + 1]

    if optimizable_triple_hash(db, icol) != 0
        upto = hash.bucket_count_epoch
        copied = 0

        for b_no in 0:(upto - 1)
            bucket = triple_hash_bucket(hash, b_no)
            t = fetch_triple(db.triple_array, @atomic bucket.head)
            while t !== nothing
                # reindexed: done already from another index, or in a previous pass
                if t.lifespan.died >= gen &&
                    (@atomic t.reindexed) == TRIPLE_NO_ID &&
                    triple_hash_key(ld, t, col_index[icol + 1]) %
                    (@atomic hash.bucket_count) != b_no
                    reindex_triple(ld, db, t)
                    copied += 1
                end
                t = triple_follow_hash(db.triple_array, t, icol)
            end
        end

        hash.bucket_count_epoch = upto * 2
        rdf_debuglevel(db) >= 1 &&
            _rdf_dprintf(ld, "Optimized hash %s (epoch=%ld; size=%ld; copied=%ld)\n",
                col_name[icol + 1], upto * 2, (@atomic hash.bucket_count), copied)
        return 1
    end

    return 0
end

# PORT: rdf_db.c optimize_triple_hashes
# DIVERGES: the engine is an argument.
"Optimize every hash once; the number optimized, or -1 after a signal (rdf_db.c)."
function optimize_triple_hashes(ld::PL_local_data, db::rdf_db, gen::gen_t)::Int
    optimized = 0

    for icol in 1:(INDEX_TABLES - 1)
        enter_scan(db.defer_all)
        optimized += optimize_triple_hash(ld, db, icol, gen)
        exit_scan(db.defer_all, ld, db)
        if PL_handle_signals(ld) < 0
            return -1
        end
    end

    return optimized                                 # hashes optimized
end

                 #=******************************
                 *      GARBAGE COLLECTION      *
                 ******************************=#

# Triples that died before the oldest generation a query reads are taken from the chains; the erased ones
# that a query still depends on are counted as uncollectable.

# PORT: rdf_db.c is_garbage_triple
"Whether no query can reach `t` any more (rdf_db.c)."
function is_garbage_triple(t::triple, old_query_gen::gen_t, old_reindex_gen::gen_t)::Bool
    t.has_reindex_prev && return false

    if (@atomic t.reindexed) != TRIPLE_NO_ID         # safe: reindex_triple() is also part of GC
        return t.lifespan.died < old_reindex_gen
    else
        return t.lifespan.died < old_query_gen
    end
end

# PORT: rdf_db.c gc_hash_chain
# DIVERGES: the engine is an argument.
"Unlink the garbage of one bucket of column `icol`; the number unlinked (rdf_db.c)."
function gc_hash_chain(
    ld::PL_local_data, db::rdf_db, bucket_no::Int, icol::Int, gen::gen_t, reindex_gen::gen_t
)::Int
    bucket = triple_hash_bucket(db.hash[icol + 1], bucket_no)
    prev::Union{Nothing, triple} = nothing
    collected = 0
    uncollectable = 0

    t = fetch_triple(db.triple_array, @atomic bucket.head)
    while t !== nothing
        if is_garbage_triple(t, gen, reindex_gen)
            lock(db.queries.write_lock)
            release = false
            try
                nid = @atomic t.tp_next[icol + 1]
                if prev !== nothing
                    @atomic prev.tp_next[icol + 1] = nid
                else
                    @atomic bucket.head = nid
                end
                if T_ID(t) == (@atomic bucket.tail)
                    @atomic bucket.tail = T_ID(prev)
                end

                collected += 1

                t.linked -= UInt8(1)
                if t.linked == 0
                    if rdf_debuglevel(db) >= 2
                        _rdf_dprintf(ld, "GC at gen=%s..%s: ",
                            gen_name(t.lifespan.born), gen_name(t.lifespan.died))
                        print_triple(ld, t, PRT_NL)
                    end

                    rid = @atomic t.reindexed
                    if rid != TRIPLE_NO_ID
                        t2 = fetch_triple(db.triple_array, rid)::triple
                        db.gc_reclaimed_reindexed += 1
                        t2.has_reindex_prev = false
                    else
                        db.gc_reclaimed_triples += 1
                    end
                    release = true
                end
            finally
                unlock(db.queries.write_lock)
            end
            # the next link is read before free_triple gives the slot's id up
            next = triple_follow_hash(db.triple_array, t, icol)
            release && free_triple(ld, db, t, true)
            t = next
        else
            prev = t
            if icol == 0 &&
                t.erased &&
                (@atomic t.reindexed) == TRIPLE_NO_ID &&
                t.lifespan.died >= gen
                uncollectable += 1
            end
            t = triple_follow_hash(db.triple_array, t, icol)
        end
    end

    if collected != 0 && icol > 0                    # concurrent with hashing new ones
        @atomic bucket.count -= collected
    end

    if icol == 0
        rdf_debuglevel(db) >= 4 &&
            _rdf_dprintf(ld, "At %s: %zd uncollectable\n", gen_name(gen), uncollectable)
        db.gc_uncollectable = uncollectable
    end

    return collected
end

# PORT: rdf_db.c gc_hash
# DIVERGES: the engine is an argument.
"Collect every bucket of column `icol` (rdf_db.c)."
function gc_hash(
    ld::PL_local_data, db::rdf_db, icol::Int, gen::gen_t, reindex_gen::gen_t
)::Int
    mb = @atomic db.hash[icol + 1].bucket_count
    collected = 0

    for b in 0:(mb - 1)
        collected += gc_hash_chain(ld, db, b, icol, gen, reindex_gen)
    end

    return collected
end

# PORT: rdf_db.c gc_hashes
# DIVERGES: the engine is an argument.
"Collect all hash chains, the plain list first; -1 after a signal (rdf_db.c)."
function gc_hashes(ld::PL_local_data, db::rdf_db, gen::gen_t, reindex_gen::gen_t)::Int
    garbage = db.erased - db.gc_reclaimed_triples
    reindex = db.reindexed - db.gc_reclaimed_reindexed

    if garbage + reindex > 0
        for icol in 0:(INDEX_TABLES - 1)
            if db.hash[icol + 1].created
                enter_scan(db.defer_all)
                collected = gc_hash(ld, db, icol, gen, reindex_gen)
                exit_scan(db.defer_all, ld, db)

                if PL_handle_signals(ld) < 0
                    return -1
                end
            else
                collected = 0
            end

            if icol == 0 && collected == 0
                break
            end
        end
    end

    return 0
end

# PORT: rdf_db.c gc_set_busy
"Claim the collector; false when a collection is running (rdf_db.c)."
function gc_set_busy(db::rdf_db)::Bool
    local busy::Bool
    lock(db.lock_misc)
    try
        busy = db.gc_busy
        busy || (db.gc_busy = true)
    finally
        unlock(db.lock_misc)
    end

    return !busy
end

# PORT: rdf_db.c gc_clear_busy
"Release the claim of gc_set_busy (rdf_db.c)."
function gc_clear_busy(db::rdf_db)::Nothing
    lock(db.lock_misc)
    try
        db.gc_busy = false
    finally
        unlock(db.lock_misc)
    end
    return nothing
end

# PORT: rdf_db.c gc_db
# DIVERGES: the engine is an argument.
"One collection: rehash, then collect triples, clouds and graphs; false if one is running (rdf_db.c)."
function gc_db(ld::PL_local_data, db::rdf_db, gen::gen_t, reindex_gen::gen_t)::Bool
    gc_set_busy(db) || return false
    rc = false
    lock(db.lock_gc)
    try
        rdf_debuglevel(db) >= 10 && _rdf_dprintf(ld, "RDF GC; gen = %s\n", gen_name(gen))
        if optimize_triple_hashes(ld, db, gen) >= 0 &&
            gc_hashes(ld, db, gen, reindex_gen) >= 0 &&
            gc_clouds(ld, db, gen) >= 0 &&
            gc_graphs(db, gen) >= 0
            db.gc_count += 1
            db.gc_last_gen = gen
            db.gc_last_reindex_gen = reindex_gen
            rc = true
        end
    finally
        gc_clear_busy(db)
        unlock(db.lock_gc)
    end

    return rc
end

# PORT: rdf_db.c suspend_gc
"Wait for a running collection, reset the GC statistics and keep the GC lock until resume_gc (rdf_db.c)."
function suspend_gc(db::rdf_db)::Bool
    was_busy = db.gc_busy

    rdf_debuglevel(db) >= 2 && was_busy &&
        _rdf_dprintf(db, "Reset: GC in progress, waiting ...\n")

    lock(db.lock_gc)
    rdf_debuglevel(db) >= 2 && was_busy && _rdf_dprintf(db, "Reset: GC finished\n")
    db.gc_busy = true
    db.gc_count = 0
    db.gc_time = 0.0
    db.gc_reclaimed_triples = 0
    db.gc_reclaimed_reindexed = 0
    db.reindexed = 0
    db.gc_uncollectable = 0
    db.gc_last_gen = gen_t(0)
    db.gc_busy = false

    return true
end

# PORT: rdf_db.c resume_gc
"Give back the GC lock of suspend_gc (rdf_db.c)."
function resume_gc(db::rdf_db)::Nothing
    unlock(db.lock_gc)
    return nothing
end

# PORT: rdf_db.c rdf_gc
# (PL_register_foreign("rdf_gc_", 0, rdf_gc, 0))
"`rdf_gc_`: run the garbage collector; fails when one is running (rdf_db.c)."
function rdf_gc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    gen, reindex_gen = oldest_query_geneneration(db)

    return gc_db(ld, db, gen, reindex_gen) ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_add_gc_time
# (PL_register_foreign("rdf_add_gc_time", 1, rdf_add_gc_time, 0))
"`rdf_add_gc_time(+Time)`: add CPU time to the GC statistics (rdf_db.c)."
function rdf_add_gc_time(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t = PL_get_float_ex(ld, PL__t0)

    if t !== nothing
        db = rdf_current_db(ld)

        db.gc_time += t
        return FTRUE
    end

    return FFALSE
end

# PORT: rdf_db.c rdf_gc_info
# (PL_register_foreign("rdf_gc_info_", 1, rdf_gc_info, 0))
"""
`rdf_gc_info_(-Info)`: `gc_info(Triples, Garbage, Reindexed, Optimizable, KeepGen, LastGCGen, KeepReindexGen,
LastGCReindexGen)` (rdf_db.c).
"""
function rdf_gc_info(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    life = db.created - db.gc_reclaimed_triples
    garbage = db.erased - db.gc_reclaimed_triples
    reindex = db.reindexed - db.gc_reclaimed_reindexed
    keep_gen, keep_reindex = oldest_query_geneneration(db)

    if keep_gen == db.gc_last_gen
        garbage -= db.gc_uncollectable
        if garbage < 0
            garbage = 0
        end
    end

    rc = PL_unify_term(
        _query_gd(ld), ld, PL__t0,
        PL_FUNCTOR_CHARS, codeunits("gc_info"), 8,
        PL_INT64, Int64(life),
        PL_INT64, Int64(garbage),
        PL_INT64, Int64(reindex),
        PL_INT64, Int64(optimizable_hashes(db)),
        PL_INT64, keep_gen % Int64,
        PL_INT64, db.gc_last_gen % Int64,
        PL_INT64, keep_reindex % Int64,
        PL_INT64, db.gc_last_reindex_gen % Int64)
    return rc ? FTRUE : FFALSE
end

                 #=******************************
                 *           GC THREAD          *
                 ******************************=#

# PORT: rdf_db.c rdf_create_gc_thread
# DIVERGES: the engine is an argument.
"Start the Prolog GC thread once per database, through `rdf_db:rdf_create_gc_thread/0` (rdf_db.c)."
function rdf_create_gc_thread(ld::PL_local_data{T}, db::rdf_db)::Bool where {T}
    db.gc_thread_started && return true

    lock(db.lock_misc)
    try
        if !db.gc_thread_started
            db.gc_thread_started = true

            PL_call_predicate(
                _query_gd(ld), ld, nothing, UInt32(PL_Q_NORMAL),
                PL_predicate(ld, "rdf_create_gc_thread", 0, "rdf_db"), term_t(0))
        end
    finally
        unlock(db.lock_misc)
    end

    return true
end
