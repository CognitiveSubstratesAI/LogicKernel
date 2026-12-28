# UPSTREAM: swipl-devel packages/bdb/bdb4pl.c @ 4e7a3a012df5
# CLASS: code
# COPYRIGHT: Copyright (c)  2015-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13BDB: the foreign library bdb4pl over libdb-5.3, all of bdb4pl.c in its order (the records: bdb4pl_types.jl).
#
# The differences from upstream, cited by number below:
# (1) libdb is called with `ccall`; the methods of DB, DBC, DB_ENV and DB_TXN are read at the offsets of db.h 5.3.28
#     (x86_64); the constants are that header's. A system without libdb-5.3.so gets a named refusal.
# (2) the C statics (atoms, functors) and `initConstants`, which fills them, do not exist: they are made where used, so the
#     engine is an argument.
# (3) the predicates are registered as varargs.
# (4) a blob's payload is the number of the object in the database's `bdb_state`; the blob types are unique, so one object
#     has one atom.
# (5) `bdb4pl.c` is built against 5.3, which has no RPC server: `get_server` is not compiled, as here.
# (6) the callback `pl_bdb_error` writes to the process's stderr: libdb gives it no engine whose `Serror` it could take.
# (7) a call that may read the disk or wait for a lock of another transaction is `gc_safe`: the C has no collector that
#     stops all threads, and here the holder of the lock could never reach its commit while a collection waits.

# The macOS name: Berkeley DB 5.3.28 dist/Makefile.in:79 (`libso`, `libdb-5.3` and libtool's suffix), the version of Homebrew's formula
# berkeley-db@5. Windows has no name: see `_bdb_library`.
const _BDB_LIB = Sys.isapple() ? "libdb-5.3.dylib" : "libdb-5.3.so"

# db.h 5.3.28, x86_64: offsets of the methods in their handles
const _DB_SET_FLAGS = 1160
const _DB_OPEN = 1008
const _DB_CLOSE = 568
const _DB_PUT = 1024
const _DB_GET = 632
const _DB_DEL = 592
const _DB_CURSOR = 584
const _DBC_GET = 464
const _DBC_CLOSE = 432
const _DBC_DEL = 448
const _ENV_CLOSE = 488
const _ENV_TXN_BEGIN = 2040
const _ENV_SET_ERRPFX = 1704
const _ENV_SET_ERRCALL = 1688
const _ENV_SET_MP_MMAPSIZE = 1896
const _ENV_SET_CACHESIZE = 1632
const _ENV_SET_THREAD_COUNT = 1960
const _ENV_OPEN = 1328
const _TXN_COMMIT = 240
const _TXN_ROLLBACK = 232

# db.h 5.3.28: the constants used
const DB_BTREE = 1
const DB_HASH = 2
const DB_RECNO = 3
const DB_UNKNOWN = 5
const DB_AUTO_COMMIT = UInt32(256)
const DB_CREATE = UInt32(1)
const DB_EXCL = UInt32(4)
const DB_MULTIVERSION = UInt32(8)
const DB_NOMMAP = UInt32(16)
const DB_RDONLY = UInt32(1024)
const DB_READ_UNCOMMITTED = UInt32(512)
const DB_THREAD = UInt32(32)
const DB_TRUNCATE = UInt32(131072)
const DB_DUP = UInt32(16)
const DB_INIT_LOCK = UInt32(256)
const DB_INIT_LOG = UInt32(512)
const DB_INIT_MPOOL = UInt32(1024)
const DB_INIT_REP = UInt32(4096)
const DB_INIT_TXN = UInt32(8192)
const DB_RECOVER = UInt32(2)
const DB_RECOVER_FATAL = UInt32(131072)
const DB_USE_ENVIRON = UInt32(4)
const DB_USE_ENVIRON_ROOT = UInt32(8)
const DB_LOCKDOWN = UInt32(16384)
const DB_FAILCHK = UInt32(16)
const DB_PRIVATE = UInt32(65536)
const DB_REGISTER = UInt32(262144)
const DB_SYSTEM_MEM = UInt32(524288)
const DB_SET = UInt32(26)
const DB_NEXT = UInt32(16)
const DB_FIRST = UInt32(7)
const DB_DBT_MALLOC = UInt32(16)
const DB_LOCK_DEADLOCK = -30993
const DB_RUNRECOVERY = -30973
const DB_NOTFOUND = -30988
const DB_KEYEMPTY = -30995
const DB_KEYEXIST = -30994
const DB_LOCK_NOTGRANTED = -30992
const DB_SECONDARY_BAD = -30972

# PORT: bdb4pl.c F_ERROR as BDB_F_ERROR
const BDB_F_ERROR = 0xffffffff
# PORT: bdb4pl.c F_UNPROCESSED as BDB_F_UNPROCESSED
const BDB_F_UNPROCESSED = 0xfffffffe
const _BDB_ERRPFX = "bdb4pl: "

# ORIGINAL: C's `handle->method`: the function pointer at `offset`.
_bdb_fn(handle::Ptr{Cvoid}, offset::Int)::Ptr{Cvoid} =
    unsafe_load(Ptr{Ptr{Cvoid}}(handle + offset))

# ORIGINAL: `db_strerror` as a String.
_bdb_strerror(rc::Integer)::String =
    unsafe_string(@ccall _BDB_LIB.db_strerror(rc::Cint)::Cstring)

# ORIGINAL: (1) the named refusal where the library cannot be opened. On Windows always: no public file list names a DLL of Berkeley DB
# 5.3 (MSYS2's package is 6.2, vcpkg's 4.8), and the method offsets above are those of x86_64 Linux's db.h.
function _bdb_library(
    ld::PL_local_data{T}, what::String, win::Bool=Sys.iswindows()
)::Nothing where {T}
    if win || Base.Libc.Libdl.dlopen(_BDB_LIB; throw_error=false) === nothing
        why = if win
            "S13BDB: Berkeley DB is not ported on Windows"
        else
            "S13BDB: $_BDB_LIB cannot be opened"
        end
        throw(NotPortedError{T}(mk_sym(T, :bdb), what, why))
    end
    return nothing
end

# ORIGINAL: C's `memset(dbt, 0, sizeof(*dbt))` of a new `DBT`.
function _bdb_dbt()::DBT
    return DBT(Ref(BdbDBT(C_NULL, 0, 0, 0, 0, C_NULL, 0, 0)), nothing)
end

# ORIGINAL: `dbt->data = buf; dbt->size = length(buf)`; the DBT keeps the buffer alive.
function _bdb_dbt(buf::Vector{UInt8})::DBT
    raw = BdbDBT(pointer(buf), UInt32(length(buf)), 0, 0, 0, C_NULL, 0, 0)
    return DBT(Ref(raw), buf)
end

# ORIGINAL: the bytes `dbt->data[0 .. size-1]`.
function _bdb_bytes(dbt::DBT)::Vector{UInt8}
    r = dbt.raw[]
    out = Vector{UInt8}(undef, r.size)
    GC.@preserve dbt out r.size > 0 &&
        unsafe_copyto!(pointer(out), Ptr{UInt8}(r.data), r.size)
    return out
end

#                    ******************************
#                    *       SYMBOL WRAPPERS      *
#                    ******************************

# ORIGINAL: (4) the number a blob holds.
function _bdb_number(b::Vector{UInt8})::Int
    n = 0
    for i in 1:8
        n = (n << 8) | Int(b[i])
    end
    return n
end

# ORIGINAL: (4) the bytes of the blob of object number `n`.
_bdb_blob_bytes(n::Int)::Vector{UInt8} =
    collect(reinterpret(UInt8, UInt64[hton(UInt64(n))]))

# ORIGINAL: (4) `PL_blob_data` of the atom word a hook gets.
function _bdb_hook_number(ld::PL_local_data{T}, aref::word)::Int where {T}
    return _bdb_number(PL_blob_data(_query_gd(ld).atoms, aref)[1]::Vector{UInt8})
end

# ORIGINAL: closing an environment closes its databases in libdb, so their handles are forgotten.
function _bdb_drop_dbs(st::bdb_state, env::dbenvh, ptr::Ptr{Cvoid})::Nothing
    for p in st.dbs
        p === nothing && continue
        p.dbenv == ptr && (p.db = C_NULL)
    end
    return nothing
end

# PORT: bdb4pl.c release_dbenv
"The `release` hook of `bdb_env`: close the environment if open (bdb4pl.c `release_dbenv`)."
function release_dbenv(ld::PL_local_data{T}, aref::word)::Bool where {T}
    st = _query_gd(ld).bdb
    n = _bdb_hook_number(ld, aref)
    db_env = st.envs[n]
    db_env === nothing && return true
    env = db_env.env
    if env != C_NULL
        db_env.env = C_NULL
        rc = @ccall gc_safe = true $(_bdb_fn(env, _ENV_CLOSE))(
            env::Ptr{Cvoid}, 0::UInt32
        )::Cint
        rc == 0 || Sdprintf(
            Serror(ld)::IOSTREAM, "Warning: BDB: DB_ENV close failed: %s\n",
            _bdb_strerror(rc)
        )
        _bdb_drop_dbs(st, db_env, env)
    end
    st.envs[n] = nothing
    return true
end

