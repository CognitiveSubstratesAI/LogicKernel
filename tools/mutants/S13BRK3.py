# ORIGINAL: S13BRK3's mutant list: no swipl-devel counterpart.
# Mutation battery of `fetchop` and the readers of clause code routed through it (src/pl-comp.jl, src/pl-cont.jl). Format:
# tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off "COMP4 c09", none observed.
# Only what c09 calls is mutated: the readers of pl-gc.jl, pl-gcwalk.jl, pl-trie.jl, pl-trace.jl, pl-qlf.jl and the decompiler see no
# D_BREAK before `setBreak` writes one, so a mutant that undoes their routing would survive now.
TARGETS = [
    "test/core_lang/test_comp4_break_swipl.jl",
    "test/core_lang/test_comp3_swipl.jl",
    "test/core_lang/test_comp_p1_swipl.jl",
]
C = "src/pl-comp.jl"
MUTANTS = [
    dict(id="S13BRK3-F1 fetchop answers D_BREAK itself (KILL c09)", file=C,
         old="    op == D_BREAK && (op = replacedBreak(gd, codes, pc))        # unlikely\n", new=""),
    dict(id="S13BRK3-F2 fetchop_unlocked answers D_BREAK itself (KILL c09)", file=C,
         old="    op == D_BREAK && (op = replacedBreakUnlocked(gd, PC))       # unlikely\n", new=""),
    dict(id="S13BRK3-S1 stepPC reads the word, not the replaced instruction (KILL c09)", file=C,
         old="PC.pc + 1 + codeTable(fetchop(gd, PC)).arguments\n    )", new="PC.pc + 1 + codeTable(decode(PC)).arguments\n    )"),
    dict(id="S13BRK3-P1 prevPC steps without the break table (KILL c09)", file=C,
         old="            n = stepPC(gd, p)\n", new="            n = stepPC(p)\n"),
    dict(id="S13BRK3-R1 a D_BREAK without an entry is answered, not an error (KILL c09)", file=C,
         old="        sysError(gd, \"No saved instruction for break at $pc\")\n", new=""),
    dict(id="S13BRK3-L1 is_last_call reads the first word past the break table (KILL c09)", file="src/pl-cont.jl",
         old="    c = fetchop(gd, codes, i)                                                # fetchop(PC)\n",
         new="    c = codes[i]\n"),
]
