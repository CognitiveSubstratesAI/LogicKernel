# ORIGINAL: LEFTROWS20's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS20.py — the mutation battery of the ports LEFTROWS20 added: the pl-text.c functions PL_unify_text_units,
# PL_text_unit_offset, PL_promote_text, PL_demote_text, textToString (src/os/pl-text.jl) and the further pieces listed in
# evidence/LEFTROWS20/state.md. Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's
# (as LEFTROWS11.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Each id names the testset of
# test/core_lang/test_leftrows20.jl that kills it (KILL). Verdicts: written by the battery, not yet run.
# TARGETS (audit D-0238): every test file that exercises the mutated code. None of the mutated functions has a caller in src/ (PL_promote_text,
# PL_demote_text, textToString, PL_text_unit_offset and PL_unify_text_units are named in comments only); a non-recursive grep of test/,
# test/core_lang, test/db, test/core_text, test/files, test/foreign for their names finds test/static_analysis_manifest.jl (a type row, not a
# run) and the new test file only, so the new test file is the only one.
TARGETS = ["test/core_lang/test_leftrows20.jl"]
F = "src/os/pl-text.jl"
MUTANTS = [
    # PL_unify_text_units
    dict(id="LEFTROWS20-U1 PL_unify_text_units rejects a range that ends exactly at the end (KILL `PL_unify_text_units`)",
         file=F, targets=TARGETS,
         old="    offset + len > text.length && return false\n",
         new="    offset + len >= text.length && return false\n"),
    dict(id="LEFTROWS20-U2 PL_unify_text_units accepts a range one past the end (KILL `PL_unify_text_units`)",
         file=F, targets=TARGETS,
         old="    offset + len > text.length && return false\n",
         new="    offset + len > text.length + 1 && return false\n"),
    dict(id="LEFTROWS20-U3 PL_unify_text_units starts one unit late (KILL `PL_unify_text_units`)",
         file=F, targets=TARGETS,
         old="return unify_text_between(ld, term, text, offset, offset + len, type)",
         new="return unify_text_between(ld, term, text, offset + 1, offset + len, type)"),
    dict(id="LEFTROWS20-U4 PL_unify_text_units ends one unit early (KILL `PL_unify_text_units`)",
         file=F, targets=TARGETS,
         old="return unify_text_between(ld, term, text, offset, offset + len, type)",
         new="return unify_text_between(ld, term, text, offset, offset + len - 1, type)"),
    dict(id="LEFTROWS20-U5 PL_unify_text_units lets a negative offset through (KILL `PL_unify_text_units`)",
         file=F, targets=TARGETS,
         old="    (offset < 0 || len < 0) && return false\n",
         new=""),
    # PL_text_unit_offset
    dict(id="LEFTROWS20-O1 PL_text_unit_offset answers 0 beyond the end (KILL `PL_text_unit_offset`)",
         file=F, targets=TARGETS,
         old="    p < 0 && return -1                                          # if ( !p ) return (size_t)-1\n",
         new="    p < 0 && return 0\n"),
    dict(id="LEFTROWS20-O2 PL_text_unit_offset answers the index in bytes for a wide text (KILL `PL_text_unit_offset`)",
         file=F, targets=TARGETS,
         old="    p < 0 && return -1                                          # if ( !p ) return (size_t)-1\n    return p\n",
         new="    p < 0 && return -1\n    return text.encoding === ENC_WCHAR ? 4 * p : p\n"),
    # (the PL_promote_text, PL_demote_text and textToString rows of this lane are dropped: TEXTGAP1 owns those three names, see its list)
    # PL_save_text, PL_from_stack_text
    dict(id="LEFTROWS20-V1 PL_save_text fails (KILL `PL_free_text, PL_save_text, PL_from_stack_text`)",
         file=F, targets=TARGETS,
         old='        text.storage = PL_CHARS_STACK\n    end\n    return true\nend\n\n# ORIGINAL: whether upstream holds',
         new='        text.storage = PL_CHARS_STACK\n    end\n    return false\nend\n\n# ORIGINAL: whether upstream holds'),
    dict(id="LEFTROWS20-V2 PL_from_stack_text fails (KILL `PL_free_text, PL_save_text, PL_from_stack_text`)",
         file=F, targets=TARGETS,
         old='            text.storage = PL_CHARS_STACK\n        end\n    end\n    return true\nend\n\n# PORT: pl-text.c utf16_text_length',
         new='            text.storage = PL_CHARS_STACK\n        end\n    end\n    return false\nend\n\n# PORT: pl-text.c utf16_text_length'),
]
