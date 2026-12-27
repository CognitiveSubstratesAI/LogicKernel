# ORIGINAL: S13DL's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DL.py: the mutation battery of '$leash'/2, '$visible'/2, '$debuglevel'/2 (src/pl-trace.jl), '$notrace'/1
# (src/pl-pro.jl), initTracer's call and a new thread's copy of its masks, the `debugging` a PL_Q_NODEBUG query saves (src/pl-wam.jl) and the debug topics (src/pl-debug.jl).
# Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py). Verdicts: written, not yet run (NOT RUN). Every `old`
# was counted once in its file by a text count (python3 -I), no Julia.
TARGETS = ["test/core_lang/test_debugpreds_swipl.jl"]
# a PL_Q_NODEBUG query is also the '$notrace' rows' (audit D-0238)
NODEBUG_TARGETS = TARGETS + ["test/core_lang/test_notrace_swipl.jl"]
TRACE = "src/pl-trace.jl"
PRO = "src/pl-pro.jl"
WAM = "src/pl-wam.jl"
DEBUG = "src/pl-debug.jl"
GLOBAL = "src/pl-global.jl"
THREAD = "src/pl-thread.jl"
THREAD_TARGETS = ["test/core_lang/test_thr_t3_class_a_swipl.jl"]


# pl-debug.jl is also reached by the direct calls of these two (audit D-0238)
DEBUG_MORE = ["test/core_lang/test_misc1_swipl.jl", "test/core_lang/test_next3.jl"]


def m(id, file, old, new, targets=TARGETS):
    if file == DEBUG:
        targets = targets + DEBUG_MORE
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13DL-1 '$leash': the new mask is not stored (KILL dp01)", TRACE,
      "    ld.debugstatus_leashing = flag[]\n", ""),
    m("S13DL-2 '$visible': the new mask is not stored (KILL dp02)", TRACE,
      "    ld.debugstatus_visible = flag[]\n", ""),
    m("S13DL-3 '$visible' works on the leashing mask (KILL dp04)", TRACE,
      "    flag = Ref(ld.debugstatus_visible)\n    rc = setInteger(ld, flag, old, new)\n"
      "    ld.debugstatus_visible = flag[]\n",
      "    flag = Ref(ld.debugstatus_leashing)\n    rc = setInteger(ld, flag, old, new)\n"
      "    ld.debugstatus_leashing = flag[]\n"),
    m("S13DL-4 '$debuglevel': the new level is not stored (KILL dp03)", TRACE,
      "    gd.debug_level = flag[]\n", ""),
    m("S13DL-5 '$notrace'/1: the skip level is not put back (KILL dp37-dp39)", PRO,
      "    ld.debugstatus_skiplevel = skipSave\n    ld.debugstatus_tracing = traceSave\n",
      "    ld.debugstatus_tracing = traceSave\n"),
    m("S13DL-6 '$notrace'/1: the tracing status is not put back", PRO,
      "    ld.debugstatus_tracing = traceSave\n", ""),
    m("S13DL-7 '$notrace'/1: the goal's error is not raised again (KILL dp33)", PRO,
      "    !rval && ex[] != 0 && return PL_raise_exception(ld, ex[]) ? FTRUE : FFALSE\n", ""),
    m("S13DL-8 a PL_Q_NODEBUG query does not put `debugging` back (KILL dp41)", WAM,
      "        ld.debugstatus_debugging = q.debugSave      #   debugstatus.debugging  = qf->debugSave\n",
      "", NODEBUG_TARGETS),
    m("S13DL-20 a PL_Q_NODEBUG query leaves the normal run mode on (KILL the run-mode testset)", WAM,
      "        ld.prolog_flag_mask |= q.flags_saved        #   mask.flags[0] |= qf->flags_saved\n",
      "        ld.prolog_flag_mask |= NDEBUG_SAVE_FLAGS\n", NODEBUG_TARGETS),
    m("S13DL-9 prolog_debug of a number does not store the level (KILL dp11)", DEBUG,
      "        gd.debug_level = Int(level % Int32)                     # (int) strtol\n", ""),
    m("S13DL-10 the saturation of a level out of range is turned round (KILL dp15)", DEBUG,
      "return (neg ? typemin(Int) : typemax(Int), i - 1)",
      "return (neg ? typemax(Int) : typemin(Int), i - 1)"),
    m("S13DL-11 `^` does not turn the flag round (KILL dp20, the white-box `^` rows)", DEBUG,
      "        flag = !flag\n", ""),
    m("S13DL-12 a last `*` matches no rest (KILL dp17)", DEBUG,
      "        cmplen -= 2\n", "        cmplen -= 0\n"),
    m("S13DL-13 the topic's case is not folded (KILL the white-box msg_cut row)", DEBUG,
      "_fold_byte(c::UInt8)::UInt8 = (UInt8('A') <= c <= UInt8('Z')) ? c + UInt8(32) : c\n", "_fold_byte(c::UInt8)::UInt8 = c\n"),
    m("S13DL-14 DBG_LEVEL9 is a topic and not a level (KILL dp17)", DEBUG,
      "            if code <= DBG_LEVEL9\n", "            if code < DBG_LEVEL9\n"),
    m("S13DL-15 prolog_nodebug/1 switches the topic on (KILL the database's topics testset)", DEBUG,
      "    return prolog_debug(ld, PL__t0, false)\n", "    return prolog_debug(ld, PL__t0, true)\n"),
    m("S13DL-16 an unknown topic succeeds (KILL dp22)", DEBUG,
      "    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :debug_topic), t) ? FTRUE : FFALSE\n",
      "    return FTRUE\n"),
    m("S13DL-17 a new engine gets no initTracer (KILL dp42, the fresh-engine masks)", GLOBAL,
      "    initTracer(ld)          # setupProlog (pl-setup.c:170): leashing and visible ports; before initIO, as in the C\n",
      "", NODEBUG_TARGETS),
    m("S13DL-18 a new thread does not copy the leashed ports (KILL THR-T3 r06)", THREAD,
      "    ldnew.debugstatus_leashing = ldold.debugstatus_leashing\n", "", THREAD_TARGETS),
    m("S13DL-19 a new thread does not copy the visible ports (KILL THR-T3 r06)", THREAD,
      "    ldnew.debugstatus_visible = ldold.debugstatus_visible\n", "", THREAD_TARGETS),
]
# the baseline runs every file a mutant names (the target rule of tools/mutate_ci.py)
TARGETS = list(dict.fromkeys(TARGETS + [_f for _m in MUTANTS for _f in _m.get("targets", [])]))
