# ORIGINAL: no swipl-devel counterpart for the file as a whole. Makes, at test time and in a temporary directory, every key
# and certificate packages/ssl/test_ssl.pl reads: none is committed (docs/divergence_audit.md). `tests/test_certs` is made
# by the rules of packages/ssl/mkcerts.pl.in (ported below), `etc/` by the steps of upstream's etc/README.
# UPSTREAM-PARTS: swipl-devel packages/ssl/mkcerts.pl.in @ 56a624510a2d
# COPYRIGHT: Copyright (c)  2018, VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam

"""
The path of the openssl `program`. Throws, naming it, when it is not installed: the caller then fails, it never passes
without keys.
"""
function _ssl_program(program::String)::String
    path = Sys.which(program)
    path === nothing && error("ssl_test_keys: the program `$program` is not installed")
    return path
end

"""
Make `ec.key` (prime256v1, traditional form), `ed25519.key` and `ed25519.pub` in `dir` with the openssl `program`.
"""
function ssl_test_keys(dir::String; program::String="openssl")::Nothing
    path = _ssl_program(program)
    ec, der = joinpath(dir, "ec.key"), joinpath(dir, "ec.der")
    # test(load_key) wants 64 hex digits, and BN_bn2hex drops a leading zero byte: make another key then
    full = false
    for _ in 1:64
        run(`$path ecparam -name prime256v1 -genkey -noout -out $ec`)
        run(pipeline(`$path ec -in $ec -outform DER -out $der`; stderr=devnull))
        bytes = read(der)
        # SEQUENCE, length, INTEGER 1, OCTET STRING of 32 bytes: the scalar starts at byte 8
        bytes[6] == 0x04 && bytes[7] == 0x20 ||
            error("ssl_test_keys: unexpected EC key form")
        full = bytes[8] != 0x00
        full && break
    end
    full || error("ssl_test_keys: no EC key with a 32 byte scalar")
    rm(der)
    ed = joinpath(dir, "ed25519.key")
    run(`$path genpkey -algorithm ed25519 -out $ed`)
    run(`$path pkey -in $ed -pubout -out $(joinpath(dir, "ed25519.pub"))`)
    return nothing
end

"The openssl program and the directory it runs in (mkcerts.pl's working directory, also its HOME)."
struct SslMake
    path::String
    wd::String
end

# PORT: mkcerts.pl.in openssl as _ssl_openssl
function _ssl_openssl(m::SslMake, args::Vector{String})::Nothing
    err = IOBuffer()
    cmd = addenv(Cmd(`$(m.path) $args`; dir=m.wd), "HOME" => m.wd)
    proc = run(pipeline(ignorestatus(cmd); stdin=devnull, stdout=devnull, stderr=err))
    success(proc) ||
        error("openssl failed with status $(proc.exitcode)\n$(String(take!(err)))")
    return nothing
end

# PORT: mkcerts.pl.in create_file as _ssl_create_file
function _ssl_create_file(
    m::SslMake, file::String, content::Union{String, Vector{UInt8}}
)::Nothing
    write(joinpath(m.wd, file), content)
    return nothing
end

# PORT: mkcerts.pl.in cat_files as _ssl_cat_files
function _ssl_cat_files(m::SslMake, files::Vector{String}, output::String)::Nothing
    _ssl_create_file(m, output, reduce(vcat, [read(joinpath(m.wd, f)) for f in files]))
    return nothing
end

# PORT: mkcerts.pl.in make_ca as _ssl_make_ca
function _ssl_make_ca(
    m::SslMake, dir::String, config::String, options1::Vector{String},
    options2::Vector{String}
)::Nothing
    for sub in ("certs", "crl", "newcerts", "private")
        mkpath(joinpath(m.wd, dir, sub))
    end
    touch(joinpath(m.wd, dir, "index.txt"))
    _ssl_create_file(m, "$dir/crlnumber", "01\n")
    _ssl_create_file(m, "$dir/serial", "1000\n")
    _ssl_openssl(
        m,
        ["req", "-new", "-config", config, options1...,     # HACK
            "-keyout", "$dir/private/cakey.pem", "-out", "$dir/careq.pem"]
    )
    _ssl_openssl(
        m,
        ["ca", "-config", config, "-notext", "-create_serial", options2...,
            "-batch", "-key", "apenoot", "-extensions", "v3_ca",
            "-out", "$dir/cacert.pem", "-infiles", "$dir/careq.pem"]
    )
    return nothing
