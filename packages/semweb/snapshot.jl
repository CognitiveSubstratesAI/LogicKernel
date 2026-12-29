# UPSTREAM: swipl-devel packages/semweb/snapshot.c @ 7b58a7354258
# UPSTREAM: swipl-devel packages/semweb/snapshot.h @ 7b58a7354258
# CLASS: code
# COPYRIGHT: Copyright (c)  2012-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13RDF13: the snapshots of a database. The records are in rdf_db_types.jl. The blob of a snapshot holds its
# number (`ss.id`), so its hooks find the record through the current database.

# PORT: snapshot.c new_snapshot
# DIVERGES: takes the engine, for open_query; the allocation does not answer NULL.
"A new snapshot of `db`, at the start of its list; `nothing` when no query can be opened (snapshot.c)."
function new_snapshot(ld::PL_local_data, db::rdf_db)::Union{Nothing, snapshot}
    q = open_query(ld, db)
    q === nothing && return nothing

    local ss::snapshot
    lock(db.lock_misc)
    try
        # the number is taken under the lock: two threads must not get one number
        id = length(db.snapshots.table) + 1
        ss = snapshot(nothing, nothing, q.rd_gen, q.tr_gen, word(0), id)
        push!(db.snapshots.table, ss)
        head = db.snapshots.head
        if head !== nothing
            ss.next = head
            ss.prev = nothing
            head.prev = ss
            db.snapshots.head = ss
            if ss.rd_gen < db.snapshots.keep
                db.snapshots.keep = ss.rd_gen
            end
        else
            ss.next = ss.prev = nothing
            db.snapshots.head = db.snapshots.tail = ss
            db.snapshots.keep = ss.rd_gen
        end
    finally
        unlock(db.lock_misc)
    end

    close_query(ld, db, q)

    return ss
end

# PORT: snapshot.c unlink_snapshot
"Take `ss` out of the list of `db` (snapshot.c)."
function unlink_snapshot(db::rdf_db, ss::snapshot)::Nothing
    next, prev = ss.next, ss.prev
    next !== nothing && (next.prev = prev)
    prev !== nothing && (prev.next = next)
    ss === db.snapshots.head && (db.snapshots.head = ss.next)
    ss === db.snapshots.tail && (db.snapshots.tail = ss.prev)
    return nothing
end

# PORT: snapshot.c update_keep_snapshot
"After `ss` left the list, set the oldest generation to keep again if it was `ss`'s (snapshot.c)."
function update_keep_snapshot(db::rdf_db, ss::snapshot)::Nothing
    if ss.rd_gen == db.snapshots.keep
        oldest = RDF_GEN_MAX

        s = db.snapshots.head
        while s !== nothing
            s.rd_gen < oldest && (oldest = s.rd_gen)
            s = s.next
        end

        db.snapshots.keep = oldest
        rdf_debuglevel(db) >= 1 &&
            _rdf_dprintf(
                db, "Deleted oldest snapshot; set keep gen to %s\n", gen_name(oldest))
    end
    return nothing
end

# PORT: snapshot.c free_snapshot
"Take `ss` out of use; false when it was not in use (snapshot.c)."
function free_snapshot(db::rdf_db, ss::snapshot)::Bool
    lock(db.lock_misc)
    try
        rc = ss.symbol != 0
        if rc
            unlink_snapshot(db, ss)
            update_keep_snapshot(db, ss)
            ss.symbol = 0
        end
        return rc
    finally
        unlock(db.lock_misc)
    end
end

# PORT: snapshot.c erase_snapshots
"Take every snapshot of `db` out of use (snapshot.c)."
function erase_snapshots(db::rdf_db)::Nothing
    lock(db.lock_misc)
    try
        while true
            ss = db.snapshots.head
            ss === nothing && break
            unlink_snapshot(db, ss)
            ss.symbol = 0
        end
        db.snapshots.keep = RDF_GEN_MAX
    finally
        unlock(db.lock_misc)
    end
    return nothing
end

# ORIGINAL: upstream's `PL_blob_data(symbol, NULL, NULL)` of a snapshot blob: the number in its bytes.
"The number the snapshot blob `symbol` holds."
function _snapshot_id(ld::PL_local_data, symbol::word)::Int
    b = PL_blob_data(_query_gd(ld).atoms, symbol)[1]::Vector{UInt8}
    n = 0
    for i in 1:8
        n = (n << 8) | Int(b[i])
    end
    return n
end

# ORIGINAL: the record of the snapshot blob `symbol` of the current database; it is there until the release.
"The record of the snapshot blob `symbol`."
_snapshot_of(ld::PL_local_data, symbol::word)::snapshot =
    _snapshot_at(rdf_current_db(ld), _snapshot_id(ld, symbol))::snapshot

# ORIGINAL (S13THIN9): the lookup under the lock, as another thread's new snapshot may move the Vector.
"The record of the snapshot number `n` of `db`; `nothing` once released."
function _snapshot_at(db::rdf_db, n::Int)::Union{Nothing, snapshot}
    lock(db.lock_misc)
    try
        return db.snapshots.table[n]
    finally
        unlock(db.lock_misc)
    end
