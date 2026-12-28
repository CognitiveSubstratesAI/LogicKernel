# UPSTREAM: swipl-devel packages/semweb/rdf_db.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/deferfree.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/memory.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/error.c @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/query.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/buffer.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/snapshot.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/atom.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/resource.h @ b8907abd09d8
# UPSTREAM: swipl-devel packages/semweb/resource.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# Also (query.h): Copyright (c)  2011-2015, VU University Amsterdam
#
# S13RDF4: the records of the RDF database.
# S13RDF14: the records of query.h. A query does not hold its database (the record would need the database type
# before it exists): the functions of query.jl take it as an argument.
# memory.h: its barriers, CAS and prefetch macros are Julia's atomics where they are used; only MSB and BLOCKLEN
# are functions.
# DIVERGES (the file): C's atom_t is an atom word; C's simpleMutex is a ReentrantLock; a C union is one field per member.

# PORT: memory.h MSB as rdf_MSB
# DIVERGES: named apart from pl-inline.h's MSB, which counts from 0 and is undefined for 0.
"The most significant bit of `i`, plus one; 0 for 0 (memory.h)."
rdf_MSB(i::Integer)::Int = 8 * sizeof(UInt64) - leading_zeros(i % UInt64)

# PORT: memory.h BLOCKLEN
"The number of elements of block `i` of a dynamic array (memory.h)."
BLOCKLEN(i::Int)::Int = i != 0 ? 1 << (i - 1) : 1

# PORT: rdf_db.h RDF_VERSION
const RDF_VERSION = 30000                       # 3.0.0
# PORT: rdf_db.h URL_subPropertyOf
const URL_subPropertyOf = "http://www.w3.org/2000/01/rdf-schema#subPropertyOf"

# PORT: rdf_db.h lifespan
# DIVERGES: the RDF GEN_* constants carry a prefix: pl-incl.h has its own GEN_MAX.
"The generations a record was born and died in (rdf_db.h)."
mutable struct lifespan
    born::gen_t
    died::gen_t
end

# PORT: rdf_db.h GEN_UNDEF as RDF_GEN_UNDEF
const RDF_GEN_UNDEF = 0xffffffffffffffff         # no defined generation
# PORT: rdf_db.h GEN_MAX as RDF_GEN_MAX
const RDF_GEN_MAX = 0x7fffffffffffffff           # max `normal' generation
# PORT: rdf_db.h GEN_PREHIST as RDF_GEN_PREHIST
const RDF_GEN_PREHIST = 0x0000000000000000
# PORT: rdf_db.h GEN_EPOCH as RDF_GEN_EPOCH
const RDF_GEN_EPOCH = 0x0000000000000001
# PORT: rdf_db.h GEN_TBASE as RDF_GEN_TBASE
const RDF_GEN_TBASE = 0x8000000000000000         # transaction generation base
# PORT: rdf_db.h GEN_TNEST as RDF_GEN_TNEST
const RDF_GEN_TNEST = 0x0000000100000000         # max transaction nesting

# PORT: rdf_db.h T_GEN as RDF_T_GEN
"The generation of a transaction of thread `tid` at depth `d` (rdf_db.h)."
RDF_T_GEN(tid::Integer, d::Integer)::gen_t =
    RDF_GEN_TBASE + (tid % gen_t) * RDF_GEN_TNEST + (d % gen_t)

# PORT: rdf_db.h OBJ_UNTYPED
const OBJ_UNTYPED = 0x0                          # partial: don't know
# PORT: rdf_db.h OBJ_INTEGER
const OBJ_INTEGER = 0x1
# PORT: rdf_db.h OBJ_DOUBLE
const OBJ_DOUBLE = 0x2
# PORT: rdf_db.h OBJ_STRING
const OBJ_STRING = 0x3
# PORT: rdf_db.h OBJ_TERM
const OBJ_TERM = 0x4

# PORT: rdf_db.h Q_NONE
const Q_NONE = 0x0
# PORT: rdf_db.h Q_TYPE
const Q_TYPE = 0x1
# PORT: rdf_db.h Q_LANG
const Q_LANG = 0x2

