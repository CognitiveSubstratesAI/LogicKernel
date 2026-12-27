# ORIGINAL: S13CHASH's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CHASH.py — the mutation battery of S13CHASH (library(md5): packages/clib/md54pl.c, md5.c, its
# static-extension entry). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13chash_swipl.jl"]
TARGETS = T
M = "packages/clib/md5.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="HS-L1 library(md5) is no static extension", file=L, targets=T,
         old='("md54pl", install_md54pl)', new='("no_md54pl", install_md54pl)'),
    dict(id="HS-P1 the first round uses another function", file=M, targets=T,
         old="(b & c) | (~b & d)                  # F", new="(b & c) | (b & d)                   # F"),
    dict(id="HS-P2 the last step keeps another rotation", file=M, targets=T,
         old="(2, 15), (9, 21)\n", new="(2, 15), (9, 20)\n"),
    dict(id="HS-A1 the second word of the bit count is lost", file=M, targets=T,
         old="    md5_append(pms, data, 8)\n", new="    md5_append(pms, data, 4)\n"),
    dict(id="HS-A2 a pending block is dropped", file=M, targets=T,
         old="        md5_process(pms, pms.buf, 0)\n", new=""),
    dict(id="HS-F1 the padding is one byte short", file=M, targets=T,
         old="0x0000003f) + 0x00000001)\n    )", new="0x0000003f) + 0x00000000)\n    )"),
    dict(id="HS-O1 encoding(octet) reads UTF-8", file=M, targets=T,
         old='name == "octet" && return REP_ISO_LATIN_1', new='name == "octet" && return REP_UTF8'),
    dict(id="HS-O2 an unknown encoding is utf8", file=M, targets=T,
         old='    PL_domain_error(ld, "encoding", encoding)\n    return nothing\n', new="    return REP_UTF8\n"),
    dict(id="HS-U1 the digits of a byte are swapped", file=M, targets=T,
         old="hexd[((digest[di] >> 4) & 0x0f) + 1]", new="hexd[(digest[di] & 0x0f) + 1]"),
]
