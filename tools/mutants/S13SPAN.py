# ORIGINAL: S13SPAN's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SPAN.py — the mutation battery of S13SPAN (audit D-1694 item 1): the allocation check of the run loop's spans
# (test/static_analysis_body.jl, part `call_path`), its exemptions (SPAN_CALLEE_EXEMPT, test/static_analysis_manifest.jl) and the two
# source repairs: `inference_safepoint` with `os_signals_due` (src/pl-wam.jl, src/pl-setup.jl) and `_slot_store_opaque!` (src/pl-inline.jl).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
#   E1-E3  an entry removed: the call-site pass must report its callee (no other row of the part can fail). E4: an entry's kind
#          changed to one whose sites are checked.
#   E5     an entry for a function no span calls: the stale check must report it.
#   A1-A4  an allocation planted beside an exempt call (`repr` builds a String, the condition stays as it was): the entry of the
#          call beside it must not excuse it.
#   R1-R3  each source repair taken back.
#   B1-B3  the behaviour of the repaired code, by the test files.
# SA is the part `call_path` alone (tools/mutate_sa_part.sh; the form of the target: tools/mutants/ALLOC1.py).
SA = "sh:tools/mutate_sa_part.sh${IFS}call_path"
CW = "test/core_lang/test_constant_words.jl"
SG = "test/library/test_s13sigos_swipl.jl"
CU = "test/library/test_s13cunix_swipl.jl"
TT = "test/core_lang/test_thr_t11_class_a_swipl.jl"
TB = "test/core_lang/test_thr_b1_swipl.jl"
TARGETS = [SA, CW, SG, CU, TT, TB]

W = "src/pl-wam.jl"
P = "src/pl-setup.jl"
M = "test/static_analysis_manifest.jl"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


# whole entries of SPAN_CALLEE_EXEMPT, as they stand in the manifest
E_TRACE = (
    '    (\n'
    '        LK.tracePort,\n'
    '        :cold,\n'
    '        "depart_alerted (CALL_PORT) and I_CUT (CUT_CALL_PORT), only in debug mode (`ld.debugstatus_debugging`, pl-vmi.c `if ( " *\n'
    '        "debugstatus.debugging )`): the tracer can print and run goals"\n'
    '    ),\n'
)
E_OPAQUE = (
    '    (\n'
    '        LK._slot_store_opaque!,\n'
    '        :cold,\n'
    '        "L_ATOM, only when the operand holds no atom word (`hc_w == 0`): the clause has a grounded value that is no atom, number or string " *\n'
    '        "(NUM_OTHER), which no Prolog text can write; an atom\'s word is stored by the label itself. It makes a value-table entry"\n'
    '    ),\n'
)
E_TURN = (
    '    (\n'
    '        LK.os_signals_turn!,\n'
    '        :cold,\n'
    '        "depart_or_retry_continue through the inlined `inference_safepoint`, at every 2^14th inference and only when `os_signals_due`: the " *\n'
    '        "handlers of OS signals are installed, on thread 1, and a signal came or 10 ms passed since the last turn. A turn of Julia\'s event loop"\n'
    '    ),\n'
)

MUTANTS = [
    m("S13SPAN-E1 no entry for tracePort", M, E_TRACE, "", [SA]),
    m("S13SPAN-E2 no entry for _slot_store_opaque!", M, E_OPAQUE, "", [SA]),
    m("S13SPAN-E3 no entry for os_signals_turn!", M, E_TURN, "", [SA]),
    m("S13SPAN-E4 raiseStackOverflow's entry is checked as a growth", M,
      "        LK.raiseStackOverflow,\n        :error,\n", "        LK.raiseStackOverflow,\n        :growth,\n", [SA]),
    m("S13SPAN-E5 an entry for a function no span calls", M,
      '    (LK.error_foreign_return_code, :error, "a built-in returned a bad value"),\n',
      '    (LK.error_foreign_return_code, :error, "a built-in returned a bad value"),\n'
      '    (LK.resumeAfterException, :error, "an exception unwinds the frames"),\n', [SA]),
    m("S13SPAN-A1 an allocation beside profCall", W,
      "    if ld.profile.active != PROF_INACTIVE           # Profile(FR->prof_node = profCall(DEF));\n        ld.frames[FR].prof_node = profCall(ld, DEF)\n",
      "    if ld.profile.active != PROF_INACTIVE || isempty(repr(FR))\n        ld.frames[FR].prof_node = profCall(ld, DEF)\n", [SA]),
    m("S13SPAN-A2 an allocation beside the store of an opaque literal", W,
      "    hc_w = atom_operand_word(PCc[PC + 1])\n    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))\n    if hc_w != 0\n",
      "    hc_w = atom_operand_word(PCc[PC + 1])\n    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))\n    if hc_w != 0 && !isempty(repr(hc_w))\n", [SA]),
    m("S13SPAN-A3 an allocation beside the exception a built-in left pending", W,
      "    if fexitdet_rc == FTRUE\n        if ld.exception_term != 0                   # false alarm\n",
      "    if fexitdet_rc == FTRUE\n        if ld.exception_term != 0 || isempty(repr(FR))\n", [SA]),
    m("S13SPAN-A4 an allocation in the safepoint's own tests", W,
      "    (@atomic :monotonic _query_gd(ld).time_schedule.scheduler_running) && _scheduler_turn()\n",
      "    ((@atomic :monotonic _query_gd(ld).time_schedule.scheduler_running) || isempty(repr(ld.critical))) &&\n        _scheduler_turn()\n", [SA]),
    m("S13SPAN-R1 the safepoint is one call again", W,
      "@inline function inference_safepoint(ld::PL_local_data)::Nothing\n",
      "@noinline function inference_safepoint(ld::PL_local_data)::Nothing\n", [SA]),
    m("S13SPAN-R2 the clock is read by time_ns()", P,
      "@inline _uv_hrtime()::UInt64 = ccall(:uv_hrtime, UInt64, ())\n", "@inline _uv_hrtime()::UInt64 = time_ns()\n", [SA]),
    m("S13SPAN-R3 L_ATOM calls the general store", W, "        _slot_store_opaque!(\n", "        setSlotValue!(\n", [SA]),
    m("S13SPAN-B1 the opaque literal is not stored", "src/pl-inline.jl",
      "@noinline function _slot_store_opaque!(\n    ld::PL_local_data{T}, i::Int, v::T\n)::Nothing where {T}\n    _slot_store!(ld, i, v)\n",
      "@noinline function _slot_store_opaque!(\n    ld::PL_local_data{T}, i::Int, v::T\n)::Nothing where {T}\n", [CW]),
    m("S13SPAN-B2 a signal that came waits for the 10 ms", P,
      "    return (@atomic os.arrived) != 0 || _uv_hrtime()", "    return _uv_hrtime()", [SG]),
    m("S13SPAN-B3 no turn after 10 ms", P,
      " || _uv_hrtime() - os.last_turn >= OS_SIGNAL_TURN_NS\n", "\n", [SG, CU]),
]