end

# PORT: mkcerts.pl.in make_csr as _ssl_make_csr
function _ssl_make_csr(m::SslMake, testdir::String, i::Int, config::String)::Nothing
    _ssl_openssl(
        m,
        ["req", "-new", "-config", config, "-out", "$i.csr",
            "-nodes", "-keyout", "$testdir/$i-key.pem"]
    )
    return nothing
end

# PORT: mkcerts.pl.in sign_csr as _ssl_sign_csr
function _ssl_sign_csr(m::SslMake, testdir::String, i::Int, config::String)::Nothing
    _ssl_openssl(
        m,
        ["ca", "-config", config, "-batch", "-notext", "-key", "apenoot",
            "-policy", "policy_anything", "-out", "$testdir/$i-cert.pem", "-infiles",
            "$i.csr"]
    )
    return nothing
end

# PORT: mkcerts.pl.in simple_signed_certs as _ssl_simple_signed_certs
# Certificates 1-17 are all signed by the CA, except 14
function _ssl_simple_signed_certs(m::SslMake, srcdir::String, testdir::String)::Nothing
    for i in 1:17
        i == 14 && continue
        _ssl_make_csr(m, testdir, i, "$srcdir/$i.cnf")
        _ssl_sign_csr(m, testdir, i, "$srcdir/$i.cnf")
    end
    return nothing
end

# PORT: mkcerts.pl.in make_14 as _ssl_make_14
# 14 is to be signed by a completely different CA.
function _ssl_make_14(m::SslMake, srcdir::String, testdir::String)::Nothing
    _ssl_make_ca(m, "$testdir/14_CA", "$srcdir/14.cnf", ["-nodes"], ["-selfsign"])
    _ssl_make_csr(m, testdir, 14, "$srcdir/14_tail.cnf")
    _ssl_sign_csr(m, testdir, 14, "$srcdir/14_tail.cnf")
    return nothing
end

# PORT: mkcerts.pl.in modify_11 as _ssl_modify_11
# Put embedded NULs in certificate 11: `openssl req` cannot do that.
function _ssl_modify_11(m::SslMake, srcdir::String, testdir::String)::Nothing
    _ssl_openssl(m, ["req", "-in", "11.csr", "-out", "11.der", "-outform", "DER"])
    codes = read(joinpath(m.wd, "11.der"))
    at = findfirst(UInt8[0x4E, 0x55, 0x4C, 0x4C], codes)
    at === nothing && error("ssl_test_keys: no NULL in the request of certificate 11")
    codes[at] .= 0x00
    _ssl_create_file(m, "11-modified.der", codes)
    # the signature must follow: get what is hashed, sign it with our key
    _ssl_openssl(
        m,
        ["asn1parse", "-in", "11-modified.der", "-inform", "der",
            "-strparse", "4", "-out", "11-hashdata.der"]
    )
    _ssl_openssl(
        m,
        ["dgst", "-sha256", "-sign", "$testdir/11-key.pem",
            "-out", "11-signature.der", "11-hashdata.der"]
    )
    der11 = _ssl_read_but_n_bytes_from_file(m, "11-modified.der", 256)
    sig11 = read(joinpath(m.wd, "11-signature.der"))
    _ssl_create_file(m, "11.der", vcat(der11, sig11))
    _ssl_openssl(
        m, ["req", "-outform", "PEM", "-inform", "DER", "-in", "11.der", "-out", "11.csr"]
    )
    _ssl_openssl(
        m,
        ["ca", "-config", "$srcdir/11.cnf", "-batch", "-key", "apenoot",
            "-policy", "policy_anything", "-out", "$testdir/11-cert.pem", "-infiles",
            "11.csr"]
    )
    return nothing
end

# PORT: mkcerts.pl.in read_but_n_bytes_from_file as _ssl_read_but_n_bytes_from_file
function _ssl_read_but_n_bytes_from_file(
    m::SslMake, file::String, count::Int
)::Vector{UInt8}
    bytes = read(joinpath(m.wd, file))
    return bytes[1:(length(bytes) - count)]
end

