# ORIGINAL: SMALLGAP5's mutant list — no swipl-devel counterpart.
# tools/mutants/SMALLGAP5.py — the mutation battery of SMALLGAP5: pl-wam.c's debug_yield and is_yieled_exception, the yield
# state they read (queryFrame.yield_term / yield_wstate, reset in PL_open_query), YIELD_TERM_* and PL_S_YIELD_DEBUG. Run ONCE,
# in CI. Killed by test/core_lang/test_smallgap5.jl; TARGETS also lists the older tests that open queries (PL_open_query's reset
# of the two fields) or call saveWakeup/restoreWakeup (D-0238).
# NOT LISTED: the `st === nothing` fallback of debug_yield (no space for the foreign frame: the stacks of a test engine grow, so
# it cannot be reached), and the (c) names (static_assert, track_atom, atom_generator_create_key, API_STUB, FOREACH_VMH), which
# have no code of their own.
TARGETS = [
    "test/core_lang/test_smallgap5.jl",
    "test/core_lang/test_attvar_wakeup.jl",
    "test/core_lang/test_attvar_store.jl",
    "test/core_lang/test_catch_swipl.jl",
    "test/core_lang/test_cleanup_swipl.jl",
    "test/core_lang/test_softcut.jl",
    "test/core_lang/test_arg_body_swipl.jl",
    "test/core_lang/test_fli_words.jl",
    "test/core_lang/test_arith_curfn_swipl.jl",
]
W = "src/pl-wam.jl"
S = "src/SWI-Prolog.jl"
MUTANTS = [
    dict(id="SG5-Y1 debug_yield stores no port", file=W, targets=TARGETS,
         old="    ld.trace_yield_port = Int(port)                 # LD->trace.yield.port = port (a `short`: the port masks are `UInt16`)\n",
         new="    ld.trace_yield_port = 0\n"),
    dict(id="SG5-Y2 debug_yield saves without forcing a frame", file=W, targets=TARGETS,
         old="    st = saveWakeup(ld, true)                       # saveWakeup(&qf->yield.wstate, true)\n",
         new="    st = saveWakeup(ld, false)\n"),
    dict(id="SG5-Y3 debug_yield leaves yield_term unset", file=W, targets=TARGETS,
         old="    qf.yield_term = YIELD_TERM_DEBUG                # qf->yield.term = YIELD_TERM_DEBUG\n",
         new=""),
    dict(id="SG5-Y4 debug_yield returns PL_S_TRUE", file=W, targets=TARGETS,
         old="    return PL_S_YIELD_DEBUG\n",
         new="    return PL_S_TRUE\n"),
    dict(id="SG5-Y5 debug_yield sets the status of a foreign yield", file=W, targets=TARGETS,
         old="    qf.yield_term = YIELD_TERM_DEBUG                # qf->yield.term = YIELD_TERM_DEBUG\n",
         new="    qf.yield_term = YIELD_TERM_FOREIGN\n"),
    dict(id="SG5-E1 is_yieled_exception tests the wrong port", file=W, targets=TARGETS,
         old="    if ld.trace_yield_port == EXCEPTION_PORT        # if ( LD->trace.yield.port == EXCEPTION_PORT )\n",
         new="    if ld.trace_yield_port != EXCEPTION_PORT\n"),
    dict(id="SG5-E2 is_yieled_exception does not compare the ball", file=W, targets=TARGETS,
         old="        return yielded != 0 && PL_same_term(ld, yielded, ex)    # return yielded && PL_same_term(yielded, ex)\n",
         new="        return yielded != 0\n"),
    dict(id="SG5-E3 is_yieled_exception answers true outside the exception port", file=W, targets=TARGETS,
         old="    end\n\n    return false\nend\n\n# ── the break hook's helpers (pl-wam.c: protect_var, unify_gl, put_call_goal)",
         new="    end\n\n    return true\nend\n\n# ── the break hook's helpers (pl-wam.c: protect_var, unify_gl, put_call_goal)"),
    dict(id="SG5-O1 PL_open_query keeps yield_term", file=W, targets=TARGETS,
         old="    q.yield_term = 0                            # qf->yield.term = 0\n",
         new=""),
    dict(id="SG5-O2 PL_open_query keeps yield_wstate", file=W, targets=TARGETS,
         old="    q.yield_wstate = wakeup_state(0, UInt8(0), UInt32(0))   # qf->yield.wstate.fid = 0\n",
         new=""),
    dict(id="SG5-C1 YIELD_TERM_DEBUG value", file=W, targets=TARGETS,
         old="const YIELD_TERM_DEBUG = -2\n",
         new="const YIELD_TERM_DEBUG = -3\n"),
    dict(id="SG5-C2 YIELD_TERM_FOREIGN value", file=W, targets=TARGETS,
         old="const YIELD_TERM_FOREIGN = -1\n",
         new="const YIELD_TERM_FOREIGN = -3\n"),
    dict(id="SG5-C3 PL_S_YIELD_DEBUG value", file=S, targets=TARGETS,
         old="const PL_S_YIELD_DEBUG = 254\n",
         new="const PL_S_YIELD_DEBUG = 255\n"),
]
