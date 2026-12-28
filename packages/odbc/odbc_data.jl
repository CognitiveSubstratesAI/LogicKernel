# UPSTREAM: swipl-devel packages/odbc/odbc.c @ 86c46b486439
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2025, University of Amsterdam,
#            VU University Amsterdam, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/odbc C port (Phase 1)
#
# S13ODBC5: the data side of odbc4pl: parameter conversion from Prolog, binding the parameters of a statement,
# execution and fetching, the small predicates, and conversion of the columns of a row to Prolog. Nothing here is
# registered. The numbered differences of odbc.jl apply.

# No upstream twin: DATE_STRUCT of sqltypes.h.
"A date as ODBC lays it out."
struct DATE_STRUCT
    year::SQLSMALLINT
    month::SQLUSMALLINT
    day::SQLUSMALLINT
end

# ORIGINAL: TIME_STRUCT of sqltypes.h.
"A time of day as ODBC lays it out."
struct TIME_STRUCT
    hour::SQLUSMALLINT
    minute::SQLUSMALLINT
    second::SQLUSMALLINT
end

# ORIGINAL: SQL_TIMESTAMP_STRUCT of sqltypes.h.
"A timestamp as ODBC lays it out; `fraction` is in nanoseconds."
struct SQL_TIMESTAMP_STRUCT
    year::SQLSMALLINT
    month::SQLUSMALLINT
    day::SQLUSMALLINT
    hour::SQLUSMALLINT
    minute::SQLUSMALLINT
    second::SQLUSMALLINT
    fraction::SQLUINTEGER
end

# ORIGINAL: the length/indicator that says a value is NULL (sql.h).
const SQL_NULL_DATA = SQLLEN(-1)

# ORIGINAL: the integer arguments 1..N of `t`, as the C's repeated `get_int_arg` reads them.
"Arguments 1 to `N` of `t` as integers, or `nothing` at the first that is none."
function _odbc_int_args(
    ld::PL_local_data, t::term_t, ::Val{N}
)::Union{Nothing, NTuple{N, Int}} where {N}
    values = ntuple(_ -> 0, Val(N))
    for i in 1:N
        v = PL_get_typed_arg(ld, i, t, PL_get_integer)
        v === nothing && return nothing
        values = Base.setindex(values, v, i)
    end
    return values
end

# PORT: odbc.c get_date
# DIVERGES: the struct is answered, `nothing` where the C answers FALSE (after filling the fields read so far).
"The date of `date(Y,M,D)`, or `nothing` (odbc.c)."
function get_date(
    ld::PL_local_data{T}, head::term_t
)::Union{Nothing, DATE_STRUCT} where {T}
    PL_is_functor(ld, head, mk_sym(T, :date), 3) || return nothing
    v = _odbc_int_args(ld, head, Val(3))
    v === nothing && return nothing
    return DATE_STRUCT(v[1] % SQLSMALLINT, v[2] % SQLUSMALLINT, v[3] % SQLUSMALLINT)
end

# PORT: odbc.c get_time
# DIVERGES: as `get_date`.
"The time of `time(H,M,S)`, or `nothing` (odbc.c)."
function get_time(
    ld::PL_local_data{T}, head::term_t
)::Union{Nothing, TIME_STRUCT} where {T}
    PL_is_functor(ld, head, mk_sym(T, :time), 3) || return nothing
    v = _odbc_int_args(ld, head, Val(3))
    v === nothing && return nothing
    return TIME_STRUCT(v[1] % SQLUSMALLINT, v[2] % SQLUSMALLINT, v[3] % SQLUSMALLINT)
end

# PORT: odbc.c get_timestamp
# DIVERGES: as `get_date`; a number whose local time `localtime_r` cannot give answers `nothing`. USE_UTC is not
# defined, so the number is read as local time.
"The timestamp of `timestamp/7` or of a number of seconds since the epoch, or `nothing` (odbc.c)."
function get_timestamp(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, SQL_TIMESTAMP_STRUCT} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :timestamp), 7)
        v = _odbc_int_args(ld, t, Val(7))
        v === nothing && return nothing
        return SQL_TIMESTAMP_STRUCT(
            v[1] % SQLSMALLINT, v[2] % SQLUSMALLINT, v[3] % SQLUSMALLINT,
            v[4] % SQLUSMALLINT, v[5] % SQLUSMALLINT, v[6] % SQLUSMALLINT,
            v[7] % SQLUINTEGER
        )
    end
    tf = PL_get_float(ld, t)
    tf === nothing && return nothing
    seconds = unsafe_trunc(Int64, tf)
    ns = unsafe_trunc(Int64, (tf - Float64(seconds)) * 1000000000.0)
    abs(tf - Float64(seconds)) > 1.0 && return nothing              # out of range
    tm = CTm()
    PL_localtime_r(Int(seconds), tm) || return nothing
    return SQL_TIMESTAMP_STRUCT(
        (tm.tm_year + 1900) % SQLSMALLINT, (tm.tm_mon + 1) % SQLUSMALLINT,
        tm.tm_mday % SQLUSMALLINT, tm.tm_hour % SQLUSMALLINT,
        tm.tm_min % SQLUSMALLINT, tm.tm_sec % SQLUSMALLINT, ns % SQLUINTEGER
    )
end

# PORT: odbc.c try_null
"Mark `prm` NULL when `val` is the statement's NULL; else a type error and false (odbc.c)."
function try_null(
    ld::PL_local_data{T}, ctxt::odbc_context{T}, prm::odbc_parameter{T}, val::term_t,
    expected::String
)::Bool where {T}
    if is_sql_null(ld, val, ctxt.null)
        prm.len_value = SQL_NULL_DATA
        return true
    end
    return odbc_type_error(ld, val, expected)
end

# PORT: odbc.c plTypeID_convert_flags
# DIVERGES: the expected name the C writes through a pointer is answered with the flags.
"The `PL_get_chars` flags of a Prolog type and the name of what it expects (odbc.c)."
function plTypeID_convert_flags(plTypeID::Int)::Tuple{UInt32, String}
    if plTypeID == SQL_PL_DEFAULT
        return (UInt32(CVT_ATOM | CVT_STRING), "text")
    elseif plTypeID == SQL_PL_ATOM
        return (UInt32(CVT_ATOM), "atom")
    elseif plTypeID == SQL_PL_STRING
        return (UInt32(CVT_STRING), "string")
    elseif plTypeID == SQL_PL_CODES
        return (UInt32(CVT_LIST), "code_list")
    end
    return error("odbc: plTypeID_convert_flags: unknown type $plTypeID")        # assert(0)
