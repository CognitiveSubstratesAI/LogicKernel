# UPSTREAM: swipl-devel packages/odbc/odbc.c @ 86c46b486439
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2025, University of Amsterdam,
#            VU University Amsterdam, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/odbc C port (Phase 1)
#
# S13ODBC1: the first part of the foreign library odbc4pl (library(odbc)): types, constants, error reporting,
# NULL values, findall/2 programs, connections and pl_odbc_connect. Statement execution is in odbc_exec.jl and
# odbc_data.jl, the registrations in odbc_install.jl.
#
# libodbc is looked up when first needed (`odbc_symbol`), not linked: where it is missing every call raises
# `error(shared_object(open, Message), _)`, the error of a failed load of the foreign library (pl-load.c).
#
# The values of the sql.h and sqlext.h names below are written from the ODBC interface as unixODBC declares it on
# a 64-bit Linux: no ODBC header is installed where this was written, so they are not checked against one.
#
# The differences from upstream, cited by number below:
# (1) the engine is an argument of everything that makes terms or raises errors.
# (2) the C statics (henv, the connections, the statistics, the debug level, the mutexes) are the fields of an
#     `odbc_state`, which is an argument; the atoms and functors are made where they are used.
# (3) an atom that is 0 or a pointer that is NULL is `nothing`.
# (4) the `<Pointer>` of `$odbc_connection/1` is a number that the state maps to the connection.
# (5) only the arms of a system with the Unix defaults exist (no Windows code page, no big-endian SQLWCHAR).
# (6) memory is Julia's: `odbc_realloc` is the resizing of a vector.
# (7) a call of the driver is `gc_safe`: a query may take long, and the other threads must not wait for it at a collection.
# NOT PORTED: `timegm`, the C's stand-in for a system without it (`EMULATE_TIMEGM`), called under `USE_UTC` only, which nothing
# defines.

# No upstream twin: the types of sqltypes.h on a 64-bit unixODBC.
const SQLHANDLE = Ptr{Cvoid}
const SQLSMALLINT = Int16
const SQLUSMALLINT = UInt16
const SQLINTEGER = Int32
const SQLUINTEGER = UInt32
const SQLLEN = Int64
const SQLULEN = UInt64
const SQLRETURN = Int16
const SQLCHAR = UInt8
const SQLWCHAR = UInt16

# ORIGINAL: the values of sql.h, sqlext.h and sqlucode.h that the ported part uses.
# The compiler compared these and those of the other odbc*.jl files, the sizes and offsets of the types and structures with
# unixODBC 2.3.12's headers (github.com/lurcher/unixODBC, tag 2.3.12 = c335dbf3fa25): all agree; the argument types of the
# driver calls were read beside its prototypes (S13THIN16). `SQL_PL_*` and the two `MARS` numbers are odbc.c's own.
const SQL_SUCCESS = SQLRETURN(0)
const SQL_SUCCESS_WITH_INFO = SQLRETURN(1)
const SQL_NO_DATA_FOUND = SQLRETURN(100)
const SQL_ERROR = SQLRETURN(-1)
const SQL_INVALID_HANDLE = SQLRETURN(-2)
const SQL_NTS = SQLSMALLINT(-3)
const SQL_MAX_MESSAGE_LENGTH = 512
const SQL_OV_ODBC2 = 2
const SQL_OV_ODBC3 = 3
const SQL_ATTR_ODBC_VERSION = SQLINTEGER(200)
const SQL_ATTR_CP_MATCH = SQLINTEGER(202)
const SQL_CP_STRICT_MATCH = 0
const SQL_CP_RELAXED_MATCH = 1
const SQL_IS_UINTEGER = SQLINTEGER(-5)
const SQL_IS_INTEGER = SQLINTEGER(-6)
const SQL_DRIVER_NOPROMPT = SQLUSMALLINT(0)
const SQL_ACCESS_MODE = SQLUSMALLINT(101)
const SQL_AUTOCOMMIT = SQLUSMALLINT(102)
const SQL_CURSOR_TYPE = SQLUSMALLINT(6)
const SQL_AUTOCOMMIT_OFF = SQLULEN(0)
const SQL_AUTOCOMMIT_ON = SQLULEN(1)
const SQL_MODE_READ_WRITE = SQLULEN(0)
const SQL_MODE_READ_ONLY = SQLULEN(1)
const SQL_CURSOR_FORWARD_ONLY = SQLULEN(0)
const SQL_CURSOR_KEYSET_DRIVEN = SQLULEN(1)
const SQL_CURSOR_DYNAMIC = SQLULEN(2)
const SQL_CURSOR_STATIC = SQLULEN(3)

# PORT: odbc.c SQL_COPT_SS_MARS_ENABLED
const SQL_COPT_SS_MARS_ENABLED = SQLINTEGER(1224)
# PORT: odbc.c SQL_MARS_ENABLED_YES
const SQL_MARS_ENABLED_YES = 1
# PORT: odbc.c ENC_SQLWCHAR
const ENC_SQLWCHAR = ENC_UTF16LE
# PORT: odbc.c DEFAULT_ENCODING
const DEFAULT_ENCODING = ENC_UTF8
# PORT: odbc.c MAX_NOGETDATA
const MAX_NOGETDATA = 1024
# PORT: odbc.c NameBufferLength
const NameBufferLength = 256
# PORT: odbc.c CVNERR
const CVNERR = -1

# PORT: odbc.c SQL_PL_DEFAULT
const SQL_PL_DEFAULT = 0
# PORT: odbc.c SQL_PL_ATOM
const SQL_PL_ATOM = 1
# PORT: odbc.c SQL_PL_CODES
const SQL_PL_CODES = 2
# PORT: odbc.c SQL_PL_STRING
const SQL_PL_STRING = 3
# PORT: odbc.c SQL_PL_INTEGER
const SQL_PL_INTEGER = 4
# PORT: odbc.c SQL_PL_FLOAT
const SQL_PL_FLOAT = 5
# PORT: odbc.c SQL_PL_TIME
const SQL_PL_TIME = 6
# PORT: odbc.c SQL_PL_DATE
const SQL_PL_DATE = 7
# PORT: odbc.c SQL_PL_TIMESTAMP
const SQL_PL_TIMESTAMP = 8
# PORT: odbc.c PARAM_BUFSIZE
const PARAM_BUFSIZE = sizeof(Float64)

# PORT: odbc.c CON_MAGIC
const CON_MAGIC = 0x7c42b620
# PORT: odbc.c CTX_MAGIC
const CTX_MAGIC = 0x7c42b621
# PORT: odbc.c CTX_FREEMAGIC
const CTX_FREEMAGIC = 0x7c42b622

# PORT: odbc.c CTX_PERSISTENT
const CTX_PERSISTENT = UInt32(0x0001)      # persistent statement handle
# PORT: odbc.c CTX_BOUND
const CTX_BOUND = UInt32(0x0002)           # result-columns are bound
# PORT: odbc.c CTX_SQLMALLOCED
const CTX_SQLMALLOCED = UInt32(0x0004)     # sqltext is malloced
# PORT: odbc.c CTX_INUSE
const CTX_INUSE = UInt32(0x0008)           # statement is running
# PORT: odbc.c CTX_OWNNULL
const CTX_OWNNULL = UInt32(0x0010)         # null-definition is not shared
# PORT: odbc.c CTX_SOURCE
const CTX_SOURCE = UInt32(0x0020)          # include source of results
# PORT: odbc.c CTX_SILENT
const CTX_SILENT = UInt32(0x0040)          # don't produce messages
# PORT: odbc.c CTX_PREFETCHED
const CTX_PREFETCHED = UInt32(0x0080)      # we have a prefetched value
# PORT: odbc.c CTX_COLUMNS
const CTX_COLUMNS = UInt32(0x0100)         # this is an SQLColumns() statement
# PORT: odbc.c CTX_TABLES
const CTX_TABLES = UInt32(0x0200)          # this is an SQLTables() statement
# PORT: odbc.c CTX_GOT_QLEN
const CTX_GOT_QLEN = UInt32(0x0400)        # got SQL_MAX_QUALIFIER_NAME_LEN
# PORT: odbc.c CTX_NOAUTO
const CTX_NOAUTO = UInt32(0x0800)          # fetch by hand
# PORT: odbc.c CTX_PRIMARYKEY
const CTX_PRIMARYKEY = UInt32(0x1000)      # this is an SQLPrimaryKeys() statement
# PORT: odbc.c CTX_FOREIGNKEY
const CTX_FOREIGNKEY = UInt32(0x2000)      # this is an SQLForeignKeys() statement
# PORT: odbc.c CTX_EXECUTING
const CTX_EXECUTING = UInt32(0x4000)       # context is used in SQLExecute

# PORT: odbc.c NULL_VAR
const NULL_VAR = 0                          # represent as variable
# PORT: odbc.c NULL_ATOM
const NULL_ATOM = 1                         # some atom
# PORT: odbc.c NULL_FUNCTOR
const NULL_FUNCTOR = 2                      # e.g. null(_)
# PORT: odbc.c NULL_RECORD
const NULL_RECORD = 3                       # an arbitrary term

# PORT: odbc.c parameter as odbc_parameter
# DIVERGES: (3). `length_ind` and `buf` are objects of their own, whose addresses stay put while the parameter lives
# (the C binds `&length_ind` and `buf` into the driver).
"A bound parameter or result column of a statement."
mutable struct odbc_parameter{T}
    cTypeID::SQLSMALLINT                    # C type of value
    plTypeID::SQLSMALLINT                   # Prolog type of value
    sqlTypeID::SQLSMALLINT                  # Sql type of value
    scale::SQLSMALLINT
    ptr_value::Ptr{Cvoid}                   # ptr to value
    length_ind::Base.RefValue{SQLLEN}       # length/indicator of value
    len_value::SQLLEN                       # length of value (as parameter)
    put_data::term_t                        # data to put there
    source_table::Union{Nothing, T}         # origin of the data: table name
    source_column::Union{Nothing, T}        # column name
    buf::Vector{UInt8}                      # small buffer for simple columns
end

# PORT: odbc.c nulldef as odbc_nulldef
# DIVERGES: (3); the C's union is three fields, of which `nulltype` says which holds the value.
"Prolog's representation of an SQL NULL."
mutable struct odbc_nulldef{T}
    nulltype::Int                           # NULL_VAR ... NULL_RECORD
    atom::Union{Nothing, T}                 # NULL_ATOM
    functor::word                           # NULL_FUNCTOR
    record::Union{Nothing, record{T}}       # NULL_RECORD
    references::Int                         # reference count
end

# PORT: odbc.c findall as odbc_findall
# DIVERGES: a code that is an atom or a string in the C (its handle, its `char *`) is a 1-based index into `atoms`,
# `strings` or `wstrings`.
"The compiled program of the `findall/2` statement option."
mutable struct odbc_findall{T}
    references::Int                         # reference count
    flags::UInt32                           # misc flags
    codes::Vector{UInt64}                   # executable code
    atoms::Vector{T}
    strings::Vector{Vector{UInt8}}
    wstrings::Vector{Vector{UInt32}}
end

# PORT: odbc.c compile_info as odbc_compile_info
# DIVERGES: the program is a vector that grows (the C's `buf` has MAXCODES cells and `size` counts them); atoms and
# strings are kept beside it, as in `odbc_findall`.
"What `compile_findall` collects while it compiles the template."
mutable struct odbc_compile_info{T}
    row::term_t                             # the row
    tmp::term_t                             # scratch term
    columns::Int                            # arity of row-term
    flags::UInt32                           # CTX_PERSISTENT
    buf::Vector{UInt64}                     # codes
    atoms::Vector{T}
    strings::Vector{Vector{UInt8}}
    wstrings::Vector{Vector{UInt32}}
end

