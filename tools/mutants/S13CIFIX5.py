# ORIGINAL: S13CIFIX5's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX5.py: the source repairs of the step: the answer the count restraint generalises may be a frame argument
# (src/pl-tabling.jl generalise_answer_substitution).
# Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code.
RESTRAINT = [
    "test/core_lang/test_tabling_sdg_swipl.jl",
    "test/core_lang/test_s13trierows5_wb.jl",
    "test/core_lang/test_tabling_restraint_wb_swipl.jl",
    "test/core_lang/test_tabling_tb8rows_swipl.jl",
]
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TARGETS = [*RESTRAINT, *ROWS]
B = "src/pl-tabling.jl"
MUTANTS = [
    dict(id="S13CIFIX5-1 generalise_answer_substitution: the test checks the handle (KILL trierows5 bounded_rationality: the call ends the process)",
         file=B, targets=ROWS,
         old="    if _isTerm_p(ld, spec)                          # isTerm(*p)\n        na = PL_get_name_arity(ld, spec)\n",
         new="    if PL_is_compound(ld, spec)\n        na = PL_get_name_arity(ld, spec)\n"),
]