end

# ORIGINAL: printf's `%0*d`.
"`v` in at least `width` characters, padded with zeros after the sign."
function _odbc_0d(v::Int32, width::Int)::String
    digits = string(abs(Int64(v)))
    return v < 0 ? "-" * lpad(digits, width - 1, '0') : lpad(digits, width, '0')
end

# PORT: odbc.c get_datetime
# DIVERGES: the text is answered as bytes; the C writes it into the 128 byte buffer of `bind_parameters`, which
# holds every text these widths give.
"`YYYY-MM-DD hh:mm:ss.fffffffff` of a timestamp, its trailing zeros dropped, or `nothing` (odbc.c)."
function get_datetime(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    stamp = get_timestamp(ld, t)
    stamp === nothing && return nothing
    text = string(
        _odbc_0d(Int32(stamp.year), 4), '-', _odbc_0d(Int32(stamp.month), 2), '-',
        _odbc_0d(Int32(stamp.day), 2), ' ', _odbc_0d(Int32(stamp.hour), 2), ':',
        _odbc_0d(Int32(stamp.minute), 2), ':', _odbc_0d(Int32(stamp.second), 2), '.',
        _odbc_0d(stamp.fraction % Int32, 9)
    )
    return Vector{UInt8}(codeunits(String(rstrip(text, '0'))))
end

# PORT: odbc.c bind_parameters
# SYNC: 10.1.21 6fc7c58
"Write the values of the list `parms` into the parameter buffers of the statement (odbc.c)."
function bind_parameters(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}, parms::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, parms)
    head = PL_new_term_ref(ld)
    kind, nargs = PL_skip_list(ld, parms, 0)

    kind == PL_LIST || return odbc_type_error(ld, parms, "list")
    if nargs != Int(ctxt.NumParams)
        ex = PL_new_term_ref(ld)

        return PL_put_int64(ld, ex, nargs) &&
               PL_domain_error(ld, "odbc_parameter_count", ex)
    end

    i = 0
    while PL_get_list(ld, tail, head, tail)
        i += 1
        prm = ctxt.params[i]
        if prm.len_value == SQL_LEN_DATA_AT_EXEC_0
            odbc_debugging(st, 2) &&
                _odbc_sdprintf(ld, "bind_parameters(): Delaying column $i\n")
            prm.put_data = PL_copy_term_ref(ld, head)
            continue
        end
        GC.@preserve prm _bind_parameter(ld, st, ctxt, prm, head) || return false
    end
    PL_get_nil(ld, tail) || return odbc_type_error(ld, tail, "list")

    return true
end

# ORIGINAL: the `switch(prm->cTypeID)` of `bind_parameters`, one parameter at a time.
"Write `head` into the buffer of `prm` as its C type asks."
function _bind_parameter(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T},
    prm::odbc_parameter{T}, head::term_t
)::Bool where {T}
    c = prm.cTypeID
    if c == SQL_C_SLONG
        val = PL_get_integer(ld, head)
        val === nothing && return try_null(ld, ctxt, prm, head, "32 bit integer")
        unsafe_store!(Ptr{SQLINTEGER}(prm.ptr_value), val % SQLINTEGER)
        prm.len_value = SQLLEN(sizeof(SQLINTEGER))
    elseif c == SQL_C_SBIGINT
        val64 = PL_get_int64(ld, head)
        val64 === nothing && return try_null(ld, ctxt, prm, head, "64 bit integer")
        unsafe_store!(Ptr{Int64}(prm.ptr_value), Int64(val64))
        prm.len_value = SQLLEN(sizeof(Int64))
    elseif c == SQL_C_DOUBLE
        f = PL_get_float(ld, head)
        f === nothing && return try_null(ld, ctxt, prm, head, "float")
        unsafe_store!(Ptr{Float64}(prm.ptr_value), f)
        prm.len_value = SQLLEN(sizeof(Float64))
    elseif c == SQL_C_CHAR || c == SQL_C_WCHAR || c == SQL_C_BINARY
        return _bind_text_parameter(ld, st, ctxt, prm, head)
    elseif c == SQL_C_TYPE_DATE
        date = get_date(ld, head)
        date === nothing && return try_null(ld, ctxt, prm, head, "date")
        unsafe_store!(Ptr{DATE_STRUCT}(prm.ptr_value), date)
        prm.len_value = SQLLEN(sizeof(DATE_STRUCT))
    elseif c == SQL_C_TYPE_TIME
        time = get_time(ld, head)
        time === nothing && return try_null(ld, ctxt, prm, head, "time")
        unsafe_store!(Ptr{TIME_STRUCT}(prm.ptr_value), time)
        prm.len_value = SQLLEN(sizeof(TIME_STRUCT))
    elseif c == SQL_C_TIMESTAMP
        stamp = get_timestamp(ld, head)
        stamp === nothing && return try_null(ld, ctxt, prm, head, "timestamp")
        unsafe_store!(Ptr{SQL_TIMESTAMP_STRUCT}(prm.ptr_value), stamp)
        prm.len_value = SQLLEN(sizeof(SQL_TIMESTAMP_STRUCT))
    else
        return PL_warning(_query_gd(ld), ld, "Unknown parameter type: $(Int(c))")
    end

    return true
end

