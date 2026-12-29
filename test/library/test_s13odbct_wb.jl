# ORIGINAL: S13ODBCT, white box of packages/odbc/odbc.jl and odbc_exec.jl with a STUB driver: a C file written here,
# compiled with `cc` into a temporary directory and put in `odbc_state.libodbc`, so no libodbc is needed. Line numbers
# are packages/odbc/odbc.c at 8bc416c67403. NOT RUN when written (edit-only): gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
# with a big integer payload: a row asks for an integer beyond int64
const _R = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _OT_LD = LK.PL_local_data{_R}(LK.PL_global_data{_R}())

const _OT_STUB = raw"""
#include <string.h>
typedef void *H; typedef short SMALL; typedef unsigned short USMALL; typedef long LEN; typedef unsigned long ULEN;
static int ncols, nparams, rows, fetched;
static SMALL ctype[16], dtype; static ULEN csize[16], dsize;
static void *cbuf[16]; static LEN clen[16]; static LEN *cind[16];
static char cdata[16][64]; static LEN cbytes[16], cval[16];
static SMALL pctype[16], psqltype[16], pscale[16]; static ULEN pcolsize[16]; static void *pptr[16];
static LEN plen[16], affected;
static int err_rce; static int err_native;
void stub_reset(void) { ncols = nparams = rows = fetched = 0; err_rce = 100; affected = 0; }
void stub_cols(int n) { ncols = n; }
void stub_col(int i, int type, long size) { ctype[i] = type; csize[i] = size; }
void stub_data(int i, const char *p, long n, long ind) { memcpy(cdata[i], p, n); cbytes[i] = n; cval[i] = ind; }
void stub_rows(int n) { rows = n; fetched = 0; }
void stub_affected(long n) { affected = n; }
long stub_col_len(int i) { return clen[i]; }
void stub_params(int n, int type, long size) { nparams = n; dtype = type; dsize = size; }
int stub_ctype(int i) { return pctype[i]; }
static int envs_freed;
int stub_envs_freed(int i) { return envs_freed; }
SMALL SQLFreeEnv(H env) { envs_freed += (long)env; return 0; }
int stub_sqltype(int i) { return psqltype[i]; }
int stub_scale(int i) { return pscale[i]; }
long stub_colsize(int i) { return (long)pcolsize[i]; }
long stub_lenval(int i) { return plen[i]; }
long stub_ptr(int i) { return (long)pptr[i]; }
void stub_error(int rce, int native) { err_rce = rce; err_native = native; }
SMALL SQLNumResultCols(H h, SMALL *n) { *n = ncols; return 0; }
SMALL SQLDescribeCol(H h, USMALL i, unsigned char *name, SMALL room, SMALL *nlen, SMALL *type, ULEN *size,
                     SMALL *digits, SMALL *nullable)
{ strcpy((char *)name, "c"); *nlen = 1; *type = ctype[i-1]; *size = csize[i-1]; *digits = 0; *nullable = 1; return 0; }
SMALL SQLBindCol(H h, USMALL i, SMALL type, void *buf, LEN len, LEN *ind)
{ cbuf[i-1] = buf; clen[i-1] = len; cind[i-1] = ind; return 0; }
SMALL SQLFetch(H h)
{ int i; if (fetched >= rows) return 100; fetched++;
  for (i = 0; i < ncols; i++) { memcpy(cbuf[i], cdata[i], cbytes[i]); *cind[i] = cval[i]; } return 0; }
SMALL SQLRowCount(H h, LEN *n) { *n = affected; return 0; }
SMALL SQLFreeStmt(H h, USMALL option) { return 0; }
SMALL SQLNumParams(H h, SMALL *n) { *n = nparams; return 0; }
SMALL SQLDescribeParam(H h, USMALL i, SMALL *type, ULEN *size, SMALL *scale, SMALL *nullable)
{ *type = dtype; *size = dsize; *scale = 0; *nullable = 1; return 0; }
SMALL SQLBindParameter(H h, USMALL i, SMALL io, SMALL ct, SMALL st, ULEN size, SMALL scale, void *ptr,
                       LEN max, LEN *lenp)
{ int k = i - 1; pctype[k] = ct; psqltype[k] = st; pcolsize[k] = size; pscale[k] = scale; pptr[k] = ptr;
  plen[k] = lenp ? *lenp : -999; return 0; }
SMALL SQLError(H env, H dbc, H stmt, unsigned char *state, int *native, unsigned char *msg, SMALL room, SMALL *len)
{ if (err_rce == 100) return 100;
  strcpy((char *)state, "42000"); *native = err_native; strcpy((char *)msg, "bad thing"); *len = 9; return err_rce; }
/* mode 0: the length that is left; 1: SQL_NO_TOTAL while there is more; 2: 300 announced first; 3: fails; 4: NULL */
static char gdata[4096]; static long gsize, goff; static int gmode, gcalls;
void stub_get(const char *p, long n, int mode) { memcpy(gdata, p, n); gsize = n; goff = 0; gmode = mode; gcalls = 0; }
int stub_get_calls(int i) { return gcalls; }
SMALL SQLGetData(H h, USMALL i, SMALL type, void *buf, LEN room, LEN *ind)
{ long left = gsize - goff, pad = type == 1 ? 1 : type == -8 ? 2 : 0, n = left;
  gcalls++;
  if (gmode == 3) return -1;
  if (gmode == 4) { if (gcalls > 1) return 100; *ind = -1; return 0; }
  if (left == 0 && goff > 0) return 100;
  if (n > room - pad) n = room - pad;
  memcpy(buf, gdata + goff, n); memset((char *)buf + n, 0, pad);
  *ind = gmode == 1 && n < left ? -4 : gmode == 2 && goff == 0 ? 300 : left;
  goff += n; return n < left ? 1 : 0; }
"""

