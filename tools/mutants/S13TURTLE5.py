# ORIGINAL: S13TURTLE5's mutant list — no swipl-devel counterpart.
# tools/mutants/S13TURTLE5.py — the repairs of the rdf_db and turtle ports. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
W2 = "test/library/test_s13rdf2_wb.jl"
P = "test/library/test_s13plt_semweb.jl"
TARGETS = [W2, P]
D = "packages/semweb/"

MUTANTS = [
    dict(id="TURTLE5-1 first_atom takes no reference (KILL first_atom answers with a reference)", file=D + "atom.jl",
         targets=TARGETS,
         old="    PL_register_atom(ld.atoms, first)                           # PL_new_atom_wchars' reference; free_search_state gives it up\n",
         new=""),
]