# ORIGINAL: the arm of `bind_parameters` for SQL_C_CHAR, SQL_C_WCHAR and SQL_C_BINARY. `length_ind` holds the column
# width.
"Write the text of `head` into the buffer of `prm`."
function _bind_text_parameter(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T},
    prm::odbc_parameter{T}, head::term_t
)::Bool where {T}
    flags, expected = plTypeID_convert_flags(Int(prm.plTypeID))

    if is_sql_null(ld, head, ctxt.null)                             # check for NULL
        prm.len_value = SQL_NULL_DATA
        return true
    end
    if prm.cTypeID == SQL_C_WCHAR
        ws = PL_get_wchars(ld, head, flags)
        ws === nothing && return odbc_type_error(ld, head, expected)
        len = SQLLEN(odbc_utf16_units(ws) * sizeof(SQLWCHAR))
        if len > prm.length_ind[]
            odbc_debugging(st, 1) && _odbc_sdprintf(
                ld, "Column-width (SQL_C_WCHAR) = $(prm.length_ind[])\n"
            )
            return odbc_representation_error(ld, head, "column_width")
        end
        prm.len_value = len
        o = Ptr{SQLWCHAR}(prm.ptr_value)
        for (k, u) in enumerate(odbc_utf16_encode(ws))
            unsafe_store!(o, u, k)
        end
        return true
    end
    rep = prm.cTypeID == SQL_C_CHAR ? ctxt.connection.rep_flag : Int(REP_ISO_LATIN_1)
    r = PL_get_nchars(ld, head, flags | UInt32(rep))
    s = if r === nothing
        get_datetime(ld, head)
    else
        r[2][1:r[1]]
    end
    s === nothing && return odbc_type_error(ld, head, expected)
    len = SQLLEN(length(s))
    if len > prm.length_ind[]
        odbc_debugging(st, 1) &&
            _odbc_sdprintf(ld, "Column-width (SQL_C_CHAR) = $(prm.length_ind[])\n")
        return odbc_representation_error(ld, head, "column_width")
    end
    o = Ptr{UInt8}(prm.ptr_value)
    for (k, b) in enumerate(s)
        unsafe_store!(o, b, k)
    end
    unsafe_store!(o, 0x00, length(s) + 1)
    prm.len_value = len
    return true
end

# ORIGINAL: the return code of sql.h that asks for the data of a delayed parameter.
const SQL_NEED_DATA = SQLRETURN(99)

# ORIGINAL: the SQL_NEED_DATA arm of `odbc_execute` for one delayed parameter.
"Give the driver the data of the delayed parameter `p`; false with the statement cancelled on a type error."
function _odbc_put_data(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}, p::odbc_parameter{T}
)::Bool where {T}
    put = odbc_symbol(ld, st, "SQLPutData")
    put === nothing && return false
    if is_sql_null(ld, p.put_data, ctxt.null)
        @ccall gc_safe = true $put(
            ctxt.hstmt::SQLHANDLE, C_NULL::Ptr{Cvoid}, SQL_NULL_DATA::SQLLEN
        )::SQLRETURN
        return true
    end
    flags, expected = plTypeID_convert_flags(Int(p.plTypeID))
    if p.cTypeID == SQL_C_WCHAR
        ws = PL_get_wchars(ld, p.put_data, flags)
        if ws === nothing
            _odbc_cancel(ld, st, ctxt)
            return odbc_type_error(ld, p.put_data, expected)
        end
        tmp = odbc_utf16_encode(ws)
        GC.@preserve tmp @ccall gc_safe = true $put(
            ctxt.hstmt::SQLHANDLE, pointer(tmp)::Ptr{Cvoid},
            (odbc_utf16_units(ws) * sizeof(SQLWCHAR))::SQLLEN
        )::SQLRETURN
    else
        rep = if p.cTypeID == SQL_C_BINARY
            Int(REP_ISO_LATIN_1)
        else
            ctxt.connection.rep_flag
        end
        r = PL_get_nchars(ld, p.put_data, flags | UInt32(rep))
        if r === nothing
            _odbc_cancel(ld, st, ctxt)
            return odbc_type_error(ld, p.put_data, expected)
        end
        len, s = r
        GC.@preserve s @ccall gc_safe = true $put(
            ctxt.hstmt::SQLHANDLE, pointer(s)::Ptr{Cvoid}, len::SQLLEN
        )::SQLRETURN
    end
    return true
end

# ORIGINAL: the call of SQLCancel.
"Cancel the statement of `ctxt`."
function _odbc_cancel(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T}
)::Nothing where {T}
    fn = odbc_symbol(ld, st, "SQLCancel")
    fn === nothing || @ccall gc_safe = true $fn(ctxt.hstmt::SQLHANDLE)::SQLRETURN
    return nothing
end

# PORT: odbc.c odbc_execute
# DIVERGES: (1), (2), (4): the state of the retry is the number of the statement (`_odbc_context_at`), and a retry of
# a statement that is gone fails. The C's assert on another control code is an error.
"`odbc_execute/3`: bind the parameters, execute the statement and answer its rows (odbc.c)."
function odbc_execute(
    ld::PL_local_data{T}, st::odbc_state{T}, qid::term_t, args::term_t, row::term_t,
    handle::control_t{T}
)::foreign_t where {T}
    control = PL_foreign_control(handle)
    if control == FRG_FIRST_CALL
        return _odbc_execute_first(ld, st, qid, args, row)
    end
    ctxt = _odbc_context_at(ld, st, handle)
    if control == FRG_CUTTED
        ctxt === nothing || close_context(ld, st, ctxt)
        return FTRUE
    end
    control == FRG_REDO || error("odbc_execute: unknown control")          # assert(0)
    return ctxt === nothing ? FFALSE : odbc_row(ld, st, ctxt, row)
end

