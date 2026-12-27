# ORIGINAL: S13ODPLT's mutant list: no swipl-devel counterpart.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# TARGETS (D-0238): py_obj_to_atom is reached by the janus files; only test_s13janus11_wb.jl reads a name atom's count.
# Verdicts: written for the battery, not yet run (NOT RUN).
TARGETS = ["test/library/test_s13janus11_wb.jl", "test/library/test_s13odplt_wb.jl"]
JANUS = ["test/library/test_s13janus11_wb.jl"]
BLOB = ["test/library/test_s13odplt_wb.jl"]
MUTANTS = [
    dict(id="S13ODPLT-1 py_obj_to_atom: the name atom is not the text's (KILL: the name atoms of swipl.call)",
         file="packages/swipy/mod_swipl.jl", targets=JANUS,
         old="        a = PL_new_atom_wchars(ld, Int(len[]), text)",
         new="        a = PL_new_atom_wchars(ld, Int(len[]) - 1, text)"),
    dict(id="S13ODPLT-2 the snapshot's `write` slot is not installed (KILL: a package blob's write hook)",
         file="packages/semweb/snapshot.jl", targets=BLOB,
         old="    write_snapshot, nothing, nothing, nothing\n",
         new="    nothing, nothing, nothing, nothing\n"),
    dict(id="S13ODPLT-3 writeAtom: the type's hook is not called (KILL: a package blob's write hook)",
         file="src/pl-write.jl", targets=BLOB,
         old="        if hook !== nothing                         # atom->type->write\n",
         new="        if false\n"),
]
