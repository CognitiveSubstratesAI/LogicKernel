# ORIGINAL: S13CIFIX9's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX9.py: the source repair of the step S13CIFIX9 (the files the second CI run of the joined tree never started): rdf_md5/2 with an
# unbound graph reads the size of the graph table atomically (packages/semweb/rdf_db_save.jl).
# Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code.
RDF = ["test/library/test_s13rdf28_wb.jl"]
TARGETS = RDF

MUTANTS = [
    dict(id="S13CIFIX9-1 rdf_md5: no graph is summed (KILL the files of swipl: rdf_md5(-, X))",
         file="packages/semweb/rdf_db_save.jl", targets=RDF,
         old="    for i in 0:((@atomic db.graphs.bucket_count) - 1)\n",
         new="    for i in 0:-1\n"),
]
