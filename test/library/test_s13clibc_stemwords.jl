# ORIGINAL: a test of packages/nlp/libstemmer_c/examples/stemwords.c (no upstream test)
# test/library/test_s13clibc_stemwords.jl — the program's options, layouts and messages. The stems are those of the
# English Snowball algorithm; the swipl at hand has no library(snowball), so they are written here by hand.
# NOT RUN when written (edit-only, S13CLIBC): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: NONE — a program over bytes and streams; no term is built

function _sw(args::Vector{String}, input::String)
    out = IOBuffer()
    err = IOBuffer()
    status = LK.stemwords_main(vcat("stemwords", args), IOBuffer(input), out, err)
    return status, String(take!(out)), String(take!(err))
end

@testset "stemwords.c" begin
    @test _sw(String[], "running\ncats\nhappiness\n") == (0, "run\ncat\nhappi\n", "")
    @test _sw(String[], "RUNNING\ncats") == (0, "run\ncat\n", "")     # A-Z folded; no final newline
    @test _sw(["-p"], "cats\n") == (0, "cats -> cat\n", "")
    @test _sw(["-p2"], "cats\n") == (0, "cats" * " "^26 * "cat\n", "")
    long = "a"^31
    @test startswith(_sw(["-p2"], long * "\n")[2], long * "\n" * " "^30)
    @test _sw(String[], "") == (0, "", "")

    @testset "files" begin
        mktempdir() do d
            i = joinpath(d, "in")
            o = joinpath(d, "out")
            write(i, "cats\n")
            @test _sw(["-i", i, "-o", o], "") == (0, "", "")
            @test read(o, String) == "cat\n"
            missing_ = joinpath(d, "none")
            @test _sw(["-i", missing_], "") == (1, "", "file " * missing_ * " not found\n")
            # S13THIN16: measured with the C program: a directory opens and is empty, a file that may not be read is not found
            @test _sw(["-i", d], "") == (0, "", "")
            below = joinpath(i, "x")
            @test _sw(["-i", below], "") == (1, "", "file " * below * " not found\n")
            chmod(i, 0o000)
            if ccall(:access, Cint, (Cstring, Cint), i, 4) != 0      # (root may read it)
                @test _sw(["-i", i], "") == (1, "", "file " * i * " not found\n")
            end
            chmod(i, 0o600)
        end
    end

    @testset "errors" begin
        @test _sw(["-l", "klingon"], "") ==
            (1, "", "language `klingon' not available for stemming\n")
        @test _sw(["-o"], "") == (1, "", "-o requires an argument\n")
        status, out, err = _sw(["-z"], "")
        @test status == 1 && err == "option -z unknown\n" &&
            startswith(out, "usage: stemwords ")
        status, out, err = _sw(["-h"], "")
        @test status == 0 && err == "" && endswith(out, "-h displays this help\n")
        @test _sw(["x"], "")[3] == "unexpected parameter x\n"
    end
end
