# ORIGINAL: OVFCTX1's mutant list (audit D-1168 (1), step 1 of 2): the overflow error context built as a dict, with the two counts it
# reads: src/pl-alloc.jl `env_frames`, `choice_points`, `push_overflow_context` and the ball's context cell in `outOfStack!`.
# tools/mutants/OVFCTX1.py
# TARGETS (audit D-0238): every test file that raises a stack overflow, or calls what builds its context, as read from the text of
# test/ (a stack limit set below what a goal needs, `outOfStack!` called directly, or an expected `resource_error(stack)`): the new
# test file, the four edited ones, then the others. test_gc_upstream_swipl.jl is in by its text (it catches
# `resource_error(stack)` under a limit it sets); whether its goal gets that far was not run.
# The kills named in the ids are EXPECTATIONS, read off the rows of test_overflow_context_swipl.jl; none has been run.
# Every `old` was counted EXACTLY once in its file (a count of the whole text); `new` != `old`; no duplicate id.
TARGETS = [
    "test/core_lang/test_overflow_context_swipl.jl",
    "test/core_lang/test_stack_limit.jl",
    "test/core_lang/test_stack_overflow_swipl.jl",
    "test/core_lang/test_local_stack.jl",
    "test/foreign/test_query.jl",
    "test/core_lang/test_resource_error.jl",
    "test/core_lang/test_gc_frames.jl",
    "test/core_lang/test_g1c_wiring_swipl.jl",
    "test/core_lang/test_gc_driver.jl",
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_gc_upstream_swipl.jl",
    "test/core_lang/test_arith_swipl.jl",
    "test/core_lang/test_sortlist_swipl.jl",
]

F = "src/pl-alloc.jl"

_PUSH = "    p = _push_context_pair!(ld, p, "
_LOCAL = _PUSH + "consInt(_used_stack(ld, :local) ÷ 1024), :localused)\n"
_GLOBAL = _PUSH + "consInt(globalused ÷ 1024), :globalused)\n"
_TRAIL = _PUSH + "consInt(_used_stack(ld, :trail) ÷ 1024), :trailused)\n"
_ENVS = _PUSH + "consInt(env_frames(ld, fr)), :environments)\n"
_CHPS = _PUSH + "consInt(choice_points(ld, ld.BFR)), :choicepoints)\n"


def m(id, old, new):
    return dict(id=id, file=F, old=old, new=new)


MUTANTS = [
    m("OVFCTX1-M1 env_frames: the count starts at 1 (EXPECTED KILL: the row `env_frames(ld, 0) == 0 && choice_points(ld, 0) == 0`)",
      "    count = 0\n    while fr != 0\n",
      "    count = 1\n    while fr != 0\n"),
    m("OVFCTX1-M2 env_frames: returns one frame less (EXPECTED KILL: the row `env_frames(ld, ld.environment_frame) == 2k`)",
      "        fr = parentFrame(ld, fr)\n    end\n    return count\n",
      "        fr = parentFrame(ld, fr)\n    end\n    return count - 1\n"),
    m("OVFCTX1-M3 env_frames: the frame record's own parent in place of parentFrame's, so the count ends at a query's top frame (EXPECTED KILL: the row `env_frames(ld, ld.environment_frame) == 2k` at k = 2)",
      "        count += 1\n        fr = parentFrame(ld, fr)\n",
      "        count += 1\n        fr = ld.frames[fr].parent\n"),
    m("OVFCTX1-M4 choice_points: the chain ends at the first query boundary, chp = 0 (EXPECTED KILL: the row `choice_points(ld, ld.BFR) == k` at k = 2)",
      "            chp = q.saved_bfr\n",
      "            chp = 0\n"),
    m("OVFCTX1-M5 push_overflow_context: stack_limit without the 8 bytes a position (EXPECTED KILL: the row `c.values[\"stack_limit\"] == 976`)",
      "consInt(8 * ld.stacks_limit ÷ 1024)",
      "consInt(ld.stacks_limit ÷ 1024)"),
    m("OVFCTX1-M6 push_overflow_context: localused reads the trail and trailused the local stack (EXPECTED KILL: the row `c.values[\"localused\"] == want.localused`)",
      _LOCAL + _GLOBAL + _TRAIL,
      _LOCAL.replace(":local) ", ":trail) ") + _GLOBAL + _TRAIL.replace(":trail) ", ":local) ")),
    m("OVFCTX1-M7 push_overflow_context: globalused read again after the dict's cells are allocated (EXPECTED KILL: the row `c.values[\"globalused\"] == 8 * g ÷ 1024` of the testset `no frame`)",
      _GLOBAL,
      _PUSH + "consInt(_used_stack(ld, :global) ÷ 1024), :globalused)\n"),
    m("OVFCTX1-M8 push_overflow_context: depth one more than the frame's level (EXPECTED KILL: the row `r.ctx.values[\"depth\"] == 2k - 1`)",
      "consUInt(level), :depth)",
      "consUInt(level + 1), :depth)"),
    m("OVFCTX1-M9 push_overflow_context: the calls of env_frames and choice_points swapped between their keys (EXPECTED KILL: the row `r.ctx.values[\"environments\"] == 2k`)",
      _ENVS + _CHPS,
      _ENVS.replace("env_frames(ld, fr)", "choice_points(ld, ld.BFR)") +
      _CHPS.replace("choice_points(ld, ld.BFR)", "env_frames(ld, fr)")),
    m("OVFCTX1-M10 push_overflow_context: the guard of the depth pair never true (EXPECTED KILL: the row `sort!(collect(keys(r.ctx.values))) == OVF_KEYS`)",
      "    if fr != 0\n        level = ",
      "    if false\n        level = "),
    m("OVFCTX1-M11 push_overflow_context: the pairs left in push order, no dict_order (EXPECTED KILL: the row `length(ks) == 6 && issorted(ks; lt=<=)`)",
      "    dict_order(ld, dict)                            # dict_order(dict, NULL)\n",
      "    # (no dict_order)\n"),
    m("OVFCTX1-M12 outOfStack!: the ball's context the atom stack_overflow, not the dict (EXPECTED KILL: the testset `the context read in Prolog, as swipl`, whose is_dict(C, T) then fails)",
      "    ld.gstack[p + 2] = ctx                                        # p[2] = ctx\n",
      "    ld.gstack[p + 2] = _atom_word!(ld, mk_sym(T, :stack_overflow))\n"),
]
