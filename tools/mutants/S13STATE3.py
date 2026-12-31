# ORIGINAL: S13STATE3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13STATE3.py — a fault for each place upstream's three saved state units pass through on the command line.
TG = ["test/core_lang/test_s13state3_saved_states.jl"]
TARGETS = TG
I = "src/pl-init.jl"

MUTANTS = [
    dict(id="S13STATE3-1 -o does not name the state", file=I, targets=TG,
         old="                o.compileOut = String(argv0[k])\n",
         new="                o.compileOut = \"a.out\"\n"),
    dict(id="S13STATE3-2 -c does not compile", file=I, targets=TG,
         old="                o.compile = true\n",
         new="                o.compile = false\n"),
]