# ORIGINAL: the PL_FIRST_CALL arm of `odbc_execute`.
"Execute the statement named `qid` with `args` and answer its first row."
function _odbc_execute_first(
    ld::PL_local_data{T}, st::odbc_state{T}, qid::term_t, args::term_t, row::term_t
)::foreign_t where {T}
    self = PL_thread_self(ld)
    ctxt = getStmt(ld, st, qid)
    ctxt === nothing && return FFALSE
    if odbc_ison(ctxt, CTX_INUSE)
        clone = odbc_ison(ctxt, CTX_NOAUTO) ? nothing : clone_context(ld, st, ctxt)
        if clone === nothing
            odbc_context_error(ld, qid, "in_use", "statement")
            return FFALSE
        end
        ctxt = clone
    end

    bind_parameters(ld, st, ctxt, args) || return FFALSE

    odbc_set(ctxt, CTX_INUSE)
    odbc_clear(ctxt, CTX_PREFETCHED)
    lock(st.context_mutex)
    if !mark_context_as_executing(st, self, ctxt)
        unlock(st.context_mutex)
        return FFALSE
    end
    unlock(st.context_mutex)
    execute = odbc_symbol(ld, st, "SQLExecute")
    execute === nothing && return FFALSE
    ctxt.rc = @ccall gc_safe = true $execute(ctxt.hstmt::SQLHANDLE)::SQLRETURN
    lock(st.context_mutex)
    odbc_clear(ctxt, CTX_EXECUTING)
    if 0 <= self < length(st.executing_contexts)
        st.executing_contexts[self + 1] = nothing
    end
    unlock(st.context_mutex)
    while ctxt.rc == SQL_NEED_DATA
        param_data = odbc_symbol(ld, st, "SQLParamData")
        param_data === nothing && return FFALSE
        token = Ref{Ptr{Cvoid}}(C_NULL)
        ctxt.rc = @ccall gc_safe = true $param_data(
            ctxt.hstmt::SQLHANDLE, token::Ref{Ptr{Cvoid}}
        )::SQLRETURN
        if ctxt.rc == SQL_NEED_DATA
            p = ctxt.params[Int(UInt(token[]))]
            _odbc_put_data(ld, st, ctxt, p) || return FFALSE
        end
    end
    if !report_status(ld, st, ctxt)
        close_context(ld, st, ctxt)
        return FFALSE
    end

    odbc_ison(ctxt, CTX_NOAUTO) && return FTRUE

    return odbc_row(ld, st, ctxt, row)
end

# ORIGINAL: the fetch orientations (SQL_FETCH_FIRST and SQL_FETCH_NEXT are in odbc_exec.jl), SQLFreeStmt's unbind and the pooling values of sql.h and sqlext.h.
const SQL_FETCH_LAST = SQLSMALLINT(3)
const SQL_FETCH_PRIOR = SQLSMALLINT(4)
const SQL_FETCH_ABSOLUTE = SQLSMALLINT(5)
const SQL_FETCH_RELATIVE = SQLSMALLINT(6)
const SQL_FETCH_BOOKMARK = SQLSMALLINT(8)
const SQL_UNBIND = SQLUSMALLINT(2)
const SQL_ATTR_CONNECTION_POOLING = SQLINTEGER(201)
const SQL_CP_ONE_PER_HENV = 2

# PORT: odbc.c get_scroll_param
# DIVERGES: `(orientation, offset)` is answered, `nothing` where the C answers FALSE.
"The orientation and offset a fetch option asks for, or `nothing` with the error raised (odbc.c)."
function get_scroll_param(
    ld::PL_local_data{T}, param::term_t
)::Union{Nothing, Tuple{SQLSMALLINT, Int}} where {T}
    na = PL_get_name_arity(ld, param)
    if na === nothing
        odbc_type_error(ld, param, "fetch_option")
        return nothing
    end
    name, arity = na
    is = (n::Symbol, a::Int) -> arity == a && sym_key(name) == sym_key(mk_sym(T, n))
    is(:next, 0) && return (SQL_FETCH_NEXT % SQLSMALLINT, 0)
    is(:prior, 0) && return (SQL_FETCH_PRIOR, 0)
    is(:first, 0) && return (SQL_FETCH_FIRST % SQLSMALLINT, 0)
    is(:last, 0) && return (SQL_FETCH_LAST, 0)
    orientation = if is(:absolute, 1)
        SQL_FETCH_ABSOLUTE
    elseif is(:relative, 1)
        SQL_FETCH_RELATIVE
    elseif is(:bookmark, 1)
        SQL_FETCH_BOOKMARK
    else
        odbc_domain_error(ld, param, "fetch_option")
        return nothing
    end
    offset = PL_get_typed_arg_ex(ld, 1, param, PL_get_long, "integer")
    offset === nothing && return nothing
    return (orientation, offset)
end

# PORT: odbc.c odbc_next_result_set
"`odbc_next_result_set/1` (odbc.c)."
function odbc_next_result_set(
    ld::PL_local_data{T}, st::odbc_state{T}, qid::term_t, handle::control_t{T}
)::Bool where {T}
    ctxt = getStmt(ld, st, qid)
    ctxt === nothing && return false
    if !odbc_ison(ctxt, CTX_NOAUTO) || !odbc_ison(ctxt, CTX_INUSE) ||
        !odbc_ison(ctxt, CTX_BOUND)
        return odbc_permission_error(ld, "next_result_set", "statement", qid)
    end
    more = odbc_symbol(ld, st, "SQLMoreResults")
    more === nothing && return false
    free_stmt = odbc_symbol(ld, st, "SQLFreeStmt")
    free_stmt === nothing && return false
    rc = @ccall gc_safe = true $more(ctxt.hstmt::SQLHANDLE)::SQLRETURN
    # Free the buffers of the previous result set; they are prepared again for the new one.
    @ccall gc_safe = true $free_stmt(
        ctxt.hstmt::SQLHANDLE, SQL_UNBIND::SQLUSMALLINT
    )::SQLRETURN
    free_parameters(ld, Int(ctxt.NumCols), ctxt.result)
    ctxt.result = odbc_parameter{T}[]
    ctxt.db_row = word(0)                                   # ctxt->result = NULL (`_odbc_has_result`)
    odbc_clear(ctxt, CTX_BOUND)

    if rc == SQL_NO_DATA_FOUND
        return false
    elseif rc == SQL_SUCCESS_WITH_INFO
        report_status(ld, st, ctxt)
        return true
    elseif rc == SQL_SUCCESS
        return true
    end
    if !report_status(ld, st, ctxt)
        close_context(ld, st, ctxt)
        return false
    end
    return true
end

