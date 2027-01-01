# ORIGINAL: a differential of library(crypt) and library(hash_stream) (packages/clib/crypt.c, md5passwd.c,
# hash_stream.c) against swipl at the pin
# test/library/test_s13ccry_swipl.jl — one program (test_s13ccry_swipl.pl: rows t(Name, Line), each row printing its own
# answer), the kernel's lines compared with test_s13ccry_swipl.out: rows t01..t39 written from swipl 10.1.20, rows t40..t55 by
# the crypt.c and hash_stream.c of 10.1.21 (packages-clib 5ff56f1), loaded in swipl 10.1.20; rows
# t56..t58 (S13DIVPKG4) from swipl 11.1.0. Rows t33..t43 use the SHA
# algorithms of packages/clib/sha.jl. The hash rows write a file in the working directory: a temporary one.
# NOT RUN when written (edit-only, S13CCRY): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _CR_PL = joinpath(@__DIR__, "test_s13ccry_swipl.pl")
const _CR_OUT = joinpath(@__DIR__, "test_s13ccry_swipl.out")
const _CR_NROWS = 58
const _CR_NPIN = 39                              # the rows 10.1.20 answers in the same way
const _CR_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _CR_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 39, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _cr_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    gd.halt_exit = false                # a load that ends the process fails the row, not the test run
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _CR_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_cr_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _cr_kernel(::Type{T}) where {T}
    ld = _cr_load(T)
    lines = String[]
    for i in 1:_CR_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _cr_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _cr_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CCRY: crypt/2 and the hash streams == swipl's answers (the .out), through a program" begin
    want = readlines(_CR_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _CR_NROWS
    @test count(contains(" yes("), want) >= 32
    @test count(endswith(" no"), want) >= 7
    @test count(contains(" ex("), want) >= 8
    cd(mktempdir()) do
        _cr_same(_cr_kernel(_CR), want)
    end
end

@testset "S13CCRY oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    pinned = readlines(_CR_OUT)[1:_CR_NPIN]
    @test length(pinned) == _CR_NPIN
    if _CR_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13ccry_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _CR_DRIVER)
        cd(mktempdir()) do
            cmd = `$(_CR_SWIPL) -f none -q -g main -t halt $drv -- $(_CR_PL)`
            text = read(pipeline(cmd; stdin=devnull, stderr=devnull), String)
            _cr_same(String.(split(chomp(text), '\n')), pinned)
        end
    end
end

# `ssl_library` (cryptolib.jl): what install_crypto4pl and install_ssl4pl ask before they bind anything.
# The error is that of a foreign library whose own library is missing: swipl 10.1.20 answers
# catch(open_shared_object('libssl-s13suspp-none.so', _), error(E, _), true) with this E.
@testset "S13SUSPP: an OpenSSL library that cannot be opened is refused by name" begin
    gd = LK.PL_global_data{_CR}()
    ld = LK.PL_local_data{_CR}(gd)
    @test LK.ssl_library(ld, LK.libcrypto)
    @test LK.PL_exception(ld, 0) == 0
    @test !LK.ssl_library(ld, "libssl-s13suspp-none.so")
    formal = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, LK.PL_exception(ld, 0), formal)
    @test String(copy(LK.PL_get_chars(ld, formal, UInt32(LK.CVT_WRITEQ)))) ==
        "shared_object(open,'libssl-s13suspp-none.so: cannot open shared object file: No such file or directory')"
    LK.PL_clear_exception(ld)
end
