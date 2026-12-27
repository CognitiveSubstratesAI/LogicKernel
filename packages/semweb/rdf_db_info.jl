# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF25: of rdf_db.c the statistics, the generation, the snapshot, the control of the indexes and the reset.
# Called here and ported by another step: suspend_gc, resume_gc, size_triple_hash with the engine. Nothing is
# registered here.
# print_reachability_cloud and rdf_print_predicate_cloud are in debug.jl.

                 #=******************************
                 *            STATISTICS        *
                 ******************************=#

# PORT: rdf_db.c keys as statistics_key
# DIVERGES: the name and arity of the functors, where install_rdf_db() fills an array of functor_t ended by 0.
const statistics_key = (
    (:graphs, 1),
    (:triples, 1),
    (:resources, 1),
    (:indexed, 16),
    (:hash_quality, 1),
    (:predicates, 1),
    (:searched_nodes, 1),
    (:duplicates, 1),
    (:lingering, 1),
    (:literals, 1),
    (:triples, 2),
    (:gc, 4),
)

# PORT: rdf_db.c unify_statistics
# DIVERGES: takes the engine; the functor is its name and arity. Where `f` is triples/2 and `key` is not, the
# C asserts and returns FALSE; the assert is left out (NDEBUG), so rdf_statistics answers `key` unbound.
"Unify `key` with the statistics `f` of `db` (rdf_db.c)."
function unify_statistics(
    ld::PL_local_data{T}, db::rdf_db, key::term_t, f::Tuple{Symbol, Int}
)::Bool where {T}
    v = 0
    if f == (:triples, 1)
        v = db.created - db.erased
    elseif f == (:resources, 1)
        v = db.resources.hash.count
    elseif f == (:predicates, 1)
        v = db.predicates.count
    elseif f == (:graphs, 1)
        v = db.graphs.count - db.graphs.erased
    elseif f == (:indexed, 16)
        a = PL_new_term_ref(ld)
        PL_unify_functor(ld, key, mk_sym(T, :indexed), 16) || return false
        for i in 0:15
            (PL_get_arg(ld, i + 1, key, a) && PL_unify_integer(ld, a, db.indexed[i + 1])) ||
                return false
        end
        return true
    elseif f == (:hash_quality, 1)
        list = PL_new_term_ref(ld)
        head = PL_new_term_ref(ld)
        tmp = PL_new_term_ref(ld)
        av = PL_new_term_refs(ld, 4)
        PL_unify_functor(ld, key, mk_sym(T, :hash_quality), 1) || return false
        _PL_get_arg(ld, 1, key, list)
        tail = PL_copy_term_ref(ld, list)
        hash4 = PL_new_functor(ld, mk_sym(T, :hash), 4)

        for i in 1:(INDEX_TABLES - 1)
            hash = db.hash[i + 1]
            hash.created || continue
            buckets = @atomic hash.bucket_count
            (
                PL_unify_list(ld, tail, head, tail) &&
                PL_put_integer(ld, av + 0, col_index[i + 1]) &&
                PL_put_int64(ld, av + 1, buckets) &&
                PL_put_float(ld, av + 2, Float64(triple_hash_quality(ld, db, i, 1024))) &&
                PL_put_integer(
                    ld, av + 3, rdf_MSB(buckets) - rdf_MSB(hash.bucket_count_epoch)
                ) &&
                PL_cons_functor_v(ld, tmp, hash4, av) &&
                PL_unify(ld, head, tmp)
            ) || return false
        end

        return PL_unify_nil(ld, tail)
    elseif f == (:searched_nodes, 1)
        v = db.agenda_created
    elseif f == (:duplicates, 1)
        db.duplicates_up_to_date || return false
        v = @atomic db.duplicates
    elseif f == (:lingering, 1)
        v = @atomic db.lingering
    elseif f == (:literals, 1)
        v = @atomic db.literals.count
    elseif f == (:triples, 2) && PL_is_functor(ld, key, mk_sym(T, :triples), 2)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, key, a)
        name = PL_get_atom_ex(ld, a)
        name === nothing && return false
        src = existing_graph(db, _atom_word!(ld, name))
        v = src === nothing ? 0 : @atomic src.triple_count
        _PL_get_arg(ld, 2, key, a)
        return PL_unify_int64(ld, a, v)
    elseif f == (:gc, 4)
        return PL_unify_term(
            _query_gd(ld), ld, key,
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :gc), 4),
            PL_INT, db.gc_count,
            PL_INT64, db.gc_reclaimed_triples,
            PL_INT64, db.reindexed,
            PL_FLOAT, db.gc_time,                       # time spent
        )
    else
        return false
    end

    return PL_unify_term(
        _query_gd(ld), ld, key,
        PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, f[1]), f[2]),
        PL_INT64, v,
    )
