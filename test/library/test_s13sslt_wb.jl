# ORIGINAL: white-box tests of packages/ssl/ssl4pl.jl (packages/ssl/ssl4pl.c), below the registered predicates:
# each function is called on term references.
#
# Where the expected values come from. No certificate, CRL or key file is kept in the tree (D-1633 item 5): the openssl
# program makes them in a mktempdir() at test time. The certificate, public key and CRL rows are test_s13sslt_swipl.out
# (swipl 10.1.20 with its ssl4pl.so, from test_s13sslt_swipl.pl) for the order of the rows and for the rows that do not
# depend on the certificate (errors, yes rows, the enumeration, the signature algorithm's name); every row that does
# depend on it is replaced by the value the openssl program prints for the files just made, in swipl's form. The
# private key rows: the values are openssl's, the forms and the two errors swipl's. The file fails where openssl is not
# on PATH. NOT RUN when written (edit-only, S13SSLT, S13SSLK, S13SSL12).

using Test, LogicKernel, Base64
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SSLT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SSLT_OUT = joinpath(@__DIR__, "test_s13sslt_swipl.out")
const _SSLT_NROWS = 32

function _sslt_find_openssl()
    exe = Sys.which("openssl")
    exe === nothing &&
        error("test_s13sslt_wb.jl needs the program `openssl`, which is not on PATH")
    return exe
end
const _SSLT_OPENSSL = _sslt_find_openssl()

"What `openssl args` writes on stdout."
function _sslt_openssl(args::String...)
    out, err = IOBuffer(), IOBuffer()
    cmd = ignorestatus(Cmd(String[_SSLT_OPENSSL, args...]))
    p = run(pipeline(cmd; stdout=out, stderr=err))
    success(p) || error("openssl ", args[1], " failed: ", String(take!(err)))
    return String(take!(out))
end

"The number openssl prints below `label:`, in the digits `BN_bn2hex` writes."
function _sslt_number(text::String, label::String)
    m = match(Regex("^" * label * ":\\n((?:[ \\t]+[0-9a-f:]+\\n)+)", "m"), text)
    m === nothing && error("openssl printed no " * label)
    hex = replace(String(m[1]), r"[\s:]" => "")
    return uppercase(replace(hex, r"^(00)+" => ""))
end

"The public exponent of openssl's text, as `BN_bn2hex` writes it."
function _sslt_exponent(text::String)
    m = match(r"publicExponent: \d+ \(0x([0-9a-f]+)\)", text)
    m === nothing && error("openssl printed no publicExponent")
    hex = uppercase(String(m[1]))
    return isodd(length(hex)) ? "0" * hex : hex
end

function _sslt_engine(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    return gd, ld
end

"A term reference holding the term `text` reads as."
function _sslt_term(ld, text::String)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits(text))
    return t
end

"`writeq` of the term in `t`, variables as `_`."
function _sslt_text(ld, t)
    chars = LK.PL_get_chars(ld, t, UInt32(LK.CVT_WRITEQ))
    s = String(copy(chars))
    s = replace(s, r"_G?[0-9]+" => "_")
    return replace(s, r"<stream>\(0x[0-9a-f]+\)" => "<stream>")
end

"The formal of the pending exception, which is cleared; `nothing` where none is pending."
function _sslt_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, ex, formal)
    s = _sslt_text(ld, formal)
    LK.PL_clear_exception(ld)
    return s
end

const _SSLT_CNF = """
[req]
distinguished_name=dn
[dn]
[v3_ca]
basicConstraints=critical,CA:TRUE
subjectKeyIdentifier=hash
[leaf]
basicConstraints=CA:FALSE
subjectAltName=DNS:s13sslt.example,DNS:alt.s13sslt.example
crlDistributionPoints=URI:http://crl.s13sslt.example/ca.crl
[ca]
default_ca=s13sslt_ca
[s13sslt_ca]
database=index.txt
default_md=sha256
default_crl_days=1
"""

"A CA, a certificate it signed, that certificate's public key and the CA's empty CRL, made in `dir`."
function _sslt_make_pem(dir::String)
    f(name) = joinpath(dir, name)
    cnf, index = f("ca.cnf"), f("index.txt")
    write(cnf, replace(_SSLT_CNF, "database=index.txt" => "database=" * index))
    write(index, "")
    _sslt_openssl(
        "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2",
        "-subj", "/C=NL/O=s13sslt/CN=s13sslt CA", "-config", cnf, "-extensions", "v3_ca",
        "-keyout", f("ca.key"), "-out", f("ca.crt")
    )
    _sslt_openssl(
        "req", "-new", "-newkey", "rsa:2048", "-nodes", "-subj", "/CN=s13sslt.example",
        "-config", cnf, "-keyout", f("leaf.key"), "-out", f("leaf.csr")
    )
    # one day: notAfter is a UTCTime
    _sslt_openssl(
        "x509", "-req", "-in", f("leaf.csr"), "-CA", f("ca.crt"), "-CAkey", f("ca.key"),
        "-set_serial", "0x1234", "-days", "1", "-sha256", "-extfile", cnf,
        "-extensions", "leaf", "-out", f("leaf.crt")
    )
    write(f("leaf.pub"), _sslt_openssl("x509", "-in", f("leaf.crt"), "-noout", "-pubkey"))
    _sslt_openssl(
        "ca", "-config", cnf, "-gencrl", "-keyfile", f("ca.key"), "-cert", f("ca.crt"),
        "-out", f("ca.crl")
    )
    return (; crt=f("leaf.crt"), ca=f("ca.crt"), pub=f("leaf.pub"), crl=f("ca.crl"))
end

"The atom `s` as `writeq` writes it (the names and values used here)."
_sslt_atom(s::AbstractString) =
    occursin(r"^[a-z][A-Za-z0-9_]*$", s) ? String(s) : "'" * s * "'"

"The name list of the lines openssl prints with `-nameopt sep_multiline,sname`."
function _sslt_name(text::String, label::String)
    m = match(Regex("^" * label * "=[ \\t]*\\n((?:    .*\\n)+)", "m"), text)
    m === nothing && error("openssl printed no " * label)
    parts = map(split(chomp(String(m[1])), '\n')) do line
        k, v = split(strip(line), '='; limit=2)
        _sslt_atom(k) * "=" * _sslt_atom(v)
    end
    return "[" * join(parts, ",") * "]"
end

"The seconds since 1970 of the date openssl prints at `label=` with `-dateopt iso_8601`."
function _sslt_epoch(text::String, label::String)
    m = match(Regex(label * "=(\\d+)-(\\d+)-(\\d+) (\\d+):(\\d+):(\\d+)Z"), text)
    m === nothing && error("openssl printed no " * label)
    y, mon, d, h, mi, sec = parse.(Int, m.captures)
    # days since 1970-01-01 of a Gregorian date, the year counted from March
    y -= mon <= 2
    doy = div(153 * mod(mon - 3, 12) + 2, 5) + d - 1
    days = 365y + fld(y, 4) - fld(y, 100) + fld(y, 400) + doy - 719468
    return 86400days + 3600h + 60mi + sec
end

"The upper case hex of the block openssl prints below `Signature Value:`."
function _sslt_signature(text::String)
    m = match(r"Signature Value:\n((?:[ \t]+[0-9a-f:]+\n?)+)", text)
    m === nothing && error("openssl printed no signature")
    return uppercase(replace(String(m[1]), r"[\s:]" => ""))
