# ORIGINAL: SMALLGAP1's mutant list (src/os/pl-locale.jl: the four hooks of the locale blob, pl-locale.c write_locale_ref, release_locale_ref,
# save_locale_ref, load_locale_ref); its counterpart is the port itself.
# tools/mutants/SMALLGAP1.py — the mutation battery of SMALLGAP1, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's
# (as LOCALE.py): `id`, `file`, `old` (must occur EXACTLY once in its file), `new`, optional `equivalent` and `targets`.
# Killed by test/core_text/test_smallgap1.jl (white-box rows of the four hooks). Not run; every `old` was checked to occur exactly once
# (a text count, no Julia, edit-only lane). The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any
# that fmt rewraps.
# NOT LISTED (each with its reason):
#   * `release_locale_ref` with the `symbol = nothing` store moved out of the `else`: the freed locale's `symbol` is unreachable in
#     C (the memory is gone) and in the kernel no row can name a freed locale, so no observation separates the two.
#   * the pl-proc.c, pl-bf.c and pl-ext.c names of this step have no code (declared-equivalent candidates, see the handoff).
# TARGETS (audit D-0238): the hooks are called by test_smallgap1.jl (`git grep -l -E "write_locale_ref|release_locale_ref|save_locale_ref|load_locale_ref" -- test`
# names it and the manifest) and `release_locale_ref` by the atom collector (test_s13b1a_wb.jl); test_locale_swipl.jl is added because it exercises the blob the hooks read (`unifyLocale`, `_locale_blob_ref`).
TS = [
    "test/core_text/test_smallgap1.jl",
    "test/core_text/test_locale_swipl.jl",
    "test/core_lang/test_s13b1a_wb.jl",
]
TARGETS = TS
P = "src/os/pl-locale.jl"
MUTANTS = [
    # ---- write_locale_ref
    dict(id="SG1-W1 write_locale_ref: the number is printed in decimal (KILL the 26th locale `<locale>(0x1a)`)",
         file=P, targets=TS,
         old='    Sfputs("<locale>(0x" * string(_locale_word_serial(ld, aref); base=16) * ")", s)',
         new='    Sfputs("<locale>(0x" * string(_locale_word_serial(ld, aref); base=10) * ")", s)'),
    dict(id="SG1-W2 write_locale_ref: the number is the reference count, not the locale's serial (KILL the second locale's text)",
         file=P, targets=TS,
         old='string(_locale_word_serial(ld, aref); base=16) * ")"\n    )',
         new='string(_locale_blob_ref(_query_gd(ld), aref).references; base=16) * ")"\n    )'),
    dict(id="SG1-W3 write_locale_ref: no `0x` (KILL the text and the swipl shape)",
         file=P, targets=TS,
         old='    Sfputs("<locale>(0x" * string(_locale_word_serial(ld, aref); base=16) * ")", s)',
         new='    Sfputs("<locale>(" * string(_locale_word_serial(ld, aref); base=16) * ")", s)'),
    dict(id="SG1-W4 write_locale_ref: the closing parenthesis is dropped (KILL the text and the swipl shape)",
         file=P, targets=TS,
         old='    Sfputs("<locale>(0x" * string(_locale_word_serial(ld, aref); base=16) * ")", s)',
         new='    Sfputs("<locale>(0x" * string(_locale_word_serial(ld, aref); base=16), s)'),
    dict(id="SG1-W5 write_locale_ref: the type is another (KILL the text)",
         file=P, targets=TS,
         old='    Sfputs("<locale>(0x" * string(_locale_word_serial(ld, aref); base=16) * ")", s)',
         new='    Sfputs("<stream>(0x" * string(_locale_word_serial(ld, aref); base=16) * ")", s)'),
    dict(id="SG1-W6 write_locale_ref: the typeassert of the blob's locale is dropped, a plain atom reaches `.serial` (KILL the @test_throws TypeError row)",
         file=P, targets=TS,
         old='    l = _locale_blob_ref(gd, aref)::PL_locale_rec{T}            # locale_ref *ref = PL_blob_data(aref, NULL, NULL)',
         new='    l = _locale_blob_ref(gd, aref)            # locale_ref *ref = PL_blob_data(aref, NULL, NULL)'),
    # ---- release_locale_ref
    dict(id="SG1-R1 release_locale_ref: the reference is not dropped (KILL references == 0 and the freed locale)",
         file=P, targets=TS,
         old='    Threads.atomic_sub!(l.references, 1)\n    if l.references[] == 0\n        free_locale(l)\n    else',
         new='    Threads.atomic_sub!(l.references, 0)\n    if l.references[] == 0\n        free_locale(l)\n    else'),
    dict(id="SG1-R2 release_locale_ref: two references are dropped (KILL the aliased and the acquired locale: references 1)",
         file=P, targets=TS,
         old='    Threads.atomic_sub!(l.references, 1)\n    if l.references[] == 0\n        free_locale(l)\n    else',
         new='    Threads.atomic_sub!(l.references, 2)\n    if l.references[] == 0\n        free_locale(l)\n    else'),
    dict(id="SG1-R3 release_locale_ref: the locale is freed at one reference left (KILL the acquired locale keeps its magic and strings)",
         file=P, targets=TS,
         old='    Threads.atomic_sub!(l.references, 1)\n    if l.references[] == 0\n        free_locale(l)\n    else',
         new='    Threads.atomic_sub!(l.references, 1)\n    if l.references[] <= 1\n        free_locale(l)\n    else'),
    dict(id="SG1-R4 release_locale_ref: the last reference does not free (KILL magic 0 and the emptied strings)",
         file=P, targets=TS,
         old='    if l.references[] == 0\n        free_locale(l)\n    else\n        l.symbol = nothing',
         new='    if l.references[] == 0\n        nothing\n    else\n        l.symbol = nothing'),
    dict(id="SG1-R5 release_locale_ref: the blob handle is kept when other references are left (KILL symbol === nothing)",
         file=P, targets=TS,
         old='        l.symbol = nothing                                      # ref->data->symbol = 0',
         new='        nothing                                                 # ref->data->symbol = 0'),
    dict(id="SG1-R6 release_locale_ref: the alias is dropped with the blob handle (KILL the aliased locale keeps its alias)",
         file=P, targets=TS,
         old='        l.symbol = nothing                                      # ref->data->symbol = 0',
         new='        l.symbol = nothing; l.alias = nothing'),
    dict(id="SG1-R7 release_locale_ref: answers false (KILL === true)",
         file=P, targets=TS,
         old='        l.symbol = nothing                                      # ref->data->symbol = 0\n    end\n    return true',
         new='        l.symbol = nothing                                      # ref->data->symbol = 0\n    end\n    return false'),
    # ---- save_locale_ref
    dict(id="SG1-S1 save_locale_ref: the warning text is another (KILL the user_error text)",
         file=P, targets=TS,
         old='        "Cannot save reference to <locale>(0x" *',
         new='        "Cannot load reference to <locale>(0x" *'),
    dict(id="SG1-S2 save_locale_ref: the pointer is not in the text (KILL the user_error text)",
         file=P, targets=TS,
         old='"Cannot save reference to <locale>(0x" *\n        string(_locale_word_serial(ld, aref); base=16) * ")"',
         new='"Cannot save reference to <locale>"'),
    dict(id="SG1-S3 save_locale_ref: answers true, the save goes on (KILL === false)",
         file=P, targets=TS,
         old='return PL_warningX(\n        _query_gd(ld), ld,\n        "Cannot save reference to <locale>(0x" *\n        string(_locale_word_serial(ld, aref); base=16) * ")"\n    )',
         new='return !PL_warningX(\n        _query_gd(ld), ld,\n        "Cannot save reference to <locale>(0x" *\n        string(_locale_word_serial(ld, aref); base=16) * ")"\n    )'),
    dict(id="SG1-S4 save_locale_ref: no warning is printed (KILL the user_error text)",
         file=P, targets=TS,
         old='return PL_warningX(\n        _query_gd(ld), ld,\n        "Cannot save reference to <locale>(0x" *\n        string(_locale_word_serial(ld, aref); base=16) * ")"\n    )',
         new='return false'),
    # ---- load_locale_ref
    dict(id="SG1-L1 load_locale_ref: the atom's text is another (KILL sym_text)",
         file=P, targets=TS,
         old='codeunits("<saved-locale-ref>"))',
         new='codeunits("<saved-locale>"))'),
    dict(id="SG1-L2 load_locale_ref: the length is 0, not the text's (KILL sym_text)",
         file=P, targets=TS,
         old='Vector{UInt8}(codeunits("<saved-locale-ref>"))',
         new='Vector{UInt8}(codeunits(""))'),
]
