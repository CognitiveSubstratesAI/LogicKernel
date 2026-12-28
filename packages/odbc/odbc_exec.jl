# UPSTREAM: swipl-devel packages/odbc/odbc.c @ 86c46b486439
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2025, University of Amsterdam,
#            VU University Amsterdam, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/odbc C port (Phase 1)
#
# S13ODBC4: statement execution (prepare_result to odbc_free_statement), after odbc.jl, whose header holds the
# differences cited by number. Parameter binding and the conversion of column values are in odbc_data.jl (S13ODBC5).

# No upstream twin: the values of the sql.h and sqlext.h names, as unixODBC declares them.
const SQL_CHAR = SQLSMALLINT(1)
const SQL_NUMERIC = SQLSMALLINT(2)
const SQL_DECIMAL = SQLSMALLINT(3)
const SQL_INTEGER = SQLSMALLINT(4)
const SQL_SMALLINT = SQLSMALLINT(5)
const SQL_FLOAT = SQLSMALLINT(6)
const SQL_REAL = SQLSMALLINT(7)
const SQL_DOUBLE = SQLSMALLINT(8)
const SQL_DATE = SQLSMALLINT(9)
const SQL_TIME = SQLSMALLINT(10)
const SQL_TIMESTAMP = SQLSMALLINT(11)
const SQL_TYPE_DATE = SQLSMALLINT(91)         # sql.h (ODBC 3): the SQL_DATE, SQL_TIME and
const SQL_TYPE_TIME = SQLSMALLINT(92)         # SQL_TIMESTAMP of ODBC 3 drivers
const SQL_TYPE_TIMESTAMP = SQLSMALLINT(93)
const SQL_VARCHAR = SQLSMALLINT(12)
const SQL_LONGVARCHAR = SQLSMALLINT(-1)
const SQL_BINARY = SQLSMALLINT(-2)
const SQL_VARBINARY = SQLSMALLINT(-3)
const SQL_LONGVARBINARY = SQLSMALLINT(-4)
const SQL_BIGINT = SQLSMALLINT(-5)
const SQL_TINYINT = SQLSMALLINT(-6)
const SQL_BIT = SQLSMALLINT(-7)
const SQL_WCHAR = SQLSMALLINT(-8)
const SQL_WVARCHAR = SQLSMALLINT(-9)
const SQL_WLONGVARCHAR = SQLSMALLINT(-10)
const SQL_COLUMN_TABLE_NAME = SQLUSMALLINT(15)

# PORT: odbc.c odbc_malloc
# DIVERGES: (1). `C_NULL` where the C returns NULL, after the resource error.
"`bytes` of memory, or `C_NULL` with a memory resource error raised (odbc.c)."
function odbc_malloc(ld::PL_local_data, bytes::Int)::Ptr{Cvoid}
    ptr = Libc.malloc(bytes % Csize_t)
    ptr == C_NULL && PL_resource_error(ld, "memory")
    return ptr
end

# ORIGINAL: one `parameter` of the `memset(..., 0, ...)` of the C.
"A parameter or column description with every field zero."
function _odbc_new_parameter(::PL_local_data{T})::odbc_parameter{T} where {T}
    return odbc_parameter{T}(
        SQLSMALLINT(0), SQLSMALLINT(0), SQLSMALLINT(0), SQLSMALLINT(0), C_NULL,
        Ref{SQLLEN}(0), SQLLEN(0), term_t(0), nothing, nothing,
        zeros(UInt8, PARAM_BUFSIZE)
    )
end

# ORIGINAL: `PL_new_atom_nchars` returns a registered atom, which `free_parameters` releases.
function _odbc_name_atom(
    ld::PL_local_data{T}, len::Int, name::Vector{UInt8}
)::T where {T}
    a = PL_new_atom_nchars(ld, clamp(len, 0, length(name)), name)
    PL_register_atom(ld, a)
    return a
end

# ORIGINAL: the label `use_sql_get_data` of prepare_result.
"Leave column `i` unbound: its value is read with SQLGetData()."
function _odbc_use_sql_get_data(
    ld::PL_local_data, st::odbc_state, p::odbc_parameter, i::Int
)::Nothing
    odbc_debugging(st, 2) &&
        _odbc_sdprintf(ld, "Wide SQL_LONGVAR* column $i: using SQLGetData()\n")
    p.ptr_value = C_NULL
    return nothing
end

