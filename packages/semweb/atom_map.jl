# UPSTREAM: swipl-devel packages/semweb/atom_map.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2006-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF11: a map from a key (an atom or a small integer) to a set of such values, kept ordered by key, for the
# literal index of library(semweb/rdf_litindex).
#
# The differences from upstream, cited by number below:
# (1) a datum (C's `void *`) is a `UInt64` word; Julia's GC owns the memory, so `malloc` cannot fail and nothing is freed.
# (2) C's pointer to a map is its number in `PL_global_data.atom_maps` (`'$literal_map'(N)`); a destroyed map's slot is empty.
# (3) the functions take the engine, for the atom table and the debug messages. The skip list gives its destroy function
#     the engine skiplist_destroy got; its client data is the atom table.
# (4) deferfree.h's records are typed by rdf_db's (rdf_db_types.jl), so the map counts its own readers and keeps the
#     nodes to finalize itself. A replaced hash table is simply dropped: a reader holds the one it started with.
# (5) `at_least_one_empty` and the `O_SECURE` magic words belong to `O_SECURE`, which is not defined.

# PORT: atom_map.c AM_MAGIC
const AM_MAGIC = 0x6ab19e8e

# PORT: atom_map.c datum
const datum = UInt64

# PORT: atom_map.c ATOM_TAG_BITS
const ATOM_TAG_BITS = 7
# PORT: atom_map.c ATOM_TAG
const ATOM_TAG = datum(0x1)
# PORT: atom_map.c EMPTY as AM_EMPTY
const AM_EMPTY = ATOM_TAG
# PORT: atom_map.c MAP_MIN_INT
const MAP_MIN_INT = -(Int64(1) << (64 - 1 - 1))
# PORT: atom_map.c MAP_MAX_INT
const MAP_MAX_INT = -MAP_MIN_INT - 1
# PORT: atom_map.c AS_INITIAL_SIZE
const AS_INITIAL_SIZE = 4
# PORT: atom_map.c MAX_SETS
const MAX_SETS = 100

# PORT: atom_map.c tag as datum_tag
datum_tag(d::datum)::Int = Int(d & 0x1)
# PORT: atom_map.c isAtomDatum
isAtomDatum(d::datum)::Bool = (d & ATOM_TAG) != 0
# PORT: atom_map.c isIntDatum
isIntDatum(d::datum)::Bool = !isAtomDatum(d)

# PORT: atom_map.c init_datum_store as atom_mask
# DIVERGES: C takes the low bits of the word of `[]`; every atom word here ends in the same tag bits.
"The low bits every atom word shares."
const atom_mask = TAG_ATOM & ((UInt64(1) << (ATOM_TAG_BITS - 1)) - 1)

# PORT: atom_map.c atom_from_datum
# DIVERGES: (3).
"The atom word of the atom datum `d`."
function atom_from_datum(ld::PL_local_data, d::datum)::word
    a = ((d & ~UInt64(0x1)) << (ATOM_TAG_BITS - 1)) | atom_mask
    rdf_debuglevel(ld) >= 9 &&
        _rdf_dprintf(ld, "0x%lx --> %s\n", d % Int, _rdf_atom_chars(ld, a))
    return a
end

# PORT: atom_map.c integer_from_datum
"The integer of the integer datum `d`."
integer_from_datum(d::datum)::Int64 = (d % Int64) >> 1

# PORT: atom_map.c atom_to_datum
# DIVERGES: (3).
"The datum of the atom word `a`."
function atom_to_datum(ld::PL_local_data, a::word)::datum
    v = (a >> (ATOM_TAG_BITS - 1)) | ATOM_TAG
    rdf_debuglevel(ld) >= 9 &&
        _rdf_dprintf(ld, "Atom %s --> 0x%lx\n", _rdf_atom_chars(ld, a), v % Int)
    return v
end

# PORT: atom_map.c integer_to_datum
"The datum of the integer `v`."
integer_to_datum(v::Int64)::datum = (v % UInt64) << 1

# PORT: atom_map.c hash_datum
"The hash of the datum `d`."
hash_datum(d::datum)::UInt32 = rdf_murmer_hash((d,), 8, UInt32(MURMUR_SEED))

                 #=******************************
                 *            RECORDS           *
                 ******************************=#

# PORT: atom_map.c atom_chash
# DIVERGES: `allocated` is the length of `atoms`.
"A closed hash table of datums."
struct atom_chash
    atoms::Vector{datum}
end

# PORT: atom_map.c atom_set
"A set of datums: the number of cells in use and the table."
mutable struct atom_set
    size::Int
    entries::atom_chash
end