# PORT: bdb4pl.c compare_dbenvs
"The `compare` hook of `bdb_env`: the order of the objects (bdb4pl.c `compare_dbenvs`)."
function compare_dbenvs(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    return cmp(_bdb_hook_number(ld, a), _bdb_hook_number(ld, b))
end

# PORT: bdb4pl.c write_dbenv
"The `write` hook of `bdb_env` (bdb4pl.c `write_dbenv`)."
function write_dbenv(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    return Sfprintf(s, "<bdb_env>(%p)", _bdb_hook_number(ld, aref)) >= 0
end

# PORT: bdb4pl.c acquire_dbenv
"The `acquire` hook of `bdb_env`: note the atom of the blob (bdb4pl.c `acquire_dbenv`)."
function acquire_dbenv(db_env::dbenvh, symbol::word)::Nothing
    db_env.symbol = symbol
    return nothing
end

# PORT: bdb4pl.c dbenv_blob
# DIVERGES: (4).
"The blob type of a database environment (bdb4pl.c `dbenv_blob`)."
const dbenv_blob = PL_blob_t(
    PL_BLOB_UNIQUE, "bdb_env", release_dbenv, compare_dbenvs, write_dbenv, acquire_dbenv,
    nothing, nothing
)

# PORT: bdb4pl.c get_dbenv
# DIVERGES: the environment is returned, `nothing` after the error.
"The environment `t` names (a blob or `default`), or `nothing` after the error (bdb4pl.c `get_dbenv`)."
function get_dbenv(ld::PL_local_data{T}, t::term_t)::Union{Nothing, dbenvh} where {T}
    st = _query_gd(ld).bdb
    r = PL_get_blob(ld, t)
    if r !== nothing && r[3] === dbenv_blob
        p = st.envs[_bdb_number(r[1])]
        p !== nothing && p.symbol != 0 && return p
        PL_permission_error(ld, "access", "closed_bdb_env", t)
        return nothing
    end
    a = PL_get_atom(ld, t)
    a !== nothing && _sym_is(a, :default) && return st.default_env
    PL_type_error(ld, "bdb_env", t)
    return nothing
end

# PORT: bdb4pl.c unify_dbenv
"Unify `t` with the atom `default` or the blob of `db_env` (bdb4pl.c `unify_dbenv`)."
function unify_dbenv(ld::PL_local_data{T}, t::term_t, db_env::dbenvh)::Bool where {T}
    st = _query_gd(ld).bdb
    db_env === st.default_env && return PL_unify_atom(ld, t, mk_sym(T, :default))
    if db_env.serial == 0
        db_env.serial = registry_add!(st.envs, db_env)
    end
    b = _bdb_blob_bytes(db_env.serial)
    return PL_unify_blob(ld, t, b, length(b), dbenv_blob, db_env)
end

# PORT: bdb4pl.c release_db
"The `release` hook of `bdb`: close the database if open (bdb4pl.c `release_db`)."
function release_db(ld::PL_local_data{T}, aref::word)::Bool where {T}
    st = _query_gd(ld).bdb
    n = _bdb_hook_number(ld, aref)
    p = st.dbs[n]
    p === nothing && return true
    d = p.db
    if d != C_NULL
        p.db = C_NULL
        @ccall gc_safe = true $(_bdb_fn(d, _DB_CLOSE))(d::Ptr{Cvoid}, 0::UInt32)::Cint
    end
    st.dbs[n] = nothing
    return true
end

# PORT: bdb4pl.c compare_dbs
"The `compare` hook of `bdb` (bdb4pl.c `compare_dbs`)."
function compare_dbs(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    return cmp(_bdb_hook_number(ld, a), _bdb_hook_number(ld, b))
end

# PORT: bdb4pl.c write_db
"The `write` hook of `bdb` (bdb4pl.c `write_db`)."
function write_db(ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int)::Bool where {T}
    return Sfprintf(s, "<bdb>(%p)", _bdb_hook_number(ld, aref)) >= 0
end

# PORT: bdb4pl.c acquire_db
"The `acquire` hook of `bdb`: note the atom of the blob (bdb4pl.c `acquire_db`)."
function acquire_db(db::dbh, symbol::word)::Nothing
    db.symbol = symbol
    return nothing
end

# PORT: bdb4pl.c db_blob
# DIVERGES: (4).
"The blob type of a database (bdb4pl.c `db_blob`)."
const db_blob = PL_blob_t(
    PL_BLOB_UNIQUE, "bdb", release_db, compare_dbs, write_db, acquire_db, nothing, nothing
)

# PORT: bdb4pl.c get_db
# DIVERGES: the database is returned, `nothing` after the error. A blob whose `DB` is NULL (the object in the error of a
# failed open) answers `closed_bdb` to every caller but `bdb_close/1` (`need_db` false), so NULL never reaches libdb.
"The open database `t` names, or `nothing` after the error (bdb4pl.c `get_db`)."
function get_db(
    ld::PL_local_data{T}, t::term_t, need_db::Bool=true
)::Union{Nothing, dbh} where {T}
    r = PL_get_blob(ld, t)
    if r !== nothing && r[3] === db_blob
        p = _query_gd(ld).bdb.dbs[_bdb_number(r[1])]
        p !== nothing && p.symbol != 0 && (!need_db || p.db != C_NULL) && return p
        PL_permission_error(ld, "access", "closed_bdb", t)
        return nothing
    end
    PL_type_error(ld, "db", t)
    return nothing
end

# PORT: bdb4pl.c unify_db
"Unify `t` with the blob of `db` (bdb4pl.c `unify_db`)."
function unify_db(ld::PL_local_data{T}, t::term_t, db::dbh)::Bool where {T}
    st = _query_gd(ld).bdb
    if db.serial == 0
        db.serial = registry_add!(st.dbs, db)
    end
    b = _bdb_blob_bytes(db.serial)
    return PL_unify_blob(ld, t, b, length(b), db_blob, db)
end

#                    ******************************
#                    *        DATA EXCHANGE       *
#                    ******************************

# The database is an external source. Do not trust its content.

# PORT: bdb4pl.c illegal_dbt
# SYNC: 10.1.21 c4b1cf0
"Raise `syntax_error(bdb_illegal_data)` (bdb4pl.c `illegal_dbt`)."
illegal_dbt(ld::PL_local_data)::Bool = PL_syntax_error(ld, "bdb_illegal_data", nothing)

# PORT: bdb4pl.c unify_dbt
# SYNC: 10.1.21 c4b1cf0
"Unify `t` with the data of `dbt` as a value of `type` (bdb4pl.c `unify_dbt`)."
function unify_dbt(ld::PL_local_data{T}, t::term_t, type::Int, dbt::DBT)::Bool where {T}
    if type == D_TERM
        rec = PL_new_term_ref(ld)
        b = _bdb_bytes(dbt)
        PL_recorded_external_len(ld, b, length(b), rec) || return illegal_dbt(ld)
        return PL_unify(ld, t, rec)
    elseif type == D_ATOM
        b = _bdb_bytes(dbt)
        return PL_unify_chars(ld, t, Int(PL_ATOM) | Int(REP_UTF8), length(b), b)
    elseif type == D_CBLOB
        b = _bdb_bytes(dbt)
        return PL_unify_chars(ld, t, Int(PL_STRING) | Int(REP_ISO_LATIN_1), length(b), b)
    elseif type == D_CSTRING
        b = _bdb_bytes(dbt)
        e = findfirst(iszero, b)                                    # memchr(s, 0, dbt->size)
        e === nothing && return illegal_dbt(ld)
        return PL_unify_chars(ld, t, Int(PL_ATOM) | Int(REP_UTF8), e - 1, b)
    end
    b = _bdb_bytes(dbt)                                             # D_CLONG
    length(b) == sizeof(Int64) || return illegal_dbt(ld)
    return PL_unify_integer(ld, t, Int(reinterpret(Int64, b)[1]))
end

# PORT: bdb4pl.c get_dbt
# DIVERGES: the DBT is returned, `nothing` after the error.
"A `DBT` of the term `t` as a value of `type`, or `nothing` after the error (bdb4pl.c `get_dbt`)."
function get_dbt(ld::PL_local_data{T}, t::term_t, type::Int)::Union{Nothing, DBT} where {T}
    if type == D_TERM
        rec = PL_record_external(ld, t)
        rec === nothing && return nothing
        return _bdb_dbt(rec)
    elseif type == D_CLONG
        v = PL_get_long_ex(ld, t)
        v === nothing && return nothing
        return _bdb_dbt(collect(reinterpret(UInt8, Int64[v])))
    end
    flags = if type == D_ATOM
        CVT_ATOM | CVT_EXCEPTION | REP_UTF8
    elseif type == D_CBLOB
        CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_ISO_LATIN_1
    else
        CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_UTF8
    end
    r = PL_get_nchars(ld, t, UInt32(flags))
    r === nothing && return nothing
    buf = r[2][1:r[1]]
    type == D_CSTRING && push!(buf, 0x00)                           # account for terminator
    return _bdb_dbt(buf)
end

# PORT: bdb4pl.c free_dbt
"Release the buffer of an input `DBT` (bdb4pl.c `free_dbt`)."
function free_dbt(dbt::DBT, type::Int)::Nothing
    dbt.buf = nothing
    return nothing
end

# PORT: bdb4pl.c free_result_dbt
"Free the data libdb allocated (bdb4pl.c `free_result_dbt`)."
function free_result_dbt(dbt::DBT)::Nothing
    r = dbt.raw[]
    (r.flags & DB_DBT_MALLOC) != 0 && r.data != C_NULL && Libc.free(r.data)
    return nothing
end

# PORT: bdb4pl.c errors as bdb_errors
const bdb_errors = (
    (DB_LOCK_DEADLOCK, "lock_deadlock"),
    (DB_RUNRECOVERY, "runrecovery"),
    (DB_NOTFOUND, "notfound"),
    (DB_KEYEMPTY, "keyempty"),
    (DB_KEYEXIST, "keyexist"),
    (DB_LOCK_NOTGRANTED, "lock_notgranted"),
    (DB_SECONDARY_BAD, "secondary_bad")
)

# PORT: bdb4pl.c db_status
"True for 0, plain failure for a negative code, else raise `error(bdb(Id, Text, Obj), _)` (bdb4pl.c `db_status`)."
function db_status(ld::PL_local_data{T}, rval::Integer, obj::term_t)::Bool where {T}
    rval == 0 && return true
    rval < 0 && return false                                        # normal failure
    id_str = nothing
    for (code, name) in bdb_errors
        if code == rval
            id_str = name
            break
        end
    end
    ex = PL_new_term_ref(ld)
    id = PL_new_term_ref(ld)
    if id_str === nothing
        PL_unify_integer(ld, id, Int(rval))
    else
        PL_unify_atom_chars(ld, id, Vector{UInt8}(codeunits(id_str)))
    end
    error2 = PL_new_functor(ld, mk_sym(T, :error), 2)
    bdb3 = PL_new_functor(ld, mk_sym(T, :bdb), 3)
    if PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR, error2,
        PL_FUNCTOR, bdb3,
        PL_TERM, id,
        PL_CHARS, codeunits(_bdb_strerror(rval)),
        PL_TERM, obj,
        PL_VARIABLE
    )
        return PL_raise_exception(ld, ex)
    end
    return false
end

# PORT: bdb4pl.c db_status_db
"`db_status` with the blob of `db` as the object (bdb4pl.c `db_status_db`)."
function db_status_db(ld::PL_local_data{T}, rval::Integer, db::dbh)::Bool where {T}
    t = PL_new_term_ref(ld)
    unify_db(ld, t, db) && return db_status(ld, rval, t)
    return false
end

# PORT: bdb4pl.c db_status_env
"`db_status` with `db_env` as the object (bdb4pl.c `db_status_env`)."
function db_status_env(ld::PL_local_data{T}, rval::Integer, db_env::dbenvh)::Bool where {T}
    t = PL_new_term_ref(ld)
    unify_dbenv(ld, t, db_env) && return db_status(ld, rval, t)
    return false
end

# PORT: bdb4pl.c db_preoptions
# DIVERGES: returns `(env, type)` as they are after the options, or `nothing` after the error.
"The `type/1` and `environment/1` options, which are needed before the database is made (bdb4pl.c `db_preoptions`)."
function db_preoptions(
    ld::PL_local_data{T}, t::term_t, db_env::dbenvh, type::Int
)::Union{Nothing, Tuple{dbenvh, Int}} where {T}
    tail = PL_copy_term_ref(ld, t)
    head = PL_new_term_ref(ld)
    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        na === nothing && continue
        name = na[1]
        if _sym_is(name, :type)
            a0 = PL_new_term_ref(ld)
            PL_get_arg(ld, 1, head, a0)
            tp = PL_get_atom_ex(ld, a0)
            tp === nothing && return nothing
            if _sym_is(tp, :btree)
                type = DB_BTREE
            elseif _sym_is(tp, :hash)
                type = DB_HASH
            elseif _sym_is(tp, :recno)
                type = DB_RECNO
            elseif _sym_is(tp, :unknown)
                type = DB_UNKNOWN
            else
                PL_domain_error(ld, "db_type", a0)
                return nothing
            end
            return (db_env, type)
        elseif _sym_is(name, :environment)
            a0 = PL_new_term_ref(ld)
            PL_get_arg(ld, 1, head, a0)
            e = get_dbenv(ld, a0)
            e === nothing && return nothing
            db_env = e
        end
    end
    return (db_env, type)
end

# PORT: bdb4pl.c get_dtype
# DIVERGES: the type is returned, `nothing` after the error.
"The `D_*` the atom `t` names, or `nothing` after the error (bdb4pl.c `get_dtype`)."
function get_dtype(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    _sym_is(a, :term) && return D_TERM
    _sym_is(a, :atom) && return D_ATOM
    _sym_is(a, :c_blob) && return D_CBLOB
    _sym_is(a, :c_string) && return D_CSTRING
    _sym_is(a, :c_long) && return D_CLONG
    PL_domain_error(ld, "type", t)
    return nothing
end

# PORT: bdb4pl.c db_flags as bdb_db_flags
const bdb_db_flags = (
    ("auto_commit", DB_AUTO_COMMIT, UInt32(0)),
    ("create", DB_CREATE, UInt32(0)),
    ("excl", DB_EXCL, UInt32(0)),
    ("multiversion", DB_MULTIVERSION, UInt32(0)),
    ("nommap", DB_NOMMAP, UInt32(0)),
    ("rdonly", DB_RDONLY, UInt32(0)),
    ("read_uncommitted", DB_READ_UNCOMMITTED, UInt32(0)),
    ("thread", DB_THREAD, UInt32(0)),
    ("truncate", DB_TRUNCATE, UInt32(0)),
    ("dup", DB_DUP, UInt32(0)),
    ("duplicates", DB_DUP, UInt32(0))                               # compatibility
)

# PORT: bdb4pl.c db_options
# DIVERGES: returns `(ok, subdb)`; `subdb` is the NUL-terminated name or `nothing`.
"Set the types, the sub database and the flags of `db` from the options (bdb4pl.c `db_options`)."
function db_options(
    ld::PL_local_data{T}, t::term_t, db::dbh
)::Tuple{Bool, Union{Nothing, Vector{UInt8}}} where {T}
    tail = PL_copy_term_ref(ld, t)
    head = PL_new_term_ref(ld)
    flags = UInt32(0)
    subdb = nothing
    db.key_type = D_TERM
    db.value_type = D_TERM
    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        na === nothing && continue
        name, arity = na
        if arity != 1
            PL_type_error(ld, "db_option", head)
            return (false, nothing)
        end
        a0 = PL_new_term_ref(ld)
        PL_get_arg(ld, 1, head, a0)
        if _sym_is(name, :database)
            s = PL_get_chars(
                ld, a0, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_UTF8)
            )
            s === nothing && return (false, nothing)
            subdb = vcat(s, 0x00)
        elseif _sym_is(name, :key) || _sym_is(name, :value)
            dt = get_dtype(ld, a0)
            dt === nothing && return (false, nothing)
            _sym_is(name, :key) ? (db.key_type = dt) : (db.value_type = dt)
        elseif _sym_is(name, :type) || _sym_is(name, :environment)
            # handled by db_preoptions
        else
            fv = bdb_lookup_flag(ld, bdb_db_flags, name, a0)
            fv == BDB_F_ERROR && return (false, nothing)
            if fv == BDB_F_UNPROCESSED
                PL_domain_error(ld, "db_option", head)
                return (false, nothing)
            end
            flags |= fv
        end
    end
    PL_get_nil_ex(ld, tail) || return (false, nothing)
    if flags != 0
        rval = ccall(
            _bdb_fn(db.db, _DB_SET_FLAGS), Cint, (Ptr{Cvoid}, UInt32), db.db, flags
        )
        rval == 0 || return (db_status_db(ld, rval, db), subdb)
        db.flags = flags
    end
    return (true, subdb)
end

# PORT: bdb4pl.c check_same_thread
"An environment not initialised for threading is used by one thread (bdb4pl.c `check_same_thread`)."
function check_same_thread(ld::PL_local_data{T}, env::dbenvh)::Bool where {T}
    ((env.flags & DB_THREAD) != 0 || env.thread == PL_thread_self(ld)) && return true
    if env === _query_gd(ld).bdb.default_env && env.thread == 0
        env.thread = PL_thread_self(ld)
        return true
    end
    e = PL_new_term_ref(ld)
    unify_dbenv(ld, e, env) && PL_permission_error(ld, "access", "bdb_environment", e)
    return false
end

#                    ******************************
#                    *         OPEN, CLOSE        *
#                    ******************************

# PORT: bdb4pl.c pl_bdb_open
"`bdb_open(+File, +Mode, -DB, +Options)` (bdb4pl.c `pl_bdb_open`)."
function pl_bdb_open(
    ld::PL_local_data{T}, file::term_t, mode::term_t, handle::term_t, options::term_t
)::foreign_t where {T}
    _bdb_library(ld, "bdb_open/4 (bdb4pl.c pl_bdb_open)")
    fname = PL_get_file_name(ld, file, Int(PL_FILE_OSPATH))
    fname === nothing && return FFALSE
    a = PL_get_atom_ex(ld, mode)                                    # process mode
    a === nothing && return FFALSE
    if _sym_is(a, :read)
        flags = DB_RDONLY
    elseif _sym_is(a, :update)
        flags = DB_CREATE
    else
        PL_domain_error(ld, "io_mode", mode)
        return FFALSE
    end
    st = _query_gd(ld).bdb
    pre = db_preoptions(ld, options, st.default_env, DB_BTREE)
    pre === nothing && return FFALSE
    env, type = pre
    check_same_thread(ld, env) || return FFALSE
    db = dbh(C_NULL, word(0), 0, UInt32(0), D_TERM, D_TERM, env, env.env)
    ref = Ref{Ptr{Cvoid}}(C_NULL)
    rval = @ccall _BDB_LIB.db_create(
        ref::Ref{Ptr{Cvoid}}, env.env::Ptr{Cvoid}, UInt32(0)::UInt32
    )::Cint
    rval == 0 || return db_status(ld, rval, file) ? FTRUE : FFALSE
    db.db = ref[]
    ok, subdb = db_options(ld, options, db)
    if !ok
        bdb_close(db)
        return FFALSE
    end
    (env.flags & DB_INIT_TXN) != 0 && (flags |= DB_AUTO_COMMIT)
    txn = current_transaction(ld)
    cname = push!(Vector{UInt8}(codeunits(fname)), 0x00)
    fp = _bdb_fn(db.db, _DB_OPEN)
    handle_ = db.db
    subdb_ = subdb === nothing ? Ptr{UInt8}(C_NULL) : pointer(subdb)
    rval = GC.@preserve cname subdb @ccall gc_safe = true $fp(
        handle_::Ptr{Cvoid}, txn::Ptr{Cvoid}, pointer(cname)::Ptr{UInt8},
        subdb_::Ptr{UInt8}, type::Cint, flags::UInt32, 0o666::Cint
    )::Cint
    if rval != 0
        bdb_close(db)
        return db_status_db(ld, rval, db) ? FTRUE : FFALSE
    end
    return unify_db(ld, handle, db) ? FTRUE : FFALSE
end

# PORT: bdb4pl.c bdb_close
"Close `db`; the code of libdb (bdb4pl.c `bdb_close`)."
function bdb_close(db::dbh)::Cint
    d = db.db
    rval = @ccall gc_safe = true $(_bdb_fn(d, _DB_CLOSE))(
        d::Ptr{Cvoid}, 0::UInt32
    )::Cint
    db.db = C_NULL
    db.symbol = word(0)
    return rval
end

# PORT: bdb4pl.c pl_bdb_close
"`bdb_close(+DB)` (bdb4pl.c `pl_bdb_close`)."
function pl_bdb_close(ld::PL_local_data{T}, handle::term_t)::foreign_t where {T}
    db = get_db(ld, handle, false)
    db === nothing && return FFALSE
    if db.db == C_NULL || db.symbol == 0
        PL_existence_error(ld, "db", handle)
        return FFALSE
    end
    return db_status(ld, bdb_close(db), handle) ? FTRUE : FFALSE
end

# PORT: bdb4pl.c pl_bdb_is_open
"`bdb_is_open(@Term)` (bdb4pl.c `pl_bdb_is_open`)."
function pl_bdb_is_open(ld::PL_local_data{T}, t::term_t)::foreign_t where {T}
    r = PL_get_blob(ld, t)
    if r !== nothing && r[3] === db_blob
        p = _query_gd(ld).bdb.dbs[_bdb_number(r[1])]
        return p !== nothing && p.db != C_NULL && p.symbol != 0 ? FTRUE : FFALSE
    end
    PL_type_error(ld, "db", t)
    return FFALSE
end

#                    ******************************
#                    *        TRANSACTIONS        *
#                    ******************************

# PORT: bdb4pl.c my_tr_stack
"The transaction stack of this thread (bdb4pl.c `my_tr_stack`)."
function my_tr_stack(ld::PL_local_data{T})::Vector{bdb_transaction_rec} where {T}
    st = _query_gd(ld).bdb
    lock(st.lock)                                                   # other threads add their stacks
    try
        return get!(Vector{bdb_transaction_rec}, st.transactions, PL_thread_self(ld))
    finally
        unlock(st.lock)
    end
end

# PORT: bdb4pl.c free_transaction_stack
# DIVERGES: the destructor of the C's thread key is a hook at the exit of a thread (`install_bdb4pl`), so the database, the
# engine and the hook's closure are arguments. C's `assert(stack->top == NULL)` is left out (NDEBUG).
"Drop the transaction stack of the thread of `ld`, which ends (bdb4pl.c `free_transaction_stack`)."
function free_transaction_stack(
    gd::PL_global_data{T}, ld::PL_local_data{T}, buf::Nothing
)::Nothing where {T}
    st = gd.bdb
    lock(st.lock)
    try
        delete!(st.transactions, PL_thread_self(ld))
    finally
        unlock(st.lock)
    end
    return nothing
end

# PORT: bdb4pl.c begin_transaction
"Start a transaction in `env`, nested in the current one (bdb4pl.c `begin_transaction`)."
function begin_transaction(ld::PL_local_data{T}, env::dbenvh)::Bool where {T}
    if env.env != C_NULL && (env.flags & DB_INIT_TXN) != 0
        stack = my_tr_stack(ld)
        pid = isempty(stack) ? C_NULL : last(stack).tid
        tid = Ref{Ptr{Cvoid}}(C_NULL)
        e = env.env
        rval = @ccall gc_safe = true $(_bdb_fn(e, _ENV_TXN_BEGIN))(
            e::Ptr{Cvoid}, pid::Ptr{Cvoid}, tid::Ref{Ptr{Cvoid}}, 0::UInt32
        )::Cint
        rval == 0 || return db_status_env(ld, rval, env)
        push!(stack, bdb_transaction_rec(tid[], env))
        return true
    end
    ex = PL_new_term_ref(ld)
    unify_dbenv(ld, ex, env) && PL_permission_error(ld, "start", "transaction", ex)
    return false
end

# PORT: bdb4pl.c commit_transaction
"Commit the newest transaction (bdb4pl.c `commit_transaction`)."
function commit_transaction(ld::PL_local_data{T})::Bool where {T}
    t = pop!(my_tr_stack(ld))
    tid = t.tid
    rval = @ccall gc_safe = true $(_bdb_fn(tid, _TXN_COMMIT))(
        tid::Ptr{Cvoid}, 0::UInt32
    )::Cint
    rval == 0 || return db_status_env(ld, rval, t.env)
    return true
end

# PORT: bdb4pl.c abort_transaction
"Roll back the newest transaction (bdb4pl.c `abort_transaction`)."
function abort_transaction(ld::PL_local_data{T})::Bool where {T}
    t = pop!(my_tr_stack(ld))
    tid = t.tid
    rval = @ccall gc_safe = true $(_bdb_fn(tid, _TXN_ROLLBACK))(tid::Ptr{Cvoid})::Cint
    rval == 0 || return db_status_env(ld, rval, t.env)
    return true
end

# PORT: bdb4pl.c current_transaction
"The `DB_TXN *` of this thread's newest transaction, or NULL (bdb4pl.c `current_transaction`)."
function current_transaction(ld::PL_local_data{T})::Ptr{Cvoid} where {T}
    st = _query_gd(ld).bdb
    lock(st.lock)
    stack = try
        get(st.transactions, PL_thread_self(ld), nothing)
    finally
        unlock(st.lock)
    end
    stack === nothing && return C_NULL
    return isempty(stack) ? C_NULL : last(stack).tid
end

# PORT: bdb4pl.c bdb_transaction
# DIVERGES: the absent environment is `nothing` (the C's 0).
"Run `call(Goal)` once in a transaction: commit where it succeeds, else roll back (bdb4pl.c `bdb_transaction`)."
function bdb_transaction(
    ld::PL_local_data{T}, environment::Union{Nothing, term_t}, goal::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    env = gd.bdb.default_env
    if environment !== nothing
        e = get_dbenv(ld, environment)
        e === nothing && return FFALSE
        env = e
    end
    check_same_thread(ld, env) || return FFALSE
    begin_transaction(ld, env) || return FFALSE
    call1 = PL_predicate(ld, "call", 1, "system")
    qid = PL_open_query(gd, ld, nothing, PL_Q_PASS_EXCEPTION, call1, goal)
    rval = PL_next_solution(gd, ld, qid)
    PL_cut_query(ld, qid)
    if rval != 0
        return commit_transaction(ld) ? FTRUE : FFALSE
    end
    abort_transaction(ld)
    return FFALSE
end

# PORT: bdb4pl.c pl_bdb_transaction2
"`bdb_transaction(+Environment, :Goal)` (bdb4pl.c)."
pl_bdb_transaction2(ld::PL_local_data{T}, environment::term_t, goal::term_t) where {T} =
    bdb_transaction(ld, environment, goal)

# PORT: bdb4pl.c pl_bdb_transaction1
"`bdb_transaction(:Goal)` (bdb4pl.c)."
pl_bdb_transaction1(ld::PL_local_data{T}, goal::term_t) where {T} =
    bdb_transaction(ld, nothing, goal)

#                    ******************************
#                    *          DB ACCESS         *
#                    ******************************

# ORIGINAL: `db->db->put/get/del` with a key and a value.
function _bdb_kv(
    db::dbh, offset::Int, txn::Ptr{Cvoid}, k::DBT, v::DBT, flags::UInt32
)::Cint
    d = db.db
    return GC.@preserve k v @ccall gc_safe = true $(_bdb_fn(d, offset))(
        d::Ptr{Cvoid}, txn::Ptr{Cvoid}, k.raw::Ref{BdbDBT}, v.raw::Ref{BdbDBT},
        flags::UInt32
    )::Cint
end

# ORIGINAL: `db->db->del(db->db, TheTXN, &k, 0)`.
function _bdb_del(db::dbh, txn::Ptr{Cvoid}, k::DBT)::Cint
    d = db.db
    return GC.@preserve k @ccall gc_safe = true $(_bdb_fn(d, _DB_DEL))(
        d::Ptr{Cvoid}, txn::Ptr{Cvoid}, k.raw::Ref{BdbDBT}, 0::UInt32
    )::Cint
end

# ORIGINAL: `db->db->cursor(db->db, TheTXN, &cursor, 0)`: the code and the cursor.
function _bdb_cursor(db::dbh, txn::Ptr{Cvoid})::Tuple{Cint, Ptr{Cvoid}}
    d = db.db
    ref = Ref{Ptr{Cvoid}}(C_NULL)
    rval = @ccall gc_safe = true $(_bdb_fn(d, _DB_CURSOR))(
        d::Ptr{Cvoid}, txn::Ptr{Cvoid}, ref::Ref{Ptr{Cvoid}}, 0::UInt32
    )::Cint
    return (rval, ref[])
end

# ORIGINAL: `cursor->c_get(cursor, &k, &v, flags)`.
function _bdb_c_get(cursor::Ptr{Cvoid}, k::DBT, v::DBT, flags::UInt32)::Cint
    return GC.@preserve k v @ccall gc_safe = true $(_bdb_fn(cursor, _DBC_GET))(
        cursor::Ptr{Cvoid}, k.raw::Ref{BdbDBT}, v.raw::Ref{BdbDBT}, flags::UInt32
    )::Cint
end

# ORIGINAL: `cursor->c_close(cursor)`.
_bdb_c_close(cursor::Ptr{Cvoid})::Cint =
    @ccall gc_safe = true $(_bdb_fn(cursor, _DBC_CLOSE))(cursor::Ptr{Cvoid})::Cint

# PORT: bdb4pl.c pl_bdb_put
"`bdb_put(+DB, +Key, +Value)` (bdb4pl.c `pl_bdb_put`)."
function pl_bdb_put(
    ld::PL_local_data{T}, handle::term_t, key::term_t, value::term_t
)::foreign_t where {T}
    db = get_db(ld, handle)
    db === nothing && return FFALSE
    k = get_dbt(ld, key, db.key_type)
    k === nothing && return FFALSE
    v = get_dbt(ld, value, db.value_type)
    v === nothing && return FFALSE
    rval = db_status(
        ld, _bdb_kv(db, _DB_PUT, current_transaction(ld), k, v, UInt32(0)), handle
    )
    free_dbt(k, db.key_type)
    free_dbt(v, db.value_type)
    return rval ? FTRUE : FFALSE
end

# PORT: bdb4pl.c pl_bdb_del2
"`bdb_del(+DB, +Key)` (bdb4pl.c `pl_bdb_del2`)."
function pl_bdb_del2(
    ld::PL_local_data{T}, handle::term_t, key::term_t
)::foreign_t where {T}
    db = get_db(ld, handle)
    db === nothing && return FFALSE
    k = get_dbt(ld, key, db.key_type)
    k === nothing && return FFALSE
    rval = db_status(ld, _bdb_del(db, current_transaction(ld), k), handle)
    free_dbt(k, db.key_type)
    return rval ? FTRUE : FFALSE
end

# PORT: bdb4pl.c equal_dbt
"Whether two DBTs hold the same bytes (bdb4pl.c `equal_dbt`)."
function equal_dbt(a::DBT, b::DBT)::Bool
    return a.raw[].size == b.raw[].size && _bdb_bytes(a) == _bdb_bytes(b)
end

# PORT: bdb4pl.c pl_bdb_getall
# SYNC: 10.1.21 c4b1cf0: without duplicates the value is unified as the database's value type.
"`bdb_getall(+DB, +Key, -Values)`: fails where the key is absent (bdb4pl.c `pl_bdb_getall`)."
function pl_bdb_getall(
    ld::PL_local_data{T}, handle::term_t, key::term_t, value::term_t
)::foreign_t where {T}
    db = get_db(ld, handle)
    db === nothing && return FFALSE
    k = get_dbt(ld, key, db.key_type)
    k === nothing && return FFALSE
    v = _bdb_dbt()
    txn = current_transaction(ld)
    if (db.flags & DB_DUP) != 0                                     # must use a cursor
        tail = PL_copy_term_ref(ld, value)
        head = PL_new_term_ref(ld)
        rval, cursor = _bdb_cursor(db, txn)
        rval == 0 || return db_status(ld, rval, handle) ? FTRUE : FFALSE
        rval = _bdb_c_get(cursor, k, v, DB_SET)
        if rval == 0
            if !(
                PL_unify_list(ld, tail, head, tail) && unify_dbt(ld, head, db.value_type, v)
            )
                _bdb_c_close(cursor)
                return FFALSE
            end
            k2 = _bdb_dbt()
            while true
                rval = _bdb_c_get(cursor, k2, v, DB_NEXT)
                if rval == 0
                    if equal_dbt(k, k2)
                        ok =
                            PL_unify_list(ld, tail, head, tail) &&
                            unify_dbt(ld, head, db.value_type, v)
                        free_result_dbt(v)
                        ok && continue
                    end
                    free_result_dbt(v)
                end
                _bdb_c_close(cursor)
                free_dbt(k, db.key_type)
                if rval <= 0                                        # normal failure
                    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
                end
                return db_status(ld, rval, handle) ? FTRUE : FFALSE # error failure
            end
        elseif rval == DB_NOTFOUND
            free_dbt(k, db.key_type)
            return FFALSE
        end
        free_dbt(k, db.key_type)
        return db_status(ld, rval, handle) ? FTRUE : FFALSE
    end
    rval = _bdb_kv(db, _DB_GET, txn, k, v, UInt32(0))
    rval == 0 || return db_status(ld, rval, handle) ? FTRUE : FFALSE
    t = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, value)
    head = PL_new_term_ref(ld)
    free_dbt(k, db.key_type)
    if !unify_dbt(ld, t, db.value_type, v)
        free_result_dbt(v)
        return FFALSE
    end
    free_result_dbt(v)
    return if PL_unify_list(ld, tail, head, tail) && PL_unify(ld, head, t) &&
        PL_unify_nil(ld, tail)
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: C's `PL_retry_address(c)`: `c` gets a slot of `ctxs`, whose index is the address.
function _bdb_ctx_index(ld::PL_local_data{T}, c::dbget_ctx)::Int where {T}
    c.index == 0 || return c.index
    st = _query_gd(ld).bdb
    lock(st.lock)
    try
        i = findfirst(isnothing, st.ctxs)
        if i === nothing
            push!(st.ctxs, c)
            i = length(st.ctxs)
        else
            st.ctxs[i] = c
        end
        c.index = i
        return i
    finally
        unlock(st.lock)
    end
end

# ORIGINAL: C's `free(c)`: its slot is free again.
function _bdb_ctx_free(ld::PL_local_data{T}, c::dbget_ctx)::Nothing where {T}
    c.index == 0 && return nothing
    st = _query_gd(ld).bdb
    lock(st.lock)
    try
        st.ctxs[c.index] = nothing
        c.index = 0
    finally
        unlock(st.lock)
    end
    return nothing
end

# ORIGINAL: the context of a `FRG_REDO` or `FRG_CUTTED` call.
function _bdb_ctx(ld::PL_local_data{T}, h::control_t{T})::dbget_ctx where {T}
    st = _query_gd(ld).bdb
    lock(st.lock)
    try
        return st.ctxs[PL_foreign_context_address(h)]::dbget_ctx
    finally
        unlock(st.lock)
    end
end

# ORIGINAL: the label `out` of `pl_bdb_enum` and `pl_bdb_getdel`: close the cursor, free the context, report `rval`.
# DIVERGES: the cursor of a database that is closed by now is not touched (libdb freed it with the database); a cut (`report`
# false) has no `handle` to name in the error, so the code of `c_close` is dropped.
function _bdb_out(
    ld::PL_local_data{T}, handle::term_t, c::Union{Nothing, dbget_ctx}, fid::Int,
    rval::Cint, report::Bool
)::foreign_t where {T}
    if c !== nothing
        if c.db.db != C_NULL
            rc = _bdb_c_close(c.cursor)
            rval == 0 && (rval = rc)
        end
        _bdb_ctx_free(ld, c)
    end
    fid != 0 && PL_close_foreign_frame(ld, fid)
    report && db_status(ld, rval, handle)
    return FFALSE                                                   # also on rval = 0!
end

# ORIGINAL: the label `retry` of `pl_bdb_enum`.
function _bdb_enum_next(
    ld::PL_local_data{T}, handle::term_t, key::term_t, value::term_t, c::dbget_ctx, fid::Int
)::foreign_t where {T}
    db = c.db
    rval = Cint(0)
    while true
        rval = _bdb_c_get(c.cursor, c.k2, c.value, DB_NEXT)
        rval == 0 || break
        fid == 0 && (fid = PL_open_foreign_frame(ld))
        rc =
            unify_dbt(ld, key, db.key_type, c.k2) &&
            unify_dbt(ld, value, db.value_type, c.value)
        free_result_dbt(c.key)
        free_result_dbt(c.value)
        if rc
            PL_close_foreign_frame(ld, fid)
            return PL_retry_address(_bdb_ctx_index(ld, c))
        end
        PL_rewind_foreign_frame(ld, fid)
    end
    return _bdb_out(ld, handle, c, fid, rval, true)
end

# PORT: bdb4pl.c pl_bdb_enum
# DIVERGES: a redo after the database was closed raises `closed_bdb` (the cursor is gone with the database).
"`bdb_enum(+DB, -Key, -Value)` is nondet (bdb4pl.c `pl_bdb_enum`)."
function pl_bdb_enum(
    ld::PL_local_data{T}, handle::term_t, key::term_t, value::term_t, h::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(h)
    if ctl == FRG_FIRST_CALL
        db = get_db(ld, handle)
        db === nothing && return FFALSE
        rval, cursor = _bdb_cursor(db, current_transaction(ld))
        rval == 0 || return db_status(ld, rval, handle) ? FTRUE : FFALSE
        c = dbget_ctx(db, cursor, _bdb_dbt(), _bdb_dbt(), _bdb_dbt(), 0)
        rval = _bdb_c_get(c.cursor, c.key, c.value, DB_FIRST)
        rval == 0 || return _bdb_out(ld, handle, c, 0, rval, true)
        fid = PL_open_foreign_frame(ld)
        rc =
            unify_dbt(ld, key, db.key_type, c.key) &&
            unify_dbt(ld, value, db.value_type, c.value)
        free_result_dbt(c.key)
        free_result_dbt(c.value)
        if rc
            PL_close_foreign_frame(ld, fid)
            return PL_retry_address(_bdb_ctx_index(ld, c))
        end
        PL_rewind_foreign_frame(ld, fid)
        return _bdb_enum_next(ld, handle, key, value, c, fid)
    elseif ctl == FRG_REDO
        c = _bdb_ctx(ld, h)
        if c.db.db == C_NULL
            _bdb_out(ld, handle, c, 0, Cint(0), false)
            PL_permission_error(ld, "access", "closed_bdb", handle)
            return FFALSE
        end
        return _bdb_enum_next(ld, handle, key, value, c, 0)
    end
    _bdb_out(ld, 0, _bdb_ctx(ld, h), 0, Cint(0), false)              # FRG_CUTTED
    return FTRUE
end

# ORIGINAL: the macro `DO_DEL` of bdb4pl.c: the code of `c_del` where `del`, else 0.
function _bdb_do_del(c::dbget_ctx, del::Bool)::Cint
    del || return Cint(0)
    cursor = c.cursor
    return @ccall gc_safe = true $(_bdb_fn(cursor, _DBC_DEL))(
        cursor::Ptr{Cvoid}, 0::UInt32
    )::Cint
end

# ORIGINAL: `return db_status(rval, handle)` inside `DO_DEL`: the context is dropped, the cursor stays as in the C.
function _bdb_del_failed(
    ld::PL_local_data{T}, handle::term_t, c::dbget_ctx, fid::Int, rval::Cint
)::foreign_t where {T}
    _bdb_ctx_free(ld, c)
    ok = db_status(ld, rval, handle)
    fid != 0 && PL_close_foreign_frame(ld, fid)
    return ok ? FTRUE : FFALSE
end

# ORIGINAL: the label `retry` of `pl_bdb_getdel`.
function _bdb_getdel_next(
    ld::PL_local_data{T}, handle::term_t, value::term_t, c::dbget_ctx, fid::Int, del::Bool
)::foreign_t where {T}
    db = c.db
    rval = Cint(0)
    while true
        rval = _bdb_c_get(c.cursor, c.k2, c.value, DB_NEXT)
        (rval == 0 && equal_dbt(c.key, c.k2)) || break
        fid == 0 && (fid = PL_open_foreign_frame(ld))
        if unify_dbt(ld, value, db.value_type, c.value)
            rc = _bdb_do_del(c, del)
            rc == 0 || return _bdb_del_failed(ld, handle, c, fid, rc)
            PL_close_foreign_frame(ld, fid)
            return PL_retry_address(_bdb_ctx_index(ld, c))
        end
        PL_rewind_foreign_frame(ld, fid)
    end
    return _bdb_out(ld, handle, c, fid, rval, true)
end

# PORT: bdb4pl.c pl_bdb_getdel
# DIVERGES: a redo after the database was closed raises `closed_bdb`, as `pl_bdb_enum`.
"`bdb_get/3` and, with `del`, `bdb_del/3`: nondet on a database with duplicates (bdb4pl.c `pl_bdb_getdel`)."
function pl_bdb_getdel(
    ld::PL_local_data{T}, handle::term_t, key::term_t, value::term_t, h::control_t{T},
    del::Bool
)::foreign_t where {T}
    ctl = PL_foreign_control(h)
    if ctl == FRG_FIRST_CALL
        db = get_db(ld, handle)
        db === nothing && return FFALSE
        txn = current_transaction(ld)
        if (db.flags & DB_DUP) != 0                                 # DB with duplicates
            rval, cursor = _bdb_cursor(db, txn)
            rval == 0 || return db_status(ld, rval, handle) ? FTRUE : FFALSE
            k = get_dbt(ld, key, db.key_type)
            k === nothing && return FFALSE
            c = dbget_ctx(db, cursor, k, _bdb_dbt(), _bdb_dbt(), 0)
            rval = _bdb_c_get(c.cursor, c.key, c.value, DB_SET)
            rval == 0 || return _bdb_out(ld, handle, c, 0, rval, true)
            fid = PL_open_foreign_frame(ld)
            rc = unify_dbt(ld, value, db.value_type, c.value)
            free_result_dbt(c.value)
            if rc
                r = _bdb_do_del(c, del)
                r == 0 || return _bdb_del_failed(ld, handle, c, fid, r)
                PL_close_foreign_frame(ld, fid)
                return PL_retry_address(_bdb_ctx_index(ld, c))
            end
            PL_rewind_foreign_frame(ld, fid)
            return _bdb_getdel_next(ld, handle, value, c, fid, del)
        end
        k = get_dbt(ld, key, db.key_type)                           # unique DB
        k === nothing && return FFALSE
        v = _bdb_dbt()
        if (db.env.flags & DB_THREAD) != 0
            v.raw[] = BdbDBT(C_NULL, 0, 0, 0, 0, C_NULL, DB_DBT_MALLOC, 0)
        end
        rval = _bdb_kv(db, _DB_GET, txn, k, v, UInt32(0))
        if rval == 0
            rc = unify_dbt(ld, value, db.value_type, v)
            free_result_dbt(v)
            rc && del && (rc = db_status(ld, _bdb_del(db, txn, k), handle))
        else
            rc = db_status(ld, rval, handle)
        end
        free_dbt(k, db.key_type)
        return rc ? FTRUE : FFALSE
    elseif ctl == FRG_REDO
        c = _bdb_ctx(ld, h)
        if c.db.db == C_NULL
            _bdb_out(ld, handle, c, 0, Cint(0), false)
            PL_permission_error(ld, "access", "closed_bdb", handle)
            return FFALSE
        end
        return _bdb_getdel_next(ld, handle, value, c, 0, del)
    end
    _bdb_out(ld, 0, _bdb_ctx(ld, h), 0, Cint(0), false)              # FRG_CUTTED
    return FTRUE
end

# PORT: bdb4pl.c pl_bdb_get
"`bdb_get(+DB, +Key, -Value)` (bdb4pl.c `pl_bdb_get`)."
pl_bdb_get(
    ld::PL_local_data{T}, handle::term_t, key::term_t, value::term_t, h::control_t{T}
) where {T} = pl_bdb_getdel(ld, handle, key, value, h, false)

# PORT: bdb4pl.c pl_bdb_del3
"`bdb_del(+DB, +Key, ?Value)` (bdb4pl.c `pl_bdb_del3`)."
pl_bdb_del3(
    ld::PL_local_data{T}, handle::term_t, key::term_t, value::term_t, h::control_t{T}
) where {T} = pl_bdb_getdel(ld, handle, key, value, h, true)

#                    ******************************
#                    *    DATABASE ENVIRONMENTS   *
#                    ******************************

# PORT: bdb4pl.c bdb_close_env
# DIVERGES: the handles of the databases of the environment are forgotten (`_bdb_drop_dbs`).
"Close the environment if open; with `silent` a failure is printed, else raised (bdb4pl.c `bdb_close_env`)."
function bdb_close_env(ld::PL_local_data{T}, db_env::dbenvh, silent::Bool)::Bool where {T}
    rc = true
    env = db_env.env
    if env != C_NULL
        rval = @ccall gc_safe = true $(_bdb_fn(env, _ENV_CLOSE))(
            env::Ptr{Cvoid}, 0::UInt32
        )::Cint
        if silent                                                   # do not throw exceptions
            rval == 0 || Sdprintf(
                Serror(ld)::IOSTREAM, "DB: ENV close failed: %s\n",
                _bdb_strerror(Cint(rc))                              # rc, as the C, not rval
            )
            rc = rval == 0
        else
            rc = db_status_env(ld, rval, db_env)
        end
        _bdb_drop_dbs(_query_gd(ld).bdb, db_env, env)
        db_env.env = C_NULL
        db_env.flags = UInt32(0)
        db_env.thread = 0
        db_env.home = nothing
    end
    return rc
end

# PORT: bdb4pl.c pl_bdb_error
"The `errcall` of libdb (bdb4pl.c `pl_bdb_error`)."
function pl_bdb_error(dbenv::Ptr{Cvoid}, prefix::Ptr{UInt8}, msg::Ptr{UInt8})::Cvoid
    Core.println(Core.stderr, unsafe_string(prefix), unsafe_string(msg))
    return nothing
end

# PORT: bdb4pl.c dbenv_flags
const dbenv_flags = (
    ("init_lock", DB_INIT_LOCK, UInt32(0)),
    ("init_log", DB_INIT_LOG, UInt32(0)),
    ("init_mpool", DB_INIT_MPOOL, UInt32(0)),
    ("init_rep", DB_INIT_REP, DB_INIT_TXN | DB_INIT_LOCK),
    ("init_txn", DB_INIT_TXN, DB_INIT_LOG),
    ("recover", DB_RECOVER, DB_CREATE | DB_INIT_TXN),
    ("recover_fatal", DB_RECOVER_FATAL, DB_CREATE | DB_INIT_TXN),
    ("use_environ", DB_USE_ENVIRON, UInt32(0)),
    ("use_environ_root", DB_USE_ENVIRON_ROOT, UInt32(0)),
    ("create", DB_CREATE, UInt32(0)),
    ("lockdown", DB_LOCKDOWN, UInt32(0)),
    ("failchk", DB_FAILCHK, UInt32(0)),
    ("private", DB_PRIVATE, UInt32(0)),
    ("register", DB_REGISTER, UInt32(0)),
    ("system_mem", DB_SYSTEM_MEM, UInt32(0)),
    ("thread", DB_THREAD, UInt32(0))
)

# PORT: bdb4pl.c lookup_flag as bdb_lookup_flag
# DIVERGES: `arg` 0 is no argument (the C's `term_t` 0); the table's atoms are made at each look-up.
"The flag(s) of option `name` in `table`: `BDB_F_UNPROCESSED` if unknown, `BDB_F_ERROR` after an error (bdb4pl.c `lookup_flag`)."
function bdb_lookup_flag(
    ld::PL_local_data{T}, table::Tuple{Vararg{Tuple{String, UInt32, UInt32}}}, name::T,
    arg::term_t
)::UInt32 where {T}
    for (fname, flag, flags) in table
        if _sym_is(name, Symbol(fname))
            if arg != 0
                v = PL_get_bool_ex(ld, arg)
                v === nothing && return BDB_F_ERROR
                return v ? (flag | flags) : UInt32(0)
            end
            return flag
        end
    end
    return BDB_F_UNPROCESSED
end

# ORIGINAL: the label `db_error` of `bdb_init`.
function _bdb_init_db_error(
    ld::PL_local_data{T}, rval::Cint, env::dbenvh
)::foreign_t where {T}
    db_status_env(ld, rval, env)
    bdb_close_env(ld, env, true)
    return FFALSE
end

# ORIGINAL: the label `pl_error` of `bdb_init`.
function _bdb_init_pl_error(ld::PL_local_data{T}, env::dbenvh)::foreign_t where {T}
    bdb_close_env(ld, env, true)
    return FFALSE
end

# ORIGINAL: the `config` branch of `bdb_init`; false is the C's `goto pl_error`.
function _bdb_init_config(ld::PL_local_data{T}, a::term_t)::Bool where {T}
    h = PL_new_term_ref(ld)
    a2 = PL_new_term_ref(ld)
    while PL_get_list(ld, a, h, a)
        na = PL_get_name_arity(ld, h)
        if na === nothing || na[2] != 1
            PL_domain_error(ld, "db_config", h)
            return false
        end
        PL_get_arg(ld, 1, h, a2)
        v = PL_get_chars(ld, a2, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))
        v === nothing && return false
    end
    return PL_get_nil_ex(ld, a)
end

# PORT: bdb4pl.c bdb_init
# DIVERGES: `newenv` 0 is `bdb_init/1` (the default environment); no RPC server options (libdb 5.3 has none, the C
# compiles them out); `config/1` needs no memory; without `home/1` the environment has no home.
"Create and open an environment from `option_list` (bdb4pl.c `bdb_init`)."
function bdb_init(
    ld::PL_local_data{T}, newenv::term_t, option_list::term_t
)::foreign_t where {T}
    _bdb_library(ld, "bdb_init (bdb4pl.c bdb_init)")
    options = PL_copy_term_ref(ld, option_list)
    flags = UInt32(0)
    head = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    home = nothing

    env = if newenv != 0
        dbenvh(C_NULL, word(0), 0, UInt32(0), 0, nothing)
    else
        _query_gd(ld).bdb.default_env
    end

    if env.env != C_NULL
        e = PL_new_term_ref(ld)
        unify_dbenv(ld, e, env) &&
            PL_permission_error(ld, "initialize", "environment", e)
        return FFALSE
    end

    ref = Ref{Ptr{Cvoid}}(C_NULL)
    rval = @ccall _BDB_LIB.db_env_create(
        ref::Ref{Ptr{Cvoid}}, UInt32(0)::UInt32
    )::Cint
    env.env = ref[]
    rval == 0 || return _bdb_init_db_error(ld, rval, env)

    dbenv = env.env
    ccall(
        _bdb_fn(dbenv, _ENV_SET_ERRPFX), Cvoid, (Ptr{Cvoid}, Ptr{UInt8}), dbenv,
        pointer(_BDB_ERRPFX)                        # libdb keeps the pointer; the constant is never moved
    )
    errcall = @cfunction(pl_bdb_error, Cvoid, (Ptr{Cvoid}, Ptr{UInt8}, Ptr{UInt8}))
    ccall(
        _bdb_fn(dbenv, _ENV_SET_ERRCALL), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}), dbenv, errcall
    )

    flags |= DB_INIT_MPOOL                                          # always needed?

    while PL_get_list(ld, options, head, options)
        na = PL_get_name_arity(ld, head)
        if na === nothing
            PL_type_error(ld, "option", head)
            return _bdb_init_pl_error(ld, env)
        end
        name, arity = na
        if arity != 1
            PL_type_error(ld, "db_option", head)
            return _bdb_init_pl_error(ld, env)
        end
        PL_get_arg(ld, 1, head, a)
        if _sym_is(name, :mp_mmapsize)
            v = PL_get_size_ex(ld, a)
            v === nothing && return FFALSE
            ccall(
                _bdb_fn(dbenv, _ENV_SET_MP_MMAPSIZE), Cint, (Ptr{Cvoid}, Csize_t), dbenv,
                v % Csize_t
            )
            flags |= DB_INIT_MPOOL
        elseif _sym_is(name, :mp_size)
            v = PL_get_size_ex(ld, a)
            v === nothing && return FFALSE
            ccall(
                _bdb_fn(dbenv, _ENV_SET_CACHESIZE), Cint,
                (Ptr{Cvoid}, UInt32, UInt32, Cint), dbenv, 0, v % UInt32, 0   # safe cast
            )
            flags |= DB_INIT_MPOOL
        elseif _sym_is(name, :thread_count)
            v = PL_get_size_ex(ld, a)
            v === nothing && return FFALSE
            ccall(
                _bdb_fn(dbenv, _ENV_SET_THREAD_COUNT), Cint, (Ptr{Cvoid}, UInt32), dbenv,
                v % UInt32                                                    # safe cast
            )
        elseif _sym_is(name, :home)                             # db_home
            home = PL_get_file_name(
                ld, a, Int(PL_FILE_OSPATH | PL_FILE_EXIST | PL_FILE_ABSOLUTE)
            )
            home === nothing && return _bdb_init_pl_error(ld, env)
        elseif _sym_is(name, :config)                           # db_config
            _bdb_init_config(ld, a) || return _bdb_init_pl_error(ld, env)
        else
            fv = bdb_lookup_flag(ld, dbenv_flags, name, a)
            fv == BDB_F_ERROR && return _bdb_init_pl_error(ld, env)
            if fv == BDB_F_UNPROCESSED
                PL_domain_error(ld, "db_option", head)
                return _bdb_init_pl_error(ld, env)
            end
            flags |= fv
        end
    end

    PL_get_nil_ex(ld, options) || return _bdb_init_pl_error(ld, env)

    chome = home === nothing ? UInt8[] : push!(Vector{UInt8}(codeunits(home)), 0x00)
    phome = home === nothing ? Ptr{UInt8}(C_NULL) : pointer(chome)
    rval = GC.@preserve chome @ccall gc_safe = true $(_bdb_fn(dbenv, _ENV_OPEN))(
        dbenv::Ptr{Cvoid}, phome::Ptr{UInt8}, flags::UInt32, 0o666::Cint
    )::Cint
    rval == 0 || return _bdb_init_db_error(ld, rval, env)
    newenv != 0 && !unify_dbenv(ld, newenv, env) && return _bdb_init_pl_error(ld, env)

    env.flags = flags
    env.home = home === nothing ? nothing : String(home)
    (flags & DB_THREAD) == 0 && (env.thread = PL_thread_self(ld))
    return FTRUE