# PORT: rdf_db.h BY_NONE
const BY_NONE = 0
# PORT: rdf_db.h BY_S
const BY_S = 1
# PORT: rdf_db.h BY_P
const BY_P = 2
# PORT: rdf_db.h BY_O
const BY_O = 4
# PORT: rdf_db.h BY_G
const BY_G = 8
# PORT: rdf_db.h BY_SP
const BY_SP = BY_S | BY_P
# PORT: rdf_db.h BY_SO
const BY_SO = BY_S | BY_O
# PORT: rdf_db.h BY_PO
const BY_PO = BY_P | BY_O
# PORT: rdf_db.h BY_SPO
const BY_SPO = BY_S | BY_P | BY_O
# PORT: rdf_db.h BY_SG
const BY_SG = BY_S | BY_G
# PORT: rdf_db.h BY_PG
const BY_PG = BY_P | BY_G
# PORT: rdf_db.h BY_SPG
const BY_SPG = BY_S | BY_P | BY_G
# PORT: rdf_db.h BY_OG
const BY_OG = BY_O | BY_G
# PORT: rdf_db.h BY_SOG
const BY_SOG = BY_S | BY_O | BY_G
# PORT: rdf_db.h BY_POG
const BY_POG = BY_P | BY_O | BY_G
# PORT: rdf_db.h BY_SPOG
const BY_SPOG = BY_S | BY_P | BY_O | BY_G

# PORT: rdf_db.h INDEX_TABLES
const INDEX_TABLES = 10                          # keep consistent with index_col[]
# PORT: rdf_db.h INITIAL_TABLE_SIZE
const INITIAL_TABLE_SIZE = 1024
# PORT: rdf_db.h INITIAL_RESOURCE_TABLE_SIZE
const INITIAL_RESOURCE_TABLE_SIZE = 8192
# PORT: rdf_db.h INITIAL_PREDICATE_TABLE_SIZE
const INITIAL_PREDICATE_TABLE_SIZE = 64
# PORT: rdf_db.h INITIAL_GRAPH_TABLE_SIZE
const INITIAL_GRAPH_TABLE_SIZE = 64
# PORT: rdf_db.h DUPLICATE_ADMIN_THRESHOLD
const DUPLICATE_ADMIN_THRESHOLD = 1024
# PORT: rdf_db.h MAX_HASH_FACTOR
const MAX_HASH_FACTOR = 8                        # factor to trigger re-hash
# PORT: rdf_db.h MIN_HASH_FACTOR
const MIN_HASH_FACTOR = 4                        # factor after re-hash
# PORT: rdf_db.h NO_LINE
const NO_LINE = 0

# PORT: rdf_db.h DISTINCT_DIRECT
const DISTINCT_DIRECT = 0                        # for ->distinct_subjects, etc
# PORT: rdf_db.h DISTINCT_SUB
const DISTINCT_SUB = 1

# PORT: rdf_db.h MAX_PBLOCKS
const MAX_PBLOCKS = 32
# PORT: rdf_db.h MAX_GBLOCKS
const MAX_GBLOCKS = 32
# PORT: rdf_db.h MAX_TBLOCKS
const MAX_TBLOCKS = 32
# PORT: rdf_db.h MAX_BLOCKS as RDF_MAX_BLOCKS
const RDF_MAX_BLOCKS = 20                       # allows for 2M threads

# PORT: atom.h atom_id
# DIVERGES: C's uncompacted case (`typedef atom_t atom_id`): an atom word is not SWI's tagged atom, so it is not
# shifted into 32 bits.
const atom_id = word
# PORT: atom.h ATOM_ID
"The id of the atom `a` (atom.h)."
ATOM_ID(a::word)::atom_id = a
# PORT: atom.h ID_ATOM
"The atom of the id `id` (atom.h)."
ID_ATOM(id::atom_id)::word = id

# PORT: rdf_db.h TRIPLE_NO_ID
const TRIPLE_NO_ID = UInt32(0)
# PORT: rdf_db.h triple_id
const triple_id = UInt32                          # triple identifier

# PORT: rdf_db.h cell
# DIVERGES: a list holds predicates (subPropertyOf and siblings), where C's value is a void*.
"A cell of a list (rdf_db.h). `value` is the represented resource."
mutable struct cell{V}
    value::V
    @atomic next::Union{Nothing, cell{V}}
end

# PORT: rdf_db.h list as rdf_list
# DIVERGES: named apart from porter_stem.c's list.
"A list of cells with its first and last (rdf_db.h)."
mutable struct rdf_list{V}
    @atomic head::Union{Nothing, cell{V}}
    @atomic tail::Union{Nothing, cell{V}}
end
# ORIGINAL: C's memset() of a list.
rdf_list{V}() where {V} = rdf_list{V}(nothing, nothing)

# PORT: rdf_db.h bitmatrix
"A square bit matrix (rdf_db.h)."
mutable struct bitmatrix
    width::Int
    heigth::Int
    const bits::Vector{UInt32}
end

# PORT: rdf_db.h is_leaf
"Whether a predicate was a leaf in a lifespan (rdf_db.h)."
mutable struct is_leaf
    older::Union{Nothing, is_leaf}
    lifespan::lifespan
    is_leaf::Bool
end