# PORT: atom_map.c node_data
"A key of the map and its values."
mutable struct node_data
    key::datum
    const values::atom_set
end

# PORT: atom_map.c node_data_ex
# DIVERGES: holds the engine, which `cmp_atom_info` needs.
"A search key: the node data sought and the information of its atom."
struct node_data_ex{T}
    ld::PL_local_data{T}
    data::node_data
    atom::rdf_atom_info
end

function cmp_node_data end
function free_node_data end

# PORT: atom_map.c atom_map
# DIVERGES: (4): `active`, `freed` and `scan_lock` are its `defer_free defer`; C's `new` is `new_`.
"A map from a datum to a set of datums."
mutable struct atom_map <: AbstractSfilter
    magic::UInt32                                   # AM_MAGIC
    value_count::Int                                # total # values in all keys
    const lock::ReentrantLock                       # Multi-threaded access
    list::Union{
        Nothing,
        skiplist{node_data, atoms_t, typeof(cmp_node_data), typeof(free_node_data)}
    }                                               # Skip list
    const scan_lock::ReentrantLock
    active::Int
    const freed::Vector{node_data}
    existing::Float32                               # Locking policy
    new_::Float32                                   # Locking policy
end

# ORIGINAL: C's `map->list`, which is part of the record; here it is set by init_map.
"The skip list of `m`."
am_list(m::atom_map) =
    m.list::skiplist{node_data, atoms_t, typeof(cmp_node_data), typeof(free_node_data)}

                 #=******************************
                 *          BASIC STUFF         *
                 ******************************=#

# ORIGINAL: the registry of (2) grows under one lock.
const atom_maps_lock = ReentrantLock()

# PORT: atom_map.c get_atom_map
# DIVERGES: (2); returns the map, or `nothing` with the error raised, where C writes `*map`.
"The map the term `t` denotes, or `nothing` after `type_error(atom_map, t)`."
function get_atom_map(ld::PL_local_data{T}, t::term_t)::Union{Nothing, atom_map} where {T}
    if PL_is_functor(ld, t, mk_sym(T, Symbol("\$literal_map")), 1)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, t, a)
        ptr = PL_get_pointer(ld, a)
        if ptr !== nothing
            maps = _query_gd(ld).atom_maps
            am = lock(atom_maps_lock) do
                1 <= ptr <= length(maps) ? maps[ptr] : nothing
            end
            am isa atom_map && am.magic == AM_MAGIC && return am
        end
    end
    PL_type_error(ld, "atom_map", t)
    return nothing
end

# PORT: atom_map.c unify_atom_map
# DIVERGES: (2): the pointer is the number `n`.
"Unify `t` with `'\$literal_map'(n)`."
function unify_atom_map(ld::PL_local_data{T}, t::term_t, n::Int)::Bool where {T}
    PL_unify_functor(ld, t, mk_sym(T, Symbol("\$literal_map")), 1) || return false
    a = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, t, a)
    return PL_unify_pointer(ld, a, n)
end

                 #=******************************
                 *             DATUM            *
                 ******************************=#

# PORT: atom_map.c get_datum
# DIVERGES: returns the datum, or `nothing` with the error raised, where C writes `*d`.
"The datum of the atom or integer `t`."
function get_datum(ld::PL_local_data{T}, t::term_t)::Union{Nothing, datum} where {T}
    a = PL_get_atom(ld, t)
    a === nothing || return atom_to_datum(ld, _atom_word!(ld, a))
    l = PL_get_intptr(ld, t)
    if l !== nothing
        if l < MAP_MIN_INT || l > MAP_MAX_INT
            PL_representation_error(ld, "integer_range")
            return nothing
        end
        return integer_to_datum(Int64(l))
    end
    PL_type_error(ld, "atom or integer", t)
    return nothing
end

# ORIGINAL: C's `node_data_ex search` on the stack, with the set not yet made.
"A search key for the datum `key`, whose atom word is `handle`."
function _search_key(ld::PL_local_data{T}, key::datum, handle::word) where {T}
    set = atom_set(0, atom_chash(datum[]))
    return node_data_ex{T}(ld, node_data(key, set), rdf_atom_info(handle))
end

# PORT: atom_map.c get_search_datum
# DIVERGES: returns the search key, or `nothing` with the error raised, where C fills `*search`.
"The search key of the atom or integer `t`."
function get_search_datum(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, node_data_ex{T}} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        w = _atom_word!(ld, a)
        return _search_key(ld, atom_to_datum(ld, w), w)
    end
    l = PL_get_intptr(ld, t)
    if l !== nothing
        if l < MAP_MIN_INT || l > MAP_MAX_INT
            PL_representation_error(ld, "integer_range")
            return nothing
        end
        return _search_key(ld, integer_to_datum(Int64(l)), word(0))
    end
    PL_type_error(ld, "atom or integer", t)
    return nothing
