# ORIGINAL: LEFTROWS16's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS16.py — the mutation battery of the functions LEFTROWS16 added: src/pl-modul.jl (cleanupModules!, empty_module,
# unallocModuleSymbol) and src/pl-init.jl (PL_set_resource_db_mem, findRelHome, getVarFromStream, loadStateOptions). Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as CLAPROC2U.py): `id`, `file`, `old`
# (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Each id names the testset of test/core_lang/test_leftrows16.jl that
# kills it (KILL). Verdicts: written by the battery, not yet run. The `old` strings are code-only substrings (no trailing comment: fmt
# re-aligns those), each counted once in its file by tools run at write time (no Julia was run by the coding agent).
# TARGETS (audit D-0238): every test file that exercises the mutated code. None of the new functions has a caller in src/ but its own rows
# of the new test file (cleanupModules! and the hooks are called by nothing; the pl-init functions are not wired into PL_initialise!), so
# the new test file is the only one.
TARGETS = ["test/core_lang/test_leftrows16.jl"]
M = "src/pl-modul.jl"
I = "src/pl-init.jl"
MUTANTS = [
    # pl-modul.c: cleanupModules, empty_module, unallocModuleSymbol
    dict(id="LEFTROWS16-M1 cleanupModules! destroys only an empty table (KILL `cleanupModules`)",
         file=M, targets=TARGETS,
         old="    if !isempty(t.modules)",
         new="    if isempty(t.modules)"),
    dict(id="LEFTROWS16-M2 cleanupModules! keeps the name index (KILL `cleanupModules`, the names row)",
         file=M, targets=TARGETS,
         old="        empty!(t.names)\n",
         new="        nothing\n"),
    dict(id="LEFTROWS16-M3 cleanupModules! keeps the module vector (KILL `cleanupModules`)",
         file=M, targets=TARGETS,
         old="        mods = copy(t.modules)\n        empty!(t.modules)",
         new="        mods = copy(t.modules)\n        nothing"),
    dict(id="LEFTROWS16-M4 cleanupModules! frees through the live vector, which it has emptied: no module is freed (KILL `cleanupModules`)",
         file=M, targets=TARGETS,
         old="        mods = copy(t.modules)",
         new="        mods = t.modules"),
    dict(id="LEFTROWS16-M5 cleanupModules! frees the first module only (KILL `cleanupModules`)",
         file=M, targets=TARGETS,
         old="        for m in mods\n            empty_module(gd, ld, m)",
         new="        for m in mods[1:1]\n            empty_module(gd, ld, m)"),
    dict(id="LEFTROWS16-M6 empty_module frees nothing (KILL `cleanupModules` and `unallocModuleSymbol and empty_module`)",
         file=M, targets=TARGETS,
         old="    unallocModule(gd, ld, m)\n    return nothing\nend\n\n# PORT: pl-modul.c cleanupModules as",
         new="    return nothing\nend\n\n# PORT: pl-modul.c cleanupModules as"),
    dict(id="LEFTROWS16-M7 unallocModuleSymbol frees nothing (KILL `unallocModuleSymbol and empty_module`)",
         file=M, targets=TARGETS,
         old="    unallocModule(gd, ld, m)\n    return nothing\nend\n\n# PORT: pl-modul.c empty_module",
         new="    return nothing\nend\n\n# PORT: pl-modul.c empty_module"),
]