# PORT: rdf_db.h sub_p_matrix
"The reachability of a cloud in a lifespan (rdf_db.h)."
mutable struct sub_p_matrix
    older::Union{Nothing, sub_p_matrix}
    lifespan::lifespan
    matrix::bitmatrix
end

# PORT: rdf_db.h predicate_cloud
"A set of predicates connected by rdfs:subPropertyOf (rdf_db.h)."
mutable struct predicate_cloud{P}
    merged_into::Union{Nothing, predicate_cloud{P}}
    reachable::Union{Nothing, sub_p_matrix}
    members::Vector{P}
    size::Int
    deleted::Int
    alt_hash_count::Int
    alt_hashes::Vector{UInt32}
    hash::UInt32
    last_gc::Int
end

# PORT: rdf_db.h predicate
# DIVERGES: `cloud` and `predicate` hold each other: predicate_cloud is parametric in the predicate and declared first.
"A predicate of the database (rdf_db.h)."
mutable struct predicate
    name::word
    @atomic next::Union{Nothing, predicate}       # next in hash table
    const subPropertyOf::rdf_list{predicate}      # the one I'm subPropertyOf
    const siblings::rdf_list{predicate}           # reverse of subPropertyOf
    cloud::Union{Nothing, predicate_cloud{predicate}}
    is_leaf::Union{Nothing, is_leaf}              # cached is-leaf information
    inverse_of::Union{Nothing, predicate}
    hash::UInt32                                  # key used for hashing
    label::UInt32                                 # numeric label in cloud (24 bits)
    transitive::Bool
    @atomic triple_count::Int                     # statistics
    const distinct_updated::Vector{Int}           # [2], by DISTINCT_DIRECT/SUB
    const distinct_count::Vector{Int}
    const distinct_subjects::Vector{Int}
    const distinct_objects::Vector{Int}
end

# PORT: rdf_db.h pred_hash
"The predicate table: blocks of buckets (rdf_db.h)."
mutable struct pred_hash
    const blocks::Vector{Union{Nothing, Vector{Union{Nothing, predicate}}}}  # MAX_PBLOCKS
    @atomic bucket_count::Int
    bucket_count_epoch::Int
    count::Int
end

# PORT: rdf_db.h graph
"A named graph (rdf_db.h). `name` and `source` are atom words, 0 for none."
mutable struct graph
    @atomic next::Union{Nothing, graph}
    name::word
    source::word
    modified::Float64
    @atomic triple_count::Int
    erased::Bool
    md5::Bool                                     # do/don't record MD5
    const digest::Vector{UInt8}                   # [16]
    const unmodified_digest::Vector{UInt8}        # [16]
end

# PORT: rdf_db.h graph_hash_table
"The graph table: blocks of buckets (rdf_db.h)."
mutable struct graph_hash_table
    const blocks::Vector{Union{Nothing, Vector{Union{Nothing, graph}}}}      # MAX_GBLOCKS
    @atomic bucket_count::Int
    bucket_count_epoch::Int
    count::Int
    erased::Int                                   # erased and not reclaimed graphs
end

# PORT: rdf_db.c enum_graph
# DIVERGES: a record of `db.graph_enums`, kept by index between the solutions of rdf_graph/2.
"The state of an enumeration of the graphs (rdf_db.c)."
mutable struct enum_graph
    g::Union{Nothing, graph}
    i::Int
end

# ORIGINAL: the empty state a foreign_state_pool makes.
enum_graph() = enum_graph(nothing, -1)

# ORIGINAL: the comparison of the literal table, declared here for the type of `rdf_db.literals`.
function sl_compare_literals end

# PORT: rdf_db.h literal
# DIVERGES: the union `value` is the fields string, integer, real and record; `len` is the record's length.
"A literal object (rdf_db.h). `objtype` is an OBJ_*, `qualifier` a Q_*."
mutable struct literal
    string::word
    integer::Int64
    real::Float64
    record::Vector{UInt8}                         # external record of a term
    type_or_lang::atom_id
    hash::UInt32
    references::UInt32
    objtype::UInt8
    qualifier::UInt8
    shared::Bool                                  # member of shared table
    term_loaded::Bool                             # OBJ_TERM from quick save file
    atoms_locked::Bool
end

