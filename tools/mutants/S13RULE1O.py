# ORIGINAL: S13RULE1O's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1o_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1o_wb.jl"
OV = "test/core_lang/test_overflow_context_swipl.jl"
SO = "test/core_lang/test_stack_overflow_swipl.jl"
Q10 = "test/core_lang/test_q10_swipl.jl"
LB = "test/core_lang/test_lb15_alloc.jl"
TARGETS = [TW, OV, SO, Q10, LB]
AL = "src/pl-alloc.jl"
MUTANTS = [
    dict(id="S13RULE1O-T1 thread_idle(_, long) does not collect (KILL `D == 1`)", file=AL, targets=[TW, Q10, LB],
         old="        garbageCollect(ld, Int(GC_USER); vmi_state_of=get_vmi_state)\n", new=""),
    dict(id="S13RULE1O-T2 thread_idle(_, long) leaves the trim request (KILL `!ld.trim_stack_requested` with gc off)", file=AL, targets=[TW, Q10, LB],
         old="        ld.trim_stack_requested = false\n", new=""),
    dict(id="S13RULE1O-S1 a low spare is not reported (KILL the low-spare text)", file=AL, targets=[TW, SO],
         old="    if spare < def_spare ÷ 4 ", new="    if false "),
    dict(id="S13RULE1O-S2 a quarter counts as low (KILL the row of the quarter)", file=AL, targets=[TW, SO],
         old="    if spare < def_spare ÷ 4 ", new="    if spare <= def_spare ÷ 4 "),
    dict(id="S13RULE1O-S3 a second overflow is not reported (KILL `failed to recover from trail-overflow`)", file=AL, targets=[TW, SO],
         old='        _qlf_Sdprintf!(ld, text * "\\n")\n', new=""),
    dict(id="S13RULE1O-R1 the dict is laid without room (KILL `== LK._atom_word!(ld, _rs(\"global\"))`)", file=AL, targets=[TW, OV, SO],
         old="    if ld.gTop + 2 * 7 + 6 >= _globalMax(ld) ", new="    if false "),
    dict(id="S13RULE1O-R2 one cell more is asked (KILL the arity at room 21)", file=AL, targets=[TW, OV, SO],
         old="    if ld.gTop + 2 * 7 + 6 >= _globalMax(ld) ", new="    if ld.gTop + 2 * 7 + 7 >= _globalMax(ld) "),
    dict(id="S13RULE1O-R3 the goals are laid without room (KILL `_o1_arity(ld, w) == 15`)", file=AL, targets=[TW, OV, SO],
         old="    ld.gTop + size < _globalMax(ld) || return word(0) ", new="    #"),
    dict(id="S13RULE1O-R4 the pair's cells are kept (KILL `ld.gTop == g + 16`)", file=AL, targets=[TW, OV, SO],
         old="        ld.gTop = p - 1 ", new="        #"),
    dict(id="S13RULE1O-R5 the ball is laid without room (KILL the abort row)", file=AL, targets=[TW, OV, SO],
         old="    if ld.gTop + 5 < _globalMax(ld) ", new="    if true "),
    dict(id="S13RULE1O-R6 a ball that just fits is refused (KILL the row at room 6)", file=AL, targets=[TW, OV, SO],
         old="    if ld.gTop + 5 < _globalMax(ld) ", new="    if ld.gTop + 6 < _globalMax(ld) "),
    dict(id="S13RULE1O-E1 EPLEXCEPTION raises an error (KILL `ld.exception_term == 0`)", file="src/pl-error.jl", targets=[TW],
         old="    msg == MSG_ERRNO && errno == EPLEXCEPTION && return false ", new="    #"),
]
