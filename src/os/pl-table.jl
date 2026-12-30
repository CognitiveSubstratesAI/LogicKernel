# UPSTREAM: swipl-devel src/os/pl-table.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-table.h @ b610936f1d70
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of the pin's src/os/pl-table.c, read in full from the pin (git show 18168e62) for this file
#
# TABLE (pl-table.c), lane F: upstream's hash tables, word -> word, ported as upstream builds them: a closed
# 2^N table with stride-1 reprobing, a chain of key-value maps (KVS) when a table is resized, and the entry states
# <NULL,NULL> / <K,NULL> / <K,V> / <K,TOMBSTONE> / <SENTINEL,NULL> / <K,SENTINEL> that a resize moves through.
# Why it is ported although the kernel keeps its own `Dict`s: a table's ENUMERATION ORDER is its bucket order
# (`pointerHashValue`, src/pl-funct.jl), and `current_op/3`, `current_module/1` and the like show it
# (the DIVERGES of src/pl-op.jl and src/pl-modul.jl name this file as their re-check trigger).
#
# THREADS. Upstream's tables are lock-free and so are these: every store is a compare and swap (`@atomicreplace`), a word of an entry
# is read with `@atomic`. `acquire_kvs`/`release_kvs` publish the map a thread reads in its `access.kvs`, with a barrier
# and a second read of `ht->kvs` (11.1.0), for one end: that no other thread frees it. Here a map
# is memory of the garbage collector, `htable_free_kvs` only unlinks it, and the reader's own reference keeps it:
# `acquire_kvs` is the read of `ht.kvs`, and `_htable_kvs_in_use` has nothing to refuse.
# An entry never shows a value of another entry: a name goes from NULL to one name and stays, its value is set after it.
#
# NOT PORTED: the typed views `TableWW`/`TablePP`/`TableWP`/`TablePW` and their inline wrappers (pl-table.h: casts of
# `Table`; Julia keys and values are `UInt64` here, the caller converts). Each wrapper is one call of the function of its name without the
# suffix: `newHTablePP`, `newHTablePW`, `newHTableWP`, `copyHTableWP`, `destroyHTablePP`, `destroyHTablePW`, `destroyHTableWP`, `clearHTablePP`,
# `clearHTablePW`, `clearHTableWP`, `lookupHTablePP`, `lookupHTablePW`, `lookupHTableWP`, `addHTablePP`, `addHTablePW`, `addHTableWP`,
# `addNewHTablePP`, `addNewHTablePW`, `addNewHTableWP`, `updateHTablePP`, `updateHTablePW`, `updateHTableWP`, `deleteHTablePP`, `deleteHTablePW`,
# `deleteHTableWP`, `newTableEnumPP`, `newTableEnumPW`, `newTableEnumWP`. `htable_valid_kv`, the test for a key or value that is no NULL,
# tombstone or sentinel, has no caller upstream. Also not ported: `allocHeapOrHalt`/`freeHeap` (the memory is
# the garbage collector's); `FOR_TABLE` (pl-table.h: a macro over `TableEnum`; `advanceTableEnum` is its body).

# PORT: pl-table.h NULL_KEY
const NULL_KEY = UInt64(0)
# PORT: pl-table.h NULL_VALUE
const NULL_VALUE = UInt64(0)
# PORT: pl-table.c HTABLE_NORMAL
const HTABLE_NORMAL = 1
# PORT: pl-table.c HTABLE_RESIZE
const HTABLE_RESIZE = 2
# PORT: pl-table.c HTABLE_PRESERVE
const HTABLE_PRESERVE = 4
# PORT: pl-table.c HTABLE_TOMBSTONE
const HTABLE_TOMBSTONE = typemax(UInt64)             # ((table_value_t)-1)
# PORT: pl-table.c HTABLE_SENTINEL
const HTABLE_SENTINEL = typemax(UInt64) - UInt64(1)  # ((table_key_t)-2)
# PORT: SWI-Prolog.h PL_HT_NEW
const PL_HT_NEW = 1
# PORT: SWI-Prolog.h PL_HT_UPDATE
const PL_HT_UPDATE = 2

