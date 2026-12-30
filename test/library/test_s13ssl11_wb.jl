# ORIGINAL: white-box tests of packages/ssl/ssl4pl_io.jl (packages/ssl/ssl4pl.c, cryptolib.c): the writing BIO and
# the handshake of one side over two memory streams, one for each direction of the wire. There is no peer.
# NOT RUN when written (edit-only, S13SSL11).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SSL11 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A memory stream that is written into, with the buffer and size it fills."
function _ssl11_sink()
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    return (LK.Sopenmem(bufp, sizep, "w"), bufp, sizep)
end

"What was written to a sink, which is closed."
function _ssl11_written(s, bufp, sizep)
    LK.Sclose(s)
    b = bufp[]
    return (b === nothing || sizep[] == 0) ? UInt8[] : b[1:sizep[]]
end

"`writeq` of the formal of the pending exception, which is cleared; `nothing` where none is pending."
function _ssl11_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, ex, formal)
    s = String(copy(LK.PL_get_chars(ld, formal, UInt32(LK.CVT_WRITEQ))))
    LK.PL_clear_exception(ld)
    return s
end

"A term reference holding the term read from `text`."
function _ssl11_term(ld, text::String)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits(text))
    return t
end

"The configuration `ssl_context(role, C, options, default)` makes."
function _ssl11_config(ld, role::String, options::String)
    config = LK.PL_new_term_ref(ld)
    rc = LK.pl_ssl_context(
        ld, _ssl11_term(ld, role), config, _ssl11_term(ld, options),
        _ssl11_term(ld, "default")
    )
    @test rc == LK.FTRUE
    return LK.get_conf(ld, config)
end

# 11.0.4 (packages-ssl 3d73eb0): the host flags of a connection. `ssl_ssl_bio` sets them before the handshake, which fails in these tests
# and frees the connection: libssl's info callback reads them on the way.
const _SSL11_HOSTFLAGS = Ref{Cuint}(0xff)
function _ssl11_info(ssl::Ptr{Cvoid}, ::Cint, ::Cint)::Cvoid
    param = ccall((:SSL_get0_param, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ssl)
    _SSL11_HOSTFLAGS[] = ccall(
        (:X509_VERIFY_PARAM_get_hostflags, LK.libcrypto), Cuint, (Ptr{Cvoid},), param
    )
    return nothing
end

"The host flags of a connection that a client with the configuration `conf` starts."
function _ssl11_hostflags(ld, conf)
    ccall(
        (:SSL_CTX_set_info_callback, LK.libssl), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}), conf.ctx,
        @cfunction(_ssl11_info, Cvoid, (Ptr{Cvoid}, Cint, Cint))
    )
    _SSL11_HOSTFLAGS[] = 0xff
    swrite, bufp, sizep = _ssl11_sink()
    @test LK.ssl_ssl_bio(ld, conf, LK.Sopen_string(UInt8[0x00], 0, "r"), swrite) === nothing
    LK.PL_exception(ld, 0) == 0 || LK.PL_clear_exception(ld)
    _ssl11_written(swrite, bufp, sizep)
    return _SSL11_HOSTFLAGS[]
end