end

# PORT: atom_map.c unify_datum
"Unify `t` with the atom or integer of `d`."
function unify_datum(ld::PL_local_data{T}, t::term_t, d::datum)::Bool where {T}
    if isAtomDatum(d)
        return PL_unify_atom(ld, t, _atom_value(ld, atom_from_datum(ld, d)))
    else
        return PL_unify_integer(ld, t, Int(integer_from_datum(d)))
    end
end

# PORT: atom_map.c lock_datum
# DIVERGES: (3).
"Take a reference on the atom of `d`."
function lock_datum(ld::PL_local_data, d::datum)::Nothing
    isAtomDatum(d) && PL_register_atom(ld.atoms, atom_from_datum(ld, d))
    return nothing
end

# PORT: atom_map.c unlock_datum
# DIVERGES: (3).
"Drop a reference on the atom of `d`."
function unlock_datum(ld::PL_local_data, d::datum)::Nothing
    if d != AM_EMPTY
        isAtomDatum(d) && PL_unregister_atom(ld.atoms, atom_from_datum(ld, d))
    end
    return nothing
end

# PORT: atom_map.c format_datum
# DIVERGES: answers the bytes, where C writes a number into `buf`.
"The text of `d` for a debug message."
function format_datum(ld::PL_local_data, d::datum)::Vector{UInt8}
    isAtomDatum(d) && return _rdf_atom_chars(ld, atom_from_datum(ld, d))
    return Vector{UInt8}(string(integer_from_datum(d)))
end

                 #=******************************
                 *           ATOM SETS          *
                 ******************************=#

# PORT: atom_map.c init_atom_set
# DIVERGES: (1), (3).
"Make `as` the set of `a0` alone."
function init_atom_set(ld::PL_local_data, map::atom_map, as::atom_set, a0::datum)::Bool
    as.size = 0
    as.entries = atom_chash(fill(AM_EMPTY, AS_INITIAL_SIZE))
    insert_atom_set(map, as, a0)
    lock_datum(ld, a0)
    return true
end

# PORT: atom_map.c in_atom_set
"Whether `a` is in the set; may run beside insert and delete."
function in_atom_set(as::atom_set, a::datum)::Bool
    snap = as.entries
    n = length(snap.atoms)
    d = Int(hash_datum(a) % UInt32(n)) + 1
    while true
        snap.atoms[d] == a && return true
        snap.atoms[d] == AM_EMPTY && return false
        d += 1
        d > n && (d = 1)
    end
end

# PORT: atom_map.c resize_atom_set
# DIVERGES: (1), (4).
"Move the set to a table of `size` cells."
function resize_atom_set(map::atom_map, as::atom_set, size::Int)::Bool
    new = atom_chash(fill(AM_EMPTY, size))
    for p in as.entries.atoms
        p != AM_EMPTY && insert_atom_hash(new, p)
    end
    as.entries = new                                # must be synchronized
    return true
end

# PORT: atom_map.c insert_atom_hash
"Put `add` in the table; 1 if it was added, 0 if it was there."
function insert_atom_hash(hash::atom_chash, add::datum)::Int
    n = length(hash.atoms)
    d = Int(hash_datum(add) % UInt32(n)) + 1
    while true
        hash.atoms[d] == add && return 0            # nothing added
        if hash.atoms[d] == AM_EMPTY
            hash.atoms[d] = add
            return 1
        end
        d += 1
        d > n && (d = 1)
    end
end

# PORT: atom_map.c insert_atom_set
# DIVERGES: (1): never -1 (out of memory).
"Add `a` to the set; 0 if nothing was added, 1 if it was."
function insert_atom_set(map::atom_map, as::atom_set, a::datum)::Int
    if 4 * (as.size + 1) > 3 * length(as.entries.atoms)
        resize_atom_set(map, as, 2 * length(as.entries.atoms))
    end
    rc = insert_atom_hash(as.entries, a)
    as.size += rc
    return rc
end