# PORT: odbc.c connection as odbc_connection
# DIVERGES: (3); `id` is the number of (4).
"An ODBC connection."
mutable struct odbc_connection{T}
    magic::UInt32                           # magic code
    alias::Union{Nothing, T}                # alias name of the connection
    dsn::Union{Nothing, T}                  # DSN name of the connection
    hdbc::SQLHANDLE                         # ODBC handle
    null::Union{Nothing, odbc_nulldef{T}}   # Prolog null value
    flags::UInt32                           # general flags
    max_qualifier_length::Int               # SQL_MAX_QUALIFIER_NAME_LEN
    max_nogetdata::SQLULEN                  # handle as long field if larger
    encoding::IOENC                         # character encoding to use
    rep_flag::Int                           # REP_* for encoding
    next::Union{Nothing, odbc_connection{T}}    # next in chain
    id::Int
end

# PORT: odbc.c context as odbc_context
# DIVERGES: (3); the C's union `sqltext` is the two fields `sqltext_w` and `sqltext_a`; `params` and `result` are
# vectors.
"A statement and the descriptions of its parameters and result row."
mutable struct odbc_context{T}
    magic::UInt32                           # magic code
    connection::odbc_connection{T}          # connection used
    henv::SQLHANDLE                         # ODBC environment
    hstmt::SQLHANDLE                        # ODBC statement handle
    rc::SQLRETURN                           # status of last operation
    params::Vector{odbc_parameter{T}}       # input parameters
    result::Vector{odbc_parameter{T}}       # outputs (row descriptions)
    NumCols::SQLSMALLINT                    # # columns
    NumParams::SQLSMALLINT                  # # parameters
    db_row::word                            # functor for row
    sqllen::SQLINTEGER                      # length of statement (in characters)
    sqltext_w::Vector{SQLWCHAR}             # statement text as unicode
    sqltext_a::Vector{UInt8}                # statement text as multibyte
    char_width::Int                         # sizeof a character
    flags::UInt32                           # general flags
    null::Union{Nothing, odbc_nulldef{T}}   # Prolog null value
    findall::Union{Nothing, odbc_findall{T}}    # compiled code to create result
    max_nogetdata::SQLULEN                  # handle as long field if larger
    clones::Union{Nothing, odbc_context{T}}     # chain of clones
    id::Int                                 # number in `$odbc_statement` (4); 0: none yet
end

# PORT: odbc.c statistics as odbc_statistics
"How many statements were created and destroyed."
mutable struct odbc_statistics
    statements_created::Int
    statements_freed::Int
end

# ORIGINAL: the C's statics and the handle the dynamic linker would hold for libodbc; (2).
"What the C file keeps in static variables."
mutable struct odbc_state{T} <: AbstractSfilter
    libodbc::Ptr{Cvoid}                     # dlopen handle, C_NULL until looked up
    henv::SQLHANDLE                         # environment handle (ODBC)
    connections::Union{Nothing, odbc_connection{T}}
    by_id::Dict{Int, odbc_connection{T}}    # (4)
    statements::Dict{Int, odbc_context{T}}  # (4)
    last_statement_id::Int
    last_id::Int
    statistics::odbc_statistics
    odbc_debuglevel::Int
    mutex::ReentrantLock                    # LOCK()
    context_mutex::ReentrantLock            # LOCK_CONTEXTS()
    executing_contexts::Vector{Union{Nothing, odbc_context{T}}}  # by thread id, from 0
end

# ORIGINAL: the initial values of the C's statics.
"A state with no library, environment or connection (odbc.c)."
function odbc_state{T}()::odbc_state{T} where {T}
    return odbc_state{T}(
        C_NULL, C_NULL, nothing, Dict{Int, odbc_connection{T}}(),
        Dict{Int, odbc_context{T}}(), 0, 0,
        odbc_statistics(0, 0), 0, ReentrantLock(), ReentrantLock(),
        Union{Nothing, odbc_context{T}}[]
    )
end

# ORIGINAL: the file name the system linker would be given for libodbc (unixODBC).
# `odbc32`: CMake 3.31.0, Modules/FindODBC.cmake:100, which upstream's packages/odbc finds its library with.
const ODBC_LIBRARY = Sys.iswindows() ? "odbc32" : os_library("libodbc.so.2", "odbc")

# ORIGINAL: the lookup the dynamic linker does for the C: the address of `name` in libodbc, loading it first. Where
# the library or the symbol is missing the load error of pl-load.c is raised and the result is `nothing`.
"The address of the ODBC function `name`, or `nothing` with `error(shared_object(..), _)` raised."
function odbc_symbol(
    ld::PL_local_data, st::odbc_state, name::String;
    library::String=ODBC_LIBRARY
)::Union{Nothing, Ptr{Cvoid}}
    lock(st.mutex)
    if st.libodbc == C_NULL
        st.libodbc = PL_dlopen(library, 2)              # RTLD_NOW
    end
    handle = st.libodbc
    unlock(st.mutex)
    if handle == C_NULL
        PL_shared_object_op_error(ld, :open, PL_dlerror())
        return nothing
    end
    address = PL_dlsym(handle, name)
    if address == C_NULL
        PL_shared_object_op_error(ld, :open, PL_dlerror())
        return nothing
    end
    return address
end

# ORIGINAL: the structures of odbc.c that have a `flags` field.
"A structure whose flags `ison`, `set` and `clear` work on."
const odbc_flagged = Union{
    odbc_connection, odbc_context, odbc_findall, odbc_compile_info
}

# PORT: odbc.c ison as odbc_ison
"Is any of the flags `f` set in `s`?"
odbc_ison(s::odbc_flagged, f::UInt32)::Bool = (s.flags & f) != 0

# PORT: odbc.c set as odbc_set
"Set the flags `f` of `s`."
function odbc_set(s::odbc_flagged, f::UInt32)::Nothing
    s.flags |= f
    return nothing
end

# PORT: odbc.c clear as odbc_clear
"Clear the flags `f` of `s`."
function odbc_clear(s::odbc_flagged, f::UInt32)::Nothing
    s.flags &= ~f
    return nothing
end

#                  ******************************
#                  *           ERRORS           *
#                  ******************************

# ORIGINAL: the atom and the functor the C keeps in `ATOM_*` and `FUNCTOR_*` statics, made where used (2).
_odbc_atom(::PL_local_data{T}, name::Symbol) where {T} = mk_sym(T, name)
_odbc_functor(ld::PL_local_data{T}, name::Symbol, arity::Int) where {T} =
    PL_new_functor(ld, mk_sym(T, name), arity)

# ORIGINAL: the `ATOM_null` of the C, whose text is `$null$` and not `null` (odbc.c).
_odbc_null_atom(ld::PL_local_data) = _odbc_atom(ld, Symbol("\$null\$"))

# ORIGINAL: the bytes of a NUL terminated C buffer.
_odbc_cbytes(buf::Vector{UInt8})::Vector{UInt8} = buf[1:(_c_strlen(buf))]

# PORT: odbc.c DEBUG as odbc_debugging
# DIVERGES: the test only; the caller writes the message with `_odbc_sdprintf` when it holds.
"Are the messages of `odbc_debug/1` for `level` wanted (odbc.c)?"
odbc_debugging(st::odbc_state, level::Int)::Bool = st.odbc_debuglevel >= level

# ORIGINAL: `Sdprintf` of a text that is already made.
"Write `text` to the error stream."
function _odbc_sdprintf(ld::PL_local_data, text::String)::Nothing
    s = Serror(ld)
    _fli_stream_text(s, text)
    s === nothing || Sflush(s)
    return nothing
end

# PORT: odbc.c odbc_report
# DIVERGES: (1), (2). `SQL_MAX_MESSAGE_LENGTH` bytes of the message are kept, as in the C.
"Turn the diagnostic of the last ODBC call into `odbc(State, Native, Message)`: print it or raise it (odbc.c)."
function odbc_report(
    ld::PL_local_data{T}, st::odbc_state{T}, henv::SQLHANDLE, hdbc::SQLHANDLE,
    hstmt::SQLHANDLE, rc::SQLRETURN
)::Bool where {T}
    fn = odbc_symbol(ld, st, "SQLError")
    fn === nothing && return false
    state = zeros(SQLCHAR, 16)                  # Normally 5-character ID
    native = Ref{SQLINTEGER}(0)
    message = zeros(SQLCHAR, SQL_MAX_MESSAGE_LENGTH + 1)
    msglen = Ref{SQLSMALLINT}(0)
    msg = PL_new_term_ref(ld)
    rce = @ccall gc_safe = true $fn(
        henv::SQLHANDLE, hdbc::SQLHANDLE, hstmt::SQLHANDLE, state::Ptr{SQLCHAR},
        native::Ref{SQLINTEGER}, message::Ptr{SQLCHAR},
        (SQLSMALLINT(length(message)))::SQLSMALLINT, msglen::Ref{SQLSMALLINT}
    )::SQLRETURN
    if rce == SQL_NO_DATA_FOUND || rce == SQL_SUCCESS_WITH_INFO || rce == SQL_SUCCESS
        if rce != SQL_SUCCESS && rc != SQL_ERROR
            return true
        end
        len = min(Int(msglen[]), SQL_MAX_MESSAGE_LENGTH)        # TBD: get the rest?
        s = PL_new_term_ref(ld)
        ok =
            PL_unify_chars(ld, s, Int(PL_STRING) | Int(REP_MB), len, message) &&
            PL_unify_term(
                _query_gd(ld), ld, msg,
                PL_FUNCTOR, _odbc_functor(ld, :odbc, 3),
                PL_CHARS, _odbc_cbytes(state),
                PL_INTEGER, Int(native[]),
                PL_TERM, s
            )
        ok || return false
    elseif rce == SQL_INVALID_HANDLE
        return PL_warning(_query_gd(ld), ld, "ODBC INTERNAL ERROR: Invalid handle in error")
    elseif rc != SQL_ERROR
        return true
    end

    if rc == SQL_SUCCESS_WITH_INFO
        fid = PL_open_foreign_frame(ld)
        pred = PL_predicate(ld, "print_message", 2, "user")
        av = PL_new_term_refs(ld, 2)
        ok =
            PL_put_atom(ld, av + 0, _odbc_atom(ld, :informational)) &&
            PL_put_term(ld, av + 1, msg) &&
            PL_call_predicate(_query_gd(ld), ld, nothing, UInt32(PL_Q_NORMAL), pred, av)
        PL_discard_foreign_frame(ld, fid)
        return ok
    elseif rc == SQL_ERROR
        ex = PL_new_term_ref(ld)
        if PL_unify_term(
            _query_gd(ld), ld, ex,
            PL_FUNCTOR, _odbc_functor(ld, :error, 2),
            PL_TERM, msg,
            PL_VARIABLE
        )
            return PL_raise_exception(ld, ex)
        end
        return false
    end
    return PL_warning(_query_gd(ld), ld, "Statement returned $(Int(rc))\n")
end

# The C's `TRY(ctxt, stmt, onfail)` is written out where it is used: `ctxt.rc = stmt`, and `report_status`.

# PORT: odbc.c report_status
"Report the status `ctxt.rc` of the last call on a statement; false when it is an error (odbc.c)."
function report_status(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}
)::Bool where {T}
    rc = ctxt.rc
    if rc == SQL_SUCCESS
        return true
    elseif rc == SQL_SUCCESS_WITH_INFO
        odbc_ison(ctxt, CTX_SILENT) && return true
    elseif rc == SQL_NO_DATA_FOUND
        return true
    elseif rc == SQL_INVALID_HANDLE
        address = ctxt.hstmt == C_NULL ? "(nil)" : "0x" * string(UInt(ctxt.hstmt); base=16)
        return PL_warning(_query_gd(ld), ld, "Invalid handle: $address")
    end
    return odbc_report(ld, st, ctxt.henv, ctxt.connection.hdbc, ctxt.hstmt, ctxt.rc)
end

# PORT: odbc.c type_error as odbc_type_error
"Raise a type error; false (odbc.c)."
function odbc_type_error(ld::PL_local_data, actual::term_t, expected::String)::Bool
    PL_type_error(ld, expected, actual)
    return false
end

