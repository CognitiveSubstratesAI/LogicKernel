# UPSTREAM: swipl-devel packages/semweb/hash.c @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/hash.h @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2012, University of Amsterdam
#
# S13RDF2: a set of pointers (or atoms) as a chained hash table. No file of the package calls it at this commit.
# A value is a word: an atom, or the address where C has a `void *`. Julia's GC owns the memory, so nothing is freed.

# PORT: hash.h ptr_hash_node
"A value and the next node of its chain (hash.h)."
mutable struct ptr_hash_node
    next::Union{Nothing, ptr_hash_node}     # next in chain
    value::word                             # hashed value
end

# PORT: hash.h ptr_hash_table
"A chained hash table of words (hash.h)."
mutable struct ptr_hash_table
    entries::Int                                        # # chains
    chains::Vector{Union{Nothing, ptr_hash_node}}       # hash chains
end

# PORT: hash.c ptr_hash_key
"The hash of the word `ptr` (hash.c)."
ptr_hash_key(ptr::word)::UInt32 = rdf_murmer_hash((ptr,), 8, MURMUR_SEED)

# PORT: hash.c new_ptr_hash
"An empty table of `entries` chains (hash.c)."
function new_ptr_hash(entries::Int)::ptr_hash_table
    chains = Vector{Union{Nothing, ptr_hash_node}}(undef, entries)
    fill!(chains, nothing)                              # memset(hash->chains, 0, size)
    return ptr_hash_table(entries, chains)
end

# PORT: hash.c destroy_ptr_hash
# DIVERGES: destroy_node only frees a node, so there is nothing to call for each; the chains are dropped.
"Empty `hash` (hash.c)."
function destroy_ptr_hash(hash::ptr_hash_table)::Nothing
    fill!(hash.chains, nothing)
    return nothing
end

# PORT: hash.c add_ptr_hash
"Add `value` to `hash`; false if it is there already (hash.c)."
function add_ptr_hash(hash::ptr_hash_table, value::word)::Bool
    # C: `int key`; a hash of 2^31 or more is taken modulo `entries` as an unsigned number first
    key = Int(ptr_hash_key(value) % UInt32(hash.entries)) + 1
    node = hash.chains[key]
    while node !== nothing
        node.value == value && return false              # already in hash
        node = node.next
    end
    hash.chains[key] = ptr_hash_node(hash.chains[key], value)
    return true
end

# PORT: hash.c for_ptr_hash
"Call `func(node, closure)` on each node of `hash` until one answers false; whether none did (hash.c)."
function for_ptr_hash(hash::ptr_hash_table, func::F, closure::C)::Bool where {F, C}
    for key in 1:(hash.entries)
        node = hash.chains[key]
        while node !== nothing
            next = node.next
            func(node, closure) || return false
            node = next
        end
    end
    return true
end