# PORT: odbc.c prepare_result
# DIVERGES: (1), (2). Whether `result` is NULL is asked with `_odbc_has_result`.
"Describe and bind the columns of the result of the statement (odbc.c)."
function prepare_result(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}
)::Bool where {T}
    numcols = odbc_symbol(ld, st, "SQLNumResultCols")
    numcols === nothing && return false
    ncolref = Ref{SQLSMALLINT}(0)
    @ccall gc_safe = true $numcols(
        ctxt.hstmt::SQLHANDLE, ncolref::Ref{SQLSMALLINT}
    )::SQLRETURN
    ncol = ncolref[]
    ncol == 0 && return true                                # no results

    if _odbc_has_result(ctxt)                                # specified types
        ncol != ctxt.NumCols &&                             # TBD: exception
            return PL_warning(_query_gd(ld), ld, "# columns mismatch")
    else
        ctxt.NumCols = ncol
        ctxt.db_row = PL_new_functor(ld, mk_sym(T, :row), Int(ncol))
        ctxt.result = odbc_parameter{T}[_odbc_new_parameter(ld) for _ in 1:Int(ncol)]
    end

    describe = odbc_symbol(ld, st, "SQLDescribeCol")
    describe === nothing && return false
    bindcol = odbc_symbol(ld, st, "SQLBindCol")
    bindcol === nothing && return false

    nameBuffer = zeros(UInt8, NameBufferLength)
    for i in 1:Int(ctxt.NumCols)
        ptr_result = ctxt.result[i]
        nameLength = Ref{SQLSMALLINT}(0)
        dataType = Ref{SQLSMALLINT}(0)
        columnSizeRef = Ref{SQLULEN}(0)
        decimalDigits = Ref{SQLSMALLINT}(0)
        nullable = Ref{SQLSMALLINT}(0)
        @ccall gc_safe = true $describe(
            ctxt.hstmt::SQLHANDLE, i::SQLUSMALLINT, nameBuffer::Ptr{SQLCHAR},
            NameBufferLength::SQLSMALLINT, nameLength::Ref{SQLSMALLINT},
            dataType::Ref{SQLSMALLINT}, columnSizeRef::Ref{SQLULEN},
            decimalDigits::Ref{SQLSMALLINT}, nullable::Ref{SQLSMALLINT}
        )::SQLRETURN
        columnSize = columnSizeRef[]

        if odbc_ison(ctxt, CTX_SOURCE)
            ival = Ref{SQLLEN}(0)
            ptr_result.source_column = _odbc_name_atom(ld, Int(nameLength[]), nameBuffer)
            attributes = odbc_symbol(ld, st, "SQLColAttributes")
            attributes === nothing && return false
            ctxt.rc = @ccall gc_safe = true $attributes(
                ctxt.hstmt::SQLHANDLE, i::SQLUSMALLINT,
                SQL_COLUMN_TABLE_NAME::SQLUSMALLINT, nameBuffer::Ptr{SQLCHAR},
                NameBufferLength::SQLSMALLINT, nameLength::Ref{SQLSMALLINT},
                ival::Ref{SQLLEN}
            )::SQLRETURN
            if ctxt.rc == SQL_SUCCESS
                ptr_result.source_table = _odbc_name_atom(ld, Int(nameLength[]), nameBuffer)
            else
                report_status(ld, st, ctxt) || return false     # TBD: May close ctxt
                empty_atom = mk_sym(T, Symbol(""))              # ATOM_
                ptr_result.source_table = empty_atom
                PL_register_atom(ld, empty_atom)
            end
        end

        ptr_result.sqlTypeID = dataType[]
        ptr_result.cTypeID = CvtSqlToCType(
            ld, st, ctxt, dataType[], ptr_result.plTypeID
        )
        if ptr_result.cTypeID == CVNERR
            free_context(ld, st, ctxt)
            return PL_warning(
                _query_gd(ld), ld, "odbc_query/2: column type not managed"
            )
        end

        odbc_debugging(st, 1) && _odbc_sdprintf(
            ld,
            string(
                "prepare_result(): column ", i, ", sqlTypeID = ", ptr_result.sqlTypeID,
                " (", sql_type_name(ptr_result.sqlTypeID), "), cTypeID = ",
                ptr_result.cTypeID, " (", sql_c_type_name(ptr_result.cTypeID),
                "), columnSize = ", columnSize, "\n"
            )
        )

        bind = false                                        # goto bind
        if odbc_ison(ctxt, CTX_TABLES) &&
            (ptr_result.sqlTypeID == SQL_LONGVARCHAR ||
            ptr_result.sqlTypeID == SQL_VARCHAR)
            qlen = max_qualifier_length(ld, st, ctxt.connection)
            if qlen > 0
                ptr_result.len_value = qlen + 1             # play safe
                bind = true
            elseif qlen < 0                                 # error getting it
                return false
            end
        end

        if !bind && (
            ptr_result.sqlTypeID == SQL_LONGVARCHAR ||
            ptr_result.sqlTypeID == SQL_LONGVARBINARY
        )
            if columnSize > ctxt.max_nogetdata || columnSize == 0
                _odbc_use_sql_get_data(ld, st, ptr_result, i)
                continue
            end
            ptr_result.len_value = (columnSize + 1) % SQLLEN
            bind = true
        end

        if !bind
            c = ptr_result.cTypeID
            if c == SQL_C_CHAR || c == SQL_C_BINARY
                if c == SQL_C_CHAR
                    if columnSize == 0
                        _odbc_use_sql_get_data(ld, st, ptr_result, i)
                        continue
                    end
                    columnSize += 2                         # decimal dot and '-' sign
                end
                if columnSize > ctxt.max_nogetdata || columnSize == 0
                    _odbc_use_sql_get_data(ld, st, ptr_result, i)
                    continue
                end
                ptr_result.len_value =
                    (
                        (columnSize + 1) *
                        (ctxt.connection.encoding == ENC_UTF8 ? 4 : 1)
                    ) % SQLLEN
            elseif c == SQL_C_WCHAR
                if columnSize > ctxt.max_nogetdata || columnSize == 0
                    _odbc_use_sql_get_data(ld, st, ptr_result, i)
                    continue
                end
                ptr_result.len_value = (sizeof(Cwchar_t) * (columnSize + 1)) % SQLLEN
            elseif c == SQL_C_SLONG
                ptr_result.len_value = sizeof(SQLINTEGER)
            elseif c == SQL_C_SBIGINT
                ptr_result.len_value = sizeof(Int64)        # SQLBIGINT
            elseif c == SQL_C_DOUBLE
                ptr_result.len_value = sizeof(Float64)      # SQLDOUBLE
            elseif c == SQL_C_TYPE_DATE
                ptr_result.len_value = 6                    # DATE_STRUCT
            elseif c == SQL_C_TYPE_TIME
                ptr_result.len_value = 6                    # TIME_STRUCT
            elseif c == SQL_C_TIMESTAMP
                ptr_result.len_value = 16                   # SQL_TIMESTAMP_STRUCT
            else
                _odbc_sdprintf(ld, "Oops: odbc.c: cTypeID = $(Int(c))\n")
                return false                                # assert(0)
            end
        end

        if ptr_result.len_value <= PARAM_BUFSIZE
            ptr_result.ptr_value = Ptr{Cvoid}(pointer(ptr_result.buf))
        else
            ptr_result.ptr_value = odbc_malloc(ld, Int(ptr_result.len_value))
            ptr_result.ptr_value == C_NULL && return false
        end

        ctxt.rc = GC.@preserve ptr_result @ccall gc_safe = true $bindcol(
            ctxt.hstmt::SQLHANDLE, i::SQLUSMALLINT, ptr_result.cTypeID::SQLSMALLINT,
            ptr_result.ptr_value::Ptr{Cvoid}, ptr_result.len_value::SQLLEN,
            ptr_result.length_ind::Ref{SQLLEN}
        )::SQLRETURN
        report_status(ld, st, ctxt) || return false
    end

    return true
end

#                  ******************************
#                  *        STATEMENT IDS       *
#                  ******************************

# ORIGINAL: the address of a context, which the C keeps in `$odbc_statement/1` and as the state of a retry; (4).
"The number of the statement `ctxt`, given to it on the first call."
function _odbc_statement_id(st::odbc_state{T}, ctxt::odbc_context{T})::Int where {T}
    lock(st.context_mutex)
    if ctxt.id == 0
        st.last_statement_id += 1
        ctxt.id = st.last_statement_id
        st.statements[ctxt.id] = ctxt
    end
    unlock(st.context_mutex)
    return ctxt.id
end

# ORIGINAL: the pointer `PL_foreign_context_address` answers in the C.
"The statement whose number is the state of the retry `h`, or `nothing`."
function _odbc_context_at(
    ::PL_local_data{T}, st::odbc_state{T}, h::control_t{T}
)::Union{Nothing, odbc_context{T}} where {T}
    return @lock st.context_mutex get(st.statements, PL_foreign_context_address(h), nothing)
end

#                  ******************************
#                  *         RESULT ROWS        *
#                  ******************************

