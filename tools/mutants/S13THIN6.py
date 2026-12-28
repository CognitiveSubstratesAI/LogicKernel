# ORIGINAL: the mutant list of S13THIN6, the error context of $suspend/3 - no swipl-devel counterpart. NOTHING was run when this list was
# written. The id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN6.py
TH = "test/library/test_s13thin6_swipl.jl"
TARGETS = [TH, "test/core_lang/test_attvar_wakeup.jl"]

MUTANTS = [
    dict(id="S13THIN6-1 $suspend/3 names itself in its error, without its module (KILL S13THIN6: the rows == swipl 11.1.0, through a program)",
         file="src/pl-attvar.jl", targets=TARGETS,
         old='    return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 1, A1) ? FTRUE : FFALSE     # PL_error(NULL, 0',
         new='    return PL_error(ld, "\\$suspend", 3, "", ERR_UNINSTANTIATION, 1, A1) ? FTRUE : FFALSE     # PL_error(NULL, 0'),
]