@testset "S13SSL11 ssl4pl wire" begin
    gd = LK.PL_global_data{_SSL11}()
    ld = LK.PL_local_data{_SSL11}(gd)
    @test LK.ssl_lib_init(gd) == 0
    @test gd.ssl_ctx_idx >= 0

    @testset "the writing BIO writes to the Prolog stream" begin
        s, bufp, sizep = _ssl11_sink()
        method = LK.bio_write_method()
        @test method != C_NULL
        bio = ccall((:BIO_new, LK.libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), method)
        data = collect(codeunits("s13ssl11"))
        n = GC.@preserve s data begin
            ccall(
                (:BIO_set_ex_data, LK.libcrypto), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}),
                bio, 0, pointer_from_objref(s)
            )
            ccall(
                (:BIO_write, LK.libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint),
                bio, pointer(data), length(data)
            )
        end
        @test n == 8
        ccall((:BIO_free, LK.libcrypto), Cint, (Ptr{Cvoid},), bio)
        ccall((:BIO_meth_free, LK.libcrypto), Cvoid, (Ptr{Cvoid},), method)
        @test _ssl11_written(s, bufp, sizep) == data
    end

    @testset "the BIO methods of a connection are freed once" begin
        instance = LK.PL_SSL_INSTANCE{_SSL11}(
            LK.ssl_new(gd), Ptr{Cvoid}(C_NULL), nothing, nothing, nothing, nothing, 0,
            false, C_NULL, C_NULL
        )
        instance.rmethod = LK.bio_read_method()
        instance.wmethod = LK.bio_write_method()
        LK.ssl_free_bio_methods(instance)
        @test instance.rmethod == C_NULL
        @test instance.wmethod == C_NULL
        @test LK.ssl_free_bio_methods(instance) === nothing
    end

    @testset "a client sends its hello, with the host name, and sees the end of the wire" begin
        conf = _ssl11_config(ld, "client", "[host('s13ssl11.example')]")
        sread = LK.Sopen_string(UInt8[0x00], 0, "r")
        swrite, bufp, sizep = _ssl11_sink()
        @test LK.ssl_ssl_bio(ld, conf, sread, swrite) === nothing
        LK.PL_exception(ld, 0) == 0 || LK.PL_clear_exception(ld)
        hello = _ssl11_written(swrite, bufp, sizep)
        @test length(hello) > 5
        @test hello[1:min(2, end)] == UInt8[0x16, 0x03]        # a handshake record
        @test occursin("s13ssl11.example", String(copy(hello)))
    end

    @testset "always_check_subject and groups: the options, and a copy of the context (11.0.4)" begin
        plain = _ssl11_config(ld, "client", "[host(localhost)]")
        @test !plain.always_check_subject && plain.groups === nothing
        @test _ssl11_hostflags(ld, plain) == 0
        conf = _ssl11_config(
            ld, "client",
            "[host(localhost), always_check_subject(true), groups('P-256:P-384')]"
        )
        @test conf.always_check_subject && conf.groups == codeunits("P-256:P-384")
        @test _ssl11_hostflags(ld, conf) == 1           # X509_CHECK_FLAG_ALWAYS_CHECK_SUBJECT
        from, to = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        @test LK.PL_put_atom_api(ld, from, conf.atom)
        @test LK.pl_ssl_copy_context(ld, from, to) == LK.FTRUE
        new = LK.get_conf(ld, to)
        @test new !== conf && new.always_check_subject && new.groups == conf.groups
    end

    @testset "a server that reads no TLS raises an SSL error" begin
        conf = _ssl11_config(ld, "server", "[]")
        request = collect(codeunits("GET / HTTP/1.0\r\n\r\n"))
        sread = LK.Sopen_string(request, length(request), "r")
        swrite, bufp, sizep = _ssl11_sink()
        @test LK.ssl_ssl_bio(ld, conf, sread, swrite) === nothing
        formal = _ssl11_formal(ld)
        @test formal !== nothing && startswith(formal, "ssl_error(")
        _ssl11_written(swrite, bufp, sizep)
    end

    # ssl_ssl_bio (ssl4pl.c) keeps the first configuration at `ssl_orig_idx`: ssl_switch_config() drops the reference of
    # the configuration it replaces only where that is not the first one. The handshake fails later (the server has no
    # certificate), so the second configuration keeps the reference of the switch.
    @testset "the sni_hook replaces the first configuration, which keeps its references" begin
        mktempdir() do dir
            prog = joinpath(dir, "sni.pl")
            write(prog, "s13b_sni(C, _, _, C).\n")
            @test LK.load_file!(gd, ld, prog) == (:ok, nothing)
        end
        conf = _ssl11_config(ld, "client", "[host('s13bodies.example')]")
        sread = LK.Sopen_string(UInt8[0x00], 0, "r")
        swrite, bufp, sizep = _ssl11_sink()
        @test LK.ssl_ssl_bio(ld, conf, sread, swrite) === nothing
        LK.PL_exception(ld, 0) == 0 || LK.PL_clear_exception(ld)
        hello = _ssl11_written(swrite, bufp, sizep)

        first_conf = _ssl11_config(ld, "server", "[]")
        second = _ssl11_config(ld, "server", "[]")
        hook = _ssl11_term(ld, "s13b_sni(_)")
        blob = LK.PL_new_term_ref(ld)
        @test LK.PL_put_atom_api(ld, blob, second.atom)
        @test LK.PL_unify_arg(ld, 1, hook, blob)
        first_conf.cb_sni = LK.PL_SSL_CALLBACK{_SSL11}(
            LK.PL_record(ld, hook), LK.MODULE_user(gd)
        )
        LK.ssl_init_sni(first_conf)
        function count(c)
            p = LK.fetchAtomArray(ld.atoms, LK.indexAtom(c.atom))
            return LK.ATOM_REF_COUNT(@atomic p.references)
        end
        before = (count(first_conf), count(second))
        sread = LK.Sopen_string(hello, length(hello), "r")
        swrite, bufp, sizep = _ssl11_sink()
        old = LK.GLOBAL_LD()
        LK.TLD_set_LD(ld)                                       # the callbacks of libssl run in this engine
        try
            @test LK.ssl_ssl_bio(ld, first_conf, sread, swrite) === nothing
        finally
            LK.TLD_set_LD(old)
        end
        LK.PL_exception(ld, 0) == 0 || LK.PL_clear_exception(ld)
        _ssl11_written(swrite, bufp, sizep)
        @test (count(first_conf), count(second)) == (before[1], before[2] + 1)
    end
end