end

"The upper case hex of the SHA-256 openssl computes of the file `path`."
function _sslt_sha256(path::String)
    return uppercase(String(first(split(_sslt_openssl("dgst", "-sha256", "-r", path)))))
end

"The values of the rows that depend on the certificates of `pem`, as openssl prints them."
function _sslt_openssl_rows(pem, dir::String)
    x509(args::String...) = _sslt_openssl("x509", "-in", pem.crt, "-noout", args...)
    crl(args::String...) = _sslt_openssl("crl", "-in", pem.crl, "-noout", args...)
    names = "sep_multiline,sname"
    text = x509("-text")
    dates = x509("-startdate", "-enddate", "-dateopt", "iso_8601")
    ext = x509("-ext", "subjectAltName,crlDistributionPoints")
    serial = chopprefix(strip(x509("-serial")), "serial=")
    version = match(r"Version: \d+ \(0x([0-9a-f]+)\)", text)
    version === nothing && error("openssl printed no version")
    sans = String[_sslt_atom(m[1]) for m in eachmatch(r"DNS:([^,\s]+)", ext)]
    crls = String[_sslt_atom(m[1]) for m in eachmatch(r"URI:(\S+)", ext)]
    @test length(sans) == 2 && length(crls) == 1
    @test occursin("Signature Algorithm: sha256WithRSAEncryption", text)

    rsa = _sslt_openssl("rsa", "-pubin", "-in", pem.pub, "-noout", "-text")
    e = match(r"Exponent: \d+ \(0x([0-9a-f]+)\)", rsa)
    e === nothing && error("openssl printed no exponent")
    exponent = isodd(length(e[1])) ? "0" * e[1] : String(e[1])
    modulus = _sslt_number(rsa, "Modulus")
    key =
        "public_key(rsa(" *
        join(
            ["\"" * modulus * "\"", "\"" * uppercase(exponent) * "\"", fill("-", 6)...], ","
        ) *
        "))"

    tbs, der = joinpath(dir, "tbs.der"), joinpath(dir, "crl.der")
    crt_der = joinpath(dir, "crt.der")
    _sslt_openssl("asn1parse", "-in", pem.crt, "-strparse", "4", "-noout", "-out", tbs)
    _sslt_openssl("x509", "-in", pem.crt, "-outform", "DER", "-out", crt_der)
    _sslt_openssl("crl", "-in", pem.crl, "-outform", "DER", "-out", der)

    crl_text =
        "[issuer_name(" * _sslt_name(crl("-issuer", "-nameopt", names), "issuer") *
        "),signature(\"" * _sslt_signature(crl("-text")) *
        "\"),hash(\"" * _sslt_sha256(der) *
        "\"),next_update(" *
        string(_sslt_epoch(crl("-nextupdate", "-dateopt", "iso_8601"), "nextUpdate")) *
        "),revocations([])]"

    return Dict{String, String}(
        "subject" => _sslt_name(x509("-subject", "-nameopt", names), "subject"),
        "issuer" => _sslt_name(x509("-issuer", "-nameopt", names), "issuer"),
        "not_before" => string(_sslt_epoch(dates, "notBefore")),
        "not_after" => string(_sslt_epoch(dates, "notAfter")),
        "version" => string(parse(Int, version[1]; base=16)),
        "serial" => "'" * serial * "'",
        "public_key" => key,
        "crls" => "[" * join(crls, ",") * "]",
        "sans" => "[" * join(sans, ",") * "]",
        "signature" => "\"" * _sslt_signature(text) * "\"",
        "hash" => "\"" * _sslt_sha256(crt_der) * "\"",
        "to_be_signed" => "\"" * uppercase(bytes2hex(read(tbs))) * "\"",
        "crl" => crl_text
    )
end

"The line of a row: `ok()` answers the text of the solution, or `nothing` on failure."
function _sslt_line(ld, name::String, ok)
    value = ok()
    formal = _sslt_formal(ld)
    formal === nothing || return name * " ex(" * formal * ")"
    return name * " [" * (value === nothing ? "" : value) * "]"
end

_sslt_stream(f, ld, path::String, how::String) = begin
    s = first(LK.Sopen_file(path, how))
    @test s !== nothing
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, t, s)
    r = f(t)
    LK.Sclose(s)
    r
end

"`load(+Stream, -X)` of the file: the term reference of `X`, or `nothing`."
function _sslt_load(ld, load, path::String)
    return _sslt_stream(ld, path, "rb") do st
        out = LK.PL_new_term_ref(ld)
        load(ld, st, out) == LK.FTRUE ? out : nothing
    end
end

_sslt_cert(ld, path::String) = _sslt_load(ld, LK.pl_load_certificate, path)

_sslt_handle(::Type{T}, ctl::Int, index::Int) where {T} =
    LK.foreign_context{T}(ctl, UInt(index), nothing)

"The value of `Name(Value)` in `t`."
function _sslt_value(ld, t)
    a = LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, t, a)
    return _sslt_text(ld, a)
end

"`certificate_field(Cert, Field)`: the text `get` makes of the answer, or `nothing`."
function _sslt_field(::Type{T}, ld, cert, field, get) where {T}
    r = LK.pl_certificate_field(ld, cert, field, _sslt_handle(T, LK.FRG_FIRST_CALL, 0))
    return r == LK.FFALSE ? nothing : get(field)
end

"Every solution of `certificate_field(Cert, F)`: the names of the fields."
function _sslt_enum(::Type{T}, ld, cert) where {T}
    names = String[]
    ctl, index = LK.FRG_FIRST_CALL, 0
    while true
        field = LK.PL_new_term_ref(ld)
        r = LK.pl_certificate_field(ld, cert, field, _sslt_handle(T, ctl, index))
        r == LK.FFALSE && break
        na = LK.PL_get_name_arity(ld, field)
        # not PL_atom_chars(), whose bytes end in a NUL
        len, chars = LK.PL_atom_nchars(ld, na[1])
        push!(names, String(chars[1:len]))
        r == LK.FTRUE && break
        ctl, index = LK.FRG_REDO, Int(r >> LK.FRG_REDO_BITS)
    end
    return names
end