# PORT: mkcerts.pl.in modify_15 as _ssl_modify_15
# Change 5 characters near the end of certificate 15 to AAAAA, keeping the last 3 of its base64 text. The file must end in
# the closing delimiter line, which is found as the last line.
function _ssl_modify_15(m::SslMake, testdir::String)::Nothing
    file = "$testdir/15-cert.pem"
    bytes = read(joinpath(m.wd, file))
    n = length(bytes)
    tail =
        n > 1 && bytes[n] == UInt8('\n') ? findprev(==(UInt8('\n')), bytes, n - 1) : nothing
    (tail !== nothing && tail > 8) ||
        error("ssl_test_keys: unexpected form of certificate 15")
    bytes[(tail - 8):(tail - 4)] .= UInt8('A')
    _ssl_create_file(m, file, bytes)
    return nothing
end

# PORT: mkcerts.pl.in own_ca as _ssl_own_ca
function _ssl_own_ca(m::SslMake, srcdir::String, testdir::String, i::Int)::Nothing
    _ssl_make_ca(m, "$testdir/$(i)_CA", "$srcdir/$i.cnf", ["-nodes"], String[])
    # the CSR: these tests are about the intermediate CA, not the certificate at the end of the chain
    tail = "$srcdir/$(i)_tail.cnf"
    _ssl_openssl(
        m,
        ["req", "-new", "-config", tail, "-out", "$i.csr",
            "-nodes", "-keyout", "$testdir/$i-key.pem"]
    )
    # our own config: copy_extensions keeps the SubjectAltNames
    _ssl_openssl(
        m,
        ["ca", "-config", tail, "-notext", "-batch", "-key", "apenoot",
            "-policy", "policy_anything", "-out", "$testdir/$i-tail-cert.pem", "-infiles",
            "$i.csr"]
    )
    # the CA and the server certificate in one file
    _ssl_cat_files(
        m,
        ["$testdir/$i-tail-cert.pem", "$testdir/$(i)_CA/cacert.pem"],
        "$testdir/$i-cert.pem"
    )
    return nothing
end

# PORT: mkcerts.pl.in intermediary_cert as _ssl_intermediary_cert
# upstream's clause body is the one of own_ca/3
function _ssl_intermediary_cert(
    m::SslMake, srcdir::String, testdir::String, i::Int
)::Nothing
    _ssl_own_ca(m, srcdir, testdir, i)
    return nothing
end

# PORT: mkcerts.pl.in crl_cert as _ssl_crl_cert
function _ssl_crl_cert(m::SslMake, srcdir::String, testdir::String, i::Int)::Nothing
    _ssl_openssl(
        m,
        ["req", "-new", "-config", "$srcdir/$i.cnf", "-out", "$i.csr",
            "-nodes", "-keyout", "$testdir/$i-key.pem"]
    )
    _ssl_openssl(
        m,
        ["ca", "-config", "$srcdir/$i.cnf", "-batch", "-notext", "-key", "apenoot",
            "-policy", "policy_anything", "-out", "$testdir/$i-cert.pem", "-infiles",
            "$i.csr"]
    )
    return nothing
end

# PORT: mkcerts.pl.in clean_old as _ssl_clean_old
function _ssl_clean_old(m::SslMake, dir::String)::Nothing
    for (root, _, files) in walkdir(joinpath(m.wd, dir)), f in files
        endswith(f, ".old") && rm(joinpath(root, f))
    end
    return nothing
end

