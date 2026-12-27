# ORIGINAL: S13RDFROWS's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RDFROWS.py — Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no verdict yet.
T = ["test/library/test_s13rdfrows_wb.jl"]
M = ["test/library/test_s13rdf28_wb.jl"]
TARGETS = T + M
D = "packages/semweb/"

MUTANTS = [
    dict(id="ROWS-1 a cached expansion is not used", file=D + "error.jl", targets=T,
         old="        uri != 0 && return uri\n", new=""),
    dict(id="ROWS-2 an expansion is not cached", file=D + "error.jl", targets=T,
         old="            cache_expansion(ld, db.prefix_caches, alias, loc, uri)\n", new=""),
    dict(id="ROWS-3 an empty expansion is an IRI", file=D + "error.jl", targets=T,
         old="        if uri != 0\n", new="        if true\n"),
    dict(id="ROWS-4 get_iri_ex names another type", file=D + "error.jl", targets=T,
         old='PL_type_error(ld, "iri", t)', new='PL_type_error(ld, "atom", t)'),
    dict(id="ROWS-5 a variable is no resource", file=D + "error.jl", targets=T,
         old="    PL_is_variable(ld, t) && return word(0)\n    uri = get_prefixed_iri",
         new="    uri = get_prefixed_iri"),
    dict(id="ROWS-6 a literal is a type error", file=D + "error.jl", targets=T,
         old="    is_literal(ld, t) && return nothing                         # fail",
         new="    # fail"),
    dict(id="ROWS-7 the second round hashes the text's length", file=D + "rdf_db_save.jl", targets=M,
         old="        s = digest\n        len = 16\n", new="        s = digest\n"),
    dict(id="ROWS-8 zero times is accepted", file=D + "rdf_db_save.jl", targets=M,
         old="    if n < 1\n        PL_domain_error(ld, \"positive_integer\"",
         new="    if n < 0\n        PL_domain_error(ld, \"positive_integer\""),
]