# ORIGINAL: the three structs of pl-table.h (`KVS`, `Table`, `TableEnum`) are defined in src/pl-incl.jl (include order:
# `ld_coverage`, a field of the local data, holds a `Table`, and src/pl-global.jl comes before this file); their
# `# PORT: pl-table.h` markers and DIVERGES lines moved with them.

# ORIGINAL: pl-thread.c `pl_kvs_in_use(kvs)`, true when a thread's `access.kvs` is `kvs`. A map
# another thread still reads may be unlinked, not freed (see THREADS above): false.
_htable_kvs_in_use(kvs::KVS)::Bool = false

# PORT: pl-table.c htable_name
"The name of entry `idx` (0-based) of `kvs`."
htable_name(kvs::KVS, idx::Int)::UInt64 = @atomic kvs.entries[2 * idx + 1]

# PORT: pl-table.c htable_value
"The value of entry `idx` (0-based) of `kvs`."
htable_value(kvs::KVS, idx::Int)::UInt64 = @atomic kvs.entries[2 * idx + 2]

# PORT: pl-table.c htable_cas_name
"Set the name of entry `idx` to `name` when it is `exp`; true when it was."
function htable_cas_name(kvs::KVS, idx::Int, exp::UInt64, name::UInt64)::Bool
    return (@atomicreplace kvs.entries[2 * idx + 1] exp => name).success
end

# PORT: pl-table.c htable_cas_value
"Set the value of entry `idx` to `value` when it is `exp`; true when it was."
function htable_cas_value(kvs::KVS, idx::Int, exp::UInt64, value::UInt64)::Bool
    return (@atomicreplace kvs.entries[2 * idx + 2] exp => value).success
end

# PORT: pl-table.c htable_cas_new_kvs
"Chain `new_kvs` after `kvs` when it has no next map; true when it was chained."
function htable_cas_new_kvs(kvs::KVS, new_kvs::KVS)::Bool
    return (@atomicreplace kvs.next nothing => new_kvs).success
end

# PORT: pl-table.c htable_cas_cleanup
"Set the table's `cleanup` flag to `cleanup` when it is `exp`; true when it was."
function htable_cas_cleanup(ht::Table, exp::Bool, cleanup::Bool)::Bool
    return (@atomicreplace ht.cleanup exp => cleanup).success
end

# PORT: pl-table.c htable_alloc_kvs
"A new, empty key-value map of `len` entries."
function htable_alloc_kvs(len::Int)::KVS
    entries = AtomicMemory{UInt64}(undef, 2 * len)
    for i in 1:(2 * len)
        @atomic :monotonic entries[i] = NULL_KEY        # memset(entries, 0, ...): NULL_KEY and NULL_VALUE
    end
    return KVS(len, false, false, 0, nothing, nothing, entries)
end

# PORT: pl-table.c htable_free_kvs
# DIVERGES: the entries are freed by the garbage collector; only the unlink of the next map is kept.
"Forget `kvs`: its next map no longer points back at it."
function htable_free_kvs(kvs::KVS)::Nothing
    nxt = @atomic kvs.next
    nxt === nothing || (@atomic nxt.prev = nothing)
    return nothing
end

# PORT: pl-table.c htable_free_all_kvs
"Forget every map of the table's chain, oldest first."
function htable_free_all_kvs(ht::Table)::Nothing
    kvs = @atomic ht.kvs
    while true
        p = @atomic kvs.prev
        p === nothing && break
        kvs = p
    end
    cur = kvs
    while true
        next = @atomic cur.next
        htable_free_kvs(cur)
        next === nothing && break
        cur = next
    end
    return nothing
end

# PORT: pl-table.c htable_maybe_free_kvs
"Forget the old maps of the chain that nothing uses and that are neither the table's map nor its predecessor."
function htable_maybe_free_kvs(ht::Table)::Nothing
    htable_cas_cleanup(ht, false, true) || return nothing
    kvs = @atomic ht.kvs
    while true
        p = @atomic kvs.prev
        p === nothing && break
        kvs = p
    end
    cur::Union{Nothing, KVS} = kvs
    while cur !== nothing && (@atomic cur.accesses) == 0 && !_htable_kvs_in_use(cur) &&
          cur !== (@atomic ht.kvs) && cur !== (@atomic (@atomic ht.kvs).prev)
        next = @atomic cur.next
        htable_free_kvs(cur)
        cur = next
    end
    htable_cas_cleanup(ht, true, false)
    return nothing
