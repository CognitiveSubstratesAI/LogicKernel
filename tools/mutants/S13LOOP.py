# ORIGINAL: S13LOOP's mutant list: no swipl-devel counterpart.
# tools/mutants/S13LOOP.py: the mutation battery of S13LOOP (the cold arms of PL_next_solution_guarded as functions, their
# `_CS_*` exits and the registers handed back through the query record). Run ONCE, in CI. Format: tools/mutate_drive.py's
# (`id`, `file`, `old` (EXACTLY once), `new`, `targets`). Written, not run.
BRK = "test/core_lang/test_s13brk7_swipl.jl"
BRK4 = "test/core_lang/test_comp4_break_swipl.jl"
TRC1 = "test/core_lang/test_s13trc1_swipl.jl"
TRC2 = "test/core_lang/test_s13trc2_swipl.jl"
YLD = "test/core_lang/test_s13yld_debug.jl"
YLDE = "test/core_lang/test_s13yld_swipl.jl"
EXC = "test/foreign/test_exceptions_swipl.jl"
CLN = "test/core_lang/test_cleanup_swipl.jl"
G1C = "test/core_lang/test_g1c_wiring_swipl.jl"
OLD = [BRK, BRK4, TRC1, TRC2, YLD, YLDE, EXC, CLN, G1C]
M20 = ["test/core_lang/test_s13mut20.jl"]     # one imported call, no boot: under the fault every imported call of a boot succeeds without running
TARGETS = OLD + M20
W = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13LOOP-1 _vmi_d_break! answers _CS_DONE for BRK_CALL (KILL: the call(G) breakpoint rows)",
         file=W, targets=OLD,
         old="    return _CS_CALL1\n    @label b_throw                                  # THROW_EXCEPTION\n",
         new="    return _CS_DONE\n    @label b_throw                                  # THROW_EXCEPTION\n"),
    dict(id="S13LOOP-2 c_status ignores _CS_DEPART (KILL test_s13mut20.jl: a call through an import)",
         file=W, targets=M20,
         old="    if ts_st == _CS_DEPART                                     # VMH_GOTO(depart_or_retry_continue)\n",
         new="    if false\n"),
    dict(id="S13LOOP-3 c_status ignores _CS_BACKTRACK (KILL: an unknown procedure with unknown=fail; CHP_DEBUG retries)",
         file=W, targets=OLD,
         old="    ts_st == _CS_BACKTRACK && @goto deep_backtrack             # FRAME_FAILED\n",
         new=""),
    dict(id="S13LOOP-4 the last save of _vmh_b_throw_unwind! is dropped (KILL: any catch below a discarded frame)",
         file=W, targets=OLD,
         old="        FR = ld.frames[FR].parent\n    end\n    @SAVE_REGISTERS(QID)\n    return nothing\nend\n",
         new="        FR = ld.frames[FR].parent\n    end\n    return nothing\nend\n"),
    dict(id="S13LOOP-5 the _CS_YIELD return is dropped (KILL: the yields at the exception port)",
         file=W, targets=OLD,
         old="    ts_st == _CS_YIELD && return debug_yield(ld, EXCEPTION_PORT)   # SOLUTION_RETURN(debug_yield(EXCEPTION_PORT))\n",
         new=""),
    dict(id="S13LOOP-6 bt_resume is not used up (KILL: t_go_two, the second throw's first exception port)",
         file=W, targets=OLD,
         old="    bt_resume = PL_TRACE_ACTION_NONE                # used up by the first frame\n",
         new=""),
]
