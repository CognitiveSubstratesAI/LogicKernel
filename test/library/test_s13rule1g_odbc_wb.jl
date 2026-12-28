# ORIGINAL: S13RULE1G, white box of `clone_context` (packages/odbc/odbc.jl; odbc.c 2162 at 86c46b486439): what a clone and
# its original own, and that each gives it back once (audit D-1708 item 2). A STUB driver, compiled here with `cc`, refuses
# the bind of a chosen parameter or column. The counts are read from the DIVERGES note at `_odbc_copy_parameter`: the C
# cannot be asked, it does not count.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R1G = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _R1G_LD = LK.PL_local_data{_R1G}(LK.PL_global_data{_R1G}())

const _R1G_STUB = raw"""
#include <string.h>
typedef void *H; typedef short SMALL; typedef unsigned short USMALL; typedef long LEN; typedef unsigned long ULEN;
static long nstmt, ndrop; static int badparam, badcol;
void stub_refuse(int param, int col) { badparam = param; badcol = col; }
long stub_open(int i) { return nstmt - ndrop; }
SMALL SQLAllocStmt(H dbc, H *stmt) { *stmt = (H)++nstmt; return 0; }
SMALL SQLFreeStmt(H h, USMALL option) { if (option == 1) ndrop++; return 0; }
SMALL SQLPrepareA(H h, unsigned char *q, int n) { return 0; }
SMALL SQLBindParameter(H h, USMALL i, SMALL io, SMALL ct, SMALL st, ULEN size, SMALL scale, void *ptr, LEN max, LEN *lenp)
{ return i == badparam ? -1 : 0; }
SMALL SQLBindCol(H h, USMALL i, SMALL type, void *buf, LEN len, LEN *ind) { return i == badcol ? -1 : 0; }
SMALL SQLError(H env, H dbc, H stmt, unsigned char *state, int *native, unsigned char *msg, SMALL room, SMALL *len)
{ strcpy((char *)state, "42000"); *native = 7; strcpy((char *)msg, "refused"); *len = 7; return 0; }
"""

const _R1G_HANDLE = let dir = mktempdir()
    src, so = joinpath(dir, "stub.c"), joinpath(dir, "stub.so")
    write(src, _R1G_STUB)
    run(`cc -shared -fPIC -o $so $src`)
    LK.PL_dlopen(so, 2)
end

_r1g_refuse(param::Int, col::Int) = ccall(
    LK.PL_dlsym(_R1G_HANDLE, "stub_refuse"), Cvoid, (Cint, Cint), param, col
)
# the statements the driver has made and not dropped
_r1g_open() = Int(ccall(LK.PL_dlsym(_R1G_HANDLE, "stub_open"), Clong, (Cint,), 0))

"The references of the atom `a`."
function _r1g_refs(a::_R1G)::Int
    rec = LK.fetchAtomArray(_R1G_LD.atoms, LK.indexAtom(LK._atom_word!(_R1G_LD, a)))
    return Int(LK.ATOM_REF_COUNT(@atomic rec.references))
end

"A parameter of C type `ctype` with a buffer of `size` bytes of its own, every byte `0x5a`."
function _r1g_buffer(ctype, size::Int)::LK.odbc_parameter{_R1G}
    p = LK._odbc_new_parameter(_R1G_LD)
    p.cTypeID = ctype
    p.length_ind[] = size - 1
    p.len_value = size
    p.ptr_value = Libc.malloc(size)
    ccall(:memset, Ptr{Cvoid}, (Ptr{Cvoid}, Cint, Csize_t), p.ptr_value, 0x5a, size)
    return p
end

"Whether the `size` bytes `_r1g_buffer` wrote are still there."
_r1g_whole(p::LK.odbc_parameter, size::Int)::Bool =
    all(==(0x5a), unsafe_wrap(Vector{UInt8}, Ptr{UInt8}(p.ptr_value), size))

"A prepared statement of the stub driver with these parameters and bound columns."
function _r1g_statement(st, params, result)
    cn = LK.odbc_connection{_R1G}(
        LK.CON_MAGIC, nothing, nothing, C_NULL, nothing, UInt32(0), 0, LK.SQLULEN(0),
        LK.ENC_ISO_LATIN_1, Int(LK.REP_ISO_LATIN_1), nothing, 1
    )
    c = LK.new_context(_R1G_LD, st, cn)::LK.odbc_context{_R1G}
    c.char_width = 1
    c.sqltext_a = UInt8['q', 0]
    c.sqllen = 1
    c.params = params
    c.NumParams = length(params)
    c.result = result
    c.NumCols = length(result)
    isempty(result) || LK.odbc_set(c, LK.CTX_BOUND)
    return c
end

function _r1g_state()
    st = LK.odbc_state{_R1G}()
    st.libodbc = _R1G_HANDLE
    return st