end

# PORT: pl-table.c htable_copy_kvs
# DIVERGES: `GC.safepoint` while an entry has a name and no value yet: the thread that adds it may be in a Julia collection, which waits
# for this one.
"Move every live entry of `old_kvs` into `new_kvs`, marking the old entries dead (SENTINEL) as it goes."
function htable_copy_kvs(ht::Table, old_kvs::KVS, new_kvs::KVS)::Nothing
    idx = 0
    while idx < old_kvs.len
        n = htable_name(old_kvs, idx)
        v = htable_value(old_kvs, idx)

        while true          # while ( !(n = htable_name(old_kvs, idx)) ) { cas NULL -> SENTINEL }
            n = htable_name(old_kvs, idx)
            n != NULL_KEY && break
            htable_cas_name(old_kvs, idx, NULL_KEY, HTABLE_SENTINEL)
        end

        if n == HTABLE_SENTINEL
            idx += 1
            continue
        end

        while true
            if v != NULL_VALUE && v != HTABLE_TOMBSTONE
                htable_put(ht, new_kvs, n, v, HTABLE_RESIZE)
            end

            if v != NULL_VALUE && htable_cas_value(old_kvs, idx, v, HTABLE_SENTINEL)
                break
            end

            v = htable_value(old_kvs, idx)
            v == NULL_VALUE && GC.safepoint()

            if v == HTABLE_TOMBSTONE
                htable_put(ht, new_kvs, n, v, HTABLE_RESIZE)
            end
        end

        idx += 1
    end
    return nothing
end

# PORT: pl-table.c htable_advance_kvs
# SYNC: 10.1.21
"""
Make `ht.kvs` the first map that is not completely copied to its successor (pl-table.c). Operations start at `ht.kvs` and only look
forward, so it may not advance past a map from which entries are still being copied. Resizes may be nested or concurrent: a thread
that is directed to the new map while it is being filled may resize the new map.
"""
function htable_advance_kvs(ht::Table)::Nothing
    while true
        kvs = @atomic ht.kvs
        (@atomic kvs.copied) || return nothing
        nxt = (@atomic kvs.next)::KVS
        @atomicreplace ht.kvs kvs => nxt                # COMPARE_AND_SWAP_PTR(&ht->kvs, kvs, kvs->next)
    end
end

# PORT: pl-table.c htable_resize
# SYNC: 10.1.21
"Resize the table whose map `kvs` is full or reprobed too often: the new map (`kvs.next` when one exists)."
function htable_resize(ht::Table, kvs::KVS)::KVS
    new_len = kvs.len

    if (@atomic ht.size) >= (kvs.len >> 2)
        new_len = kvs.len << 1
        if (@atomic ht.size) >= (kvs.len >> 1)
            new_len = kvs.len << 2
        end
    elseif @atomic kvs.resizing
        new_len = kvs.len << 1
    end

    nxt = @atomic kvs.next
    nxt === nothing || return nxt

    new_kvs = htable_alloc_kvs(new_len)
    @atomic new_kvs.prev = kvs

    if htable_cas_new_kvs(kvs, new_kvs)
        @atomic new_kvs.resizing = true
        htable_copy_kvs(ht, kvs, new_kvs)
        @atomic new_kvs.resizing = false
        @atomic kvs.copied = true
        htable_advance_kvs(ht)

        htable_maybe_free_kvs(ht)
    else
        htable_free_kvs(new_kvs)
        new_kvs = (@atomic kvs.next)::KVS
    end

    return new_kvs
end