# PORT: atom_map.c delete_atom_set
# DIVERGES: (1): never -1 (out of memory).
"Take `a` out of the set; false if it was not in it."
function delete_atom_set(map::atom_map, as::atom_set, a::datum)::Bool
    allocated = length(as.entries.atoms)
    if as.size < allocated ÷ 4 && allocated > AS_INITIAL_SIZE
        resize_atom_set(map, as, allocated ÷ 2)
    end
    atoms = as.entries.atoms
    n = length(atoms)
    i = Int(hash_datum(a) % UInt32(n))              # 0-based, as C
    while atoms[i + 1] != AM_EMPTY && atoms[i + 1] != a
        i += 1
        i == n && (i = 0)
    end
    atoms[i + 1] == AM_EMPTY && return false        # not in table
    as.size -= 1
    atoms[i + 1] = AM_EMPTY                         # R1
    j = i
    while true
        i += 1
        i == n && (i = 0)
        atoms[i + 1] == AM_EMPTY && break
        r = Int(hash_datum(atoms[i + 1]) % UInt32(n))
        ((i >= r && r > j) || (r > j && j > i) || (j > i && i >= r)) && continue
        atoms[j + 1] = atoms[i + 1]
        atoms[i + 1] = AM_EMPTY
        j = i
    end
    return true
end

# PORT: atom_map.c destroy_atom_set
# DIVERGES: (1), (3).
"Drop the references of the values."
function destroy_atom_set(ld::PL_local_data, as::atom_set)::Nothing
    for d in as.entries.atoms
        unlock_datum(ld, d)
    end
    return nothing
end

# PORT: atom_map.c finalize_atom_set
# DIVERGES: (1), (3), (4).
"Drop the references of the values of a set readers may still hold."
function finalize_atom_set(ld::PL_local_data, as::atom_set)::Nothing
    for d in as.entries.atoms
        unlock_datum(ld, d)
    end
    return nothing
end

# PORT: atom_map.c free_node_data
# DIVERGES: (3): takes the engine, where C takes the map.
"Release the key and the values of a node."
function free_node_data(data::node_data, ld::PL_local_data)::Nothing
    rdf_debuglevel(ld) >= 2 &&
        _rdf_dprintf(ld, "Destroying node with key = %s\n", format_datum(ld, data.key))

    unlock_datum(ld, data.key)
    finalize_atom_set(ld, data.values)
    return nothing
end

# ORIGINAL: (4), deferfree.h enter_scan.
"Register a reader of `map`."
function am_enter_scan(map::atom_map)::Nothing
    lock(map.scan_lock) do
        map.active += 1
    end
    return nothing
end

# ORIGINAL: (4), deferfree.h exit_scan: the last reader finalizes what was deleted meanwhile, the newest first and
# outside the lock.
"Unregister a reader of `map`."
function am_exit_scan(ld::PL_local_data, map::atom_map)::Nothing
    freed = node_data[]
    lock(map.scan_lock)
    try
        map.active -= 1
        if map.active == 0
            while !isempty(map.freed)
                push!(freed, pop!(map.freed))
            end
        end
    finally
        unlock(map.scan_lock)
    end
    for data in freed
        free_node_data(data, ld)
    end
    return nothing
end

# ORIGINAL: (4), deferfree.h deferred_finalize with free_node_data.
"Finalize `data` once there is no reader of `map`."
function am_deferred_finalize(map::atom_map, data::node_data)::Nothing
    lock(map.scan_lock) do
        push!(map.freed, data)
    end
    return nothing
end

                 #=******************************
                 *        TREE INTERFACE        *
                 ******************************=#

# PORT: atom_map.c cmp_node_data
"Order: integers by value, then atoms as `cmp_atom_info`."
function cmp_node_data(l::node_data_ex, r::node_data, cd::atoms_t)::Int
    d1 = l.data.key
    d2 = r.key
    d = datum_tag(d1) - datum_tag(d2)
    if d == 0
        if isAtomDatum(d1)
            return cmp_atom_info(l.ld, l.atom, atom_from_datum(l.ld, d2))
        else
            l1 = integer_from_datum(d1)
            l2 = integer_from_datum(d2)
            return l1 > l2 ? 1 : l1 < l2 ? -1 : 0
        end
    end
    return d
end

# ORIGINAL: C's `memcpy` of the search key's payload into a new cell (skiplist.jl).
_skip_payload(key::node_data_ex) = key.data

# PORT: atom_map.c init_map
# DIVERGES: map_alloc (malloc) has no counterpart, (1).
"Give `m` its empty skip list."
function init_map(m::atom_map, atoms::atoms_t)::Nothing
    m.list = skiplist_init(node_data, atoms, cmp_node_data, free_node_data)
    return nothing
end

# PORT: atom_map.c new_atom_map
# DIVERGES: (1), (2).
"`new_atom_map(-Map)`."
function new_atom_map(ld::PL_local_data{T}, handle::term_t)::Bool where {T}
    m = atom_map(
        0, 0, ReentrantLock(), nothing, ReentrantLock(), 0, node_data[], 0, 0
    )
    init_map(m, ld.atoms)
    m.magic = AM_MAGIC
    maps = _query_gd(ld).atom_maps
    n = lock(atom_maps_lock) do
        push!(maps, m)
        length(maps)
    end
    return unify_atom_map(ld, handle, n)
