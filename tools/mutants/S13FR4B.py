# ORIGINAL: S13FR4B's mutant list — no swipl-devel counterpart.
# tools/mutants/S13FR4B.py — the mutation battery of S13FR4B: the report of a failed `Sclose` in closeStream and do_close
# (src/os/pl-file.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cpstr_swipl.jl"]
TARGETS = T
F = "src/os/pl-file.jl"

MUTANTS = [
    # FR4B-1 (the second report of closeStream) went with its line: S__close reports (S13CLOSEN).
    dict(id="FR4B-2 a forced close leaves the exception pending (KILL the forced close testset)", file=F, targets=T,
         old="            Sclose(s, ld) < 0 && PL_clear_exception(ld)\n", new="            Sclose(s, ld)\n"),
]
