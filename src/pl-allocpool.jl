# UPSTREAM: swipl-devel src/pl-allocpool.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2019, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# allow-new-artifact: a 1:1 port of swipl-devel src/pl-allocpool.c (93 lines, read at the pin; the table_space flag and the trie node allocation of pl-trie.c need it; evidence/TAB1/tb0_state.md 1e, D-0453 TB0 decision 1)
#
# ALLOCATION POOLS (pl-allocpool.c): a counted limit over a kind of allocation. The Prolog flag `table_space` creates one
# (`LD->tabling.node_pool`, src/os/pl-prologflag.jl `set_flag_value`), TR1's trie nodes are charged to it, and
# `statistics(table_space_used, X)` reads its `size`. The struct `alloc_pool` is in src/pl-incl.jl (the local data holds one).
# DIVERGES (the whole file): Julia's collector frees memory, so `alloc_from_pool` and `free_to_pool` only COUNT `bytes`; they
# allocate and free nothing, and `alloc_from_pool` answers whether the bytes were charged (upstream: the memory, NULL for a
# failure). `new_alloc_pool` cannot fail (upstream raises `resource_error(memory)` for a failed `malloc`).

# PORT: pl-allocpool.c new_alloc_pool
# DIVERGES: see the file header; `limit` is an `Int` (`(size_t)`), the caller has range-checked it.
"A new pool with `limit` bytes (pl-allocpool.c)."
function new_alloc_pool(
    name::String, limit::Int, lock::Union{Nothing, ReentrantLock}=nothing
)::alloc_pool
    return alloc_pool(name, limit, lock)
end

# ORIGINAL: the addition to `size` of `alloc_from_pool` and `free_to_pool` (upstream: an atomic one).
# SYNC 11.0.4: 40ffd489f (the limit may be exceeded by the reclaimable bytes; `ld`, upstream's `LD`, is asked for a sweep then)
"Add `bytes` (negative: give back) to `pool.size` unless a charge exceeds the limit and the garbage of the pool; false then."
function pool_add!(
    pool::alloc_pool, bytes::Int, ld::Union{Nothing, PL_local_data}=nothing
)::Bool
    if bytes >= 0 && pool.size + bytes > pool.limit
        pool.size + bytes <= pool.limit + pool.reclaimable || return false
        pool.size += bytes                              # see pool_add_reclaimable()
        ld === nothing || requestLocalSweep(ld)
        return true
    end
    pool.size += bytes

    return true
end

# PORT: pl-allocpool.c pool_add_reclaimable
# SYNC 11.0.4: 40ffd489f
# DIVERGES: the addition is not atomic, as that to the `size` of a private pool: only private tries have reclaimable bytes.
"""
Count `bytes` of `pool` as garbage that is only released by atom-GC (pl-allocpool.c). This is the case for abolished private answer tries that
are owned by their symbol (see `release_local_trie`). Such memory does not count for the limit. If we exceed the limit using this memory, we
ask for a local sweep, which reclaims the tries whose symbols are no longer referenced.
"""
function pool_add_reclaimable(pool::alloc_pool, bytes::Int)::Nothing
    pool.reclaimable += bytes
    return nothing
end

# PORT: pl-allocpool.c pool_sub_reclaimable
# SYNC 11.0.4: 40ffd489f
"Undo `pool_add_reclaimable` for `bytes` that are released (pl-allocpool.c)."
function pool_sub_reclaimable(pool::alloc_pool, bytes::Int)::Nothing
    @assert bytes <= pool.reclaimable
    pool.reclaimable -= bytes
    return nothing
end

# ORIGINAL: `pool_add!` under the lock of a pool that threads share.
"As `pool_add!`, under `pool.lock` when the pool has one."
function pool_charge!(
    pool::alloc_pool, bytes::Int, ld::Union{Nothing, PL_local_data}=nothing
)::Bool
    lk = pool.lock
    lk === nothing && return pool_add!(pool, bytes, ld)
    lock(lk)
    try
        return pool_add!(pool, bytes, ld)
    finally
        unlock(lk)
    end
end

# PORT: pl-allocpool.c free_alloc_pool
# DIVERGES: see the file header; upstream frees the struct when the pool holds nothing, here Julia's collector does.
"Mark the pool freed: it is released with its last allocation (pl-allocpool.c)."
function free_alloc_pool(pool::alloc_pool)::Nothing
    pool.freed = true
    return nothing
end

# PORT: pl-allocpool.c alloc_from_pool
# DIVERGES: see the file header; a `nothing` pool (upstream: NULL, the allocation is not counted) charges nothing; the
# overrun `PL_resource_error(pool->name)` returns false, as upstream returns NULL.
"Charge `bytes` to `pool`, or raise `resource_error(Name)` when that exceeds its limit; false then (pl-allocpool.c)."
function alloc_from_pool(
    ld::PL_local_data{T}, pool::Union{Nothing, alloc_pool}, bytes::Int
)::Bool where {T}
    if pool !== nothing
        if !pool_charge!(pool, bytes, ld)
            PL_resource_error(ld, pool.name)
            return false
        end
    end

    return true
end

# PORT: pl-allocpool.c free_to_pool
# DIVERGES: see the file header; upstream's `mem` argument (the block it `free`s) is not passed, there is no block; its
# `assert(bytes <= pool->size)` is an `@assert`, and the `free(pool)` of a freed, empty pool is the collector's.
"Return `bytes` charged to `pool` (pl-allocpool.c)."
function free_to_pool(pool::Union{Nothing, alloc_pool}, bytes::Int)::Nothing
    if pool !== nothing
        @assert bytes <= pool.size
        pool_charge!(pool, -bytes)
    end

    return nothing
end