end

# PORT: atom_map.c destroy_atom_map
# DIVERGES: (2), (4).
"`destroy_atom_map(+Map)`."
function destroy_atom_map(ld::PL_local_data{T}, handle::term_t)::Bool where {T}
    m = get_atom_map(ld, handle)
    m === nothing && return false
    lock(m.lock)
    if m.active != 0
        unlock(m.lock)
        return PL_permission_error(ld, "destroy", "atom_map", handle)
    end
    m.magic = 0
    skiplist_destroy(am_list(m), ld)
    unlock(m.lock)
    maps = _query_gd(ld).atom_maps
    lock(atom_maps_lock) do
        i = findfirst(x -> x === m, maps)
        i === nothing || (maps[i] = nothing)
    end
    return true
end

                 #=******************************
                 *            INSERT            *
                 ******************************=#

# PORT: atom_map.c insert_atom_map4
# DIVERGES: `keys` 0 is C's absent term: here it is the integer that names no term reference.
"`rdf_insert_literal_map(+Map, +From, +To, -Keys)`."
function insert_atom_map4(
    ld::PL_local_data{T}, handle::term_t, from::term_t, to::term_t, keys::term_t
)::Bool where {T}
    map = get_atom_map(ld, handle)
    map === nothing && return false
    search = get_search_datum(ld, from)
    search === nothing && return false
    a2 = get_datum(ld, to)
    a2 === nothing && return false
    am_enter_scan(map)
    cell = skiplist_find(am_list(map), search)
    if cell !== nothing
        data = cell.payload
        lock(map.lock)
        if !skiplist_erased_payload(cell) && insert_atom_set(map, data.values, a2) != 0
            lock_datum(ld, a2)          # it may otherwise be deleted concurrently
            map.value_count += 1
        end
        unlock(map.lock)
    else
        if keys != 0 && !PL_unify_integer(ld, keys, (@atomic am_list(map).count) + 1)
            am_exit_scan(ld, map)
            return false
        end
        init_atom_set(ld, map, search.data.values, a2)
        found = nothing
        if map.existing * 2 > map.new_
            cell = skiplist_find(am_list(map), search)
            if cell !== nothing
                lock(map.lock)
                if !skiplist_erased_payload(cell)
                    found = cell
                else
                    unlock(map.lock)
                end
            end
        end
        is_new = false
        if found === nothing
            lock(map.lock)
            found, is_new = skiplist_insert(am_list(map), search)
        end
        if is_new
            map.new_ = Float32(Float64(map.new_) * 0.99 + 1.0)
            map.value_count += 1
            lock_datum(ld, search.data.key)
        else                                            # found:
            map.existing = Float32(Float64(map.existing) * 0.99 + 1.0)
            if insert_atom_set(map, found.payload.values, a2) > 0
                map.value_count += 1
                lock_datum(ld, a2)
            end
        end
        unlock(map.lock)
        is_new || destroy_atom_set(ld, search.data.values)
    end
    am_exit_scan(ld, map)
    return true
end

# PORT: atom_map.c insert_atom_map3
"`rdf_insert_literal_map(+Map, +From, +To)`."
function insert_atom_map3(
    ld::PL_local_data{T}, handle::term_t, from::term_t, to::term_t
)::Bool where {T}
    return insert_atom_map4(ld, handle, from, to, 0)
end

                 #=******************************
                 *            DELETE            *
                 ******************************=#

# PORT: atom_map.c delete_atom_map2
"`rdf_delete_literal_map(+Map, +From)`."
function delete_atom_map2(
    ld::PL_local_data{T}, handle::term_t, from::term_t
)::Bool where {T}
    map = get_atom_map(ld, handle)
    map === nothing && return false
    search = get_search_datum(ld, from)
    search === nothing && return false
    lock(map.lock)
    am_enter_scan(map)
    cell = skiplist_delete(am_list(map), search)
    if cell !== nothing
        data = cell.payload
        map.value_count -= data.values.size
        am_deferred_finalize(map, data)
    end
    am_exit_scan(ld, map)
    unlock(map.lock)
    return true
end

