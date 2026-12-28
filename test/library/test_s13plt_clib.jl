# ORIGINAL: upstream's own tests of packages/clib, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKCLIB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/clib/test_af_unix.pl [$(nameof(_PKCLIB))]" begin
    # (no plunit unit. The server thread waits in accept(2) until thread_signal/2 ends the wait)
    pk_run_test_file(_PKCLIB, "clib", "test_af_unix.pl", :test_af_unix; plunit=false)
end

@testset "packages/clib/test_cgi.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_cgi.pl", :test_cgi; executable=true)   # post/4 starts prolog(swipl)
end

@testset "packages/clib/test_crypt.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_crypt.pl", :test_crypt)
end

@testset "packages/clib/test_desktop.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_desktop.pl", :test_desktop; executable=true)
end

@testset "packages/clib/test_filesex.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_filesex.pl", :test_filesex)
end

@testset "packages/clib/test_memfile.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_memfile.pl", :test_memfile)
end

@testset "packages/clib/test_process.pl [$(nameof(_PKCLIB))]" begin
    # (`detached` is the one test here that starts Prolog, and it does not wait for that process)
    pk_run_test_file(
        _PKCLIB, "clib", "test_process.pl", :test_process; executable=true, answers=false
    )
end

@testset "packages/clib/test_readutil.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_readutil.pl", :test_readutil)
end

@testset "packages/clib/test_socket.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_socket.pl", :test_socket)
end

@testset "packages/clib/test_stream.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_stream.pl", :test_stream)
end

@testset "packages/clib/test_time.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_time.pl", :test_time)
end

@testset "packages/clib/test_udp_sockets.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_udp_sockets.pl", :test_udp_sockets)
end

@testset "packages/clib/test_uri.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_uri.pl", :test_uri)
end

@testset "packages/clib/test_uuid.pl [$(nameof(_PKCLIB))]" begin
    pk_run_test_file(_PKCLIB, "clib", "test_uuid.pl", :test_uuid)
end
