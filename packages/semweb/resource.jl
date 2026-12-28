# UPSTREAM: swipl-devel packages/semweb/resource.c @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/resource.h @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2014, VU University Amsterdam
#
# S13RDF13: the resources of a database. The records are in rdf_db_types.jl (rdf_db holds them).
# register_resource_predicates is the first row of rdf_db_extension (rdf_db_install.jl);
# C's allocation and release of a record are the constructor
# and dropping the last reference. A function that needs the atom table takes the engine.

# PORT: resource.c init_resource_hash
"Give `rdb` its initial table: every block up to MSB of the count is the one vector (resource.c)."
function init_resource_hash(rdb::resource_db)::Bool
    count = INITIAL_RESOURCE_TABLE_SIZE
    r = Vector{Union{Nothing, resource}}(nothing, count)
    for i in 1:rdf_MSB(count)
        rdb.hash.blocks[i] = r
    end

    @atomic rdb.hash.bucket_count = count
    rdb.hash.bucket_count_epoch = count
    rdb.hash.count = 0

    return true
end

# PORT: resource.c free_resource_chain
"Give up the atoms of the resources of one chain (resource.c)."
function free_resource_chain(ld::PL_local_data, r::Union{Nothing, resource})::Nothing
    while r !== nothing
        _rdf_unregister(ld, r.name)
        r = r.next
    end
    return nothing
end

# PORT: resource.c free_resource_chains
"Give up the atoms of the chains of `count` buckets (resource.c)."
function free_resource_chains(
    ld::PL_local_data, rl::Vector{Union{Nothing, resource}}, count::Int
)::Nothing
    for i in 1:count
        free_resource_chain(ld, rl[i])
    end
    return nothing
end

# PORT: resource.c erase_resource_hash
"Empty the hash of `rdb` (resource.c)."
function erase_resource_hash(ld::PL_local_data, rdb::resource_db)::Nothing
    blocks = rdb.hash.blocks
    first_block = blocks[1]
    if first_block !== nothing
        count = INITIAL_RESOURCE_TABLE_SIZE

        free_resource_chains(ld, first_block, count)

        for i in rdf_MSB(count):(MAX_RBLOCKS - 1)
            r = blocks[i + 1]
            r === nothing && break
            free_resource_chains(ld, r, BLOCKLEN(i))
        end
    end

    fill!(blocks, nothing)
    @atomic rdb.hash.bucket_count = 0
    rdb.hash.bucket_count_epoch = 0
    rdb.hash.count = 0
    return nothing
end

# PORT: resource.c resize_resource_table
# DIVERGES: the new block holds its own entries only; C offsets its pointer by the entries before them.
"Double the buckets of `rdb` (resource.c)."
function resize_resource_table(rdb::resource_db)::Bool
    count = @atomic rdb.hash.bucket_count
    i = rdf_MSB(count)
    rdb.hash.blocks[i + 1] = Vector{Union{Nothing, resource}}(nothing, count)
    @atomic rdb.hash.bucket_count = count * 2           # after the block: next_resource takes no lock

    return true
end

# ORIGINAL: C writes `hash.blocks[MSB(entry)][entry]`, its block pointers offset by the entries before them.
"The block of bucket `entry` (counted from 0) and the index of the bucket in it."
function _resource_bucket(
    rdb::resource_db, entry::Int
)::Tuple{Vector{Union{Nothing, resource}}, Int}
    m = rdf_MSB(entry)
    block = rdb.hash.blocks[m + 1]
    block === nothing &&
        throw(ErrorException("_resource_bucket: no block for entry $entry"))
    first_entry = (entry < rdb.hash.bucket_count_epoch || m == 0) ? 0 : 1 << (m - 1)
    return (block, entry - first_entry + 1)
end

# PORT: resource.c init_resource_db
# DIVERGES: C sets `rdb->db`; `rdb` got the lock of `db` at its construction.
"Make the resource database of `db` ready (resource.c)."
function init_resource_db(db::rdf_db, rdb::resource_db)::Bool
    init_resource_hash(rdb)

    return true
end

# PORT: resource.c erase_resources
"Forget all resources of `rdb` (resource.c)."
erase_resources(ld::PL_local_data, rdb::resource_db)::Nothing = erase_resource_hash(ld, rdb)

# PORT: resource.c res_walker
"A walk over the resources that may have the name `name` (resource.c)."
mutable struct res_walker
    const rdb::resource_db
    const name::word
    const unbounded_hash::Int                     # atom's hash
    bcount::Int                                   # current bucket count
    current::Union{Nothing, resource}             # current location
end

# PORT: resource.c init_res_walker
# DIVERGES: answers the walker, where C fills the caller's.
"Start the walk for `name` (resource.c)."
function init_res_walker(rdb::resource_db, name::word)::res_walker
    return res_walker(
        rdb, name, rdf_atom_hash(name, UInt32(MURMUR_SEED)) % Int,
        rdb.hash.bucket_count_epoch, nothing
    )
end