"The kernel's rows, in the order of test_s13sslt_swipl.pl."
function _sslt_kernel(::Type{T}, pem) where {T}
    _, ld = _sslt_engine(T)
    lines = String[]
    row(name, ok) = push!(lines, _sslt_line(ld, name, ok))
    yes(r) = r == LK.FTRUE ? "yes" : nothing
    leaf = _sslt_cert(ld, pem.crt)
    ca = _sslt_cert(ld, pem.ca)
    leaf2 = _sslt_cert(ld, pem.crt)
    value(f) = _sslt_value(ld, f)
    field(cert, text) = () -> _sslt_field(T, ld, cert, _sslt_term(ld, text), value)
    for n in LK.certificate_fields
        row(n, field(leaf, n * "(_)"))
    end
    row("ca_sans", field(ca, "sans(_)"))
    row("ca_crls", field(ca, "crls(_)"))
    push!(lines, "enum [" * join(_sslt_enum(T, ld, leaf), ",") * "]")
    row("no_field", field(leaf, "colour(_)"))
    row("bad_field", field(leaf, "subject"))
    row("bad_arity", field(leaf, "f(_,_)"))
    row("not_cert", field(_sslt_term(ld, "foo"), "serial(_)"))
    row("issued", () -> yes(LK.pl_verify_certificate_issuer(ld, leaf, ca)))
    row("not_issued", () -> yes(LK.pl_verify_certificate_issuer(ld, ca, leaf)))
    row(
        "issued_not_cert",
        () -> yes(LK.pl_verify_certificate_issuer(ld, leaf, _sslt_term(ld, "1")))
    )
    row("same", () -> yes(LK.pl_same_certificate(ld, leaf, leaf2)))
    row("not_same", () -> yes(LK.pl_same_certificate(ld, leaf, ca)))
    row("same_not_cert", () -> yes(LK.pl_same_certificate(ld, _sslt_term(ld, "a"), ca)))
    text_of(t) = t === nothing ? nothing : _sslt_text(ld, t)
    row("public_key", () -> text_of(_sslt_load(ld, LK.pl_load_public_key, pem.pub)))
    row("public_bad", () -> text_of(_sslt_load(ld, LK.pl_load_public_key, pem.crt)))
    row("crl", () -> text_of(_sslt_load(ld, LK.pl_load_crl, pem.crl)))
    row("crl_bad", () -> text_of(_sslt_load(ld, LK.pl_load_crl, pem.crt)))
    row(
        "written",
        () -> mktempdir() do dir
            path = joinpath(dir, "out.pem")
            ok = _sslt_stream(ld, path, "w") do st
                LK.pl_write_certificate(ld, st, leaf, _sslt_term(ld, "[]"))
            end
            ok == LK.FTRUE || return nothing
            read(path) == read(pem.crt) ? "equal" : "differs"
        end
    )
    row(
        "write_not_cert",
        () -> yes(
            LK.pl_write_certificate(
                ld, _sslt_term(ld, "user_output"), _sslt_term(ld, "foo"),
                _sslt_term(ld, "[]")
            )
        )
    )
    return lines
end

"Print the lines that differ, then require the two equal."
function _sslt_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "ssl4pl certificates, keys and CRL against swipl" begin
    want = [
        replace(l, r"_G?[0-9]+" => "_", r"<stream>\(0x[0-9a-f]+\)" => "<stream>") for
        l in readlines(_SSLT_OUT)
    ]
    # non-vacuity: every row answered, successes and errors among them
    @test length(want) == _SSLT_NROWS
    @test count(contains(" ex("), want) >= 8
    mktempdir() do dir
        pem = _sslt_make_pem(dir)
        values = _sslt_openssl_rows(pem, dir)
        replaced = Set{String}()
        for (i, line) in enumerate(want)
            name = String(first(split(line, ' ')))
            haskey(values, name) || continue
            want[i] = name * " [" * values[name] * "]"
            push!(replaced, name)                               # `public_key` names two rows: the certificate's and the file's
        end
        @test replaced == Set(keys(values))
        _sslt_same(_sslt_kernel(_SSLT, pem), want)
    end
end

"A key, its certificate and public key, and the key encrypted with `pw`, made in `dir`."
function _sslt_make(dir::String, pw::String)
    key, pem = joinpath(dir, "made.key"), joinpath(dir, "made.pem")
    _sslt_openssl(
        "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-set_serial",
        "0x5353", "-subj", "/O=s13sslt/CN=made.s13sslt.example", "-keyout", key,
        "-out", pem
    )
    enc, pub = joinpath(dir, "made_enc.key"), joinpath(dir, "made.pub")
    _sslt_openssl("pkey", "-in", key, "-aes256", "-passout", "pass:" * pw, "-out", enc)
    _sslt_openssl("pkey", "-in", key, "-pubout", "-out", pub)
    return (; key, pem, enc, pub)
end

# The values are openssl's; the forms of the answers, and the two errors, are those of swipl 10.1.20.
@testset "ssl4pl private keys, made by openssl at test time" begin
    mktempdir() do dir
        made = _sslt_make(dir, "s13pw")
        text = _sslt_openssl("rsa", "-in", made.key, "-noout", "-text")
        q(label) = "\"" * _sslt_number(text, label) * "\""
        n, e = q("modulus"), "\"" * _sslt_exponent(text) * "\""
        labels = (
            "privateExponent", "prime1", "prime2", "exponent1", "exponent2", "coefficient"
        )
        private = "private_key(rsa(" * join([n, e, map(q, labels)...], ",") * "))"
        public = "public_key(rsa(" * join([n, e, fill("-", 6)...], ",") * "))"
        serial = chopprefix(
            strip(_sslt_openssl("x509", "-in", made.pem, "-noout", "-serial")), "serial="
        )
        @test length(n) > 500 && serial == "5353"

        _, ld = _sslt_engine(_SSLT)
        load(file, pw) =
            () -> begin
                t = _sslt_load(
                    ld,
                    (l, st, out) ->
                        LK.pl_load_private_key(l, st, _sslt_term(l, pw), out),
                    file
                )
                t === nothing ? nothing : _sslt_text(ld, t)
            end
        # compared as Booleans: a failure does not print the key
        for (name, file, pw) in
            (("private_key", made.key, "''"), ("private_enc", made.enc, "s13pw"))
            equal = _sslt_line(ld, name, load(file, pw)) == name * " [" * private * "]"
            @test equal
        end
        @test _sslt_line(ld, "private_badpw", load(made.enc, "wrong")) ==
            "private_badpw ex(permission_error(read,key,<stream>))"
        @test _sslt_line(ld, "private_badpwtype", load(made.key, "f(x)")) ==
            "private_badpwtype ex(type_error(string,f(x)))"

        key = _sslt_load(ld, LK.pl_load_public_key, made.pub)
        @test key !== nothing && _sslt_text(ld, key) == public
        cert = _sslt_cert(ld, made.pem)
        @test cert !== nothing
        value(f) = _sslt_value(ld, f)
        field(text) = _sslt_field(_SSLT, ld, cert, _sslt_term(ld, text), value)
        @test field("public_key(_)") == public
        @test field("serial(_)") == "'" * serial * "'"
        @test field("subject(_)") == "['O'=s13sslt,'CN'='made.s13sslt.example']"
    end
end

# One row per `# DIVERGES:` of ssl4pl.jl that the rows above do not reach, and the functions with no predicate.

_sslt_new_ctx() = ccall(
    (:SSL_CTX_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},),
    ccall((:TLS_method, LK.libssl), Ptr{Cvoid}, ())
)

function _sslt_asn1(kind::Int, text::String)
    s = ccall((:ASN1_STRING_type_new, LK.libcrypto), Ptr{Cvoid}, (Cint,), kind)
    ccall(
        (:ASN1_STRING_set, LK.libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint), s, text,
        ncodeunits(text)
    )
    return s
end

_sslt_asn1_free(s) = ccall((:ASN1_STRING_free, LK.libcrypto), Cvoid, (Ptr{Cvoid},), s)

