# ORIGINAL: S13TIDY's mutant list: no swipl-devel counterpart.
# updateAlerted in '$notrace'/2 and '$restore_trace'/2, the debugger lines of abortProlog and raise_halt_exception (src/pl-pro.jl), the string
# buffer releases (src/pl-wam.jl) and thread_thread_property (src/pl-thread.jl). Format: tools/mutate_drive.py's. Run once, in CI.
# NOT RUN: every KILL is an EXPECTATION read off the new rows.
TN = ["test/core_lang/test_notrace_swipl.jl"]
TP = ["test/core_lang/test_top1_pro.jl"]
TH = ["test/core_lang/test_halt_swipl.jl"]
TS = ["test/core_lang/test_s02_eng_swipl.jl"]
TARGETS = TN + TP + TH + TS
P = "src/pl-pro.jl"
W = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13TIDY-U1 '$notrace'/2 leaves ld.alerted stale (KILL notrace: ALERT_DEBUG cleared)", file=P, targets=TN,
         old="        setPrologRunMode!(ld, RUN_MODE_NORMAL)\n        updateAlerted(ld)\n",
         new="        setPrologRunMode!(ld, RUN_MODE_NORMAL)\n"),
    dict(id="S13TIDY-U2 '$restore_trace'/2 leaves ld.alerted stale (KILL restore: ALERT_DEBUG set again)", file=P, targets=TN,
         old="        clearPrologFlagMask!(ld, PLFLAG_VMI_BUILTIN)\n    end\n\n    updateAlerted(ld)\n",
         new="        clearPrologFlagMask!(ld, PLFLAG_VMI_BUILTIN)\n    end\n\n"),
    dict(id="S13TIDY-A1 abortProlog keeps the trace mode (KILL abortProlog: not tracing)", file=P, targets=TP,
         old="    tracemode(ld, false, nothing)                       # tracemode(false, NULL)\n", new=""),
    dict(id="S13TIDY-A2 abortProlog keeps the debug mode (KILL abortProlog: not debugging)", file=P, targets=TP,
         old="    debugmode(ld, false, nothing, UInt32(0))            # debugmode(NULL, false, NULL, 0)\n", new=""),
    dict(id="S13TIDY-A3 abortProlog keeps the pending output (KILL abortProlog: bufp == buffer)", file=P, targets=TP,
         old="    Sreset(S__getiob(ld)...)                            # Sreset(): discard pending IO\n", new=""),
    dict(id="S13TIDY-H1 the halt ball keeps the tracer (KILL raise_halt_exception: not tracing)", file=P, targets=TP + TH,
         old="    pl_notrace(ld)                                      # pl_notrace()\n", new=""),
    dict(id="S13TIDY-B1 updateAlerted does not set ALERT_BUFFER (KILL string buffers: the bit)", file=W, targets=TP,
         old="    ld.fli.string_buffers.top != 0 && (mask |= ALERT_BUFFER)", new="    false && (mask |= ALERT_BUFFER)"),
    dict(id="S13TIDY-B2 I_EXIT releases no string buffer (KILL string buffers: top == 0 after tp_sb_exit)", file=W, targets=TP,
         old="        release_string_buffers_from_frame(ld.fli, ld.frames[FR].base)   # consTermRef(FR)\n    end\n    Coverage(",
         new="    end\n    Coverage("),
    dict(id="S13TIDY-B3 backtracking releases no string buffer (KILL string buffers: top == 0 after tp_sb_back)", file=W, targets=TP,
         old="            release_string_buffers_from_frame(ld.fli, ld.frames[FR].base)   # consTermRef(FR)\n        end\n        if UNDO_SCHEDULED(ld)",
         new="        end\n        if UNDO_SCHEDULED(ld)"),
    dict(id="S13TIDY-T1 a running engine has no thread property (KILL r01b: true)", file="src/pl-thread.jl", targets=TS,
         old="        if thread !== nothing                       # if ( th->interactor.thread )", new="        if false"),
    dict(id="S13TIDY-T2 the thread's alias is not read (KILL r01b: main)", file="src/pl-thread.jl", targets=TS,
         old="PL_unify_atom(ld, prop, alias === nothing ? thread::T : alias::T)", new="PL_unify_atom(ld, prop, thread::T)"),
    dict(id="S13TIDY-T3 the alias on the record of the running thread is not read (KILL r01b: main)", file="src/pl-thread.jl", targets=TS,
         old="                alias = symbol_alias(h.info::PL_thread_info{T})\n", new="                alias = nothing\n"),
]
