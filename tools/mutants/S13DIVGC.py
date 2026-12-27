# ORIGINAL: S13DIVGC's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVGC.py - what pl-gc.c writes under `trace_gc`, the signals it holds off, growStacks over the three stacks. NOT RUN (edit-only).
# No mutant takes `blockSignals` out of `garbageCollect`: nothing a test can run is called between it and `unblockSignals`. The shift counters: SHIFT1.py.
WB = "test/core_lang/test_s13divgc_wb.jl"
DRV = "test/core_lang/test_gc_driver.jl"
ENT = "test/core_lang/test_s13entergc_wb.jl"
G1D = "test/core_lang/test_g1d_swipl.jl"
LIM = "test/core_lang/test_stack_limit.jl"
LST = "test/core_lang/test_local_stack.jl"
W2B = "test/core_lang/test_wam2b_swipl.jl"
Q10 = "test/core_lang/test_q10_swipl.jl"
THR = "test/core_lang/test_s13divgc_thr_swipl.jl"
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
SHIFT = ["test/core_lang/test_s13rows12_gc_wb.jl"]
TARGETS = [WB, DRV, ENT, G1D, LIM, LST, W2B, Q10, *ROWS, *SHIFT]
D = "src/pl-gcdriver.jl"
G = "src/pl-gc.jl"
A = "src/pl-alloc.jl"
S = "src/pl-setup.jl"
T = "src/pl-trace.jl"


