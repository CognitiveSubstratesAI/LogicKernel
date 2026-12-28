# ORIGINAL: a differential of the reader against swipl on the examples and demos of packages/http, packages/redis and
# packages/stomp. test_s13httpex_swipl.pl reads each .pl file term by term and writes each term; the lines of
# test_s13httpex_swipl.out are swipl 11.1.0's for the same program, `FILE TERM`. The files are only read, never loaded.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13HX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13HX_PL = joinpath(@__DIR__, "test_s13httpex_swipl.pl")
const _S13HX_OUT = joinpath(@__DIR__, "test_s13httpex_swipl.out")
const _S13HX_ROOT = joinpath(@__DIR__, "..", "..")
const _S13HX_DIRS = (
    "packages/http/examples", "packages/redis/demo", "packages/stomp/examples"
)

"The .pl files of the example directories, relative to the repository root."
function _s13hx_files()
    files = String[]
    for dir in _S13HX_DIRS, (d, _, names) in walkdir(joinpath(_S13HX_ROOT, dir))
        for name in names
            endswith(name, ".pl") && push!(files, relpath(joinpath(d, name), _S13HX_ROOT))
        end
    end
    return sort!(files)
end

"Load the program into a fresh database: its engine."
function _s13hx_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13HX_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The kernel's lines `FILE TERM` of one file."
function _s13hx_kernel(::Type{T}, ld, file::String) where {T}
    path = lk_sym(T, Symbol(joinpath(_S13HX_ROOT, file)))
    g = LK.mk_expr(T, T[lk_sym(T, :t), path, lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
    lines = String[]
    for a in LK.query_answers(ld, q)
        push!(lines, file * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _s13hx_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13HTTPEX: the reader reads the http, redis and stomp examples as swipl does" begin
    want = readlines(_S13HX_OUT)
    files = _s13hx_files()
    # non-vacuity: every file has its lines, each reaches its end, none with an error
    @test length(files) == 24
    @test sort!(unique!([String(first(split(l, ' '))) for l in want])) == files
    @test count(endswith(" end_of_file"), want) == length(files)
    @test !any(contains("syntax_error("), want)
    ld = _s13hx_load(_S13HX)
    for file in files
        _s13hx_same(_s13hx_kernel(_S13HX, ld, file), filter(startswith(file * " "), want))
    end
end
