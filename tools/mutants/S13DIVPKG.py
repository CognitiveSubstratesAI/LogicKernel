# ORIGINAL: S13DIVPKG's mutant list - a test tool with no twin in swipl-devel.
# The line-by-line reading of the small packages' C against packages/*.
P = ["test/library/test_pcre_get_options.jl"]
TARGETS = P
MUTANTS = [
    dict(
        id='S13DIVPKG-P1 an option without its argument reads term reference 0 (KILL re_get_options: start rows)',
        file='packages/pcre/pcre4pl.jl',
        old="    if name == 0                                # an option without argument",
        new="    if false                                    # an option without argument",
        targets=P,
    ),
]