def m(i, old, new, file=D, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13DIVGC-M1 the line is written without the flag (KILL the flag is off)",
      "    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0\n",
      "    verbose = ld.in_print_message == 0\n"),
    m("S13DIVGC-M2 the line is written while a message is printed (KILL silent while a message is printed)",
      "    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0\n",
      "    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC)\n"),
    m("S13DIVGC-M3 the line has no beginning (KILL the form of the line)",
      '        Sdprintf(Serror(ld)::IOSTREAM, "%% GC: ")\n', "        nothing\n"),
    m("S13DIVGC-M4 the gain of the global stack is its use before (KILL the numbers)",
      "        stats.global_before - stats.global_after,\n", "        stats.global_before,\n"),
    m("S13DIVGC-M5 the free room is counted in cells (KILL the numbers)",
      "        8 * (_globalMax(ld) - ld.gTop),             # roomStack(global)\n",
      "        _globalMax(ld) - ld.gTop,\n"),
    m("S13DIVGC-M6 the signals stay blocked (KILL the mask after a collection)",
      "            unblockSignals(saved_sigmask)           # unblockSignals(&LD->gc.saved_sigmask)\n",
      "            nothing\n"),
    # PrintStackParms and the SHIFT lines of grow_stacks
    m("S13DIVGC-P1 the fill is always full (KILL the lines of a shift)",
      "    ofill = (oused * 100.0) / Float64(osize)\n", "    ofill = (osize * 100.0) / Float64(osize)\n", file=G),
    m("S13DIVGC-P2 a stack that grew in place did not change (KILL the lines of a shift)",
      "    if base == newbase && max == newmax\n", "    if base == newbase\n", file=G),
    m("S13DIVGC-P3 the growth is the new size against itself (KILL the lines of a shift)",
      "        perc = (newsize * 100.0) / Float64(osize)\n", "        perc = (newsize * 100.0) / Float64(newsize)\n", file=G),
    m("S13DIVGC-P4 the lines are written without the flag (KILL the flag off)",
      "    time0 = ThreadCPUTime(CPU_USER)\n    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC)\n",
      "    time0 = ThreadCPUTime(CPU_USER)\n    verbose = true\n", file=G),
    m("S13DIVGC-P5 the line starts in the middle of another (KILL in the middle of a line)",
      '        prefix = pos !== nothing && pos.linepos > 0 ? "\\n% " : "% "\n\n        if tid != 1\n            Sdprintf(\n                serror, "%s[%d] SHIFT',
      '        prefix = "% "\n\n        if tid != 1\n            Sdprintf(\n                serror, "%s[%d] SHIFT', file=G),
    m("S13DIVGC-P6 a thread does not name itself (KILL another thread than the first)",
      '        if tid != 1\n            Sdprintf(\n                serror, "%s[%d] SHIFT', '        if false\n            Sdprintf(\n                serror, "%s[%d] SHIFT', file=G),
    m("S13DIVGC-P7 the newline goes to the error stream (KILL out is a newline)",
      "        Sputc(Int('\\n'), Soutput(ld)::IOSTREAM)     # Sputchar('\\n')\n", "        Sputc(Int('\\n'), Serror(ld)::IOSTREAM)\n", file=G),
    # grow_stacks: what it holds off
    m("S13DIVGC-S1 the inferences of the last shift are not kept (KILL 4711)",
      "    ld.shift_status.inferences = ld.statistics.inferences\n", "    nothing\n", file=G),
    m("S13DIVGC-S2 a shift blocks no signals (KILL test_s13rows12_gc_wb.jl)",
      "        blockSignals(ld, mask)\n        try\n            blockGC(ld, 0) ", "        _c_sigprocmask(SIG_BLOCK, nothing, mask)\n        try\n            blockGC(ld, 0) ", file=G, targets=SHIFT),
    m("S13DIVGC-S3 a shift does not hold off the collector (KILL test_s13rows12_gc_wb.jl)",
      "            blockGC(ld, 0)                          # avoid recursion due to\n            try\n                clearGcSignal!(ld, SIG_GC) ",
      "            ld.gc.status.blocked += 1\n            try\n                clearGcSignal!(ld, SIG_GC) ", file=G, targets=SHIFT),
    m("S13DIVGC-S4 a pending collection stays pending (KILL the pending SIG_GC)",
      "                clearGcSignal!(ld, SIG_GC)          # PL_clearsig(SIG_GC)\n", "                nothing\n", file=G),
    # growStacks
    m("S13DIVGC-W1 the request does not ask for the spare (KILL include_spare_stack)",
      "            request += _spare_gap(ld, which)        #   *request += s->def_spare - s->spare;\n", "            nothing\n", file=G),
    m("S13DIVGC-W2 a trim never asks for the spare (KILL a trim of a stack with less room)",
      "        elseif _roomStackP(ld, which) < _def_spare(ld, which)\n", "        elseif false\n", file=G),
    m("S13DIVGC-W3 a shift that failed complains (KILL without a line)",
      "    if room >= _def_spare(ld, which) || room < 0 || rc != BOOLEX_TRUE\n", "    if room >= _def_spare(ld, which) || room < 0\n", file=G),
    m("S13DIVGC-W4 a global stack past its size stays there (KILL a global stack past its size)",
      "    if g == 0 && _roomStackP(ld, :global) < 0\n", "    if false\n", file=G),
    m("S13DIVGC-W5 no memory is an exception of Julia (KILL no memory for the local stack)",
      "        e isa OutOfMemoryError || rethrow()\n", "        rethrow()\n", file=G),
    m("S13DIVGC-W6 no memory is success (KILL no memory for the local stack)",
      "            fatal = g ? GLOBAL_OVERFLOW : LOCAL_OVERFLOW\n", "            nothing\n", file=G),
    # f_ensureStackSpace
    m("S13DIVGC-E1 the trail's spare stays reserved (KILL the spares are released)",
      "        enableSpareStack_trail!(ld, true)           # enableSpareStack((Stack)&LD->stacks.trail,  true)\n", "        nothing\n", file=A),
    m("S13DIVGC-E2 a tight global stack does not grow with the trail (KILL a global stack that is tight)",
      "    elseif tight(ld, :global) != 0\n        gcells\n", "    elseif tight(ld, :global) != 0\n        0\n", file=A),
    m("S13DIVGC-E3 the limit's code is lost (KILL the limit's code)",
      "    Int(rc) < 0 && return rc                        # if ( (rc=growStacks(0, gmin, tmin)) != true ) return rc;\n", "    nothing\n", file=A),
    m("S13DIVGC-E4 every overflow is the global stack's (KILL blocked: the overflow of the stack without room)",
      "    return _hasGlobalSpace(ld, gcells) ? TRAIL_OVERFLOW : GLOBAL_OVERFLOW\n", "    return GLOBAL_OVERFLOW\n", file=A),
    # the room to bind
    m("S13DIVGC-B1 hasStackSpace keeps no trail entries (KILL keep the room to bind)",
      "    _hasTrailSpace(ld, t + BIND_TRAIL_SPACE)\n", "    _hasTrailSpace(ld, t)\n", file=A),
    m("S13DIVGC-B2 hasStackSpace keeps no cells (KILL keep the room to bind)",
      "    _hasGlobalSpace(ld, g + BIND_GLOBAL_SPACE) &&\n", "    _hasGlobalSpace(ld, g) &&\n", file=A),
    m("S13DIVGC-B3 ensureStackSpace_ex asks for the cells alone (KILL keep the room to bind)",
      "        ld, gcells + BIND_GLOBAL_SPACE, tcells + BIND_TRAIL_SPACE, flags, site\n", "        ld, gcells, tcells + BIND_TRAIL_SPACE, flags, site\n", file=A),
    m("S13DIVGC-B4 ensureStackSpace_ex asks for the trail entries alone (KILL keep the room to bind)",
      "        ld, gcells + BIND_GLOBAL_SPACE, tcells + BIND_TRAIL_SPACE, flags, site\n", "        ld, gcells + BIND_GLOBAL_SPACE, tcells, flags, site\n", file=A),
    # the parameters of a stack
    m("S13DIVGC-F1 min_free of the local stack is another's (KILL it makes a stack tight)",
      "    which === :local && return ld.gc.local_policy.min_free\n", "    which === :local && return ld.gc.argument_policy.min_free\n", file=G),
    m("S13DIVGC-F2 min_free of the global stack is the start value (KILL min_free is added to a request)",
      "    which === :global && return ld.gc.global_policy.min_free\n", "    which === :global && return STACK_MIN_FREE\n", file=G),
    m("S13DIVGC-F3 min_free of the trail is the start value (KILL it makes a stack tight)",
      "    return ld.gc.trail_policy.min_free\n", "    return STACK_MIN_FREE\n", file=G),
    m("S13DIVGC-F4 emptyStacks keeps the size after the last collection (KILL emptyStacks forgets)",
      "    emptyStack(ld.gc.global_policy)\n", "    nothing\n", file=S),
    m("S13DIVGC-F5 allocStacks keeps min_free (KILL test_s13rows12_wb.jl)",
      "    s.min_free = STACK_MIN_FREE                 # s->min_free = 256*sizeof(word)\n", "    nothing\n", file=S, targets=ROWS),
    m("S13DIVGC-F6 the argument stack's spare is not kept (KILL the predicate sets the record)",
      "            ld.gc.argument_def_spare = v\n", "            nothing\n", file=S),
    # pl-trace.c debugmode
    m("S13DIVGC-T1 debugmode leaves the stacks as they are (KILL debugmode raises min_free)",
      "            if have_space_for_debugging(me) &&\n", "            if false &&\n", file=T),
    m("S13DIVGC-T2 debugmode asks for room it has not (KILL no room for the debugger)",
      "            if have_space_for_debugging(me) &&\n", "            if true &&\n", file=T),
    m("S13DIVGC-T3 another engine's stacks are shifted, not the caller's (KILL its owner shifts at the next check, a second thread)",
      "    return shiftTightStacks!(me) ", "    return shiftTightStacks!(ld) ", file=T, targets=TARGETS + [THR]),
    m("S13DIVGC-T6 the caller's tight stacks stay (KILL the calling engine's own tight stacks)",
      "    return shiftTightStacks!(me) ", "    return ld === me ? shiftTightStacks!(me) : BOOLEX_TRUE ", file=T, targets=TARGETS + [THR]),
    m("S13DIVGC-T7 DBG_ALL leaves the open queries' saved mode (KILL DBG_ALL reaches every open query)",
      "                    qf.debugSave = true\n", "                    nothing\n", file=T, targets=[THR]),
    m("S13DIVGC-T8 DBG_ALL reaches the innermost query only (KILL DBG_ALL reaches every open query)",
      "                    qi = qf.parent\n                end\n            end\n        else\n", "                    qi = 0\n                end\n            end\n        else\n", file=T, targets=[THR]),
    m("S13DIVGC-T9 every call reaches the open queries (KILL without DBG_ALL)",
      "            if (flags & DBG_ALL) != 0\n", "            if true\n", file=T, targets=[THR]),
    m("S13DIVGC-T4 a blocked shift is no failure (KILL shifting is blocked)",
      "            ) == BOOLEX_FALSE\n                return false\n", "            ) == BOOLEX_FALSE\n                nothing\n", file=T),
    m("S13DIVGC-T5 the message goes out without good user streams (KILL test_s13rows12_wb.jl)",
      "        return validUserStreams(ld) && Base.invokelatest(  # printMessage(ATOM_silent, PL_FUNCTOR_CHARS, \"debug_mode\"",
      "        return Base.invokelatest(  # printMessage(ATOM_silent, PL_FUNCTOR_CHARS, \"debug_mode\"", file=T, targets=ROWS),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_lang/test_s13divgc_thr_swipl.jl",
    "test/core_lang/test_s13engr_wb.jl",
]
