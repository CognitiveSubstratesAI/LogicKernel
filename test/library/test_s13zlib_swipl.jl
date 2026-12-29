# ORIGINAL: library(zlib) end to end: use_foreign_library(foreign(zlib4pl)) (packages/zlib/zlib4pl.c), then gzopen/4 and read_string/3 over
# test/library/test_s13zlib_swipl.jl — the package's tests/*.gz (packages/zlib at 866a5e39), through ONE program (test_s13zlib_swipl.pl:
# rows t(Name, Dir, Line)), the kernel's lines compared with test_s13zlib_swipl.out. The .out was written by the swipl 10.1.20 of the pin
# running packages/zlib/zlib.pl with the zlib4pl.so of a 10.1.12 install (the pin's own build has no packages); since S13CLIBC3 (rows
# t09 to t13) with the pin's zlib4pl.c compiled against the headers of the pin's build: t01 to t08 are unchanged.
# The 0 codes of t02, t03, t04 and t07 are written as 10.1.21 writes them (putQuoted): swipl 11.1.0 gives all 13 lines with its own zlib.
# NOT RUN when written (edit-only, S13YAML): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ZS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _ZS_PL = joinpath(@__DIR__, "test_s13zlib_swipl.pl")
const _ZS_OUT = joinpath(@__DIR__, "test_s13zlib_swipl.out")
const _ZS_DIR = normpath(joinpath(@__DIR__, "..", "..", "packages", "zlib", "tests"))
const _ZS_NROWS = 13

"The kernel's lines `NAME ANSWER` of the rows, in a fresh database."
function _zs_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _ZS_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_ZS_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T,
            T[
                lk_sym(T, :t),
                lk_sym(T, Symbol(name)),
                lk_sym(T, Symbol(_ZS_DIR)),
                lk_var(T, UInt64(1))
            ]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 4)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

@testset "library(zlib) over the package's test files [$(nameof(_ZS))]" begin
    want = readlines(_ZS_OUT)
    # NON-VACUITY: the multipart row, a missing file and the parent's positions among them
    @test length(want) == _ZS_NROWS
    @test want[6] == "t06 yes(12-'Part1\\nPart2\\n')"
    @test want[8] == "t08 source_sink"
    @test want[11] == "t11 yes(io_error(read)-24)"
    @test want[13] == "t13 yes(128-158)"
    got = _zs_kernel(_ZS)
    for (g, w) in zip(got, want)
        g == w || println("got  ", g, "\nwant ", w)
    end
    @test got == want
end
