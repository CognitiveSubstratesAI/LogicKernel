# ORIGINAL: S13FF1's mutant list - a test tool with no twin in swipl-devel.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# Aimed by test/core_lang/test_module_swipl.jl, the table testset: system's code_size counts `$c_call_prolog`.
T = ["test/core_lang/test_module_swipl.jl"]
TARGETS = sorted(set(T + ["test/core_lang/test_blobqlf_s13dg.jl"]))


def m(id, old, new, file, targets=None, **kw):
    return dict(id=id, file=file, targets=targets or T, old=old, new=new, **kw)


MUTANTS = [
    m(
        "S13FF1-1",
        "    ATOMIC_ADD(system, Val(:code_size), SIZEOF_PROC)     # upstream makes it",
        "    system.code_size += 0               # upstream makes it",
        "src/pl-setup.jl",
    ),
    m(
        "S13FF1-2 initForeign is not called: ucs_text is unknown until the first wide atom",
        "    initForeign(atoms)\n    setAtomSymbol!(\n        syms,\n        indexAtom(_blob_registration(atoms, ucs_atom).atom_name),\n"
        "        mk_sym(T, :ucs_text)\n    )   #",
        "    #",
        "src/pl-setup.jl",
        ["test/core_lang/test_blobqlf_s13dg.jl"],
    ),
    m(
        "S13FF1-3 the atom ucs_text gets another symbol",
        "        mk_sym(T, :ucs_text)\n",
        "        mk_sym(T, :zipper)\n",
        "src/pl-setup.jl",
        ["test/core_lang/test_blobqlf_s13dg.jl"],
    ),
]
