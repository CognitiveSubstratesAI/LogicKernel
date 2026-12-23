# ORIGINAL: S13LEAF5 — packages/ssl/crypt_blowfish.c. The expected strings are libcrypt's `crypt()` on the Linux
# machine that wrote this file (libxcrypt, the same algorithm). Term-free: bytes only.

using Test, LogicKernel
const LK = LogicKernel

_hash(key::Vector{UInt8}, setting::String) =
    LK._crypt_blowfish_rn(key, Vector{UInt8}(setting))

@testset "S13LEAF5 crypt_blowfish.c" begin
    rows = (
        (Vector{UInt8}("U*U"),
            "\$2a\$05\$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW"),
        (Vector{UInt8}("U*U*"),
            "\$2b\$05\$CCCCCCCCCCCCCCCCCCCCC.VGOzA784oUp/Z0DY336zx7pLYAy0lwK"),
        (UInt8[], "\$2y\$04\$abcdefghijklmnopqrstuubyCG3zY1GIXMyxfivm.ClDiInHzxjiq"),
        (UInt8[0xff, 0xff, 0xa3],
            "\$2x\$05\$/OK.fbVrR/bpIqNJ5ianF.CE5elHaaO4EbggVDjb8P19RukzXSM3e"),
        (UInt8[0xff, 0xff, 0xa3],
            "\$2a\$05\$/OK.fbVrR/bpIqNJ5ianF.nqd1wy.pTMdcvrRWxyiGL2eMz.2a85."),
        (fill(UInt8('a'), 80),
            "\$2b\$04\$abcdefghijklmnopqrstuuBzzIgyKkz7xMWYSzkIjUSnxEQFQ0WNe")
    )
    for (key, want) in rows
        @test _hash(key, want[1:29]) == Vector{UInt8}(want)
        @test _hash(key, want) == Vector{UInt8}(want)          # a whole hash is a setting
    end
    for bad in ("", "\$1\$05\$CCCCCCCCCCCCCCCCCCCCC.", "\$2c\$05\$CCCCCCCCCCCCCCCCCCCCC.",
        "\$2a\$32\$CCCCCCCCCCCCCCCCCCCCC.", "\$2a\$03\$CCCCCCCCCCCCCCCCCCCCC.",
        "\$2a\$05\$CCCC", "\$2a\$05CCCCCCCCCCCCCCCCCCCCCC.")
        @test _hash(Vector{UInt8}("U*U"), bad) === nothing
    end
end

@testset "S13LEAF5 crypt_blowfish.c: the salt generator" begin
    input = collect(UInt8, 0xf0:0xff)
    salt(prefix, count) =
        LK._crypt_gensalt_blowfish_rn(Vector{UInt8}(prefix), count, input)
    # what crypt_gensalt_rn() of libcrypt.so.1 (the same generator) gives for these 16 bytes
    @test String(salt("\$2a\$", 0)) == "\$2a\$05\$6NFw69Rz7td28dp59N189u"
    @test String(salt("\$2b\$", 4)) == "\$2b\$04\$6NFw69Rz7td28dp59N189u"
    @test String(salt("\$2y\$", 31)) == "\$2y\$31\$6NFw69Rz7td28dp59N189u"
    @test salt("\$2b\$", 3) === nothing
    @test salt("\$2b\$", 32) === nothing
    @test salt("\$2x\$", 5) === nothing
    @test salt("\$1", 5) === nothing
    @test LK._crypt_gensalt_blowfish_rn(Vector{UInt8}("\$2b\$"), 5, input[1:15]) ===
        nothing
    # the setting is one the hash takes
    setting = salt("\$2b\$", 4)
    hash = LK._crypt_blowfish_rn(Vector{UInt8}("secret"), setting)
    @test hash !== nothing && hash[1:(length(setting) - 1)] == setting[1:(end - 1)]
end

@testset "S13LEAF5 crypt_blowfish.c: the text of a refused hash" begin
    magic(setting, size) = LK._crypt_output_magic(Vector{UInt8}(setting), size)
    @test String(magic("\$2x\$", 61)) == "*0"
    @test String(magic("*0", 61)) == "*1"
    @test String(magic("*1", 61)) == "*0"
    @test magic("*0", 2) === nothing
end
