# ORIGINAL: a differential of library(sha) (packages/clib/sha4pl.c, sha.pl, sha1/) against swipl at the pin
# test/library/test_s13csha_swipl.jl — sha_hash/3, sha_new_ctx/2, sha_hash_ctx/4, hmac_sha/4, hash_atom/2, through
# ONE program (test_s13csha_swipl.pl: rows t(Name, Line)); the kernel's lines compared with test_s13csha_swipl.out,
# written from swipl 10.1.20; rows t57, t58 and t61..t72 by the sha4pl.c of 10.1.21 (packages-clib 5ff56f1), loaded in it.
# NOT RUN on the kernel when written (edit-only, S13CSHA): every expectation on it is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SH_PL = joinpath(@__DIR__, "test_s13csha_swipl.pl")
const _SH_OUT = joinpath(@__DIR__, "test_s13csha_swipl.out")
const _SH_NROWS = 72
const _SH_PINNED = setdiff(1:60, (57, 58))       # the rows 10.1.20 answers in the same way
const _SH_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _SH_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 60, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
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

@testset "S13DIVCLIB2: a context whose digest size is not its algorithm's is none" begin
    b = LK.sha_context_bytes(
        LK.sha4pl_context(
            LK.optval(LK.ALGORITHM_SHA1, 20, 0, UInt32(LK.REP_UTF8)), LK.clib_sha1_ctx(),
            LK.sha2_ctx()
        ),
        zeros(UInt8, LK.SHA_CONTEXT_SIZE)
    )
    @test length(b) == 256 && b[17] == 20
    @test LK.sha_context_of(b) isa LK.sha4pl_context
    b[17] = 21                                              # digest_size
    @test LK.sha_context_of(b) === nothing
    b[17] = 19
    @test LK.sha_context_of(b) === nothing
    b[17] = 32
    b[9] = LK.ALGORITHM_SHA256                              # sha2_len is 0
    @test LK.sha_context_of(b) === nothing
    b[249] = 32
    @test LK.sha_context_of(b) isa LK.sha4pl_context
    b[36] = 0x80                                            # encoding
    @test LK.sha_context_of(b) === nothing
end

# sha2.c's one-shot digests: the hexadecimal digits are swipl 10.1.20's (library(sha), `sha_hash(abc, H, [algorithm(A)])`).
@testset "S13DIVCLIB4: sha224, sha256, sha384 and sha512 of sha2.c" begin
    abc = Vector{UInt8}("abcdef")
    for (f, len, want) in (
        (LK.sha224, 28,
            "23097d223405d8228642a477bda255b32aadbce4bda0b3f7e36c9da7"),
        (LK.sha256, 32,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
        (LK.sha384, 48,
            "cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed" *
            "8086072ba1e7cc2358baeca134c825a7"),
        (LK.sha512, 64,
            "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a" *
            "2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f")
    )
        got = f(abc, 3)
        @test length(got) == len && bytes2hex(got) == want
        @test f(abc, 6) == LK.sha2(len, abc, 6)
    end
end

# pwd2key.c: its own test table (`tests[]`, SHA-1); no Prolog predicate calls `derive_key`. The longer keys, and the SHA-256
# one, whose password is hashed first (70 bytes), are Python's `hashlib.pbkdf2_hmac`.
@testset "S13DIVCLIB4: derive_key of pwd2key.c" begin
    pwd = Vector{UInt8}("password")
    raeburn = Vector{UInt8}("ATHENA.MIT.EDUraeburn")
    for (salt, iter, want) in (
        (hex2bytes("12345678"), 5, "5c75cef01a960df74cb6b49b9e38e6b5"),
        (hex2bytes("1234567878563412"), 5, "d1daa78615f287e6a1c8b120d7062a49"),
        (raeburn, 1, "cdedb5281bb2f801565a1122b2563515"),
        (raeburn, 2, "01dbee7f4a9e243e988b62c73cda935d"),
        (raeburn, 1200, "5c08eb61fdf71e4e4ec3cf6ba1f5512b")
    )
        key = LK.derive_key(LK.clib_sha1_ctx, pwd, 8, salt, length(salt), iter, 16)
        @test bytes2hex(key) == want
    end
    @test bytes2hex(LK.derive_key(LK.clib_sha1_ctx, pwd, 8, raeburn, 21, 2, 50)) ==
        "01dbee7f4a9e243e988b62c73cda935da05378b93244ec8f48a99e61ad799d86" *
          "4dc72e21cc9d691eb39f30ffb788a613443c"
    long = fill(UInt8('p'), 70)
    @test bytes2hex(
        LK.derive_key(LK.sha256_ctx, long, 70, Vector{UInt8}("salt"), 4, 3, 40)
    ) ==
        "96a1c57e266dc48cc008d5927daad2fc4daf6905e2a9365c04efaed5164f52f1" *
          "b7be92b9d0edf9cd"
end

# sha4pl.c and hash_stream.c each have an enum with these names: two sets of constants here.
@testset "S13DIVCLIB4: the algorithms of sha4pl.c and of hash_stream.c" begin
    @test LK.ALGORITHM_SHA1 === 0 && LK.ALGORITHM_SHA512 === 4
    @test Int(LK.HASH_ALGORITHM_MD5) == 0 && Int(LK.HASH_ALGORITHM_SHA1) == 1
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
        _sh_same(live[_SH_PINNED], readlines(_SH_OUT)[_SH_PINNED])
    end
end