# PORT: odbc.c odbc_fetch
# DIVERGES: an empty result vector stands for the C's NULL `result`.
"`odbc_fetch/3`: the next row of a statement opened with `fetch(fetch)` (odbc.c)."
function odbc_fetch(
    ld::PL_local_data{T}, st::odbc_state{T}, qid::term_t, row::term_t, options::term_t
)::Bool where {T}
    local_trow = PL_new_term_ref(ld)

    ctxt = getStmt(ld, st, qid)
    ctxt === nothing && return false
    if !odbc_ison(ctxt, CTX_NOAUTO) || !odbc_ison(ctxt, CTX_INUSE)
        return odbc_permission_error(ld, "fetch", "statement", qid)
    end

    if !odbc_ison(ctxt, CTX_BOUND)
        prepare_result(ld, st, ctxt) || return false
        odbc_set(ctxt, CTX_BOUND)
    end

    if !_odbc_has_result(ctxt)                             # not a SELECT statement
        rows = Ref{SQLLEN}(0)
        if ctxt.rc != SQL_NO_DATA_FOUND
            count = odbc_symbol(ld, st, "SQLRowCount")
            count === nothing && return false
            ctxt.rc = @ccall gc_safe = true $count(
                ctxt.hstmt::SQLHANDLE, rows::Ref{SQLLEN}
            )::SQLRETURN
        end
        if ctxt.rc == SQL_SUCCESS || ctxt.rc == SQL_SUCCESS_WITH_INFO ||
            ctxt.rc == SQL_NO_DATA_FOUND
            return PL_unify_term(
                _query_gd(ld), ld, row,
                PL_FUNCTOR, _odbc_functor(ld, :affected, 1),
                PL_LONG, Int(rows[])
            )
        end
        return report_status(ld, st, ctxt)
    end

    orientation, offset = SQL_FETCH_NEXT % SQLSMALLINT, 0
    if PL_get_nil(ld, options)
        # the next row
    elseif PL_is_list(ld, options)
        tail = PL_copy_term_ref(ld, options)
        head = PL_new_term_ref(ld)
        while PL_get_list(ld, tail, head, tail)
            scroll = get_scroll_param(ld, head)
            scroll === nothing && return false
            orientation, offset = scroll
        end
        PL_get_nil(ld, tail) || return odbc_type_error(ld, tail, "list")
    else
        scroll = get_scroll_param(ld, options)
        scroll === nothing && return false
        orientation, offset = scroll
    end

    if orientation == SQL_FETCH_NEXT
        fetch = odbc_symbol(ld, st, "SQLFetch")
        fetch === nothing && return false
        ctxt.rc = @ccall gc_safe = true $fetch(ctxt.hstmt::SQLHANDLE)::SQLRETURN
    else
        scroll_fn = odbc_symbol(ld, st, "SQLFetchScroll")
        scroll_fn === nothing && return false
        ctxt.rc = @ccall gc_safe = true $scroll_fn(
            ctxt.hstmt::SQLHANDLE, orientation::SQLSMALLINT, (offset % SQLINTEGER)::SQLLEN
        )::SQLRETURN
    end

    if ctxt.rc == SQL_NO_DATA_FOUND                     # no alternative
        return PL_unify_atom(ld, row, mk_sym(T, :end_of_file))
    elseif ctxt.rc == SQL_SUCCESS_WITH_INFO || ctxt.rc == SQL_SUCCESS
        ctxt.rc == SQL_SUCCESS_WITH_INFO && report_status(ld, st, ctxt)
        if !pl_put_row(ld, st, local_trow, ctxt)
            close_context(ld, st, ctxt)
            return false                                # with pending exception
        end
        return PL_unify(ld, local_trow, row)
    end
    if !report_status(ld, st, ctxt)
        close_context(ld, st, ctxt)
        return false
    end
    return true
end

# PORT: odbc.c odbc_close_statement
"`odbc_close_statement/1` (odbc.c)."
function odbc_close_statement(
    ld::PL_local_data{T}, st::odbc_state{T}, qid::term_t
)::Bool where {T}
    ctxt = getStmt(ld, st, qid)
    ctxt === nothing && return false
    close_context(ld, st, ctxt)
    return true
end

# PORT: odbc.c odbc_cancel_thread
"`odbc_cancel_thread/1`: cancel the statement the thread `tid` is executing (odbc.c)."
function odbc_cancel_thread(
    ld::PL_local_data{T}, st::odbc_state{T}, tid_t::term_t
)::Bool where {T}
    tid = PL_get_thread_id_ex(ld, tid_t)
    tid === nothing && return false

    lock(st.context_mutex)
    if 0 <= tid < length(st.executing_contexts)
        ctxt = st.executing_contexts[tid + 1]
        ctxt === nothing || !odbc_ison(ctxt, CTX_EXECUTING) || _odbc_cancel(ld, st, ctxt)
    end
    unlock(st.context_mutex)

    return true
end

# PORT: odbc.c unify_int_arg
"Unify argument `pos` of `t` with `val` (odbc.c)."
function unify_int_arg(ld::PL_local_data, pos::Int, t::term_t, val::Int)::Bool
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, pos, t, a) || return false
    return PL_unify_integer(ld, a, val)
end

# PORT: odbc.c odbc_statistics as odbc_statistics_1
# DIVERGES: the name `odbc_statistics` is the struct of the two counts.
"`'\$odbc_statistics'/1`: `statements(Created, Freed)` (odbc.c)."
function odbc_statistics_1(
    ld::PL_local_data{T}, st::odbc_state{T}, what::term_t
)::Bool where {T}
    PL_is_compound(ld, what) || return odbc_type_error(ld, what, "compound")
    PL_is_functor(ld, what, mk_sym(T, :statements), 2) ||
        return odbc_domain_error(ld, what, "odbc_statistics")
    return unify_int_arg(ld, 1, what, st.statistics.statements_created) &&
           unify_int_arg(ld, 2, what, st.statistics.statements_freed)
end

# PORT: odbc.c odbc_debug
"`odbc_debug/1`: set the debug level (odbc.c)."
function odbc_debug(ld::PL_local_data{T}, st::odbc_state{T}, level::term_t)::Bool where {T}
    value = PL_get_integer(ld, level)
    value === nothing && return odbc_type_error(ld, level, "integer")
    st.odbc_debuglevel = value
    return true
end

# PORT: odbc.c pl_odbc_set_option
"`odbc_set_option/1`: `connection_pooling(Bool)` (odbc.c)."
function pl_odbc_set_option(
    ld::PL_local_data{T}, st::odbc_state{T}, option::term_t
)::Bool where {T}
    if PL_is_functor(ld, option, mk_sym(T, :connection_pooling), 1)
        is_pooled = PL_get_typed_arg_ex(ld, 1, option, PL_get_bool, "boolean")
        is_pooled === nothing && return false
        if is_pooled                        # pooling cannot be turned off again
            set_attr = odbc_symbol(ld, st, "SQLSetEnvAttr")
            set_attr === nothing && return false
            rc = @ccall gc_safe = true $set_attr(
                C_NULL::SQLHANDLE, SQL_ATTR_CONNECTION_POOLING::SQLINTEGER,
                (Ptr{Cvoid}(UInt(SQL_CP_ONE_PER_HENV)))::Ptr{Cvoid},
                SQL_IS_INTEGER::SQLINTEGER
            )::SQLRETURN
            rc == SQL_SUCCESS ||
                return PL_warning(
                    _query_gd(ld), ld, "Could not configure connection pooling"
                )
        end
    end
    return true
