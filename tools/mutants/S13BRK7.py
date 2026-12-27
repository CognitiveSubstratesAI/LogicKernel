# Mutants of S13BRK7: the written break instruction and the run loop's D_BREAK arm (pl-comp.c setBreak and unify_vmi, pl-vmi.c D_BREAK).
TARGETS = [
    "test/core_lang/test_s13brk7_swipl.jl",
    "test/core_lang/test_comp4_break_swipl.jl",
    "test/core_lang/test_s13mut14.jl",
]
M14 = ["test/core_lang/test_s13mut14.jl"]            # rows of their own (S13MUT14)
C = "src/pl-comp.jl"
Q = "src/pl-qlf.jl"
W = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13BRK7-C1 setBreak does not write D_BREAK (KILL c01, c02)", file=C,
         old="            clause.codes[offset + 1] = D_BREAK          # *PC = encode(D_BREAK)\n",
         new="            nothing\n"),
    dict(id="S13BRK7-C2 unify_vmi shows a break-point's instruction without break/1 (KILL c01 t_shown)", file=C,
         old="    if decode(PC) == D_BREAK                                # a break-point: break(Instruction)\n",
         new="    if false\n"),
    dict(id="S13BRK7-Q1 the state-file writer writes the break word (KILL c03)", file=Q,
         old="    kop = fetchop(_query_gd(ld), clause.codes, pc)\n",
         new="    kop = clause.codes[pc]\n"),
    dict(id="S13BRK7-W1 D_BREAK keeps the fast condition (KILL c01 t_beqvc_callfail, t_ivar_callfail)", file=W,
         old="    if ld.fast_condition != 0\n        # Upgrade fast choicepoint",
         new="    if false\n        # Upgrade fast choicepoint"),
    dict(id="S13BRK7-W2 D_BREAK does not enter body mode at I_ENTER (KILL test_s13mut14.jl: the saved ARGP)", file=W, targets=M14,
         old="    if dbk_c == I_ENTER                             # switch(c)\n",
         new="    if false\n"),
    dict(id="S13BRK7-W3 a call(G) answer at I_ENTER skips one instruction only (KILL c01 t_enter_call)", file=W,
         old="        if dbk_c == I_ENTER                         # I_ENTER replaces the entire body\n",
         new="        if false\n"),
    dict(id="S13BRK7-W4 a call(G) answer of the hook continues the instruction instead (KILL c01 t_call_callno)", file=W,
         old="    if dbk_a == BRK_CALL\n",
         new="    if false\n"),
    dict(id="S13BRK7-W5 an exception of the hook is not thrown (KILL test_s13mut14.jl: the call runs)", file=W, targets=M14,
         old="    dbk_a == BRK_ERROR && @goto b_throw             # VMH_GOTO(b_throw)\n",
         new="\n"),
]