# PORT: odbc.c odbc_row
# DIVERGES: (1), (2), (4). The state of the retry is the number of the statement, not its address.
"The next row, or all rows for `findall/2`, unified with `trow` (odbc.c)."
function odbc_row(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}, trow::term_t
)::foreign_t where {T}
    if !odbc_ison(ctxt, CTX_BOUND)
        if !prepare_result(ld, st, ctxt)
            close_context(ld, st, ctxt)
            return FFALSE
        end
        odbc_set(ctxt, CTX_BOUND)
    end

    if !_odbc_has_result(ctxt)                              # not a SELECT statement
        rows = Ref{SQLLEN}(0)
        if ctxt.rc != SQL_NO_DATA_FOUND
            rowcount = odbc_symbol(ld, st, "SQLRowCount")
            if rowcount === nothing
                close_context(ld, st, ctxt)
                return FFALSE
            end
            ctxt.rc = @ccall gc_safe = true $rowcount(
                ctxt.hstmt::SQLHANDLE, rows::Ref{SQLLEN}
            )::SQLRETURN
        end
        rval = true
        if ctxt.rc == SQL_SUCCESS || ctxt.rc == SQL_SUCCESS_WITH_INFO ||
            ctxt.rc == SQL_NO_DATA_FOUND
            rval = PL_unify_term(
                _query_gd(ld), ld, trow,
                PL_FUNCTOR, _odbc_functor(ld, :affected, 1),
                PL_LONG, Int(rows[])
            )
        end

        close_context(ld, st, ctxt)

        return rval ? FTRUE : FFALSE
    end

    if ctxt.rc == SQL_NO_DATA_FOUND
        close_context(ld, st, ctxt)
        return FFALSE
    end

    fetch = odbc_symbol(ld, st, "SQLFetch")
    if fetch === nothing
        close_context(ld, st, ctxt)
        return FFALSE
    end

    if ctxt.findall !== nothing                             # findall: the whole set
        tail = PL_copy_term_ref(ld, trow)
        head = PL_new_term_ref(ld)
        tmp = PL_new_term_ref(ld)

        while true
            ctxt.rc = @ccall gc_safe = true $fetch(ctxt.hstmt::SQLHANDLE)::SQLRETURN

            if ctxt.rc == SQL_NO_DATA_FOUND
                close_context(ld, st, ctxt)
                return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
            elseif ctxt.rc != SQL_SUCCESS
                if !report_status(ld, st, ctxt)
                    close_context(ld, st, ctxt)
                    return FFALSE
                end
            end

            if !PL_unify_list(ld, tail, head, tail) ||
                !put_findall(ld, st, ctxt, tmp) ||
                !PL_unify(ld, head, tmp)
                close_context(ld, st, ctxt)
                return FFALSE
            end
        end
    end

    local_trow = PL_new_term_ref(ld)
    fid = PL_open_foreign_frame(ld)

    while true                                              # non-deterministic access
        if odbc_ison(ctxt, CTX_PREFETCHED)
            odbc_clear(ctxt, CTX_PREFETCHED)
        else
            ctxt.rc = @ccall gc_safe = true $fetch(ctxt.hstmt::SQLHANDLE)::SQLRETURN
            if !report_status(ld, st, ctxt)
                close_context(ld, st, ctxt)
                return FFALSE
            end
            if ctxt.rc == SQL_NO_DATA_FOUND
                close_context(ld, st, ctxt)
                return FFALSE
            end
        end

        if !pl_put_row(ld, st, local_trow, ctxt)
            close_context(ld, st, ctxt)
            return FFALSE                                   # with pending exception
        end

        if !PL_unify(ld, trow, local_trow)
            PL_rewind_foreign_frame(ld, fid)
            continue
        end
        # success!
        # pre-fetch for determinism
        ctxt.rc = @ccall gc_safe = true $fetch(ctxt.hstmt::SQLHANDLE)::SQLRETURN
        if ctxt.rc == SQL_NO_DATA_FOUND                     # no alternative
            close_context(ld, st, ctxt)
            return FTRUE
        elseif ctxt.rc == SQL_SUCCESS_WITH_INFO || ctxt.rc == SQL_SUCCESS
            if ctxt.rc == SQL_SUCCESS_WITH_INFO
                report_status(ld, st, ctxt)                 # always returns true
            end
            odbc_set(ctxt, CTX_PREFETCHED)
            return PL_retry_address(_odbc_statement_id(st, ctxt))
        else
            if !report_status(ld, st, ctxt)
                close_context(ld, st, ctxt)
                return FFALSE
            end
            return FTRUE
        end
    end
end

#                  ******************************
#                  *      STATEMENT OPTIONS     *
#                  ******************************

# PORT: odbc.c set_column_types
"Set the columns of the result from the option `types(List)` (odbc.c)."
function set_column_types(
    ld::PL_local_data{T}, ctxt::odbc_context{T}, option::term_t
)::Bool where {T}
    tail = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)

    PL_get_arg(ld, 1, option, tail) || return false
    ntypes = list_length(ld, tail)
    ntypes < 0 && return false                              # not a proper list
    # `ctxt->NumCols = ntypes` cuts the length to an SQLSMALLINT: from 32768 on it is negative and `odbc_malloc` refuses the size
    # DIVERGES: from 65536 on the cut number can be positive; the C then writes behind the columns, here the same error is raised
    if ntypes > typemax(SQLSMALLINT)
        PL_resource_error(ld, "memory")
        return false
    end

    ctxt.NumCols = SQLSMALLINT(ntypes)
    ctxt.db_row = PL_new_functor(ld, mk_sym(T, :row), Int(ctxt.NumCols))
    ctxt.result = odbc_parameter{T}[
        _odbc_new_parameter(ld) for _ in 1:Int(ctxt.NumCols)
    ]

    i = 1
    while PL_get_list(ld, tail, head, tail)
        pltype = get_pltype(ld, head)
        pltype === nothing && return false
        ctxt.result[i].plTypeID = pltype
        i += 1
    end
    if !PL_get_nil(ld, tail)
        return odbc_type_error(ld, tail, "list")
    end

    return true
end

