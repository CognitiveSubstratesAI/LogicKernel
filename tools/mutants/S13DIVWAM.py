# ORIGINAL: S13DIVWAM's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DIVWAM.py: the mutation battery of S13DIVWAM (what src/pl-wam.jl and src/pl-vmi.jl had not written: the foreign
# yield, ...). Run ONCE, in CI. Format: tools/mutate_drive.py's (`id`, `file`, `old` (EXACTLY once), `new`, `targets`). Written, not run.
FY = "test/core_lang/test_s13divwam_yield.jl"
WB = "test/core_lang/test_s13divwam_wb.jl"
SIG = "test/core_lang/test_thr_t10_class_a_swipl.jl"
ARW = "test/core_lang/test_arith_wakeup_swipl.jl"
VP = "test/core_lang/test_vmiplan2_swipl.jl"
CRIT = "test/core_lang/test_s13divwam2_critical_swipl.jl"
TARGETS = [FY, WB, SIG, ARW, VP, CRIT]
W = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13DIVWAM-1 the resumed query keeps the goal's definition (KILL: the predicate is called with arity 3)",
         file=W, targets=TARGETS,
         old="            DEF = ld.frames[FR].predicate::Definition{T}\n            @goto foreign_resume ",
         new="            @goto foreign_resume "),
    dict(id="S13DIVWAM-2 a resume is announced as a redo (KILL: the log's control)",
         file=W, targets=TARGETS,
         old="    fr_ctx.control = FRG_RESUME\n", new="    fr_ctx.control = FRG_REDO\n"),
    dict(id="S13DIVWAM-3 the cut of a yielded predicate keeps the tag (KILL: the context 5 for 4)",
         file=W, targets=TARGETS,
         old="        context.context = wcl & ~FRG_REDO_MASK\n", new="        context.context = wcl\n"),
    dict(id="S13DIVWAM-4 any query may yield (KILL: the permission error)",
         file=W, targets=TARGETS,
         old="        if (fy_q.flags & PL_Q_ALLOW_YIELD) == 0\n", new="        if false\n"),
    dict(id="S13DIVWAM-5 an exit request is no alert (KILL: the bit 0x008)",
         file=W, targets=[WB],
         old="        ld.thread_exit_requested != 0 && (mask |= ALERT_EXITREQ)    # if ( ld->thread.exit_requested ) mask |= ALERT_EXITREQ;\n",
         new=""),
    dict(id="S13DIVWAM-6 the low C stack mark stays after an exception (KILL: c_stack_low)",
         file=W, targets=[WB],
         old="    clear_low_c_stack(ld)\n    updatePendingThreadSignals(ld) ", new="    updatePendingThreadSignals(ld) "),
    dict(id="S13DIVWAM-7 the queued thread signals are not raised again after an exception (KILL: is_signalled)",
         file=W, targets=[WB, SIG],
         old="    updatePendingThreadSignals(ld)                  # O_PLMT\n", new=""),
    dict(id="S13DIVWAM-8 A_IS runs a wakeup after a compare (KILL: the status with a bound left side)",
         file=W, targets=[WB, ARW],
         old="        ais_cmp && return _TS_NEXT                      # if ( rc ) NEXT_INSTRUCTION\n", new=""),
    dict(id="S13DIVWAM-9 T_SMALLINTW takes its operand for a tagged word (KILL: the rewritten trie answers nothing)",
         file=W, targets=[VP],
         old="    tk_c = consInt(reinterpret(Int, PCc[PC]))       # PC = code_get_word(PC, &w); consInt((sword)w)\n",
         new="    tk_c = word(PCc[PC])\n"),
    dict(id="S13DIVWAM-10 T_TRY_SMALLINTW goes on without its choice point (KILL: only the first small-integer key)",
         file=W, targets=[VP],
         old="    ts_st == _TS_NEXT || @goto t_status\n    @goto T_SMALLINTW\n",
         new="    ld.BFR = ld.choices[ld.BFR].parent\n    @goto T_SMALLINTW\n"),
    dict(id="S13DIVWAM-11 the combined stack cannot be collected (KILL: _outofstack_gc(:stack), the two gced_size)",
         file=W, targets=[WB],
         old="        return true                                 # GD->combined_stack.gc\n",
         new="        return false\n"),
    dict(id="S13DIVWAM-13 the unprintable exception is written unquoted (KILL: error('S13 a',b))",
         file=W, targets=[WB],
         old='                            _query_gd(ld), ld, Suser_error(ld)::IOSTREAM, ld.exception_term,\n                            1200,\n                            PL_WRT_QUOTED | PL_WRT_NEWLINE\n', new="""                            _query_gd(ld), ld, Suser_error(ld)::IOSTREAM, ld.exception_term, 1200,
                            PL_WRT_NEWLINE
"""),
    dict(id="S13DIVWAM-14 the tracer starts without a line when the message raised (KILL: Failed to print exception message)",
         file=W, targets=[WB],
         old="        if !printMessage(ld, :error, ld.exception_term)\n            Sdprintf(Serror(ld)::IOSTREAM, \"Failed",
         new="        if printMessage(ld, :error, ld.exception_term)\n            Sdprintf(Serror(ld)::IOSTREAM, \"Failed"),
    dict(id="S13DIVWAM-15 the cleanup goal runs outside a critical section (KILL s3, s4: sigabc for absigc)",
         file=W, targets=[CRIT, "test/core_lang/test_cleanup_swipl.jl"],
         old="                startCritical(ld)\n                if arg_cleanup != 0\n", new="                if arg_cleanup != 0\n"),
    dict(id="S13DIVWAM-16 sig_atomic/1 handles signals inside its goal (KILL s1: sigabc for absigc)",
         file="src/pl-pro.jl", targets=[CRIT],
         old="    startCritical(ld)\n    rval = callProlog(_query_gd(ld), ld, 0, A1, PL_Q_PASS_EXCEPTION)\n",
         new="    rval = callProlog(_query_gd(ld), ld, 0, A1, PL_Q_PASS_EXCEPTION)\n"),
    dict(id="S13DIVWAM-17 m_qualify_argument goes on without room (KILL: true for false, no resource error)",
         file=W, targets=[WB],
         old="            ensureGlobalSpace(ld, 3) || return false\n", new="            ensureGlobalSpace(ld, 3)\n"),
    dict(id="S13DIVWAM-18 the pending ball is not a root while the choice points are discarded (KILL: g1's ball after the collection)",
         file=W, targets=[CRIT, "test/core_lang/test_attvar_wakeup.jl"],
         old="            w = PopVal!(ld)                                  # PopVal(w)",
         new="            PopVal!(ld)                                      # PopVal(w)"),
    dict(id="S13DIVWAM-12 the combined stack comes back as the trail (KILL: the name after the code)",
         file="src/pl-incl.jl", targets=[WB],
         old="    code == 0x04 && return :stack\n", new="    code == 0x04 && return :trail\n"),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_lang/test_cleanup_swipl.jl",
    "test/core_lang/test_attvar_wakeup.jl",
]
