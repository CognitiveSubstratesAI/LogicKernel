# ORIGINAL: a differential of library(uniname) (packages/utf8proc/uniname.pl over uniname4pl.c and uniname.c) against swipl
# 10.1.20, ~/.local/bin/swipl, which was built without this package: the two C files and uniname_data.c @ 670634305216 were
# built with `swipl-ld -shared`. test_s13uni_swipl.jl runs one program (test_s13uni_swipl.pl: rows t(Name, Line), each row
# printing its own answer) and compares the kernel's lines with test_s13uni_swipl.out. The second testset looks at the
# decoder itself; its counts are swipl's (`aggregate_all(count, ...)` over the built library).
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13UNI = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13UNI_PL = joinpath(@__DIR__, "test_s13uni_swipl.pl")
const _S13UNI_OUT = joinpath(@__DIR__, "test_s13uni_swipl.out")
const _S13UNI_LIBRARY = normpath(
    joinpath(@__DIR__, "..", "..", "packages", "utf8proc", "uniname.pl")
)
const _S13UNI_NROWS = 73

"Load the program into a fresh database: its engine."
function _s13uni_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13UNI_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_s13uni_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _s13uni_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_S13UNI_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _s13uni_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"The files `module_property(uniname, file(F))` answers."
function _s13uni_library_files(::Type{T}, ld)::Vector{String} where {T}
    file = LK.mk_expr(T, T[lk_sym(T, :file), lk_var(T, UInt64(1))])
    g = LK.mk_expr(T, T[lk_sym(T, :module_property), lk_sym(T, :uniname), file])
    return String[
        LK.sym_text(LK.child(LK.child(LK.child(a, 3), 3), 2)) for
        a in LK.query_answers(ld, _s13uni_qualified(T, :user, g))
    ]
end

"Print the lines that differ, whole, then require the two equal."
function _s13uni_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13UNI: library(uniname) == swipl's answers (the .out), through a program" begin
    want = readlines(_S13UNI_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _S13UNI_NROWS
    @test count(contains(" yes("), want) == 39 && count(contains(" ex("), want) == 6
    @test count(endswith(" no"), want) == 28
    ld = _s13uni_load(_S13UNI)
    # the library under test is this tree's
    @test map(realpath, _s13uni_library_files(_S13UNI, ld)) == [realpath(_S13UNI_LIBRARY)]
    _s13uni_same(_s13uni_kernel(_S13UNI, ld), want)
    # every enumeration state a row left open was released by the cut
    @test ld.uniname_iters.live == 0
end

@testset "S13UNI: the iterator, a short buffer and the data file" begin
    # one entry of four bytes for each of the 13795 words, and one for the end
    @test length(LK.uniname_words) == 101152
    @test count(==(0x00), LK.uniname_words) == 13795
    @test length(LK.uniname_word_ptr) == 4 * (13795 + 1)
    @test length(LK.uniname_names) == 267267 && length(LK.uniname_ranges) == 23
    it = LK.uniname_iter()
    LK.uniname_iter_init(it)
    buf = Vector{UInt8}(undef, 256)
    total = explicit = f900 = bad = 0
    while true
        r = LK.uniname_iter_next(it, buf, length(buf))
        r === nothing && break
        total += 1
        explicit += it.phase == 0
        f900 += r[1] == 0xF900
        bad += r[2] == 0
    end
    # uniname_ranges lists 0xF900 twice, so both the C and the port answer it twice
    @test total == 160637 && explicit == 34594 && f900 == 2 && bad == 0
    # a name that does not fit: 0, as the C ("EURO SIGN" is 9 bytes and needs a tenth for the NUL)
    @test LK.uniname_get(UInt32(0x20AC), buf, 9) == 0
    @test LK.uniname_get(UInt32(0x20AC), buf, 10) == 9
    @test LK.uniname_get(UInt32(0x4E2D), buf, 26) == 0
    @test LK.uniname_get(UInt32(0x4E2D), buf, 27) == 26
    @test LK.uniname_get(UInt32(0x20AC), buf, 0) == 0
end