# PORT: atom_map.c delete_atom_map3
# DIVERGES: the search key already holds the node's key, so C's `search.data = *data` is not needed.
"`rdf_delete_literal_map(+Map, +From, +To)`."
function delete_atom_map3(
    ld::PL_local_data{T}, handle::term_t, from::term_t, to::term_t
)::Bool where {T}
    map = get_atom_map(ld, handle)
    map === nothing && return false
    search = get_search_datum(ld, from)
    search === nothing && return false
    a2 = get_datum(ld, to)
    a2 === nothing && return false
    am_enter_scan(map)
    cell = skiplist_find(am_list(map), search)
    if cell !== nothing && in_atom_set(cell.payload.values, a2)
        data = cell.payload
        as = data.values
        lock(map.lock)
        if !skiplist_erased_payload(cell) && delete_atom_set(map, as, a2)
            unlock_datum(ld, a2)
            map.value_count -= 1
            if as.size == 0
                gone = skiplist_delete(am_list(map), search)
                @assert gone === cell
                am_deferred_finalize(map, data)
            end
        end
        unlock(map.lock)
    end
    am_exit_scan(ld, map)
    return true
end

                 #=******************************
                 *            SEARCH            *
                 ******************************=#

# PORT: atom_map.c pn_set
"A set of a search and whether it was negated."
struct pn_set
    set::atom_set
    neg::Bool                                       # not(Lit)
end

# PORT: atom_map.c cmp_atom_set_size
"Negated sets last, then the smaller set first."
function cmp_atom_set_size(ap1::pn_set, ap2::pn_set)::Int
    ap1.neg != ap2.neg && return ap1.neg ? 1 : -1   # all negatives at the end
    return ap1.set.size == ap2.set.size ? 0 : ap1.set.size < ap2.set.size ? -1 : 1
end

# PORT: atom_map.c find_atom_map_protected
"The body of `rdf_find_literal_map/3`, inside a scan."
function find_atom_map_protected(
    ld::PL_local_data{T}, map::atom_map, keys::term_t, literals::term_t
)::Bool where {T}
    as = pn_set[]
    tmp = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, keys)
    head = PL_new_term_ref(ld)
    while PL_get_list(ld, tail, head, tail)
        neg = false
        if PL_is_functor(ld, head, mk_sym(T, :not), 1)
            _PL_get_arg(ld, 1, head, tmp)
            search = get_search_datum(ld, tmp)
            search === nothing && return false
            neg = true
        else
            search = get_search_datum(ld, head)
            search === nothing && return false
        end
        cell = skiplist_find(am_list(map), search)
        if cell !== nothing
            if length(as) + 1 >= MAX_SETS
                return PL_resource_error(ld, "max_search_atoms")
            end
            push!(as, pn_set(cell.payload.values, neg))
            rdf_debuglevel(ld) >= 2 && _rdf_dprintf(
                ld, "Found atom-set of size %zd\n", cell.payload.values.size)
        elseif !neg
            return PL_unify_nil(ld, literals)
        end
    end
    PL_get_nil(ld, tail) || return PL_type_error(ld, "list", tail)
    sort!(as; lt=(x, y) -> cmp_atom_set_size(x, y) < 0, alg=MergeSort)
    (isempty(as) || as[1].neg) && return PL_domain_error(ld, "keywords", keys)
    PL_put_term(ld, tail, literals) || return false
    for a in as[1].set.entries.atoms
        a == AM_EMPTY && continue
        skip = false
        for i in 2:length(as)
            if in_atom_set(as[i].set, a) == as[i].neg
                skip = true
                break
            end
        end
        skip && continue
        (PL_unify_list(ld, tail, head, tail) && unify_datum(ld, head, a)) || return false
    end
    return PL_unify_nil(ld, tail)
end

# PORT: atom_map.c find_atom_map
"`rdf_find_literal_map(+Map, +Keys, -Literals)`."
function find_atom_map(
    ld::PL_local_data{T}, handle::term_t, keys::term_t, literals::term_t
)::Bool where {T}
    map = get_atom_map(ld, handle)
    map === nothing && return false
    am_enter_scan(map)
    rc = find_atom_map_protected(ld, map, keys, literals)
    am_exit_scan(ld, map)
    return rc
end

                 #=******************************
                 *             KEYS             *
                 ******************************=#

# PORT: atom_map.c between_keys
"Add the integer keys from `min` to `max` to the open list `tail`."
function between_keys(
    ld::PL_local_data{T},
    map::atom_map,
    min::Int64,
    max::Int64,
    head::term_t,
    tail::term_t
)::Bool where {T}
    state = skiplist_enum{node_data}(nothing)

    rdf_debuglevel(ld) >= 2 &&
        _rdf_dprintf(ld, "between %ld .. %ld\n", min, max)

    search = _search_key(ld, integer_to_datum(min), word(0))
    cell = skiplist_find_first(am_list(map), search, state)
    if cell !== nothing && isIntDatum(cell.payload.key)
        while true
            data = cell.payload
            integer_from_datum(data.key) > max && break
            if !PL_unify_list(ld, tail, head, tail) || !unify_datum(ld, head, data.key)
                skiplist_find_destroy(state)
                return false
            end
            cell = skiplist_find_next(state)
            (cell === nothing || !isIntDatum(cell.payload.key)) && break
        end
        skiplist_find_destroy(state)
    end
    return true