const _OT_SO = let dir = mktempdir()
    src = joinpath(dir, "stub.c")
    so = joinpath(dir, "stub.so")
    write(src, _OT_STUB)
    run(`cc -shared -fPIC -o $so $src`)
    so
end

const _OT_HANDLE = LK.PL_dlopen(_OT_SO, 2)
_ot_sym(name::Symbol)::Ptr{Cvoid} = LK.PL_dlsym(_OT_HANDLE, String(name))
_ot_reset() = ccall(_ot_sym(:stub_reset), Cvoid, ())
_ot_get(name::Symbol, i::Int) = Int(ccall(_ot_sym(name), Clong, (Cint,), i))
_ot_geti(name::Symbol, i::Int) = Int(ccall(_ot_sym(name), Cint, (Cint,), i))
_ot_col(i::Int, type, size::Int) =
    ccall(_ot_sym(:stub_col), Cvoid, (Cint, Cint, Clong), i, type, size)
_ot_data(i::Int, bytes::Vector{UInt8}, ind::Int) = ccall(
    _ot_sym(:stub_data), Cvoid, (Cint, Ptr{UInt8}, Clong, Clong), i, bytes,
    length(bytes), ind
)

function _ot_state()
    st = LK.odbc_state{_R}()
    st.libodbc = _OT_HANDLE
    return st
end

function _ot_context(; encoding=LK.ENC_UTF8, flags=UInt32(0))
    cn = LK.odbc_connection{_R}(
        LK.CON_MAGIC, nothing, nothing, C_NULL, nothing, UInt32(0), 0, LK.SQLULEN(0),
        encoding, Int(LK.REP_UTF8), nothing, 1
    )
    return LK.odbc_context{_R}(
        LK.CTX_MAGIC, cn, C_NULL, C_NULL, LK.SQL_SUCCESS, LK.odbc_parameter{_R}[],
        LK.odbc_parameter{_R}[], LK.SQLSMALLINT(0), LK.SQLSMALLINT(0), LK.word(0),
        LK.SQLINTEGER(0), LK.SQLWCHAR[], UInt8[], 1, flags, nothing, nothing,
        LK.SQLULEN(1000), nothing, 0
    )
end

function _ot_atom(name::String)
    t = LK.PL_new_term_ref(_OT_LD)
    @test LK.PL_put_atom(_OT_LD, t, LK.mk_sym(_R, Symbol(name)))
    return t
end

function _ot_int(i::Int)
    t = LK.PL_new_term_ref(_OT_LD)
    @test LK.PL_put_integer(_OT_LD, t, i)
    return t
end

# `name(args...)`
function _ot_term(name::String, args...)
    ld = _OT_LD
    av = LK.PL_new_term_refs(ld, length(args))
    for (i, a) in enumerate(args)
        LK.PL_put_term(ld, av + i - 1, a)
    end
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_cons_functor_v(ld, t, LK._odbc_functor(ld, Symbol(name), length(args)), av)
    return t
end

# the list of the terms `refs`, ending in `tail`
function _ot_list(refs...; tail=nothing)
    ld = _OT_LD
    l = LK.PL_new_term_ref(ld)
    tail === nothing ? LK.PL_put_nil(ld, l) : LK.PL_put_term(ld, l, tail)
    for h in reverse(collect(refs))
        @test LK.PL_cons_list(ld, l, h, l)
    end
    return l
end

_ot_text(t)::String =
    LK.text_string(LK.PL_get_text(_OT_LD, t, LK.CVT_ATOMIC | LK.CVT_WRITE))

# argument `i` of `t`
function _ot_arg(i::Int, t)
    a = LK.PL_new_term_ref(_OT_LD)
    @test LK._PL_get_arg(_OT_LD, i, t, a)
    return a
end

_ot_name(t)::String = LK.sym_text(LK.PL_get_name_arity(_OT_LD, t)[1])

# the pending error as (name, arguments of the formal as text), then cleared
function _ot_error()
    ex = LK.PL_exception(_OT_LD, 0)
    ex == 0 && return nothing
    formal = _ot_arg(1, ex)
    na = LK.PL_get_name_arity(_OT_LD, formal)
    args = String[_ot_text(_ot_arg(i, formal)) for i in 1:na[2]]
    name = LK.sym_text(na[1])
    LK.PL_clear_exception(_OT_LD)
    return (name, args)
end

# `set_statement_options` of the option list on a new context: (answer, context, error)
function _ot_options(list)
    c = _ot_context()
    ok = LK.set_statement_options(_OT_LD, c, list)
    return (ok, c, _ot_error())
end

