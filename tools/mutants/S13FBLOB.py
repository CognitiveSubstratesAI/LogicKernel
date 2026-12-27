# S13FBLOB's mutant list: src/pl-fli.jl PL_new_blob / _fli_ucs_canonical / _fli_blob_symbol! (pl-fli.c PL_new_blob) and
# src/os/pl-text.jl PL_mb_text without an engine. Format: tools/mutate_drive.py's. Written without a Julia run: each
# `old` was counted with python (str.count). TARGETS: the new file, and test_fli_api1_cells.jl (the other blob rows).
# The passwd offsets' mutants are W5LB-31..33.
TARGETS = ["test/foreign/test_s13fblob_swipl.jl", "test/core_lang/test_fli_api1_cells.jl"]
F = "src/pl-fli.jl"
X = "src/os/pl-text.jl"
MUTANTS = [
    dict(id="S13FBLOB-1 a reserved symbol's bytes are read as UTF-8 (KILL: the 0xe9 row, its text is no longer the character)",
         file=F, targets=TARGETS + ["test/core_lang/test_s13refus_wb.jl"],
         old="        text = PL_chars_t(x.name[1:(x.length)], x.length, ENC_ISO_LATIN_1, true)\n        r = mk_reserved_symbol(",
         new="        text = PL_chars_t(x.name[1:(x.length)], x.length, ENC_UTF8, true)\n        r = mk_reserved_symbol("),
    dict(id="S13FBLOB-2 every ucs payload is an atom of its own (KILL: the ucs testset)",
         file=F, targets=TARGETS,
         old='(x.type === ucs_atom && _fli_ucs_canonical(x.name, x.length))',
         new='false'),
    dict(id="S13FBLOB-3 any ucs payload is taken as canonical (KILL: the Latin-1 rows)",
         file=F, targets=TARGETS,
         old='(x.type === ucs_atom && _fli_ucs_canonical(x.name, x.length))',
         new='x.type === ucs_atom'),
    dict(id="S13FBLOB-4 a payload with a trailing part unit (KILL: the 6-byte row)",
         file=F, targets=TARGETS,
         old="len % sizeof(UInt32) == 0 || return false",
         new="len -= len % sizeof(UInt32)"),
    dict(id="S13FBLOB-5 surrogates and codes above 0x10ffff pass (KILL: the d800 and 110000 rows)",
         file=F, targets=TARGETS,
         old="all(c -> c < 0xd800 || 0xdfff < c <= 0x10ffff, codes) || return false",
         new="true || return false"),
    dict(id="S13FBLOB-6 255 counts as wide (KILL: the 0xff row)",
         file=F, targets=TARGETS,
         old="return any(>(0x000000ff), codes)",
         new="return any(>=(0x000000ff), codes)"),
    dict(id="S13FBLOB-7 a reserved symbol is answered as a blob term (KILL: is_reserved_symbol)",
         file=F, targets=TARGETS,
         old="    if x.type === reserved_symbol\n",
         new="    if false\n"),
    dict(id="S13FBLOB-8 the ISO Latin-1 target answers true unconverted (KILL: the demote rows)",
         file=X, targets=TARGETS,
         old="        text.encoding === ENC_ISO_LATIN_1 && return true\n        PL_canonicalise_text(text) == 1 || return false\n",
         new="        return true\n        PL_canonicalise_text(text) == 1 || return false\n"),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_lang/test_s13refus_wb.jl",
]
