# ORIGINAL: S13UNI's mutant list: no swipl-devel counterpart.
# tools/mutants/S13UNI.py: the battery of library(uniname) (packages/utf8proc). Run ONCE, in CI.
# Format: tools/mutate_drive.py's. Verdicts: written by the battery, not yet run (NOT RUN).
T_N = "test/library/test_s13uni_swipl.jl"
TARGETS = [T_N]
U = "packages/utf8proc/uniname.jl"
P = "packages/utf8proc/uniname4pl.jl"
MUTANTS = [
    dict(id="S13UNI-1 leb_get: the next group is shifted by 8, not 7 (KILL every explicit name above 127)", file=U, targets=[T_N],
         old="shift += 7", new="shift += 8"),
    dict(id="S13UNI-2 range name: the hex is not padded to four digits", file=U, targets=[T_N],
         old="uppercase(string(cp; base=16, pad=4))", new="uppercase(string(cp; base=16))"),
    dict(id="S13UNI-3 Hangul: the trailing jamo is left out (KILL HAN)", file=U, targets=[T_N],
         old="hangul_v[v + 1], hangul_t[t + 1])", new="hangul_v[v + 1])"),
    dict(id="S13UNI-4 uniname_get: a name that fills the buffer is accepted", file=U, targets=[T_N],
         old="if n + wl < buflen", new="if n + wl <= buflen"),
    dict(id="S13UNI-5 lookup: the hex is not compared with its canonical form (KILL the lower case row)", file=U, targets=[T_N],
         old="codeunits(text) == name && return UInt32(v)", new="return UInt32(v)"),
    dict(id="S13UNI-6 iterator: phase 1 starts a range one code point late", file=U, targets=[T_N],
         old="it.rc = uniname_ranges[it.ri + 1].start\n", new="it.rc = uniname_ranges[it.ri + 1].start + UInt32(1)\n"),
    dict(id="S13UNI-7 unicode_name: the upper limit 0x10FFFF is dropped to 0xFFFF", file=P, targets=[T_N],
         old="cp > 0x10FFFF", new="cp > 0xFFFF"),
    dict(id="S13UNI-8 unicode_name: the enumeration's state is not released when pruned (KILL live == 0)", file=P, targets=[T_N],
         old="""        free_foreign_state!(pool, PL_foreign_context_address(PL__ctx))
        return FTRUE""", new="""        return FTRUE"""),
    dict(id="S13UNI-9 lookup: the name does not end at its first NUL (KILL the junk row)", file=U, targets=[T_N],
         old="nul === nothing || (name = name[1:(nul - 1)])", new="nul === nothing || (name = name)"),
]
