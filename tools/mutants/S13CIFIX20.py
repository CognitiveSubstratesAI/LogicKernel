# S13CIFIX20's mutant list: the atoms rdf/3 answers with (S13CIFIX20-1 went with the predicate it changed, S13RULE1G).
TARGETS = [
    "test/library/test_s13janus11_wb.jl",
    "test/library/test_s13plt_janus.jl",
    "test/library/test_s13rdf32_swipl.jl",
    "test/library/test_s13ttl_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
]

MUTANTS = [
    dict(id="S13CIFIX20-2 the predicate of a triple is answered as its subject (KILL rdf32, ttl)",
         file="packages/semweb/rdf_db_args.jl", targets=TARGETS[2:4],
         old="        rc = pred == 0 || PL_unify_atom(ld, pred, _atom_value(ld, p.name))\n",
         new="        rc = pred == 0 || PL_unify_atom(ld, pred, _atom_value(ld, ID_ATOM(t.subject_id)))\n"),
]
