# ORIGINAL: a differential of library(unicode_security) (packages/utf8proc/unicode_security.pl over unicode_security4pl.c)
# against swipl 11.1.0, ~/.local/bin/swipl, which was built without this package: unicode_security4pl.c and uts39_data.c @
# 670634305216 were built with `swipl-ld -shared` against the libutf8proc 2.11.3 of Julia 1.13.4 (the library the port
# calls). test_s13usec_swipl.jl runs one program (test_s13usec_swipl.pl: rows t(Name, Line), each row printing its own
# answer) and compares the kernel's lines with test_s13usec_swipl.out. The second testset checks the vendored tables.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13SC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13SC_PL = joinpath(@__DIR__, "test_s13usec_swipl.pl")
const _S13SC_OUT = joinpath(@__DIR__, "test_s13usec_swipl.out")
const _S13SC_LIBRARY = normpath(
    joinpath(@__DIR__, "..", "..", "packages", "utf8proc", "unicode_security.pl")
)
const _S13SC_NROWS = 142

"Load the program into a fresh database: its engine."
function _s13sc_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13SC_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_s13sc_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _s13sc_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_S13SC_NROWS
        name = "t" * lpad(i, 3, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _s13sc_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"The files `module_property(unicode_security, file(F))` answers."
function _s13sc_library_files(::Type{T}, ld)::Vector{String} where {T}
    file = LK.mk_expr(T, T[lk_sym(T, :file), lk_var(T, UInt64(1))])
    g = LK.mk_expr(T, T[lk_sym(T, :module_property), lk_sym(T, :unicode_security), file])
    return String[
        LK.sym_text(LK.child(LK.child(LK.child(a, 3), 3), 2)) for
        a in LK.query_answers(ld, _s13sc_qualified(T, :user, g))
    ]
end

"Print the lines that differ, whole, then require the two equal."
function _s13sc_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13USEC: library(unicode_security) == swipl's answers (the .out), through a program" begin
    want = readlines(_S13SC_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _S13SC_NROWS
    @test count(contains(" yes("), want) == 99 && count(contains(" ex("), want) == 22 &&
        count(endswith(" no"), want) == 21
    ld = _s13sc_load(_S13SC)
    # the library under test is this tree's
    @test map(realpath, _s13sc_library_files(_S13SC, ld)) == [realpath(_S13SC_LIBRARY)]
    _s13sc_same(_s13sc_kernel(_S13SC, ld), want)
end

@testset "S13USEC: uts39_data.bin holds the arrays of uts39_data.c, with the declared counts" begin
    d = LK._UTS39
    @test d.unicode_version == "17.0.0"
    @test length(d.script_short) == 179 && length(d.script_long) == 179
    @test d.script_short[1] == "Zyyy" && d.script_long[1] == "common"
    @test length(d.script_ranges) == 984
    @test length(d.scx_sets) == 118
    @test length(d.scx_ranges) == 176
    @test length(d.idstatus_ranges) == 1612
    @test length(d.idtype_ranges) == 4463
    @test length(d.skeleton_entries) == 6565
    @test length(d.intentional) == 77
    # every reference between the tables is inside the referred table
    @test all(r -> r.value < 179, d.script_ranges)
    @test all(r -> r.value < 118, d.scx_ranges)
    @test all(
        e -> Int(e.offset) + Int(e.length) <= length(d.skeleton_chars), d.skeleton_entries
    )
    # the binary searches need sorted tables
    @test all(
        t -> issorted(t; by=r -> r.start),
        (d.script_ranges, d.scx_ranges, d.idstatus_ranges, d.idtype_ranges)
    )
    @test issorted(d.skeleton_entries; by=e -> e.src)
end