@testset "ssl4pl strings, cacert stack and term arguments (DIVERGES 1, 3)" begin
    @test LK.attr_set_string(nothing) === nothing
    text = UInt8['a', 'b']
    copied = LK.attr_set_string(text)
    @test copied == text && copied !== text

    s = LK.new_cacert_stack()
    @test s.references == 1 && s.cacerts != C_NULL
    @test LK.dup_cacert_stack(s) === s && s.references == 2
    LK.free_cacert_stack(s)
    @test s.references == 1 && s.cacerts != C_NULL
    LK.free_cacert_stack(s)
    @test s.references == 0 && s.cacerts == C_NULL
    @test LK.dup_cacert_stack(nothing) === nothing
    @test LK.free_cacert_stack(nothing) === nothing

    _, ld = _sslt_engine(_SSLT)
    t = _sslt_term(ld, "f(abc, \"de\", true, false, 7)")
    @test LK.get_char_arg(ld, 1, t) == codeunits("abc")
    @test LK.get_char_arg(ld, 2, t) == codeunits("de")
    @test _sslt_formal(ld) === nothing
    @test LK.get_char_arg(ld, 5, t) === nothing
    @test startswith(_sslt_formal(ld), "type_error(")
    @test LK.get_bool_arg(ld, 3, t) === true
    @test LK.get_bool_arg(ld, 4, t) === false
    @test LK.get_bool_arg(ld, 1, t) === nothing
    @test _sslt_formal(ld) == "type_error(bool,abc)"
end

@testset "ssl4pl BIGNUMs, times and names (DIVERGES 1, 4)" begin
    _, ld = _sslt_engine(_SSLT)
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_bignum(ld, t, Ptr{Cvoid}(C_NULL))
    @test _sslt_text(ld, t) == "-"
    bn = ccall((:BN_new, LK.libcrypto), Ptr{Cvoid}, ())
    ccall((:BN_set_word, LK.libcrypto), Cint, (Ptr{Cvoid}, Culong), bn, 255)
    pair = _sslt_term(ld, "f(_, _)")
    @test LK.unify_bignum_arg(ld, 2, pair, bn)
    @test _sslt_text(ld, pair) == "f(_,\"FF\")"
    @test !LK.unify_bignum_arg(ld, 3, pair, bn)
    ccall((:BN_free, LK.libcrypto), Cvoid, (Ptr{Cvoid},), bn)

    @test !LK.unify_asn1_time(ld, LK.PL_new_term_ref(ld), Ptr{Cvoid}(C_NULL))
    time = _sslt_asn1(23, "700101000010Z")                      # V_ASN1_UTCTIME
    u = LK.PL_new_term_ref(ld)
    @test LK.unify_asn1_time(ld, u, time)
    @test _sslt_text(ld, u) == "10"
    _sslt_asn1_free(time)
    short = _sslt_asn1(23, "700101Z")
    @test !LK.unify_asn1_time(ld, LK.PL_new_term_ref(ld), short)
    _sslt_asn1_free(short)

    n = LK.PL_new_term_ref(ld)
    @test LK.unify_name(ld, n, Ptr{Cvoid}(C_NULL))
    @test _sslt_text(ld, n) == "'<null>'"
end

function _sslt_stacks_and_files(pem)
    _, ld = _sslt_engine(_SSLT)
    leaf = _sslt_cert(ld, pem.crt)
    ca = _sslt_cert(ld, pem.ca)
    same(a, b) = LK.pl_same_certificate(ld, a, b) == LK.FTRUE
    @test startswith(_sslt_text(ld, leaf), "<ssl_certificate>(0x")
    two = LK.PL_new_term_ref(ld)
    tail = LK.PL_copy_term_ref(ld, two)
    head = LK.PL_new_term_ref(ld)
    for c in (leaf, ca)
        @test LK.PL_unify_list(ld, tail, head, tail) && LK.PL_unify(ld, head, c)
        head = LK.PL_new_term_ref(ld)
    end
    @test LK.PL_unify_nil(ld, tail)
    stack = LK.get_certificate_blobs(ld, two)
    @test LK.sk_num(stack) == 2

    function items(l)
        rest, out = LK.PL_copy_term_ref(ld, l), Int[]
        while true
            h = LK.PL_new_term_ref(ld)
            LK.PL_get_list(ld, rest, h, rest) || return out
            push!(out, h)
        end
    end
    inorder = LK.PL_new_term_ref(ld)
    @test LK.unify_certificate_copies_inorder(ld, inorder, stack)
    got = items(inorder)
    @test length(got) == 2 && same(got[1], leaf) && same(got[2], ca)
    @test LK.sk_num(stack) == 2                       # the copy of the stack was consumed
    reversed, last = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.unify_certificate_copies(ld, reversed, last, stack)
    got = items(reversed)
    @test length(got) == 2 && same(got[1], ca) && same(got[2], leaf) && same(last, leaf)

    @test LK.get_certificate_blobs(ld, _sslt_term(ld, "[foo]")) === nothing
    @test _sslt_formal(ld) == "type_error(ssl_certificate,foo)"

    certs = LK.sk_new_null()
    mktempdir() do dir
        both = joinpath(dir, "both.pem")
        write(
            both, read(pem.crt, String),
            read(pem.ca, String)
        )
        @test LK.load_certificates_from_file(ld, both, certs) == LK.FTRUE
        @test LK.sk_num(certs) == 2
        @test LK.load_certificates_from_file(ld, pem.pub, certs) ==
            LK.FFALSE
        @test _sslt_formal(ld) === nothing
        @test LK.load_certificates_from_file(ld, joinpath(dir, "none"), certs) == LK.FFALSE
        @test startswith(_sslt_formal(ld), "existence_error(file,")

        # DER: the first byte 0x30 selects the binary reader
        text = readlines(pem.crt)
        write(joinpath(dir, "leaf.der"), base64decode(join(text[2:(end - 1)])))
        der = _sslt_stream(ld, joinpath(dir, "leaf.der"), "rb") do st
            out = LK.PL_new_term_ref(ld)
            @test LK.pl_load_certificate(ld, st, out) == LK.FTRUE
            out
        end
        @test same(der, leaf)
    end
    return nothing
end

@testset "ssl4pl certificate stacks and files" begin
    mktempdir() do pemdir
        _sslt_stacks_and_files(_sslt_make_pem(pemdir))
    end
end

