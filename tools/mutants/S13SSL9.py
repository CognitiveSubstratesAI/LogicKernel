# ORIGINAL: S13SSL9's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSL9.py — the mutation battery of S13SSL9 (packages/ssl/ssl4pl_preds.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ssl9_wb.jl"]
TARGETS = T
R = "packages/ssl/ssl4pl_preds.jl"

MUTANTS = [
    dict(id="SSL9-1 a connection without streams has a file number", file=R, targets=T,
         old='        return -1\n    elseif action',
         new='        return 0\n    elseif action'),
    dict(id="SSL9-2 setting the encoding fails", file=R, targets=T,
         old='action == SIO_SETENCODING || ',
         new=''),
    dict(id="SSL9-3 the first close ends the connection", file=R, targets=T,
         old='instance.close_needed == 0 && return',
         new='instance.close_needed == 1 && return'),
    dict(id="SSL9-4 a list file that does not open is skipped", file=R, targets=T,
         old='PL_existence_error(ld, "file", list_head)\n                return nothing',
         new='continue'),
    dict(id="SSL9-5 a level that is no integer succeeds", file=R, targets=T,
         old='l === nothing && return FFALSE',
         new='l === nothing && return FTRUE'),
]