end

# PORT: bdb4pl.c pl_bdb_init1
"`bdb_init(+Options)` (bdb4pl.c `pl_bdb_init1`)."
pl_bdb_init1(ld::PL_local_data{T}, option_list::term_t) where {T} =
    bdb_init(ld, 0, option_list)

# PORT: bdb4pl.c pl_bdb_init2
"`bdb_init(-Environment, +Options)` (bdb4pl.c `pl_bdb_init2`)."
pl_bdb_init2(ld::PL_local_data{T}, env::term_t, option_list::term_t) where {T} =
    bdb_init(ld, env, option_list)

# PORT: bdb4pl.c pl_bdb_close_environment
"`bdb_close_environment(+Environment)` (bdb4pl.c `pl_bdb_close_environment`)."
function pl_bdb_close_environment(
    ld::PL_local_data{T}, handle::term_t
)::foreign_t where {T}
    db_env = get_dbenv(ld, handle)
    db_env === nothing && return FFALSE
    return bdb_close_env(ld, db_env, false) ? FTRUE : FFALSE
end

# PORT: bdb4pl.c pl_bdb_is_open_env
"`bdb_is_open_env(@Term)` (bdb4pl.c `pl_bdb_is_open_env`)."
function pl_bdb_is_open_env(ld::PL_local_data{T}, t::term_t)::foreign_t where {T}
    r = PL_get_blob(ld, t)
    if r !== nothing && r[3] === dbenv_blob
        p = _query_gd(ld).bdb.envs[_bdb_number(r[1])]
        return p !== nothing && p.symbol != 0 ? FTRUE : FFALSE
    end
    a = PL_get_atom(ld, t)
    a !== nothing && _sym_is(a, :default) && return FTRUE
    PL_type_error(ld, "bdb_env", t)
    return FFALSE
