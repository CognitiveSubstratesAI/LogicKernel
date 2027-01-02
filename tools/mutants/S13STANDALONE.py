# ORIGINAL: S13STANDALONE's mutant list — no swipl-devel counterpart.
# tools/mutants/S13STANDALONE.py — a fault for each place that makes a stand-alone saved state a program that starts.
TG = ["test/core_lang/test_s13standalone_swipl.jl"]
TARGETS = TG
I = "src/pl-init.jl"
M = "src/pl-main.jl"

MUTANTS = [
    dict(id="S13STANDALONE-1 the program does not open its own file", file=I, targets=TG,
         old="        gd.resources_DB = zip_open_archive(ld, exe, RC_RDONLY)\n",
         new="        gd.resources_DB = nothing\n"),
    dict(id="S13STANDALONE-2 a program with a state gets the database with a program", file=I, targets=TG,
         old="    carried && return setupProlog(T, false)\n",
         new="    carried && false && return setupProlog(T, false)\n"),
    dict(id="S13STANDALONE-3 the flag executable stays bin/swipl, which holds no folder", file=M, targets=TG,
         old="    return samefile(executable, script) ? header : executable\n",
         new="    return executable\n"),
    dict(id="S13STANDALONE-4 a zip at the end of the program is not seen", file=I, targets=TG,
         old="        findlast(b\"PK\\x05\\x06\", read(io)) !== nothing\n",
         new="        findlast(b\"PK\\x05\\x06\", read(io)) === false\n"),
]

# The targets start the kernel in processes of their own: without the precompile workload each compiles what it runs, past the
# tests' time limits, and the starting run ends red.
for row in MUTANTS:
    row["workload"] = "on"
