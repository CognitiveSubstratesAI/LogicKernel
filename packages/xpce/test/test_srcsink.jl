# ORIGINAL: class source_sink (packages/xpce/src/itf/srcsink.c): the names of the encodings, the class table, and an object of it after
# pceInitialise. Expected values are worked out from the C, whose line is named. Reading needs a stream, so LogicKernel around it.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))

const X = XPCE

@testset "the names of the encodings (srcsink.c:77-119)" begin
    pairs = [
        X.NAME_octet => X.ENC_OCTET,
        X.NAME_ascii => X.ENC_ASCII,
        X.NAME_iso_latin_1 => X.ENC_ISO_LATIN_1,
        X.NAME_text => X.ENC_ANSI,
        X.NAME_utf8 => X.ENC_UTF8,
        X.NAME_unicodeBe => X.ENC_UTF16BE,
        X.NAME_unicodeLe => X.ENC_UTF16LE,
        X.NAME_wchar => X.ENC_WCHAR
    ]
    @test [en.name => en.code for en in X.enc_names] == pairs
    for (name, code) in pairs
        @test X.encoding_to_name(code) == name
        @test X.name_to_encoding(name) == code
    end
    # C ends at the row of 0: @nil one way, ENC_UNKNOWN the other
    @test X.isNil(X.encoding_to_name(X.ENC_UNKNOWN))
    @test X.name_to_encoding(X.NAME_file) == X.ENC_UNKNOWN
end

@testset "the class table (srcsink.c:287-330)" begin
    @test (length(X.var_source_sink), length(X.send_source_sink)) == (1, 6)
    @test (length(X.get_source_sink), length(X.rc_source_sink)) == (5, 1)
    @test X.source_sink_decls.term_arity == 0
end