# odbc.c 2593-2660
@testset "odbc statement options [$(nameof(_R))]" begin
    ok, c, e = _ot_options(_ot_list())
    @test ok && e === nothing && c.flags == 0

    ok, c, e = _ot_options(
        _ot_list(
            _ot_term("source", _ot_atom("true")),
            _ot_term("fetch", _ot_atom("fetch")),
            _ot_term("wide_column_threshold", _ot_int(10))
        )
    )
    @test ok && e === nothing
    @test LK.odbc_ison(c, LK.CTX_SOURCE)
    @test LK.odbc_ison(c, LK.CTX_NOAUTO)
    @test c.max_nogetdata == 10

    ok, c, e = _ot_options(
        _ot_list(
            _ot_term("source", _ot_atom("false")),
            _ot_term("fetch", _ot_atom("fetch")),
            _ot_term("fetch", _ot_atom("auto"))
        )
    )
    @test ok && !LK.odbc_ison(c, LK.CTX_SOURCE) && !LK.odbc_ison(c, LK.CTX_NOAUTO)

    ok, _, e = _ot_options(_ot_list(_ot_term("fetch", _ot_atom("other"))))
    @test !ok && e == ("domain_error", ["fetch", "other"])
    ok, _, e = _ot_options(_ot_list(_ot_atom("foo")))
    @test !ok && e == ("domain_error", ["odbc_option", "foo"])
    ok, _, e = _ot_options(_ot_list(; tail=_ot_atom("x")))
    @test !ok && e == ("type_error", ["list", "x"])
end

# odbc.c 2565-2590 and 3104-3140
@testset "odbc column types option [$(nameof(_R))]" begin
    ok, c, e = _ot_options(
        _ot_list(_ot_term("types", _ot_list(_ot_atom("integer"), _ot_atom("codes"))))
    )
    @test ok && e === nothing
    @test c.NumCols == 2
    @test [p.plTypeID for p in c.result] == [4, 2]        # odbc.c 209-217
    ok, _, e = _ot_options(_ot_list(_ot_term("types", _ot_list(_ot_atom("foo")))))
    @test !ok && e == ("domain_error", ["sql_prolog_type", "foo"])
    ok, _, e = _ot_options(_ot_list(_ot_term("types", _ot_list(_ot_int(1)))))
    @test !ok && e == ("type_error", ["atom", "1"])
end

# odbc.c 4216-4312; the SQL and C type numbers are those of ODBC 3
@testset "odbc SQL to C type [$(nameof(_R))]" begin
    st = _ot_state()
    cvt(sql, pl; encoding=LK.ENC_UTF8) = Int(
        LK.CvtSqlToCType(
            _OT_LD, st, _ot_context(; encoding=encoding, flags=LK.CTX_SILENT),
            LK.SQLSMALLINT(sql), LK.SQLSMALLINT(pl)
        )
    )
    # default: CHAR VARCHAR LONGVARCHAR DECIMAL NUMERIC -> C_CHAR; BINARY.. -> C_BINARY; REAL.. -> C_DOUBLE;
    # BIT TINYINT SMALLINT INTEGER -> C_SLONG; BIGINT -> C_SBIGINT; dates and times; unknown -> C_CHAR
    table = [
        1 => 1, 12 => 1, -1 => 1, 3 => 1, 2 => 1, -2 => -2, -3 => -2, -4 => -2, 7 => 8,
        6 => 8, 8 => 8, -7 => -16, -6 => -16, 5 => -16, 4 => -16, -5 => -25, 9 => 91,
        91 => 91, 10 => 92, 92 => 92, 11 => 11, 93 => 11, 1234 => 1
    ]
    for (sql, c) in table
        @test (sql, cvt(sql, 0)) == (sql, c)
    end
    for wide in (-8, -9, -10), pl in (0, 1)
        @test cvt(wide, pl) == 1
        @test cvt(wide, pl; encoding=LK.ENC_SQLWCHAR) == -8
    end
    # 10.1.21: the character types too, and no other type
    for char in (1, 12, -1), pl in (0, 1, 2, 3)
        @test cvt(char, pl; encoding=LK.ENC_SQLWCHAR) == -8
    end
    @test cvt(3, 0; encoding=LK.ENC_SQLWCHAR) == 1 &&
        cvt(4, 1; encoding=LK.ENC_SQLWCHAR) == 1
    @test cvt(-3, 3) == -2 && cvt(4, 3) == 1               # string
    @test cvt(93, 4) == -16                 # integer: SQL_TYPE_TIMESTAMP is no special case
    @test cvt(11, 4) == 11 && cvt(-5, 4) == -25 && cvt(8, 4) == -16
    @test cvt(11, 5) == 11 && cvt(4, 5) == 8               # float
    @test cvt(1, 7) == 91 && cvt(1, 6) == 92 && cvt(1, 8) == 11
end

# `declare_parameters` of the list on a statement with `n` parameters described as INTEGER: (answer, context, error)
function _ot_declare(list, n::Int; encoding=LK.ENC_UNKNOWN)
    _ot_reset()
    ccall(_ot_sym(:stub_params), Cvoid, (Cint, Cint, Clong), n, 4, 10)
    c = _ot_context(; encoding=encoding)
    ok = LK.declare_parameters(_OT_LD, _ot_state(), c, list)
    return (ok, c, _ot_error())
end