# PORT: pl-table.c htable_get
"The value of `name` in the map `kvs0` (and the maps after it), or `NULL_VALUE`."
function htable_get(ht::Table, kvs0::KVS, name::UInt64)::UInt64
    @assert name != NULL_KEY
    kvs = kvs0
    @label redo
    idx = pointerHashValue(name, kvs.len)
    reprobe_count = 0

    while true
        n = htable_name(kvs, idx)
        v = htable_value(kvs, idx)

        n == NULL_KEY && return NULL_VALUE

        if n == name
            if v == HTABLE_TOMBSTONE
                return NULL_VALUE
            elseif v == HTABLE_SENTINEL
                kvs = (@atomic kvs.next)::KVS
                @goto redo
            else
                return v
            end
        end

        reprobe_count += 1
        if reprobe_count >= (10 + (kvs.len >> 2)) || n == HTABLE_SENTINEL
            nxt = @atomic kvs.next
            if nxt !== nothing
                kvs = nxt
                @goto redo
            else
                return NULL_VALUE
            end
        end

        idx = (idx + 1) & (kvs.len - 1)
    end
end

# PORT: pl-table.c htable_put
"Store `value` under `name` in the map `kvs0` (or the map a resize leads to); the previous value, or `value` (see `flags`)."
function htable_put(ht::Table, kvs0::KVS, name::UInt64, value::UInt64, flags::Int)::UInt64
    @assert name != NULL_KEY
    @assert value != NULL_VALUE
    kvs = kvs0
    local idx::Int
    local v::UInt64
    @label redo
    idx = pointerHashValue(name, kvs.len)
    reprobe_count = 0

    while true
        n = htable_name(kvs, idx)
        v = htable_value(kvs, idx)

        if n == NULL_KEY
            value == HTABLE_TOMBSTONE && return value
            if htable_cas_name(kvs, idx, NULL_KEY, name)
                n = name
                break
            end
            n = htable_name(kvs, idx)
            @assert n != NULL_KEY
        end

        if n == name
            break
        end

        reprobe_count += 1
        if reprobe_count >= (10 + (kvs.len >> 2)) || n == HTABLE_SENTINEL
            kvs = htable_resize(ht, kvs)
            @goto redo
        end

        idx = (idx + 1) & (kvs.len - 1)
    end

    value == v && return v

    while true
        if v == HTABLE_SENTINEL
            kvs = (@atomic kvs.next)::KVS
            @goto redo
        end

        if v != NULL_VALUE && v != HTABLE_TOMBSTONE && (flags & HTABLE_PRESERVE) != 0
            return v
        end

        htable_cas_value(kvs, idx, v, value) && break

        v = htable_value(kvs, idx)
    end

    if (flags & HTABLE_NORMAL) != 0
        if (v == NULL_VALUE || v == HTABLE_TOMBSTONE) && value != HTABLE_TOMBSTONE
            @atomic ht.size += 1                            # ATOMIC_INC(&ht->size)
        elseif !(v == NULL_VALUE || v == HTABLE_TOMBSTONE) && value == HTABLE_TOMBSTONE
            @atomic ht.size -= 1                            # ATOMIC_DEC(&ht->size)
        end
    end

    return value == HTABLE_TOMBSTONE ? v : value
end

# PORT: pl-table.c htable_iter
# DIVERGES: `index`, `name` and `value` are not pointers: the next index is returned with the entry, as
# `(found, index, name, value)`; a caller that passed NULL for `name` or `value` ignores that element.
"The next live entry of `kvs` from the 0-based `index` on: `(found, next index, name, value)`."
function htable_iter(
    ht::Table, kvs::KVS, index::Int
)::Tuple{Bool, Int, UInt64, UInt64}
    idx = index
    n = NULL_KEY
    v = NULL_VALUE

    while idx < kvs.len
        n = htable_name(kvs, idx)
        v = htable_value(kvs, idx)
        idx += 1

        if n == NULL_KEY || n == HTABLE_SENTINEL
            continue
        end

        if v == HTABLE_SENTINEL
            v = htable_get(ht, (@atomic kvs.next)::KVS, n)
        end

        if v != NULL_VALUE && v != HTABLE_TOMBSTONE
            break
        end
    end

    if n == NULL_KEY || n == HTABLE_SENTINEL || v == HTABLE_TOMBSTONE   # SYNC 11.0.4: 0553f70de: `n == NULL_KEY`
        n = NULL_KEY
        v = NULL_VALUE
    end

    return (v != NULL_VALUE, idx, n, v)
