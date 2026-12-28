# ORIGINAL: S13THIN13, a differential of the foreign library odbc4pl (packages/odbc/odbc.c at 86c46b486439) with an ODBC
# driver that has no database (test_s13thin13_odbc_driver.c, compiled here with `cc`).
# One program (test_s13thin13_odbc.pl: rows t(Name, Line)). The .out is what swipl 11.1.0 (af9e2e7e) answers with the C file
# itself, linked with that same driver and with the constants of sql.h as odbc.jl writes them (no ODBC header is installed:
# the numbers are not checked against one by this test). The rows named z are not in the .out, see there.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
# with a big integer payload: rows ask for integers beyond int64
const _T13 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _T13_FILE = joinpath(@__DIR__, "test_s13thin13_odbc")

# the stderr of `t(z02, L)` in the swipl of the .out
const _T13_DEBUG = """
Processing 2 `after' options
Using wide_column_threshold = 12
param: SQL:integer, Prolog:default, C:slong, cbColDef=0, scale=0
param: SQL:decimal, Prolog:default, C:char, cbColDef=4, scale=1
param: SQL:varchar, Prolog:default, C:char, cbColDef=0, scale=0
Using SQLPutData() for column 3
bind_parameters(): Delaying column 3
prepare_result(): column 1, sqlTypeID = 12 (varchar), cTypeID = 1 (char), columnSize = 8
prepare_result(): column 2, sqlTypeID = -1 (longvarchar), cTypeID = 1 (char), columnSize = 40
Wide SQL_LONGVAR* column 2: using SQLGetData()
prepare_result(): column 3, sqlTypeID = -2 (binary), cTypeID = -2 (binary), columnSize = 0
Wide SQL_LONGVAR* column 3: using SQLGetData()
Fetching value for column 2 using SQLGetData()
Fetching value for column 3 using SQLGetData()
Column-width (SQL_C_CHAR) = 48
bind_parameters(): Delaying column 3
Fetching value for column 2 using SQLGetData()
Fetching value for column 3 using SQLGetData()
prepare_result(): column 1, sqlTypeID = 12 (varchar), cTypeID = 1 (char), columnSize = 0
Wide SQL_LONGVAR* column 1: using SQLGetData()
Fetching value for column 1 using SQLGetData()
SQLGetData() returned -1
"""

"The driver, compiled into a temporary directory and opened."
function _t13_driver()::Ptr{Cvoid}
    so = joinpath(mktempdir(), "driver.so")
    run(`cc -w -shared -fPIC -o $so $(_T13_FILE * "_driver.c")`)
    return LK.PL_dlopen(so, 2)
end

"The answers of the row `name`: the lines of `user:t(name, Line)`."
function _t13_row(ld::LK.PL_local_data{T}, name::String)::Vector{String} where {T}
    goal = LK.mk_expr(T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), goal])
    return String[
        LK.sym_text(LK.child(LK.child(a, 3), 3)) for a in LK.query_answers(ld, q)
    ]
end

"What `f()` writes to the error stream of the process."
function _t13_serror(f, ld)::String
    buffer = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    size = Ref(0)
    s = LK.Sopenmem(buffer, size, "w")
    old = ld.S__iob[LK.SNO_USER_ERROR + 1]
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    b = buffer[]
    return b === nothing ? "" : String(b[1:size[]])
end

@testset "S13THIN13: odbc4pl with a driver == the C's answers [$(nameof(_T13))]" begin
    gd = LK.PL_global_data{_T13}()
    ld = LK.PL_local_data{_T13}(gd)
    st, ball = LK.load_file!(gd, ld, _T13_FILE * ".pl")
    @test st === :ok && ball === nothing
    gd.odbc_states[1].libodbc = _t13_driver()
    @test gd.odbc_states[1].libodbc != C_NULL

    want = readlines(_T13_FILE * ".out")
    @test length(want) == 151
    @test count(contains(" yes("), want) == 86
    @test count(contains(" ex("), want) == 63
    for line in want
        name = first(split(line, ' '))
        rows = _t13_row(ld, String(name))
        got = isempty(rows) ? "$name NOROW" : name * " " * join(rows, " | ")
        got == line || println(stderr, "  kernel: ", got, "\n  want:   ", line)
        @test got == line
    end

    # not in the .out: the C's `_PL_get_arg(1, option, a)` with an unbound `option`; the C's order of the properties, the
    # one the driver refuses (dbms_version) skipped, by reading odbc.c:1945-2004
    @test _t13_row(ld, "z01") == [
        "yes([database_name('src/-/-'),dbms_name(info17),driver_name(info6)," *
        "driver_odbc_version(info77),driver_version(info7),active_statements(7)," *
        "encoding(utf8)])"
    ]

    # odbc_debug/1
    text = _t13_serror(ld) do
        @test _t13_row(ld, "z02") == ["yes(x)"]
    end
    @test text == _T13_DEBUG
    @test _t13_serror(() -> _t13_row(ld, "b02"), ld) == ""      # level 0 again
end
