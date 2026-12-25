# ORIGINAL: S13SEM6's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SEM6.py — atom references in the packages' ports. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
W2 = "test/library/test_s13rdf2_wb.jl"
CPP = "test/library/test_s13cppx_ffi.jl"
PFX = [W2, "test/library/test_s13rdfrows_wb.jl", "test/library/test_s13rdf5_wb.jl", "test/library/test_s13plt_semweb.jl"]
TARGETS = PFX + [CPP]
D = "packages/"

MUTANTS = [
    dict(id="SEM6-1 expand_prefix takes no reference (KILL expand_prefix answers with a reference)", file=D + "semweb/rdf_db.jl",
         targets=PFX,
         old="            PL_register_atom(ld.atoms, uri)                     # PL_new_atom_nchars' reference\n", new=""),
    dict(id="SEM6-2 the wide IRI has no reference (KILL expand_prefix answers with a reference)", file=D + "semweb/rdf_db.jl",
         targets=PFX,
         old="            PL_register_atom(ld.atoms, uri)                     # PL_new_atom_wchars' reference\n", new=""),
    dict(id="SEM6-3 xsd:double is counted at each search (KILL the type xsd:double)", file=D + "semweb/rdf_db_cursor.jl",
         targets=[W2, PFX[3]],
         old="    if ATOM_REF_COUNT(@atomic atomValue(ld.atoms, a).references) == 0\n", new="    if true\n"),
    dict(id="SEM6-4 the atom of a wide text has no reference (KILL PlAtom has a reference)", file=D + "cpp/SWI-cpp2.jl",
         targets=[CPP],
         old="    PL_register_atom(ld, a)                                 # PL_new_atom_wchars' reference; PL_new_atom_mbchars leaves its own\n",
         new=""),
]