end

# PORT: pl-table.c newHTable
# DIVERGES: the hooks are arguments (`nothing`: none), fixed for the table's life (see `Table`).
"A new, empty table of `len` buckets (`len` a power of 2), with the hooks `copy_symbol` and `free_symbol`."
function newHTable(
    len::Int, copy_symbol::CS=nothing, free_symbol::FS=nothing
)::Table{CS, FS} where {CS, FS}
    return Table{CS, FS}(0, false, copy_symbol, free_symbol, htable_alloc_kvs(len))
end

# PORT: pl-table.c destroyHTable
"Clear `ht` (running its `free_symbol` on every entry) and forget its maps."
function destroyHTable(ht::Table)::Nothing
    clearHTable(ht)
    htable_free_all_kvs(ht)
    return nothing
end

# PORT: pl-table.c lookupHTable
"The value of `name` in `ht`, or `NULL_VALUE`."
function lookupHTable(ht::Table, name::UInt64)::UInt64
    kvs = @atomic ht.kvs                            # acquire_kvs(ht, kvs)
    return htable_get(ht, kvs, name)
end

# PORT: pl-table.c addHTable
"Add `name` -> `value` unless `name` has a value; the value of `name` after: `value`, or the existing one."
function addHTable(ht::Table, name::UInt64, value::UInt64)::UInt64
    kvs = @atomic ht.kvs                            # acquire_kvs(ht, kvs)
    return htable_put(ht, kvs, name, value, HTABLE_NORMAL | HTABLE_PRESERVE)
end

# PORT: pl-table.c addNewHTable
# DIVERGES: the warning text is collected on the local data's messages as the other `Sdprintf`s are (`_qlf_Sdprintf!`); the C backtrace
# upstream prints after it (`save_backtrace`/`print_backtrace_named`, os/pl-cstack.c) is the fallback of src/os/pl-cstack.jl: no
# backtrace, one message that C-stack dumps are not supported.
"Add `name` -> `value`, a name the table must not have; a name it has is warned about and updated."
function addNewHTable(
    ld::PL_local_data{T}, ht::Table, name::UInt64, value::UInt64
)::UInt64 where {T}
    new = addHTable(ht, name, value)
    if new == value
        return value
    else
        _qlf_Sdprintf!(
            ld,
            "WARNING: Race condition detected.  Please report at:\n" *
            "WARNING:   https://github.com/SWI-Prolog/swipl-devel/issues\n"
        )
        save_backtrace("addNewHTable")
        print_backtrace_named(ld, "addNewHTable")
        return updateHTable(ht, name, value)
    end
end

# PORT: pl-table.c updateHTable
"Set `name` -> `value`; the value now there (`value`, as `htable_put` returns it, pl-table.c:415)."
function updateHTable(ht::Table, name::UInt64, value::UInt64)::UInt64
    kvs = @atomic ht.kvs                            # acquire_kvs(ht, kvs)
    return htable_put(ht, kvs, name, value, HTABLE_NORMAL)
end

# PORT: pl-table.c deleteHTable
"Delete `name`; its value, or `NULL_VALUE` when it had none."
function deleteHTable(ht::Table, name::UInt64)::UInt64
    kvs = @atomic ht.kvs                            # acquire_kvs(ht, kvs)
    v = htable_put(ht, kvs, name, HTABLE_TOMBSTONE, HTABLE_NORMAL)
    return v == HTABLE_TOMBSTONE ? NULL_VALUE : v
end

# PORT: pl-table.c clearHTable
"Delete every entry of `ht`, calling its `free_symbol` on each."
function clearHTable(ht::Table)::Nothing
    kvs = @atomic ht.kvs                            # acquire_kvs(ht, kvs)
    idx = 0

    while idx < kvs.len
        n = htable_name(kvs, idx)
        v = htable_value(kvs, idx)

        if n == NULL_KEY || n == HTABLE_SENTINEL
            idx += 1
            continue
        end

        if v == HTABLE_SENTINEL
            v = htable_get(ht, (@atomic kvs.next)::KVS, n)
        end

        if v != NULL_VALUE && v != HTABLE_TOMBSTONE
            @atomic kvs.entries[2 * idx + 2] = HTABLE_TOMBSTONE
            fs = ht.free_symbol
            if fs !== nothing
                fs(n, v)
            end
            @atomic ht.size -= 1
        end

        idx += 1
    end
    return nothing
