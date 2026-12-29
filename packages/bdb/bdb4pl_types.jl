# UPSTREAM: swipl-devel packages/bdb/bdb4pl.h @ 4e7a3a012df5
# UPSTREAM: swipl-devel packages/bdb/bdb4pl.c @ 4e7a3a012df5
# CLASS: code
# COPYRIGHT: Copyright (c)  2017, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13BDB: the records of library(bdb). Berkeley DB is libdb-5.3, called with `ccall`; its methods are function pointers
# in its handles, read at the offsets of db.h 5.3.28 (x86_64), which packages/bdb/bdb4pl.jl names.

# PORT: bdb4pl.h dtype as D_TERM
const D_TERM = 0
const D_ATOM = 1
const D_CBLOB = 2
const D_CSTRING = 3
const D_CLONG = 4

# PORT: bdb4pl.h dbenvh
# DIVERGES: `serial` is the blob's payload where the C's blob is the struct itself (PL_BLOB_NOCOPY), `home` is a `String` or
# nothing.
"A database environment (bdb4pl.h `dbenvh`)."
mutable struct dbenvh
    env::Ptr{Cvoid}             # DB_ENV *
    symbol::word                # the blob's atom, 0: none
    serial::Int
    flags::UInt32
    thread::Int
    home::Union{Nothing, String}
end

# PORT: bdb4pl.h dbh
# DIVERGES: as `dbenvh`.
"An open database (bdb4pl.h `dbh`)."
mutable struct dbh
    db::Ptr{Cvoid}              # DB *
    symbol::word                # the blob's atom, 0: none
    serial::Int
    flags::UInt32
    key_type::Int               # D_*
    value_type::Int
    env::dbenvh
    dbenv::Ptr{Cvoid}           # the DB_ENV `db_create` was given (NULL: none)
end

# ORIGINAL: `DBT` of db.h 5.3.28 (x86_64), as the C lays it out.
struct BdbDBT
    data::Ptr{Cvoid}
    size::UInt32
    ulen::UInt32
    dlen::UInt32
    doff::UInt32
    app_data::Ptr{Cvoid}
    flags::UInt32
    pad::UInt32
end

# ORIGINAL: a `DBT` with the bytes it points at where they are ours (the C's `malloc`ed or `PL_get_nchars` buffer).
"A `DBT` and the buffer it points at, if the buffer is ours."
mutable struct DBT
    raw::Base.RefValue{BdbDBT}
    buf::Union{Nothing, Vector{UInt8}}
end

# PORT: bdb4pl.c transaction as bdb_transaction_rec
"One open transaction (bdb4pl.c `transaction`); the parent is the entry below it in the stack."
struct bdb_transaction_rec
    tid::Ptr{Cvoid}             # DB_TXN *
    env::dbenvh
end

# PORT: bdb4pl.c dbget_ctx
"The state of a `bdb_enum/3` or `bdb_get/3` choice point (bdb4pl.c `dbget_ctx`)."
mutable struct dbget_ctx
    db::dbh
    cursor::Ptr{Cvoid}          # DBC *
    key::DBT
    k2::DBT
    value::DBT
    index::Int                  # its number in `bdb_state.ctxs` (the C's address), 0: none
end

# ORIGINAL: the C's statics and thread-specific data, one set per database: the objects the blobs name by number (`nothing`:
# released), the states of the open choice points (`nothing`: free), `default_env`, and each thread's transaction stack. Several
# threads use one set: `lock` guards `ctxs` and `transactions`.
"The state of library(bdb) in a database."
struct bdb_state
    dbs::module_blocks{Union{Nothing, dbh}}
    envs::module_blocks{Union{Nothing, dbenvh}}
    ctxs::Vector{Union{Nothing, dbget_ctx}}
    transactions::Dict{Int, Vector{bdb_transaction_rec}}
    default_env::dbenvh
    lock::ReentrantLock
end

# ORIGINAL: the state of a new database.
"An empty state."
function bdb_state()::bdb_state
    return bdb_state(
        module_blocks{Union{Nothing, dbh}}(), module_blocks{Union{Nothing, dbenvh}}(),
        Union{Nothing, dbget_ctx}[], Dict{Int, Vector{bdb_transaction_rec}}(),
        dbenvh(C_NULL, word(0), 0, UInt32(0), 0, nothing), ReentrantLock()
    )
end