# PORT: resource.c next_resource
"The next resource of the walk `rw`, or `nothing` (resource.c)."
function next_resource(rw::res_walker)::Union{Nothing, resource}
    r = rw.current
    if r !== nothing
        rw.current = r.next
    elseif rw.bcount <= (@atomic rw.rdb.hash.bucket_count)
        while true
            block, at = _resource_bucket(rw.rdb, rw.unbounded_hash % rw.bcount)
            r = block[at]
            rw.bcount *= 2
            (r === nothing && rw.bcount <= (@atomic rw.rdb.hash.bucket_count)) || break
        end

        r !== nothing && (rw.current = r.next)
    else
        return nothing
    end

    return r
end

# PORT: resource.c existing_resource
"The resource of the atom `name`, or `nothing` (resource.c)."
function existing_resource(rdb::resource_db, name::word)::Union{Nothing, resource}
    rw = init_res_walker(rdb, name)
    r = next_resource(rw)
    while r !== nothing
        r.name == name && return r
        r = next_resource(rw)
    end

    return nothing
end

# PORT: resource.c lookup_resource
# DIVERGES: the allocation does not answer NULL.
"The resource of the atom `name`, made when there is none (resource.c)."
function lookup_resource(ld::PL_local_data, rdb::resource_db, name::word)::resource
    r = existing_resource(rdb, name)
    r === nothing || return r

    lock(rdb.lock_misc)                           # LOCK_MISC
    try
        r = existing_resource(rdb, name)
        r === nothing || return r

        r = resource(name, nothing, UInt(0))
        PL_register_atom(ld.atoms, name)
        if rdb.hash.count > (@atomic rdb.hash.bucket_count)
            resize_resource_table(rdb)
            rdf_debuglevel(ld) >= 1 && _rdf_dprintf(    # (`rdb` does not hold its database)
                ld, "Resized resource table to %ld\n", @atomic rdb.hash.bucket_count)
        end
        entry =
            (rdf_atom_hash(name, UInt32(MURMUR_SEED)) % Int) %
            (@atomic rdb.hash.bucket_count)
        block, at = _resource_bucket(rdb, entry)
        r.next = block[at]
        block[at] = r
        rdb.hash.count += 1
        return r
    finally
        unlock(rdb.lock_misc)
    end
end

# PORT: resource.c register_resource
"Count one more use of the resource of `name` (resource.c)."
function register_resource(ld::PL_local_data, rdb::resource_db, name::word)::resource
    r = lookup_resource(ld, rdb, name)

    @atomic r.references += UInt(1)

    return r
end

# PORT: resource.c unregister_resource
"Count one use less of the resource of `name`, which must exist (resource.c)."
function unregister_resource(rdb::resource_db, name::word)::resource
    r = existing_resource(rdb, name)::resource

    @atomic r.references -= UInt(1)

    return r
end

#=******************************
                 *             PROLOG           *
                 ******************************=#

# PORT: resource.c rdf_resource
# DIVERGES: the state is a record of `db.resources.enums`, its index the `REDO_PTR` context (`PL_retry_address`).
# (PL_register_foreign("rdf_resource", 1, rdf_resource, NDET))
"`rdf_resource(?Resource)` (resource.c): `Resource` is an atom used in the database."
function rdf_resource(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    r = PL__t0
    db = rdf_current_db(ld)
    rdb = db.resources
    k = 0

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        if PL_is_variable(ld, r)
            k = alloc_foreign_state!(rdb.enums)
            state = rdf_state(rdb.enums, k)
            state.current = nothing
            state.current_entry = -1
        else
            a = PL_get_atom(ld, r)
            if a !== nothing
                res = existing_resource(rdb, _atom_word!(ld, a))
                return res !== nothing && (@atomic res.references) > 0 ? FTRUE : FFALSE
            elseif PL_is_functor(ld, r, mk_sym(T, :literal), 1)
                return FFALSE
            end
            PL_type_error(ld, "atom", r)
            return FFALSE
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
    else                                            # FRG_CUTTED
        free_foreign_state!(rdb.enums, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    state = rdf_state(rdb.enums, k)
    while true
        current = state.current
        while current !== nothing
            if (@atomic current.references) != 0
                if !PL_unify_atom(ld, r, _atom_value(ld, current.name))
                    free_foreign_state!(rdb.enums, k)
                    return FFALSE                   # error
                end
                state.current = current.next
                return PL_retry_address(k)
            end
            current = current.next
            state.current = current
        end

        ce = (state.current_entry += 1)
        if ce < (@atomic rdb.hash.bucket_count)
            block, at = _resource_bucket(rdb, ce)
            state.current = block[at]
        else
            free_foreign_state!(rdb.enums, k)
            return FFALSE
        end
    end
end

# PORT: resource.c rdf_lookup_resource
# (PL_register_foreign("rdf_lookup_resource", 1, rdf_lookup_resource, 0))
"`rdf_lookup_resource(+Atom)`: make `Atom` a resource of the database (resource.c)."
function rdf_lookup_resource(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    a = PL_get_atom_ex(ld, PL__t0)
    a === nothing && return FFALSE

    lookup_resource(ld, db.resources, _atom_word!(ld, a))

    return FTRUE
end

# PORT: resource.c register_resource_predicates
# DIVERGES: the registrations as a table, which install_rdf_db puts first.
# The functor `literal/1` is made where it is used.
"The predicates of resource.c (`register_resource_predicates`)."
const register_resource_predicates = (
    PL_extension("rdf_resource", 1, rdf_resource, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("rdf_lookup_resource", 1, rdf_lookup_resource, PL_FA_VARARGS)
)