# PORT: odbc.c set_statement_options
# DIVERGES: (1), (2).
"Apply the statement options of the list `options` to `ctxt` (odbc.c)."
function set_statement_options(
    ld::PL_local_data{T}, ctxt::odbc_context{T}, options::term_t
)::Bool where {T}
    PL_get_nil(ld, options) && return true

    tail = PL_copy_term_ref(ld, options)
    head = PL_new_term_ref(ld)

    while PL_get_list(ld, tail, head, tail)
        if PL_is_functor(ld, head, mk_sym(T, :types), 1)
            set_column_types(ld, ctxt, head) || return false
        elseif PL_is_functor(ld, head, mk_sym(T, :null), 1)
            arg = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, arg)
            ctxt.null = nulldef_spec(ld, arg)
            odbc_set(ctxt, CTX_OWNNULL)
        elseif PL_is_functor(ld, head, mk_sym(T, :source), 1)
            val = PL_get_typed_arg_ex(ld, 1, head, PL_get_bool, "boolean")
            val === nothing && return false
            val && odbc_set(ctxt, CTX_SOURCE)
        elseif PL_is_functor(ld, head, mk_sym(T, :findall), 2)
            ctxt.findall = compile_findall(ld, head, ctxt.flags)
            ctxt.findall === nothing && return false
        elseif PL_is_functor(ld, head, mk_sym(T, :fetch), 1)
            a = PL_get_typed_arg_ex(ld, 1, head, PL_get_atom, "atom")
            a === nothing && return false
            if sym_key(a) == sym_key(mk_sym(T, :auto))
                odbc_clear(ctxt, CTX_NOAUTO)
            elseif sym_key(a) == sym_key(mk_sym(T, :fetch))
                odbc_set(ctxt, CTX_NOAUTO)
            else
                arg = PL_new_term_ref(ld)
                _PL_get_arg(ld, 1, head, arg)
                return odbc_domain_error(ld, arg, "fetch")
            end
        elseif PL_is_functor(ld, head, mk_sym(T, :wide_column_threshold), 1)
            val = PL_get_typed_arg_ex(ld, 1, head, PL_get_integer, "integer")
            val === nothing && return false
            ctxt.max_nogetdata = val % SQLULEN
        else
            return odbc_domain_error(ld, head, "odbc_option")
        end
    end
    if !PL_get_nil(ld, tail)
        return odbc_type_error(ld, tail, "list")
    end

    return true
end

# PORT: odbc.c mark_context_as_executing
# DIVERGES: (2). The table is a vector: its length is the C's `executing_context_size`. The caller holds the lock.
"Record that thread `self` executes `ctxt` (odbc.c)."
function mark_context_as_executing(
    st::odbc_state{T}, self::Int, ctxt::odbc_context{T}
)::Bool where {T}
    old_size = length(st.executing_contexts)
    if self >= old_size
        size = 16
        while self >= size
            size <<= 1
        end
        resize!(st.executing_contexts, size)
        for i in (old_size + 1):size
            st.executing_contexts[i] = nothing
        end
    end

    self >= 0 && (st.executing_contexts[self + 1] = ctxt)
    odbc_set(ctxt, CTX_EXECUTING)

    return true
end

#                  ******************************
#                  *         TYPE NAMES         *
#                  ******************************

# PORT: odbc.c sqltypes
const sqltypes = (
    (SQL_BIGINT, "bigint"), (SQL_BINARY, "binary"), (SQL_BIT, "bit"),
    (SQL_CHAR, "char"), (SQL_DATE, "date"), (SQL_DECIMAL, "decimal"),
    (SQL_DOUBLE, "double"), (SQL_FLOAT, "float"), (SQL_INTEGER, "integer"),
    (SQL_LONGVARBINARY, "longvarbinary"), (SQL_LONGVARCHAR, "longvarchar"),
    (SQL_NUMERIC, "numeric"), (SQL_REAL, "real"), (SQL_SMALLINT, "smallint"),
    (SQL_TIME, "time"), (SQL_TIMESTAMP, "timestamp"), (SQL_TINYINT, "tinyint"),
    (SQL_VARBINARY, "varbinary"), (SQL_VARCHAR, "varchar"), (SQL_WCHAR, "nchar"),
    (SQL_WLONGVARCHAR, "longnvarchar"), (SQL_WVARCHAR, "nvarchar")
)

# PORT: odbc.c get_sqltype_from_atom
# DIVERGES: the type is answered, `nothing` where the C answers false; the atoms of the table are not cached in it.
"The SQL type named by the atom `name`, or `nothing` (odbc.c)."
function get_sqltype_from_atom(
    ::PL_local_data{T}, name::T
)::Union{Nothing, SQLSMALLINT} where {T}
    for (type, text) in sqltypes
        sym_key(mk_sym(T, Symbol(text))) == sym_key(name) && return type
    end
    return nothing
end

# PORT: odbc.c sql_type_name
"The name of the SQL type `type`, `?` when it has none (odbc.c)."
function sql_type_name(type::SQLSMALLINT)::String
    for (t, text) in sqltypes
        t == type && return text
    end
    return "?"
end

# PORT: odbc.c pltypes
const pltypes = (
    (SQL_PL_DEFAULT, "default"), (SQL_PL_ATOM, "atom"), (SQL_PL_STRING, "string"),
    (SQL_PL_CODES, "codes"), (SQL_PL_INTEGER, "integer"), (SQL_PL_FLOAT, "float"),
    (SQL_PL_TIME, "time"), (SQL_PL_DATE, "date"), (SQL_PL_TIMESTAMP, "timestamp")
)

# PORT: odbc.c get_pltype
# DIVERGES: (1); the type is answered, `nothing` with the error raised where the C answers false.
"The Prolog type named by the atom in `t`, or `nothing` with an error (odbc.c)."
function get_pltype(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, SQLSMALLINT} where {T}
    name = PL_get_atom(ld, t)
    if name !== nothing
        for (type, text) in pltypes
            sym_key(mk_sym(T, Symbol(text))) == sym_key(name) &&
                return SQLSMALLINT(type)
        end
        odbc_domain_error(ld, t, "sql_prolog_type")
        return nothing
    end

    odbc_type_error(ld, t, "atom")
    return nothing
end

# PORT: odbc.c pl_type_name
"The name of the Prolog type `type`, `?` when it has none (odbc.c)."
function pl_type_name(type::SQLSMALLINT)::String
    for (t, text) in pltypes
        t == type && return text
    end
    return "?"
end

# PORT: odbc.c sql_c_types
const sql_c_types = (
    (SQL_C_WCHAR, "wchar"), (SQL_C_CHAR, "char"), (SQL_C_BINARY, "binary"),
    (SQL_C_SLONG, "slong"), (SQL_C_SBIGINT, "sbigint"), (SQL_C_DOUBLE, "double"),
    (SQL_C_DATE, "date"), (SQL_C_TYPE_DATE, "type_date"), (SQL_C_TIME, "time"),
    (SQL_C_TYPE_TIME, "type_time"), (SQL_C_TIMESTAMP, "timestamp")
)

# PORT: odbc.c sql_c_type_name
"The name of the C type `type`, `?` when it has none (odbc.c)."
function sql_c_type_name(type::SQLSMALLINT)::String
    for (t, text) in sql_c_types
        t == type && return text
    end
    return "?"
end

#                  ******************************
#                  *           QUERIES          *
#                  ******************************

# PORT: odbc.c SQL_ALL_TYPES
const SQL_ALL_TYPES = SQLSMALLINT(0)

