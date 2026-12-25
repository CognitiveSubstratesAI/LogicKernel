# ORIGINAL: WAM2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/WAM2.py - the mutation battery of pl-wam.c's exception_hook, isCaughtInOuterQuery, PL_set_query_data and
# PL_query_data (src/pl-wam.jl), of `resumeAfterException`'s `fr_rewritten` reset, and of the per-query user data (`pushQuery!`'s
# `fill!`, `_grow_pool!`'s two slots). Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once), `new`, `targets`,
# optional `equivalent`. KILL names the rows EXPECTED to fail: nothing was compiled or run, the verdicts are the battery's.
# TARGETS (audit D-0238): exception_hook is CALLED from b_throw's rewrite loop since WAM2D, but only test_wam2_swipl.jl defines
# `prolog:prolog_exception_hook/5` clauses (`git grep prolog_exception_hook -- test` = it and the manifest), so the hook-active mutants
# (the loop, exception_hook, resourceException, isCaughtInOuterQuery) stay [W2]; PL_set_query_data and PL_query_data have no caller in
# src/ besides it. `resumeAfterException` is reached by the files that name it (HOOK_RESUME). `pushQuery!`'s `fill!` and `_grow_pool!`'s
# two slots feed `queryFrame.data`, whose only readers are PL_(set_)query_data: test_wam2_swipl.jl and test/foreign/test_query.jl
# (QRY). `suspendTrace`'s two calls in PL_open_query / restore_after_query: [W2] observes the counter, QRY opens NODEBUG queries.
# `resetTracer` is also called by test_top1_pro.jl. The loop runs at most twice (`for rewritten in 0:1`): no mutant can loop forever.
# NOT MUTATED (the test does not reach them, a gap and not an equivalent): `in_hook = true`'s set, the recursive-hook warning,
# the `debug`/`trace` pass-through after the hook query (a hook that changes the status), the catch/3 arm of isCaughtInOuterQuery,
# `PL_same_term`'s negation and `exception_term == 0 ||` (exception_term is 0 after saveWakeup, so the same-term test is not reached
# in a row), a negative offset and an invalid qid of PL_set_query_data; `suspendTrace`'s calls in getSingleChar and pl_break1,
# `PL_rewind_foreign_frame` in b_throw's loop (no row observes it) and the `QF` re-read after the loop (positions do not move).
W2 = "test/core_lang/test_wam2_swipl.jl"
W1 = "test/core_lang/test_wam1_swipl.jl"
T = [W2]
LR18 = "test/core_lang/test_leftrows18.jl"            # isCaughtInOuterQuery too (D-0238)
WG1 = "test/core_lang/test_wamgap1_swipl.jl"            # PL_set_query_data, PL_query_data too
EXC = "test/foreign/test_exceptions_swipl.jl"           # resourceException too
CAUGHT_T = [W2, LR18]
DATA_T = [W2, WG1]
RES_T = [W2, EXC]
HOOK_RESUME = [
    W2,
    W1,
    "test/core_lang/test_g1c_wiring_swipl.jl",
    "test/core_lang/test_gc_frames.jl",
    "test/core_lang/test_local_stack.jl",
    "test/foreign/test_query.jl",
    "test/foreign/test_exceptions_swipl.jl",
    "test/core_lang/test_exception.jl",
]
QRY = [W2, "test/foreign/test_query.jl"]
TARGETS = sorted(set(T) | set(HOOK_RESUME) | set(QRY) | set(CAUGHT_T) | set(DATA_T) | set(RES_T) | {"test/core_lang/test_top1_pro.jl"})   # the baseline's (mutate_ci.py plan reads TARGETS): the union
F = "src/pl-wam.jl"


def m(i, old, new, targets=T, file=F, **kw):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    d.update(kw)
    return d


