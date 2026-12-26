# ORIGINAL: S13CIFIX4's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX4.py: the source repairs of the steps S13CIFIX2..4 after CI run 51618024506: the two delay lists counted with skip_list
# (src/pl-tabling.jl update_delay_list_any), the engine handed to the canonicalisation of a string (src/os/pl-text.jl unify_text), and the
# symbol of a text atom that a blob's load hook makes (src/pl-qlf.jl getBlob, _qlf_record_atom!).
# Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS: the files that caught the rows on the twelfth upload (run 51893836685); its baseline ran the 35 files that reach the mutated code
# and was cut after 100 minutes.
TABLING = ["test/core_lang/test_g1gc_safe_points.jl"]
TEXT = ["test/core_lang/test_s13bufring.jl"]
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TARGETS = TABLING + TEXT + ROWS
B = "src/pl-tabling.jl"
X = "src/os/pl-text.jl"
Q = "src/pl-qlf.jl"
MUTANTS = [
    dict(id="S13CIFIX4-1 update_delay_list_any: PL_skip_list counts the delays, its handles reset after each row (KILL ROWS)",
         file=B, targets=ROWS,
         old="        count, k, w, _ = skip_list_cells(ld, -(delays + 1))     # count = skip_list(ldlp, &tail)\n",
         new="        _, count = PL_skip_list(ld, delays)\n        k, w = DU_WORD, ld.atom_nil_w\n"),
    dict(id="S13CIFIX4-2 update_delay_list_any: the delays of the answer never end in [] (KILL each conditional answer: type_error(delay_list, _))",
         file=B, targets=TABLING,
         old="        (k == DU_WORD && w == ld.atom_nil_w) ||                 # !isNil(*tail)\n",
         new="        false ||\n"),
    dict(id="S13CIFIX4-3 update_delay_list_any: the global delay list never ends in [] (KILL each conditional answer: type_error(delay_list, _))",
         file=B, targets=TABLING,
         old="        (k == DU_WORD && w == ld.atom_nil_w) ||\n",
         new="        false ||\n"),
    dict(id="S13CIFIX4-4 unify_text: a string's text is canonicalised without the engine (KILL dm_ss, dm_ss1, dm_split, dm_split3: no string buffer)",
         file=X, targets=TEXT,
         old="        rc = PL_canonicalise_text(text, ld)\n        rc == 1 || return text_error(ld, rc)\n        w = textToString(ld, text)",
         new="        rc = PL_canonicalise_text(text)\n        rc == 1 || return text_error(ld, rc)\n        w = textToString(ld, text)"),
    # S13CIFIX4-5 and -6 (a wide atom read has no symbol, or one of its bytes) are S13CIFIX29-1 now: one line records every type's symbol.
]
