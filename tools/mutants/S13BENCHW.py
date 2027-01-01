# ORIGINAL: S13BENCHW's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13BENCHW.py - the compile buffers the local data keeps. NOT run.
T = ["test/db/test_s13benchw_alloc.jl"]
TB = T + ["test/db/test_assert_swipl.jl", "test/compile/test_body_code_swipl.jl", "test/compile/test_head_code_swipl.jl",
          "test/compile/test_compiler_warnings_swipl.jl"]
TARGETS = TB
C = "src/pl-comp.jl"

MUTANTS = [
    dict(id='S13BENCHW-01 a taker leaves the record in the local data', file=C,
         old='    ld.comp_buffers = nothing\n    return b\n',
         new='    return b\n',
         targets=T),
    dict(id='S13BENCHW-02 the record is not given back', file=C,
         old='    ld.comp_buffers = b\n    return nothing\n',
         new='    return nothing\n',
         targets=T),
    dict(id='S13BENCHW-03 the variable table keeps the last clause', file=C,
         old='    empty!(b.vardefs)\n',
         new='',
         targets=TB),
    dict(id='S13BENCHW-04 the codes keep the last clause', file=C,
         old='    empty!(b.codes)\n',
         new='',
         targets=TB),
    dict(id='S13BENCHW-05 the clause takes the kept codes, not a copy', file=C,
         old='        copy(ci.codes),',
         new='        ci.codes,',
         targets=TB),
    dict(id='S13BENCHW-06 the clause takes the kept literals, not a copy', file=C,
         old='        copy(ci.literals),                                     # (the clause',
         new='        ci.literals,                                     # (the clause',
         targets=TB),
    dict(id='S13BENCHW-07 node 0 keeps its size', file=C,
         old='n.own = n.acc = n.size = ',
         new='n.own = n.acc = ',
         targets=TB),
    dict(id='S13BENCHW-08 the export map keeps the last clause', file=C,
         old='    empty!(b.ex.done)\n',
         new='',
         targets=TB),
    dict(id='S13BENCHW-09 a large record is kept', file=C,
         old='length(b.codes) > 4096 || length(b.vardefs) > 512',
         new='length(b.codes) > 400000 || length(b.vardefs) > 512',
         targets=T),
]

# S13BENCHW-07: equivalent, with the code that makes it so
next(x for x in MUTANTS if x["id"].startswith("S13BENCHW-07 "))["equivalent"] = (
    "A node's size is written before every read: assign_shared_slots! sets n.size = n.own + n.acc for "
    "every node, node 0 included (src/pl-comp.jl:1356-1358), and reads it only after that (:1361-1388). "
    "No other code reads an analysis node's size."
)