# PORT: odbc.c domain_error as odbc_domain_error
"Raise a domain error; false (odbc.c)."
function odbc_domain_error(ld::PL_local_data, actual::term_t, expected::String)::Bool
    PL_domain_error(ld, expected, actual)
    return false
end

# PORT: odbc.c existence_error as odbc_existence_error
"Raise an existence error; false (odbc.c)."
function odbc_existence_error(ld::PL_local_data, actual::term_t, expected::String)::Bool
    PL_existence_error(ld, expected, actual)
    return false
end

# PORT: odbc.c resource_error as odbc_resource_error
"Raise a resource error; false (odbc.c)."
function odbc_resource_error(ld::PL_local_data, error::String)::Bool
    PL_resource_error(ld, error)
    return false
end

# PORT: odbc.c representation_error as odbc_representation_error
"Raise a representation error; false (odbc.c)."
function odbc_representation_error(ld::PL_local_data, t::term_t, error::String)::Bool
    PL_representation_error(ld, error)
    return false
end

# PORT: odbc.c context_error as odbc_context_error
"Raise `error(context_error(Term, Error, What), _)`; false (odbc.c)."
function odbc_context_error(
    ld::PL_local_data{T}, term::term_t, error::String, what::String
)::Bool where {T}
    ex = PL_new_term_ref(ld)
    if PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR, _odbc_functor(ld, :error, 2),
        PL_FUNCTOR, _odbc_functor(ld, :context_error, 3),
        PL_TERM, term,
        PL_CHARS, codeunits(error),
        PL_CHARS, codeunits(what),
        PL_VARIABLE
    )
        PL_raise_exception(ld, ex)
    end
    return false
end

# PORT: odbc.c permission_error as odbc_permission_error
"Raise `error(permission_error(Op, Type, Obj), _)`; false (odbc.c)."
function odbc_permission_error(
    ld::PL_local_data{T}, op::String, type::String, obj::term_t
)::Bool where {T}
    ex = PL_new_term_ref(ld)
    if PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR, _odbc_functor(ld, :error, 2),
        PL_FUNCTOR, _odbc_functor(ld, :permission_error, 3),
        PL_CHARS, codeunits(op),
        PL_CHARS, codeunits(type),
        PL_TERM, obj,
        PL_VARIABLE
    )
        return PL_raise_exception(ld, ex)
    end
    return false
end

#                  ******************************
#                  *         PRIMITIVES         *
#                  ******************************

# DIVERGES: the C's `get_*_arg_ex` and `get_*_ex` macros are calls of `PL_get_typed_arg_ex` and `get_typed_ex` with
# the getter; a getter answers the value or `nothing` where the C fills a pointer and answers a boolean.

# PORT: odbc.c get_typed_ex
"The value `func` reads from `t`; a type error naming `ex` and `nothing` when it reads none (odbc.c)."
function get_typed_ex(
    ld::PL_local_data, t::term_t, func::F, ex::String
) where {F <: Function}
    value = func(ld, t)
    value === nothing && odbc_type_error(ld, t, ex)
    return value
end

# PORT: odbc.c get_text
# DIVERGES: the buffer flag `BUF_RING` is not passed: the bytes answered are a vector the caller owns.
"The text of an atom, string or list, or `nothing` (odbc.c)."
get_text(ld::PL_local_data, t::term_t)::Union{Nothing, Vector{UInt8}} =
    PL_get_chars(ld, t, CVT_ATOM | CVT_STRING | CVT_LIST | UInt32(REP_MB))

# PORT: odbc.c enc_name as encodings
"The names of the `encoding` option and their encodings (odbc.c)."
const encodings = (
    (:iso_latin_1, ENC_ISO_LATIN_1),
    (:locale, ENC_ANSI),
    (:utf8, ENC_UTF8),
    (:unicode, ENC_SQLWCHAR)
)

# PORT: odbc.c get_encoding as odbc_get_encoding
"The encoding the atom `t` names, or `nothing` (odbc.c)."
function odbc_get_encoding(ld::PL_local_data{T}, t::term_t)::Union{Nothing, IOENC} where {T}
    a = PL_get_atom(ld, t)
    a === nothing && return nothing
    for (name, enc) in encodings
        sym_key(a) == sym_key(mk_sym(T, name)) && return enc
    end
    return nothing
end

# PORT: odbc.c put_encoding
"Put the name of `enc` in `t` (odbc.c)."
function put_encoding(ld::PL_local_data{T}, t::term_t, enc::IOENC)::Nothing where {T}
    for (name, code) in encodings
        if code == enc
            PL_put_atom(ld, t, mk_sym(T, name))
            return nothing
        end
    end
    return error("odbc: put_encoding: unknown encoding")          # assert(0)
end

# PORT: odbc.c enc_to_rep
"The REP_ flag of an encoding; 0 for wide characters (odbc.c)."
function enc_to_rep(enc::IOENC)::Int
    enc == ENC_ISO_LATIN_1 && return Int(REP_ISO_LATIN_1)
    enc == ENC_ANSI && return Int(REP_MB)
    enc == ENC_UTF8 && return Int(REP_UTF8)
    enc == ENC_SQLWCHAR && return 0                 # not used for wide characters
    return error("odbc: enc_to_rep: unknown encoding")            # assert(0)
end

# PORT: odbc.c PL_get_typed_arg_ex
"Argument `i` of `t` as `func` reads it; a type error and `nothing` when it cannot (odbc.c)."
function PL_get_typed_arg_ex(
    ld::PL_local_data, i::Int, t::term_t, func::F, ex::String
) where {F <: Function}
    a = PL_new_term_ref(ld)
    if !PL_get_arg(ld, i, t, a)
        odbc_type_error(ld, t, "compound")
        return nothing
    end
    value = func(ld, a)
    value === nothing && odbc_type_error(ld, a, ex)
    return value
end

# PORT: odbc.c PL_get_typed_arg
"Argument `i` of `t` as `func` reads it, or `nothing` (odbc.c)."
function PL_get_typed_arg(
    ld::PL_local_data, i::Int, t::term_t, func::F
) where {F <: Function}
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, i, t, a) || return nothing
    return func(ld, a)
end

# PORT: odbc.c list_length
"The length of the list `list`; -1 with a type error when it is not one (odbc.c)."
function list_length(ld::PL_local_data, list::term_t)::Int
    type, len = PL_skip_list(ld, list)
    type == PL_LIST && return len
    odbc_type_error(ld, list, "list")
    return -1
end

# PORT: odbc.c odbc_version_name as odbc_versions
"The names of the `odbc_version` option and their values (odbc.c)."
const odbc_versions = ((Symbol("2.0"), SQL_OV_ODBC2), (Symbol("3.0"), SQL_OV_ODBC3))

# PORT: odbc.c get_odbc_version
"The ODBC version the atom `t` names, or `nothing`; a non-atom raises (odbc.c)."
function get_odbc_version(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    for (name, version) in odbc_versions
        sym_key(a) == sym_key(mk_sym(T, name)) && return version
    end
    return nothing
end

# SQLWCHAR is UTF-16, while wchar_t is UCS-4. Characters above 0xFFFF are represented using a surrogate pair.

# PORT: odbc.c utf16_units as odbc_utf16_units
# SYNC: 10.1.21 0bf7917
"The number of UTF-16 units of the characters `ws` (odbc.c)."
function odbc_utf16_units(ws::AbstractVector{<:Integer})::Int
    units = length(ws)
    for w in ws
        w > 0xffff && (units += 1)
    end
    return units
end

# PORT: odbc.c utf16_encode as odbc_utf16_encode
# SYNC: 10.1.21 0bf7917
# DIVERGES: (6): answers the units, where C fills a buffer of the caller.
"The characters `ws` as UTF-16 with a 0 added (odbc.c)."
function odbc_utf16_encode(ws::AbstractVector{<:Integer})::Vector{SQLWCHAR}
    o = SQLWCHAR[]
    sizehint!(o, length(ws) + 1)
    for w in ws
        c = Int(w)

        if c > 0xffff
            c -= 0x10000
            push!(o, (0xd800 + (c >> 10)) % SQLWCHAR, (0xdc00 + (c & 0x3ff)) % SQLWCHAR)
        else
            push!(o, c % SQLWCHAR)
        end
    end
    push!(o, SQLWCHAR(0))

    return o
end

# PORT: odbc.c utf16_decode as odbc_utf16_decode
# SYNC: 10.1.21 0bf7917
# DIVERGES: (6): answers the characters, where C fills a buffer of the caller; no 0 is added.
"The characters of the first `len` UTF-16 units of `s`; an unpaired surrogate is mapped to U+FFFD (odbc.c)."
function odbc_utf16_decode(s::Vector{SQLWCHAR}, len::Int)::Vector{UInt32}
    o = UInt32[]
    i = 1
    while i <= len
        c = UInt32(s[i])
        i += 1

        if 0xd800 <= c <= 0xdbff
            if i <= len && 0xdc00 <= s[i] <= 0xdfff
                c = 0x00010000 + ((c - 0xd800) << 10) + (UInt32(s[i]) - 0xdc00)
                i += 1
            else
                c = 0x0000fffd
            end
        elseif 0xdc00 <= c <= 0xdfff
            c = 0x0000fffd
        end
        push!(o, c)
    end

    return o
end

# PORT: odbc.c formatted_string
# DIVERGES: the text is copied from the memory stream's buffer into `sqltext_w` or `sqltext_a`, of which
# `char_width` says which holds it.
"""
    formatted_string(ld, ctxt, in)

`in` is `Fmt-Args`: make the statement text of `ctxt` with `format/3`, in the encoding of the connection (odbc.c).
"""
function formatted_string(
    ld::PL_local_data{T}, ctxt::odbc_context{T}, in::term_t
)::Bool where {T}
    av = PL_new_term_refs(ld, 3)
    out = Base.RefValue{Union{Nothing, Vector{UInt8}}}(nothing)
    len = Base.RefValue{Int}(0)
    fd = Sopenmem(ld, out, len, "w")
    fd === nothing && return false                  # resource error
    initStreamLocale(ld, fd)
    format = PL_predicate(ld, "format", 3, "user")
    fd.encoding = ctxt.connection.encoding
    if !PL_unify_stream(ld, av + 0, fd) ||
        !PL_get_arg(ld, 1, in, av + 1) ||
        !PL_get_arg(ld, 2, in, av + 2) ||
        !PL_call_predicate(_query_gd(ld), ld, nothing, PL_Q_PASS_EXCEPTION, format, av)
        Sclose(fd, ld)
        return false
    end
    Sclose(fd, ld)
    bytes = out[]
    text = bytes === nothing ? UInt8[] : bytes[1:(len[])]
    if ctxt.connection.encoding == ENC_SQLWCHAR
        units = div(length(text), sizeof(SQLWCHAR))
        ctxt.sqltext_w = SQLWCHAR[
            SQLWCHAR(text[2i - 1]) | (SQLWCHAR(text[2i]) << 8) for i in 1:units
        ]
        ctxt.sqllen = SQLINTEGER(units)             # TBD: Check range
        ctxt.char_width = sizeof(SQLWCHAR)
    else
        ctxt.sqltext_a = text
        ctxt.sqllen = SQLINTEGER(length(text))      # TBD: Check range
        ctxt.char_width = sizeof(SQLCHAR)
    end
    odbc_set(ctxt, CTX_SQLMALLOCED)
    return true
end

#                  ******************************
#                  *        NULL VALUES         *
#                  ******************************

# There are many ways one may wish to handle SQL null-values. These functions deal with the three common ways
# specially and can deal with arbitrary representations.

# PORT: odbc.c nulldef_spec
# SYNC: 10.1.21 742b715
"The representation of NULL that `t` describes; `nothing` for the default, the atom `null` (odbc.c)."
function nulldef_spec(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, odbc_nulldef{T}} where {T}
    nd = odbc_nulldef{T}(NULL_VAR, nothing, word(0), nothing, 0)
    a = PL_get_atom(ld, t)
    if a !== nothing
        sym_key(a) == sym_key(_odbc_null_atom(ld)) && return nothing # default specifier
        nd.nulltype = NULL_ATOM
        nd.atom = a
        PL_register_atom(ld, a)                     # avoid atom-gc
    elseif PL_is_variable(ld, t)
        nd.nulltype = NULL_VAR
    else
        f = PL_get_functor(ld, t)
        var_argument = false
        if f !== nothing && f[2] == 1
            a1 = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, t, a1)
            var_argument = PL_is_variable(ld, a1)
        end
        if var_argument
            nd.nulltype = NULL_FUNCTOR
            nd.functor = PL_new_functor(ld, (f::Tuple{T, Int})[1], 1)
        else
            nd.nulltype = NULL_RECORD
            nd.record = PL_record(ld, t)
        end
    end
    nd.references = 1
    return nd
