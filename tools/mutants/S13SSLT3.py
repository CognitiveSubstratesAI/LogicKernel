# ORIGINAL: S13SSLT3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSLT3.py — the mutation battery of S13SSLT3 (test/library/ssl_test_keys.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13plt_ssl.jl"]
TARGETS = T
R = "test/library/ssl_test_keys.jl"

M = [
    ("1 certificate 11 keeps its NULL", "    codes[at] .= 0x00\n", "    codes[at] .= codes[at]\n"),
    ("2 certificate 15 is not damaged", "    bytes[(tail - 8):(tail - 4)] .= UInt8('A')\n", "\n"),
    ("3 the .old files stay", 'endswith(f, ".old") && rm(', 'endswith(f, ".older") && rm('),
    ("4 certificate 17 is left out", "    for i in 1:17\n", "    for i in 1:16\n"),
    ("5 the CRL of certificate 27 is not made", '    for i in 25:27\n        _ssl_openssl(\n            m,\n            [', "    for i in 25:26\n        _ssl_openssl(m, ["),
    ("6 the chain file holds the tail certificate alone",
     '["$testdir/$i-tail-cert.pem", "$testdir/$(i)_CA/cacert.pem"]', '["$testdir/$i-tail-cert.pem"]'),
]
MUTANTS = [
    dict(id="SSLT3-" + i, file=R, targets=T, old=old, new=new) for (i, old, new) in M
]
