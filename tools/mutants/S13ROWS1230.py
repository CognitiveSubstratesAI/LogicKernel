# ORIGINAL: S13ROWS1230's mutant list (swipl-ld's SIGINT, src/swipl-ld.jl) — no swipl-devel counterpart.
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/files/test_s13rows_ldsignal.jl"]
H = ["test/files/test_swipl_ld.jl", "test/core_lang/test_ld1.jl"]
TARGETS = T + H
F = "src/swipl-ld.jl"

MUTANTS = [
    dict(id="LS-C1 SIGINT ends the process: nothing is set", file=F, targets=T,
         old='    Base.exit_on_sigint(false)\n', new=''),
    dict(id="LS-S1 an interrupt while a command runs ends the run", file=F, targets=T,
         old='            e isa InterruptException || rethrow()\n', new='            rethrow()\n'),
    dict(id="LS-M1 plld_main does not give an interrupt to caught_signal", file=F, targets=T,
         old='        if e isa InterruptException\n', new='        if e isa OutOfMemoryError\n'),
]