end

# PORT: odbc.c clone_nulldef
"One more reference to `nd` (odbc.c)."
function clone_nulldef(nd::N)::N where {N <: Union{Nothing, odbc_nulldef}}
    nd === nothing || (nd.references += 1)
    return nd
end

# PORT: odbc.c free_nulldef
"Drop a reference to `nd`; the last one releases its atom or record (odbc.c)."
function free_nulldef(
    ld::PL_local_data{T}, nd::Union{Nothing, odbc_nulldef{T}}
)::Nothing where {T}
    nd === nothing && return nothing
    nd.references -= 1
    nd.references == 0 || return nothing
    if nd.nulltype == NULL_ATOM
        PL_unregister_atom(ld, nd.atom::T)
    elseif nd.nulltype == NULL_RECORD
        PL_erase(ld, nd.record::record{T})
    end
    return nothing
end

# PORT: odbc.c put_sql_null
"Make `t` the representation `nd` of NULL (odbc.c)."
function put_sql_null(
    ld::PL_local_data{T}, t::term_t, nd::Union{Nothing, odbc_nulldef{T}}
)::Bool where {T}
    nd === nothing && return PL_put_atom(ld, t, _odbc_null_atom(ld))
    if nd.nulltype == NULL_VAR
        return true
    elseif nd.nulltype == NULL_ATOM
        return PL_put_atom(ld, t, nd.atom::T)
    elseif nd.nulltype == NULL_FUNCTOR
        return PL_put_functor(ld, t, nd.functor)
    end
    return PL_recorded(ld, nd.record::record{T}, t)
end

# PORT: odbc.c is_sql_null
"Is `t` the representation `nd` of NULL? (odbc.c)"
function is_sql_null(
    ld::PL_local_data{T}, t::term_t, nd::Union{Nothing, odbc_nulldef{T}}
)::Bool where {T}
    if nd !== nothing
        if nd.nulltype == NULL_VAR
            return PL_is_variable(ld, t)
        elseif nd.nulltype == NULL_ATOM
            a = PL_get_atom(ld, t)
            return a !== nothing && sym_key(a) == sym_key(nd.atom::T)
        elseif nd.nulltype == NULL_FUNCTOR
            f = PL_get_functor(ld, t)
            return f !== nothing && f[2] == 1 && PL_new_functor(ld, f[1], 1) == nd.functor
        end
        rec = PL_new_term_ref(ld)                   # TBD: Provide PL_unify_record
        PL_recorded(ld, nd.record::record{T}, rec)
        return PL_unify(ld, t, rec)
    end
    a = PL_get_atom(ld, t)
    return a !== nothing && sym_key(a) == sym_key(_odbc_null_atom(ld))
end

#                  ******************************
#                  *  FINDALL(Term, row(X,...)) *
#                  ******************************

# The statement option findall(Template, row(Column,...)) is compiled into a program that builds an instance of
# Template from each row. An instruction is an opcode followed by its operands.

# PORT: odbc.c ROW_ARG
const ROW_ARG = 1024                        # way above Prolog types

# PORT: odbc.c nth_row_arg
"The 1-based column of the row term that `var` compares equal to, or 0 (odbc.c)."
function nth_row_arg(
    ld::PL_local_data{T}, info::odbc_compile_info{T}, var::term_t
)::Int where {T}
    for i in 1:(info.columns)
        _PL_get_arg(ld, i, info.row, info.tmp)
        PL_compare(ld, info.tmp, var) == 0 && return i
    end
    return 0
end

# PORT: odbc.c compile_arg
# DIVERGES: (1); an atom or string operand is an index (see `odbc_findall`); a double is one code.
"Append the instructions that build a copy of `t` to the program (odbc.c)."
function compile_arg(
    ld::PL_local_data{T}, info::odbc_compile_info{T}, t::term_t
)::Bool where {T}
    tt = PL_term_type(ld, t)
    if tt == PL_VARIABLE
        nth = nth_row_arg(ld, info, t)
        if nth != 0
            push!(info.buf, UInt64(ROW_ARG), UInt64(nth))
        else
            push!(info.buf, UInt64(PL_VARIABLE))
        end
    elseif tt == PL_ATOM || tt == PL_NIL
        val = PL_get_atom(ld, t)
        val === nothing && error("odbc: compile_arg: not an atom")     # assert(0)
        push!(info.atoms, val)
        push!(info.buf, UInt64(PL_ATOM), UInt64(length(info.atoms)))
        odbc_ison(info, CTX_PERSISTENT) && PL_register_atom(ld, val)
    elseif tt == PL_STRING || tt == PL_FLOAT
        if odbc_ison(info, CTX_PERSISTENT)
            if tt == PL_FLOAT
                v = PL_get_float(ld, t)
                v === nothing && error("odbc: compile_arg: not a float")   # assert(0)
                push!(info.buf, UInt64(PL_FLOAT), reinterpret(UInt64, v))
            else                            # string
                flags = UInt32(0)
                len = 0
                index = 0
                s = PL_get_string(ld, t)
                if s !== nothing
                    push!(info.strings, s)
                    len = length(s)
                    index = length(info.strings)
                else
                    w = PL_get_wchars(ld, t, CVT_STRING | CVT_EXCEPTION)
                    w === nothing && return false
                    push!(info.wstrings, w)
                    len = length(w)
                    index = length(info.wstrings)
                    flags |= PL_BLOB_WCHAR
                end
                push!(
                    info.buf, UInt64(PL_STRING), UInt64(flags), UInt64(len), UInt64(index)
                )
            end
        else
            cp = PL_copy_term_ref(ld, t)
            push!(info.buf, UInt64(PL_TERM), UInt64(cp))
        end
    elseif tt == PL_INTEGER
        i64 = PL_get_int64(ld, t)
        if i64 === nothing
            PL_domain_error(ld, "int64", t)
            return false
        end
        push!(info.buf, UInt64(PL_INTEGER), reinterpret(UInt64, Int64(i64)))
    elseif tt == PL_TERM || tt == PL_LIST_PAIR
        a = PL_new_term_ref(ld)
        nf = PL_get_functor(ld, t)
        nf === nothing && error("odbc: compile_arg: not a compound")   # assert(0)
        arity = nf[2]
        f = PL_new_functor(ld, nf[1], arity)
        push!(info.buf, UInt64(PL_FUNCTOR), UInt64(f))
        for i in 1:arity
            _PL_get_arg(ld, i, t, a)
            compile_arg(ld, info, a) || return false
        end
    else
        error("odbc: compile_arg: unexpected term type")               # assert(0)
    end
    return true
end

# PORT: odbc.c compile_findall
# DIVERGES: (1); the program is the vector of `info`, not a copy of it.
"The program of `findall(Template, row(Column,...))`, or `nothing` with an error or failure (odbc.c)."
function compile_findall(
    ld::PL_local_data{T}, all::term_t, flags::UInt32
)::Union{Nothing, odbc_findall{T}} where {T}
    t = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)
    row = PL_new_term_ref(ld)
    info = odbc_compile_info{T}(
        row, tmp, 0, flags, UInt64[], T[], Vector{UInt8}[], Vector{UInt32}[]
    )
    PL_get_arg(ld, 2, all, info.row) || return nothing
    na = PL_get_name_arity(ld, info.row)
    na === nothing && return nothing
    info.columns = na[2]
    for i in 1:(info.columns)
        PL_get_arg(ld, i, info.row, t) || return nothing
        if !PL_is_variable(ld, t)
            odbc_type_error(ld, t, "unbound")
            return nothing
        end
    end
    PL_get_arg(ld, 1, all, t) || return nothing
    compile_arg(ld, info, t) || return nothing
    return odbc_findall{T}(1, flags, info.buf, info.atoms, info.strings, info.wstrings)
end

# PORT: odbc.c clone_findall
"Another reference to the program `in` (odbc.c)."
function clone_findall(in::F)::F where {F <: Union{Nothing, odbc_findall}}
    in === nothing || (in.references += 1)
    return in
end

# PORT: odbc.c unregister_code
# DIVERGES: (1); a string has no memory of its own to free. `PC` is a 1-based index into the codes.
"Unregister the atoms of the term whose instructions start at `PC`; returns the index after them (odbc.c)."
function unregister_code(
    ld::PL_local_data{T}, f::odbc_findall{T}, PC::Int
)::Int where {T}
    op = Int(f.codes[PC])
    PC += 1
    if op == PL_VARIABLE
        return PC
    elseif op == ROW_ARG || op == PL_INTEGER || op == PL_TERM       # 1-based column
        return PC + 1
    elseif op == PL_ATOM
        PL_unregister_atom(ld, f.atoms[Int(f.codes[PC])])
        return PC + 1
    elseif op == PL_FLOAT
        return PC + 1
    elseif op == PL_STRING
        return PC + 3
    elseif op == PL_FUNCTOR
        arity = PL_functor_arity(ld, word(f.codes[PC]))
        PC += 1
        for _ in 1:arity
            PC = unregister_code(ld, f, PC)
        end
        return PC
    end
    return error("odbc: unregister_code: unknown instruction")         # assert(0)
end

# PORT: odbc.c free_findall
"Drop a reference to the program `in`; the last one unregisters its atoms (odbc.c)."
function free_findall(
    ld::PL_local_data{T}, in::Union{Nothing, odbc_findall{T}}
)::Nothing where {T}
    if in !== nothing
        in.references -= 1
        if in.references == 0 && odbc_ison(in, CTX_PERSISTENT)
            unregister_code(ld, in, 1)
        end
    end
    return nothing
end

# PORT: odbc.c build_term
# DIVERGES: (1), (2). Returns the index after the instructions of the term, or `nothing` where the C returns NULL.
"Build in `result` the term whose instructions start at `PC`, taking columns from the current row (odbc.c)."
function build_term(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}, PC::Int,
    result::term_t
)::Union{Nothing, Int} where {T}
    f = ctxt.findall::odbc_findall{T}
    op = Int(f.codes[PC])
    PC += 1
    if op == PL_VARIABLE
        return PC
    elseif op == ROW_ARG                    # 1-based column
        column = Int(f.codes[PC])
        return pl_put_column(ld, st, ctxt, column - 1, result) ? PC + 1 : nothing
    elseif op == PL_ATOM
        PL_put_atom(ld, result, f.atoms[Int(f.codes[PC])])
        return PC + 1
    elseif op == PL_FLOAT
        v = reinterpret(Float64, f.codes[PC])
        return PL_put_float(ld, result, v) ? PC + 1 : nothing
    elseif op == PL_STRING
        wide = (UInt32(f.codes[PC]) & PL_BLOB_WCHAR) != 0
        len = Int(f.codes[PC + 1])
        index = Int(f.codes[PC + 2])
        if wide
            PL_unify_wchars(ld, result, Int(PL_STRING), len, f.wstrings[index]) ||
                return nothing
        else
            PL_put_string_nchars(ld, result, len, f.strings[index]) || return nothing
        end
        return PC + 3
    elseif op == PL_INTEGER
        v64 = reinterpret(Int64, f.codes[PC])
        return PL_put_int64(ld, result, Int(v64)) ? PC + 1 : nothing
    elseif op == PL_TERM
        return PL_put_term(ld, result, Int(f.codes[PC])) ? PC + 1 : nothing
    elseif op == PL_FUNCTOR
        fd = word(f.codes[PC])
        arity = PL_functor_arity(ld, fd)
        av = PL_new_term_refs(ld, arity)
        next = PC + 1
        for i in 0:(arity - 1)
            r = build_term(ld, st, ctxt, next, av + i)
            r === nothing && return nothing
            next = r
        end
        PL_cons_functor_v(ld, result, fd, av) || return nothing
        PL_reset_term_refs(ld, av)
        return next
    end
    return error("odbc: build_term: unknown instruction")              # assert(0)
