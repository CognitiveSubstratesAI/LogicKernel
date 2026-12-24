# ORIGINAL: S13CIFIX4's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX4.py: the source repairs of the steps S13CIFIX2..4 after CI run 51618024506: the two delay lists counted with skip_list
# (src/pl-tabling.jl update_delay_list_any), the engine handed to the canonicalisation of a string (src/os/pl-text.jl unify_text), and the
# symbol of a text atom that a blob's load hook makes (src/pl-qlf.jl getBlob, _qlf_record_atom!).
# Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code; the tabling files are TB4's.
TABLING = [
    "test/core_lang/test_g1gc_safe_points.jl",
    "test/core_lang/test_g1d_swipl.jl",
    "test/core_lang/test_s13tab7_wb.jl",
    "test/core_lang/test_tabling_wfs_swipl.jl",
    "test/core_lang/test_tabling_variant_swipl.jl",
    "test/core_lang/test_tabling_answers_swipl.jl",
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_min_swipl.jl",
    "test/core_lang/test_tabling_state_swipl.jl",
    "test/core_lang/test_tabling_tb4rows_swipl.jl",
    "test/core_lang/test_tabling_tb4rows2_swipl.jl",
    "test/core_lang/test_tabling_tb4_tb5_swipl.jl",
    "test/core_lang/test_tabling_tb5rows_swipl.jl",
    "test/core_lang/test_tabling_abolish_bulk_upstream_swipl.jl",
    "test/core_lang/test_tabling_abolish_delay_deps_upstream_swipl.jl",
    "test/core_lang/test_tabling_abolish_depending_table_upstream_swipl.jl",
    "test/core_lang/test_tabling_delay_after_simplify_upstream_swipl.jl",
    "test/core_lang/test_tabling_reeval_upstream_swipl.jl",
    "test/core_lang/test_tabling_reeval_wfs_upstream_swipl.jl",
    "test/core_lang/test_tabling_simplify_completed_upstream_swipl.jl",
    "test/core_lang/test_tabling_wfs_upstream_swipl.jl",
]
TEXT = [
    "test/core_lang/test_s13bufring.jl",
    "test/core_lang/test_s13albuf.jl",
    "test/core_lang/test_buf1_swipl.jl",
    "test/core_lang/test_leftrows20.jl",
    "test/core_lang/test_string_swipl.jl",
    "test/core_text/test_text_promote_demote.jl",
    "test/core_text/test_s13divstr7_swipl.jl",
    "test/core_text/test_atom_text_swipl.jl",
]
QLF = [
    "test/core_lang/test_blobqlf_s13dg.jl",
    "test/core_lang/test_qlfb.jl",
    "test/core_lang/test_qlfb_save.jl",
    "test/core_lang/test_qlfb_save2.jl",
    "test/core_lang/test_qlfb9_load.jl",
    "test/core_lang/test_blobhooks_leftrows17.jl",
]
TARGETS = TABLING + TEXT + QLF
B = "src/pl-tabling.jl"
X = "src/os/pl-text.jl"
Q = "src/pl-qlf.jl"
MUTANTS = [
    dict(id="S13CIFIX4-1 update_delay_list_any: PL_skip_list counts the delays, its handles reset after each row",
         file=B, targets=TABLING,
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
    dict(id="S13CIFIX4-5 getBlob: a wide atom read has no symbol (KILL the module part with blobs: dg_w/1; the wide-atom testset)",
         file=Q, targets=QLF,
         old="        elseif atom.type == ucs_atom\n",
         new="        elseif false\n"),
    dict(id="S13CIFIX4-6 getBlob: a wide atom's symbol is made of its bytes (KILL the wide-atom testset: sym_text)",
         file=Q, targets=QLF,
         old="                ld, a, Vector{UInt32}(reinterpret(UInt32, atom.name[1:(atom.length)]))\n",
         new="                ld, a, atom.name[1:(atom.length)]\n"),
]