end

# PORT: snapshot.c acquire_snapshot
# DIVERGES: no blob hook (it gets no engine): unify_snapshot calls it with the record and
# the new atom.
"Record the blob atom `symbol` in `ss` (snapshot.c)."
function acquire_snapshot(ld::PL_local_data{T}, ss::snapshot, symbol::T)::Nothing where {T}
    ss.symbol = _atom_word!(ld, symbol)
    return nothing
end

# PORT: snapshot.c release_snapshot
"The atom of a snapshot is reclaimed: take the snapshot out of use and forget it (snapshot.c)."
function release_snapshot(ld::PL_local_data, symbol::word)::Bool
    db = rdf_current_db(ld)
    ss = _snapshot_of(ld, symbol)

    free_snapshot(db, ss)
    lock(db.lock_misc)
    try
        db.snapshots.table[ss.id] = nothing
    finally
        unlock(db.lock_misc)
    end

    return true
end

# PORT: snapshot.c compare_snapshot
# DIVERGES: the order of the records' addresses is that of their numbers.
"The standard order of two snapshot blobs (snapshot.c)."
function compare_snapshot(ld::PL_local_data, a::word, b::word)::Int
    ssa = _snapshot_of(ld, a)
    ssb = _snapshot_of(ld, b)

    return (
        if ssa.rd_gen > ssb.rd_gen
            1
        elseif ssa.rd_gen < ssb.rd_gen
            -1
        elseif ssa.tr_gen > ssb.tr_gen
            1
        elseif ssa.tr_gen < ssb.tr_gen
            -1
        elseif ssa.id > ssb.id
            1
        elseif ssb.id < ssa.id
            -1
        else
            0
        end
    )
end

# PORT: snapshot.c write_snapshot
"Write a snapshot blob as `<rdf-snapshot>(Gen)` (snapshot.c)."
function write_snapshot(ld::PL_local_data, s::IOSTREAM, symbol::word, flags::Int)::Bool
    ss = _snapshot_of(ld, symbol)

    if ss.tr_gen > RDF_GEN_TBASE
        Sfprintf(s, "<rdf-snapshot>(%s+%s)", gen_name(ss.rd_gen), gen_name(ss.tr_gen))
    else
        Sfprintf(s, "<rdf-snapshot>(%s)", gen_name(ss.rd_gen))
    end

    return true
end

# PORT: snapshot.c snap_blob
# DIVERGES: no `acquire` hook (see above); no `save` and `load`.
"The blob type of a snapshot (snapshot.c `snap_blob`)."
const snap_blob = PL_blob_t(
    PL_BLOB_NOCOPY | PL_BLOB_UNIQUE, "rdf_snapshot", release_snapshot, compare_snapshot,
    write_snapshot, nothing, nothing, nothing
)

# PORT: snapshot.c unify_snapshot
"Unify `t` with a new blob of `ss`; take `ss` out of use when that fails (snapshot.c)."
function unify_snapshot(ld::PL_local_data, db::rdf_db, t::term_t, ss::snapshot)::Bool
    bytes = collect(reinterpret(UInt8, UInt64[hton(UInt64(ss.id))]))
    a = PL_new_blob(ld, bytes, length(bytes), snap_blob)
    acquire_snapshot(ld, ss, a)
    rc = PL_unify_atom(ld, t, a)
    PL_unregister_atom(ld, a)                       # PL_unify_blob: the reference of lookupBlob

    rc || free_snapshot(db, ss)

    return rc
end

# PORT: snapshot.c get_snapshot
# DIVERGES: returns `(rc, snapshot)`, where C writes `*ssp`.
"The snapshot `t` holds: 1 and the record, -1 when it is not in use, 0 when `t` is no snapshot (snapshot.c)."
function get_snapshot(
    ld::PL_local_data, db::rdf_db, t::term_t
)::Tuple{Int, Union{Nothing, snapshot}}
    r = PL_get_blob(ld, t)
    if r !== nothing && r[3] === snap_blob
        n = 0
        for i in 1:8
            n = (n << 8) | Int(r[1][i])
        end
        ss = _snapshot_at(db, n)

        if ss !== nothing && ss.symbol != 0
            return (1, ss)
        end

        return (-1, nothing)
    end

    return (0, nothing)
end

# snapshot_thread() is the id of the thread that created the snapshot if the snapshot is created inside a
# modified transaction.

# PORT: snapshot.c snapshot_thread
"The thread of a snapshot made inside a modified transaction, else 0 (snapshot.c)."
function snapshot_thread(ss::snapshot)::Int
    if ss.tr_gen > RDF_GEN_TBASE && ((ss.tr_gen - RDF_GEN_TBASE) % RDF_GEN_TNEST) != 0
        return Int((ss.tr_gen - RDF_GEN_TBASE) ÷ RDF_GEN_TNEST)
    end

    return 0
end
