# ORIGINAL: S13TURTLE5's mutant list — no swipl-devel counterpart.
# tools/mutants/S13TURTLE5.py — the repairs of the rdf_db and turtle ports. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
W2 = "test/library/test_s13rdf2_wb.jl"
P = "test/library/test_s13plt_semweb.jl"
R = "test/library/test_s13turtle5_swipl.jl"
TTL = [R, "test/library/test_s13ttl_swipl.jl", "test/library/test_s13ttl2_wb.jl", "test/library/test_s13ttl3_wb.jl",
       "test/library/test_s13mutl_wb.jl", P]
TARGETS = [W2] + TTL
D = "packages/semweb/"

MUTANTS = [
    dict(id="TURTLE5-1 first_atom takes no reference (KILL first_atom answers with a reference)", file=D + "atom.jl",
         targets=[W2, P],
         old="    PL_register_atom(ld.atoms, first, ld)                       # PL_new_atom_wchars' reference; free_search_state gives it up\n",
         new=""),
    dict(id="TURTLE5-2 the column of an error counts from 1 (KILL bad_echar)", file=D + "turtle.jl", targets=TTL,
         old="            linepos -= 1\n", new="            linepos -= 0\n"),
    dict(id="TURTLE5-3 the character of an error counts from 1 (KILL bad_echar)", file=D + "turtle.jl", targets=TTL,
         old="            charno -= 1\n", new="            charno -= 0\n"),
    dict(id="TURTLE5-4 /../ at the start of a relative path stays (KILL iri_dots)", file=D + "turtle.jl", targets=TTL,
         old="                                o = save_buf[savep]\n", new="                                nothing\n"),
    dict(id="TURTLE5-5 a comma is no place to go on after an error (KILL recover_object)", file=D + "turtle.jl", targets=TTL,
         old="(ts.current_char == Int(',') && ts.recover == R_OBJLIST)", new="false"),
]
