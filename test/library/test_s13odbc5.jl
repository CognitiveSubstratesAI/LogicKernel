# ORIGINAL: S13ODBC5, the parts of packages/odbc/odbc_data.jl that call no driver: the date and time readers,
# parameter binding, the fetch options, the statistics and the bound columns of a row. Contexts and buffers are built
# by hand. Needs odbc_exec.jl (the context's `id`, the SQL type numbers). NOT RUN when written: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _O5_LD = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld

# `name(args...)`, the arguments integers
function _o5_term(name::Symbol, args::Int...)
    ld = _O5_LD
    av = LK.PL_new_term_refs(ld, length(args))
    for (i, a) in enumerate(args)
        LK.PL_put_integer(ld, av + i - 1, a)
    end
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_cons_functor_v(ld, t, LK._odbc_functor(ld, name, length(args)), av)
    return t
end

# the list of the terms `refs`
function _o5_list(refs...)
    ld = _O5_LD
    l = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, l)
    for h in reverse(collect(refs))
        @test LK.PL_cons_list(ld, l, h, l)
    end
    return l
end

# the pending error as (name, arguments of the formal as text), then cleared
function _o5_error()
    ld = _O5_LD
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = LK.PL_new_term_ref(ld)
    a = LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, ex, formal)
    na = LK.PL_get_name_arity(ld, formal)
    @test LK._PL_get_arg(ld, 1, formal, a)
    first = LK.PL_get_atom(ld, a)
    error = (LK.sym_text(na[1]), first === nothing ? nothing : LK.sym_text(first))
    LK.PL_clear_exception(ld)
    return error
end

function _o5_param(cTypeID, plTypeID, buf::Vector{UInt8}, width::Int)
    return LK.odbc_parameter{_R}(
        cTypeID, LK.SQLSMALLINT(plTypeID), LK.SQLSMALLINT(0), LK.SQLSMALLINT(0),
        Ptr{Cvoid}(pointer(buf)), Ref{LK.SQLLEN}(width), LK.SQLLEN(0), 0, nothing, nothing,
        buf
    )
end

function _o5_context(params, result)
    cn = LK.odbc_connection{_R}(
        LK.CON_MAGIC, nothing, nothing, C_NULL, nothing, UInt32(0), 0, LK.SQLULEN(0),
        LK.ENC_UTF8, Int(LK.REP_UTF8), nothing, 1
    )
    return LK.odbc_context{_R}(
        LK.CTX_MAGIC, cn, C_NULL, C_NULL, LK.SQL_SUCCESS, params, result,
        LK.SQLSMALLINT(length(result)), LK.SQLSMALLINT(length(params)), LK.word(0),
        LK.SQLINTEGER(0), LK.SQLWCHAR[], UInt8[], 1, UInt32(0), nothing, nothing,
        LK.SQLULEN(0), nothing, 0
    )
end

@testset "odbc date and time readers [$(nameof(_R))]" begin
    ld = _O5_LD
    @test LK.get_date(ld, _o5_term(:date, 2026, 1, 2)) === LK.DATE_STRUCT(2026, 1, 2)
    @test LK.get_date(ld, _o5_term(:time, 2026, 1, 2)) === nothing
    @test LK.get_time(ld, _o5_term(:time, 3, 4, 5)) === LK.TIME_STRUCT(3, 4, 5)
    stamp = LK.get_timestamp(ld, _o5_term(:timestamp, 2026, 1, 2, 3, 4, 5, 60))
    @test stamp === LK.SQL_TIMESTAMP_STRUCT(2026, 1, 2, 3, 4, 5, 60)
    text(t) = String(LK.get_datetime(ld, t))
    @test text(_o5_term(:timestamp, 2026, 1, 2, 3, 4, 5, 60)) ==
        "2026-01-02 03:04:05.00000006"
    @test text(_o5_term(:timestamp, 2026, 1, 2, 3, 4, 5, 0)) == "2026-01-02 03:04:05."
    @test LK.get_datetime(ld, _o5_term(:date, 1, 2, 3)) === nothing
    @test LK.plTypeID_convert_flags(LK.SQL_PL_CODES) == (UInt32(LK.CVT_LIST), "code_list")
end