# ORIGINAL: the `PL_REDO` and `PL_PRUNED` arms of the queries below, which are the same in each.
"Go on with, or drop, the statement of the retry `h`."
function _odbc_redo_or_prune(
    ld::PL_local_data{T}, st::odbc_state{T}, row::term_t, h::control_t{T}
)::foreign_t where {T}
    ctxt = _odbc_context_at(ld, st, h)
    if PL_foreign_control(h) == FRG_REDO
        return ctxt === nothing ? FFALSE : odbc_row(ld, st, ctxt, row)
    end
    ctxt === nothing || free_context(ld, st, ctxt)          # PL_PRUNED
    return FTRUE
end

# PORT: odbc.c pl_odbc_query
# DIVERGES: (1), (2), (4).
"Run the statement `tquery` on `conn`; the result rows on backtracking (odbc.c)."
function pl_odbc_query(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, tquery::term_t,
    trow::term_t, options::term_t, h::control_t{T}
)::foreign_t where {T}
    PL_foreign_control(h) == FRG_FIRST_CALL ||
        return _odbc_redo_or_prune(ld, st, trow, h)

    self = PL_thread_self(ld)
    cn = get_connection(ld, st, conn)
    cn === nothing && return FFALSE

    ctxt = new_context(ld, st, cn)
    ctxt === nothing && return FFALSE
    if !get_sql_text(ld, ctxt, tquery)
        free_context(ld, st, ctxt)
        return FFALSE
    end

    if !set_statement_options(ld, ctxt, options)
        free_context(ld, st, ctxt)
        return FFALSE
    end
    name = ctxt.char_width == 1 ? "SQLExecDirectA" : "SQLExecDirectW"
    execdirect = odbc_symbol(ld, st, name)
    if execdirect === nothing
        free_context(ld, st, ctxt)
        return FFALSE
    end
    odbc_set(ctxt, CTX_INUSE)
    lock(st.context_mutex)
    if !mark_context_as_executing(st, self, ctxt)
        unlock(st.context_mutex)
        return FFALSE
    end
    unlock(st.context_mutex)
    if ctxt.char_width == 1
        ctxt.rc = @ccall gc_safe = true $execdirect(
            ctxt.hstmt::SQLHANDLE, ctxt.sqltext_a::Ptr{SQLCHAR}, ctxt.sqllen::SQLINTEGER
        )::SQLRETURN
    else
        ctxt.rc = @ccall gc_safe = true $execdirect(
            ctxt.hstmt::SQLHANDLE, ctxt.sqltext_w::Ptr{SQLWCHAR}, ctxt.sqllen::SQLINTEGER
        )::SQLRETURN
    end
    if !report_status(ld, st, ctxt)
        unmark_and_close_context(ld, st, ctxt)
        return FFALSE
    end
    lock(st.context_mutex)
    odbc_clear(ctxt, CTX_EXECUTING)
    if 0 <= self < length(st.executing_contexts)
        st.executing_contexts[self + 1] = nothing
    end
    unlock(st.context_mutex)

    return odbc_row(ld, st, ctxt, trow)
end

#                  ******************************
#                  *     DICTIONARY SUPPORT     *
#                  ******************************

# ORIGINAL: `if ( !(ctxt = new_context(cn)) )`, `ctxt->null = NULL` and `set(ctxt, flag)` of the dictionary queries.
"A new statement on `cn` with the default NULL and the flags `flag`, or `nothing`."
function _odbc_dictionary_context(
    ld::PL_local_data{T}, st::odbc_state{T}, cn::odbc_connection{T}, flag::UInt32
)::Union{Nothing, odbc_context{T}} where {T}
    ctxt = new_context(ld, st, cn)
    ctxt === nothing && return nothing
    ctxt.null = nothing                                     # use default $null$
    odbc_set(ctxt, flag)
    return ctxt
end

# ORIGINAL: the `TRY(ctxt, ..., close_context(ctxt)); return odbc_row(ctxt, row);` of the dictionary queries.
"Report the status of the dictionary call of `ctxt`, then answer its first row."
function _odbc_first_row(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}, row::term_t
)::foreign_t where {T}
    if !report_status(ld, st, ctxt)
        close_context(ld, st, ctxt)
        return FFALSE
    end
    return odbc_row(ld, st, ctxt, row)
end

# PORT: odbc.c odbc_tables
"The tables of the database of `conn`, on backtracking (odbc.c)."
function odbc_tables(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, row::term_t,
    h::control_t{T}
)::foreign_t where {T}
    PL_foreign_control(h) == FRG_FIRST_CALL ||
        return _odbc_redo_or_prune(ld, st, row, h)

    cn = get_connection(ld, st, conn)
    cn === nothing && return FFALSE
    fn = odbc_symbol(ld, st, "SQLTables")
    fn === nothing && return FFALSE
    ctxt = _odbc_dictionary_context(ld, st, cn, CTX_TABLES)
    ctxt === nothing && return FFALSE
    ctxt.rc = @ccall gc_safe = true $fn(
        ctxt.hstmt::SQLHANDLE, C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT, C_NULL::Ptr{SQLCHAR},
        0::SQLSMALLINT, C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT, C_NULL::Ptr{SQLCHAR},
        0::SQLSMALLINT
    )::SQLRETURN
    return _odbc_first_row(ld, st, ctxt, row)
end

# PORT: odbc.c pl_odbc_column
# DIVERGES: the arm of `SQL_SERVER_BUG`, which upstream defines, is kept.
"The columns of the table `db`, on backtracking (odbc.c)."
function pl_odbc_column(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, db::term_t,
    row::term_t, h::control_t{T}
)::foreign_t where {T}
    PL_foreign_control(h) == FRG_FIRST_CALL ||
        return _odbc_redo_or_prune(ld, st, row, h)

    cn = get_connection(ld, st, conn)
    cn === nothing && return FFALSE
    # TBD: Unicode version
    nchars = PL_get_nchars(ld, db, CVT_ATOM | CVT_STRING | UInt32(cn.rep_flag))
    if nchars === nothing
        odbc_type_error(ld, db, "atom")
        return FFALSE
    end
    s = nchars[2]
    fn = odbc_symbol(ld, st, "SQLColumns")
    fn === nothing && return FFALSE
    ctxt = _odbc_dictionary_context(ld, st, cn, CTX_COLUMNS)
    ctxt === nothing && return FFALSE
    ctxt.max_nogetdata = SQLULEN(8192)                      # > the 4K width of the name
    ctxt.rc = @ccall gc_safe = true $fn(
        ctxt.hstmt::SQLHANDLE, C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT, C_NULL::Ptr{SQLCHAR},
        0::SQLSMALLINT, s::Ptr{SQLCHAR}, (length(s) % SQLSMALLINT)::SQLSMALLINT,
        C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT
    )::SQLRETURN
    return _odbc_first_row(ld, st, ctxt, row)
end