# odbc.c 3196-3380
@testset "odbc parameter declaration [$(nameof(_R))]" begin
    var = LK.PL_new_term_ref(_OT_LD)
    list = _ot_list(
        _ot_atom("integer"),
        _ot_term("char", _ot_int(3)),
        _ot_term("char", _ot_int(20)),
        _ot_term("decimal", _ot_int(10), _ot_int(2)),
        _ot_atom("varchar"),
        _ot_atom("date"),
        _ot_atom("timestamp"),
        _ot_atom("double"),
        _ot_atom("bigint"),
        var
    )
    ok, c, e = _ot_declare(list, 10)
    @test ok && e === nothing
    @test c.NumParams == 10
    @test [_ot_geti(:stub_sqltype, i) for i in 0:9] == [4, 1, 1, 3, 12, 9, 11, 8, -5, 4]
    @test [_ot_geti(:stub_ctype, i) for i in 0:9] ==
        [-16, 1, 1, 1, 1, 91, 11, 8, -25, -16]
    # the column size bound is `length_ind`: size * character_size, the decimal with 2 more
    @test [_ot_get(:stub_colsize, i) for i in 1:3] == [3, 20, 12]
    @test _ot_geti(:stub_scale, 3) == 2
    # 3+1 bytes fit in PARAM_BUFSIZE; the others are allocated
    @test _ot_get(:stub_ptr, 1) == Int(pointer(c.params[2].buf))
    @test _ot_get(:stub_ptr, 2) != Int(pointer(c.params[3].buf))
    # no size: SQLPutData, the pointer is the parameter number, SQL_LEN_DATA_AT_EXEC(0) = -100
    @test _ot_get(:stub_ptr, 4) == 5 && _ot_get(:stub_lenval, 4) == -100
    @test [_ot_get(:stub_lenval, i) for i in (0, 5, 6, 7, 8, 9)] == [4, 6, 16, 8, 8, 4]
    # the variable is unified with `default > integer`
    @test _ot_name(var) == ">"
    @test (_ot_text(_ot_arg(1, var)), _ot_text(_ot_arg(2, var))) == ("default", "integer")

    # UTF-8: 4 bytes a character
    ok, c, e = _ot_declare(
        _ot_list(_ot_term("char", _ot_int(3))), 1; encoding=LK.ENC_UTF8
    )
    @test ok && _ot_get(:stub_colsize, 0) == 12
    @test _ot_get(:stub_ptr, 0) != Int(pointer(c.params[1].buf))

    ok, _, e = _ot_declare(_ot_list(_ot_atom("integer")), 2)
    @test !ok && e == ("domain_error", ["length", "[integer]"])    # the culprit is the list (odbc.c:3216)
    ok, _, e = _ot_declare(_ot_list(_ot_atom("foo")), 1)
    @test !ok && e == ("domain_error", ["parameter_type", "foo"])
    ok, _, e = _ot_declare(_ot_list(_ot_int(1)), 1)
    @test !ok && e == ("type_error", ["parameter_type", "1"])
    ok, c, e = _ot_declare(_ot_list(), 0)
    @test ok && isempty(c.params)
end

# odbc.c 2284-2440: the bound length of each column
@testset "odbc column buffer sizes [$(nameof(_R))]" begin
    _ot_reset()
    # (SQL type, column size, bound length); nothing: left to SQLGetData
    cols = [
        (1, 3, 24), (4, 10, 4), (-5, 19, 8), (8, 15, 8), (91, 10, 6), (93, 23, 16),
        (-1, 100, 101)
    ]
    cols2 = [(-1, 2000, nothing), (12, 0, nothing), (-2, 5, 24), (92, 8, 6)]
    for set in (cols, cols2)
        ccall(_ot_sym(:stub_cols), Cvoid, (Cint,), length(set))
        for (i, (type, size, _)) in enumerate(set)
            _ot_col(i - 1, type, size)
        end
        c = _ot_context()
        @test LK.prepare_result(_OT_LD, _ot_state(), c)
        for (i, (_, _, len)) in enumerate(set)
            p = c.result[i]
            if len === nothing
                @test p.ptr_value == C_NULL
            else
                @test (i, _ot_get(:stub_col_len, i - 1), p.len_value) == (i, len, len)
                @test (p.ptr_value == Ptr{Cvoid}(pointer(p.buf))) == (len <= 8)
            end
        end
    end
    # wide characters: sizeof(wchar_t) * (size + 1)
    ccall(_ot_sym(:stub_cols), Cvoid, (Cint,), 1)
    _ot_col(0, -9, 3)
    c = _ot_context(; encoding=LK.ENC_SQLWCHAR)
    @test LK.prepare_result(_OT_LD, _ot_state(), c)
    @test c.result[1].len_value == sizeof(Cwchar_t) * 4
end