@testset "ssl4pl context blob, configuration and errors (DIVERGES 3, 5)" begin
    gd, ld = _sslt_engine(_SSLT)
    conf = LK.ssl_new(gd)
    @test conf.magic == LK.SSL_CONFIG_MAGIC && count(c -> c === conf, gd.ssl_contexts) == 1
    conf.ctx = _sslt_new_ctx()
    blob = LK.PL_new_term_ref(ld)
    @test LK.unify_conf(ld, blob, conf)
    @test count(c -> c === conf, gd.ssl_contexts) == 2
    @test conf.atom != 0
    @test LK.get_conf(ld, blob) === conf
    @test startswith(_sslt_text(ld, blob), "<ssl_context>(0x")
    other = LK.ssl_new(gd)
    blob2 = LK.PL_new_term_ref(ld)
    @test LK.unify_conf(ld, blob2, other)
    ab = LK.compare_ssl(ld, conf.atom, other.atom)
    @test ab != 0 && ab == -LK.compare_ssl(ld, other.atom, conf.atom)
    @test LK.compare_ssl(ld, conf.atom, conf.atom) == 0
    @test LK.get_conf(ld, _sslt_term(ld, "foo")) === nothing
    @test _sslt_formal(ld) == "type_error(ssl_context,foo)"

    third = LK.ssl_new(gd)
    third.ctx = _sslt_new_ctx()
    @test !LK.unify_conf(ld, _sslt_term(ld, "foo"), third)
    @test startswith(_sslt_formal(ld), "uninstantiation_error(")
    @test third.ctx == C_NULL                       # freed once, not again by the release hook

    @test LK.release_ssl(ld, conf.atom)
    @test count(c -> c === conf, gd.ssl_contexts) == 1
    LK.ssl_free(conf)
    @test conf.magic == 0 && count(c -> c === conf, gd.ssl_contexts) == 0
    @test_throws ErrorException LK.ssl_free(conf)
    @test LK.ssl_free(nothing) === nothing
    @test LK.ssl_exit(nothing) === nothing

    four = LK.ssl_new(gd)
    n = Ptr{Cvoid}(C_NULL)
    @test LK.ssl_config_dup(n, n, n, Cint(0), Clong(0), n) == 1
    LK.ssl_config_free(n, n, n, Cint(0), Clong(0), n)
    @test four.magic == LK.SSL_CONFIG_MAGIC
    LK.ssl_config_free(n, pointer_from_objref(four), n, Cint(0), Clong(0), n)
    @test four.magic == 0

    # CRYPTO_EX_INDEX_SSL_CTX is 1
    gd.ssl_ctx_idx = ccall(
        (:CRYPTO_get_ex_new_index, LK.libcrypto), Cint,
        (Cint, Clong, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), 1, 0, n, n, n, n
    )
    ctx = _sslt_new_ctx()
    made = LK.ssl_config_new(gd, ctx)
    @test ccall(
        (:SSL_CTX_get_ex_data, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), ctx,
        gd.ssl_ctx_idx
    ) == pointer_from_objref(made)
    LK.ssl_free(made)
    ccall((:SSL_CTX_free, LK.libssl), Cvoid, (Ptr{Cvoid},), ctx)

    ex = LK.syscall_error(ld, "ssl_negotiate", 2)
    @test _sslt_text(ld, ex) ==
        "error(ssl_error(syscall,ssl_negotiate,2,'No such file or directory'),_)"
    conf5 = LK.ssl_new(gd)
    instance = LK.PL_SSL_INSTANCE{_SSLT}(
        conf5, C_NULL, nothing, nothing, nothing, nothing, 0, false, C_NULL, C_NULL
    )
    @test LK.ssl_inspect_status(ld, instance, 1, LK.STAT_READ) == LK.SSL_PL_OK
    eof = LK.unexpected_eof(ld, instance)
    @test _sslt_text(ld, eof) ==
        "error(ssl_error('SSL_eof',ssl,negotiate,'Unexpected end-of-file'),_)"
end

@testset "ssl4pl password and SNI hooks (DIVERGES 1)" begin
    gd, ld = _sslt_engine(_SSLT)
    mktempdir() do dir
        prog = joinpath(dir, "hooks.pl")
        # PL_warning starts the tracer under the flag debug_on_error, true in an engine without a toplevel (pl-init.c vwarning)
        write(
            prog,
            ":- set_prolog_flag(debug_on_error, false).\ns13_pw(_, secret).\ns13_bad(_, f(x)).\ns13_sni(C, _, C).\ns13_no_sni(_, _, _) :- fail.\n"
        )
        st, ball = LK.load_file!(gd, ld, prog)
        @test st === :ok && ball === nothing
    end
    conf = LK.ssl_new(gd)
    @test LK.unify_conf(ld, LK.PL_new_term_ref(ld), conf)
    closure(name) = LK.PL_SSL_CALLBACK{_SSLT}(
        LK.PL_record(ld, _sslt_term(ld, name)), LK.MODULE_user(gd)
    )
    conf.cb_pem_passwd = closure("s13_pw")
    @test LK.pl_pem_passwd_hook(ld, conf, 100) == codeunits("secret")
    @test LK.pl_pem_passwd_hook(ld, conf, 3) == codeunits("secret")   # too long: warned, still given
    conf.cb_pem_passwd = closure("s13_bad")
    @test LK.pl_pem_passwd_hook(ld, conf, 100) === nothing        # a warning is printed
    conf.cb_sni = closure("s13_sni")
    @test LK.pl_sni_hook(ld, conf, Vector{UInt8}("host")) === (conf, false)
    # an exception of the hook is printed and is an error, a failure is none
    conf.cb_sni = closure("throw")
    @test LK.pl_sni_hook(ld, conf, Vector{UInt8}("host")) === (nothing, true)
    @test LK.PL_exception(ld, 0) == 0
    conf.cb_sni = closure("s13_no_sni")
    @test LK.pl_sni_hook(ld, conf, Vector{UInt8}("host")) === (nothing, false)
end

"What `pl_cert_verify_hook` answers with `name` as the closure, and the text of the exception it leaves."
function _sslt_hook(gd, ld, conf, cert, ctx, name, error::String, unknown::Bool)
    conf.cb_cert_verify = LK.PL_SSL_CALLBACK{_SSLT}(
        LK.PL_record(ld, _sslt_term(ld, name)), LK.MODULE_user(gd)
    )
    ok = LK.pl_cert_verify_hook(ld, conf, cert, ctx, codeunits(error), unknown)
    ex = LK.PL_exception(ld, 0)
    text = ex == 0 ? nothing : _sslt_text(ld, ex)
    ex == 0 || LK.PL_clear_exception(ld)
    return (ok, text)
end

