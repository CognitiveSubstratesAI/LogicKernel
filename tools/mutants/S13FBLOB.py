# S13FBLOB's mutant list: src/pl-fli.jl PL_new_blob / _fli_ucs_canonical / _fli_blob_symbol! (pl-fli.c PL_new_blob) and
# src/os/pl-text.jl PL_mb_text without an engine. Format: tools/mutate_drive.py's. Written without a Julia run: each
# `old` was counted with python (str.count). TARGETS: the new file, and test_fli_api1_cells.jl (the other blob rows).
# The passwd offsets' mutants are W5LB-31..33.
TARGETS = ["test/foreign/test_s13fblob_swipl.jl", "test/core_lang/test_fli_api1_cells.jl"]
F = "src/pl-fli.jl"
X = "src/os/pl-text.jl"
MUTANTS = [
    dict(id="S13FBLOB-1 a reserved symbol of a non-ASCII name is made (KILL: the 0xe9 refusal)",
         file=F, targets=TARGETS,
         old="all(<(0x80), view(blob, 1:len)) || throw(",
         new="true || throw("),
    dict(id="S13FBLOB-2 ucs_atom is refused like every other text type (KILL: the ucs testset)",
         file=F, targets=TARGETS,
         old="type === ucs_atom || throw(",
         new="false || throw("),
    dict(id="S13FBLOB-3 any ucs payload is taken as canonical (KILL: the Latin-1 refusals)",
         file=F, targets=TARGETS,
         old="_fli_ucs_canonical(blob, len) || throw(",
         new="true || throw("),
    dict(id="S13FBLOB-4 a payload with a trailing part unit (KILL: the 6-byte refusal)",
         file=F, targets=TARGETS,
         old="len % sizeof(UInt32) == 0 || return false",
         new="len -= len % sizeof(UInt32)"),
    dict(id="S13FBLOB-5 surrogates and codes above 0x10ffff pass (KILL: the d800 and 110000 rows)",
         file=F, targets=TARGETS,
         old="all(c -> c < 0xd800 || 0xdfff < c <= 0x10ffff, codes) || return false",
         new="true || return false"),
    dict(id="S13FBLOB-6 255 counts as wide (KILL: the 0xff refusal)",
         file=F, targets=TARGETS,
         old="return any(>(0x000000ff), codes)",
         new="return any(>=(0x000000ff), codes)"),
    dict(id="S13FBLOB-7 a reserved symbol is answered as a blob term (KILL: is_reserved_symbol)",
         file=F, targets=TARGETS,
         old="    if x.type === reserved_symbol\n",
         new="    if false\n"),
    dict(id="S13FBLOB-8 the ISO Latin-1 target answers true unconverted (KILL: the demote rows)",
         file=X, targets=TARGETS,
         old="        text.encoding === ENC_ISO_LATIN_1 && return true\n        if PL_canonicalise_text(text) == 1\n",
         new="        return true\n        if PL_canonicalise_text(text) == 1\n"),
    dict(id="S13FBLOB-9 a wide text above 0xff raises without CVT_EXCEPTION (KILL: the false row)",
         file=X, targets=TARGETS,
         old="(flags & CVT_EXCEPTION) == 0 && return false",
         new="(flags & CVT_EXCEPTION) != 0 && return false"),
]