end

# PORT: odbc.c put_findall
"Put in `result` the instance of the statement's findall template for the current row (odbc.c)."
function put_findall(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}, result::term_t
)::Bool where {T}
    PL_put_variable(ld, result)
    return build_term(ld, st, ctxt, 1, result) !== nothing
end

#                  ******************************
#                  *         CONNECTION         *
#                  ******************************

# PORT: odbc.c find_connection
"The connection with the alias `alias`, or `nothing` (odbc.c)."
function find_connection(
    st::odbc_state{T}, alias::T
)::Union{Nothing, odbc_connection{T}} where {T}
    lock(st.mutex)
    c = st.connections
    while c !== nothing
        a = c.alias
        a !== nothing && sym_key(a) == sym_key(alias) && break
        c = c.next
    end
    unlock(st.mutex)
    return c
end

# PORT: odbc.c find_connection_from_dsn
"The connection to the data source `dsn`, or `nothing` (odbc.c)."
function find_connection_from_dsn(
    st::odbc_state{T}, dsn::T
)::Union{Nothing, odbc_connection{T}} where {T}
    lock(st.mutex)
    c = st.connections
    while c !== nothing
        d = c.dsn
        d !== nothing && sym_key(d) == sym_key(dsn) && break
        c = c.next
    end
    unlock(st.mutex)
    return c
end

# PORT: odbc.c alloc_connection
# DIVERGES: (4): the connection takes its number here.
"A new connection at the head of the chain; `nothing` when the alias is in use (odbc.c)."
function alloc_connection(
    ld::PL_local_data{T}, st::odbc_state{T}, alias::Union{Nothing, T}, dsn::T
)::Union{Nothing, odbc_connection{T}} where {T}
    alias !== nothing && find_connection(st, alias) !== nothing && return nothing
    c = odbc_connection{T}(
        CON_MAGIC, alias, nothing, C_NULL, nothing, UInt32(0), 0, SQLULEN(0),
        ENC_UNKNOWN, 0, nothing, 0
    )
    alias === nothing || PL_register_atom(ld, alias)
    c.dsn = dsn
    PL_register_atom(ld, dsn)
    c.max_nogetdata = SQLULEN(MAX_NOGETDATA)
    lock(st.mutex)
    st.last_id += 1
    c.id = st.last_id
    st.by_id[c.id] = c
    c.next = st.connections
    st.connections = c
    unlock(st.mutex)
    return c
end

# PORT: odbc.c free_connection
"Take `c` out of the chain and release its atoms and NULL definition (odbc.c)."
function free_connection(
    ld::PL_local_data{T}, st::odbc_state{T}, c::odbc_connection{T}
)::Nothing where {T}
    lock(st.mutex)
    if c === st.connections
        st.connections = c.next
    else
        c2 = st.connections
        while c2 !== nothing
            if c2.next === c
                c2.next = c.next
                break
            end
            c2 = c2.next
        end
    end
    delete!(st.by_id, c.id)
    unlock(st.mutex)
    alias = c.alias
    alias === nothing || PL_unregister_atom(ld, alias)
    dsn = c.dsn
    dsn === nothing || PL_unregister_atom(ld, dsn)
    free_nulldef(ld, c.null)
    return nothing
end

# PORT: odbc.c get_connection
# DIVERGES: (4): a number that names no connection is the existence error, where the C reads the memory at the pointer
# and tests its magic.
"The connection `tcid` names (an alias or `'\$odbc_connection'(Id)`); `nothing` with the error raised (odbc.c)."
function get_connection(
    ld::PL_local_data{T}, st::odbc_state{T}, tcid::term_t
)::Union{Nothing, odbc_connection{T}} where {T}
    if PL_is_functor(ld, tcid, mk_sym(T, Symbol("\$odbc_connection")), 1)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, tcid, a)
        ptr = PL_get_pointer(ld, a)
        if ptr === nothing
            odbc_type_error(ld, tcid, "odbc_connection")
            return nothing
        end
        c = @lock st.mutex get(st.by_id, ptr, nothing)      # (4): other threads connect too
        if c === nothing || c.magic != CON_MAGIC
            odbc_existence_error(ld, tcid, "odbc_connection")
            return nothing
        end
        return c
    end
    alias = PL_get_atom(ld, tcid)
    if alias === nothing
        odbc_type_error(ld, tcid, "odbc_connection")
        return nothing
    end
    c = find_connection(st, alias)
    c === nothing && odbc_existence_error(ld, tcid, "odbc_connection")
    return c
end

# PORT: odbc.c unify_connection
"Unify `t` with the alias of `cn`, else with `'\$odbc_connection'(Id)` (odbc.c)."
function unify_connection(
    ld::PL_local_data{T}, t::term_t, cn::odbc_connection{T}
)::Bool where {T}
    alias = cn.alias
    alias === nothing || return PL_unify_atom(ld, t, alias)
    return PL_unify_term(
        _query_gd(ld), ld, t,
        PL_FUNCTOR, _odbc_functor(ld, Symbol("\$odbc_connection"), 1),
        PL_POINTER, cn.id
    )
end

# PORT: odbc.c MAX_AFTER_OPTIONS
const MAX_AFTER_OPTIONS = 10

# PORT: odbc.c connect_options
"The options of `odbc_connect/3`."
const connect_options = (
    PL_option_t(:user, OPT_TERM),
    PL_option_t(:password, OPT_TERM),
    PL_option_t(:alias, OPT_TERM),
    PL_option_t(:driver_string, OPT_TERM),
    PL_option_t(:mars, OPT_TERM),
    PL_option_t(:connection_pool_mode, OPT_TERM),
    PL_option_t(:odbc_version, OPT_TERM),
    PL_option_t(:open, OPT_TERM),
    PL_option_t(:silent, OPT_TERM),
    PL_option_t(:encoding, OPT_TERM),
    PL_option_t(:auto_commit, OPT_TERM),
    PL_option_t(:null, OPT_TERM),
    PL_option_t(:access_mode, OPT_TERM),
    PL_option_t(:cursor_type, OPT_TERM),
    PL_option_t(:wide_column_threshold, OPT_TERM)
)

# ORIGINAL: `atom == ATOM_name` where the atom is made where used (2).
_odbc_is(::PL_local_data{T}, a::T, name::Symbol) where {T} =
    sym_key(a) == sym_key(mk_sym(T, name))

# ORIGINAL: `SQLFreeConnect` through `odbc_symbol`; nothing is called where the library has none.
function _odbc_free_connect(
    ld::PL_local_data{T}, st::odbc_state{T}, hdbc::SQLHANDLE
)::Nothing where {T}
    fn = odbc_symbol(ld, st, "SQLFreeConnect")
    fn === nothing || @ccall gc_safe = true $fn(hdbc::SQLHANDLE)::SQLRETURN
    return nothing
end

# ORIGINAL: `SQLSetConnectAttr` through `odbc_symbol`, the value being a pointer-sized integer.
function _odbc_set_connect_attr(
    ld::PL_local_data{T}, st::odbc_state{T}, hdbc::SQLHANDLE, attribute::SQLINTEGER,
    value::Int, stringlength::SQLINTEGER
)::Union{Nothing, SQLRETURN} where {T}
    fn = odbc_symbol(ld, st, "SQLSetConnectAttr")
    fn === nothing && return nothing
    return @ccall gc_safe = true $fn(
        hdbc::SQLHANDLE, attribute::SQLINTEGER, (Ptr{Cvoid}(UInt(value)))::Ptr{Cvoid},
        stringlength::SQLINTEGER
    )::SQLRETURN
end

# PORT: odbc.c odbc_set_connection
# DIVERGES: (1), (2). The culprit of the `access_mode` and `cursor_type` domain errors is the option's atom in a new
# term reference.
"Apply one option of `odbc_set_connection/2` to the connection `cn` (odbc.c)."
function odbc_set_connection(
    ld::PL_local_data{T}, st::odbc_state{T}, cn::odbc_connection{T}, option::term_t
)::Bool where {T}
    is_option = (name::Symbol) -> PL_is_functor(ld, option, mk_sym(T, name), 1)
    culprit = function (val::T, expected::String)
        t = PL_new_term_ref(ld)
        PL_put_atom(ld, t, val)
        return odbc_domain_error(ld, t, expected)
    end

    opt = SQLUSMALLINT(0)
    optval = SQLULEN(0)
    if is_option(:auto_commit)
        val = PL_get_typed_arg_ex(ld, 1, option, PL_get_bool, "boolean")
        val === nothing && return false
        opt = SQL_AUTOCOMMIT
        optval = val::Bool ? SQL_AUTOCOMMIT_ON : SQL_AUTOCOMMIT_OFF
    elseif is_option(:access_mode)
        mode = PL_get_typed_arg_ex(ld, 1, option, PL_get_atom, "atom")
        mode === nothing && return false
        opt = SQL_ACCESS_MODE
        if _odbc_is(ld, mode::T, :read)
            optval = SQL_MODE_READ_ONLY
        elseif _odbc_is(ld, mode::T, :update)
            optval = SQL_MODE_READ_WRITE
        else
            return culprit(mode::T, "access_mode")
        end
    elseif is_option(:cursor_type)
        kind = PL_get_typed_arg_ex(ld, 1, option, PL_get_atom, "atom")
        kind === nothing && return false
        opt = SQL_CURSOR_TYPE
        if _odbc_is(ld, kind::T, :dynamic)
            optval = SQL_CURSOR_DYNAMIC
        elseif _odbc_is(ld, kind::T, :forwards_only)
            optval = SQL_CURSOR_FORWARD_ONLY
        elseif _odbc_is(ld, kind::T, :keyset_driven)
            optval = SQL_CURSOR_KEYSET_DRIVEN
        elseif _odbc_is(ld, kind::T, :static)
            optval = SQL_CURSOR_STATIC
        else
            return culprit(kind::T, "cursor_type")
        end
    elseif is_option(:silent)
        PL_get_typed_arg_ex(ld, 1, option, PL_get_bool, "boolean") === nothing &&
            return false
        odbc_set(cn, CTX_SILENT)
        return true
    elseif is_option(:encoding)
        enc = PL_get_typed_arg_ex(ld, 1, option, odbc_get_encoding, "encoding")
        enc === nothing && return false
        cn.encoding = enc::IOENC
        cn.rep_flag = enc_to_rep(enc::IOENC)
        return true
    elseif is_option(:null)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, option, a)
        cn.null = nulldef_spec(ld, a)
        return true
    elseif is_option(:wide_column_threshold)
        n = PL_get_typed_arg_ex(ld, 1, option, PL_get_integer, "integer")
        n === nothing && return false
        odbc_debugging(st, 2) &&
            _odbc_sdprintf(ld, "Using wide_column_threshold = $(n::Int)\n")
        cn.max_nogetdata = (n::Int) % SQLULEN
        return true
    else
        return odbc_domain_error(ld, option, "odbc_option")
    end

    fn = odbc_symbol(ld, st, "SQLSetConnectOption")
    fn === nothing && return false
    rc = @ccall gc_safe = true $fn(
        cn.hdbc::SQLHANDLE, opt::SQLUSMALLINT, optval::SQLULEN
    )::SQLRETURN
    rc == SQL_SUCCESS ||
        return odbc_report(ld, st, st.henv, cn.hdbc, SQLHANDLE(C_NULL), rc)
    return true
end