# odbc.c 2449-2560 and 4384-4680: the bound buffers, as the driver fills them, become the row
@testset "odbc row from the column buffers [$(nameof(_R))]" begin
    ld = _OT_LD
    _ot_reset()
    ccall(_ot_sym(:stub_cols), Cvoid, (Cint,), 3)
    _ot_col(0, 4, 10)
    _ot_col(1, 12, 5)
    _ot_col(2, 4, 10)
    _ot_data(0, collect(reinterpret(UInt8, [Int32(-42)])), 4)
    _ot_data(1, collect(codeunits("abc")), 2)
    _ot_data(2, UInt8[0, 0, 0, 0], -1)                      # SQL_NULL_DATA
    ccall(_ot_sym(:stub_rows), Cvoid, (Cint,), 1)
    row = LK.PL_new_term_ref(ld)
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.odbc_row(ld, _ot_state(), _ot_context(), row) == LK.FTRUE
    @test _ot_name(row) == "row"
    @test [_ot_text(_ot_arg(i, row)) for i in 1:3] == ["-42", "ab", "\$null\$"]
    LK.PL_discard_foreign_frame(ld, fid)

    # no columns: `affected(Rows)`
    _ot_reset()
    ccall(_ot_sym(:stub_affected), Cvoid, (Clong,), 3)
    row = LK.PL_new_term_ref(ld)
    @test LK.odbc_row(ld, _ot_state(), _ot_context(), row) == LK.FTRUE
    @test _ot_name(row) == "affected" && _ot_text(_ot_arg(1, row)) == "3"
end

# odbc.c 354-460
@testset "odbc error records [$(nameof(_R))]" begin
    ld = _OT_LD
    st = _ot_state()
    set(rce, native) = ccall(_ot_sym(:stub_error), Cvoid, (Cint, Cint), rce, native)
    report(rc) = LK.odbc_report(ld, st, C_NULL, C_NULL, C_NULL, LK.SQLRETURN(rc))

    _ot_reset()
    set(0, 7)
    fid = LK.PL_open_foreign_frame(ld)
    @test !report(-1)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    @test _ot_name(ex) == "error"
    formal = _ot_arg(1, ex)
    @test _ot_name(formal) == "odbc"
    @test [_ot_text(_ot_arg(i, formal)) for i in 1:3] == ["42000", "7", "bad thing"]
    @test LK.PL_is_variable(ld, _ot_arg(2, ex))
    LK.PL_clear_exception(ld)
    LK.PL_discard_foreign_frame(ld, fid)

    set(100, 0)                                             # SQL_NO_DATA_FOUND, not an error
    @test report(0)
    @test LK.PL_exception(ld, 0) == 0

    c = _ot_context(; flags=LK.CTX_SILENT)
    set(0, 7)
    for rc in (0, 1, 100)
        c.rc = LK.SQLRETURN(rc)
        @test LK.report_status(ld, st, c)
    end
    c.rc = LK.SQLRETURN(-1)
    @test !LK.report_status(ld, st, c)
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end

# S13SUSPP: the three codes were used and defined nowhere.
@testset "CvtSqlToCType: the date and time codes of ODBC 3 drivers (sql.h 91, 92, 93)" begin
    st = _ot_state()
    ctxt = _ot_context()
    for (code, want) in
        ((91, LK.SQL_C_TYPE_DATE), (92, LK.SQL_C_TYPE_TIME), (93, LK.SQL_C_TIMESTAMP))
        got = LK.CvtSqlToCType(
            _OT_LD, st, ctxt, LK.SQLSMALLINT(code), LK.SQLSMALLINT(LK.SQL_PL_DEFAULT)
        )
        @test got == want
    end
end

# S13JOINCK: free_nulldef called PL_erase without the database.
@testset "odbc null(Term): the last reference gives the record's atom back (odbc.c free_nulldef)" begin
    ld = _OT_LD
    a = LK.mk_sym(_R, :s13mutl_null)
    function refs()
        rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(LK._atom_word!(ld, a)))
        return LK.ATOM_REF_COUNT(@atomic rec.references)
    end
    nd = LK.nulldef_spec(ld, _ot_term("none", _ot_atom("s13mutl_null")))
    @test nd.nulltype == LK.NULL_RECORD
    n = refs()
    @test LK.clone_nulldef(nd) === nd
    LK.free_nulldef(ld, nd)                                 # the clone's reference: the record stays
    @test nd.references == 1 && refs() == n
    LK.free_nulldef(ld, nd)
    @test nd.references == 0 && refs() == n - 1
end

