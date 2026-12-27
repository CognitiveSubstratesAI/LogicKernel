# ORIGINAL: S13PKGACQ — `ssl_read`, `ssl_write` (ssl4pl.c, `Sfilter_read`/`Sfilter_write`) with a connected peer, and
# `ssl_inspect_status` where the SSL call returns <= 0. The two ends are OpenSSL connections over a local socket pair;
# the peer is driven by the test. The key and certificate are made at test time (ssl_test_keys.jl): none is committed.
# The statuses expected are the arms of ssl4pl.c ssl_inspect_status; OpenSSL 3 reports a peer that closes without
# close_notify as SSL_ERROR_SSL.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.
# Needs libssl, libcrypto and the openssl program.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("ssl_test_keys.jl")
const _PKS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# the certificate and the key of the server, made once
function _pks_keys()
    dir = mktempdir()
    ssl_test_keys(dir)
    m = SslMake(_ssl_program("openssl"), dir)
    _ssl_openssl(
        m,
        String[
            "req", "-new", "-x509", "-key", "ec.key", "-out", "cert.pem", "-days", "1",
            "-subj", "/CN=localhost"
        ]
    )
    return joinpath(dir, "cert.pem"), joinpath(dir, "ec.key")
end

const _PKS_KEYS = _pks_keys()

_pks_ctx(method::Ptr{Cvoid}) =
    ccall((:SSL_CTX_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), method)

# a non-blocking local socket pair (AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK)
function _pks_pair()
    fds = Cint[-1, -1]
    @test ccall(:socketpair, Cint, (Cint, Cint, Cint, Ptr{Cint}), 1, 1 | 0o4000, 0, fds) ==
        0
    return fds[1], fds[2]
end

_pks_close(fd::Cint) = ccall(:close, Cint, (Cint,), fd)

function _pks_ssl(ctx::Ptr{Cvoid}, fd::Cint)
    ssl = ccall((:SSL_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ctx)
    @test ccall((:SSL_set_fd, LK.libssl), Cint, (Ptr{Cvoid}, Cint), ssl, fd) == 1
    return ssl
end

_pks_raw_read(ssl, buf) = ccall(
    (:SSL_read, LK.libssl), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint), ssl, buf, length(buf)
)
_pks_raw_write(ssl, buf) = ccall(
    (:SSL_write, LK.libssl), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint), ssl, buf, length(buf)
)
_pks_handshake(ssl) = ccall((:SSL_do_handshake, LK.libssl), Cint, (Ptr{Cvoid},), ssl)

function _pks_client(fd::Cint)
    ctx = _pks_ctx(ccall((:TLS_client_method, LK.libssl), Ptr{Cvoid}, ()))
    ssl = _pks_ssl(ctx, fd)
    ccall((:SSL_set_connect_state, LK.libssl), Cvoid, (Ptr{Cvoid},), ssl)
    return ctx, ssl
end

function _pks_server(fd::Cint)
    cert, key = _PKS_KEYS
    ctx = _pks_ctx(ccall((:TLS_server_method, LK.libssl), Ptr{Cvoid}, ()))
    @test ccall(
        (:SSL_CTX_use_certificate_file, LK.libssl),
        Cint,
        (Ptr{Cvoid}, Cstring, Cint),
        ctx,
        cert,
        1
    ) == 1
    @test ccall(
        (:SSL_CTX_use_PrivateKey_file, LK.libssl),
        Cint,
        (Ptr{Cvoid}, Cstring, Cint),
        ctx,
        key,
        1
    ) == 1
    ssl = _pks_ssl(ctx, fd)
    ccall((:SSL_set_accept_state, LK.libssl), Cvoid, (Ptr{Cvoid},), ssl)
    return ctx, ssl
end

_pks_stream() = LK.Sopen_string(zeros(UInt8, 16), 16, "r")::LK.IOSTREAM

# run `f(ld, instance, peer, cfd, sfd)` with a connected pair: `instance` holds the client, `peer` is the server's SSL
function _pks_connected(f)
    gd = LK.PL_global_data{_PKS}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_PKS}(gd)
    cfd, sfd = _pks_pair()
    cctx, client = _pks_client(cfd)
    sctx, server = _pks_server(sfd)
    done = false
    for _ in 1:50
        c = _pks_handshake(client)
        s = _pks_handshake(server)
        done = c == 1 && s == 1
        done && break
    end
    @test done
    instance = LK.PL_SSL_INSTANCE{_PKS}(
        LK.ssl_new(gd), client, nothing, nothing, _pks_stream(), _pks_stream(), 0, false,
        C_NULL, C_NULL
    )
    old = LK.GLOBAL_LD()
    LK.TLD_set_LD(ld)
    try
        f(ld, instance, server, cfd, sfd)
    finally
        LK.TLD_set_LD(old)
        ccall((:SSL_free, LK.libssl), Cvoid, (Ptr{Cvoid},), client)
        ccall((:SSL_free, LK.libssl), Cvoid, (Ptr{Cvoid},), server)
        ccall((:SSL_CTX_free, LK.libssl), Cvoid, (Ptr{Cvoid},), cctx)
        ccall((:SSL_CTX_free, LK.libssl), Cvoid, (Ptr{Cvoid},), sctx)
        _pks_close(cfd)
        sfd >= 0 && _pks_close(sfd)
    end
    return nothing