# PORT: odbc.c odbc_primary_key
"The primary key columns of `table`, on backtracking (odbc.c)."
function odbc_primary_key(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, table::term_t,
    row::term_t, h::control_t{T}
)::foreign_t where {T}
    PL_foreign_control(h) == FRG_FIRST_CALL ||
        return _odbc_redo_or_prune(ld, st, row, h)

    cn = get_connection(ld, st, conn)
    cn === nothing && return FFALSE
    # TBD: Unicode version
    nchars = PL_get_nchars(ld, table, CVT_ATOM | CVT_STRING | UInt32(cn.rep_flag))
    if nchars === nothing
        odbc_type_error(ld, table, "atom")
        return FFALSE
    end
    s = nchars[2]
    fn = odbc_symbol(ld, st, "SQLPrimaryKeys")
    fn === nothing && return FFALSE
    ctxt = _odbc_dictionary_context(ld, st, cn, CTX_PRIMARYKEY)
    ctxt === nothing && return FFALSE
    ctxt.rc = @ccall gc_safe = true $fn(
        ctxt.hstmt::SQLHANDLE, C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT, C_NULL::Ptr{SQLCHAR},
        0::SQLSMALLINT, s::Ptr{SQLCHAR}, (length(s) % SQLSMALLINT)::SQLSMALLINT
    )::SQLRETURN
    return _odbc_first_row(ld, st, ctxt, row)
end

# PORT: odbc.c odbc_foreign_key
"The foreign keys between `pktable` and `fktable`, on backtracking (odbc.c)."
function odbc_foreign_key(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, pktable::term_t,
    fktable::term_t, row::term_t, h::control_t{T}
)::foreign_t where {T}
    PL_foreign_control(h) == FRG_FIRST_CALL ||
        return _odbc_redo_or_prune(ld, st, row, h)

    cn = get_connection(ld, st, conn)
    cn === nothing && return FFALSE
    flags = CVT_ATOM | CVT_STRING | UInt32(cn.rep_flag)
    spkt = PL_get_nchars(ld, pktable, flags)
    spkf = PL_get_nchars(ld, fktable, flags)
    if spkt === nothing && spkf === nothing
        odbc_resource_error(ld, "set at least PkTable or FkTable")
        return FFALSE
    end
    fn = odbc_symbol(ld, st, "SQLForeignKeys")
    fn === nothing && return FFALSE
    ctxt = _odbc_dictionary_context(ld, st, cn, CTX_FOREIGNKEY)
    ctxt === nothing && return FFALSE
    pk = spkt === nothing ? UInt8[] : spkt[2]
    fk = spkf === nothing ? UInt8[] : spkf[2]
    pkp = spkt === nothing ? Ptr{SQLCHAR}(C_NULL) : pointer(pk)
    fkp = spkf === nothing ? Ptr{SQLCHAR}(C_NULL) : pointer(fk)
    ctxt.rc = GC.@preserve pk fk @ccall gc_safe = true $fn(
        ctxt.hstmt::SQLHANDLE, C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT, C_NULL::Ptr{SQLCHAR},
        0::SQLSMALLINT, pkp::Ptr{SQLCHAR}, (length(pk) % SQLSMALLINT)::SQLSMALLINT,
        C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT, C_NULL::Ptr{SQLCHAR}, 0::SQLSMALLINT,
        fkp::Ptr{SQLCHAR}, (length(fk) % SQLSMALLINT)::SQLSMALLINT
    )::SQLRETURN
    return _odbc_first_row(ld, st, ctxt, row)
end

# PORT: odbc.c odbc_types
"The types the data source of `conn` knows, on backtracking (odbc.c)."
function odbc_types(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, sqltype::term_t,
    row::term_t, h::control_t{T}
)::foreign_t where {T}
    PL_foreign_control(h) == FRG_FIRST_CALL ||
        return _odbc_redo_or_prune(ld, st, row, h)

    v = PL_get_integer(ld, sqltype)
    type = SQL_ALL_TYPES
    if v !== nothing
        type = v % SQLSMALLINT
    else
        tname = PL_get_atom(ld, sqltype)
        if tname === nothing
            odbc_type_error(ld, sqltype, "sql_type")
            return FFALSE
        end
        if sym_key(tname) != sym_key(mk_sym(T, :all_types))
            named = get_sqltype_from_atom(ld, tname)
            if named === nothing
                odbc_domain_error(ld, sqltype, "sql_type")
                return FFALSE
            end
            type = named
        end
    end
    cn = get_connection(ld, st, conn)
    cn === nothing && return FFALSE
    fn = odbc_symbol(ld, st, "SQLGetTypeInfo")
    fn === nothing && return FFALSE
    ctxt = new_context(ld, st, cn)
    ctxt === nothing && return FFALSE
    ctxt.null = nothing                                     # use default $null$
    ctxt.rc = @ccall gc_safe = true $fn(ctxt.hstmt::SQLHANDLE, type::SQLSMALLINT)::SQLRETURN
    return _odbc_first_row(ld, st, ctxt, row)
end

# PORT: odbc.c SQL_MAX_DSN_LENGTH
const SQL_MAX_DSN_LENGTH = 32
# PORT: odbc.c SQL_FETCH_FIRST
const SQL_FETCH_FIRST = SQLUSMALLINT(2)
# PORT: odbc.c SQL_FETCH_NEXT
const SQL_FETCH_NEXT = SQLUSMALLINT(1)

# PORT: odbc.c odbc_data_sources
# DIVERGES: (1), (2).
"Unify `list` with `data_source(Name, Description)` of every data source (odbc.c)."
function odbc_data_sources(
    ld::PL_local_data{T}, st::odbc_state{T}, list::term_t
)::Bool where {T}
    dsn = zeros(UInt8, SQL_MAX_DSN_LENGTH)
    description = zeros(UInt8, 1024)
    dsnlen = Ref{SQLSMALLINT}(0)
    dlen = Ref{SQLSMALLINT}(0)
    dir = SQL_FETCH_FIRST
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)

    alloc = odbc_symbol(ld, st, "SQLAllocEnv")
    alloc === nothing && return false
    setattr = odbc_symbol(ld, st, "SQLSetEnvAttr")
    setattr === nothing && return false
    sources = odbc_symbol(ld, st, "SQLDataSources")
    sources === nothing && return false

    lock(st.mutex)
    if st.henv == C_NULL                                    # an environment handle
        henv = Ref{SQLHANDLE}(C_NULL)
        @ccall gc_safe = true $alloc(henv::Ref{SQLHANDLE})::SQLRETURN
        st.henv = henv[]
        @ccall gc_safe = true $setattr(
            st.henv::SQLHANDLE, SQL_ATTR_ODBC_VERSION::SQLINTEGER,
            (Ptr{Cvoid}(UInt(SQL_OV_ODBC3)))::Ptr{Cvoid}, 0::SQLINTEGER
        )::SQLRETURN
    end
    unlock(st.mutex)

    while true
        rc = @ccall gc_safe = true $sources(
            st.henv::SQLHANDLE, dir::SQLUSMALLINT, dsn::Ptr{SQLCHAR},
            (length(dsn) - 1)::SQLSMALLINT, dsnlen::Ref{SQLSMALLINT},
            description::Ptr{SQLCHAR}, (length(description) - 1)::SQLSMALLINT,
            dlen::Ref{SQLSMALLINT}
        )::SQLRETURN
        if rc == SQL_SUCCESS
            n = clamp(Int(dsnlen[]), 0, length(dsn))        # the bytes `dsn` holds
            m = clamp(Int(dlen[]), 0, length(description))
            PL_unify_list(ld, tail, head, tail) &&
            PL_unify_term(
                _query_gd(ld), ld, head,
                PL_FUNCTOR, _odbc_functor(ld, :data_source, 2),
                PL_NCHARS, n, dsn[1:n],
                PL_NCHARS, m, description[1:m]
            ) || return false
        elseif rc == SQL_NO_DATA_FOUND
            return PL_unify_nil(ld, tail)
        else
            odbc_report(ld, st, st.henv, C_NULL, C_NULL, rc)
            return false
        end
        dir = SQL_FETCH_NEXT
    end
