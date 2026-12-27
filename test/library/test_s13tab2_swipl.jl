# ORIGINAL: S13TAB2: library(table)'s foreign half, table.c, against swipl 11.1.0 (test_s13tab2_swipl.pl and .out).
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TAB2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TAB2_PL = joinpath(@__DIR__, "test_s13tab2_swipl.pl")
const _TAB2_OUT = joinpath(@__DIR__, "test_s13tab2_swipl.out")
const _TAB2_NROWS = 47

"Load the program into a fresh database: its engine."
function _tab2_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _TAB2_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_tab2_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

# The known differences from swipl, which these rows pin with our exact answer. d01, d02: swipl takes the integer for the
# address of a table (and `free_table/1` frees it); d03: a field with a value twice, where swipl's C asserts; d04: a number
# at the end of a file of whole pages, where swipl's C reads on after the mapping.
const _TAB2_DIVERGES = String[
    "d01 raised(existence_error(table,999999))",
    "d02 [y]",
    "d03 []",
    "d04 [65536-1.5]"
]

"The kernel's lines `NAME ANSWER` of the `n` rows of `functor/2`, named `prefix` and the number."
function _tab2_kernel(::Type{T}, functor::Symbol, prefix::String, n_rows::Int) where {T}
    ld = _tab2_load(T)
    lines = String[]
    for i in 1:n_rows
        name = prefix * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, functor), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _tab2_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _tab2_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13TAB2: external tables == swipl's answers (the .out), through a program" begin
    want = readlines(_TAB2_OUT)
    # non-vacuity: every row answered, failures, errors and values among them
    @test length(want) == _TAB2_NROWS
    @test count(endswith(" []"), want) >= 10
    @test count(contains(" raised("), want) >= 3
    @test count(contains("bob"), want) >= 4
    cd(mktempdir()) do
        _tab2_same(_tab2_kernel(_TAB2, :t, "t", _TAB2_NROWS), want)
    end
end

@testset "S13TAB2: the known differences from swipl" begin
    cd(mktempdir()) do
        _tab2_same(_tab2_kernel(_TAB2, :d, "d", length(_TAB2_DIVERGES)), _TAB2_DIVERGES)
        # C answers the compiler's `__DATE__`, the kernel the day of its own compilation in that layout
        @test _tab2_kernel(_TAB2, :v, "v", 1) == ["v01 ['1.2.3'-'$(LK.TABLE_BUILD_DATE)']"]
        @test occursin(r"^[A-Z][a-z][a-z] [ 1-3][0-9] [0-9]{4}$", LK.TABLE_BUILD_DATE)
    end
end

@testset "S13DIVEDIT: open_table maps the file and closes it, close_table unmaps it" begin
    T = _TAB2
    ld = _tab2_load(T)
    cd(mktempdir()) do
        g = LK.mk_expr(T, T[lk_sym(T, :tab), lk_var(T, UInt64(1))])
        @test length(LK.query_answers(ld, _tab2_qualified(T, :user, g))) == 1
        tables = LK._query_gd(ld).table_handles.tables
        t = tables[end]
        # by lines: `read(file, String)` takes the first short read of a /proc file for the whole of it; by the whole path:
        # the rows above leave tables of that name open, whose files (deleted since) stay mapped, as in C
        file = realpath("s13t_names.tbl")
        mapped() = any(endswith(file), eachline("/proc/self/maps"))
        Sys.islinux() && @test !mapped()
        @test !t.opened && t.buffer == C_NULL && t.size == -1 && t.fd == -1
        @test LK.open_table(ld, t)
        @test t.opened && t.buffer != C_NULL && t.size == filesize("s13t_names.tbl") &&
            t.fd == -1
        @test unsafe_string(t.buffer, t.size) == read("s13t_names.tbl", String)
        if Sys.islinux()
            fds = String[]
            for f in readdir("/proc/self/fd"; join=true)
                islink(f) && push!(fds, readlink(f))
            end
            @test !isempty(fds) && !any(endswith("s13t_names.tbl"), fds)
            @test mapped()
        end
        g = LK.mk_expr(T, T[lk_sym(T, :close_table), lk_gnd(T, length(tables))])
        @test length(LK.query_answers(ld, _tab2_qualified(T, :user, g))) == 1
        @test !t.opened && t.buffer == C_NULL && t.size == -1
        Sys.islinux() && @test !mapped()
    end
end
