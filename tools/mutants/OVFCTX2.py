# ORIGINAL: OVFCTX2's mutant list: the overflow context's optional key (src/pl-alloc.jl, step 2).
# tools/mutants/OVFCTX2.py
# TARGETS (audit D-0238): as OVFCTX1.py's, every test file that raises a stack overflow or calls what builds its context.
# The kills named in the ids are EXPECTATIONS read off the test rows. At df646ebf (run 46675412783) M1, M2, M4, M5 and
# M6 were caught and M3 survived; M3 against the rows added since, and M7, have not been run.
# Every `old` was counted EXACTLY once in its file; `new` != `old`; no duplicate id.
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


def m(id, old, new):
    return dict(id=id, file=F, old=old, new=new)


MUTANTS = [
    m("OVFCTX2-M1 push_overflow_context: the names cycle and non_terminating swapped (EXPECTED KILL: test_stack_overflow_swipl.jl, `ours == want`)",
      "is_cycle ? :cycle : :non_terminating",
      "is_cycle ? :non_terminating : :cycle"),
    m("OVFCTX2-M2 push_overflow_context: no search for a recursion at low room (EXPECTED KILL: test_stack_overflow_swipl.jl, `ours == want`)",
      "    if ld.lMax - ld.lTop < ld.local_def_spare + LOCAL_MARGIN ",
      "    if false "),
    # M3 SURVIVED run 46675412783 at df646ebf [reached 16 times]: the white-box rows of that tree all went the low-room way
    # (M7's call): a local stack that has not grown has less room than `local_def_spare + LOCAL_MARGIN`.
    m("OVFCTX2-M3 push_overflow_context: four frames of the stack at ample room (EXPECTED KILL: the testset `the stack key with room on the local stack`, the row `length(r.ctx.optional.frames) == 5`)",
      "        depth = top_of_stack(ld, fr, ce, 5)\n        if depth != 0\n",
      "        depth = top_of_stack(ld, fr, ce, 4)\n        if depth != 0\n"),
    m("OVFCTX2-M4 push_goal: the level one more than the frame's (EXPECTED KILL: the row `r.ctx.optional.frames[1].level == 2k - 1`)",
      "consInt(Int64(levelFrame(f)))",
      "consInt(Int64(levelFrame(f)) + 1)"),
    m("OVFCTX2-M5 push_cycle: the list ends one cell early (EXPECTED KILL: the row `length(r.ctx.optional.frames) == min(2k, 5)`)",
      "        if i + 1 < depth\n",
      "        if i + 2 < depth\n"),
    m("OVFCTX2-M6 push_overflow_context: the final functor one pair short (EXPECTED KILL: the testset `8 keys, as swipl`)",
      "dict_functor(ld, (p - dict - 2) ÷ 2)",
      "dict_functor(ld, (p - dict - 2) ÷ 2 - 1)"),
    # `old` starts at the arm's `if`, a statement start: the reach probe goes before `old`, so before an `elseif` it would
    # count the arm above. Its count is the low-room way's entries.
    m("OVFCTX2-M7 push_overflow_context: four frames of the stack at low room, no recursion found (EXPECTED KILL: the row `length(r.ctx.optional.frames) == min(2k, 5)` at k = 3)",
      "        if depth != 0\n            p = push_stack(ld, ce, depth, is_cycle ? :cycle : :non_terminating, p)\n        elseif (depth = top_of_stack(ld, fr, ce, 5)) != 0\n",
      "        if depth != 0\n            p = push_stack(ld, ce, depth, is_cycle ? :cycle : :non_terminating, p)\n        elseif (depth = top_of_stack(ld, fr, ce, 4)) != 0\n"),
]
