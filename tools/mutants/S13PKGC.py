# ORIGINAL: S13PKGC's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PKGC.py — the last unread commits of the C packages, and the kernel half they need. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
R = "src/pl-read.jl"
T_NFC = ["test/core_lang/test_lane_d_swipl.jl", "test/core_text/test_read_stream_swipl.jl", "test/library/test_s13utf8_swipl.jl"]
TARGETS = [*T_NFC]

MUTANTS = [
    dict(id="PKGC-nfc1 atom_text_not_in_nfc: only a text with a combining mark is compared (KILL n15, n16)", file=R, targets=T_NFC,
         old="    atom_text_has_non_ascii(b, s, len) || return false\n",
         new="    any(c -> PL_wcwidth(Int(c)) < 1, String(b[s:(s + len - 1)])) || return false\n"),
    dict(id="PKGC-nfc2 atom_text_not_in_nfc: only a longer normal form counts (KILL n16: the normal form is shorter)", file=R, targets=T_NFC,
         old="        return (hook(str)::String) != str           # (size",
         new="        return ncodeunits(hook(str)::String) > ncodeunits(str)           # (size"),
]