# PORT: rdf_db.h triple
# DIVERGES: the unions are the fields predicate_r/predicate_u, object_literal/object_resource and tp_end/tp_next
# (tp.end is used by a pattern only, tp.next by a stored triple); `match` is match_, a word of the language.
# DIVERGES: TRIPLE_MAGIC (a debugging build) is not ported.
"A triple, stored or as a pattern (rdf_db.h)."
mutable struct triple
    const lifespan::lifespan
    subject_id::atom_id
    graph_id::atom_id                             # where it comes from
    predicate_r::Union{Nothing, predicate}        # resolved: normal DB
    predicate_u::word                             # used by rdf_load_db_/3
    object_literal::Union{Nothing, literal}
    object_resource::word
    @atomic id::triple_id
    @atomic reindexed::triple_id                  # remapped by optimize_triple_hash()
    tp_end::Union{Nothing, literal}               # end for between(X,Y) patterns
    const tp_next::AtomicMemory{triple_id}        # [INDEX_TABLES] hash-table next ids
    line::UInt32                                  # graph-line number
    object_is_literal::Bool
    resolve_pred::Bool                            # predicate needs to be resolved
    indexed::UInt8                                # partials: BY_*
    match_::UInt8                                 # how to match literals
    inversed::Bool                                # partials: using inverse match
    is_duplicate::Bool
    allocated::Bool
    atoms_locked::Bool
    linked::UInt8                                 # linked into the hash chains
    loaded::Bool                                  # for EV_ASSERT_LOAD
    erased::Bool
    lingering::Bool                               # deleted; waiting for GC
    has_reindex_prev::Bool                        # some ->reindexed points to me
end

# ORIGINAL: C's memset() of a triple.
"A triple with nothing set, as C's memset() of one."
function triple()
    next = AtomicMemory{triple_id}(undef, INDEX_TABLES)
    for i in 1:INDEX_TABLES
        @atomic next[i] = TRIPLE_NO_ID
    end
    return triple(
        lifespan(0, 0), 0, 0, nothing, 0, nothing, 0, TRIPLE_NO_ID, TRIPLE_NO_ID, nothing,
        next, 0,
        false, false, 0, 0, false, false, false, false, 0, false, false, false, false
    )
end

# PORT: rdf_db.h triple_bucket
"A hash bucket: the head and tail of a triple chain (rdf_db.h)."
mutable struct triple_bucket
    @atomic head::triple_id
    @atomic tail::triple_id
    @atomic count::Int
end
# ORIGINAL: C's memset() of a bucket.
triple_bucket() = triple_bucket(TRIPLE_NO_ID, TRIPLE_NO_ID, 0)

# PORT: rdf_db.h TRIPLE_ARRAY_PREINIT
const TRIPLE_ARRAY_PREINIT = 512

# PORT: rdf_db.h triple_element
# DIVERGES: the union is two fields; C computes an element's id from its address, here it is the field `id`.
"A slot of the triple array: a triple, or a free slot (rdf_db.h)."
mutable struct triple_element
    const id::triple_id
    @atomic triple::Union{Nothing, triple}
    fnext::Union{Nothing, triple_element}         # points to another free slot
end

# PORT: rdf_db.h triple_array
"The triples by their id (rdf_db.h)."
mutable struct triple_array
    const blocks::Vector{Union{Nothing, Vector{triple_element}}}             # MAX_TBLOCKS
    @atomic freelist::Union{Nothing, triple_element}
    @atomic size::Int                             # current (allocated) size
end

# PORT: rdf_db.h triple_hash
"A hash table on the triples (rdf_db.h)."
mutable struct triple_hash
    const blocks::Vector{Union{Nothing, Vector{triple_bucket}}}              # MAX_TBLOCKS
    @atomic bucket_count::Int
    bucket_count_epoch::Int
    bucket_preinit::Int
    created::Bool
    icol::Int
    user_size::UInt32                             # user selected size as 2^N
    optimize_threshold::UInt32                    # number of resizes to leave behind
    avg_chain_len::UInt32                         # accepted average chain length
end

# PORT: rdf_db.h triple_walker
# DIVERGES: `db` is the triple array and the hash tables the walk reads, declared before rdf_db (walker_init).
"A walk over the triples of an index (rdf_db.h). `current` is nothing before and after a chain."
mutable struct triple_walker
    unbounded_hash::Int
    icol::Int
    bcount::Int
    current::Union{Nothing, triple}
    hash::Union{Nothing, triple_hash}
    array::Union{Nothing, triple_array}
end

# PORT: buffer.h triple_buffer
# DIVERGES: the fast array and the malloced one are Julia's vector.
"The triples a transaction added, deleted or updated (buffer.h)."
mutable struct triple_buffer
    const items::Vector{triple}
end

# ORIGINAL: C declares a buffer on the stack and init_triple_buffer() sets it up.
triple_buffer() = triple_buffer(triple[])

# PORT: query.h q_type
const q_type = UInt8
# PORT: query.h Q_NORMAL
const Q_NORMAL = q_type(0)                        # Normal query
# PORT: query.h Q_TRANSACTION
const Q_TRANSACTION = q_type(1)                   # A transaction

