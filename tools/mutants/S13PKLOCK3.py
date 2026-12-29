"""Mutants of S13PKLOCK3 (the atomic and lock lines of the core, compared line by line with the C).

No row for a plain read-modify-write in place of `set` and `clear`: a lost update needs two threads that meet, so no run kills it for
certain (the first testset of the test is the check of the results).
"""

T = "test/core_lang/test_s13pklock3_wb.jl"
TARGETS = [T]

MUTANTS = [
    dict(id="S13PKLOCK3-F1 clear complements in the mask's width (KILL the width row)", file="src/pl-incl.jl", targets=TARGETS,
         old="~(a % fieldtype(S, :flags))", new="~a"),
    dict(id="S13PKLOCK3-F2 set does nothing (KILL the two tasks row)", file="src/pl-incl.jl", targets=TARGETS,
         old="(ATOMIC_OR(s, Val(:flags), a); nothing)", new="nothing"),
    dict(id="S13PKLOCK3-D1 idg_free_mdeps leaves the chain in the table (KILL the one edge row)", file="src/pl-tabling.jl", targets=TARGETS,
         old="    mdep === nothing || delete!(t, parent)\n", new=""),
]