end

# PORT: bdb4pl.c pl_bdb_env_property
"`bdb_env_property(+Environment, ?Property)` (bdb4pl.c `pl_bdb_env_property`)."
function pl_bdb_env_property(
    ld::PL_local_data{T}, t::term_t, prop::term_t
)::foreign_t where {T}
    env = get_dbenv(ld, t)
    env === nothing && return FFALSE
    na = PL_get_name_arity(ld, prop)
    if na !== nothing && na[2] == 1
        name = na[1]
        a = PL_new_term_ref(ld)
        PL_get_arg(ld, 1, prop, a)
        home = env.home
        if _sym_is(name, :home) && home !== nothing
            return PL_unify_atom_chars(ld, a, codeunits(home)) ? FTRUE : FFALSE
        end
        flag = bdb_lookup_flag(ld, dbenv_flags, name, term_t(0))
        flag != BDB_F_UNPROCESSED &&
            return PL_unify_bool(ld, a, (env.flags & flag) != 0) ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: bdb4pl.c pl_bdb_version
# (DB_VERSION_MAJOR, _MINOR, _PATCH of db.h 5.3.28, the header the offsets above are read from)
"`bdb_version(-Version)` (bdb4pl.c `pl_bdb_version`)."
pl_bdb_version(ld::PL_local_data{T}, v::term_t) where {T} =
    PL_unify_integer(ld, v, 5 * 10000 + 3 * 100 + 28) ? FTRUE : FFALSE