end

#                  ******************************
#                  *     COMPILE STATEMENTS     *
#                  ******************************

# PORT: odbc.c unifyStmt
# DIVERGES: (4). The argument is the pointer integer of the statement's number, not of its address.
"Unify `id` with `\$odbc_statement(Id)` of `ctxt` (odbc.c)."
function unifyStmt(
    ld::PL_local_data{T}, st::odbc_state{T}, id::term_t, ctxt::odbc_context{T}
)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, id,
        PL_FUNCTOR, _odbc_functor(ld, Symbol("\$odbc_statement"), 1),
        PL_POINTER, _odbc_statement_id(st, ctxt)
    )
end

# PORT: odbc.c getStmt
# DIVERGES: (4). A number of no live statement raises the existence error, as a context whose `magic` is gone does.
# (The return type names no `T`: inference then knows a context also where the engine's term type is not known.)
"The statement of `\$odbc_statement(Id)`, or `nothing` with an error raised (odbc.c)."
function getStmt(
    ld::PL_local_data{T}, st::odbc_state{T}, id::term_t
)::Union{Nothing, odbc_context} where {T}
    if PL_is_functor(ld, id, mk_sym(T, Symbol("\$odbc_statement")), 1)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, id, a)
        ptr = PL_get_pointer(ld, a)
        if ptr !== nothing
            ctxt = @lock st.context_mutex get(st.statements, ptr, nothing)
            if ctxt === nothing || ctxt.magic != CTX_MAGIC
                odbc_existence_error(ld, id, "odbc_statement_handle")
                return nothing
            end
            return ctxt
        end
    end

    odbc_type_error(ld, id, "odbc_statement_handle")
    return nothing
end

