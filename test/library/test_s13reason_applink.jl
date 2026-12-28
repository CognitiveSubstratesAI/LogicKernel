# ORIGINAL: S13REASON — packages/ssl/ssl_applink.h (applink, app_fopen, app_fclose), packages-ssl 5c57311a. The expected values are read off
# the header. The table a main program on Windows offers is played by a vector of C-callable functions. NOT RUN when written (edit-only).
# TERM TYPES PER CHUNK: REFERENCE — no term is built
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _APL_CALLS = Tuple{Symbol, String, String}[]
const _APL_FILE = Ptr{Cvoid}(UInt(0x1230))

function _apl_open(name::Ptr{UInt8}, mode::Ptr{UInt8})::Ptr{Cvoid}
    push!(_APL_CALLS, (:open, unsafe_string(name), unsafe_string(mode)))
    return _APL_FILE
end
function _apl_close(fp::Ptr{Cvoid})::Cint
    push!(_APL_CALLS, (:close, string(UInt(fp); base=16), ""))
    return Cint(7)
end

@testset "applink: the entry of the table, NULL without a table" begin
    table = [Ptr{Cvoid}(UInt(16 * i)) for i in 0:17]
    GC.@preserve table begin
        @test LK.applink(LK.APPLINK_FCLOSE, pointer(table)) == Ptr{Cvoid}(UInt(160))
        @test LK.applink(LK.APPLINK_FOPEN, pointer(table)) == Ptr{Cvoid}(UInt(176))
    end
    @test LK.applink(LK.APPLINK_FOPEN, Ptr{Ptr{Cvoid}}(C_NULL)) == C_NULL
    Sys.iswindows() || @test LK._applink_table() == C_NULL
end

@testset "app_fopen and app_fclose: the functions of the table, else the C library's" begin
    f_open = @cfunction(_apl_open, Ptr{Cvoid}, (Ptr{UInt8}, Ptr{UInt8}))
    f_close = @cfunction(_apl_close, Cint, (Ptr{Cvoid},))
    empty!(_APL_CALLS)
    @test LK.app_fopen(UInt8[0x61, 0x62, 0x00], "rb", f_open) == _APL_FILE
    # an open FILE of the C library, so that the other function of the two fails the row and does not end the process
    mktempdir() do dir
        path = joinpath(dir, "y")
        write(path, "y")
        fp = LK.app_fopen(push!(Vector{UInt8}(path), 0x00), "r", C_NULL)
        @test fp != C_NULL
        if fp != C_NULL
            rc = LK.app_fclose(fp, f_close)
            @test rc == 7
            rc == 7 && @test LK.app_fclose(fp, C_NULL) == 0      # the table's function left it open
            @test _APL_CALLS ==
                [(:open, "ab", "rb"), (:close, string(UInt(fp); base=16), "")]
        end
    end

    mktempdir() do dir
        path = joinpath(dir, "x")
        write(path, "x")
        fp = LK.app_fopen(push!(Vector{UInt8}(path), 0x00), "r", C_NULL)
        @test fp != C_NULL
        fp == C_NULL || @test LK.app_fclose(fp, C_NULL) == 0
        @test LK.app_fopen(push!(Vector{UInt8}(path * ".none"), 0x00), "r", C_NULL) ==
            C_NULL
    end
    @test length(_APL_CALLS) == 2
end
