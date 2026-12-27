# ORIGINAL: S13CIFIX36's mutant list, no swipl-devel counterpart. NOT RUN.
"""Mutants of S13CIFIX36: how the answers of the JVM probe are read (test/library/jpl_test_classes.jl)."""

TARGETS = ["test/foreign/test_jpl_thread_probe.jl"]
P = "test/library/jpl_test_classes.jl"

MUTANTS = [
    dict(id="S13CIFIX36-1 every task must be refused (KILL the row with one refusal)", file=P, targets=TARGETS,
         old="    return any(!=(0), tasks) &&", new="    return all(!=(0), tasks) &&"),
    dict(id="S13CIFIX36-2 the root task's answer is not read (KILL the row where nothing attaches)", file=P, targets=TARGETS,
         old='           jpl_attach_answers(own, "root") == [0] &&\n', new=""),
    dict(id="S13CIFIX36-3 a second run that did not come so far counts (KILL the row with an empty second run)", file=P,
         targets=TARGETS, old="           !isempty(copies) &&\n", new=""),
    dict(id="S13CIFIX36-4 one attach with copied stacks is enough (KILL the row where a copied one fails)", file=P,
         targets=TARGETS, old="           all(==(0), copies)", new="           any(==(0), copies)"),
    dict(id="S13CIFIX36-5 the case of a line is not read (KILL the pthread row)", file=P, targets=TARGETS,
         old="m !== nothing && m[1] == what && push!", new="m !== nothing && push!"),
]