end

# PORT: atom_map.c rdf_keys_in_literal_map_proteced
# DIVERGES: a `spec` without name and arity returns after raising its `key-specifier` type error.
"The body of `rdf_keys_in_literal_map/3`, inside a scan."
function rdf_keys_in_literal_map_proteced(
    ld::PL_local_data{T}, map::atom_map, spec::term_t, keys::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, keys)
    head = PL_new_term_ref(ld)
    na = PL_get_name_arity(ld, spec)
    na === nothing && return PL_type_error(ld, "key-specifier", spec)
    name, arity = na
    if _sym_is(name, :all)
        state = skiplist_enum{node_data}(nothing)
        cell = skiplist_find_first(am_list(map), nothing, state)
        while cell !== nothing
            data = cell.payload
            if !PL_unify_list(ld, tail, head, tail) || !unify_datum(ld, head, data.key)
                skiplist_find_destroy(state)
                return false
            end
            cell = skiplist_find_next(state)
        end
        skiplist_find_destroy(state)
    elseif _sym_is(name, :key) && arity == 1
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, spec, a)
        search = get_search_datum(ld, a)
        search === nothing && return false
        cell = skiplist_find(am_list(map), search)
        if cell !== nothing
            size = cell.payload.values.size
            size > 0 && return PL_unify_integer(ld, keys, size)
            @assert size == 0
        end
        return false
    elseif (_sym_is(name, :prefix) || _sym_is(name, :case)) && arity == 1
        a = PL_new_term_ref(ld)
        how = _sym_is(name, :prefix) ? STR_MATCH_PREFIX : STR_MATCH_ICASE
        _PL_get_arg(ld, 1, spec, a)
        prefix_atom = PL_get_atom_ex(ld, a)
        prefix_atom === nothing && return false
        first_a = first_atom(ld, _atom_word!(ld, prefix_atom), STR_MATCH_PREFIX)
        state = skiplist_enum{node_data}(nothing)
        search = _search_key(ld, atom_to_datum(ld, first_a), first_a)
        cell = skiplist_find_first(am_list(map), search, state)
        while cell !== nothing
            data = cell.payload
            @assert isAtomDatum(data.key)
            match_atoms(ld, how, first_a, atom_from_datum(ld, data.key)) || break
            if !PL_unify_list(ld, tail, head, tail) || !unify_datum(ld, head, data.key)
                skiplist_find_destroy(state)
                return false
            end
            skiplist_find_destroy(state)
            cell = skiplist_find_next(state)
        end
    elseif (_sym_is(name, :ge) || _sym_is(name, :le)) && arity == 1
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, spec, a)
        val = PL_get_intptr_ex(ld, a)
        val === nothing && return false
        if _sym_is(name, :ge)
            min, max = Int64(val), MAP_MAX_INT
        else
            max, min = Int64(val), MAP_MIN_INT
        end
        between_keys(ld, map, min, max, head, tail) || return false
    elseif _sym_is(name, :between) && arity == 2
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, spec, a)
        lo = PL_get_intptr_ex(ld, a)
        lo === nothing && return false
        _PL_get_arg(ld, 2, spec, a)
        hi = PL_get_intptr_ex(ld, a)
        hi === nothing && return false
        between_keys(ld, map, Int64(lo), Int64(hi), head, tail) || return false
    else
        return PL_type_error(ld, "key-specifier", spec)
    end
    return PL_unify_nil(ld, tail)
end

# PORT: atom_map.c rdf_keys_in_literal_map
"`rdf_keys_in_literal_map(+Map, +Spec, -Keys)`."
function rdf_keys_in_literal_map(
    ld::PL_local_data{T}, handle::term_t, spec::term_t, keys::term_t
)::Bool where {T}
    map = get_atom_map(ld, handle)
    map === nothing && return false
    am_enter_scan(map)
    rc = rdf_keys_in_literal_map_proteced(ld, map, spec, keys)
    am_exit_scan(ld, map)
    return rc
end

                 #=******************************
                 *             RESET            *
                 ******************************=#

