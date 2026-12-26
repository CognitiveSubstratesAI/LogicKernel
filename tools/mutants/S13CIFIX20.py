# S13CIFIX20's mutant list: use_foreign_library/2 for a static extension, and the atoms rdf/3 answers with.
TARGETS = [
    "test/library/test_s13janus11_wb.jl",
    "test/library/test_s13plt_janus.jl",
    "test/library/test_s13rdf32_swipl.jl",
    "test/library/test_s13ttl_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
    "test/core_lang/test_s13rows12_wb.jl",
]

MUTANTS = [
    dict(id="S13CIFIX20-1 use_foreign_library/2 fails without loading (KILL the janus files)",
         file="src/pl-load.jl", targets=TARGETS[5:6],
         old="    return rc ? FTRUE : FFALSE\nend\n\n# PORT: pl-load.c BeginPredDefs as PL_predicates_from_load\n",
         new="    return rc ? FFALSE : FFALSE\nend\n\n# PORT: pl-load.c BeginPredDefs as PL_predicates_from_load\n"),
    dict(id="S13CIFIX20-2 the predicate of a triple is answered as its subject (KILL rdf32, ttl)",
         file="packages/semweb/rdf_db_args.jl", targets=TARGETS[2:4],
         old="        rc = pred == 0 || PL_unify_atom(ld, pred, _atom_value(ld, p.name))\n",
         new="        rc = pred == 0 || PL_unify_atom(ld, pred, _atom_value(ld, ID_ATOM(t.subject_id)))\n"),
]
