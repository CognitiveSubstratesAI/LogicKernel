# ORIGINAL: OVFDICT1's mutant list (audit D-1160 (3)): the handler of `PL_next_solution` (pl-wam.jl) for an exception that is not a `PrologThrow`,
# as a Julia `OutOfMemoryError` out of a step takes it; upstream ends the process there (pl-alloc.c `outOfCore`), so no upstream test mirrors it.
# tools/mutants/OVFDICT1.py -- each mutant changes what that handler does for an `OutOfMemoryError` ONLY; for every other exception it is the original.
# TARGETS (audit D-0238): the new test file alone, because it is the only one that raises an `OutOfMemoryError` through a query
# (checked with `git grep -n OutOfMemoryError -- test`: no other file under test/ names it).
# The kills named in the ids are EXPECTATIONS, read off the test's rows; none of the three has been run.
# Every `old` was counted EXACTLY once in its file (a count of the whole two-line text); `new` != `old`; no duplicate id.
T = "test/foreign/test_query_out_of_memory.jl"
TARGETS = [T]

OLD = "                e isa ProcessEnded || _abandon_query(ld, qid)\n                rethrow()\n"


def m(id, new):
    return dict(id=id, file="src/pl-wam.jl", old=OLD, new=new, targets=[T])


MUTANTS = [
    m("OVFDICT1-M1 PL_next_solution: the query closed, then 0 returned for an OutOfMemoryError (EXPECTED KILL: the row `got isa OutOfMemoryError`)",
      "                e isa ProcessEnded || _abandon_query(ld, qid)\n                e isa OutOfMemoryError && return 0\n                rethrow()\n"),
    m("OVFDICT1-M2 PL_next_solution: an OutOfMemoryError rethrown with the query left open (EXPECTED KILL: the row `ld.query == 0 && ld.nqueries == 0 && ld.lTop == qid`)",
      "                e isa OutOfMemoryError || e isa ProcessEnded || _abandon_query(ld, qid)\n                rethrow()\n"),
    m("OVFDICT1-M3 PL_next_solution: the query closed, then an ErrorException raised in place of the OutOfMemoryError (EXPECTED KILL: the row `got isa OutOfMemoryError`)",
      "                e isa ProcessEnded || _abandon_query(ld, qid)\n                e isa OutOfMemoryError && error(\"out of memory\")\n                rethrow()\n"),
]
