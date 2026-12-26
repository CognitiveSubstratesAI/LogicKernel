# ORIGINAL: S13CIFIX16's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX16.py: the source repairs of the step S13CIFIX16 (red rows of the third CI run of the joined tree: test/db, test/files).
# Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# The read of a stream open for writing only shows when the test's standard output is a pipe (CI's is).
TL = ["test/db/test_thread_local_off_swipl.jl"]
IRI = ["test/files/test_iri_open_swipl.jl"]
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TARGETS = [*TL, *IRI, *ROWS]

MUTANTS = [
    dict(id="S13CIFIX16-1 _impl_any_defined without the instances' vector (KILL tl23)",
         file="src/pl-proc.jl", targets=TL,
         old="def.impl_clauses.first_clause !== nothing ||\n    def.local_ !== nothing\n",
         new="def.impl_clauses.first_clause !== nothing\n"),
    dict(id="S13CIFIX16-2 the read of a pipe open for writing only goes on to Julia (KILL t13)",
         file="src/os/pl-stream.jl", targets=ROWS,
         old="io.status == Base.StatusOpen && !isreadable(io)", new="false"),
]