# PORT: odbc.c declare_parameters
# DIVERGES: (1), (2). `params` is a vector; `PL_get_name_arity` answers the pair.
"Describe and bind the parameters of the prepared statement from the list `parms` (odbc.c)."
function declare_parameters(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}, parms::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, parms)
    head = PL_new_term_ref(ld)
    character_size = ctxt.connection.encoding == ENC_UTF8 ? 4 : 1

    numparams = odbc_symbol(ld, st, "SQLNumParams")
    numparams === nothing && return false
    npar = Ref{SQLSMALLINT}(0)
    ctxt.rc = @ccall gc_safe = true $numparams(
        ctxt.hstmt::SQLHANDLE, npar::Ref{SQLSMALLINT}
    )::SQLRETURN
    report_status(ld, st, ctxt) || return false
    nparams = list_length(ld, parms)
    nparams < 0 && return false
    if npar[] != nparams
        return odbc_domain_error(ld, parms, "length")       # TBD: What error to raise??
    end

    ctxt.NumParams = SQLSMALLINT(nparams)
    nparams == 0 && return true                             # no parameters

    ctxt.params = odbc_parameter{T}[_odbc_new_parameter(ld) for _ in 1:nparams]

    describe = odbc_symbol(ld, st, "SQLDescribeParam")
    describe === nothing && return false
    bind = odbc_symbol(ld, st, "SQLBindParameter")
    bind === nothing && return false

    pn = 1
    while PL_get_list(ld, tail, head, tail)
        params = ctxt.params[pn]
        sqlType = Ref{SQLSMALLINT}(0)
        cbColDef = Ref{SQLULEN}(0)
        plType = SQLSMALLINT(SQL_PL_DEFAULT)
        vlenptr = Ptr{SQLLEN}(C_NULL)                       # pointer to length
        name = mk_sym(T, :default)

        isvar = PL_is_variable(ld, head)
        if !isvar
            if PL_is_functor(ld, head, mk_sym(T, :>), 2)
                a = PL_new_term_ref(ld)

                _PL_get_arg(ld, 1, head, a)
                declared = get_pltype(ld, a)
                declared === nothing && return false
                plType = declared

                _PL_get_arg(ld, 2, head, head)
            end

            name_arity = PL_get_name_arity(ld, head)
            name_arity === nothing &&
                return odbc_type_error(ld, head, "parameter_type")
            name = name_arity[1]
        end

        if sym_key(name) != sym_key(mk_sym(T, :default))
            named = get_sqltype_from_atom(ld, name)
            named === nothing &&
                return odbc_domain_error(ld, head, "parameter_type")
            sqlType[] = named
            # char(N) --> cbColDef
            val = PL_get_typed_arg(ld, 1, head, PL_get_integer)     # TBD: incomplete
            val === nothing || (cbColDef[] = val % SQLULEN)
            val = PL_get_typed_arg(ld, 2, head, PL_get_integer)     # decimal(cbColDef, scale)
            val === nothing || (params.scale = val % SQLSMALLINT)
        else
            scale = Ref{SQLSMALLINT}(0)
            fNullable = Ref{SQLSMALLINT}(0)
            ctxt.rc = @ccall gc_safe = true $describe(
                ctxt.hstmt::SQLHANDLE, pn::SQLUSMALLINT, sqlType::Ref{SQLSMALLINT},
                cbColDef::Ref{SQLULEN}, scale::Ref{SQLSMALLINT},
                fNullable::Ref{SQLSMALLINT}
            )::SQLRETURN
            report_status(ld, st, ctxt) || return false
            params.scale = scale[]
        end

        params.sqlTypeID = sqlType[]
        params.plTypeID = plType
        params.cTypeID = CvtSqlToCType(ld, st, ctxt, params.sqlTypeID, plType)
        params.ptr_value = Ptr{Cvoid}(pointer(params.buf))
        if isvar &&
            !PL_unify_term(
            _query_gd(ld), ld, head,
            PL_FUNCTOR, _odbc_functor(ld, :>, 2),
            PL_CHARS, codeunits(pl_type_name(plType)),
            PL_CHARS, codeunits(sql_type_name(sqlType[]))
        )
            return false
        end

        odbc_debugging(st, 1) && _odbc_sdprintf(
            ld,
            string(
                "param: SQL:", sql_type_name(sqlType[]), ", Prolog:",
                pl_type_name(plType),
                ", C:", sql_c_type_name(params.cTypeID), ", cbColDef=",
                cbColDef[] % Int32, ", scale=", params.scale, "\n"
            )
        )

        lenptr = Ptr{SQLLEN}(
            pointer_from_objref(params) +
            fieldoffset(
                odbc_parameter{T},
                Base.fieldindex(odbc_parameter{T}, :len_value)
            )
        )
        c = params.cTypeID
        if c == SQL_C_WCHAR || c == SQL_C_CHAR || c == SQL_C_BINARY
            c == SQL_C_WCHAR && (character_size = sizeof(SQLWCHAR))
            size = cbColDef[]                               # unsigned, as the C: `char(-5)` is a huge size
            if size > 0
                if params.sqlTypeID == SQL_DECIMAL || params.sqlTypeID == SQL_NUMERIC
                    size += 2 * character_size              # decimal dot and '-' sign
                end
                if (size + 1) * character_size > SQLULEN(PARAM_BUFSIZE)
                    params.ptr_value = odbc_malloc(ld, ((size + 1) * character_size) % Int)
                    params.ptr_value == C_NULL && return false
                end
                params.length_ind[] = (size * character_size) % SQLLEN
            else                                            # unknown, use SQLPutData()
                params.ptr_value = Ptr{Cvoid}(UInt(pn))
                params.len_value = SQL_LEN_DATA_AT_EXEC_0
                odbc_debugging(st, 2) &&
                    _odbc_sdprintf(ld, "Using SQLPutData() for column $pn\n")
            end
            vlenptr = lenptr
        elseif c == SQL_C_SLONG
            params.len_value = sizeof(SQLINTEGER)
            vlenptr = lenptr
        elseif c == SQL_C_SBIGINT
            params.len_value = sizeof(Int64)                # SQLBIGINT
            vlenptr = lenptr
        elseif c == SQL_C_DOUBLE
            params.len_value = sizeof(Float64)              # SQLDOUBLE
            vlenptr = lenptr
        elseif c == SQL_C_DATE || c == SQL_C_TYPE_DATE || c == SQL_C_TIME ||
            c == SQL_C_TYPE_TIME || c == SQL_C_TIMESTAMP
            size = c == SQL_C_TIMESTAMP ? 16 : 6            # the sizes of the C structures
            params.ptr_value = odbc_malloc(ld, size)
            params.ptr_value == C_NULL && return false
            params.len_value = size
            vlenptr = lenptr
        else
            s = Serror(ld)
            _fli_stream_text(s, "declare_parameters(): cTypeID $(Int(c)) not supported\n")
            s === nothing || Sflush(s)
        end

        ctxt.rc = GC.@preserve params @ccall gc_safe = true $bind(
            ctxt.hstmt::SQLHANDLE, pn::SQLUSMALLINT, SQL_PARAM_INPUT::SQLSMALLINT,
            params.cTypeID::SQLSMALLINT, params.sqlTypeID::SQLSMALLINT,
            (params.length_ind[] % SQLULEN)::SQLULEN, params.scale::SQLSMALLINT,
            params.ptr_value::Ptr{Cvoid}, 0::SQLLEN, vlenptr::Ptr{SQLLEN}
        )::SQLRETURN
        report_status(ld, st, ctxt) || return false
        pn += 1
    end

    return true
end

# PORT: odbc.c odbc_prepare
# DIVERGES: (1), (2).
"Prepare the statement `sql` with the parameters `parms`; `qid` is its handle (odbc.c)."
function odbc_prepare(
    ld::PL_local_data{T}, st::odbc_state{T}, conn::term_t, sql::term_t,
    parms::term_t, qid::term_t, options::term_t
)::Bool where {T}
    cn = get_connection(ld, st, conn)
    cn === nothing && return false

    ctxt = new_context(ld, st, cn)
    ctxt === nothing && return false
    if !get_sql_text(ld, ctxt, sql)
        free_context(ld, st, ctxt)
        return false
    end

    prepare = odbc_symbol(ld, st, ctxt.char_width == 1 ? "SQLPrepareA" : "SQLPrepareW")
    if prepare === nothing
        free_context(ld, st, ctxt)
        return false
    end
    if ctxt.char_width == 1
        ctxt.rc = @ccall gc_safe = true $prepare(
            ctxt.hstmt::SQLHANDLE, ctxt.sqltext_a::Ptr{SQLCHAR}, ctxt.sqllen::SQLINTEGER
        )::SQLRETURN
    else
        ctxt.rc = @ccall gc_safe = true $prepare(
            ctxt.hstmt::SQLHANDLE, ctxt.sqltext_w::Ptr{SQLWCHAR}, ctxt.sqllen::SQLINTEGER
        )::SQLRETURN
    end
    if !report_status(ld, st, ctxt)
        close_context(ld, st, ctxt)
        return false
    end

    if !declare_parameters(ld, st, ctxt, parms)
        free_context(ld, st, ctxt)
        return false
    end

    odbc_set(ctxt, CTX_PERSISTENT)

    if !set_statement_options(ld, ctxt, options)
        free_context(ld, st, ctxt)
        return false
    end

    return unifyStmt(ld, st, qid, ctxt)
end

# PORT: odbc.c odbc_clone_statement
"Make a second statement from the statement `qid` (odbc.c)."
function odbc_clone_statement(
    ld::PL_local_data{T}, st::odbc_state{T}, qid::term_t, cloneqid::term_t
)::Bool where {T}
    ctxt = getStmt(ld, st, qid)
    ctxt === nothing && return false
    clone = clone_context(ld, st, ctxt)
    clone === nothing && return false

    odbc_set(clone, CTX_PERSISTENT)

    return unifyStmt(ld, st, cloneqid, clone)
end

# PORT: odbc.c odbc_free_statement
"Free the statement `qid`, or mark it for freeing when it is running (odbc.c)."
function odbc_free_statement(
    ld::PL_local_data{T}, st::odbc_state{T}, qid::term_t
)::Bool where {T}
    ctxt = getStmt(ld, st, qid)
    ctxt === nothing && return false

    if odbc_ison(ctxt, CTX_INUSE)
        odbc_clear(ctxt, CTX_PERSISTENT)                    # oops, delay!
    else
        free_context(ld, st, ctxt)
    end

    return true
end