@testset "ssl4pl certificate verification hook" begin
    gd, ld = _sslt_engine(_SSLT)
    mktempdir() do dir
        prog = joinpath(dir, "hooks.pl")
        write(
            prog,
            """
            s13_yes(_, _, [], _, verified).
            s13_no(_, _, _, _, _) :- fail.
            s13_throw(_, _, _, _, E) :- throw(s13_boom(E)).
            s13_unknown(_, _, _, _, E) :- E == unknown(odd).
            """
        )
        st, ball = LK.load_file!(gd, ld, prog)
        @test st === :ok && ball === nothing
        pem = _sslt_make_pem(dir)
        cert = LK.get_certificate_blob(ld, _sslt_cert(ld, pem.crt))
        conf = LK.ssl_new(gd)
        @test LK.unify_conf(ld, LK.PL_new_term_ref(ld), conf)
        # a context with no chain: AllCerts is []
        ctx = ccall((:X509_STORE_CTX_new, LK.libcrypto), Ptr{Cvoid}, ())
        hook(name, error, unknown) =
            _sslt_hook(gd, ld, conf, cert, ctx, name, error, unknown)
        @test hook("s13_yes", "verified", false) == (true, nothing)
        @test hook("s13_yes", "expired", false) == (false, nothing)
        @test hook("s13_no", "verified", false) == (false, nothing)
        @test hook("s13_throw", "verified", false) == (false, "s13_boom(verified)")
        @test hook("s13_unknown", "odd", true) == (true, nothing)
        ccall((:X509_STORE_CTX_free, LK.libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
    end
end

@testset "ssl4pl syscall_error where the unification fails" begin
    _, ld = _sslt_engine(_SSLT)
    # no room left on the global stack and a limit that refuses its growth
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop)
    ld.stacks_limit = 1
    ex = LK.syscall_error(ld, "ssl_negotiate", 2)
    @test ex != 0 && ex == LK.PL_exception(ld, 0)
    formal = _sslt_formal(ld)
    @test formal !== nothing && occursin("resource", formal)
end

@testset "ssl4pl GeneralizedTime (DIVERGES 1, 4)" begin
    _, ld = _sslt_engine(_SSLT)
    # expected: ASN1_TIME_diff of OpenSSL 3.0.13 from the epoch, called from C as unify_asn1_time of ssl4pl.c does
    function at(text, type=24)                                # V_ASN1_GENERALIZEDTIME
        time = _sslt_asn1(type, text)
        t = LK.PL_new_term_ref(ld)
        r = LK.unify_asn1_time(ld, t, time) ? _sslt_text(ld, t) : nothing
        _sslt_asn1_free(time)
        return r
    end
    @test at("19700101000010Z") == "10"
    @test at("19700101000010.5Z") == "10"
    @test at("20810925082240Z") == "3526014160"
    @test at("19691231235959Z") == "-1"
    @test at("20260101000000+0130") == "1767220200"
    @test at("21500101000000Z") == "5680281600"
    @test at("197001010000") === nothing                       # no time zone
    @test at("491231235959Z", 23) == "2524607999"              # V_ASN1_UTCTIME
    @test at("500101000000Z", 23) == "-631152000"
end

# S13JOINCK: each of these called PL_erase or PL_duplicate_record without the database.
@testset "ssl4pl: the callbacks of a context are records of the database (set, copy, free)" begin
    gd, ld = _sslt_engine(_SSLT)
    head = _sslt_term(ld, "f(s13mutl_callback)")
    m = LK.MODULE_user(gd)
    cb = LK.PL_SSL_CALLBACK{_SSLT}(nothing, nothing)
    LK.ssl_set_callback!(ld, cb, m, head)
    first_goal = cb.goal
    @test first_goal !== nothing
    LK.ssl_set_callback!(ld, cb, m, head)                   # erases the first
    @test cb.goal !== nothing && cb.goal !== first_goal
    new = LK.PL_SSL_CALLBACK{_SSLT}(nothing, nothing)
    LK.ssl_copy_callback(gd, cb, new)
    @test new.goal !== nothing && new.var"module" === m
    conf = LK.ssl_new(gd)
    conf.cb_sni.goal = LK.PL_record(ld, head)
    LK.ssl_free(conf)                                       # erases the callback's record
    @test conf.magic == 0
end

# S13MUTL3: the functions of S13SSL7 and S13SSL8 that no row above reaches.

"The hexadecimal digits openssl prints below `label:`, in upper case, leading zeros kept."
function _sslt_hex(text::String, label::String)
    m = match(Regex("^" * label * ":\\n((?:[ \\t]+[0-9a-f:]+\\n)+)", "m"), text)
    m === nothing && error("openssl printed no " * label)
    return uppercase(replace(String(m[1]), r"[\s:]" => ""))
end

# The digits are openssl's; the forms are those of swipl 10.1.12 for the same files.
@testset "ssl4pl keys that are not RSA" begin
    mktempdir() do dir
        _, ld = _sslt_engine(_SSLT)
        function both(name, args...)
            key, pub = joinpath(dir, name * ".key"), joinpath(dir, name * ".pub")
            _sslt_openssl("genpkey", args..., "-out", key)
            _sslt_openssl("pkey", "-in", key, "-pubout", "-out", pub)
            text = _sslt_openssl("pkey", "-in", key, "-noout", "-text")
            private = _sslt_load(
                ld,
                (l, st, out) -> LK.pl_load_private_key(l, st, _sslt_term(l, "''"), out),
                key
            )
            err = private === nothing ? _sslt_formal(ld) : nothing
            public = _sslt_load(ld, LK.pl_load_public_key, pub)
            public === nothing && _sslt_formal(ld)
            show_(t) = t === nothing ? nothing : _sslt_text(ld, t)
            return (; private=show_(private), public=show_(public), text, err)
        end
        q(hex) = "\"" * hex * "\""

        ec = both("ec", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:prime256v1")
        pub = q(_sslt_hex(ec.text, "pub"))
        # BN_bn2hex drops leading zero bytes
        priv = q(replace(_sslt_hex(ec.text, "priv"), r"^(00)+" => ""))
        same = ec.private == "private_key(ec(" * priv * "," * pub * ",prime256v1))"
        @test same                                       # a failure does not print the key
        @test ec.public == "public_key(ec(-," * pub * ",prime256v1))"

        ed = both("ed", "-algorithm", "ED25519")
        pub, priv = _sslt_hex(ed.text, "pub"), _sslt_hex(ed.text, "priv")
        same =
            ed.private ==
            "private_key(ed25519(" *
            q(
                "3051020101300506032B657004220420" * priv * "812100" * pub
            ) * "))"
        @test same
        @test ed.public == "public_key(ed25519(" * q(pub) * "))"

        x = both("x", "-algorithm", "X25519")
        pub, priv = _sslt_hex(x.text, "pub"), _sslt_hex(x.text, "priv")
        same = x.private == "private_key(x25519(" * q(priv) * "))"
        @test same
        @test x.public == "public_key(x25519(" * q(pub) * "))"

        dh = both("dh", "-algorithm", "DH", "-pkeyopt", "group:ffdhe2048")
        @test dh.private == "private_key(dh_key)" && dh.public == "public_key(dh_key)"

        x448 = both("x448", "-algorithm", "X448")
        @test x448.private === nothing && x448.public === nothing
        @test x448.err == "representation_error(ssl_key)"
    end
end

@testset "ssl4pl a revocation list with entries" begin
    mktempdir() do dir
        pem = _sslt_make_pem(dir)
        # two revoked serials, written to the database of `openssl ca`
        write(
            joinpath(dir, "index.txt"),
            "R\t301231000000Z\t261201102030Z\t1234\tunknown\t/CN=a\n" *
            "R\t301231000000Z\t261202102030Z\tABCDEF\tunknown\t/CN=b\n"
        )
        crl = joinpath(dir, "two.crl")
        _sslt_openssl(
            "ca", "-config", joinpath(dir, "ca.cnf"), "-gencrl", "-keyfile",
            joinpath(dir, "ca.key"), "-cert", pem.ca, "-out", crl
        )
        _, ld = _sslt_engine(_SSLT)
        t = _sslt_load(ld, LK.pl_load_crl, crl)
        @test t !== nothing
        text = _sslt_text(ld, t)
        # swipl 10.1.12 for the same database lines
        @test endswith(
            text, "revocations([revoked('1234',1796120430),revoked('ABCDEF',1796206830)])]"
        )
        # the next update is optional (ssl4pl.c unify_crl): its argument stays unbound
        parsed = open(crl) do io
            pem_text = read(io)
            bio = ccall(
                (:BIO_new_mem_buf, LK.libcrypto), Ptr{Cvoid}, (Ptr{UInt8}, Cint), pem_text,
                length(pem_text)
            )
            GC.@preserve pem_text ccall(
                (:PEM_read_bio_X509_CRL, LK.libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, C_NULL, C_NULL,
                C_NULL
            )
        end
        @test parsed != C_NULL
        @test ccall(
            (:X509_CRL_set1_nextUpdate, LK.libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}),
            parsed, C_NULL
        ) == 1
        u = LK.PL_new_term_ref(ld)
        @test LK.unify_crl(ld, u, parsed)
        @test occursin("next_update(_)", _sslt_text(ld, u))
        ccall((:X509_CRL_free, LK.libcrypto), Cvoid, (Ptr{Cvoid},), parsed)
    end
end

@testset "ssl4pl algorithm_to_type: the ECDSA signature algorithms give their digest" begin
    n = Ptr{Cvoid}(C_NULL)
    for (oid, nid, md) in (
        ("1.2.840.10045.4.1", 416, ccall((:EVP_sha1, LK.libcrypto), Ptr{Cvoid}, ())),
        ("1.2.840.10045.4.3.2", 794, ccall((:EVP_sha256, LK.libcrypto), Ptr{Cvoid}, ())),
        ("1.2.840.10045.4.3.3", 795, ccall((:EVP_sha384, LK.libcrypto), Ptr{Cvoid}, ()))
    )
        obj = ccall((:OBJ_txt2obj, LK.libcrypto), Ptr{Cvoid}, (Cstring, Cint), oid, 1)
        @test LK.algorithm_to_type(obj) == (md, nid)
        ccall((:ASN1_OBJECT_free, LK.libcrypto), Cvoid, (Ptr{Cvoid},), obj)
    end
end

# The table of ssl4pl.c, the codes of openssl/x509_vfy.h.
@testset "ssl4pl names of the verification errors" begin
    for (codes, name) in (
        ((27,), "not_trusted"), ((2, 20, 21), "unknown_issuer"), ((3,), "unknown_crl"),
        ((5, 8), "bad_crl_signature"), ((6,), "bad_issuer_key"), ((4, 7), "bad_signature"),
        ((9,), "not_yet_valid"), ((10,), "expired"), ((13, 14, 15, 16), "bad_time"),
        ((18, 19), "self_signed_cert"), ((23,), "revoked"), ((79,), "invalid_ca"),
        ((26, 35), "bad_certificate_use"), ((62, 64), "hostname_mismatch"),
        ((1, 24, 50), nothing)
    )
        for code in codes
            @test LK.cert_verify_error_name(code) === name
        end
    end
end

"What `ssl_pem_passwd_fill` answers and writes, for a buffer of `size` bytes."
function _sslt_fill(ld, conf, size::Int)
    buf = fill(0xff, 32)
    n = GC.@preserve buf LK.ssl_pem_passwd_fill(ld, conf, pointer(buf), size)
    return Int(n), buf
end

@testset "ssl4pl password and SNI callbacks without a hook" begin
    gd, ld = _sslt_engine(_SSLT)
    conf = LK.ssl_new(gd)
    @test _sslt_fill(ld, conf, 32)[1] == 0                      # no password at all
    conf.password = Vector{UInt8}("secret")
    n, buf = _sslt_fill(ld, conf, 32)
    @test n == 6 && buf[1:7] == [codeunits("secret"); 0x00] && buf[8] == 0xff
    @test _sslt_fill(ld, conf, 7)[1] == 6
    n, buf = _sslt_fill(ld, conf, 6)                            # no room for the NUL
    @test n == 0 && buf[1] == 0xff
    conf.password = Vector{UInt8}("ab\0cd")
    @test _sslt_fill(ld, conf, 32)[1] == 2                      # strlen
    conf.cb_pem_passwd = LK.PL_SSL_CALLBACK{_SSLT}(
        LK.PL_record(ld, _sslt_term(ld, "s13_none")), LK.MODULE_user(gd)
    )
    @test _sslt_fill(nothing, conf, 32)[1] == 0                 # the hook stands before the password

    conf2 = LK.ssl_new(gd)
    conf2.ctx = _sslt_new_ctx()
    ssl = ccall((:SSL_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), conf2.ctx)
    ad = Ref{Cint}(0)
    select() = GC.@preserve ad LK.ssl_sni_select(
        ld, conf2, ssl, Base.unsafe_convert(Ptr{Cint}, ad)
    )
    @test select() == 3                                         # SSL_TLSEXT_ERR_NOACK
    conf2.certificate_file = Vector{UInt8}("some.pem")
    @test select() == 0                                         # SSL_TLSEXT_ERR_OK
    conf2.certificate_file = nothing
    push!(conf2.cert_key_pairs, LK.PL_CERT_KEY_PAIR(C_NULL, nothing, nothing))
    @test select() == 0 && ad[] == 0
    # A name that cannot be asked for is not served (the C has no such case: a pthread that runs libssl has its engine).
    ccall(
        (:SSL_ctrl, LK.libssl), Clong, (Ptr{Cvoid}, Cint, Clong, Cstring), ssl, 55, 0,
        "one.example"
    )
    @test GC.@preserve(
        ad, LK.ssl_sni_select(nothing, conf2, ssl, Base.unsafe_convert(Ptr{Cint}, ad))
    ) == 2 && ad[] == 80                                        # SSL_TLSEXT_ERR_ALERT_FATAL, SSL_AD_INTERNAL_ERROR
    ad[] = 0
    other = Ref(0)                                              # no configuration: a Julia exception in the callback
    @test GC.@preserve(
        ad, other,
        LK.ssl_cb_sni(ssl, Base.unsafe_convert(Ptr{Cint}, ad), pointer_from_objref(other))
    ) == 2 && ad[] == 80
    ccall((:SSL_free, LK.libssl), Cvoid, (Ptr{Cvoid},), ssl)
end

_sslt_get(ctx, cmd::Int) = Int(LK.ssl_ctx_ctrl(ctx, Cint(cmd), 0, C_NULL))

"The number of objects in the certificate store of the context."
_sslt_stored(ctx) = LK.sk_num(
    ccall(
        (:X509_STORE_get0_objects, LK.libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},),
        ccall((:SSL_CTX_get_cert_store, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), ctx)
    )
)

@testset "ssl4pl contexts: roles, protocol bounds, stores" begin
    gd, ld = _sslt_engine(_SSLT)
    n = Ptr{Cvoid}(C_NULL)
    gd.ssl_ctx_idx = ccall(
        (:CRYPTO_get_ex_new_index, LK.libcrypto), Cint,
        (Cint, Clong, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), 1, 0, n, n, n, n
    )
    method = ccall((:TLS_method, LK.libssl), Ptr{Cvoid}, ())
    server = LK.ssl_init(gd, LK.PL_SSL_SERVER, method)
    client = LK.ssl_init(gd, LK.PL_SSL_CLIENT, method)
    @test server.role == LK.PL_SSL_SERVER && !server.peer_cert_required
    @test client.role == LK.PL_SSL_CLIENT && client.peer_cert_required
    @test server.ctx != C_NULL && server.ctx != client.ctx
    @test LK.ssl_init(gd, LK.PL_SSL_CLIENT, n) === nothing      # libssl's message is printed

    # SSL_CTRL_GET_MIN_PROTO_VERSION is 130, SSL_CTRL_GET_MAX_PROTO_VERSION 131; TLS 1.2 is 0x0303, TLS 1.3 0x0304
    before = (_sslt_get(client.ctx, 130), _sslt_get(client.ctx, 131))
    LK.ssl_init_min_max_protocol(client)
    @test (_sslt_get(client.ctx, 130), _sslt_get(client.ctx, 131)) == before
    client.min_protocol = LK.PL_SSL_PROTOCOL(true, 0x0303)
    client.max_protocol = LK.PL_SSL_PROTOCOL(true, 0x0304)
    LK.ssl_init_min_max_protocol(client)
    @test (_sslt_get(client.ctx, 130), _sslt_get(client.ctx, 131)) == (0x0303, 0x0304)

    mktempdir() do dir
        pem = _sslt_make_pem(dir)
        @test _sslt_stored(client.ctx) == 0
        certs = LK.new_cacert_stack()
        LK.load_certificates_from_file(ld, pem.crt, certs.cacerts)
        LK.load_certificates_from_file(ld, pem.ca, certs.cacerts)
        client.cacerts = certs
        crls = LK.sk_new_null()
        bio = ccall(
            (:BIO_new_file, LK.libcrypto), Ptr{Cvoid}, (Cstring, Cstring), pem.crl, "r"
        )
        crl = ccall(
            (:PEM_read_bio_X509_CRL, LK.libcrypto), Ptr{Cvoid},
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), bio, n, n, n
        )
        LK.BIO_free(bio)
        @test crl != C_NULL && LK.sk_push(crls, crl)
        LK.ssl_init_verify_locations(client)
        @test _sslt_stored(client.ctx) == 2
        client.crl_list = crls
        LK.ssl_init_verify_locations(client)
        @test _sslt_stored(client.ctx) == 3

        # the file of the system's root certificates
        both = joinpath(dir, "roots.pem")
        write(both, read(pem.crt, String), read(pem.ca, String))
        roots = LK.sk_new_null()
        bytes(s) = Vector{UInt8}(codeunits(s))
        @test LK.load_system_cacerts_file(ld, nothing, roots) == (-1, true)
        @test LK.load_system_cacerts_file(ld, UInt8[], roots) == (-1, true)
        @test LK.load_system_cacerts_file(ld, bytes(joinpath(dir, "none")), roots) ==
            (-1, true)
        @test LK.load_system_cacerts_file(ld, bytes(both), roots) == (2, true)
        @test LK.sk_num(roots) == 2
        @test LK.ERR_get_error() == 0                           # the end of the file leaves no error

        # S13PLAT2: the certificates of a macOS keychain and of a Windows store, as DER texts
        ders = map(0:1) do i
            x = LK.sk_value(roots, i)
            len = ccall(
                (:i2d_X509, LK.libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), x, C_NULL
            )
            der = zeros(UInt8, len)
            GC.@preserve der begin
                p = Ref{Ptr{UInt8}}(pointer(der))
                ccall((:i2d_X509, LK.libcrypto), Cint, (Ptr{Cvoid}, Ptr{Ptr{UInt8}}), x, p)
            end
            der
        end
        broken = [ders[1], UInt8[1, 2, 3], ders[2]]
        chain_ = LK.sk_new_null()
        @test LK.load_system_cacerts_keychain(() -> nothing, ld, chain_) == (-1, true)
        @test LK.load_system_cacerts_keychain(() -> broken, ld, chain_) == (2, true)
        @test LK.sk_num(chain_) == 2 && LK.ERR_get_error() == 0
        LK.setPrologFlag(gd, "system_cacert_filename", LK.FT_ATOM, "keychain")
        @test LK.load_system_cacerts(gd, ld, chain_, () -> ders) && LK.sk_num(chain_) == 4
        store = LK.sk_new_null()
        @test LK.load_system_cacerts_store(ld, broken, store) && LK.sk_num(store) == 2
        ccall((:ERR_clear_error, LK.libcrypto), Cvoid, ())      # as the C, the store's loop leaves it
        LK.setPrologFlag(gd, "system_cacert_filename", LK.FT_ATOM, both)
        @test LK.system_cacert_filename(gd, ld) == codeunits(both)
        found = LK.system_root_certificates(gd, ld)
        @test found != C_NULL && LK.sk_num(found) == 2
        @test LK.system_root_certificates(gd, ld) == found      # fetched once
    end
