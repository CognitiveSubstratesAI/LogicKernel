# ORIGINAL: S13UTF8GEN's mutant list — no swipl-devel counterpart.
# tools/mutants/S13UTF8GEN.py — the tables that test_s13utf8gen_swipl.jl holds to the table generators of packages
# utf8proc, semweb and sgml, and one vendored generator (a mutant of it is restored by the driver).
# Format: tools/mutate_drive.py's. Not yet run.
_GEN = "test/library/test_s13utf8gen_swipl.jl"
_UNI = "test/library/test_s13uni_swipl.jl"
TARGETS = [_GEN, _UNI]

MUTANTS = [
    dict(id="S13UTF8GEN-1 pn_chars_base loses U+218F (KILL: turtle_chars.pl)",
         file="packages/semweb/turtle_chars.jl", targets=[_GEN],
         old="return c >= 0x2070 && c <= 0x218f",
         new="return c >= 0x2070 && c < 0x218f"),
    dict(id="S13UTF8GEN-2 extender loses U+3035 (KILL: xml_unicode.pl)",
         file="packages/sgml/xml_unicode.jl", targets=[_GEN],
         old="(Int32(0x3031), Int32(0x3035))",
         new="(Int32(0x3031), Int32(0x3034))"),
    dict(id="S13UTF8GEN-3 the reader takes a range's prefix from the wrong bytes (KILL: gen_uniname.pl; uniname)",
         file="packages/utf8proc/uniname.jl", targets=[_GEN, _UNI],
         old="_uniname_u16(blob, r + 8)",
         new="_uniname_u16(blob, r + 9)"),
    dict(id="S13UTF8GEN-4 the generator numbers words from the rarest (KILL: gen_uniname.pl, blob id)",
         file="packages/utf8proc/etc/gen_uniname.pl", targets=[_GEN],
         old="sort(2, @>=, Freqs, ByFreq),",
         new="sort(2, @=<, Freqs, ByFreq),"),
]
