# ORIGINAL: library(ssl) (packages/ssl/ssl.pl over packages/ssl/ssl4pl.c) loaded and run through a program: the
# registered predicates, TLS between a client and a server over a loopback socket pair with close_notify, a wrong
# certificate; and the maker of the files upstream's test_ssl.pl reads from `etc/`.
#
# Where the expected values come from. The program's rows: test_s13ssl12_swipl.out, written by swipl 10.1.20 with the
# ssl4pl.c of 10.1.21 from test_s13ssl12_swipl.pl (with OpenSSL 3.0.13; the error codes and texts are that library's). The
# rows t48 and t49 are swipl 11.1.0's (af9e2e7e), which writes the whole .out the same.
# `ssl_options` block of test_ssl.pl: upstream's own test, all 7 cases of which swipl 10.1.20 passes over files made
# by the commands of `_ssl12_etc`. No certificate or key is kept in the tree: the openssl program makes them in a
# mktempdir() at test time, which is removed afterwards. The file fails where openssl is not on PATH.
# NOT RUN when written (edit-only, S13SSL12): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SSL12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SSL12_PL = joinpath(@__DIR__, "test_s13ssl12_swipl.pl")
const _SSL12_OUT = joinpath(@__DIR__, "test_s13ssl12_swipl.out")
const _SSL12_UPSTREAM = joinpath(@__DIR__, "..", "..", "packages", "ssl", "test_ssl.pl")
const _SSL12_NROWS = 49

function _ssl12_openssl(args::String...)
    exe = Sys.which("openssl")
    exe === nothing &&
        error("test_s13ssl12_wb.jl needs the program `openssl`, which is not on PATH")
    err = IOBuffer()
    cmd = ignorestatus(Cmd(String[exe, args...]))
    p = run(pipeline(cmd; stdout=devnull, stderr=err))
    success(p) || error("openssl ", args[1], " failed: ", String(take!(err)))
    return nothing
end

"The files test_s13ssl12_swipl.pl reads, made in `dir`."
function _ssl12_files(dir::String)
    f(name) = joinpath(dir, name)
    cnf = f("ca.cnf")
    write(
        cnf,
        "[req]\ndistinguished_name=dn\n[dn]\n" *
        "[v3_ca]\nbasicConstraints=critical,CA:TRUE\nsubjectKeyIdentifier=hash\n" *
        "[leaf]\nbasicConstraints=CA:FALSE\nsubjectAltName=DNS:localhost\n" *
        "[ip]\nbasicConstraints=CA:FALSE\nsubjectAltName=IP:127.0.0.1\n" *
        "[odd]\nbasicConstraints=CA:FALSE\n" *
        "subjectAltName=DER:30:05:82:03:61:00:62\n" *          # DNS:a, a zero byte, b
        "crlDistributionPoints=odd_point\n" *
        "[odd_point]\nrelativename=odd_name\n[odd_name]\nCN=point\n" *
        "[ca]\ndefault_ca=s13ssl12_ca\n" *
        "[s13ssl12_ca]\ndatabase=" * f("index.txt") *
        "\ndefault_md=sha256\ndefault_crl_days=1\n"
    )
    write(f("index.txt"), "")
    for n in ("ca", "other")
        _ssl12_openssl(
            "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
            "-subj", "/O=s13ssl12/CN=" * n, "-config", cnf, "-extensions", "v3_ca",
            "-keyout", f(n * ".key"), "-out", f(n * ".crt")
        )
    end
    _ssl12_openssl(
        "req", "-new", "-newkey", "rsa:2048", "-nodes", "-subj", "/CN=localhost",
        "-config", cnf, "-keyout", f("leaf.key"), "-out", f("leaf.csr")
    )
    for (n, serial) in (("leaf", "0x12"), ("ip", "0x13"), ("odd", "0x14"))
        _ssl12_openssl(
            "x509", "-req", "-in", f("leaf.csr"), "-CA", f("ca.crt"), "-CAkey", f("ca.key"),
            "-set_serial", serial, "-days", "1", "-sha256", "-extfile", cnf,
            "-extensions", n, "-out", f(n * ".crt")
        )
    end
    _ssl12_openssl("pkey", "-in", f("leaf.key"), "-pubout", "-out", f("leaf.pub"))
    _ssl12_openssl(
        "ca", "-config", cnf, "-gencrl", "-keyfile", f("ca.key"), "-cert", f("ca.crt"),
        "-out", f("ca.crl")
    )
    return dir
end