end

@testset "ssl_read and ssl_write with a connected peer [$(nameof(_PKS))]" begin
    _pks_connected() do ld, instance, server, cfd, sfd
        out = Vector{UInt8}("..hello")
        @test LK.Sfilter_write(instance, out, 3, 5) == 5
        buf = zeros(UInt8, 16)
        @test _pks_raw_read(server, buf) == 5
        @test String(buf[1:5]) == "hello"

        @test _pks_raw_write(server, Vector{UInt8}("world!")) == 6
        into = fill(UInt8('.'), 10)
        @test LK.Sfilter_read(instance, into, 3, 8) == 6
        @test String(into) == "..world!.."
        @test !instance.fatal_alert

        # the peer's close_notify is end of file
        ccall((:SSL_shutdown, LK.libssl), Cint, (Ptr{Cvoid},), server)
        @test LK.Sfilter_read(instance, into, 1, 8) == 0
        @test LK.Sferror(instance.dread) == 0
    end
end

@testset "ssl_inspect_status: nothing to read, retry unless the wire timed out [$(nameof(_PKS))]" begin
    _pks_connected() do ld, instance, server, cfd, sfd
        buf = zeros(UInt8, 16)
        n = Int(_pks_raw_read(instance.ssl, buf))
        @test n == -1
        @test LK.ssl_inspect_status(ld, instance, n, LK.STAT_READ) == LK.SSL_PL_RETRY
        wire = _pks_stream()
        instance.sread = wire
        n = Int(_pks_raw_read(instance.ssl, buf))
        @test LK.ssl_inspect_status(ld, instance, n, LK.STAT_READ) == LK.SSL_PL_RETRY
        wire.flags |= LK.SIO_TIMEOUT
        n = Int(_pks_raw_read(instance.ssl, buf))
        @test LK.ssl_inspect_status(ld, instance, n, LK.STAT_READ) == LK.SSL_PL_ERROR
        @test !instance.fatal_alert
    end
end

@testset "ssl_inspect_status: the socket is full, retry unless the wire timed out [$(nameof(_PKS))]" begin
    _pks_connected() do ld, instance, server, cfd, sfd
        chunk = zeros(UInt8, 16384)
        n = 1
        for _ in 1:10_000
            n = Int(_pks_raw_write(instance.ssl, chunk))
            n <= 0 && break
        end
        @test n == -1
        @test LK.ssl_inspect_status(ld, instance, n, LK.STAT_WRITE) == LK.SSL_PL_RETRY
        wire = _pks_stream()
        wire.flags |= LK.SIO_TIMEOUT
        instance.swrite = wire
        n = Int(_pks_raw_write(instance.ssl, chunk))
        @test LK.ssl_inspect_status(ld, instance, n, LK.STAT_WRITE) == LK.SSL_PL_ERROR
    end
end

@testset "ssl_read: the peer goes without close_notify [$(nameof(_PKS))]" begin
    _pks_connected() do ld, instance, server, cfd, sfd
        _pks_close(sfd)
        into = zeros(UInt8, 8)
        @test LK.Sfilter_read(instance, into, 1, 8) == -1
        @test instance.fatal_alert
        @test LK.Sferror(instance.dread) == 1
    end
end

@testset "ssl_write: the peer is gone [$(nameof(_PKS))]" begin
    _pks_connected() do ld, instance, server, cfd, sfd
        _pks_close(sfd)
        @test LK.Sfilter_write(instance, Vector{UInt8}("x"), 1, 1) == -1
        @test instance.fatal_alert
    end
end

@testset "ssl_inspect_status: a handshake answered by no TLS peer raises [$(nameof(_PKS))]" begin
    gd = LK.PL_global_data{_PKS}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_PKS}(gd)
    cfd, sfd = _pks_pair()
    cctx, client = _pks_client(cfd)
    @test _pks_handshake(client) == -1                      # the hello is written, no answer yet
    junk = Vector{UInt8}("HTTP/1.0 400 Bad Request\r\n\r\n")
    @test ccall(:write, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), sfd, junk, length(junk)) ==
        length(junk)
    n = Int(_pks_handshake(client))
    @test n == -1
    instance = LK.PL_SSL_INSTANCE{_PKS}(
        LK.ssl_new(gd), client, nothing, nothing, nothing, nothing, 0, false, C_NULL, C_NULL
    )
    @test LK.ssl_inspect_status(ld, instance, n, LK.STAT_NEGOTIATE) == LK.SSL_PL_ERROR
    @test instance.fatal_alert
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    ccall((:SSL_free, LK.libssl), Cvoid, (Ptr{Cvoid},), client)
    ccall((:SSL_CTX_free, LK.libssl), Cvoid, (Ptr{Cvoid},), cctx)
    _pks_close(cfd)
    _pks_close(sfd)
end