end

const _R1G_P = LK.odbc_parameter{_R1G}

@testset "S13RULE1G: the copy of a parameter owns no buffer [$(nameof(_R1G))]" begin
    p = _r1g_buffer(LK.SQL_C_CHAR, 40)
    c = LK._odbc_copy_parameter(_R1G_LD, p)
    @test p.ptr_value != C_NULL && c.ptr_value == C_NULL
    @test (c.cTypeID, c.len_value, c.length_ind[]) == (LK.SQL_C_CHAR, 40, 39)
    @test c.length_ind !== p.length_ind && c.buf !== p.buf
    # a value in the small buffer of the original
    q = LK._odbc_new_parameter(_R1G_LD)
    q.ptr_value = Ptr{Cvoid}(pointer(q.buf))
    @test LK._odbc_copy_parameter(_R1G_LD, q).ptr_value == C_NULL
    # the number of a parameter that goes by SQLPutData
    q.ptr_value = Ptr{Cvoid}(UInt(3))
    q.len_value = LK.SQL_LEN_DATA_AT_EXEC_0
    @test LK._odbc_copy_parameter(_R1G_LD, q).ptr_value == Ptr{Cvoid}(UInt(3))
    LK.free_parameters(_R1G_LD, 1, _R1G_P[p])
end

@testset "S13RULE1G: a refused clone leaves the buffers of the original [$(nameof(_R1G))]" begin
    st = _r1g_state()
    params = _R1G_P[_r1g_buffer(LK.SQL_C_CHAR, 40) for _ in 1:3]
    result = _R1G_P[_r1g_buffer(LK.SQL_C_CHAR, 48) for _ in 1:3]
    before = _r1g_open()
    s = _r1g_statement(st, params, result)
    for (param, col) in ((1, 0), (2, 0), (0, 1), (0, 2))
        _r1g_refuse(param, col)
        @test LK.clone_context(_R1G_LD, st, s) === nothing
        @test LK.PL_exception(_R1G_LD, 0) != 0
        LK.PL_clear_exception(_R1G_LD)
        @test _r1g_open() == before + 1                     # the clone's statement is dropped
        @test all(p -> _r1g_whole(p, 40), params) && all(p -> _r1g_whole(p, 48), result)
    end
    _r1g_refuse(0, 0)
    c = LK.clone_context(_R1G_LD, st, s)::LK.odbc_context{_R1G}
    own = [p.ptr_value for p in [c.params; c.result]]
    @test length(own) == 6 && !(C_NULL in own)
    @test isempty(intersect(own, [p.ptr_value for p in [params; result]]))
    LK.free_context(_R1G_LD, st, c)
    whole = all(p -> _r1g_whole(p, 40), params) && all(p -> _r1g_whole(p, 48), result)
    @test whole
    whole && LK.free_context(_R1G_LD, st, s)                # not when the clone took them
    @test _r1g_open() == before
end

@testset "S13RULE1G: the source atoms are given back once each [$(nameof(_R1G))]" begin
    ld, st = _R1G_LD, _r1g_state()
    column = LK._odbc_name_atom(ld, 11, Vector{UInt8}("s13rule1g_c"))
    table = LK._odbc_name_atom(ld, 11, Vector{UInt8}("s13rule1g_t"))
    p = _r1g_buffer(LK.SQL_C_CHAR, 48)
    p.source_column, p.source_table = column, table
    n = (_r1g_refs(column), _r1g_refs(table))
    @test all(>=(1), n)
    _r1g_refuse(0, 0)
    s = _r1g_statement(st, _R1G_P[], _R1G_P[p])
    c = LK.clone_context(ld, st, s)::LK.odbc_context{_R1G}
    @test LK.sym_key(c.result[1].source_column::_R1G) == LK.sym_key(column)    # `==` on two terms is not of the interface
    @test LK.sym_key(c.result[1].source_table::_R1G) == LK.sym_key(table)
    held = (_r1g_refs(column), _r1g_refs(table)) == n .+ 1
    @test held
    # not after a wrong count: the atom would be given back once more than it is held, which breaks the atom table of this
    # process, and the run then stands still at a later lookup
    if held
        _r1g_refuse(0, 1)                                       # a refused clone gives back its own
        @test LK.clone_context(ld, st, s) === nothing
        LK.PL_clear_exception(ld)
        _r1g_refuse(0, 0)
        @test (_r1g_refs(column), _r1g_refs(table)) == n .+ 1
        LK.free_context(ld, st, s)
        @test (_r1g_refs(column), _r1g_refs(table)) == n        # the clone's
        LK.free_context(ld, st, c)
        @test (_r1g_refs(column), _r1g_refs(table)) == n .- 1
    end
end
