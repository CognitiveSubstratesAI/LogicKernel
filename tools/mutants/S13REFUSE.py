# ORIGINAL: S13REFUSE's mutant list: the ABI key of `--abi_version` (src/pl-init.jl), the L_SMALLINT operand of a saved clause (src/pl-qlf.jl).
# The assertions in place of refusals are held by TAB1MIN-D9 (pl-supervisor.jl) and G1GC4-C10 (pl-gctrail.jl). Format: tools/mutate_drive.py's. Written without a Julia run.
LB = "test/core_lang/test_lb7_swipl.jl"
QB = "test/core_lang/test_qlfb.jl"
TARGETS = [LB, QB]
MUTANTS = [
    dict(id="S13REFUSE-1 abi_version() puts the VM signature first (KILL: the key rows of 'giveVersionInfo (pl-init.c)')",
         file="src/pl-init.jl", targets=[LB],
         old="        PL_version_info(PL_VERSION_BUILT_IN), PL_version_info(PL_VERSION_VM)\n",
         new="        PL_version_info(PL_VERSION_VM), PL_version_info(PL_VERSION_BUILT_IN)\n"),
    dict(id="S13REFUSE-2 the L_SMALLINT operand is the bare number, not its tagged word (KILL: both L_SMALLINT rows)",
         file="src/pl-qlf.jl", targets=[QB],
         old='            push!(b.codes, endswith(String(name), "PTRINT") ? consPtrInt(v) : consInt(v))\n',
         new="            push!(b.codes, reinterpret(code, v))\n"),
]
