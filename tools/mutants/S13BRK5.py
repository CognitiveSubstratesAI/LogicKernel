# ORIGINAL: S13BRK5's mutant list: no swipl-devel counterpart.
# Mutation battery of the readers of clause and supervisor code routed through `fetchop` after S13BRK3: skipArgs, argKey, arg1Key,
# vm_list (src/pl-comp.jl), skipWrapperPrefix (src/pl-wrap.jl), supervisorLength (src/pl-supervisor.jl). Format:
# tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off "COMP4 c11", none observed.
TARGETS = [
    "test/core_lang/test_comp4_break_swipl.jl",
    "test/core_lang/test_comp3_swipl.jl",
    "test/core_lang/test_compv1_swipl.jl",
    "test/core_lang/test_supgap1.jl",
    "test/core_lang/test_det_ssu_swipl.jl",
    "test/core_lang/test_tabling_min_swipl.jl",
    "test/core_lang/test_wrap_swipl.jl",
    "test/core_lang/test_index_words.jl",
]
C = "src/pl-comp.jl"
MUTANTS = [
    dict(id="S13BRK5-A1 skipArgs reads the word, not the replaced instruction (KILL c11, skips)", file=C,
         old="        c = fetchop(gd, PC)                       # case D_BREAK: replacedBreak(PC)\n",
         new="        c = decode(PC)\n"),
    dict(id="S13BRK5-A2 skipArgs steps without the break table (KILL c11, skips)", file=C,
         old="        nextPC = stepPC(gd, PC)\n", new="        nextPC = stepPC(PC)\n"),
    dict(id="S13BRK5-K1 argKey reads the word, not the replaced instruction (KILL c11, akeys)", file=C,
         old="        PC, _ = skipArgs(gd, PC, skip, 0)\n    end\n    while true\n        c = fetchop(gd, PC)",
         new="        PC, _ = skipArgs(gd, PC, skip, 0)\n    end\n    while true\n        c = decode(PC)"),
    dict(id="S13BRK5-K2 arg1Key reads the word, not the replaced instruction (KILL c11, first0)", file=C,
         old="PC::Code{T})::Tuple{Bool, word} where {T}\n    while true\n        c = fetchop(gd, PC)",
         new="PC::Code{T})::Tuple{Bool, word} where {T}\n    while true\n        c = decode(PC)"),
    dict(id="S13BRK5-L1 vm_list names the word, not the replaced instruction (KILL c11, listing)", file=C,
         old="        op = fetchop(gd, PC)                            # code op = fetchop(PC)\n",
         new="        op = decode(PC)\n"),
    dict(id="S13BRK5-L2 vm_list steps without the break table (KILL c11, listing)", file=C,
         old="        PC = stepPC(gd, PC)\n    end\n    return nothing\nend\n\n# PORT: pl-comp.c skipArgs",
         new="        PC = stepPC(PC)\n    end\n    return nothing\nend\n\n# PORT: pl-comp.c skipArgs"),
    dict(id="S13BRK5-W1 skipWrapperPrefix never reads the break table (KILL c11, `skipWrapperPrefix(gd, cf.codes) == 5`)",
         file="src/pl-wrap.jl",
         old="        op = gd === nothing ? codes[pc] : fetchop(gd, codes, pc)    # fetchop(PC)\n",
         new="        op = codes[pc]\n"),
    dict(id="S13BRK5-S1 supervisorLength steps without the break table (KILL c11, the last row)", file="src/pl-supervisor.jl",
         old="codeTable(fetchop(gd, base, pc)).arguments    # PC = stepPC(PC)",
         new="codeTable(base[pc]).arguments    # PC = stepPC(PC)"),
]