# ORIGINAL: the anonymous struct `transaction_data` of query.h's query.
"What a transaction has changed (query.h)."
mutable struct transaction_data
    added::Union{Nothing, triple_buffer}
    deleted::Union{Nothing, triple_buffer}
    updated::Union{Nothing, triple_buffer}
    prolog_id::term_t                             # Prolog transaction identifier
    const lifespans::rdf_list{lifespan}           # Lifespans that must be invalidated
end

# PORT: query.h query
# DIVERGES: no `db` (see the header); `S` is query_stack, which is declared after this record.
"One open query or transaction (query.h)."
mutable struct query{S}
    rd_gen::gen_t                                 # generation for reading
    wr_gen::gen_t                                 # generation for writing
    tr_gen::gen_t                                 # generation for transaction reading
    reindex_gen::gen_t                            # Reindex counter at start
    parent::Union{Nothing, query{S}}              # Parent query
    const stack::S                                # Query-stack I am part of
    type_::q_type                                 # Q_*
    depth::Int                                    # recursion depth
    transaction::Union{Nothing, query{S}}         # Transaction of the query
    const transaction_data::transaction_data
end

# PORT: query.h MAX_QBLOCKS
const MAX_QBLOCKS = 21                            # allows for 1M concurrent queries

# PORT: query.h query_stack
# DIVERGES: no `db` (see the header). A block holds only its own depths, where C rebases the pointer; the first
# three are `preallocated`.
"The open queries of one thread (query.h)."
mutable struct query_stack
    const blocks::Vector{Union{Nothing, Vector{query{query_stack}}}}          # MAX_QBLOCKS
    const preallocated::Vector{query{query_stack}}                            # [4]
    const lock::ReentrantLock
    transaction::Union{Nothing, query{query_stack}}                           # Current transaction
    tr_gen_base::gen_t                            # Base generation for transactions
    tr_gen_max::gen_t                             # Max generation for transactions
    top::Int                                      # Top of query stack
end

# ORIGINAL: the type `query` of query.h names one instance here.
const rdf_query = query{query_stack}

# PORT: query.h thread_info
"The data of one thread (query.h)."
mutable struct thread_info
    const queries::query_stack                    # Open queries
end

# PORT: rdf_db.h query_admin
"The administration of queries and writes (rdf_db.h)."
mutable struct query_admin
    @atomic generation::gen_t                     # global heart beat
    const query_lock::ReentrantLock               # query.lock
    thread_max::Int                               # query.thread_max
    const per_thread::Vector{Union{Nothing, Vector{Union{Nothing, thread_info}}}}   # query.per_thread
    const write_lock::ReentrantLock               # write.lock
    const generation_lock::ReentrantLock          # write.generation_lock
end

# PORT: rdf_db.h PREFIX_INITIAL_ENTRIES
const PREFIX_INITIAL_ENTRIES = 16

# PORT: rdf_db.h prefix
"An alias and its IRI prefix (rdf_db.h)."
mutable struct prefix
    alias::word
    const uri::rdf_atom_info
    next::Union{Nothing, prefix}
end

# PORT: rdf_db.h prefix_table
"The prefixes of a database, by alias (rdf_db.h)."
mutable struct prefix_table
    entries::Vector{Union{Nothing, prefix}}
    size::Int
    count::Int
end

# PORT: deferfree.h FREE_CHUNK_SIZE
const FREE_CHUNK_SIZE = 256

# PORT: deferfree.h defer_cell
# DIVERGES: C keeps a finalizer and its client data; here `finalize` says to run finalize_deferred, which chooses
# by the type of `mem`; the client data is the database exit_scan is given.
"A record waiting for the readers to leave (deferfree.h)."
mutable struct defer_cell
    next::Union{Nothing, defer_cell}
    mem::Union{Nothing, triple, literal, predicate_cloud{predicate}, graph}
    finalize::Bool
end

# PORT: deferfree.h defer_free
"The readers of a lock-free structure and what waits for them to leave (deferfree.h)."
mutable struct defer_free
    @atomic active::UInt32                        # active users
    @atomic free_cells::Union{Nothing, defer_cell}
    @atomic freed::Union{Nothing, defer_cell}
    allocated::Int
end
# ORIGINAL: C's memset() of a defer_free.
defer_free() = defer_free(0, nothing, nothing, 0)

# PORT: error.c PREFIX_EXPAND_ENTRIES
const PREFIX_EXPAND_ENTRIES = 4

# PORT: error.c prefix_cache
# DIVERGES: `loc` is C's `local`, a word of the language; the atoms are words, 0 for none.
"An expansion of `alias:loc` (error.c)."
mutable struct prefix_cache
    @atomic loc::word
    @atomic alias::word
    @atomic uri::word
    @atomic generation::Int
    @atomic locked::UInt32
end

