# ORIGINAL: S13FIXD5's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13FIXD5.py - the room for the ball of a full stack. NOT run.
S = "test/core_lang/test_s13fixd5_swipl.jl"
O = "test/core_lang/test_s13rule1o_wb.jl"
V = "test/core_lang/test_overflow_context_swipl.jl"
W = "test/core_lang/test_stack_overflow_swipl.jl"
TARGETS = [S, O, V, W]
AL = "src/pl-alloc.jl"

MUTANTS = [
    dict(id="A1 the cells upstream refuses take the ball's room (KILL a01, a02, a03: abort)", file=AL,
         old="    ld.gblob -= over\n", new="    over = 0\n", targets=[S, O, V, W]),
    dict(id="A2 only the cells past the room are taken off, not the refused string (KILL a01: no spare is left, no room for the ball)", file=AL,
         old="    return max(over, excess, 0)\n", new="    return max(excess, 0)\n", targets=[S, O, V, W]),
]
