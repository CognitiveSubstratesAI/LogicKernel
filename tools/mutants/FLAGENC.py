# ORIGINAL: FLAGENC's mutant list — the code is pl-prologflag.c's set_flag_value arms and the readers of the two settings.
# tools/mutants/FLAGENC.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's. Killed by
# test/core_lang/test_flag_encoding_swipl.jl. Verdicts: written, not yet run.
T = ["test/core_lang/test_flag_encoding_swipl.jl"]
W = ["test/core_lang/test_open_unicode_atoms_wb.jl"]     # FLAGENC-5: Snew takes the flag of the slot's engine, the same one in a program with one database
TARGETS = T + W
P = "src/os/pl-prologflag.jl"
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="FLAGENC-1 set_flag_value's encoding arm does not call setEncoding (KILL enc rows)", file=P,
         old="            setEncoding(ld, a) || return false\n", new="            nothing\n"),
    dict(id="FLAGENC-2 set_flag_value's unicode_atoms arm does not call setUnicodeAtoms (KILL ua rows)", file=P,
         old="            setUnicodeAtoms(ld, a) || return false\n", new="            nothing\n"),
    dict(id="FLAGENC-3 open/4 with type(text) ignores LD->encoding (KILL enc_octet, enc_latin)", file=F,
         old="        return (ld.encoding, bom)                   # LD->encoding\n",
         new="        return (ENC_UTF8, bom)\n"),
    dict(id="FLAGENC-4 set_stream type(text) ignores LD->encoding (KILL enc_set_stream)", file=F,
         old="Ssetenc(s, ld.encoding) != 0    # LD->encoding\n", new="Ssetenc(s, ENC_UTF8) != 0\n"),
    dict(id="FLAGENC-5 open/4 does not take LD->unicode_atoms (KILL test_open_unicode_atoms_wb.jl)", file=F, targets=W,
         old="    (s.flags & SIO_TEXT) != 0 && (s.unicode_atoms = ld.unicode_atoms)\n", new="\n"),
    dict(id="FLAGENC-6 Snew does not call initEncoding (KILL the Snew testset)", file=S,
         old="        s.encoding = initEncoding()\n", new="        s.encoding = ENC_UTF8\n"),
    dict(id="FLAGENC-7 Snew does not call initUnicodeAtoms (KILL the Snew testset)", file=S,
         old="        s.unicode_atoms = initUnicodeAtoms()\n    else\n", new="    else\n"),
    dict(id="FLAGENC-8 Sopen_string does not call initUnicodeAtoms (KILL the Snew testset)", file=S,
         old="    s.encoding = ENC_ISO_LATIN_1\n    s.unicode_atoms = initUnicodeAtoms()\n",
         new="    s.encoding = ENC_ISO_LATIN_1\n"),
]