# ORIGINAL: the body of `pl_odbc_connect` between LOCK() and UNLOCK(): make the environment on first use.
function _odbc_environment(
    ld::PL_local_data{T}, st::odbc_state{T}, odbc_version::Int
)::Bool where {T}
    alloc = odbc_symbol(ld, st, "SQLAllocEnv")
    alloc === nothing && return false
    setattr = odbc_symbol(ld, st, "SQLSetEnvAttr")
    setattr === nothing && return false
    lock(st.mutex)
    if st.henv == C_NULL
        henv = Ref{SQLHANDLE}(C_NULL)
        rc = @ccall gc_safe = true $alloc(henv::Ref{SQLHANDLE})::SQLRETURN
        st.henv = henv[]
        if rc != SQL_SUCCESS
            unlock(st.mutex)
            return PL_warning(_query_gd(ld), ld, "Could not initialise SQL environment")
        end
        rc = @ccall gc_safe = true $setattr(
            st.henv::SQLHANDLE, SQL_ATTR_ODBC_VERSION::SQLINTEGER,
            (Ptr{Cvoid}(UInt(odbc_version)))::Ptr{Cvoid}, 0::SQLINTEGER
        )::SQLRETURN
        if rc != SQL_SUCCESS
            unlock(st.mutex)
            return odbc_report(
                ld, st, st.henv, SQLHANDLE(C_NULL), SQLHANDLE(C_NULL), rc
            )
        end
    end
    unlock(st.mutex)
    return true
end

# PORT: odbc.c pl_odbc_connect
# DIVERGES: (1), (2), (3). The values of the options come from `PL_scan_options`' vector.
"`odbc_connect(+DSN, -Connection, +Options)`: create a new connection (odbc.c)."
function pl_odbc_connect(
    ld::PL_local_data{T}, st::odbc_state{T}, tdsource::term_t, cid::term_t,
    options::term_t
)::Bool where {T}
    uid = nothing                           # user id
    pwd = nothing                           # password
    driver_string = nothing
    alias = nothing                         # alias-name
    encoding = DEFAULT_ENCODING             # Connection encoding
    mars = false
    pool_mode = nothing                     # Connection pooling mode
    odbc_version = SQL_OV_ODBC3             # ODBC connectivity version
    open = nothing                          # open next connection
    silent = false
    after_open = PL_new_term_refs(ld, MAX_AFTER_OPTIONS)
    nafter = 0

    # Read parameters from terms.
    dsn = PL_get_atom(ld, tdsource)
    dsn === nothing && return odbc_type_error(ld, tdsource, "atom")

    values = PL_scan_options(
        ld, options, OPT_UNKNOWN_ERROR, "odbc_option", connect_options
    )
    values === nothing && return false
    (user_o, password_o, alias_o, driver_string_o, mars_o, pool_mode_o,
        odbc_version_o, open_o, silent_o, encoding_o, auto_commit, null_o,
        access_mode, cursor_type, wide_column_threshold) = ntuple(
        i -> (x=values[i]; x === nothing ? 0 : x::Int), 15
    )

    if user_o != 0
        v = get_typed_ex(ld, user_o, PL_get_atom_chars, "atom")
        v === nothing && return false
        uid = v::Vector{UInt8}
    end
    if password_o != 0
        v = get_typed_ex(ld, password_o, get_text, "text")
        v === nothing && return false
        pwd = v::Vector{UInt8}
    end
    if alias_o != 0
        a = get_typed_ex(ld, alias_o, PL_get_atom, "atom")
        a === nothing && return false
        alias = a::T
    end
    if driver_string_o != 0
        v = get_typed_ex(ld, driver_string_o, get_text, "text")
        v === nothing && return false
        driver_string = v::Vector{UInt8}
    end
    if mars_o != 0
        b = get_typed_ex(ld, mars_o, PL_get_bool, "boolean")
        b === nothing && return false
        mars = b::Bool
    end
    if pool_mode_o != 0
        a = get_typed_ex(ld, pool_mode_o, PL_get_atom, "atom")
        a === nothing && return false
        pool_mode = a::T
        _odbc_is(ld, pool_mode, :strict) || _odbc_is(ld, pool_mode, :relaxed) ||
            return odbc_domain_error(ld, pool_mode_o, "pool_mode")
    end
    if odbc_version_o != 0
        n = get_typed_ex(ld, odbc_version_o, get_odbc_version, "odbc_version")
        n === nothing && return false
        odbc_version = n::Int
    end
    if open_o != 0
        a = get_typed_ex(ld, open_o, PL_get_atom, "atom")
        a === nothing && return false
        open = a::T
        _odbc_is(ld, open, :once) || _odbc_is(ld, open, :multiple) ||
            return odbc_domain_error(ld, open_o, "open_mode")
    end
    if silent_o != 0
        b = get_typed_ex(ld, silent_o, PL_get_bool, "boolean")
        b === nothing && return false
        silent = b::Bool
    end
    if encoding_o != 0
        e = get_typed_ex(ld, encoding_o, odbc_get_encoding, "encoding")
        e === nothing && return false
        encoding = e::IOENC
    end

    for (name, value) in (
        (:auto_commit, auto_commit), (:null, null_o), (:access_mode, access_mode),
        (:cursor_type, cursor_type), (:wide_column_threshold, wide_column_threshold)
    )
        if value != 0
            h = after_open + nafter
            nafter += 1
            PL_cons_functor(ld, h, _odbc_functor(ld, name, 1), value) || return false
        end
    end

    once = if open === nothing
        alias !== nothing
    else
        _odbc_is(ld, open, :once)
    end
    if once
        cn = find_connection_from_dsn(st, dsn)
        if cn !== nothing
            old = cn.alias
            if alias !== nothing && (old === nothing || sym_key(old) != sym_key(alias))
                if old === nothing
                    if find_connection(st, alias) === nothing
                        cn.alias = alias
                        PL_register_atom(ld, alias)
                    else
                        return PL_warning(_query_gd(ld), ld, "Alias already in use")
                    end
                else
                    return PL_warning(
                        _query_gd(ld), ld, "Cannot redefined connection alias"
                    )
                end
            end
            return unify_connection(ld, cid, cn)
        end
    end

    dsource = push!(Vector{UInt8}(codeunits(_term_atom_text(ld, dsn))), 0x00)     # a copy: the atom's bytes are its own

    _odbc_environment(ld, st, odbc_version) || return false
    henv = st.henv
    nohandle = SQLHANDLE(C_NULL)

    fn = odbc_symbol(ld, st, "SQLAllocConnect")
    fn === nothing && return false
    hdbc_ref = Ref{SQLHANDLE}(C_NULL)
    rc = @ccall gc_safe = true $fn(henv::SQLHANDLE, hdbc_ref::Ref{SQLHANDLE})::SQLRETURN
    rc == SQL_SUCCESS || return odbc_report(ld, st, henv, nohandle, nohandle, rc)
    hdbc = hdbc_ref[]

    if mars
        r = _odbc_set_connect_attr(
            ld, st, hdbc, SQL_COPT_SS_MARS_ENABLED, SQL_MARS_ENABLED_YES,
            SQL_IS_UINTEGER
        )
        if r !== SQL_SUCCESS
            _odbc_free_connect(ld, st, hdbc)
            return r !== nothing &&
                   odbc_report(ld, st, henv, nohandle, nohandle, r)
        end
    end

    if pool_mode !== nothing
        pool_arg = 0
        if _odbc_is(ld, pool_mode, :strict)
            pool_arg = SQL_CP_STRICT_MATCH
        elseif _odbc_is(ld, pool_mode, :relaxed)
            pool_arg = SQL_CP_RELAXED_MATCH
        end
        r = _odbc_set_connect_attr(
            ld, st, hdbc, SQL_ATTR_CP_MATCH, pool_arg, SQL_IS_INTEGER
        )
        if r !== SQL_SUCCESS
            _odbc_free_connect(ld, st, hdbc)
            return r !== nothing &&
                   odbc_report(ld, st, henv, nohandle, nohandle, r)
        end
    end

    # Connect to a data source.
    nullstr = Ptr{SQLCHAR}(C_NULL)
    if driver_string !== nothing
        if uid !== nothing
            _odbc_free_connect(ld, st, hdbc)
            return odbc_context_error(
                ld, options, "Option incompatible with driver_string", "user"
            )
        elseif pwd !== nothing
            _odbc_free_connect(ld, st, hdbc)
            return odbc_context_error(
                ld, options, "Option incompatible with driver_string", "password"
            )
        end
        fn = odbc_symbol(ld, st, "SQLDriverConnect")
        fn === nothing && return false
        connection_in = push!(copy(driver_string), 0x00)
        connection_out = zeros(SQLCHAR, 1025)   # completed driver string
        connection_out_len = Ref{SQLSMALLINT}(0)
        rc = @ccall gc_safe = true $fn(
            hdbc::SQLHANDLE, C_NULL::Ptr{Cvoid}, connection_in::Ptr{SQLCHAR},
            SQL_NTS::SQLSMALLINT, connection_out::Ptr{SQLCHAR},
            SQLSMALLINT(1024)::SQLSMALLINT, connection_out_len::Ref{SQLSMALLINT},
            SQL_DRIVER_NOPROMPT::SQLUSMALLINT
        )::SQLRETURN
    else
        fn = odbc_symbol(ld, st, "SQLConnect")
        fn === nothing && return false
        cuid = uid === nothing ? UInt8[] : push!(copy(uid), 0x00)
        cpwd = pwd === nothing ? UInt8[] : push!(copy(pwd), 0x00)
        rc = GC.@preserve dsource cuid cpwd @ccall gc_safe = true $fn(
            hdbc::SQLHANDLE,
            pointer(dsource)::Ptr{SQLCHAR},
            SQL_NTS::SQLSMALLINT,
            (uid === nothing ? nullstr : pointer(cuid))::Ptr{SQLCHAR},
            SQL_NTS::SQLSMALLINT,
            (pwd === nothing ? nullstr : pointer(cpwd))::Ptr{SQLCHAR}, SQL_NTS::SQLSMALLINT
        )::SQLRETURN
    end
    if rc == SQL_ERROR
        odbc_report(ld, st, henv, hdbc, nohandle, rc)
        _odbc_free_connect(ld, st, hdbc)
        return false
    end
    if rc != SQL_SUCCESS && !silent &&
        !odbc_report(ld, st, henv, hdbc, nohandle, rc)
        _odbc_free_connect(ld, st, hdbc)
        return false
    end

    cn = alloc_connection(ld, st, alias, dsn)
    if cn === nothing
        _odbc_free_connect(ld, st, hdbc)
        return false
    end
    silent && odbc_set(cn, CTX_SILENT)

    cn.encoding = encoding
    cn.rep_flag = enc_to_rep(encoding)
    cn.hdbc = hdbc

    if !unify_connection(ld, cid, cn)
        _odbc_free_connect(ld, st, hdbc)
        free_connection(ld, st, cn)
        return false
    end

    odbc_debugging(st, 3) &&
        _odbc_sdprintf(ld, "Processing $nafter `after' options\n")
    for i in 0:(nafter - 1)
        if !odbc_set_connection(ld, st, cn, after_open + i)
            _odbc_free_connect(ld, st, hdbc)
            free_connection(ld, st, cn)
            return false
        end
    end

    return true
end

# The values of unixODBC's sql.h and sqlext.h that the connection predicates use.
const SQL_ACTIVE_STATEMENTS = SQLUSMALLINT(1)
const SQL_DRIVER_NAME = SQLUSMALLINT(6)
const SQL_DRIVER_VER = SQLUSMALLINT(7)
const SQL_DATABASE_NAME = SQLUSMALLINT(16)
const SQL_DBMS_NAME = SQLUSMALLINT(17)
const SQL_DBMS_VER = SQLUSMALLINT(18)
const SQL_MAX_QUALIFIER_NAME_LEN = SQLUSMALLINT(34)
const SQL_DRIVER_ODBC_VER = SQLUSMALLINT(77)
const SQL_COMMIT = SQLUSMALLINT(0)
const SQL_ROLLBACK = SQLUSMALLINT(1)

