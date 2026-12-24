# ORIGINAL: S13PKGNA — the package functions written or given their upstream names in this step: yaml4pl.c
# __utf8_get_char, libstemmer_utf8.c sb_getenc, cryptolib.c ssl_err and atom.c create_chp. swipl cannot call these
# C functions, so the expected values are read from the C. NOT RUN when written (edit-only): UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on no term; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

@testset "__utf8_get_char" begin
    dec(b) = LK.__utf8_get_char(UInt8[b...], 1)
    @test dec((0xc3, 0xa9)) == (3, 0xe9)
    @test dec((0xe2, 0x82, 0xac)) == (4, 0x20ac)
    @test dec((0xf0, 0x9f, 0x98, 0x80)) == (5, 0x1f600)
    @test dec((0xf8, 0x88, 0x80, 0x80, 0x80)) == (6, 0x200000)
    @test dec((0xfc, 0x84, 0x80, 0x80, 0x80, 0x80)) == (7, 0x4000000)
    @test dec((0x80,)) == (2, 0x80)                 # a lone continuation byte is its own code
    @test dec((0xc3, 0x41)) == (2, 0xc3)            # no continuation byte
    @test dec((0xe2, 0x82)) == (2, 0xe2)            # cut short at the end of the buffer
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
