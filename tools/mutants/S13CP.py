# ORIGINAL: S13CP's mutant list — the code is pl-thread.c copy_local_data's `encoding` line.
# tools/mutants/S13CP.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's. Killed by
# test/core_lang/test_thr_t3_class_a_swipl.jl. Verdicts: written, not yet run.
TARGETS = ["test/core_lang/test_thr_t3_class_a_swipl.jl"]
P = "src/pl-thread.jl"
MUTANTS = [
    dict(id="S13CP-1 copy_local_data! does not copy encoding (KILL r06)", file=P,
         old="    ldnew.encoding = ldold.encoding                 # ldnew->encoding = ldold->encoding;\n",
         new=""),
]