end

# PORT: pl-table.c copyHTable
"A copy of `src_ht`: the same hooks, `copy_symbol` applied to each value, a map of the source's size."
function copyHTable(src_ht::Table)::Table
    src_kvs = @atomic src_ht.kvs                    # acquire_kvs(src_ht, src_kvs)
    dest_ht = newHTable(src_kvs.len, src_ht.copy_symbol, src_ht.free_symbol)   # the hooks, as `dest_ht->copy_symbol = ...`
    dest_kvs = @atomic dest_ht.kvs

    idx = 0
    while idx < src_kvs.len
        n = htable_name(src_kvs, idx)
        v = htable_value(src_kvs, idx)
        idx += 1

        if n == NULL_KEY || n == HTABLE_SENTINEL
            continue
        end

        if v == HTABLE_SENTINEL
            v = htable_get(src_ht, (@atomic src_kvs.next)::KVS, n)
        end

        if v != NULL_VALUE && v != HTABLE_TOMBSTONE
            cs = src_ht.copy_symbol
            if cs !== nothing
                v = cs(n, v)::UInt64
            end

            htable_put(dest_ht, dest_kvs, n, v, HTABLE_NORMAL)
        end
    end

    return dest_ht
end

# PORT: pl-table.c newTableEnum
"A new enumerator over the table's current map."
function newTableEnum(ht::Table{CS, FS})::TableEnum{CS, FS} where {CS, FS}
    kvs = @atomic ht.kvs
    @atomic kvs.accesses += 1                       # ATOMIC_INC(&kvs->accesses)
    return TableEnum{CS, FS}(ht, kvs, 0)
end

# PORT: pl-table.c freeTableEnum
"Release the enumerator `e` (a `nothing` is ignored, as a NULL is)."
function freeTableEnum(e::Union{Nothing, TableEnum})::Nothing
    if e !== nothing
        kvs = e.kvs
        @atomic kvs.accesses -= 1                   # ATOMIC_DEC(&e->kvs->accesses)
        htable_maybe_free_kvs(e.table)
    end
    return nothing
end

# PORT: pl-table.c advanceTableEnum
# DIVERGES: the name and value are returned, not stored through pointers: `(found, name, value)`.
"The next live entry of the enumerator: `(found, name, value)`."
function advanceTableEnum(e::TableEnum)::Tuple{Bool, UInt64, UInt64}
    found, idx, n, v = htable_iter(e.table, e.kvs, e.idx)
    e.idx = idx
    return (found, n, v)
end

# PORT: pl-table.c sizeofTable
# SYNC: 11.1.0 (`copied` is new in `struct kvs`)
# DIVERGES: the sizes of upstream's structs on a 64-bit machine (`struct table` 32 bytes, `struct kvs` 48, `struct symbol` 16),
# not Julia's.
"The memory usage of `ht` in bytes, as upstream counts it."
function sizeofTable(ht::Table)::Int
    return SIZEOF_TABLE + SIZEOF_KVS + (@atomic ht.kvs).len * SIZEOF_SYMBOL
end

# PORT: pl-table.c PL_new_hash_table
# DIVERGES: no `NEED_LD` (a call without an engine returns false): the callers are Julia code that holds one.
"`PL_new_hash_table(size, free_symbol)`: a new table of `size` buckets whose entries `free_symbol(key, value)` releases."
function PL_new_hash_table(size::Int, free_symbol::FS)::Table{Nothing, FS} where {FS}
    return newHTable(size, nothing, free_symbol)
end

# PORT: pl-table.c PL_free_hash_table
"`PL_free_hash_table(table)`: destroy the table."
function PL_free_hash_table(table::Table)::Bool
    destroyHTable(table)
    return true
end

# PORT: pl-table.c PL_lookup_hash_table
"`PL_lookup_hash_table(table, key)`: the value of `key`, or 0."
PL_lookup_hash_table(table::Table, key::UInt64)::UInt64 = lookupHTable(table, key)