# PORT: error.c cache as prefix_caches
# DIVERGES: C has one for the process; here each database has its own, since an atom word belongs to one atom table.
"The cached expansions of a database and the index of the last one written (error.c)."
mutable struct prefix_caches
    const cache::NTuple{PREFIX_EXPAND_ENTRIES, prefix_cache}
    @atomic cache_ptr::Int
end

"An empty cache."
prefix_caches() =
    prefix_caches(ntuple(_ -> prefix_cache(0, 0, 0, 0, 0), Val(PREFIX_EXPAND_ENTRIES)), 0)

# PORT: resource.h MAX_RBLOCKS
const MAX_RBLOCKS = 32

# PORT: resource.h resource
"A resource, counted by the number of times it is used (resource.h)."
mutable struct resource
    const name::word                              # identifier of the resource
    next::Union{Nothing, resource}                # next in hash
    @atomic references::UInt                      # #times used
end

# PORT: resource.h resource_hash
"The hash atom --> resource: blocks of buckets (resource.h)."
mutable struct resource_hash
    const blocks::Vector{Union{Nothing, Vector{Union{Nothing, resource}}}}   # MAX_RBLOCKS
    @atomic bucket_count::Int                     # (read without a lock) allocated #buckets
    bucket_count_epoch::Int                       # initial bucket count
    count::Int                                    # total #resources
end

# PORT: resource.c res_enum
# DIVERGES: C's `rdb` is not kept: it is `resources` of the current database on every call. The record is one of
# the pool `enums` of the resource database, where C's is allocated.
"Where the enumeration of rdf_resource/1 is (resource.c)."
mutable struct res_enum
    current::Union{Nothing, resource}
    current_entry::Int
end
res_enum() = res_enum(nothing, -1)

# ORIGINAL (S13THIN9): C allocates a state (`rdf_malloc`) or keeps it in the query of the thread, so no two threads have one
# state. The pools here belong to the database, which all threads share: a state is taken, given back and looked up under
# the lock of its pool (the lookup too: another thread's new state may move the Vector). The state itself has one owner.
"A `foreign_state_pool` that the threads of a database share."
struct rdf_state_pool{S}
    pool::foreign_state_pool{S}
    lock::ReentrantLock
end
rdf_state_pool{S}() where {S} = rdf_state_pool{S}(foreign_state_pool{S}(), ReentrantLock())

"A state record of the shared `p` for a new enumeration: its index, which no other thread gets."
function alloc_foreign_state!(p::rdf_state_pool)::Int
    lock(p.lock)
    try
        return alloc_foreign_state!(p.pool)
    finally
        unlock(p.lock)
    end
end

"Give the state at index `i` back to the shared `p`."
function free_foreign_state!(p::rdf_state_pool, i::Int)::Nothing
    lock(p.lock)
    try
        return free_foreign_state!(p.pool, i)
    finally
        unlock(p.lock)
    end
end

"The state at index `i` of the shared `p`."
function rdf_state(p::rdf_state_pool{S}, i::Int)::S where {S}
    lock(p.lock)
    try
        return p.pool.states[i]
    finally
        unlock(p.lock)
    end
end

"Put `s` at index `i` of the shared `p`."
function rdf_set_state!(p::rdf_state_pool{S}, i::Int, s::S)::Nothing where {S}
    lock(p.lock)
    try
        p.pool.states[i] = s
        return nothing
    finally
        unlock(p.lock)
    end
end

# PORT: resource.h resource_db
# DIVERGES: holds the `misc` lock of its database, where C holds the database itself (`db`), which is only used
# for that lock and for allocating. `enums` is the pool of rdf_resource/1's states.
"The resources of a database (resource.h)."
mutable struct resource_db
    const hash::resource_hash                     # hash atom --> resource
    const lock_misc::ReentrantLock                # db->locks.misc
    const enums::rdf_state_pool{res_enum}
end

# PORT: snapshot.h snapshot
# DIVERGES: the database is not kept (the functions take it); `id` is the number the blob holds, in place of the
# record's address.
"A snapshot of the database: the generations it sees (snapshot.h)."
mutable struct snapshot
    next::Union{Nothing, snapshot}                # linked list of known snapshots
    prev::Union{Nothing, snapshot}
    rd_gen::gen_t                                 # snapped generation
    tr_gen::gen_t                                 # snapped transaction generation
    symbol::word                                  # associated Prolog handle
    const id::Int
end

# PORT: snapshot.h SNAPSHOT_ANONYMOUS
# DIVERGES: C's `(snapshot*)1` is a record of its own.
const SNAPSHOT_ANONYMOUS = snapshot(nothing, nothing, gen_t(0), gen_t(0), word(0), 0)