# PORT: odbc.c pl_odbc_disconnect
"`odbc_disconnect/1`; false with the error raised (odbc.c)."
function pl_odbc_disconnect(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t
)::Bool where {T}
    cn = get_connection(ld, st, conn)
    cn === nothing && return false

    disconnect = odbc_symbol(ld, st, "SQLDisconnect")     # disconnect from the data source
    disconnect === nothing && return false
    rc = @ccall gc_safe = true $disconnect(cn.hdbc::SQLHANDLE)::SQLRETURN
    rc == SQL_SUCCESS || return odbc_report(ld, st, st.henv, cn.hdbc, C_NULL, rc)
    free = odbc_symbol(ld, st, "SQLFreeConnect")          # free the connection handle
    free === nothing && return false
    rc = @ccall gc_safe = true $free(cn.hdbc::SQLHANDLE)::SQLRETURN
    rc == SQL_SUCCESS || return odbc_report(ld, st, st.henv, cn.hdbc, C_NULL, rc)
    free_connection(ld, st, cn)

    return true
end

# PORT: odbc.c add_cid_dsn_pair
"Add `Cid-DSN` of `cn` to the open list at `list` (odbc.c)."
function add_cid_dsn_pair(
    ld::PL_local_data{T}, list::term_t, cn::odbc_connection{T}
)::Bool where {T}
    cnterm = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)

    if PL_unify_list(ld, list, head, list) &&
        unify_connection(ld, cnterm, cn) &&
        PL_unify_term(
            _query_gd(ld), ld, head,
            PL_FUNCTOR, _odbc_functor(ld, :-, 2),
            PL_TERM, cnterm,
            PL_ATOM, cn.dsn::T
        )
        PL_reset_term_refs(ld, cnterm)
        return true
    end

    return false
end

# PORT: odbc.c odbc_current_connections
"`'\$odbc_current_connection'/3`: the `Cid-DSN` pairs that match `cid` and `dsn` (odbc.c)."
function odbc_current_connections(
    ld::PL_local_data{T}, st::odbc_state{T}, cid::term_t, dsn::term_t, pairs::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, pairs)
    dsn_a = PL_get_atom(ld, dsn)

    if !PL_is_variable(ld, cid)
        cn = get_connection(ld, st, cid)
        if cn !== nothing &&
            (dsn_a === nothing || sym_key(cn.dsn::T) == sym_key(dsn_a))
            return add_cid_dsn_pair(ld, tail, cn) && PL_unify_nil(ld, tail)
        end
        return false
    end

    lock(st.mutex)
    cn = st.connections
    while cn !== nothing
        if dsn_a === nothing || sym_key(cn.dsn::T) == sym_key(dsn_a)
            if !add_cid_dsn_pair(ld, tail, cn)
                unlock(st.mutex)
                return false
            end
        end
        cn = cn.next
    end
    unlock(st.mutex)

    return PL_unify_nil(ld, tail)
end

# PORT: odbc.c pl_odbc_set_connection
"`odbc_set_connection/2` (odbc.c)."
function pl_odbc_set_connection(
    ld::PL_local_data{T}, st::odbc_state{T}, con::term_t, option::term_t
)::Bool where {T}
    cn = get_connection(ld, st, con)
    cn === nothing && return false

    return odbc_set_connection(ld, st, cn, option)
end

# PORT: odbc.c conn_option
# DIVERGES: the C's enum `type` is a symbol; the C caches `PL_new_functor(name, 1)` in the entry, here it is made
# where used (2).
"One property that `odbc_get_connection/2` answers."
struct conn_option
    name::String
    id::SQLUSMALLINT
    type::Symbol                            # :text, :sword or :ioenc
end

# PORT: odbc.c conn_option_list
"The properties of a connection, in the order they are answered."
const conn_option_list = (
    conn_option("database_name", SQL_DATABASE_NAME, :text),
    conn_option("dbms_name", SQL_DBMS_NAME, :text),
    conn_option("dbms_version", SQL_DBMS_VER, :text),
    conn_option("driver_name", SQL_DRIVER_NAME, :text),
    conn_option("driver_odbc_version", SQL_DRIVER_ODBC_VER, :text),
    conn_option("driver_version", SQL_DRIVER_VER, :text),
    conn_option("active_statements", SQL_ACTIVE_STATEMENTS, :sword),
    conn_option("encoding", SQLUSMALLINT(0), :ioenc)
)

# PORT: odbc.c odbc_get_connection
# DIVERGES: the state of a redo is the 1-based index into `conn_option_list` of the next property, where the C's is the
# address of the entry.
"`odbc_get_connection/2`, nondeterministic over `conn_option_list` (odbc.c)."
function odbc_get_connection(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, option::term_t,
    h::control_t{T}
)::foreign_t where {T}
    f = nothing                             # (name, arity); `nothing` is the C's 0
    i = 1
    call = PL_foreign_control(h)
    if call == FRG_FIRST_CALL
        cn = get_connection(ld, st, conn)
        cn === nothing && return FFALSE
        f = PL_get_functor(ld, option)
        if f === nothing && !PL_is_variable(ld, option)
            odbc_type_error(ld, option, "odbc_option")
            return FFALSE
        end
    elseif call == FRG_REDO
        cn = get_connection(ld, st, conn)
        cn === nothing && return FFALSE
        i = PL_foreign_context_address(h)
    else                                    # PL_PRUNED
        return FTRUE
    end

    val = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)

    while i <= length(conn_option_list)
        opt = conn_option_list[i]
        i += 1
        if f !== nothing &&
            !(f[2] == 1 && sym_key(f[1]) == sym_key(mk_sym(T, Symbol(opt.name))))
            continue
        end
        f === nothing || _PL_get_arg(ld, 1, option, a)

        if opt.type === :ioenc
            put_encoding(ld, val, cn.encoding)
        else
            fn = odbc_symbol(ld, st, "SQLGetInfo")
            fn === nothing && return FFALSE
            buf = zeros(UInt8, 256)
            len = Ref{SQLSMALLINT}(0)
            rc = @ccall gc_safe = true $fn(
                cn.hdbc::SQLHANDLE, opt.id::SQLUSMALLINT, buf::Ptr{UInt8},
                length(buf)::SQLSMALLINT, len::Ref{SQLSMALLINT}
            )::SQLRETURN
            if rc != SQL_SUCCESS
                f === nothing && continue
                return odbc_report(ld, st, st.henv, cn.hdbc, C_NULL, rc) ? FTRUE : FFALSE
            end
            if opt.type === :text
                n = clamp(Int(len[]), 0, length(buf))       # the bytes `buf` holds
                PL_put_atom_nchars(ld, val, n, buf[1:n])
            else                                            # sword
                v = reinterpret(SQLSMALLINT, buf[1:2])[1]
                PL_put_integer(ld, val, Int(v)) || return FFALSE
            end
        end

        f === nothing || return PL_unify(ld, a, val) ? FTRUE : FFALSE

        PL_unify_term(
            _query_gd(ld), ld, option,
            PL_FUNCTOR, _odbc_functor(ld, Symbol(opt.name), 1),
            PL_TERM, val
        ) || return FFALSE

        return i <= length(conn_option_list) ? PL_retry_address(i) : FTRUE
    end

    f === nothing || odbc_domain_error(ld, option, "odbc_option")

    return FFALSE
end

# PORT: odbc.c odbc_end_transaction
"`odbc_end_transaction/2`; false with the error raised (odbc.c)."
function odbc_end_transaction(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, action::term_t
)::Bool where {T}
    cn = get_connection(ld, st, conn)
    cn === nothing && return false

    a = PL_get_atom(ld, action)
    a === nothing && return odbc_type_error(ld, action, "atom")
    if _odbc_is(ld, a, :commit)
        opt = SQL_COMMIT
    elseif _odbc_is(ld, a, :rollback)
        opt = SQL_ROLLBACK
    else
        return odbc_domain_error(ld, action, "transaction")
    end

    fn = odbc_symbol(ld, st, "SQLTransact")
    fn === nothing && return false
    rc = @ccall gc_safe = true $fn(
        st.henv::SQLHANDLE, cn.hdbc::SQLHANDLE, opt::SQLUSMALLINT
    )::SQLRETURN
    rc == SQL_SUCCESS || return odbc_report(ld, st, st.henv, cn.hdbc, C_NULL, rc)

    return true
end

# The values of unixODBC's sql.h and sqlext.h that the statement functions use.
const SQL_CLOSE = SQLUSMALLINT(0)
const SQL_DROP = SQLUSMALLINT(1)
const SQL_PARAM_INPUT = SQLSMALLINT(1)
const SQL_LEN_DATA_AT_EXEC_0 = SQLLEN(-100)                   # SQL_LEN_DATA_AT_EXEC(0)
const SQL_C_CHAR = SQLSMALLINT(1)
const SQL_C_WCHAR = SQLSMALLINT(-8)
const SQL_C_BINARY = SQLSMALLINT(-2)
const SQL_C_DOUBLE = SQLSMALLINT(8)
const SQL_C_DATE = SQLSMALLINT(9)
const SQL_C_TIME = SQLSMALLINT(10)
const SQL_C_TIMESTAMP = SQLSMALLINT(11)
const SQL_C_TYPE_DATE = SQLSMALLINT(91)
const SQL_C_TYPE_TIME = SQLSMALLINT(92)
const SQL_C_SLONG = SQLSMALLINT(-16)
const SQL_C_SBIGINT = SQLSMALLINT(-25)

# ORIGINAL: the C's test `ctxt->result`. The functor of the row is set where the C allocates the columns, also for
# `types([])`: a block of no columns, which is not NULL.
"Were the columns of the result of `ctxt` allocated?"
_odbc_has_result(ctxt::odbc_context)::Bool = ctxt.db_row != 0 || !isempty(ctxt.result)

# PORT: odbc.c new_context
"A statement on the connection `cn`; `nothing` when the driver refuses it (odbc.c)."
function new_context(
    ld::PL_local_data{T}, st::odbc_state{T}, cn::odbc_connection{T}
)::Union{Nothing, odbc_context{T}} where {T}
    fn = odbc_symbol(ld, st, "SQLAllocStmt")
    fn === nothing && return nothing
    hstmt = Ref{SQLHANDLE}(C_NULL)
    rc = @ccall gc_safe = true $fn(cn.hdbc::SQLHANDLE, hstmt::Ref{SQLHANDLE})::SQLRETURN
    if rc != SQL_SUCCESS
        odbc_report(ld, st, st.henv, cn.hdbc, C_NULL, rc)
        return nothing
    end
    ctxt = odbc_context{T}(
        CTX_MAGIC, cn, st.henv, hstmt[], SQL_SUCCESS, odbc_parameter{T}[],
        odbc_parameter{T}[], SQLSMALLINT(0), SQLSMALLINT(0), word(0), SQLINTEGER(0),
        SQLWCHAR[], UInt8[], 0, cn.flags, cn.null, nothing, cn.max_nogetdata, nothing, 0
    )
    st.statistics.statements_created += 1

    return ctxt
end

# PORT: odbc.c unmark_and_close_context
"Forget that this thread executes `ctxt`, then close it (odbc.c)."
function unmark_and_close_context(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}
)::Nothing where {T}
    self = PL_thread_self(ld)

    lock(st.context_mutex)
    odbc_clear(ctxt, CTX_EXECUTING)
    if 0 <= self < length(st.executing_contexts)
        st.executing_contexts[self + 1] = nothing
    end
    unlock(st.context_mutex)
    close_context(ld, st, ctxt)
    return nothing
end

# PORT: odbc.c close_context
"Close the cursor of a persistent statement, else free the statement (odbc.c)."
function close_context(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}
)::Nothing where {T}
    odbc_clear(ctxt, CTX_INUSE)

    if ctxt.flags & CTX_PERSISTENT != 0
        if ctxt.hstmt != C_NULL
            fn = odbc_symbol(ld, st, "SQLFreeStmt")
            fn === nothing && return nothing
            ctxt.rc = @ccall gc_safe = true $fn(
                ctxt.hstmt::SQLHANDLE, SQL_CLOSE::SQLUSMALLINT
            )::SQLRETURN
            ctxt.rc == SQL_ERROR && report_status(ld, st, ctxt)
        end
    else
        free_context(ld, st, ctxt)
    end
    return nothing
