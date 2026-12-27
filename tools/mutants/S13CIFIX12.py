# ORIGINAL: S13CIFIX12's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX12.py: the source repairs of the step S13CIFIX12 (the red rows of the third CI run of the joined tree, without
# test/core_lang). Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code.
RDF = ["test/library/test_s13rdf27_install.jl", "test/library/test_s13divsem_debug_swipl.jl", "test/library/test_s13mutl_wb.jl"]
TARGETS = [*RDF]

MUTANTS = [
    dict(id="S13CIFIX12-1 rdf_assert/3: no varargs flag (KILL every static extension's entry has the varargs flag)",
         file="packages/semweb/rdf_db_install.jl", targets=RDF,
         old='PL_extension("rdf_assert", 3, rdf_assert3_va, PL_FA_VARARGS)',
         new='PL_extension("rdf_assert", 3, rdf_assert3_va, 0x00)'),
    dict(id="S13CIFIX12-2 rdf_assert/3: the object is the predicate (KILL the messages of the RDF database's debug support)",
         file="packages/semweb/rdf_db_install.jl", targets=RDF,
         old="= rdf_assert3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)",
         new="= rdf_assert3(ld, PL__t0, PL__t0 + 1, PL__t0 + 1)"),
]