# odbc.c 690-810: null, null(Atom), null(_), null(f(_)) and any other term. Expected: the C, there is no driver here.
@testset "odbc the four representations of NULL (odbc.c nulldef_spec, put_sql_null, is_sql_null)" begin
    ld = _OT_LD
    put(nd) = (t=LK.PL_new_term_ref(ld); (LK.put_sql_null(ld, t, nd), t))
    # the default is no representation at all
    @test LK.nulldef_spec(ld, _ot_atom("\$null\$")) === nothing
    ok, t = put(nothing)
    @test ok && _ot_text(t) == "\$null\$"
    @test LK.is_sql_null(ld, t, nothing) && !LK.is_sql_null(ld, _ot_atom("null"), nothing)
    # an atom
    nd = LK.nulldef_spec(ld, _ot_atom("none"))
    @test nd.nulltype == LK.NULL_ATOM && nd.references == 1
    ok, t = put(nd)
    @test ok && _ot_text(t) == "none"
    @test LK.is_sql_null(ld, t, nd) && !LK.is_sql_null(ld, _ot_atom("null"), nd)
    # an unbound variable
    nd = LK.nulldef_spec(ld, LK.PL_new_term_ref(ld))
    @test nd.nulltype == LK.NULL_VAR
    ok, t = put(nd)
    @test ok && LK.PL_is_variable(ld, t)
    @test LK.is_sql_null(ld, t, nd) && !LK.is_sql_null(ld, _ot_int(1), nd)
    # a term with one unbound argument: its functor, whatever the argument is
    nd = LK.nulldef_spec(ld, _ot_term("no", LK.PL_new_term_ref(ld)))
    @test nd.nulltype == LK.NULL_FUNCTOR
    ok, t = put(nd)
    @test ok && _ot_name(t) == "no" && LK.PL_is_variable(ld, _ot_arg(1, t))
    @test LK.is_sql_null(ld, _ot_term("no", _ot_int(3)), nd)
    @test !LK.is_sql_null(ld, _ot_term("no", _ot_int(3), _ot_int(4)), nd)
    @test !LK.is_sql_null(ld, _ot_atom("no"), nd)
    # any other term: a record
    nd = LK.nulldef_spec(ld, _ot_term("no", _ot_int(3)))
    @test nd.nulltype == LK.NULL_RECORD
    ok, t = put(nd)
    @test ok && _ot_text(_ot_arg(1, t)) == "3"
    @test LK.is_sql_null(ld, t, nd) && !LK.is_sql_null(ld, _ot_term("no", _ot_int(4)), nd)
end

# odbc.c 860-1160: findall(Template, row(X, Y)), every kind of term in the template
function _ot_findall(; flags=UInt32(0), template=nothing)
    ld = _OT_LD
    x, y = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    f = LK.PL_new_term_ref(ld)
    @test LK.PL_put_float(ld, f, 1.5)
    s = LK.PL_new_term_ref(ld)
    @test LK.PL_put_string_nchars(ld, s, 3, Vector{UInt8}(codeunits("txt")))
    if template === nothing
        free = LK.PL_new_term_ref(ld)
        inner = _ot_term("g", x, _ot_atom("a"), f, s)
        template = _ot_term("t", y, inner, _ot_int(-7), free, _ot_list(x))
    end
    c = _ot_context(; flags)
    ok = LK.set_statement_options(
        ld, c, _ot_list(_ot_term("findall", template, _ot_term("row", x, y)))
    )
    return (ok, c, _ot_error())
end

@testset "odbc findall(Template, Row): one instance of the template a row [$(nameof(_R))]" begin
    ld = _OT_LD
    for flags in (UInt32(0), LK.CTX_PERSISTENT)
        _ot_reset()
        ccall(_ot_sym(:stub_cols), Cvoid, (Cint,), 2)
        _ot_col(0, 4, 10)
        _ot_col(1, 12, 5)
        _ot_data(0, collect(reinterpret(UInt8, [Int32(-42)])), 4)
        _ot_data(1, collect(codeunits("abc")), 2)
        ccall(_ot_sym(:stub_rows), Cvoid, (Cint,), 2)
        ok, c, error = _ot_findall(; flags)
        @test ok && error === nothing
        rows = LK.PL_new_term_ref(ld)
        @test LK.odbc_row(ld, _ot_state(), c, rows) == LK.FTRUE
        n = 0
        tail, head = LK.PL_copy_term_ref(ld, rows), LK.PL_new_term_ref(ld)
        while LK.PL_get_list(ld, tail, head, tail)
            n += 1
            @test _ot_name(head) == "t" && _ot_text(_ot_arg(1, head)) == "ab"
            inner = _ot_arg(2, head)
            @test [_ot_text(_ot_arg(i, inner)) for i in 1:4] == ["-42", "a", "1.5", "txt"]
            @test LK.PL_get_float(ld, _ot_arg(3, inner)) === 1.5
            @test LK.PL_get_string(ld, _ot_arg(4, inner)) == codeunits("txt")
            @test LK.PL_get_int64(ld, _ot_arg(3, head)) == -7
            @test LK.PL_is_variable(ld, _ot_arg(4, head))
            h, t = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
            @test LK.PL_get_list(ld, _ot_arg(5, head), h, t)
            @test _ot_text(h) == "-42" && LK.PL_get_nil(ld, t)
        end
        @test n == 2 && LK.PL_get_nil(ld, tail)
    end
end

@testset "odbc findall/2: a bound column and an integer beyond int64 are refused [$(nameof(_R))]" begin
    ld = _OT_LD
    c = _ot_context()
    all = _ot_term("findall", _ot_atom("t"), _ot_term("row", _ot_atom("x")))
    @test !LK.set_statement_options(ld, c, _ot_list(all))
    @test _ot_error() == ("type_error", ["unbound", "x"])
    big = LK.PL_new_term_ref(ld)
    @test LK.PL_put_term_from_chars(
        ld, big, UInt32(LK.REP_UTF8), 19, Vector{UInt8}("9223372036854775808")
    )
    ok, _, error = _ot_findall(; template=big)
    @test !ok && error == ("domain_error", ["int64", "9223372036854775808"])
end