end

# PORT: rdf_db.c rdf_statistics
# (PL_register_foreign("rdf_statistics_", 1, rdf_statistics, NDET))
"`rdf_statistics_(?KeyValue)` (rdf_db.c)."
function rdf_statistics(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    key = PL__t0
    db = rdf_current_db(ld)

    ctl = PL_foreign_control(PL__ctx)
    ctl == FRG_CUTTED && return FTRUE
    if ctl == FRG_FIRST_CALL
        if !PL_is_variable(ld, key)
            f = PL_get_functor(ld, key)
            if f === nothing
                PL_type_error(ld, "rdf_statistics", key)
                return FFALSE
            end
            for k in statistics_key
                if _sym_is(f[1], k[1]) && k[2] == f[2]
                    return unify_statistics(ld, db, key, k) ? FTRUE : FFALSE
                end
            end
            PL_domain_error(ld, "rdf_statistics", key)
            return FFALSE
        end
        n = 0
    else
        n = PL_foreign_context(PL__ctx)
    end

    unify_statistics(ld, db, key, statistics_key[n + 1])
    n += 1
    n < length(statistics_key) && return PL_retry(n)
    return FTRUE
end

                 #=******************************
                 *     GENERATION, SNAPSHOT     *
                 ******************************=#

# PORT: rdf_db.c rdf_generation
# (PL_register_foreign("rdf_generation", 1, rdf_generation, 0))
"`rdf_generation(-Generation)`: the reading generation, `Base+TrGen` in a modified transaction (rdf_db.c)."
function rdf_generation(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t = PL__t0
    db = rdf_current_db(ld)
    q = open_query(ld, db)
    q === nothing && return FFALSE

    if q.tr_gen > q.stack.tr_gen_base
        @assert q.tr_gen < q.stack.tr_gen_max
        rc = PL_unify_term(
            _query_gd(ld), ld, t,
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :+), 2),
            PL_INT64, q.rd_gen % Int,
            PL_INT64, (q.tr_gen - q.stack.tr_gen_base) % Int,
        )
    else
        rc = PL_unify_int64(ld, t, q.rd_gen % Int)
    end

    close_query(ld, db, q)
    return rc ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_snapshot
