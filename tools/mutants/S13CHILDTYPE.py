# ORIGINAL: S13CHILDTYPE's mutant list, no swipl-devel counterpart. NOT RUN.
"""Mutants of the check that a program a package test starts runs on the reference term type (test/library/pk_tests_runner.jl)."""

TARGETS = ["test/library/test_s13rows12_pk_wb.jl"]
P = "test/library/pk_tests_runner.jl"

MUTANTS = [
    dict(id="S13CHILDTYPE-1 the child starts on alt (KILL the type row of test_desktop.pl)", file=P,
         targets=TARGETS, old="export LOGICKERNEL_TERM=reference", new="export LOGICKERNEL_TERM=alt"),
    dict(id="S13CHILDTYPE-2 the child does not say its type (KILL the row of test_desktop.pl that wants an answer)", file=P,
         targets=TARGETS, old='open(io -> println(io, nameof(T)), ARGS[1] * ".type", "a")\n', new=""),
]