# PORT: rdf_db.h snapshots as snapshot_list
# ORIGINAL: `table` holds the record of each blob number; nothing once released.
"The snapshots of a database and the oldest generation one of them keeps (rdf_db.h `db->snapshots`)."
mutable struct snapshot_list
    head::Union{Nothing, snapshot}
    tail::Union{Nothing, snapshot}
    keep::gen_t
    const table::Vector{Union{Nothing, snapshot}}
end

# PORT: rdf_db.c broadcast_callback
# DIVERGES: `pred` is C's predicate_t; here the functor and the module's index, from which PL_pred answers it
# (a Procedure's type names the term type, which a database does not).
"One monitor of a database: the events it takes and its predicate (rdf_db.c)."
mutable struct broadcast_callback
    next::Union{Nothing, broadcast_callback}
    mask::Int
    const functor::word
    const module_::Int
end

# PORT: rdf_db.c enum_pred
# DIVERGES: a record of `db.pred_enums`, kept by index between the solutions of rdf_current_predicate/1.
"The state of an enumeration of the predicates (rdf_db.c)."
mutable struct enum_pred
    p::Union{Nothing, predicate}
    i::Int
end

# ORIGINAL: the empty state a foreign_state_pool makes.
enum_pred() = enum_pred(nothing, 0)

# PORT: query.h predprop as predprop_state
# DIVERGES: C keeps this member of the union `state` in the query; here a record of `db.predprops`, which
# holds the query too, as the redo context is an index and not the query's address.
"The state of an enumeration of the properties of a predicate (query.h)."
mutable struct predprop_state
    q::Union{Nothing, rdf_query}
    prop::Int
    pred::Union{Nothing, predicate}
end

# ORIGINAL: the empty state a foreign_state_pool makes.
predprop_state() = predprop_state(nothing, 0, nothing)

# PORT: rdf_db.c visited as rdf_visited
# DIVERGES: another name, `visited` is a function of pl-prims.c here. A node is a Julia object, so C's `chunk`
# of nodes has no counterpart.
"A resource a transitive search has reached (rdf_db.c)."
mutable struct rdf_visited
    next::Union{Nothing, rdf_visited}             # next in the list
    hash_link::Union{Nothing, rdf_visited}        # next in the hash chain
    const resource::word                          # visited resource
    const distance::UInt                          # distance
end

# PORT: rdf_db.c agenda
# DIVERGES: C keeps this member of the union `state` in the query; here a record of `db.agendas`, which holds
# the query.
"The state of a transitive search (rdf_db.c)."
mutable struct agenda
    query::Union{Nothing, rdf_query}              # associated query
    head::Union{Nothing, rdf_visited}             # visited list
    tail::Union{Nothing, rdf_visited}             # tail of visited list
    to_expand::Union{Nothing, rdf_visited}        # next to expand
    to_return::Union{Nothing, rdf_visited}        # next to return
    hash::Vector{Union{Nothing, rdf_visited}}     # hash table for cycle detection
    hash_size::Int
    size::Int                                     # size of the agenda
    max_d::UInt                                   # max distance
    pattern::triple                               # partial triple used as pattern
    target::word                                  # resource we are searching for
end

# ORIGINAL: C's memset of the state: the empty agenda a foreign_state_pool makes.
function agenda()
    return agenda(
        nothing, nothing, nothing, nothing, nothing, Union{Nothing, rdf_visited}[], 0, 0,
        UInt(0),
        triple(), 0
    )
end

# DIVERGES: LITERAL_EX_MAGIC (rdf_db.h), the magic of a debugging check, has no counterpart.

# PORT: rdf_db.h literal_ex
"A literal with its text prepared for comparing (rdf_db.h)."
mutable struct literal_ex
    literal::literal
    atom::rdf_atom_info
end

# PORT: rdf_db.c cl_state
# DIVERGES: the record is one of the pool `cl_states` of the database, where C's is allocated in it. `sl_state` and
# `lit_ex` are objects of their own, where C embeds them.
"Where the enumeration of rdf_current_literal/1 is (rdf_db.c)."
mutable struct cl_state
    const sl_state::skiplist_enum{literal}
    indexed::Bool
    lit::literal
    lit_ex::literal_ex
end
# ORIGINAL: C's rdf_malloc() and memset() of a state.
function cl_state()
    lit = literal(
        word(0), 0, 0.0, UInt8[], atom_id(0), UInt32(0), UInt32(0), 0x00, 0x00, false,
        false,
        false
    )
    return cl_state(
        skiplist_enum{literal}(nothing), false, lit, literal_ex(lit, rdf_atom_info(word(0)))
    )
end