end

@testset "ssl4pl certificates and keys of a context" begin
    gd, ld = _sslt_engine(_SSLT)
    mktempdir() do dir
        made = _sslt_make(dir, "s13pw")
        pem = _sslt_make_pem(dir)
        fresh() = (c=LK.ssl_new(gd); c.ctx=_sslt_new_ctx(); c)
        chain(conf) = begin                                     # SSL_CTRL_GET_CHAIN_CERTS is 115
            out = Ref{Ptr{Cvoid}}(C_NULL)
            GC.@preserve out LK.ssl_ctx_ctrl(
                conf.ctx, Cint(115), 0,
                Ptr{Cvoid}(Base.unsafe_convert(Ptr{Ptr{Cvoid}}, out))
            )
            out[] == C_NULL ? 0 : LK.sk_num(out[])
        end

        conf = fresh()
        ok, x509 = LK.ssl_use_certificate(ld, conf, read(made.pem))
        @test ok && x509 != C_NULL && chain(conf) == 0
        subject = ccall(
            (:X509_get_subject_name, LK.libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), x509
        )
        @test LK.x509_name_oneline(subject) == "/O=s13sslt/CN=made.s13sslt.example"
        @test LK.ssl_use_key(ld, conf, read(made.key))
        @test LK.ERR_get_error() == 0

        conf = fresh()                                          # a second certificate joins the chain
        @test LK.ssl_use_certificate(ld, conf, vcat(read(pem.crt), read(pem.ca)))[1]
        @test chain(conf) == 1

        conf = fresh()
        ok, x509 = LK.ssl_use_certificate(ld, conf, Vector{UInt8}("no certificate"))
        @test !ok && x509 == C_NULL
        @test startswith(_sslt_formal(ld), "ssl_error(")

        conf = fresh()                                          # the password is read from the configuration
        conf.password = Vector{UInt8}("s13pw")
        @test LK.ssl_use_key(ld, conf, read(made.enc))
        conf.password = Vector{UInt8}("wrong")
        @test !LK.ssl_use_key(ld, conf, read(made.enc))
        @test startswith(_sslt_formal(ld), "ssl_error(")
        ccall((:ERR_clear_error, LK.libcrypto), Cvoid, ())

        bytes(s) = Vector{UInt8}(codeunits(s))
        conf = fresh()
        conf.certificate_file, conf.key_file = bytes(made.pem), bytes(made.key)
        @test LK.ssl_use_certificates(ld, conf)
        conf = fresh()                                          # a certificate and the key of another
        conf.certificate_file, conf.key_file = bytes(pem.crt), bytes(made.key)
        @test !LK.ssl_use_certificates(ld, conf)
        @test startswith(_sslt_formal(ld), "ssl_error(")
        ccall((:ERR_clear_error, LK.libcrypto), Cvoid, ())
        conf = fresh()                                          # a certificate and no key
        conf.certificate_file = bytes(pem.crt)
        @test !LK.ssl_use_certificates(ld, conf)
        @test startswith(_sslt_formal(ld), "ssl_error(")
        ccall((:ERR_clear_error, LK.libcrypto), Cvoid, ())

        conf = fresh()
        push!(
            conf.cert_key_pairs, LK.PL_CERT_KEY_PAIR(C_NULL, read(made.key), read(made.pem))
        )
        @test LK.ssl_use_certificates(ld, conf)
        @test conf.cert_key_pairs[1].certificate_X509 != C_NULL

        # the certificate of the peer is the connection's: none before a handshake
        ssl = ccall((:SSL_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), conf.ctx)
        instance = LK.PL_SSL_INSTANCE{_SSLT}(
            conf, ssl, nothing, nothing, nothing, nothing, 0, false, C_NULL, C_NULL
        )
        @test LK.ssl_peer_certificate(instance) == C_NULL
        ccall((:SSL_free, LK.libssl), Cvoid, (Ptr{Cvoid},), ssl)
    end
end