#                    ******************************
#                    *           REGISTER         *
#                    ******************************

# ORIGINAL: the argument vector of each `PL_register_foreign` row of `install_bdb4pl`, over the functions above.

"`bdb_open/4` (bdb4pl.c)."
function pl_bdb_open4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_open(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
end

"`bdb_close/1` (bdb4pl.c)."
function pl_bdb_close1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_close(ld, PL__t0)
end

"`bdb_is_open/1` (bdb4pl.c)."
function pl_bdb_is_open1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_is_open(ld, PL__t0)
end

"`bdb_put/3` (bdb4pl.c)."
function pl_bdb_put3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_put(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
end

"`bdb_del/2` (bdb4pl.c)."
function pl_bdb_del2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_del2(ld, PL__t0, PL__t0 + 1)
end

"`bdb_del/3` (bdb4pl.c)."
function pl_bdb_del3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_del3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx)
end

"`bdb_getall/3` (bdb4pl.c)."
function pl_bdb_getall3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_getall(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
end

"`bdb_get/3` (bdb4pl.c)."
function pl_bdb_get3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_get(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx)
end

"`bdb_enum/3` (bdb4pl.c)."
function pl_bdb_enum3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_enum(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx)
end

"`bdb_init/1` (bdb4pl.c)."
function pl_bdb_init1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_init1(ld, PL__t0)
end

"`bdb_init/2` (bdb4pl.c)."
function pl_bdb_init2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_init2(ld, PL__t0, PL__t0 + 1)
end

"`bdb_close_environment/1` (bdb4pl.c)."
function pl_bdb_close_environment1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_close_environment(ld, PL__t0)
end

"`bdb_is_open_env/1` (bdb4pl.c)."
function pl_bdb_is_open_env1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_is_open_env(ld, PL__t0)
end

"`bdb_env_property/2` (bdb4pl.c)."
function pl_bdb_env_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_env_property(ld, PL__t0, PL__t0 + 1)
end

"`bdb_transaction/1` (bdb4pl.c)."
function pl_bdb_transaction1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_transaction1(ld, PL__t0)
end

"`bdb_transaction/2` (bdb4pl.c)."
function pl_bdb_transaction2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_transaction2(ld, PL__t0, PL__t0 + 1)
end

"`bdb_version/1` (bdb4pl.c)."
function pl_bdb_version1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_bdb_version(ld, PL__t0)
end

# PORT: bdb4pl.c install_bdb4pl as bdb4pl_extension
# (PL_register_foreign of each predicate, flags as the C's)
"bdb4pl.c's registration table."
const bdb4pl_extension = (
    PL_extension("bdb_open", 4, pl_bdb_open4_va, PL_FA_VARARGS),
    PL_extension("bdb_close", 1, pl_bdb_close1_va, PL_FA_VARARGS),
    PL_extension("bdb_is_open", 1, pl_bdb_is_open1_va, PL_FA_VARARGS),
    PL_extension("bdb_put", 3, pl_bdb_put3_va, PL_FA_VARARGS),
    PL_extension("bdb_del", 2, pl_bdb_del2_va, PL_FA_VARARGS),
    PL_extension("bdb_del", 3, pl_bdb_del3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("bdb_getall", 3, pl_bdb_getall3_va, PL_FA_VARARGS),
    PL_extension("bdb_get", 3, pl_bdb_get3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("bdb_enum", 3, pl_bdb_enum3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("bdb_init", 1, pl_bdb_init1_va, PL_FA_VARARGS),
    PL_extension("bdb_init", 2, pl_bdb_init2_va, PL_FA_VARARGS),
    PL_extension("bdb_close_environment", 1, pl_bdb_close_environment1_va, PL_FA_VARARGS),
    PL_extension("bdb_is_open_env", 1, pl_bdb_is_open_env1_va, PL_FA_VARARGS),
    PL_extension("bdb_env_property", 2, pl_bdb_env_property2_va, PL_FA_VARARGS),
    PL_extension("bdb_transaction", 1, pl_bdb_transaction1_va, PL_FA_VARARGS),
    PL_extension("bdb_transaction", 2, pl_bdb_transaction2_va, PL_FA_VARARGS),
    PL_extension("bdb_version", 1, pl_bdb_version1_va, PL_FA_VARARGS)
)

# PORT: bdb4pl.c install_bdb4pl
# SYNC: 10.1.21 840fcff: DB_VERSION_MAJOR is 5 here, whose license is Sleepycat's.
# DIVERGES: binds each predicate into `m` at `_EXT_BDB4PL_FIRST + k` (src/pl-ext.jl); the thread key of the transaction
# stacks is the hook that drops a stack.
"Register the predicates of bdb4pl.c in the module `m` (bdb4pl.c `install_bdb4pl`)."
function install_bdb4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    PL_license(gd, ld, "sleepycat", "BerkeleyDB (libdb, used by library(bdb))")
    for (k, e) in enumerate(bdb4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_BDB4PL_FIRST + k, e.flags
        )
    end
    PL_thread_at_exit(gd, ld, free_transaction_stack, nothing, true)   # pthread_key_create(&transaction_key, ...)
    gd.bdb.default_env.symbol = _atom_word!(ld, mk_sym(T, :default))  # ATOM_default
    return nothing
end

# PORT: bdb4pl.c uninstall as uninstall_bdb4pl
# DIVERGES: the database and the engine are arguments; there is no thread key to delete: the hook of `install_bdb4pl`
# stays and finds no stack.
"Close the default environment (bdb4pl.c)."
function uninstall_bdb4pl(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    bdb_close_env(ld, gd.bdb.default_env, true)
    return nothing
end
