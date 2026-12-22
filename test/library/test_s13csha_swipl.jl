# ORIGINAL: a differential of library(sha) (packages/clib/sha4pl.c, sha.pl, sha1/) against swipl at the pin
# test/library/test_s13csha_swipl.jl — sha_hash/3, sha_new_ctx/2, sha_hash_ctx/4, hmac_sha/4, hash_atom/2, through
# ONE program (test_s13csha_swipl.pl: rows t(Name, Line)); the kernel's lines compared with test_s13csha_swipl.out,
# written from swipl 10.1.20.
# NOT RUN on the kernel when written (edit-only, S13CSHA): every expectation on it is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SH_PL = joinpath(@__DIR__, "test_s13csha_swipl.pl")
const _SH_OUT = joinpath(@__DIR__, "test_s13csha_swipl.out")
const _SH_NROWS = 47
const _SH_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _SH_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 47, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _sh_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SH_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_sh_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _sh_kernel(::Type{T}) where {T}
    ld = _sh_load(T)
    lines = String[]
    for i in 1:_SH_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _sh_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _sh_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CSHA: library(sha) == swipl's answers (the .out), through a program" begin
    want = readlines(_SH_OUT)
    @test length(want) == _SH_NROWS && !any(endswith("NOROW"), want)
    _sh_same(_sh_kernel(_SH), want)
end

@testset "S13CSHA oracle: swipl prints the .out again" begin
    @test length(readlines(_SH_OUT)) == _SH_NROWS
    if _SH_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13csha_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _SH_DRIVER)
        cmd = `$(_SH_SWIPL) -f none -q -g main -t halt $drv -- $(_SH_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _sh_same(live, readlines(_SH_OUT))
    end
end
