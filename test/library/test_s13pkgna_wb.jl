# ORIGINAL: S13PKGNA — the package functions written or given their upstream names in this step: yaml4pl.c
# utf8_put_char, libstemmer_utf8.c sb_getenc, cryptolib.c ssl_err and atom.c create_chp. swipl cannot call these
# C functions, so the expected values are read from the C. NOT RUN when written (edit-only): UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on no term; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

@testset "yaml_utf8_put_char" begin                 # yaml4pl.c utf8_put_char (10.1.21)
    enc(c) = (out=zeros(UInt8, 4); n=LK.yaml_utf8_put_char(out, c); out[1:n])
    for c in
        (0x00, 0x7f, 0x80, 0xe9, 0x7ff, 0x800, 0x20ac, 0xffff, 0x10000, 0x1f600, 0x10ffff)
        @test enc(Int(c)) == codeunits(string(Char(c)))
    end
end

@testset "sb_getenc" begin
    @test LK.sb_getenc(nothing) == LK.SB_ENC_UTF_8
    @test LK.sb_getenc("UTF_8") == LK.SB_ENC_UTF_8
    @test LK.sb_getenc("ISO_8859_1") == LK.SB_ENC_UNKNOWN
    @test LK.sb_stemmer_new("english", "ISO_8859_1") === nothing
    @test LK.sb_stemmer_new("english", "UTF_8") !== nothing
end

@testset "ssl_err prints at any debug level" begin
    old = LK.ssl_set_debug(-1)
    text = mktemp() do path, io
        redirect_stderr(io) do
            LK.ssl_err("Cannot save application data\n")
        end
        flush(io)
        read(path, String)
    end
    LK.ssl_set_debug(old)
    @test text == "Cannot save application data\n"
end

@testset "create_chp" begin
    choices = Tuple{Int, Int}[]
    @test all(i -> LK.create_chp(choices, i, 2i), 1:LK.MAX_CHOICES)
    @test choices[1] == (1, 4)
    @test !LK.create_chp(choices, 11, 22)
    @test length(choices) == LK.MAX_CHOICES
end