# PORT: pl-table.c PL_add_hash_table
"`PL_add_hash_table(table, key, value, flags)`: add (no flag), add a new key (`PL_HT_NEW`) or update (`PL_HT_UPDATE`)."
function PL_add_hash_table(
    ld::PL_local_data{T}, table::Table, key::UInt64, value::UInt64, flags::Int
)::UInt64 where {T}
    if (flags & (PL_HT_NEW | PL_HT_UPDATE)) == 0
        return addHTable(table, key, value)
    elseif (flags & PL_HT_NEW) != 0
        return addNewHTable(ld, table, key, value)
    else
        return updateHTable(table, key, value)
    end
end

# PORT: pl-table.c PL_del_hash_table
"`PL_del_hash_table(table, key)`: delete `key`; its value or 0."
PL_del_hash_table(table::Table, key::UInt64)::UInt64 = deleteHTable(table, key)

# PORT: pl-table.c PL_clear_hash_table
"`PL_clear_hash_table(table)`: delete every entry."
function PL_clear_hash_table(table::Table)::Bool
    clearHTable(table)
    return true
end

# PORT: pl-table.c PL_new_hash_table_enum
"`PL_new_hash_table_enum(table)`: an enumerator."
PL_new_hash_table_enum(table::Table{CS, FS}) where {CS, FS} = newTableEnum(table)

# PORT: pl-table.c PL_free_hash_table_enum
"`PL_free_hash_table_enum(e)`: release an enumerator."
PL_free_hash_table_enum(e::Union{Nothing, TableEnum})::Nothing = freeTableEnum(e)

# PORT: pl-table.c PL_advance_hash_table_enum
# DIVERGES: the key and value are returned: `(found, key, value)` (see `advanceTableEnum`).
"`PL_advance_hash_table_enum(e)`: the next entry, `(found, key, value)`."
PL_advance_hash_table_enum(e::TableEnum)::Tuple{Bool, UInt64, UInt64} = advanceTableEnum(e)

# ORIGINAL: `deepcopy` has no method for an `AtomicMemory` (as for `atom_table`, src/pl-atom.jl); nobody else reads the copy.
# An entry without a name when it is read stays empty: a value read after it may be of a name another thread has just added.
function Base.deepcopy_internal(kvs::KVS, stay::IdDict)
    haskey(stay, kvs) && return stay[kvs]::KVS
    y = htable_alloc_kvs(kvs.len)
    stay[kvs] = y
    for i in 0:(kvs.len - 1)
        n = htable_name(kvs, i)
        n == NULL_KEY && continue
        v = htable_value(kvs, i)
        @atomic y.entries[2 * i + 1] = n
        @atomic y.entries[2 * i + 2] = v
    end
    @atomic y.resizing = @atomic kvs.resizing
    @atomic y.copied = @atomic kvs.copied
    @atomic y.accesses = @atomic kvs.accesses
    nxt = @atomic kvs.next
    prv = @atomic kvs.prev
    nxt === nothing || (@atomic y.next = Base.deepcopy_internal(nxt, stay)::KVS)
    prv === nothing || (@atomic y.prev = Base.deepcopy_internal(prv, stay)::KVS)
    return y
end

# ORIGINAL: for the table itself: `cleanup` is false in the copy, the thread that has it set in the original frees nothing here.
# The hooks are copied too: the hook of the queue table and of the mutex table holds the vector of its database (`QueueFreeHook`, `MutexFreeHook`), so the copy's hook must free in the copy.
function Base.deepcopy_internal(ht::Table{CS, FS}, stay::IdDict) where {CS, FS}
    haskey(stay, ht) && return stay[ht]::Table{CS, FS}
    kvs = Base.deepcopy_internal((@atomic ht.kvs), stay)::KVS
    y = Table{CS, FS}((@atomic ht.size), false, ht.copy_symbol, ht.free_symbol, kvs)
    stay[ht] = y
    y.copy_symbol = Base.deepcopy_internal(ht.copy_symbol, stay)::CS
    y.free_symbol = Base.deepcopy_internal(ht.free_symbol, stay)::FS
    return y
end
