# ORIGINAL: S13START's mutant list, no swipl-devel counterpart. NOT RUN.
"""Mutants of the start of the kernel with all packages: a static extension's code is compiled when it is used."""

TARGETS = ["test/core_lang/test_trace1e_registration.jl"]
X = "src/pl-ext.jl"

MUTANTS = [
    dict(id="START-1 the first static extension's leaf is static again (KILL the dispatch tree testset)", file=X, targets=TARGETS,
         old="    if k > _N_BUILTIN_VA\n        :(return Base.invokelatest", new="    if k > _N_BUILTIN_VA + 1\n        :(return Base.invokelatest"),
    dict(id="START-2 the last built-in's leaf is dynamic (KILL the dispatch tree testset)", file=X, targets=TARGETS,
         old="    if k > _N_BUILTIN_VA\n        :(return Base.invokelatest", new="    if k >= _N_BUILTIN_VA\n        :(return Base.invokelatest"),
]