# The names, subjects and passwords are those of upstream's etc/ (etc/README: CA.pl -newca, -newreq, -sign).
# CA.pl's own bookkeeping files (careq.pem, crlnumber, index.txt, serial, newcerts/) are not made: no test reads them.
"The files of upstream's `etc/` that hold certificates and keys, made under `dir`."
function _ssl12_etc(dir::String)
    f(name) = joinpath(dir, "etc", split(name, '/')...)
    for sub in ("demoCA/private", "server", "client")
        mkpath(f(sub))
    end
    cnf = joinpath(dir, "etc.cnf")
    write(
        cnf,
        "[req]\ndistinguished_name=dn\n[dn]\n[v3_ca]\nbasicConstraints=CA:TRUE\n" *
        "[leaf]\nbasicConstraints=CA:FALSE\n"
    )
    base = "/C=NL/ST=Noord-Holland"
    cacert, cakey = f("demoCA/cacert.pem"), f("demoCA/private/cakey.pem")
    _ssl12_openssl(
        "req", "-x509", "-newkey", "rsa:2048", "-days", "1", "-sha256",
        "-passout", "pass:apenoot", "-subj",
        base * "/O=Diff Automatisering/OU=Support group/CN=J. van der Steen" *
        "/emailAddress=info@diff.nl",
        "-config", cnf, "-extensions", "v3_ca", "-keyout", cakey, "-out", cacert
    )
    for (serial, who, unit, pw) in
        ((1, "server", "Server", "apenoot1"), (2, "client", "Client", "apenoot2"))
        key, cert = f(who * "/" * who * "-key.pem"), f(who * "/" * who * "-cert.pem")
        csr = joinpath(dir, who * ".csr")
        subject =
            base * "/L=Amsterdam/O=Diff Automatisering/OU=" * unit *
            "/CN=J. van der Steen/emailAddress=J.van.der.Steen@diff.nl"
        _ssl12_openssl(
            "req", "-new", "-newkey", "rsa:2048", "-passout", "pass:" * pw,
            "-subj", subject, "-config", cnf, "-keyout", key, "-out", csr
        )
        # -text: the readable form before the PEM, as CA.pl -sign leaves it
        _ssl12_openssl(
            "x509", "-req", "-text", "-in", csr, "-CA", cacert, "-CAkey", cakey,
            "-passin", "pass:apenoot", "-set_serial", string(serial), "-days", "1",
            "-sha256", "-extfile", cnf, "-extensions", "leaf", "-out", cert
        )
    end
    _ssl12_openssl(
        "pkcs12", "-export", "-in", f("client/client-cert.pem"),
        "-inkey", f("client/client-key.pem"), "-passin", "pass:apenoot2",
        "-passout", "pass:apenoot2", "-out", f("client/client-cert.p12")
    )
    return dir
end

"Load `path` into a fresh database: its engine."
function _ssl12_load(::Type{T}, path::String) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ssl12_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows over the files of `dir`."
function _ssl12_kernel(::Type{T}, dir::String) where {T}
    ld = _ssl12_load(T, _SSL12_PL)
    lines = String[]
    for i in 1:_SSL12_NROWS
        name = "t" * lpad(i, 2, '0')
        args = T[
            lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_sym(T, Symbol(dir)),
            lk_var(T, UInt64(1))
        ]
        goal = _ssl12_qualified(T, :user, LK.mk_expr(T, args))
        n = 0
        for a in LK.query_answers(ld, goal)
            n += 1
            line = LK.child(LK.child(a, 3), 4)
            push!(
                lines,
                name * " " *
                (LK.kind(line) === LK.SYM ? LK.sym_text(line) : "NOATOM $line")
            )
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

@testset "S13SSL12: library(ssl) through a program == swipl's answers (the .out)" begin
    want = readlines(_SSL12_OUT)
    # non-vacuity: every row answered; the handshakes, close_notify and the refusals among them
    @test length(want) == _SSL12_NROWS
    @test count(contains("got(ping,end_of_file)"), want) == 16
    @test count(contains("certificate verify failed"), want) == 4
    mktempdir() do dir
        got = _ssl12_kernel(_SSL12, _ssl12_files(dir))
        # the text of an alert is libcrypto's own: swipl 10.1.20 on this program answers the .out's with OpenSSL 3.0.13 and
        # `newer` with 3.5.10 (Julia's own library, which a process that has it loaded gets for the name libssl.so.3)
        newer = replace(
            want[16], "sslv3 alert bad certificate" => "ssl/tls alert bad certificate"
        )
        @test newer != want[16]
        minor = Int(ccall((:OPENSSL_version_minor, "libcrypto.so.3"), Cuint, ()))
        if minor >= 5 || (minor > 0 && get(got, 16, "") == newer)    # between the two versions asked: either
            want[16] = newer
        end
        for i in 1:max(length(got), length(want))
            g = get(got, i, "(none)")
            w = get(want, i, "(none)")
            g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
        end
        @test got == want
    end
end

@testset "S13SSL12: ssl_options of upstream's test_ssl.pl over etc/ made at test time" begin
    mktempdir() do dir
        # test_ssl.pl finds etc/ beside its own source file: it is loaded from the copy
        copy = joinpath(dir, "test_ssl.pl")
        cp(_SSL12_UPSTREAM, copy)
        _ssl12_etc(dir)
        # the unit copy_context reads this list relative to the working directory, as ctest runs the file
        certs = joinpath(dir, "tests", "test_certs")
        mkpath(certs)
        mktempdir() do made
            cp(joinpath(_ssl12_files(made), "ca.crl"), joinpath(certs, "rootCA-crl.pem"))
        end
        ld = _ssl12_load(_SSL12, copy)
        goal = LK.mk_expr(
            _SSL12, _SSL12[lk_sym(_SSL12, :run_tests), lk_sym(_SSL12, :ssl_options)]
        )
        answers = cd(dir) do
            collect(LK.query_answers(ld, _ssl12_qualified(_SSL12, :test_ssl, goal)))
        end
        @test length(answers) == 1
    end
end
