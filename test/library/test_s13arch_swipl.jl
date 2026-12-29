# ORIGINAL: a differential of library(archive) (packages/archive/archive.pl over archive4pl.c) against swipl 10.1.12,
# /usr/local/bin/swipl: the 10.1.20 of ~/.local/bin was built without library(archive). test_s13arch_swipl.jl runs one
# program (test_s13arch_swipl.pl: rows t(Name, Line), each row printing its own answer) and compares the kernel's lines
# with test_s13arch_swipl.out. Needs the system's libarchive.so.13.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13AR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13AR_PL = joinpath(@__DIR__, "test_s13arch_swipl.pl")
const _S13AR_OUT = joinpath(@__DIR__, "test_s13arch_swipl.out")
const _S13AR_LIBRARY = normpath(
    joinpath(@__DIR__, "..", "..", "packages", "archive", "archive.pl")
)
const _S13AR_NROWS = 37

"Load the program into a fresh database: its engine."
function _s13ar_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13AR_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_s13ar_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _s13ar_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_S13AR_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _s13ar_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"The files `module_property(archive, file(F))` answers."
function _s13ar_library_files(::Type{T}, ld)::Vector{String} where {T}
    file = LK.mk_expr(T, T[lk_sym(T, :file), lk_var(T, UInt64(1))])
    g = LK.mk_expr(T, T[lk_sym(T, :module_property), lk_sym(T, :archive), file])
    return String[
        LK.sym_text(LK.child(LK.child(LK.child(a, 3), 3), 2)) for
        a in LK.query_answers(ld, _s13ar_qualified(T, :user, g))
    ]
end

"Print the lines that differ, whole, then require the two equal."
function _s13ar_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13ARCH: library(archive) == swipl's answers (the .out), through a program" begin
    want = readlines(_S13AR_OUT)
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _S13AR_NROWS
    @test count(contains(" yes("), want) == 18 && count(contains(" ex("), want) == 19
    ld = _s13ar_load(_S13AR)
    # the library under test is this tree's
    @test map(realpath, _s13ar_library_files(_S13AR, ld)) == [realpath(_S13AR_LIBRARY)]
    cd(mktempdir()) do
        _s13ar_same(_s13ar_kernel(_S13AR, ld), want)
    end
end

# 10.1.21 (packages-archive eb12b2e): `SIO_GETSIZE` of an entry stream, no predicate shows it.
@testset "S13SYNCP: the size of an entry stream is known only when the entry has one" begin
    gd = LK.PL_global_data{_S13AR}()
    ld = LK.PL_local_data{_S13AR}(gd)
    LK.PL_open_foreign_frame(ld)
    @test LK.archive_library(ld) != C_NULL
    ar = LK.archive_wrapper_init_value(ld)
    size = Ref{Int64}(77)
    @test ar.entry == C_NULL
    @test LK.Sfilter_control(ar, LK.SIO_GETSIZE, size) == -1 && size[] == 77
    ar.entry = ccall((:archive_entry_new, LK.LIBARCHIVE), Ptr{Cvoid}, ())
    @test ar.entry != C_NULL
    @test LK.Sfilter_control(ar, LK.SIO_GETSIZE, size) == -1 && size[] == 77
    ccall(
        (:archive_entry_set_size, LK.LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Int64), ar.entry, 5
    )
    @test LK.Sfilter_control(ar, LK.SIO_GETSIZE, size) == 0 && size[] == 5
    ccall((:archive_entry_free, LK.LIBARCHIVE), Cvoid, (Ptr{Cvoid},), ar.entry)
    ar.entry = C_NULL
end
