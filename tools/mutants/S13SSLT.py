# ORIGINAL: S13SSLT's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSLT.py — the mutation battery of S13SSLT (packages/ssl/ssl4pl.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13sslt_wb.jl"]
TARGETS = T
R = "packages/ssl/ssl4pl.jl"

M = [
    ("1 the copy of a stack takes no reference", "@atomic s.references += 1", "@atomic s.references += 0"),
    ("2 a NULL BIGNUM is unified with another atom", 'codeunits("-"))', 'codeunits("+"))'),
    ("3 a NULL name is another atom", 'codeunits("<null>")', 'codeunits("<nil>")'),
    ("4 a certificate is written with another tag", '"<ssl_certificate>(%p)"', '"<certificate>(%p)"'),
    ("5 the errno of a system error is lost", "PL_INT, e,", "PL_INT, 0,"),
    ("6 an unexpected end of file names another step", 'codeunits("negotiate"),', 'codeunits("accept"),'),
    ("7 the blob takes no hold", "    ssl_root!(conf)\n", "\n"),
    ("8 the freed context is kept", "    conf.ctx = Ptr{Cvoid}(C_NULL)\n", "\n"),
    ("9 a freed configuration keeps its magic", "        config.magic = 0\n", "\n"),
    ("10 the dup callback answers failure", "return Cint(1)\nend\n\n# PORT: ssl4pl.c ssl_config_free",
     "return Cint(0)\nend\n\n# PORT: ssl4pl.c ssl_config_free"),
    ("11 certificates compare as different", "return rc == 0 ? FTRUE : FFALSE\nend\n\n#",
     "return rc != 0 ? FTRUE : FFALSE\nend\n\n#"),
    ("12 the issuer test is inverted", "rc == 0 ? FTRUE : FFALSE              # X509_V_OK",
     "rc != 0 ? FTRUE : FFALSE              # X509_V_OK"),
    ("13 the enumeration repeats a field", "return PL_retry(index + 1)", "return PL_retry(index + 2)"),
    ("14 a field of the wrong arity is taken", "na === nothing || na[2] != 1", "na === nothing"),
    ("15 the name list is taken for the DNS names", "general_name_type(name) == GEN_DNS",
     "general_name_type(name) == GEN_URI"),
    ("16 the issuer is the subject", "name == \"issuer\" && return fetch_issuer(",
     "name == \"issuer\" && return fetch_subject("),
    ("17 a file with no certificate succeeds", "return count > 0 ? FTRUE : FFALSE", "return FTRUE"),
    ("18 DER is read as PEM", "Speekcode(stream) == 0x30", "Speekcode(stream) == 0x31"),
]
MUTANTS = [
    dict(id="SSLT-" + i, file=R, targets=T, old=old, new=new) for (i, old, new) in M
]