IN_HOOK = "        if !ld.exception_in_hook\n            ld.exception_in_hook = true\n"
FRAME = "            PL_put_frame(ld, av + 2, fr)\n"
RC_INIT = "            rc = false\n            if catchfr_ref == 0\n"
ARM_FIRST = "            elseif catchfr_ref != 0\n                PL_put_frame(ld, av + 3, parentFrame(ld, catchfr_ref))\n                ld.exception_fr_rewritten = catchfr_ref\n"   # unchanged text, still one match
SKIP = "                    wstate = wakeup_state(\n                        wstate.fid, wstate.outofstack,\n                        wstate.flags | WAKEUP_STATE_SKIP_EXCEPTION\n                    )\n"
DONE = "            restoreWakeup(ld, wstate)                   # done:\n            ld.exception_in_hook = false\n\n            return rc\n"
CAUGHT_END = "    if qf != 0 && (ld.queries[qf].flags & (PL_Q_CATCH_EXCEPTION | PL_Q_PASS_EXCEPTION)) != 0\n        return -1\n    end\n    return 0\n"
SETQ = "        old = q.data[offset + 1]                        # void *old = qid->data[offset]\n        q.data[offset + 1] = data                       # qid->data[offset] = data\n        return old\n"
SETHEAD = "qid::Int, offset::Integer, data::Ptr{Cvoid})\n    if 0 <= offset < PL_MAX_QUERY_DATA"
GETHEAD = "function PL_query_data(ld::PL_local_data, qid::Int, offset::Integer)\n    if 0 <= offset < PL_MAX_QUERY_DATA"
GETRET = "        return ld.queries[QueryFromQid(ld, qid)].data[offset + 1]"
FILL = "    fill!(q.data, Ptr{Cvoid}(0))                # a fresh queryRef: `data[]` is user data, none yet\n"
POOL = "                fill(Ptr{Cvoid}(0), PL_MAX_QUERY_DATA),\n"