end

#                  ******************************
#                  *       TYPE CONVERSION      *
#                  ******************************

# PORT: odbc.c TEXT_CTYPE
# SYNC: 10.1.21 0bf7917
# Text is exchanged using the wide character functions if the connection uses the `unicode` encoding. Otherwise the driver
# converts to its code page, which is not related to the rep_flag of the connection.
"The C type of a text column on the connection of `ctxt` (odbc.c)."
TEXT_CTYPE(ctxt::odbc_context)::SQLSMALLINT =
    ctxt.connection.encoding == ENC_SQLWCHAR ? SQL_C_WCHAR : SQL_C_CHAR

# PORT: odbc.c CvtSqlToCType
# SYNC: 10.1.21 0bf7917
# DIVERGES: (1), (2). The C's assert on another Prolog type is an error.
"The C type a column of SQL type `fSqlType` is fetched as for the Prolog type `plTypeID` (odbc.c)."
function CvtSqlToCType(
    ld::PL_local_data{T}, st::odbc_state{T}, ctxt::odbc_context{T},
    fSqlType::SQLSMALLINT, plTypeID::SQLSMALLINT
)::SQLSMALLINT where {T}
    pl = Int(plTypeID)
    if pl == SQL_PL_DEFAULT
        if _odbc_is_text_type(fSqlType)
            return TEXT_CTYPE(ctxt)
        elseif _odbc_is_binary_type(fSqlType)
            return SQL_C_BINARY
        elseif fSqlType == SQL_DECIMAL || fSqlType == SQL_NUMERIC
            return SQL_C_CHAR
        elseif fSqlType == SQL_REAL || fSqlType == SQL_FLOAT || fSqlType == SQL_DOUBLE
            return SQL_C_DOUBLE
        elseif fSqlType == SQL_BIT || fSqlType == SQL_TINYINT ||
            fSqlType == SQL_SMALLINT || fSqlType == SQL_INTEGER
            return SQL_C_SLONG
        elseif fSqlType == SQL_BIGINT                       # 64-bit integers
            return SQL_C_SBIGINT
        elseif fSqlType == SQL_DATE || fSqlType == SQL_TYPE_DATE
            return SQL_C_TYPE_DATE
        elseif fSqlType == SQL_TIME || fSqlType == SQL_TYPE_TIME
            return SQL_C_TYPE_TIME
        elseif fSqlType == SQL_TIMESTAMP || fSqlType == SQL_TYPE_TIMESTAMP
            return SQL_C_TIMESTAMP
        end
        if !odbc_ison(ctxt, CTX_SILENT)
            stream = Serror(ld)
            _fli_stream_text(stream, "Mapped unknown fSqlType $(Int(fSqlType)) to atom\n")
            stream === nothing || Sflush(stream)
        end
        return SQL_C_CHAR
    elseif pl == SQL_PL_ATOM || pl == SQL_PL_STRING || pl == SQL_PL_CODES
        if _odbc_is_binary_type(fSqlType)
            return SQL_C_BINARY
        elseif _odbc_is_text_type(fSqlType)
            return TEXT_CTYPE(ctxt)
        end
        return SQL_C_CHAR
    elseif pl == SQL_PL_INTEGER
        fSqlType == SQL_TIMESTAMP && return SQL_C_TIMESTAMP
        fSqlType == SQL_BIGINT && return SQL_C_SBIGINT              # 64-bit integers
        return SQL_C_SLONG
    elseif pl == SQL_PL_FLOAT
        return fSqlType == SQL_TIMESTAMP ? SQL_C_TIMESTAMP : SQL_C_DOUBLE
    elseif pl == SQL_PL_DATE
        return SQL_C_TYPE_DATE
    elseif pl == SQL_PL_TIME
        return SQL_C_TYPE_TIME
    elseif pl == SQL_PL_TIMESTAMP
        return SQL_C_TIMESTAMP
    end
    return error("odbc: CvtSqlToCType: unknown Prolog type $pl")            # assert(0)
end

# ORIGINAL: the case labels of the character types in `CvtSqlToCType`.
_odbc_is_text_type(t::SQLSMALLINT)::Bool =
    t == SQL_CHAR || t == SQL_VARCHAR || t == SQL_LONGVARCHAR || t == SQL_WCHAR ||
    t == SQL_WVARCHAR || t == SQL_WLONGVARCHAR

# ORIGINAL: the case labels of the binary types in `CvtSqlToCType`.
_odbc_is_binary_type(t::SQLSMALLINT)::Bool =
    t == SQL_BINARY || t == SQL_VARBINARY || t == SQL_LONGVARBINARY

# PORT: odbc.c plTypeID_to_pltype
# DIVERGES: the C's assert on another Prolog type is an error.
"The `PL_unify_chars` type of a Prolog type (odbc.c)."
function plTypeID_to_pltype(plTypeID::Int)::Int
    (plTypeID == SQL_PL_DEFAULT || plTypeID == SQL_PL_ATOM) && return Int(PL_ATOM)
    plTypeID == SQL_PL_STRING && return Int(PL_STRING)
    plTypeID == SQL_PL_CODES && return Int(PL_CODE_LIST)
    return error("odbc: plTypeID_to_pltype: unknown type $plTypeID")        # assert(0)
end

# PORT: odbc.c put_chars
"Unify `val` with the `len` bytes `chars` as the Prolog type asks (odbc.c)."
function put_chars(
    ld::PL_local_data{T}, val::term_t, plTypeID::Int, rep::Int, len::Int,
    chars::Vector{UInt8}
)::Bool where {T}
    return PL_unify_chars(ld, val, plTypeID_to_pltype(plTypeID) | rep, len, chars)
end