# PORT: atom_map.c rdf_reset_literal_map
"`rdf_reset_literal_map(+Map)`."
function rdf_reset_literal_map(ld::PL_local_data{T}, handle::term_t)::Bool where {T}
    map = get_atom_map(ld, handle)
    map === nothing && return false
    lock(map.lock)
    skiplist_destroy(am_list(map), ld)
    init_map(map, ld.atoms)
    map.value_count = 0
    unlock(map.lock)
    return true
end

                 #=******************************
                 *          STATISTICS          *
                 ******************************=#

# PORT: atom_map.c rdf_statistics_literal_map
"`rdf_statistics_literal_map(+Map, ?size(Keys, Relations))`."
function rdf_statistics_literal_map(
    ld::PL_local_data{T}, map::term_t, key::term_t
)::Bool where {T}
    m = get_atom_map(ld, map)
    m === nothing && return false
    if PL_is_functor(ld, key, mk_sym(T, :size), 2)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, key, a)
        PL_unify_integer(ld, a, @atomic am_list(m).count) || return false
        _PL_get_arg(ld, 2, key, a)
        return PL_unify_integer(ld, a, m.value_count)
    end
    return PL_type_error(ld, "statistics_key", key)
end

                 #=******************************
                 *           REGISTER           *
                 ******************************=#

# ORIGINAL: the VARARGS entries of the predicates, which C registers with flags 0.
function pl_rdf_new_literal_map1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return new_atom_map(ld, t0) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_destroy_literal_map1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return destroy_atom_map(ld, t0) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_reset_literal_map1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return rdf_reset_literal_map(ld, t0) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_insert_literal_map3_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return insert_atom_map3(ld, t0, t0 + 1, t0 + 2) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_insert_literal_map4_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return insert_atom_map4(ld, t0, t0 + 1, t0 + 2, t0 + 3) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_delete_literal_map3_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return delete_atom_map3(ld, t0, t0 + 1, t0 + 2) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_delete_literal_map2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return delete_atom_map2(ld, t0, t0 + 1) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_find_literal_map3_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return find_atom_map(ld, t0, t0 + 1, t0 + 2) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_keys_in_literal_map3_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return rdf_keys_in_literal_map(ld, t0, t0 + 1, t0 + 2) ? FTRUE : FFALSE
end
# ORIGINAL: as above.
function pl_rdf_statistics_literal_map2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return rdf_statistics_literal_map(ld, t0, t0 + 1) ? FTRUE : FFALSE
end

# PORT: atom_map.c install_atom_map as atom_map_extension
# (PL_register_foreign of the ten predicates, flags 0)
"atom_map.c's registration table."
const atom_map_extension = (
    PL_extension("rdf_new_literal_map", 1, pl_rdf_new_literal_map1_va, PL_FA_VARARGS),
    PL_extension(
        "rdf_destroy_literal_map", 1, pl_rdf_destroy_literal_map1_va, PL_FA_VARARGS
    ),
    PL_extension("rdf_reset_literal_map", 1, pl_rdf_reset_literal_map1_va, PL_FA_VARARGS),
    PL_extension(
        "rdf_insert_literal_map", 3, pl_rdf_insert_literal_map3_va, PL_FA_VARARGS
    ),
    PL_extension(
        "rdf_insert_literal_map", 4, pl_rdf_insert_literal_map4_va, PL_FA_VARARGS
    ),
    PL_extension(
        "rdf_delete_literal_map", 3, pl_rdf_delete_literal_map3_va, PL_FA_VARARGS
    ),
    PL_extension(
        "rdf_delete_literal_map", 2, pl_rdf_delete_literal_map2_va, PL_FA_VARARGS
    ),
    PL_extension("rdf_find_literal_map", 3, pl_rdf_find_literal_map3_va, PL_FA_VARARGS),
    PL_extension(
        "rdf_keys_in_literal_map", 3, pl_rdf_keys_in_literal_map3_va, PL_FA_VARARGS
    ),
    PL_extension(
        "rdf_statistics_literal_map",
        2,
        pl_rdf_statistics_literal_map2_va,
        PL_FA_VARARGS
    )
)

# PORT: atom_map.c install_atom_map
# DIVERGES: `init_functors` and `init_datum_store` make nothing here (the functors are looked up where they are used,
# `atom_mask` is a constant). Binds each predicate into `m` at `_EXT_ATOM_MAP_FIRST + k` (src/pl-ext.jl). The C file is
# part of the rdf_db library: `install_rdf_db` calls this, and `foreign(atom_map)` installs these alone.
"Register the predicates of atom_map.c in the module `m`."
function install_atom_map(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(atom_map_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_ATOM_MAP_FIRST + k, e.flags
        )
    end
    return nothing
end