MUTANTS = [
    # ---- exception_hook: the guards
    m("WAM2-hook-in-hook-inverted (KILL the rewrite row: a first call takes the recursive-warning arm)",
      IN_HOOK, IN_HOOK.replace("if !ld", "if ld")),
    m("WAM2-hook-no-clauses-inverted (KILL the rewrite row: the hook is skipped when it has clauses)",
      "    if proc.definition.impl_clauses.first_clause !== nothing\n",
      "    if proc.definition.impl_clauses.first_clause === nothing\n"),
    # ---- exception_hook: the arguments
    m("WAM2-hook-ball-in-ex-slot (KILL the rewrite row: Ex arrives bound, rewritten(foo(x)) does not unify)",
      "            PL_put_term(ld, av + 0, ld.exception_bin)\n", "            PL_put_term(ld, av + 1, ld.exception_bin)\n"),
    m("WAM2-hook-frame-in-ex-slot (KILL the rewrite row: Ex arrives bound to the frame)",
      FRAME, FRAME.replace("av + 2", "av + 1")),
    m("WAM2-hook-frame-in-catcher-slot (KILL the args rows: Frame arrives unbound)",
      FRAME, FRAME.replace("av + 2", "av + 3")),
    m("WAM2-hook-outer-query-not-searched (KILL the CatcherFrame 'C' row: none arrives)",
      "            if catchfr_ref == 0\n                catchfr_ref = isCaughtInOuterQuery(",
      "            if catchfr_ref != 0\n                catchfr_ref = isCaughtInOuterQuery("),
    m("WAM2-hook-C-arm-lost (KILL the 'C' row: the parent of frame -1 is read)",
      "            if catchfr_ref == -1\n", "            if catchfr_ref == -2\n"),
    m("WAM2-hook-C-wrong-atom (KILL the 'C' row)",
      "PL_put_atom(ld, av + 3, mk_sym(T, :C))", "PL_put_atom(ld, av + 3, mk_sym(T, :none))"),
    m("WAM2-hook-rewritten-test-inverted (KILL the catch/3 frame rows: the first call is refused)",
      "            elseif catchfr_ref != 0 && catchfr_ref == ld.exception_fr_rewritten\n",
      "            elseif catchfr_ref != 0 && catchfr_ref != ld.exception_fr_rewritten\n"),
    m("WAM2-hook-refusal-answers-true (KILL the second call of the same catch/3 frame: === false)",
      RC_INIT, RC_INIT.replace("rc = false", "rc = true")),
    m("WAM2-hook-frame-not-remembered (KILL the second call of the same frame, and exception_fr_rewritten == fr)",
      ARM_FIRST, ARM_FIRST.replace("                ld.exception_fr_rewritten = catchfr_ref\n", "")),
    m("WAM2-hook-catcher-is-the-frame-itself (KILL the catch/3 frame row: the parent's position is expected)",
      ARM_FIRST, ARM_FIRST.replace("parentFrame(ld, catchfr_ref)", "catchfr_ref")),
    m("WAM2-hook-catcher-arm-for-none (KILL the none rows)",
      "            elseif catchfr_ref != 0\n                PL_put_frame(ld, av + 3, parentFrame",
      "            elseif catchfr_ref == 0\n                PL_put_frame(ld, av + 3, parentFrame"),
    m("WAM2-hook-none-in-frame-slot (KILL the none rows: CatcherFrame arrives unbound)",
      "                PL_put_frame(ld, av + 3, 0)             # puts 'none'\n",
      "                PL_put_frame(ld, av + 2, 0)             # puts 'none'\n"),
    m("WAM2-hook-debug-swapped (KILL the Debug rows)",
      "PL_put_bool(ld, av + 4, ld.debugstatus_debugging)", "PL_put_bool(ld, av + 4, !ld.debugstatus_debugging)"),
    m("WAM2-hook-debug-in-catcher-slot (KILL the args rows: Debug arrives unbound)",
      "PL_put_bool(ld, av + 4, ld.debugstatus_debugging)", "PL_put_bool(ld, av + 3, ld.debugstatus_debugging)"),
    # ---- exception_hook: the outcome
    m("WAM2-hook-success-inverted (KILL the rewrite row: a success is read as a failure)",
      "                rc = PL_next_solution(gd, ld, qid) != 0\n                rc = endCritical(ld) && rc\n",
      "                rc = PL_next_solution(gd, ld, qid) == 0\n                rc = endCritical(ld) && rc\n"),
    m("WAM2-hook-unbound-ex-raised (KILL the unbound row and the rewrite row)",
      "                PL_is_variable(ld, av + 1) || (ex = av + 1)\n", "                PL_is_variable(ld, av + 1) && (ex = av + 1)\n"),
    m("WAM2-hook-hook-exception-ignored (KILL the throw row)",
      "                ex = PL_exception(ld, qid)\n", "                ex = 0\n"),
    m("WAM2-hook-hook-exception-misplaced (KILL the throw row: the raised ball is an unbound variable)",
      "                    PL_put_term(ld, av + 1, ex)\n", "                    PL_put_term(ld, av + 2, ex)\n"),
    m("WAM2-hook-no-raise (KILL the rewrite row: the new ball is not raised)",
      "                PL_raise_exception(ld, ex)          # copy term again\n", ""),
    m("WAM2-hook-ball-restored-over-the-new-one (KILL the rewrite row: restoreWakeup puts the old ball back)",
      SKIP, SKIP.replace("wstate.flags | WAKEUP_STATE_SKIP_EXCEPTION", "wstate.flags")),
    m("WAM2-hook-skip-flag-not-stored (KILL the rewrite row)",
      SKIP, ""),
    m("WAM2-hook-handled-answers-false (KILL the rewrite and throw rows: === true)",
      "                rc = true                           # handled\n", "                rc = false                          # handled\n"),
    m("WAM2-hook-unhandled-answers-true (KILL the fail, unbound and no-clause rows: === false)",
      "                else\n                    rc = false\n                end\n", "                else\n                    rc = true\n                end\n"),
    m("WAM2-hook-done-no-restore (KILL the fail and unbound rows: the pending ball is gone)",
      DONE, DONE.replace("            restoreWakeup(ld, wstate)                   # done:\n", "")),
    m("WAM2-hook-done-flag-kept (KILL every row that reads exception_in_hook)",
      DONE, DONE.replace("            ld.exception_in_hook = false\n", "")),
    m("WAM2-hook-done-answers-false (KILL the rewrite row)",
      DONE, DONE.replace("return rc", "return false")),
    # ---- isCaughtInOuterQuery
    m("WAM2-caught-c-answer-zero (KILL the CATCH and PASS rows: -1 expected)",
      CAUGHT_END, CAUGHT_END.replace("return -1", "return 0"), targets=CAUGHT_T),
    m("WAM2-caught-flag-test-inverted (KILL the NORMAL row, the CATCH row)",
      CAUGHT_END, CAUGHT_END.replace("PL_Q_PASS_EXCEPTION)) != 0", "PL_Q_PASS_EXCEPTION)) == 0"), targets=CAUGHT_T),
    m("WAM2-caught-no-pass-in-mask (KILL the PASS row: 0 for a query that passes to a C caller)",
      CAUGHT_END, CAUGHT_END.replace("(PL_Q_CATCH_EXCEPTION | PL_Q_PASS_EXCEPTION)", "PL_Q_CATCH_EXCEPTION"), targets=CAUGHT_T),
    m("WAM2-caught-no-catch-in-mask (KILL the CATCH row, the 'C' hook row)",
      CAUGHT_END, CAUGHT_END.replace("(PL_Q_CATCH_EXCEPTION | PL_Q_PASS_EXCEPTION)", "PL_Q_PASS_EXCEPTION"), targets=CAUGHT_T),
    m("WAM2-caught-no-query-guard (KILL the row with no query: ld.queries[0])",
      CAUGHT_END, CAUGHT_END.replace("    if qf != 0 && (", "    if true && ("), targets=CAUGHT_T),
    # ---- resumeAfterException
    m("WAM2-resume-keeps-rewritten (KILL the fr_rewritten row: reset by resumeAfterException(clear))",
      "        ld.exception_fr_rewritten = 0                           # LD->exception.fr_rewritten = 0\n", "",
      targets=HOOK_RESUME),
    m("WAM2-resume-resets-without-clear (KILL the fr_rewritten row: kept without `clear`)",
      "    if clear\n        ld.exception_term = 0\n        ld.exception_fr_rewritten = 0                           # LD->exception.fr_rewritten = 0\n",
      "    ld.exception_fr_rewritten = 0\n    if clear\n        ld.exception_term = 0\n", targets=HOOK_RESUME),
    # ---- PL_set_query_data / PL_query_data
    m("WAM2-setdata-answers-new (KILL the old-value rows)", SETQ, SETQ.replace("return old", "return data"), targets=DATA_T),
    m("WAM2-setdata-no-store (KILL the read-back rows)", SETQ, SETQ.replace("q.data[offset + 1] = data", "q.data[offset + 1] = old"), targets=DATA_T),
    m("WAM2-setdata-offset-zero-based (KILL the set rows: index 0)", SETQ, SETQ.replace("offset + 1", "offset"), targets=DATA_T),
    m("WAM2-setdata-limit-open (KILL the offset 2 refusal: BoundsError is not an ErrorException)",
      SETHEAD, SETHEAD.replace("offset < PL_MAX_QUERY_DATA", "offset <= PL_MAX_QUERY_DATA"), targets=DATA_T),
    m("WAM2-getdata-limit-open (KILL the offset 2 refusal)",
      GETHEAD, GETHEAD.replace("offset < PL_MAX_QUERY_DATA", "offset <= PL_MAX_QUERY_DATA"), targets=DATA_T),
    m("WAM2-getdata-ignores-offset (KILL the slot 1 rows)", GETRET, GETRET.replace("[offset + 1]", "[1]"), targets=DATA_T),
    m("WAM2-getdata-next-slot (KILL the slot rows)", GETRET, GETRET.replace("offset + 1", "offset + 2"), targets=DATA_T),
    # WAM2-getdata-no-qid-check DELETED: the carried PL_query_data has no `qf == 0` test (QueryFromQid of a closed qid is 0 and `ld.queries[0]` raises on its own); no line left to mutate.
    m("WAM2-max-query-data-three (KILL the PL_MAX_QUERY_DATA == 2 row)",
      "const PL_MAX_QUERY_DATA = 2\n", "const PL_MAX_QUERY_DATA = 3\n", file="src/SWI-Prolog.jl"),
    # ---- resourceException (pl-wam.c:2271): keeps resource errors away from the hook
    m("WAM2-resexc-functor-error2-negated (KILL the resourceException rows: error(resource_error(memory),_) is no resource ball)",
      "        ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2)\n",
      "        ld.gstack[valPtr(w)] !=\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2)\n", targets=RES_T),
    m("WAM2-resexc-resource-functor-always (KILL the type_error row: its inner compound answers the resource word)",
      "            lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :resource_error)), 1)\n",
      "            ld.gstack[valPtr(wa)]\n", targets=RES_T),
    m("WAM2-resexc-no-inner-deref (KILL the resourceException rows: the compound itself is returned)",
      "            kb, wb, _ = _deref_loc(ld, valPtr(wa) + 1)  # p = argTermP(*p, 0); deRef(p)\n            return kb == DU_CELL ? word(0) : wb     # return *p\n",
      "            return wa\n", targets=RES_T),
    m("WAM2-resexc-first-arg-skipped (KILL the resourceException rows: the second argument of error/2 is read)",
      "        ka, wa, _ = _deref_loc(ld, valPtr(w) + 1)   # p = argTermP(*p, 0); deRef(p)\n",
      "        ka, wa, _ = _deref_loc(ld, valPtr(w) + 2)   # p = argTermP(*p, 0); deRef(p)\n", targets=RES_T),
    m("WAM2-resexc-answers-one (KILL the non-resource rows: 0 expected)",
      "    end\n\n    return word(0)\nend\n\n# PORT: pl-wam.c handles_unwind", "    end\n\n    return word(1)\nend\n\n# PORT: pl-wam.c handles_unwind", targets=RES_T),
    # ---- b_throw's rewrite loop (pl-vmi.c:4996-5043) and suspendTrace
    m("WAM2-loop-suspend-test-dropped (KILL the NODEBUG row: the hook is offered a ball raised in a PL_Q_NODEBUG query)",
      "        if ld.debugstatus_suspendTrace == 0 && bt_rewritten == 0 &&",
      "        if bt_rewritten == 0 &&"),
    m("WAM2-loop-rewritten-test-dropped (KILL t5: w(w(foo(x))), the hook is offered the rewritten ball again)",
      "        if ld.debugstatus_suspendTrace == 0 && bt_rewritten == 0 &&",
      "        if ld.debugstatus_suspendTrace == 0 &&"),
    m("WAM2-loop-unwind-test-dropped (KILL t8(0): unwind(_) is offered to the hook)",
      "            uncachableException(ld, ld.exception_term) == 0 &&      # !uncachableException(exception_term)\n", ""),
    m("WAM2-loop-resource-test-dropped (KILL t3: error(resource_error(_),c) is not offered)",
      "            resourceException(ld, ld.exception_term) == 0           # !resourceException(exception_term)\n",
      "            true                                                    # !resourceException(exception_term)\n"),
    m("WAM2-loop-continue-is-break (KILL t6: the second findCatcher round does not run, the rewritten ball is not caught)",
      "                continue\n            end\n        end\n        break\n", "                break\n            end\n        end\n        break\n"),
    m("WAM2-loop-caught-flag-kept (KILL t1: the rewritten ball is not found uncaught)",
      "                    ld.frames[bt_catchfr].flags &= ~FR_CAUGHT  # clear((LocalFrame)valTermRef(catchfr_ref), FR_CAUGHT)\n", ""),
    m("WAM2-suspend-raise-lowers (KILL the suspendTrace counter rows: 2 expected)",
      "ld.debugstatus_suspendTrace += 1        # debugstatus.suspendTrace++",
      "ld.debugstatus_suspendTrace -= 1        # debugstatus.suspendTrace++", file="src/pl-trace.jl", targets=QRY),
    m("WAM2-reset-keeps-suspend (KILL the resetTracer row: the count survives)",
      "    ld.debugstatus_suspendTrace = 0             # debugstatus.suspendTrace = 0\n", "", file="src/pl-trace.jl",
      targets=QRY + ["test/core_lang/test_top1_pro.jl"]),
    m("WAM2-open-query-no-suspend (KILL the NODEBUG rows: the count stays 0 inside the query)",
      "        suspendTrace(ld, true)                              # suspendTrace(true)\n", "", targets=QRY),
    m("WAM2-close-query-no-resume (KILL the NODEBUG rows: the count stays raised after the query)",
      "        suspendTrace(ld, false)                     #   suspendTrace(false)\n", "", targets=QRY),
    # ---- the data of a reused query record (pushQuery!, _grow_pool!: shared by every file that opens a query)
    m("WAM2-push-data-kept (KILL the reused-record row: q3 == q2 has empty data)", FILL, "", targets=QRY),
    m("WAM2-push-data-nonnull (KILL the first row: the slots read C_NULL)",
      FILL, FILL.replace("fill!(q.data, Ptr{Cvoid}(0))", "fill!(q.data, Ptr{Cvoid}(1))"), targets=QRY),
    m("WAM2-pool-one-slot (KILL the slot 1 rows: BoundsError)", POOL, POOL.replace("fill(Ptr{Cvoid}(0), PL_MAX_QUERY_DATA)", "fill(Ptr{Cvoid}(0), 1)"),
      targets=QRY, file="src/pl-gc.jl"),
    m("WAM2-pool-three-slots (EQUIVALENT)", POOL, POOL.replace("fill(Ptr{Cvoid}(0), PL_MAX_QUERY_DATA)", "fill(Ptr{Cvoid}(0), 3)"),
      targets=QRY, file="src/pl-gc.jl",
      equivalent="src/pl-wam.jl PL_set_query_data (3466) and PL_query_data (3480) (the `0 <= offset < PL_MAX_QUERY_DATA` guards) refuse every offset above 1, so a third slot is never read or written; PL_open_query's `fill!(q.data, Ptr{Cvoid}(0))` (3363) resets whatever the vector holds, and `queryFrame.data` has no other reader in src/."),
]
