# S13CIFIX23's mutant list: the signal masks of a stack collection, and the NUMBER default dtd2pl prints.
TARGETS = [
    "test/core_lang/test_s13divgc_wb.jl",
    "test/core_lang/test_zero_exports.jl",
    "test/library/test_s13sgmltool_dtd2pl.jl",
]

MUTANTS = [
    dict(id="S13CIFIX23-1 a collection makes its own mask record (KILL poly_10 allocates nothing)",
         file="src/pl-gcdriver.jl", targets=TARGETS[1:2],
         old="    saved_sigmask = ld.gc.saved_sigmask\n",
         new="    saved_sigmask = Ref(SigSet())\n"),
    dict(id="S13CIFIX23-2 the engine's memo of the signals to block is empty (KILL the masks of a collection)",
         file="src/pl-global.jl", targets=TARGETS[0:1],
         old="    allSignalMask(all_sigmask)\n",
         new=""),
    dict(id="S13CIFIX23-3 the fatal error report leaves the collection's mask (KILL the masks of a collection)",
         file="src/pl-init.jl", targets=TARGETS[0:1],
         old="        unblockSignals(ld.gc.saved_sigmask)\n",
         new=""),
    dict(id="S13CIFIX23-4 dtd2pl prints the number field of a NUMBER default (KILL dtd2pl)",
         file="packages/sgml/prolog.jl", targets=TARGETS[2:3],
         old="name === nothing ? at.att_def_number : _sgml_address(name)",
         new="at.att_def_number"),
]