@testset "odbc bind_parameters [$(nameof(_R))]" begin
    ld = _O5_LD
    st = LK.odbc_state{_R}()
    ibuf = zeros(UInt8, 8)
    cbuf = zeros(UInt8, 8)
    GC.@preserve ibuf cbuf begin
        pi = _o5_param(LK.SQL_C_SLONG, LK.SQL_PL_DEFAULT, ibuf, 4)
        pc = _o5_param(LK.SQL_C_CHAR, LK.SQL_PL_DEFAULT, cbuf, 3)
        ctxt = _o5_context([pi, pc], typeof(pi)[])
        n = LK.PL_new_term_ref(ld)
        LK.PL_put_integer(ld, n, 7)
        a = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, a, LK.mk_sym(_R, :abc))
        @test LK.bind_parameters(ld, st, ctxt, _o5_list(n, a))
        @test reinterpret(Int32, ibuf[1:4])[1] == 7 && pi.len_value == 4
        @test cbuf[1:4] == [UInt8('a'), UInt8('b'), UInt8('c'), 0x00] && pc.len_value == 3
        long = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, long, LK.mk_sym(_R, :abcd))
        @test !LK.bind_parameters(ld, st, ctxt, _o5_list(n, long))
        @test _o5_error()[1] == "representation_error"
        # 10.1.21: the list must have as many elements as the statement has parameters
        for bad in (_o5_list(n, a, n), _o5_list(n), _o5_list())
            @test !LK.bind_parameters(ld, st, ctxt, bad)
            @test _o5_error() == ("domain_error", "odbc_parameter_count")
        end
        @test !LK.bind_parameters(ld, st, ctxt, a)
        @test _o5_error() == ("type_error", "list")
        open = LK.PL_new_term_ref(ld)
        @test LK.PL_cons_list(ld, open, n, LK.PL_new_term_ref(ld))
        @test !LK.bind_parameters(ld, st, ctxt, open)
        @test _o5_error() == ("type_error", "list")
    end
    wbuf = zeros(UInt8, 16)
    GC.@preserve wbuf begin
        w = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, w, LK.mk_sym(_R, Symbol("a\U1f600")))
        pw = _o5_param(LK.SQL_C_WCHAR, LK.SQL_PL_DEFAULT, wbuf, 6)
        @test LK.bind_parameters(ld, st, _o5_context([pw], typeof(pw)[]), _o5_list(w))
        @test reinterpret(UInt16, wbuf[1:8]) == [0x0061, 0xd83d, 0xde00, 0x0000]
        @test pw.len_value == 6
        pw.length_ind[] = 4                                     # two units: the pair does not fit
        @test !LK.bind_parameters(ld, st, _o5_context([pw], typeof(pw)[]), _o5_list(w))
        @test _o5_error()[1] == "representation_error"
    end
end

@testset "odbc fetch options and statistics [$(nameof(_R))]" begin
    ld = _O5_LD
    @test LK.get_scroll_param(ld, _o5_term(:absolute, 3)) ==
        (LK.SQL_FETCH_ABSOLUTE, 3)
    @test LK.get_scroll_param(ld, _o5_term(:frob, 3)) === nothing
    @test _o5_error() == ("domain_error", "fetch_option")
    st = LK.odbc_state{_R}()
    st.statistics.statements_created = 2
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_functor(ld, t, LK._odbc_functor(ld, :statements, 2))
    @test LK.odbc_statistics_1(ld, st, t)
    a = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, t, a) && LK.PL_get_integer(ld, a) == 2
end

@testset "odbc bound columns of a row [$(nameof(_R))]" begin
    ld = _O5_LD
    st = LK.odbc_state{_R}()
    dbuf = collect(reinterpret(UInt8, [LK.DATE_STRUCT(2026, 1, 2)]))
    cbuf = Vector{UInt8}("hi\0")
    GC.@preserve dbuf cbuf begin
        d = _o5_param(LK.SQL_C_TYPE_DATE, LK.SQL_PL_DATE, dbuf, 6)
        c = _o5_param(LK.SQL_C_CHAR, LK.SQL_PL_ATOM, cbuf, 2)
        c.len_value = 3                                         # the size of the bound buffer
        ctxt = _o5_context(typeof(d)[], [d, c])
        v = LK.PL_new_term_ref(ld)
        @test LK.pl_put_column(ld, st, ctxt, 0, v)
        a = LK.PL_new_term_ref(ld)
        @test LK.PL_get_arg(ld, 1, v, a) && LK.PL_get_integer(ld, a) == 2026
        w = LK.PL_new_term_ref(ld)
        @test LK.pl_put_column(ld, st, ctxt, 1, w)
        @test LK.sym_text(LK.PL_get_atom(ld, w)) == "hi"
    end
end

@testset "odbc type names (odbc_exec.jl) [$(nameof(_R))]" begin
    ld = _O5_LD
    @test LK.sql_type_name(LK.SQL_INTEGER) == "integer"
    @test LK.sql_type_name(LK.SQLSMALLINT(999)) == "?"
    @test LK.get_sqltype_from_atom(ld, LK.mk_sym(_R, :integer)) == LK.SQL_INTEGER
    @test LK.get_sqltype_from_atom(ld, LK.mk_sym(_R, :frob)) === nothing
    @test LK.pl_type_name(LK.SQLSMALLINT(LK.SQL_PL_DATE)) == "date"
    @test LK.pl_type_name(LK.SQLSMALLINT(99)) == "?"
    @test LK.sql_c_type_name(LK.SQL_C_SLONG) == "slong"
    @test LK.sql_c_type_name(LK.SQLSMALLINT(999)) == "?"
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, LK.mk_sym(_R, :integer))
    @test LK.get_pltype(ld, t) == LK.SQL_PL_INTEGER
    LK.PL_put_atom(ld, t, LK.mk_sym(_R, :frob))
    @test LK.get_pltype(ld, t) === nothing
    @test _o5_error() == ("domain_error", "sql_prolog_type")
    LK.PL_put_integer(ld, t, 1)
    @test LK.get_pltype(ld, t) === nothing
    @test _o5_error() == ("type_error", "atom")
end