@testset "odbc a persistent findall gives its atoms back with its last reference [$(nameof(_R))]" begin
    ld = _OT_LD
    a = LK.mk_sym(_R, :s13mutl_findall)
    function refs()
        rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(LK._atom_word!(ld, a)))
        return LK.ATOM_REF_COUNT(@atomic rec.references)
    end
    template = _ot_term("f", _ot_int(1), _ot_atom("s13mutl_findall"))
    n = refs()
    _, c, _ = _ot_findall(; flags=LK.CTX_PERSISTENT, template)
    f = c.findall
    @test refs() == n + 1
    @test LK.clone_findall(f) === f && f.references == 2
    LK.free_findall(ld, f)
    @test refs() == n + 1
    LK.free_findall(ld, f)
    @test refs() == n
    _, c, _ = _ot_findall(; template)                       # not persistent: no reference taken, none given back
    @test refs() == n
    LK.free_findall(ld, c.findall)
    @test refs() == n
end

# odbc.c 1165-1330: the chain of connections
@testset "odbc connections: by alias, by data source, by handle (odbc.c) [$(nameof(_R))]" begin
    ld = _OT_LD
    st = LK.odbc_state{_R}()
    sym(name) = LK.mk_sym(_R, Symbol(name))
    first_cn = LK.alloc_connection(ld, st, sym("s13_one"), sym("s13_dsn"))
    second_cn = LK.alloc_connection(ld, st, nothing, sym("s13_other"))
    @test first_cn !== nothing && second_cn !== nothing && second_cn.next === first_cn
    @test LK.alloc_connection(ld, st, sym("s13_one"), sym("s13_dsn")) === nothing       # the alias is taken
    @test LK.find_connection(st, sym("s13_one")) === first_cn
    @test LK.find_connection(st, sym("s13_dsn")) === nothing
    @test LK.find_connection_from_dsn(st, sym("s13_other")) === second_cn
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_connection(ld, t, first_cn) && _ot_text(t) == "s13_one"
    @test LK.get_connection(ld, st, t) === first_cn
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_connection(ld, t, second_cn) && _ot_name(t) == "\$odbc_connection"
    @test LK.get_connection(ld, st, t) === second_cn
    @test LK.PL_get_pointer(ld, _ot_arg(1, t)) == second_cn.id      # odbc.c:1460 PL_POINTER
    # a plain integer of the same number is no handle
    raised() = (
        n=_ot_name(_ot_arg(1, LK.PL_exception(ld, 0)));
        LK.PL_clear_exception(ld);
        n
    )
    @test LK.get_connection(
        ld, st, _ot_term("\$odbc_connection", _ot_int(second_cn.id))
    ) ===
        nothing
    @test raised() == "type_error"
    # the statement: odbc.c:3083 PL_POINTER, :3094 PL_get_pointer
    stmt = _ot_context()
    s = LK.PL_new_term_ref(ld)
    @test LK.unifyStmt(ld, st, s, stmt) && _ot_name(s) == "\$odbc_statement"
    @test LK.PL_get_pointer(ld, _ot_arg(1, s)) == stmt.id && stmt.id > 0
    @test LK.getStmt(ld, st, s) === stmt
    @test LK.getStmt(ld, st, _ot_term("\$odbc_statement", _ot_int(stmt.id))) === nothing
    @test raised() == "type_error"
    @test LK.get_connection(ld, st, _ot_atom("s13_two")) === nothing
    @test _ot_error() == ("existence_error", ["odbc_connection", "s13_two"])
    @test LK.get_connection(ld, st, _ot_int(1)) === nothing
    @test _ot_error() == ("type_error", ["odbc_connection", "1"])
    LK.free_connection(ld, st, first_cn)                    # the last of the chain
    @test st.connections === second_cn && second_cn.next === nothing
    @test LK.find_connection(st, sym("s13_one")) === nothing
    LK.free_connection(ld, st, second_cn)
    @test st.connections === nothing
    @test LK.get_connection(ld, st, t) === nothing          # the handle of a connection that is gone
    ex = LK.PL_exception(ld, 0)
    @test ex != 0 && _ot_name(_ot_arg(1, ex)) == "existence_error"
    LK.PL_clear_exception(ld)
end

@testset "odbc encodings (odbc.c 560-640) [$(nameof(_R))]" begin
    ld = _OT_LD
    for (name, enc, rep) in (
        ("iso_latin_1", LK.ENC_ISO_LATIN_1, LK.REP_ISO_LATIN_1),
        ("locale", LK.ENC_ANSI, LK.REP_MB),
        ("utf8", LK.ENC_UTF8, LK.REP_UTF8), ("unicode", LK.ENC_SQLWCHAR, 0)
    )
        @test LK.odbc_get_encoding(ld, _ot_atom(name)) == enc
        t = LK.PL_new_term_ref(ld)
        LK.put_encoding(ld, t, enc)
        @test _ot_text(t) == name
        @test LK.enc_to_rep(enc) == Int(rep)
    end
    @test LK.odbc_get_encoding(ld, _ot_atom("octet")) === nothing
    @test LK.odbc_get_encoding(ld, _ot_int(8)) === nothing
end

