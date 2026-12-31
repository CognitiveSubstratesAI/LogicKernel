"""Mutants of S13DOCSLOW (the SGML parser compiled with the package)."""

T = "test/library/test_s13docslow.jl"
TARGETS = [T]

MUTANTS = [
    dict(id="S13DOCSLOW-M1 the precompile workload makes no load_html/3 (KILL: the parser's methods have no compiled specialization)",
         file="src/precompile_workload.jl", targets=TARGETS,
         old="        load_html(string(\"<p>a <b>b</b></p>\"), Dom, []), Dom \\\\== [],\n",
         new=""),
]