# PORT: mkcerts.pl.in make_ssl_test_data as _ssl_make_ssl_test_data
# Not ported: main/1's options and set_cnf/0 (the OPENSSL_CONF of a conda build on Windows).
function _ssl_make_ssl_test_data(m::SslMake, srcdir::String, testdir::String)::Nothing
    rm(joinpath(m.wd, testdir); recursive=true, force=true)          # clean_output/1
    _ssl_make_ca(m, "$testdir/rootCA", "$srcdir/rootCA.cnf", String[], ["-selfsign"])
    _ssl_simple_signed_certs(m, srcdir, testdir)
    _ssl_make_14(m, srcdir, testdir)
    _ssl_modify_11(m, srcdir, testdir)
    _ssl_modify_15(m, testdir)

    for i in 18:22
        _ssl_intermediary_cert(m, srcdir, testdir, i)
    end
    for i in 23:24
        _ssl_crl_cert(m, srcdir, testdir, i)
    end

    # Certificate 23 has a CRL but has not been revoked; certificate 24 has a CRL and HAS been revoked
    _ssl_openssl(
        m,
        ["ca", "-config", "$srcdir/24.cnf", "-revoke", "$testdir/24-cert.pem",
            "-batch", "-notext", "-key", "apenoot"]
    )

    # Certificates 25-27 need their own CA
    for i in 25:27
        _ssl_own_ca(m, srcdir, testdir, i)
    end

    # Revoke the 27 CA certificate from the root
    _ssl_openssl(
        m,
        ["ca", "-config", "$srcdir/27.cnf", "-revoke", "$testdir/27_CA/cacert.pem",
            "-batch", "-notext", "-key", "apenoot"]
    )
    # Revoke the 26 tail certificate from the 26 CA
    _ssl_openssl(
        m,
        ["ca", "-config", "$srcdir/26_tail.cnf", "-revoke", "$testdir/26-tail-cert.pem",
            "-batch", "-notext", "-key", "apenoot"]
    )
    # Generate the root CRL
    _ssl_openssl(
        m, ["ca", "-config", "$srcdir/23.cnf", "-gencrl", "-out", "$testdir/rootCA-crl.pem"]
    )
    # Generate the 25-27 CA CRLS
    for i in 25:27
        _ssl_openssl(
            m,
            [
                "ca",
                "-config",
                "$srcdir/$(i)_tail.cnf",
                "-gencrl",
                "-out",
                "$testdir/$i-crl.pem"
            ]
        )
    end

    # Finally, the certificates of all the pre-existing tests: the server, then the client
    for who in ("server", "client")
        _ssl_openssl(
            m,
            ["req", "-new", "-config", "$srcdir/$who.cnf", "-out", "$who.csr",
                "-nodes", "-keyout", "$testdir/$who-key.pem"]
        )
        _ssl_openssl(
            m,
            ["ca", "-config", "$srcdir/$who.cnf", "-batch", "-notext", "-key", "apenoot",
                "-policy", "policy_anything", "-out", "$testdir/$who-cert.pem", "-infiles",
                "$who.csr"]
        )
    end
    return nothing
end

"""
Make `etc/server` and `etc/client` under `work`: what test(ssl_options) reads. As upstream's etc/README: a CA, and a
server and a client key, each encrypted (passwords of test_ssl.pl), signed by it.
"""
function _ssl_test_etc(path::String, work::String)::Nothing
    ca = SslMake(path, mkpath(joinpath(work, "etc", "demoCA")))
    subject(unit) = "/C=NL/ST=Noord-Holland/O=Diff Automatisering/OU=$unit/CN=J. van der Steen"
    _ssl_openssl(
        ca,
        ["req", "-x509", "-newkey", "rsa:2048", "-passout", "pass:apenoot",
            "-keyout", "cakey.pem", "-out", "cacert.pem", "-days", "30", "-subj",
            subject("Support group")]
    )
    for (who, unit, password, serial) in
        (("server", "Server", "apenoot1", "1"), ("client", "Client", "apenoot2", "2"))
        dir = mkpath(joinpath(work, "etc", who))
        key, csr = joinpath(dir, "$who-key.pem"), joinpath(dir, "$who.csr")
        _ssl_openssl(
            ca,
            ["genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048",
                "-aes-256-cbc", "-pass", "pass:$password", "-out", key]
        )
        _ssl_openssl(
            ca,
            ["req", "-new", "-key", key, "-passin", "pass:$password",
                "-subj", subject(unit), "-out", csr]
        )
        _ssl_openssl(
            ca,
            ["x509", "-req", "-in", csr, "-CA", "cacert.pem", "-CAkey", "cakey.pem",
                "-passin", "pass:apenoot", "-set_serial", serial, "-days", "30",
                "-out", joinpath(dir, "$who-cert.pem")]
        )
    end
    return nothing
end

"""
Lay out in `work` what packages/ssl/test_ssl.pl reads in upstream's build: a copy of the test file and of the https.pl
it loads, `etc/`, and `tests/test_certs` made from the configuration files in `ssl_dir`/tests.
"""
function ssl_test_certificates(
    work::String, ssl_dir::String; program::String="openssl"
)::Nothing
    path = _ssl_program(program)
    for f in ("test_ssl.pl", "https.pl")
        cp(joinpath(ssl_dir, f), joinpath(work, f))
    end
    _ssl_test_etc(path, work)
    m = SslMake(path, mkpath(joinpath(work, "tests")))
    _ssl_make_ssl_test_data(m, joinpath(ssl_dir, "tests"), "test_certs")
    _ssl_clean_old(m, "test_certs")
    return nothing
end
