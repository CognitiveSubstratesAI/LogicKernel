# S13TRC1: the debugger's ports in the run loop (pl-vmi.c at swipl-devel 18168e629eab). A KILL row named here is a line of
# test/core_lang/test_s13trc1_swipl.out; predicted from the code, not run.
# NOT LISTED: the `unlinked` marks of `debug_exit_continue` and `I_EXITCLEANUP`: only the asserts of `dropUnlinkedChoices!` and the
# pool checks of the tests read them, and the frame's exit usually releases the records first (test_ssu_swipl.jl, F1).
# TARGETS: the traced program, and the file that runs goals with the debugging flag set.
TT = "test/core_lang/test_s13trc1_swipl.jl"
TF = "test/core_lang/test_debug_flag_swipl.jl"
TARGETS = [TT, TF]
W = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13TRC1-1 fail at the call port enters the predicate (KILL failc)", file=W, targets=TARGETS,
         old='''    @label debug_call_continue
    dbg_action == PL_TRACE_ACTION_FAIL && @goto deep_backtrack      # FRAME_FAILED
''',
         new='''    @label debug_call_continue
'''),
    dict(id="S13TRC1-2 ignore at the call port enters the predicate (KILL ign)", file=W, targets=TARGETS,
         old='''    dbg_action == PL_TRACE_ACTION_IGNORE && @goto I_EXIT            # VMI_GOTO(I_EXIT)
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
''',
         new='''    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
'''),
    dict(id="S13TRC1-3 retry at the exit port exits (KILL rete)", file=W, targets=TARGETS,
         old='''    @label debug_exit_continue
    dbg_action == PL_TRACE_ACTION_RETRY && @goto retry              # TRACE_RETRY
''',
         new='''    @label debug_exit_continue
'''),
    dict(id="S13TRC1-4 fail at the exit port keeps the frame's choice points (KILL faile: t_n answers again)", file=W, targets=TARGETS,
         old='''        discardChoicesAfter(ld, FR, FINISH_CUT)
        @goto deep_backtrack                        # FRAME_FAILED
    end
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, EXIT_PORT)
    end
    if ld.BFR != 0''',
         new='''        @goto deep_backtrack                        # FRAME_FAILED
    end
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, EXIT_PORT)
    end
    if ld.BFR != 0'''),
    dict(id="S13TRC1-5 retry at the unify port goes on (KILL retru)", file=W, targets=TARGETS,
         old='''    @label debug_unify_continue
    dbg_action == PL_TRACE_ACTION_RETRY && @goto retry              # TRACE_RETRY
''',
         new='''    @label debug_unify_continue
'''),
    dict(id="S13TRC1-6 a retry at a clause's redo port goes on with the next clause (KILL retr)", file=W, targets=TARGETS,
         old='''        rp_is_jump && @goto retry                   # TRACE_RETRY
        @goto depart_or_retry_continue
''',
         new='''        rp_is_jump && @goto retry                   # TRACE_RETRY
'''),
    dict(id="S13TRC1-7 the cut reports its exit port before cutting (KILL cut, cutf)", file=W, targets=TARGETS,
         old='''        dbg_action = tracePort(ld, FR, ld.BFR, CUT_CALL_PORT, Code{T}(PCc, PCl, PC))
''',
         new='''        dbg_action = tracePort(ld, FR, ld.BFR, CUT_EXIT_PORT, Code{T}(PCc, PCl, PC))
'''),
    dict(id="S13TRC1-8 a goal no clause matches has no fail port (KILL f, retf)", file=W, targets=TARGETS,
         old='''        if ld.debugstatus_debugging ||
            (ld.frames[FR].flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            newChoice(ld, CHP_DEBUG, FR)
''',
         new='''        if (ld.frames[FR].flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            newChoice(ld, CHP_DEBUG, FR)
'''),
]