# odbc.c 10.1.21 pl_put_column, the SQLGetData() arm: (the text, the calls of SQLGetData) of a column of C type `ctype`
function _ot_get_data(ctype, bytes::Vector{UInt8}, mode::Int; bound::Int=0, ind::Int=0)
    ld = _OT_LD
    ccall(_ot_sym(:stub_get), Cvoid, (Ptr{UInt8}, Clong, Cint), bytes, length(bytes), mode)
    buf = fill(UInt8('x'), max(bound, 1))
    ok, text = GC.@preserve buf begin
        p = LK.odbc_parameter{_R}(
            LK.SQLSMALLINT(ctype), LK.SQLSMALLINT(LK.SQL_PL_ATOM), LK.SQLSMALLINT(0),
            LK.SQLSMALLINT(0), bound == 0 ? C_NULL : Ptr{Cvoid}(pointer(buf)),
            Ref{LK.SQLLEN}(ind), LK.SQLLEN(bound), 0, nothing, nothing, buf
        )
        c = _ot_context()
        c.result = [p]
        v = LK.PL_new_term_ref(ld)
        r = LK.pl_put_column(ld, _ot_state(), c, 0, v)
        (r, r ? _ot_text(v) : "")
    end
    return (ok ? text : _ot_error(), _ot_geti(:stub_get_calls, 0))
end

@testset "odbc a long column is read in chunks (odbc.c pl_put_column, 10.1.21) [$(nameof(_R))]" begin
    chars(n) = UInt8[UInt8('a') + (i % 26) for i in 1:n]
    # the lengths around the first buffer of 256 bytes, known and SQL_NO_TOTAL; then an announced length that is too low
    for (n, mode, calls) in (
        (0, 0, 1), (100, 0, 1), (255, 0, 1), (256, 0, 2), (1000, 0, 2),
        (255, 1, 1), (256, 1, 2), (1000, 1, 3), (1000, 2, 3)
    )
        b = chars(n)
        @test (n, mode, _ot_get_data(LK.SQL_C_CHAR, b, mode)) ==
            (n, mode, (String(copy(b)), calls))
    end
    # binary data has no terminating 0
    @test _ot_get_data(LK.SQL_C_BINARY, chars(256), 0) == (String(chars(256)), 1)
    @test _ot_get_data(LK.SQL_C_BINARY, chars(257), 0) == (String(chars(257)), 2)
    # UTF-16: the first chunk ends inside a surrogate pair
    smile = collect(reinterpret(UInt8, transcode(UInt16, "\U1f600"^100)))
    @test _ot_get_data(LK.SQL_C_WCHAR, smile, 0) == ("\U1f600"^100, 2)
    @test _ot_get_data(LK.SQL_C_CHAR, UInt8[0x61], 4) == ("\$null\$", 1)
end

@testset "odbc a bound column with more data than declared (odbc.c pl_put_column, 10.1.21) [$(nameof(_R))]" begin
    text = collect(codeunits("longer than bound"))
    @test _ot_get_data(LK.SQL_C_CHAR, text, 0; bound=6, ind=17) == ("longer than bound", 1)
    @test _ot_get_data(LK.SQL_C_CHAR, text, 0; bound=6, ind=6) == ("longer than bound", 1)
    @test _ot_get_data(LK.SQL_C_CHAR, text, 0; bound=6, ind=-4) == ("longer than bound", 1)
    @test _ot_get_data(LK.SQL_C_CHAR, text, 0; bound=6, ind=5) == ("xxxxx", 0)    # fits: the bound buffer
    @test _ot_get_data(LK.SQL_C_BINARY, text, 0; bound=6, ind=6)[2] == 0
    @test _ot_get_data(LK.SQL_C_CHAR, text, 0; bound=6, ind=-1) == ("\$null\$", 0)
    @test _ot_get_data(LK.SQL_C_CHAR, text, 3; bound=6, ind=17) ==
        (("representation_error", ["odbc_column_truncated"]), 1)
end

@testset "odbc UTF-16 (odbc.c utf16_units, utf16_encode, utf16_decode)" begin
    for s in ("", "abc", "\u20ac", "a\U1f600z", "\uffff\U10000\U10ffff")
        ws = UInt32[UInt32(c) for c in s]
        u = transcode(UInt16, s)
        @test LK.odbc_utf16_units(ws) == length(u)
        @test LK.odbc_utf16_encode(ws) == [u; 0x0000]
        @test LK.odbc_utf16_decode(LK.odbc_utf16_encode(ws), length(u)) == ws
    end
    # unpaired surrogates, also one cut by the length
    @test LK.odbc_utf16_decode(UInt16[0xd83d, 0x0061, 0xde00, 0xd83d], 4) ==
        [0xfffd, 0x61, 0xfffd, 0xfffd]
    @test LK.odbc_utf16_decode(UInt16[0xd83d, 0xde00], 1) == [0xfffd]
end

@testset "S13LAST uninstall_odbc frees the environment once (odbc.c:4195-4203)" begin
    st = _ot_state()
    @test LK.uninstall_odbc(_OT_LD, st) === nothing                 # if ( henv )
    @test _ot_geti(:stub_envs_freed, 0) == 0
    st.henv = Ptr{Cvoid}(7)
    LK.uninstall_odbc(_OT_LD, st)
    @test _ot_geti(:stub_envs_freed, 0) == 7 && st.henv == C_NULL   # SQLFreeEnv(henv); henv = NULL
    LK.uninstall_odbc(_OT_LD, st)
    @test _ot_geti(:stub_envs_freed, 0) == 7
    @test trylock(st.mutex) && (unlock(st.mutex); true)
end