end

# PORT: odbc.c free_parameters
"Release the buffers and atoms of the first `n` of `params` (odbc.c)."
function free_parameters(
    ld::PL_local_data{T}, n::Int, params::Vector{odbc_parameter{T}}
)::Nothing where {T}
    for i in 1:min(n, length(params))
        p = params[i]
        if p.ptr_value != C_NULL && p.ptr_value != Ptr{Cvoid}(pointer(p.buf)) &&
            p.len_value != SQL_LEN_DATA_AT_EXEC_0          # using SQLPutData()
            Libc.free(p.ptr_value)
        end
        table = p.source_table
        table === nothing || PL_unregister_atom(ld, table)
        column = p.source_column
        column === nothing || PL_unregister_atom(ld, column)
    end
    return nothing
end

# PORT: odbc.c free_context
# DIVERGES: the statement text is a vector, which has no memory of its own to free (CTX_SQLMALLOCED).
"Drop the statement and everything `ctx` owns (odbc.c)."
function free_context(
    ld::PL_local_data{T}, st::odbc_state{T}, ctx::odbc_context{T}
)::Nothing where {T}
    if ctx.magic != CTX_MAGIC
        address = string(UInt(pointer_from_objref(ctx)); base=16)
        what = if ctx.magic == CTX_FREEMAGIC
            "ODBC: Trying to free context twice: 0x$address\n"
        else
            "ODBC: Trying to free non-context: 0x$address\n"
        end
        s = Serror(ld)
        _fli_stream_text(s, what)                           # Sdprintf(...)
        s === nothing || Sflush(s)
        return nothing
    end

    ctx.magic = CTX_FREEMAGIC
    @lock st.context_mutex delete!(st.statements, ctx.id)   # (4): other threads prepare too

    if ctx.hstmt != C_NULL
        fn = odbc_symbol(ld, st, "SQLFreeStmt")
        if fn !== nothing
            ctx.rc = @ccall gc_safe = true $fn(
                ctx.hstmt::SQLHANDLE, SQL_DROP::SQLUSMALLINT
            )::SQLRETURN
            ctx.rc == SQL_ERROR && report_status(ld, st, ctx)
        end
    end

    free_parameters(ld, Int(ctx.NumCols), ctx.result)
    free_parameters(ld, Int(ctx.NumParams), ctx.params)
    odbc_ison(ctx, CTX_OWNNULL) && free_nulldef(ld, ctx.null)
    ctx.findall === nothing || free_findall(ld, ctx.findall)

    st.statistics.statements_freed += 1
    return nothing
end

# ORIGINAL: the `memcpy` of one `parameter` of `clone_context`: the copy has its own indicator and small buffer.
# DIVERGES: the C (odbc.c 2162-2272) copies `ptr_value` and the two source atoms as they are. Here a copy has no value
# buffer until `clone_context` gives it one, and holds its own reference to each atom, so that `free_parameters` of the
# statement and of its clone, finished or not, each give back what they own, once. The answers of the predicates are the
# same. The number of a parameter that goes by SQLPutData (it stands in `ptr_value`) is no buffer and is copied.
function _odbc_copy_parameter(
    ld::PL_local_data{T}, p::odbc_parameter{T}
)::odbc_parameter{T} where {T}
    table = p.source_table
    table === nothing || PL_register_atom(ld, table)
    column = p.source_column
    column === nothing || PL_register_atom(ld, column)
    ptr_value = p.len_value == SQL_LEN_DATA_AT_EXEC_0 ? p.ptr_value : Ptr{Cvoid}(C_NULL)
    return odbc_parameter{T}(
        p.cTypeID, p.plTypeID, p.sqlTypeID, p.scale, ptr_value,
        Ref{SQLLEN}(p.length_ind[]), p.len_value, p.put_data, p.source_table,
        p.source_column, copy(p.buf)
    )
end

# PORT: odbc.c clone_context
"A copy of the statement `in`, so it can run twice at once; `nothing` on an error (odbc.c)."
function clone_context(
    ld::PL_local_data{T}, st::odbc_state{T}, in::odbc_context{T}
)::Union{Nothing, odbc_context{T}} where {T}
    new = new_context(ld, st, in.connection)
    new === nothing && return nothing
    # copy SQL statement
    new.sqllen = in.sqllen
    new.char_width = in.char_width
    new.sqltext_w = copy(in.sqltext_w)
    new.sqltext_a = copy(in.sqltext_a)
    odbc_set(new, CTX_SQLMALLOCED)

    # Prepare the statement
    if new.char_width == 1
        prepare = odbc_symbol(ld, st, "SQLPrepareA")
        prepare === nothing && return nothing
        new.rc = @ccall gc_safe = true $prepare(
            new.hstmt::SQLHANDLE, new.sqltext_a::Ptr{SQLCHAR}, new.sqllen::SQLINTEGER
        )::SQLRETURN
    else
        prepare = odbc_symbol(ld, st, "SQLPrepareW")
        prepare === nothing && return nothing
        new.rc = @ccall gc_safe = true $prepare(
            new.hstmt::SQLHANDLE, new.sqltext_w::Ptr{SQLWCHAR}, new.sqllen::SQLINTEGER
        )::SQLRETURN
    end
    if !report_status(ld, st, new)
        close_context(ld, st, new)
        return nothing
    end

    # Copy parameter declarations
    new.NumParams = in.NumParams
    if new.NumParams > 0
        new.params = odbc_parameter{T}[
            _odbc_copy_parameter(ld, in.params[i]) for i in 1:Int(new.NumParams)
        ]
        bind = odbc_symbol(ld, st, "SQLBindParameter")
        bind === nothing && return nothing

        for (pn, p) in enumerate(new.params)
            vlenptr = Ptr{SQLLEN}(C_NULL)
            c = p.cTypeID

            if c == SQL_C_CHAR || c == SQL_C_WCHAR || c == SQL_C_BINARY
                # with `length_ind` 0 the data goes by SQLPutData and `ptr_value` holds an index
                if p.length_ind[] != 0
                    p.ptr_value = Libc.malloc((p.length_ind[] + 1) % Csize_t)
                    p.ptr_value == C_NULL && return nothing
                end
                vlenptr = Ptr{SQLLEN}(
                    pointer_from_objref(p) +
                    fieldoffset(
                        odbc_parameter{T},
                        Base.fieldindex(odbc_parameter{T}, :len_value)
                    )
                )
            elseif c == SQL_C_DATE || c == SQL_C_TYPE_DATE || c == SQL_C_TIME ||
                c == SQL_C_TYPE_TIME || c == SQL_C_TIMESTAMP
                p.ptr_value = Libc.malloc(p.len_value % Csize_t)
                p.ptr_value == C_NULL && return nothing
            elseif c == SQL_C_SLONG || c == SQL_C_SBIGINT || c == SQL_C_DOUBLE
                p.ptr_value = Ptr{Cvoid}(pointer(p.buf))
            end

            new.rc = GC.@preserve p @ccall gc_safe = true $bind(
                new.hstmt::SQLHANDLE, pn::SQLUSMALLINT, SQL_PARAM_INPUT::SQLSMALLINT,
                p.cTypeID::SQLSMALLINT, p.sqlTypeID::SQLSMALLINT,
                (p.length_ind[] % SQLULEN)::SQLULEN, p.scale::SQLSMALLINT,
                p.ptr_value::Ptr{Cvoid}, 0::SQLLEN, vlenptr::Ptr{SQLLEN}
            )::SQLRETURN
            if !report_status(ld, st, new)
                close_context(ld, st, new)
                return nothing
            end
        end
    end

    # Copy result columns
    new.db_row = in.db_row                                  # the row/N functor

    if _odbc_has_result(in)
        new.NumCols = in.NumCols
        new.result = odbc_parameter{T}[
            _odbc_copy_parameter(ld, in.result[i]) for i in 1:Int(in.NumCols)
        ]

        if odbc_ison(in, CTX_BOUND)
            bindcol = odbc_symbol(ld, st, "SQLBindCol")
            bindcol === nothing && return nothing

            for (i, p) in enumerate(new.result)
                if p.len_value > PARAM_BUFSIZE
                    p.ptr_value = Libc.malloc(p.len_value % Csize_t)
                    p.ptr_value == C_NULL && return nothing
                else
                    p.ptr_value = Ptr{Cvoid}(pointer(p.buf))
                end

                new.rc = @ccall gc_safe = true $bindcol(
                    new.hstmt::SQLHANDLE, i::SQLUSMALLINT, p.cTypeID::SQLSMALLINT,
                    p.ptr_value::Ptr{Cvoid}, p.len_value::SQLLEN, p.length_ind::Ref{SQLLEN}
                )::SQLRETURN
                if !report_status(ld, st, new)
                    close_context(ld, st, new)
                    return nothing
                end
            end

            odbc_set(new, CTX_BOUND)
        end
    end

    new.null = clone_nulldef(in.null)
    new.findall = clone_findall(in.findall)

    return new
end

# PORT: odbc.c get_sql_text
# SYNC: 10.1.21 0bf7917
# DIVERGES: (3); the text is a vector that ends in a NUL, as the C's malloced string does.
"Take the statement of `ctxt` from `tquery`, text or `Format-Args`; false with the error raised (odbc.c)."
function get_sql_text(
    ld::PL_local_data{T}, ctxt::odbc_context{T}, tquery::term_t
)::Bool where {T}
    if PL_is_functor(ld, tquery, mk_sym(T, :-), 2)
        formatted_string(ld, ctxt, tquery) || return false
    elseif ctxt.connection.encoding == ENC_SQLWCHAR
        ws = PL_get_wchars(ld, tquery, UInt32(CVT_ATOM | CVT_STRING))
        ws === nothing && return odbc_type_error(ld, tquery, "atom_or_format")
        ctxt.sqltext_w = odbc_utf16_encode(ws)
        odbc_set(ctxt, CTX_SQLMALLOCED)
        ctxt.sqllen = SQLINTEGER(odbc_utf16_units(ws))
        ctxt.char_width = sizeof(SQLWCHAR)
    else
        rep = ctxt.connection.rep_flag
        r = PL_get_nchars(ld, tquery, UInt32(CVT_ATOM | CVT_STRING | rep))
        r === nothing && return odbc_type_error(ld, tquery, "atom_or_format")
        qlen, text = r
        a = text[1:qlen]
        push!(a, 0x00)
        ctxt.sqltext_a = a
        ctxt.sqllen = SQLINTEGER(qlen)
        ctxt.char_width = sizeof(SQLCHAR)
        odbc_set(ctxt, CTX_SQLMALLOCED)
    end

    return true
end

# PORT: odbc.c max_qualifier_length
"`SQL_MAX_QUALIFIER_NAME_LEN` of `cn`, asked once; 0 is unknown, -1 an error (odbc.c)."
function max_qualifier_length(
    ld::PL_local_data{T}, st::odbc_state{T}, cn::odbc_connection{T}
)::Int where {T}
    if !odbc_ison(cn, CTX_GOT_QLEN)
        fn = odbc_symbol(ld, st, "SQLGetInfo")
        fn === nothing && return -1
        len = Ref{SQLUSMALLINT}(0)
        plen = Ref{SQLSMALLINT}(0)
        rc = @ccall gc_safe = true $fn(
            cn.hdbc::SQLHANDLE, SQL_MAX_QUALIFIER_NAME_LEN::SQLUSMALLINT,
            len::Ref{SQLUSMALLINT}, sizeof(SQLUSMALLINT)::SQLSMALLINT,
            plen::Ref{SQLSMALLINT}
        )::SQLRETURN
        if rc == SQL_SUCCESS
            cn.max_qualifier_length = Int(len[])            # 0: unknown
        else
            odbc_report(ld, st, st.henv, cn.hdbc, C_NULL, rc)
            cn.max_qualifier_length = -1
        end

        odbc_set(cn, CTX_GOT_QLEN)
    end

    return cn.max_qualifier_length
end