# (PL_register_foreign("rdf_snapshot", 1, rdf_snapshot, 0))
"`rdf_snapshot(-Snapshot)`: a handle to the current state of the database (rdf_db.c)."
function rdf_snapshot(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    s = new_snapshot(ld, db)
    s === nothing && return FFALSE
    return unify_snapshot(ld, db, PL__t0, s) ? FTRUE : FFALSE
end

                 #=******************************
                 *       CONTROL INDEXING       *
                 ******************************=#

# ORIGINAL: C reads an atom or string with PL_get_chars() into a `char *`, which ends at the first NUL.
"The bytes of `s` before the first NUL."
function _rdf_cstring(s::Vector{UInt8})::String
    n = findfirst(==(0x00), s)
    return String(n === nothing ? copy(s) : s[1:(n - 1)])
end

# PORT: rdf_db.c get_index_name
# DIVERGES: returns the index or nothing, where C writes `*index` and returns TRUE or FALSE.
"The number of the index named by the atom `t`, `s` to `pg`; raise domain_error(index, t) else (rdf_db.c)."
function get_index_name(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    bytes = PL_get_chars(ld, t, CVT_ATOM | CVT_EXCEPTION)
    bytes === nothing && return nothing
    s = _rdf_cstring(bytes)

    for i in 1:(INDEX_TABLES - 1)
        s == col_name[i + 1] && return i
    end

    PL_domain_error(ld, "index", t)
    return nothing
end

# PORT: rdf_db.c rdf_set
# (PL_register_foreign("rdf_set", 1, rdf_set, 0))
"`rdf_set(+What)`: `hash(Which, size|optimize_threshold|average_chain_len, Value)` (rdf_db.c)."
function rdf_set(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    what = PL__t0
    db = rdf_current_db(ld)

    if PL_is_functor(ld, what, mk_sym(T, :hash), 3)
        arg = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, what, arg)
        index = get_index_name(ld, arg)
        index === nothing && return FFALSE

        _PL_get_arg(ld, 3, what, arg)
        value = PL_get_integer_ex(ld, arg)
        value === nothing && return FFALSE

        _PL_get_arg(ld, 2, what, arg)
        atom = PL_get_atom_ex(ld, arg)
        atom === nothing && return FFALSE
        param = _atom_word!(ld, atom)

        if param == _atom_word!(ld, mk_sym(T, :size))
            if size_triple_hash(ld, db, index, value)
                db.hash[index + 1].user_size = rdf_MSB(value)
                return FTRUE
            end
            if value <= 0 || rdf_MSB(value) >= MAX_TBLOCKS
                PL_domain_error(ld, "hash_size", arg)
                return FFALSE
            end
            PL_permission_error(ld, "size", "hash", arg)  # cannot shrink
            return FFALSE
        elseif param == _atom_word!(ld, mk_sym(T, :optimize_threshold))
            if 0 <= value < 20
                db.hash[index + 1].optimize_threshold = value
            else
                PL_domain_error(ld, "optimize_threshold", arg)
                return FFALSE
            end
        elseif param == _atom_word!(ld, mk_sym(T, :average_chain_len))
            if 0 <= value < 20
                db.hash[index + 1].avg_chain_len = value
            end
            PL_domain_error(ld, "average_chain_len", arg)
            return FFALSE
        else
            PL_domain_error(ld, "rdf_hash_parameter", arg)
            return FFALSE
        end

        return FTRUE
    end

    PL_type_error(ld, "rdf_setting", what)
    return FFALSE
end

# PORT: rdf_db.c rdf_update_duplicates
# (PL_register_foreign("rdf_update_duplicates", 0, rdf_update_duplicates, 0))
"`rdf_update_duplicates` (rdf_db.c)."
function rdf_update_duplicates(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    return update_duplicates(ld, db) ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_warm_indexes
# (PL_register_foreign("rdf_warm_indexes", 1, rdf_warm_indexes, 0))
# DIVERGES: `il` is a vector.
"`rdf_warm_indexes(+List)`: build the hashes of the indexes named such as `s` or `po` (rdf_db.c)."
function rdf_warm_indexes(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    il = Int[]
    tail = PL_copy_term_ref(ld, PL__t0)
    head = PL_new_term_ref(ld)
    db = rdf_current_db(ld)

    while PL_get_list_ex(ld, tail, head, tail)
        bytes = PL_get_chars(ld, head, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
        bytes === nothing && return FFALSE
        by = 0

        for c in _rdf_cstring(bytes)
            if c == 's'
                by |= BY_S
            elseif c == 'p'
                by |= BY_P
            elseif c == 'o'
                by |= BY_O
            elseif c == 'g'
                by |= BY_G
            else
                PL_domain_error(ld, "rdf_index", head)
                return FFALSE
            end
        end

        if index_col[by + 1] == -1
            PL_existence_error(ld, "rdf_index", head)
            return FFALSE
        end

        by in il || push!(il, index_col[by + 1])   # C: `il[i] == by`, then `il[ic++] = ICOL(by)`
    end
    PL_get_nil_ex(ld, tail) || return FFALSE

    create_triple_hashes(ld, db, length(il), il)

    return FTRUE
end

# PORT: rdf_db.c pl_empty_prefix_table
# (PL_register_foreign("rdf_empty_prefix_cache", 0, pl_empty_prefix_table, 0))
"`rdf_empty_prefix_cache` (rdf_db.c)."
function pl_empty_prefix_table(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)

    empty_prefix_table(ld, db)

    return FTRUE
end

                 #=******************************
                 *             RESET            *
                 ******************************=#

# PORT: rdf_db.c erase_triples
# DIVERGES: the engine is an argument, for free_triple.
"Free all triples of `db` and empty its indexes (rdf_db.c)."
function erase_triples(ld::PL_local_data, db::rdf_db)::Nothing
    t = fetch_triple(db.triple_array, @atomic db.by_none.head)
    while t !== nothing
        n = triple_follow_hash(db.triple_array, t, index_col[BY_NONE + 1])

        free_triple(ld, db, t, false)                   # ?
        t = n
    end
    @atomic db.by_none.head = TRIPLE_NO_ID
    @atomic db.by_none.tail = TRIPLE_NO_ID

    for i in BY_S:(INDEX_TABLES - 1)
        reset_triple_hash(db, db.hash[i + 1])
    end
    reset_triple_array(db)

    db.created = 0
    db.erased = 0
    fill!(db.indexed, 0)
    @atomic db.duplicates = 0
    @atomic db.queries.generation = gen_t(0)
    return nothing
end

# PORT: rdf_db.c erase_predicates
# DIVERGES: the block of a bucket is found by pred_hash_slot; rdf_free() is the garbage collector's.
"Free all predicates of `db` (rdf_db.c)."
function erase_predicates(db::rdf_db)::Nothing
    for i in 0:((@atomic db.predicates.bucket_count) - 1)
        block, slot = pred_hash_slot(db.predicates, i)
        p = block[slot]

        block[slot] = nothing

        while p !== nothing
            n = @atomic p.next

            free_list(db, p.subPropertyOf)
            free_list(db, p.siblings)
            cloud = p.cloud::predicate_cloud{predicate}
            cloud.deleted += 1
            cloud.deleted == cloud.size && free_predicate_cloud(db, cloud)
            free_is_leaf(db, p)
            p = n
        end
    end

    db.predicates.count = 0
    return nothing
end

# ORIGINAL: init_literal_table() of the reset. `rdf_db.literals` is const, so the list is made empty in place.
"Make the literal table of `db`, destroyed by skiplist_destroy, the empty table again."
function reinit_literal_table(db::rdf_db)::Bool
    sl = db.literals
    for h in 0:(length(sl.next) - 1)
        _skip_set!(sl.next, h, nothing)
    end
    @atomic sl.height = 1
    @atomic sl.count = 0
    return true
end

# PORT: rdf_db.c reset_db
# DIVERGES: the engine is an argument.
"Make `db` the empty database again (rdf_db.c)."
function reset_db(ld::PL_local_data, db::rdf_db)::Bool
    suspend_gc(db)
    lock(db.lock_duplicates)
    erase_snapshots(db)
    erase_triples(ld, db)
    erase_predicates(db)
    erase_resources(ld, db.resources)
    erase_graphs(ld, db)
    empty_prefix_table(ld, db)
    db.agenda_created = 0
    skiplist_destroy(db.literals)

    rc = (init_resource_db(db, db.resources) && reinit_literal_table(db))

    db.snapshots.keep = RDF_GEN_MAX
    @atomic db.queries.generation = RDF_GEN_EPOCH

    unlock(db.lock_duplicates)
    resume_gc(db)

    return rc
end

# PORT: rdf_db.c rdf_reset_db
# (PL_register_foreign("rdf_reset_db", 0, rdf_reset_db, 0))
# When the `reset` event fails (a monitor raised) the query stays open and `resetting` set, as in C
# (test/library/test_s13rdfmon_wb.jl).
"`rdf_reset_db`: the initial state; a permission error inside a query or transaction (rdf_db.c)."
function rdf_reset_db(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)

    db.resetting = true
    q = open_query(ld, db)
    q === nothing && return FFALSE

    if q.depth > 0 || q.transaction !== nothing
        close_query(ld, db, q)
        rdf_permission_error(ld, :reset, :rdf_db, :default, "Active queries")
        return FFALSE
    end

    rdf_broadcast(ld, db, EV_RESET, nothing, nothing) || return FFALSE

    rc = reset_db(ld, db)
    close_query(ld, db, q)
    db.resetting = false

    return rc ? FTRUE : FFALSE
end