# PORT: rdf_db.h rdf_db
# DIVERGES: JOINED_DEFER: one defer_all for triples, clouds and
# literals, as the pinned build has it (defer_triples, defer_clouds and defer_literals are defines of defer_all).
# `prefix_caches` is error.c's cache, one per database.
"A database of triples (rdf_db.h)."
mutable struct rdf_db <: AbstractSfilter           # (held by PL_global_data.rdf_dbs, declared before this type)
    const by_none::triple_bucket                  # plain linked list of triples
    const hash::Vector{triple_hash}               # [INDEX_TABLES]
    const triple_array::triple_array
    created::Int
    erased::Int
    reindexed::Int
    @atomic lingering::Int
    const indexed::Vector{Int}                    # [16] count calls
    const predicates::pred_hash
    agenda_created::Int
    const graphs::graph_hash_table
    last_graph::Union{Nothing, graph}
    prefixes::Union{Nothing, prefix_table}
    const prefix_caches::prefix_caches
    const resources::resource_db
    const snapshots::snapshot_list
    const queries::query_admin
    @atomic duplicates::Int
    maintain_duplicates::Bool
    duplicates_up_to_date::Bool
    duplicate_admin_threshold::Int
    const defer_all::defer_free
    resetting::Bool
    gc_count::Int                                 # gc.count
    gc_busy::Bool
    gc_thread_started::Bool
    gc_time::Float64
    gc_reclaimed_triples::Int
    gc_reclaimed_reindexed::Int
    gc_uncollectable::Int
    gc_last_gen::gen_t
    gc_last_reindex_gen::gen_t
    const lock_literal::ReentrantLock             # locks.literal
    const lock_misc::ReentrantLock                # locks.misc
    const lock_gc::ReentrantLock                  # locks.gc
    const lock_duplicates::ReentrantLock          # locks.duplicates
    const lock_erase::ReentrantLock               # locks.erase
    const lock_prefixes::ReentrantLock            # locks.prefixes
    const graph_enums::rdf_state_pool{enum_graph}
    const pred_enums::rdf_state_pool{enum_pred}
    const predprops::rdf_state_pool{predprop_state}
    const agendas::rdf_state_pool{agenda}
    const cl_states::rdf_state_pool{cl_state}
    # DIVERGES: C's search_state is in the query. Here rdf() keeps the records in a pool; its element type holds the
    # database, so it cannot be named here and `_search_states` asserts it.
    const search_states::rdf_state_pool
    const literals::skiplist{literal, Nothing, typeof(sl_compare_literals), Nothing}
    joined_mask::Int                              # rdf_db.c joined_mask
    callback_list::Union{Nothing, broadcast_callback}
    callback_tail::Union{Nothing, broadcast_callback}
    dbg_level::Int                                # debug.c dbg_level: the level of rdf_debug/1
    dbg_serror::Union{Nothing, IOSTREAM}          # the error stream of its caller (debug.jl)
end

# DIVERGES: CHUNKSIZE, mchunk and tmp_store (rdf_db.h), the arena of the set cells, have no counterpart: a cell is a
# Julia object. So `init_tmp_store`, `alloc_tmp_store` and `destroy_tmp_store` (rdf_db.c) are not here.

# PORT: rdf_db.h TRIPLESET_INITIAL_ENTRIES
const TRIPLESET_INITIAL_ENTRIES = 4              # often small

# PORT: rdf_db.h triple_cell
"A cell of a triple set (rdf_db.h)."
mutable struct triple_cell
    next::Union{Nothing, triple_cell}
    const triple::triple
end

# PORT: rdf_db.h tripleset
"A set of triples (rdf_db.h)."
mutable struct tripleset
    entries::Vector{Union{Nothing, triple_cell}}
    size::Int
    count::Int
end

# PORT: rdf_db.c ATOMSET_INITIAL_ENTRIES
const ATOMSET_INITIAL_ENTRIES = 16

# PORT: rdf_db.c atom_cell
"A cell of an atom set (rdf_db.c)."
mutable struct atom_cell
    next::Union{Nothing, atom_cell}
    const atom::word
end

# PORT: rdf_db.c atomset
"A set of atoms (rdf_db.c)."
mutable struct atomset
    entries::Vector{Union{Nothing, atom_cell}}
    size::Int
    count::Int
end

# PORT: rdf_db.h broadcast_id
# The ids form a mask, kept consistent with monitor_mask/2 in rdf_db.pl.
@enum broadcast_id::UInt32 begin
    EV_ASSERT = 0x0001
    EV_ASSERT_LOAD = 0x0002
    EV_RETRACT = 0x0004
    EV_UPDATE = 0x0008
    EV_NEW_LITERAL = 0x0010
    EV_OLD_LITERAL = 0x0020
    EV_TRANSACTION = 0x0040
    EV_LOAD = 0x0080
    EV_CREATE_GRAPH = 0x0100
    EV_RESET = 0x0200
end