# PORT: odbc.c put_wchars
# SYNC: 10.1.21 0bf7917
"Unify `val` with the `len` SQLWCHAR units `chars` as the Prolog type asks (odbc.c)."
function put_wchars(
    ld::PL_local_data{T}, val::term_t, plTypeID::Int, len::Int,
    chars::Vector{SQLWCHAR}
)::Bool where {T}
    tmp = odbc_utf16_decode(chars, len)
    return PL_unify_wchars(ld, val, plTypeID_to_pltype(plTypeID), length(tmp), tmp)
end

#                  ******************************
#                  *       COLUMNS AND ROWS     *
#                  ******************************

# ORIGINAL: the length/indicator of sqlext.h for data of unknown length.
const SQL_NO_TOTAL = SQLLEN(-4)

# PORT: odbc.c pl_put_column
# SYNC: 10.1.21 6fc7c58
# DIVERGES: (1), (2), (6).
"Put column `nth` (0-based) of the current row in `col`; with `source(true)` as `column(Table, Column, Value)` (odbc.c)."
function pl_put_column(
    ld::PL_local_data{T}, st::odbc_state{T}, c::odbc_context{T}, nth::Int, col::term_t
)::Bool where {T}
    p = c.result[nth + 1]
    source = odbc_ison(c, CTX_SOURCE)
    cell = 0
    val = col

    if source
        cell = PL_new_term_refs(ld, 3)
        PL_put_atom(ld, cell + 0, p.source_table::T)
        PL_put_atom(ld, cell + 1, p.source_column::T)
        val = cell + 2
    end

    truncated = p.ptr_value != C_NULL && _odbc_is_truncated(p)
    ok = if p.ptr_value == C_NULL || truncated              # use SQLGetData()
        _odbc_put_get_data(ld, st, c, p, nth, val, truncated)
    elseif p.length_ind[] == SQL_NULL_DATA
        put_sql_null(ld, val, c.null) ? true : nothing
    else
        GC.@preserve p _odbc_put_bound(ld, c, p, val) ? true : nothing
    end
    ok === nothing && return false
    ok === :report && return report_status(ld, st, c)

    source && return PL_cons_functor_v(ld, col, _odbc_functor(ld, :column, 3), cell)
    return true
end

# ORIGINAL: the size of the terminating 0 of the C type of a column, an inline `switch` and `?:` in `pl_put_column`.
"The bytes of the 0 that ends a value of C type `cTypeID`."
function _odbc_pad(cTypeID::SQLSMALLINT)::Int
    cTypeID == SQL_C_CHAR && return sizeof(SQLCHAR)
    cTypeID == SQL_C_WCHAR && return sizeof(SQLWCHAR)
    return 0
end

# ORIGINAL: the test for `truncated` in `pl_put_column`.
"Whether the driver returned more than declared for the bound column `p`."
function _odbc_is_truncated(p::odbc_parameter)::Bool
    c = p.cTypeID
    ind = p.length_ind[]
    return ind != SQL_NULL_DATA &&
           (c == SQL_C_CHAR || c == SQL_C_WCHAR || c == SQL_C_BINARY) &&
           (ind < 0 || ind > p.len_value - _odbc_pad(c))
end

# ORIGINAL: the SQLGetData() arm of `pl_put_column`. It answers `true` with `val` filled, `nothing` where the C
# returns FALSE, and `:report` where the C returns `report_status(c)`.
"Fetch an unbound column with `SQLGetData` and put it in `val`."
function _odbc_put_get_data(
    ld::PL_local_data{T}, st::odbc_state{T}, c::odbc_context{T}, p::odbc_parameter{T},
    nth::Int, val::term_t, truncated::Bool
)::Union{Nothing, Bool, Symbol} where {T}
    get_data = odbc_symbol(ld, st, "SQLGetData")
    get_data === nothing && return nothing
    bufsize = 256
    data = zeros(UInt8, bufsize)
    len = 0                                                 # bytes of data received
    pad = _odbc_pad(p.cTypeID)                              # size of terminating 0
    first = true
    ind = Ref{SQLLEN}(0)
    column = SQLUSMALLINT(nth + 1)

    odbc_debugging(st, 2) &&
        _odbc_sdprintf(ld, "Fetching value for column $(nth + 1) using SQLGetData()\n")

    # Read the data in chunks. Never trust the length indicator to be the number of bytes written: it is the number of
    # bytes that remained before the call or SQL_NO_TOTAL. A driver may return more data than it announced.
    while true
        avail = bufsize - len

        c.rc = _odbc_get_data(get_data, c, column, p.cTypeID, data, len, avail, ind)
        c.rc == SQL_NO_DATA_FOUND && !first && break        # previous chunk was the last
        if c.rc != SQL_SUCCESS && c.rc != SQL_SUCCESS_WITH_INFO
            odbc_debugging(st, 1) &&
                _odbc_sdprintf(ld, "SQLGetData() returned $(Int(c.rc))\n")
            if truncated && first                           # driver does not support
                PL_representation_error(ld, "odbc_column_truncated")
                return nothing
            end
            return :report
        end
        left = Int(ind[])
        if first && left == SQL_NULL_DATA
            return put_sql_null(ld, val, c.null) ? true : nothing
        end
        first = false

        if left != SQL_NO_TOTAL && left >= 0 && left <= avail - pad
            len += left                                     # got all remaining data
            break
        end

        len += avail - pad                                  # buffer is full: more data
        newsize = if left != SQL_NO_TOTAL && left >= 0 && left < typemax(Int) - bufsize
            len + (left - (avail - pad)) + pad
        else
            bufsize * 2
        end
        newsize <= bufsize && (newsize = bufsize * 2)
        pad > 1 && (newsize = div(newsize + pad - 1, pad) * pad)    # keep wide chars aligned
        resize!(data, newsize)
        bufsize = newsize
    end

    ok = if p.cTypeID == SQL_C_WCHAR
        units = len ÷ sizeof(SQLWCHAR)
        wide = collect(reinterpret(SQLWCHAR, data[1:(units * sizeof(SQLWCHAR))]))
        put_wchars(ld, val, Int(p.plTypeID), units, wide)
    else
        rep = if p.cTypeID == SQL_C_BINARY
            Int(REP_ISO_LATIN_1)
        else
            c.connection.rep_flag
        end
        put_chars(ld, val, Int(p.plTypeID), rep, len, data)
    end
    return ok ? true : nothing
end

