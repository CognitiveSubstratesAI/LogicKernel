# ORIGINAL: a differential of the callbacks of packages/http's streams in another thread than the opener's, against swipl
# 10.1.20 with the C files of http's 30b2b157e (upstream 10.1.21).
# test/library/test_s13divhttp_swipl.jl — one program (test_s13divhttp_swipl.pl: rows t(Name, Line)), the kernel's lines
# compared with test_s13divhttp_swipl.out, which that swipl wrote; the swipl on PATH has no http package, so no live run.
# The rows write their files in the working directory: a temporary one.
# NOT RUN when written (edit-only, S13DIVHTTP2): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DH_PL = joinpath(@__DIR__, "test_s13divhttp_swipl.pl")
const _DH_OUT = joinpath(@__DIR__, "test_s13divhttp_swipl.out")
const _DH_NROWS = 92

"Load the program into a fresh database: its engine."
function _dh_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _DH_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The texts `L` of the answers of `user:P(Name, L)`."
function _dh_texts(::Type{T}, ld, p::Symbol, name::String)::Vector{String} where {T}
    g = LK.mk_expr(T, T[lk_sym(T, p), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
    return String[LK.sym_text(LK.child(LK.child(a, 3), 3)) for a in LK.query_answers(ld, q)]
end

"The kernel's lines `NAME ANSWER` of the rows."
function _dh_kernel(::Type{T}, ld)::Vector{String} where {T}
    lines = String[]
    for i in 1:_DH_NROWS
        name = "t" * lpad(i, 2, '0')
        texts = _dh_texts(T, ld, :t, name)
        isempty(texts) && push!(lines, name * " NOROW")
        append!(lines, name * " " .* texts)
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _dh_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13DIVHTTP2: http streams in another thread == swipl (the .out)" begin
    want = readlines(_DH_OUT)
    # non-vacuity: every row answered, the hooks of the other threads and errors among them
    @test length(want) == _DH_NROWS
    @test count(contains("-worker"), want) >= 4
    @test count(contains(" ex(representation_error(int(3000000000)))"), want) == 3
    cd(mktempdir()) do
        _dh_same(_dh_kernel(_DH, _dh_load(_DH)), want)
    end
end

# What swipl 10.1.20 with these C files prints on the descriptor 2 for the goals d1 to d4 of the program, after
# http_stream_debug(1). `Sdprintf` writes to `Serror`; nothing of it is on `user_error`, which the program redirects.
"What `f()` writes to `Serror`, the process's error stream (`Sdprintf`; the descriptor 2 of swipl)."
function _dh_serror(f, ld)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.S__iob[LK.SNO_USER_ERROR + 1]
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    b = bufp[]
    return b === nothing ? "" : String(b[1:sizep[]])
end

@testset "S13DIVHTTP2: the debug lines of http_stream_debug/1" begin
    cd(mktempdir()) do
        ld = _dh_load(_DH)
        # the program's own text, from `user_error`, is empty
        lines(name) = [_dh_serror(() -> (@test _dh_texts(_DH, ld, :d, name) == [""]), ld)]
        @test lines("d1") ==
            ["cgi_write(5 bytes)\ncgi_write(1 bytes)\ncgi_write(4 bytes)\ncgi_close()\n"]
        @test lines("d2") == [
            "processed 15 bytes, state=7, left=4094\nReply 2 bytes\n" *
            "processed 10 bytes, state=10, left=4095\nReply 1 bytes\n" *
            "multipart_close() ...\n"
        ]
        @test lines("d3") == ["chunked_close() ...\n"]
        @test lines("d4") ==
            ["processed 8 bytes, state=3, left=0\nReply 1 bytes\nUnprocessed: 1\n"]
    end
end