# ORIGINAL: one call of SQLGetData into `data` from the 0-based byte `offset`.
"Read at most `room` bytes of a column into `data` at `offset`; `ind` gets the length/indicator."
function _odbc_get_data(
    fn::Ptr{Cvoid}, c::odbc_context, column::SQLUSMALLINT, cTypeID::SQLSMALLINT,
    data::Vector{UInt8}, offset::Int, room::Int, ind::Base.RefValue{SQLLEN}
)::SQLRETURN
    return GC.@preserve data @ccall gc_safe = true $fn(
        c.hstmt::SQLHANDLE, column::SQLUSMALLINT, cTypeID::SQLSMALLINT,
        (pointer(data) + offset)::Ptr{UInt8}, room::SQLLEN, ind::Ref{SQLLEN}
    )::SQLRETURN
end

# ORIGINAL: the bytes of a bound column, copied out of the buffer the driver wrote.
"`n` elements of type `E` at the start of the column buffer of `p`."
function _odbc_bound(::Type{E}, p::odbc_parameter, n::Int)::Vector{E} where {E}
    out = Vector{E}(undef, n)
    GC.@preserve out unsafe_copyto!(pointer(out), Ptr{E}(p.ptr_value), n)
    return out
end

# ORIGINAL: `PL_cons_functor_v` over new integer references, as the date and time arms of `pl_put_column` build
# their terms.
"Put `name(values...)` of integers in `val`."
function _odbc_put_ints(
    ld::PL_local_data{T}, val::term_t, name::Symbol, values::NTuple{N, Int}
)::Bool where {T, N}
    av = PL_new_term_refs(ld, N)
    for i in 1:N
        PL_put_integer(ld, av + i - 1, values[i]) || return false
    end
    return PL_cons_functor_v(ld, val, _odbc_functor(ld, name, N), av)
end

# ORIGINAL: the `switch(p->cTypeID)` of `pl_put_column` for a bound column.
"Put the value in the buffer of `p` in `val`."
function _odbc_put_bound(
    ld::PL_local_data{T}, c::odbc_context{T}, p::odbc_parameter{T}, val::term_t
)::Bool where {T}
    ct = p.cTypeID
    pl = Int(p.plTypeID)
    len = Int(p.length_ind[])
    if ct == SQL_C_CHAR
        return put_chars(
            ld, val, pl, c.connection.rep_flag, len, _odbc_bound(UInt8, p, len)
        )
    elseif ct == SQL_C_WCHAR
        units = len ÷ sizeof(SQLWCHAR)
        return put_wchars(ld, val, pl, units, _odbc_bound(SQLWCHAR, p, units))
    elseif ct == SQL_C_BINARY
        return put_chars(
            ld, val, pl, Int(REP_ISO_LATIN_1), len, _odbc_bound(UInt8, p, len)
        )
    elseif ct == SQL_C_SLONG
        return PL_put_integer(ld, val, Int(unsafe_load(Ptr{SQLINTEGER}(p.ptr_value))))
    elseif ct == SQL_C_SBIGINT
        return PL_put_int64(ld, val, Int(unsafe_load(Ptr{Int64}(p.ptr_value))))
    elseif ct == SQL_C_DOUBLE
        return PL_put_float(ld, val, unsafe_load(Ptr{Float64}(p.ptr_value)))
    elseif ct == SQL_C_TYPE_DATE
        ds = unsafe_load(Ptr{DATE_STRUCT}(p.ptr_value))
        return _odbc_put_ints(ld, val, :date, (Int(ds.year), Int(ds.month), Int(ds.day)))
    elseif ct == SQL_C_TYPE_TIME
        ts = unsafe_load(Ptr{TIME_STRUCT}(p.ptr_value))
        return _odbc_put_ints(
            ld, val, :time, (Int(ts.hour), Int(ts.minute), Int(ts.second))
        )
    elseif ct == SQL_C_TIMESTAMP
        return _odbc_put_timestamp(
            ld, val, pl, unsafe_load(Ptr{SQL_TIMESTAMP_STRUCT}(p.ptr_value))
        )
    end
    return PL_warning(_query_gd(ld), ld, "ODBC: Unknown cTypeID: $(Int(ct))")
end

# ORIGINAL: the SQL_C_TIMESTAMP arm of `pl_put_column` (HAVE_TIMEGM, no USE_UTC: the other fields of `struct tm`
# are those of the local time now).
"Put a timestamp in `val` as `timestamp/7` or as seconds since the epoch."
function _odbc_put_timestamp(
    ld::PL_local_data{T}, val::term_t, pl::Int, ts::SQL_TIMESTAMP_STRUCT
)::Bool where {T}
    if pl == SQL_PL_DEFAULT || pl == SQL_PL_TIMESTAMP
        return _odbc_put_ints(
            ld, val, :timestamp,
            (
                Int(ts.year), Int(ts.month), Int(ts.day), Int(ts.hour), Int(ts.minute),
                Int(ts.second), Int(ts.fraction)
            )
        )
    elseif pl == SQL_PL_INTEGER || pl == SQL_PL_FLOAT
        tm = CTm()
        PL_localtime_r(floor(Int, time()), tm)
        tm.tm_year = Int32(ts.year) - Int32(1900)
        tm.tm_mon = Int32(ts.month) - Int32(1)
        tm.tm_mday = Int32(ts.day)
        tm.tm_hour = Int32(ts.hour)
        tm.tm_min = Int32(ts.minute)
        tm.tm_sec = Int32(ts.second)
        t = _c_mktime(tm)
        pl == SQL_PL_INTEGER && return PL_put_int64(ld, val, t)
        return PL_put_float(ld, val, Float64(t))            # TBD: fraction
    end
    return error("odbc: pl_put_column: unknown timestamp type $pl")          # assert(0)
end

# PORT: odbc.c pl_put_row
"Put the current row of the statement in `row` (odbc.c)."
function pl_put_row(
    ld::PL_local_data{T}, st::odbc_state{T}, row::term_t, c::odbc_context{T}
)::Bool where {T}
    columns = PL_new_term_refs(ld, Int(c.NumCols))
    for i in 0:(Int(c.NumCols) - 1)
        pl_put_column(ld, st, c, i, columns + i) || return false        # with exception
    end
    return PL_cons_functor_v(ld, row, c.db_row, columns)
end
