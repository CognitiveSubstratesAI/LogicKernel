# ORIGINAL: THR-A26's mutant list — no swipl-devel counterpart.
# tools/mutants/THRA26.py — the mutation battery of THR-A26 (src/pl-thread.jl, section "THR-A26": new_wait_area, free_wait_area, free_thread_wait,
# ensure_wait_area_module, ensure_waiting_for, register_waiting, unregister_waiting, add_wch, add_wait_for_module, thread_wait_preds, unify_modified,
# wait_filter_satisfied, signal_waiting_thread, updating, signal_waiting_threads, wakeupThreadsModule, wakeupThreads, the two option tables,
# pl_thread_wait2_va = thread_wait/2 and pl_thread_update2_va = thread_update/2), run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's (as THRA24.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# Killed by test/core_lang/test_thra26_swipl.jl (each id names its testset). TARGETS are that file alone (D-0238) for the A26 rows; the list is widened at the end of the file for the A30 rows: `git grep -l` over test/ finds no
# other test that calls any of these functions (test_thr_t5_class_a_swipl.jl names thread_wait/2 in a comment only; the section has no other caller
# in src/ but `setLastModifiedPredicate!` (src/pl-proc.jl, since THR-A29), which calls `wakeupThreads` on every assert/retract of a dynamic predicate: with no
# waiter registered that is a no-op, so only a row that makes `wakeupThreads` throw would reach other test files; no such row exists; TARGETS stay the one file).
# NOT MUTATED, with the reason (the handoff, block "THR-A28 DONE", repeats them with file:line):
#   * `new_wait_area` (one constructor call, nothing to change that a test could tell);
#   * `ensure_wait_area_module`'s inner `if m.wait === nothing` and its `won || free_wait_area(wa)`: the race arms, one task takes the lock alone (equivalent);
#   * `register_waiting`'s `c.next = nothing` / `c.prev = nothing` (a fresh cell has both nothing: equivalent);
#   * `signal_waiting_threads`' `lock_` made true (the lock is reentrant: equivalent) and its `cv_broadcast` (the waiter is woken by the broadcast
#     of `thread_update/2` too, and the producer side is OWED: no test can tell);
#   * `wakeupThreadsModule`'s `wch.flags` and its `wa.w_head !== nothing` (a module channel never reads the flags; the loop over an empty chain does nothing);
#   * `thread_update/2`'s `lock_` (reentrant lock), its default notify (one waiter only), `cv_broadcast`/`cv_signal` swapped (one waiter), and
#     `twf.updating = mc` (no goal of a test calls `signal_waiting_threads` from inside the update).
# NO MUTANT HANGS: no row lets a bound `modified(foo)` through (the goal would never be tried again with no deadline), none passes the term 0 to
# `unify_modified`, no row removes the exit or the advance of a loop (`c = c.next`, `mc = mc.prev`, the `while true` exits of thread_wait/2, the loop
# of `thread_wait_preds`), none drops an `unlock` (a waiter task that ends holding the area's lock would block the calling task for ever), and every
# waiting row of the test has a deadline (`timeout(10)` at most) of its own: a broken wake-up shows as a false answer after the deadline.
# Verdicts: written by the battery, not yet run. Every `old` was counted exactly once in src/pl-thread.jl (python3 -I, no Julia run).
A26 = "test/core_lang/test_thra26_swipl.jl"
TARGETS = [A26]
ALLOC_TARGETS = TARGETS
TH = "src/pl-thread.jl"


def M(n, what, old, new, targets=None):
    return dict(id="A26-M%d %s" % (n, what), file=TH, targets=targets or [A26], old=old, new=new)


_ROWS = [
    # ---- free_wait_area / free_thread_wait (r01) ----
    ("free_thread_wait: the record is kept (KILL r01)",
     "        ld.thread_waiting_for = nothing\n        empty!(twf.channels)\n    end\n    return nothing",
     "        empty!(twf.channels)\n    end\n    return nothing", None),
    ("free_thread_wait: the channels are kept (KILL r01)",
     "        ld.thread_waiting_for = nothing\n        empty!(twf.channels)\n",
     "        ld.thread_waiting_for = nothing\n", None),
    ("free_thread_wait: the test of the record is dropped (KILL r01)",
     "    twf = ld.thread_waiting_for\n    if twf !== nothing\n        ld.thread_waiting_for = nothing",
     "    twf = ld.thread_waiting_for\n    if true\n        ld.thread_waiting_for = nothing", None),
    # ---- ensure_wait_area_module / ensure_waiting_for (r01) ----
    ("ensure_wait_area_module: a new area on every call (KILL r01)",
     "function ensure_wait_area_module(gd::PL_global_data, m::module_t)::Bool\n    if m.wait === nothing",
     "function ensure_wait_area_module(gd::PL_global_data, m::module_t)::Bool\n    if true", None),
    ("ensure_wait_area_module: the area is not stored (KILL r01)",
     "            m.wait = wa\n            won = true", "            won = true", None),
    ("ensure_wait_area_module: answers false (KILL r01)",
     "        won || free_wait_area(wa)\n    end\n    return true", "        won || free_wait_area(wa)\n    end\n    return false", None),
    ("ensure_waiting_for: the record is made when there is one (KILL r01)",
     "    if ld.thread_waiting_for === nothing\n        ld.thread_waiting_for = thread_wait_for{T}()",
     "    if ld.thread_waiting_for !== nothing\n        ld.thread_waiting_for = thread_wait_for{T}()", None),
    ("ensure_waiting_for: answers false (KILL r01)",
     "        ld.thread_waiting_for = thread_wait_for{T}()\n    end\n    return true",
     "        ld.thread_waiting_for = thread_wait_for{T}()\n    end\n    return false", None),
    # ---- register_waiting (r02) ----
    ("register_waiting: a registered thread registers again (KILL r02)",
     "    c = twf.registered\n    if c === nothing\n        c = thread_dcell(ld, nothing, nothing)",
     "    c = twf.registered\n    if true\n        c = thread_dcell(ld, nothing, nothing)", None),
    ("register_waiting: the tail is not linked back (KILL r02)",
     "            c.prev = t\n            c.next = nothing\n            t.next = c", "            c.next = nothing\n            t.next = c", None),
    ("register_waiting: the old tail is not linked forward (KILL r02)",
     "            c.prev = t\n            c.next = nothing\n            t.next = c\n", "            c.prev = t\n            c.next = nothing\n", None),
    ("register_waiting: the tail is not moved (KILL r02)",
     "            t.next = c\n            wa.w_tail = c\n        else", "            t.next = c\n        else", None),
    ("register_waiting: the head of an empty chain is not set (KILL r02)",
     "            wa.w_tail = c\n            wa.w_head = c\n            c.next = nothing", "            wa.w_tail = c\n            c.next = nothing", None),
    ("register_waiting: the tail of an empty chain is not set (KILL r02)",
     "            wa.w_tail = c\n            wa.w_head = c\n            c.next = nothing", "            wa.w_head = c\n            c.next = nothing", None),
    ("register_waiting: the cell is not remembered (KILL r02)",
     "        PL_UNLOCK(gd, L_MISC)\n        twf.registered = c\n    end\n    return c",
     "        PL_UNLOCK(gd, L_MISC)\n    end\n    return c", None),
    # ---- unregister_waiting (r02) ----
    ("unregister_waiting: a thread that is not registered (KILL r02)",
     "    c = twf.registered\n    if c !== nothing\n        twf.registered = nothing",
     "    c = twf.registered\n    if true\n        twf.registered = nothing", None),
    ("unregister_waiting: the cell is not forgotten (KILL r02)",
     "    if c !== nothing\n        twf.registered = nothing\n        wa = m.wait::thread_wait_area",
     "    if c !== nothing\n        wa = m.wait::thread_wait_area", None),
    ("unregister_waiting: the next cell keeps the old back link (KILL r02)",
     "            c.next.prev = c.prev\n        else", "        else", None),
    ("unregister_waiting: the tail becomes the next cell (KILL r02)",
     "            wa.w_tail = c.prev\n        end", "            wa.w_tail = c.next\n        end", None),
    ("unregister_waiting: the previous cell keeps the old forward link (KILL r02)",
     "            c.prev.next = c.next\n        else", "        else", None),
    ("unregister_waiting: the head becomes the previous cell (KILL r02)",
     "            wa.w_head = c.next\n        end", "            wa.w_head = c.prev\n        end", None),
    ("unregister_waiting: the test of the next cell is inverted (KILL r02)",
     "        if c.next !== nothing\n            c.next.prev = c.prev", "        if c.next === nothing\n            c.next.prev = c.prev", None),
    ("unregister_waiting: the test of the previous cell is inverted (KILL r02)",
     "        if c.prev !== nothing\n            c.prev.next = c.next", "        if c.prev === nothing\n            c.prev.next = c.next", None),
    # ---- add_wch (r03) ----
    ("add_wch: the channel is not reset before the copy (KILL r03)",
     "    wch.signalled = false\n    twf = ld.thread_waiting_for::thread_wait_for{T}\n    push!(",
     "    twf = ld.thread_waiting_for::thread_wait_for{T}\n    push!(", None),
    ("add_wch: the copy has the type of the db (KILL r03)",
     "thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, wch.obj)",
     "thread_wait_channel{T}(TWF_DB, wch.signalled, wch.flags, wch.generation, wch.obj)", None),
    ("add_wch: the copy is signalled (KILL r03)",
     "thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, wch.obj)",
     "thread_wait_channel{T}(wch.type, true, wch.flags, wch.generation, wch.obj)", None),
    ("add_wch: the copy has no flags (KILL r03)",
     "thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, wch.obj)",
     "thread_wait_channel{T}(wch.type, wch.signalled, UInt32(0), wch.generation, wch.obj)", None),
    ("add_wch: the copy has generation 0 (KILL r03)",
     "thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, wch.obj)",
     "thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, gen_t(0), wch.obj)", None),
    ("add_wch: the copy has no object (KILL r03)",
     "thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, wch.obj)",
     "thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, nothing)", None),
    ("add_wch: the channel itself is pushed (KILL r03)",
     "        thread_wait_channel{T}(wch.type, wch.signalled, wch.flags, wch.generation, wch.obj)\n    )\n    return true",
     "        wch\n    )\n    return true", None),
    ("add_wch: the channel goes to the front (KILL r03)",
     "    push!(\n        twf.channels,\n        thread_wait_channel{T}(", "    pushfirst!(\n        twf.channels,\n        thread_wait_channel{T}(", None),
    ("add_wch: answers false (KILL r03)",
     "wch.generation, wch.obj)\n    )\n    return true", "wch.generation, wch.obj)\n    )\n    return false", None),
    # ---- add_wait_for_module (r03) ----
    ("add_wait_for_module: the channel is a db channel (KILL r03)",
     "    wch.type = TWF_MODULE\n    wch.obj = m\n    wch.generation = m.last_modified",
     "    wch.type = TWF_DB\n    wch.obj = m\n    wch.generation = m.last_modified", None),
    ("add_wait_for_module: the channel has no module (KILL r03)",
     "    wch.obj = m\n    wch.generation = m.last_modified", "    wch.generation = m.last_modified", None),
    ("add_wait_for_module: the generation is 0 (KILL r03)",
     "    wch.generation = m.last_modified\n    set(m, M_WAITED_FOR)", "    wch.generation = gen_t(0)\n    set(m, M_WAITED_FOR)", None),
    ("add_wait_for_module: the module is not flagged (KILL r03)",
     "    set(m, M_WAITED_FOR)\n    return add_wch(ld, wch)", "    return add_wch(ld, wch)", None),
    ("add_wait_for_module: the channel is not added (KILL r03)",
     "    set(m, M_WAITED_FOR)\n    return add_wch(ld, wch)", "    set(m, M_WAITED_FOR)\n    return true", None),
    # ---- thread_wait_preds (r04) ----
    ("thread_wait_preds: a predicate is waited for on assert only (KILL r04)",
     "        wch.flags = TWF_ASSERT | TWF_RETRACT\n", "        wch.flags = TWF_ASSERT\n", None),
    ("thread_wait_preds: -P clears the retract bit (KILL r04)",
     "            wch.flags &= ~TWF_ASSERT\n", "            wch.flags &= ~TWF_RETRACT\n", None),
    ("thread_wait_preds: +P clears the assert bit (KILL r04)",
     "            wch.flags &= ~TWF_RETRACT\n", "            wch.flags &= ~TWF_ASSERT\n", None),
    ("thread_wait_preds: -P is taken for +P (KILL r04)",
     "if PL_is_functor(ld, head, mk_sym(T, :-), 1)", "if PL_is_functor(ld, head, mk_sym(T, :+), 1)", None),
    ("thread_wait_preds: -P is not stripped (KILL r04)",
     "            wch.flags &= ~TWF_ASSERT\n            _PL_get_arg(ld, 1, head, head)\n",
     "            wch.flags &= ~TWF_ASSERT\n", None),
    ("thread_wait_preds: +P is not stripped (KILL r04)",
     "            wch.flags &= ~TWF_RETRACT\n            _PL_get_arg(ld, 1, head, head)\n",
     "            wch.flags &= ~TWF_RETRACT\n", None),
    ("thread_wait_preds: a bad indicator goes on (KILL r04)",
     "        arity < 0 && return false\n", "", None),
    ("thread_wait_preds: the test of the module is inverted (KILL r04)",
     "        if m.index != mi2\n", "        if m.index == mi2\n", None),
    ("thread_wait_preds: the external procedure answers true (KILL r04)",
     "mk_sym(T, :external_procedure), head\n            )\n            return false", "mk_sym(T, :external_procedure), head\n            )\n            return true", None),
    ("thread_wait_preds: the formal of an external procedure is another (KILL r04)",
     "mk_sym(T, :thread_wait),\n                mk_sym(T, :external_procedure), head", "mk_sym(T, :thread_wait),\n                mk_sym(T, :procedure), head", None),
    ("thread_wait_preds: the formal of a thread-local predicate is another (KILL r04)",
     "mk_sym(T, :thread_wait),\n                mk_sym(T, :thread_local), head", "mk_sym(T, :thread_wait),\n                mk_sym(T, :local), head", None),
    ("thread_wait_preds: the culprit of a permission error is another (KILL r04)",
     "mk_sym(T, :thread_wait),\n                mk_sym(T, :thread_local), head", "mk_sym(T, :thread_wait),\n                mk_sym(T, :thread_local), preds", None),
    ("thread_wait_preds: the channel is a module channel (KILL r04)",
     "        wch.type = TWF_PREDICATE\n        wch.obj = def\n        wch.generation", "        wch.type = TWF_MODULE\n        wch.obj = def\n        wch.generation", None),
    ("thread_wait_preds: the channel has no predicate (KILL r04)",
     "        wch.obj = def\n        wch.generation = _wait_def_last_modified(gd, def)", "        wch.generation = _wait_def_last_modified(gd, def)", None),
    ("thread_wait_preds: the generation is one too high (KILL r04)",
     "        wch.generation = _wait_def_last_modified(gd, def)\n", "        wch.generation = _wait_def_last_modified(gd, def) + 1\n", None),
    ("thread_wait_preds: the test of thread-local is inverted (KILL r04)",
     "        if (def.flags & P_THREAD_LOCAL) != 0\n", "        if (def.flags & P_THREAD_LOCAL) == 0\n", None),
    ("thread_wait_preds: a thread-local predicate answers true (KILL r04)",
     "mk_sym(T, :thread_local), head\n            )\n            return false", "mk_sym(T, :thread_local), head\n            )\n            return true", None),
    ("thread_wait_preds: the predicate is not flagged (KILL r04)",
     "        set(def, P_WAITED_FOR)\n", "", None),
    ("thread_wait_preds: the channel is not added (KILL r04)",
     "        add_wch(ld, wch)\n    end\n\n    return true", "    end\n\n    return true", None),
    ("thread_wait_preds: answers false (KILL r04)",
     "        add_wch(ld, wch)\n    end\n\n    return true", "        add_wch(ld, wch)\n    end\n\n    return false", None),
    # ---- unify_modified (r05) ----
    ("unify_modified: the record is ignored (KILL r05)",
     "    twf = ld.thread_waiting_for\n    if twf !== nothing\n        head = PL_new_term_ref(ld)",
     "    twf = ld.thread_waiting_for\n    if false\n        head = PL_new_term_ref(ld)", None),
    ("unify_modified: the list is built on a fresh term (KILL r05)",
     "        tail = PL_copy_term_ref(ld, t)\n        m = gd.modules", "        tail = PL_new_term_ref(ld)\n        m = gd.modules", None),
    ("unify_modified: all channels but the predicates are visited (KILL r05)",
     "            if ch.type == TWF_PREDICATE\n                def = ch.obj::definition{T}",
     "            if ch.type != TWF_PREDICATE\n                def = ch.obj::definition{T}", None),
    ("unify_modified: an unchanged generation is listed (KILL r05)",
     "                if ch.generation != _wait_def_last_modified(gd, def)\n",
     "                if ch.generation == _wait_def_last_modified(gd, def)\n", None),
    ("unify_modified: the generation compare is greater-than (KILL r05)",
     "                if ch.generation != _wait_def_last_modified(gd, def)\n",
     "                if ch.generation > _wait_def_last_modified(gd, def)\n", None),
    ("unify_modified: the list of the modified is not closed (KILL r05)",
     "        return PL_unify_nil(ld, tail)\n    end\n\n    return PL_unify_nil(ld, t)",
     "        return true\n    end\n\n    return PL_unify_nil(ld, t)", None),
    ("unify_modified: no record leaves the term unbound (KILL r05)",
     "        return PL_unify_nil(ld, tail)\n    end\n\n    return PL_unify_nil(ld, t)",
     "        return PL_unify_nil(ld, tail)\n    end\n\n    return true", None),
    ("unify_modified: a failed list unification goes on (KILL r05)",
     "                        !unify_definition(\n                        gd, ld, m, head, def, 0, GP_HIDESYSTEM | GP_NAMEARITY\n                    )\n                        return false",
     "                        !unify_definition(\n                        gd, ld, m, head, def, 0, GP_HIDESYSTEM | GP_NAMEARITY\n                    )\n                        return true", None),
    # ---- wait_filter_satisfied (r06) ----
    ("wait_filter_satisfied: the flag is not cleared (KILL r06)",
     "    signalled = twf.signalled\n    twf.signalled = false\n", "    signalled = twf.signalled\n", None),
    ("wait_filter_satisfied: answers the flag after the clear (KILL r06)",
     "    twf.signalled = false\n    return signalled", "    twf.signalled = false\n    return twf.signalled", None),
    ("wait_filter_satisfied: answers the negation (KILL r06)",
     "    twf.signalled = false\n    return signalled", "    twf.signalled = false\n    return !signalled", None),
    # ---- signal_waiting_thread (r07) ----
    ("signal_waiting_thread: a signalled thread is signalled again (KILL r07)",
     "if twf !== nothing && !twf.signalled && ld.transaction.generation == 0", "if twf !== nothing && twf.signalled && ld.transaction.generation == 0", None),
    ("signal_waiting_thread: a thread in a transaction is signalled (KILL r07)",
     "if twf !== nothing && !twf.signalled && ld.transaction.generation == 0", "if twf !== nothing && !twf.signalled", None),
    ("signal_waiting_thread: only a thread in a transaction is signalled (KILL r07)",
     "if twf !== nothing && !twf.signalled && ld.transaction.generation == 0", "if twf !== nothing && !twf.signalled && ld.transaction.generation != 0", None),
    ("signal_waiting_thread: a thread without a record is tested (KILL r07)",
     "if twf !== nothing && !twf.signalled && ld.transaction.generation == 0", "if !twf.signalled && ld.transaction.generation == 0", None),
    ("signal_waiting_thread: a module change is no change (KILL r07)",
     "        if wch.type == TWF_PREDICATE || wch.type == TWF_MODULE\n", "        if wch.type == TWF_PREDICATE\n", None),
    ("signal_waiting_thread: a predicate change is no change (KILL r07)",
     "        if wch.type == TWF_PREDICATE || wch.type == TWF_MODULE\n", "        if wch.type == TWF_MODULE\n", None),
    ("signal_waiting_thread: the module of a predicate is not looked up (KILL r07)",
     "                m = gd.modules[def.module_]\n            else", "                m = MODULE_user(gd)\n            else", None),
    ("signal_waiting_thread: the db channel is not marked (KILL r07)",
     "                if ch.type == TWF_DB\n                    ch.signalled = true\n                    done += 1",
     "                if ch.type == TWF_DB\n                    done += 1", None),
    ("signal_waiting_thread: the db channel is not counted (KILL r07)",
     "                if ch.type == TWF_DB\n                    ch.signalled = true\n                    done += 1",
     "                if ch.type == TWF_DB\n                    ch.signalled = true", None),
    ("signal_waiting_thread: the module channel of another module is hit (KILL r07)",
     "                    if ch.obj === m\n", "                    if ch.obj !== m\n", None),
    ("signal_waiting_thread: the module channel is not marked (KILL r07)",
     "                    if ch.obj === m\n                        ch.signalled = true\n                        done += 1",
     "                    if ch.obj === m\n                        done += 1", None),
    ("signal_waiting_thread: the module channel is not counted (KILL r07)",
     "                    if ch.obj === m\n                        ch.signalled = true\n                        done += 1",
     "                    if ch.obj === m\n                        ch.signalled = true", None),
    ("signal_waiting_thread: the flags of a predicate channel are not compared (KILL r07)",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n", "                    if ch.obj === def\n", None),
    ("signal_waiting_thread: the predicate or the flags are enough (KILL r07)",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n", "                    if ch.obj === def || (ch.flags & wch.flags) != 0\n", None),
    ("signal_waiting_thread: the flags are or-ed (KILL r07)",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n", "                    if ch.obj === def && (ch.flags | wch.flags) != 0\n", None),
    ("signal_waiting_thread: the flags must not meet (KILL r07)",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n", "                    if ch.obj === def && (ch.flags & wch.flags) == 0\n", None),
    ("signal_waiting_thread: the predicate channel is not marked (KILL r07)",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n                        ch.signalled = true\n                        done += 1",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n                        done += 1", None),
    ("signal_waiting_thread: the predicate channel is not counted (KILL r07)",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n                        ch.signalled = true\n                        done += 1",
     "                    if ch.obj === def && (ch.flags & wch.flags) != 0\n                        ch.signalled = true", None),
    ("signal_waiting_thread: the thread is not marked signalled (KILL r07)",
     "        done != 0 && (twf.signalled = true)\n", "", None),
    ("signal_waiting_thread: the thread is marked when nothing was hit (KILL r07)",
     "        done != 0 && (twf.signalled = true)\n", "        twf.signalled = true\n", None),
    # ---- updating (r08) ----
    ("updating: the cells are not read (KILL r08)",
     "        mc = twf.updating\n        while mc !== nothing", "        mc = nothing\n        while mc !== nothing", None),
    ("updating: only the newest cell is read (KILL r08)",
     "            mc = mc.prev\n        end\n    end\n    return false", "            mc = nothing\n        end\n    end\n    return false", None),
    ("updating: another module is found (KILL r08)",
     "            mc.module_ === m && return true", "            mc.module_ !== m && return true", None),
    ("updating: a module being updated is not found (KILL r08)",
     "            mc.module_ === m && return true", "            mc.module_ === m && return false", None),
    ("updating: answers true at the end (KILL r08)",
     "            mc = mc.prev\n        end\n    end\n    return false", "            mc = mc.prev\n        end\n    end\n    return true", None),
    # ---- signal_waiting_threads (r09) ----
    ("signal_waiting_threads: an updating thread signals (KILL r09)",
     "    updating(ld, m) && return 0\n    wa = m.wait::thread_wait_area\n    done = 0\n    lock_ && lock(wa.mutex)",
     "    wa = m.wait::thread_wait_area\n    done = 0\n    lock_ && lock(wa.mutex)", None),
    ("signal_waiting_threads: the caller never takes the lock (KILL r09)",
     "    lock_ = twf === nothing || twf.locked !== m         # do we already hold it? (SYNC: 10.1.21)\n",
     "    lock_ = false\n", None),
    ("signal_waiting_threads: the lock is not taken (KILL r09)",
     "    done = 0\n    lock_ && lock(wa.mutex)\n    try\n        c = wa.w_head",
     "    done = 0\n    try\n        c = wa.w_head", None),
    ("signal_waiting_threads: the chain is read from the tail (KILL r09)",
     "        c = wa.w_head\n        while c !== nothing\n            done += signal_waiting_thread(",
     "        c = wa.w_tail\n        while c !== nothing\n            done += signal_waiting_thread(", None),
    ("signal_waiting_threads: only the last count is kept (KILL r09)",
     "            done += signal_waiting_thread(gd, c.ld::PL_local_data{T}, wch)\n",
     "            done = signal_waiting_thread(gd, c.ld::PL_local_data{T}, wch)\n", None),
    ("signal_waiting_threads: the count is doubled (KILL r09)",
     "    finally\n        lock_ && unlock(wa.mutex)\n    end\n    return done\nend",
     "    finally\n        lock_ && unlock(wa.mutex)\n    end\n    return 2 * done\nend", None),
    # ---- wakeupThreadsModule (r09) ----
    ("wakeupThreadsModule: the test of the chain is inverted (KILL r09)",
     "    wa = m.wait\n    if wa !== nothing && wa.w_head !== nothing\n        wch = thread_wait_channel{T}()\n        wch.type = TWF_MODULE",
     "    wa = m.wait\n    if wa !== nothing && wa.w_head === nothing\n        wch = thread_wait_channel{T}()\n        wch.type = TWF_MODULE", None),
    ("wakeupThreadsModule: the channel is a predicate channel (KILL r09)",
     "        wch.type = TWF_MODULE\n        wch.obj = m\n        wch.flags = wflags", "        wch.type = TWF_PREDICATE\n        wch.obj = m\n        wch.flags = wflags", None),
    ("wakeupThreadsModule: the channel has no module (KILL r09)",
     "        wch.type = TWF_MODULE\n        wch.obj = m\n        wch.flags = wflags", "        wch.type = TWF_MODULE\n        wch.flags = wflags", None),
    ("wakeupThreadsModule: nobody is signalled (KILL r09)",
     "        wch.flags = wflags\n        signal_waiting_threads(ld, m, wch)\n    end\n    return nothing\nend\n\n# PORT: pl-thread.h wakeupThreads\n",
     "        wch.flags = wflags\n    end\n    return nothing\nend\n\n# PORT: pl-thread.h wakeupThreads\n", None),
    # ---- wakeupThreads (r09) ----
    ("wakeupThreads: the test of the chain is inverted (KILL r09)",
     "    wa = m.wait\n    if wa !== nothing && wa.w_head !== nothing\n        wch = thread_wait_channel{T}()\n        wch.type = TWF_PREDICATE",
     "    wa = m.wait\n    if wa !== nothing && wa.w_head === nothing\n        wch = thread_wait_channel{T}()\n        wch.type = TWF_PREDICATE", None),
    ("wakeupThreads: the channel is a module channel (KILL r09)",
     "        wch.type = TWF_PREDICATE\n        wch.obj = def\n        wch.flags = wflags\n        signal_waiting_threads",
     "        wch.type = TWF_MODULE\n        wch.obj = def\n        wch.flags = wflags\n        signal_waiting_threads", None),
    ("wakeupThreads: the flags of the change are both bits (KILL r09)",
     "        wch.obj = def\n        wch.flags = wflags\n        signal_waiting_threads", "        wch.obj = def\n        wch.flags = TWF_ASSERT | TWF_RETRACT\n        signal_waiting_threads", None),
    ("wakeupThreads: the flags of the change are none (KILL r09)",
     "        wch.obj = def\n        wch.flags = wflags\n        signal_waiting_threads", "        wch.obj = def\n        wch.flags = UInt32(0)\n        signal_waiting_threads", None),
    ("wakeupThreads: nobody is signalled (KILL r09)",
     "        wch.flags = wflags\n        signal_waiting_threads(ld, m, wch)\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c thread_wait_options",
     "        wch.flags = wflags\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c thread_wait_options", None),
    # ---- the option tables (r10, r11) ----
    ("thread_wait_options: retry_every is an integer (KILL r10)",
     "PL_option_t(:retry_every, OPT_DOUBLE),", "PL_option_t(:retry_every, OPT_INT),", None),
    ("thread_wait_options: module is a term (KILL r10)",
     "PL_option_t(:module, OPT_ATOM)\n)\n\n# PORT: pl-thread.c thread_wait as", "PL_option_t(:module, OPT_TERM)\n)\n\n# PORT: pl-thread.c thread_wait as", None),
    ("thread_wait_options: db is a term (KILL r12d)",
     "PL_option_t(:db, OPT_BOOL),", "PL_option_t(:db, OPT_TERM),", None),
    ("thread_update_options: notify is a term (KILL r11)",
     "(\n    PL_option_t(:notify, OPT_ATOM), PL_option_t(:module, OPT_ATOM)\n)", "(\n    PL_option_t(:notify, OPT_TERM), PL_option_t(:module, OPT_ATOM)\n)", None),
    ("thread_update_options: module is a term (KILL r11)",
     "(\n    PL_option_t(:notify, OPT_ATOM), PL_option_t(:module, OPT_ATOM)\n)", "(\n    PL_option_t(:notify, OPT_ATOM), PL_option_t(:module, OPT_TERM)\n)", None),
    # ---- thread_wait/2 (r10, r10b, r12) ----
    ("thread_wait/2: the module option is ignored (KILL r10)",
     "    if mname !== nothing\n        module_ = lookupModule(gd, mname::T)", "    if false\n        module_ = lookupModule(gd, mname::T)", None),
    ("thread_wait/2: an unbound modified is refused (KILL r10)",
     "        if !PL_is_variable(ld, modified)\n", "        if PL_is_variable(ld, modified)\n", None),
    ("thread_wait/2: the uninstantiation error names no culprit (KILL r10)",
     "PL_error(ld, \"\", 0, \"\", ERR_UNINSTANTIATION, 0, modified)", "PL_error(ld, \"\", 0, \"\", ERR_UNINSTANTIATION, 0, A1)", None),
    ("thread_wait/2: a transaction is allowed (KILL r10b)",
     "    if ld.transaction.generation != 0\n        PL_error(\n            ld, \"thread_wait\", 2, \"in transaction\"",
     "    if ld.transaction.generation > 1\n        PL_error(\n            ld, \"thread_wait\", 2, \"in transaction\"", None),
    ("thread_wait/2: the formal of the transaction error is another (KILL r10b)",
     "\"in transaction\", ERR_PERMISSION, mk_sym(T, :thread),\n            mk_sym(T, :wait), A1",
     "\"in transaction\", ERR_PERMISSION, mk_sym(T, :thread),\n            mk_sym(T, :waits), A1", None),
    ("thread_wait/2: the culprit of the transaction error is the options (KILL r10b)",
     "\"in transaction\", ERR_PERMISSION, mk_sym(T, :thread),\n            mk_sym(T, :wait), A1",
     "\"in transaction\", ERR_PERMISSION, mk_sym(T, :thread),\n            mk_sym(T, :wait), A2", None),
    ("thread_wait/2: a recursive call is allowed (KILL r10b)",
     "    if twf.registered !== nothing\n        PL_error(", "    if false\n        PL_error(", None),
    ("thread_wait/2: the formal of the recursive call is another (KILL r10b)",
     "\"recursive call\", ERR_PERMISSION, mk_sym(T, :thread),\n            mk_sym(T, :wait), A1",
     "\"recursive call\", ERR_PERMISSION, mk_sym(T, :thread),\n            mk_sym(T, :waits), A1", None),
    ("thread_wait/2: the record is not made (KILL r10)",
     "    (ensure_waiting_for(ld) && ensure_wait_area_module(gd, module_)) || return FFALSE\n    twf = ld.thread_waiting_for::thread_wait_for{T}\n    wa = module_.wait::thread_wait_area\n\n    if twf.registered",
     "    ensure_wait_area_module(gd, module_) || return FFALSE\n    twf = ld.thread_waiting_for::thread_wait_for{T}\n    wa = module_.wait::thread_wait_area\n\n    if twf.registered", None),
    ("thread_wait/2: the predicates of wait_preds are not read (KILL r10)",
     "        proceed = wait_preds == 0 || thread_wait_preds(gd, ld, module_, wait_preds)\n",
     "        proceed = true\n", None),
    ("thread_wait/2: the predicates are read without options too (KILL r10)",
     "        proceed = wait_preds == 0 || thread_wait_preds(gd, ld, module_, wait_preds)\n",
     "        proceed = thread_wait_preds(gd, ld, module_, wait_preds)\n", None),
    ("thread_wait/2: a failed wait_preds goes on (KILL r10)",
     "        if proceed\n            if db || isempty(twf.channels)", "        if true\n            if db || isempty(twf.channels)", None),
    ("thread_wait/2: no module channel without db (KILL r12)",
     "            if db || isempty(twf.channels)\n", "            if db && isempty(twf.channels)\n", None),
    ("thread_wait/2: no module channel with db (KILL r12d)",
     "            if db || isempty(twf.channels)\n", "            if isempty(twf.channels)\n", None),
    ("thread_wait/2: the first test of the goal is not skipped (KILL r10)",
     "            twf.signalled = false\n            ign_filter = true\n", "            twf.signalled = false\n            ign_filter = false\n", None),
    ("thread_wait/2: the modified list is not made (KILL r10)",
     "                        rc =\n                            (modified == 0 || unify_modified(gd, ld, modified)) &&\n",
     "                        rc =\n                            true &&\n", None),
    ("thread_wait/2: the goal is not run (KILL r10)",
     "                            callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION)\n                        (rc ||",
     "                            true\n                        (rc ||", None),
    ("thread_wait/2: the bindings of a failed test are kept (KILL r12d)",
     "                    if modified != 0\n                        Undo!(ld, mk::mark)                     # Undo(fli_context->mark)\n                    end\n",
     "", None),
    ("thread_wait/2: the thread is not registered (KILL r12)",
     "                    register_waiting(gd, module_, ld)\n                    ign_filter = false\n", "                    ign_filter = false\n", None),
    ("thread_wait/2: a retry slice does not ignore the filter (KILL r12b)",
     "                    elseif wrc == CV_MAYBE\n                        ign_filter = true\n", "                    elseif wrc == CV_MAYBE\n                        ign_filter = false\n", None),
    ("thread_wait/2: the answer is always true (KILL r10)",
     "    return rc ? FTRUE : FFALSE\nend\n\n# PORT: pl-thread.c thread_update_options", "    return FTRUE\nend\n\n# PORT: pl-thread.c thread_update_options", None),
    ("thread_wait/2: the thread stays registered (KILL r10)",
     "        unregister_waiting(gd, module_, ld)\n        empty!(twf.channels)                                    # emptyBuffer(.., 1024)",
     "        empty!(twf.channels)                                    # emptyBuffer(.., 1024)", None),
    ("thread_wait/2: the channels stay (KILL r10)",
     "        unregister_waiting(gd, module_, ld)\n        empty!(twf.channels)                                    # emptyBuffer(.., 1024)",
     "        unregister_waiting(gd, module_, ld)", None),
    # ---- thread_update/2 (r11, r12) ----
    ("thread_update/2: the notify option is taken for broadcast only (KILL r11)",
     "    if !is_broadcast && sym_key(notify) != sym_key(mk_sym(T, :signal))", "    if !is_broadcast", None),
    ("thread_update/2: the broadcast test is inverted (KILL r11)",
     "    is_broadcast = sym_key(notify) == sym_key(broadcast)", "    is_broadcast = sym_key(notify) != sym_key(broadcast)", None),
    ("thread_update/2: signal is another atom (KILL r11)",
     "sym_key(notify) != sym_key(mk_sym(T, :signal))", "sym_key(notify) != sym_key(mk_sym(T, :signals))", None),
    ("thread_update/2: the domain error is another (KILL r11)",
     "PL_domain_error(ld, \"notify_option\", ex)", "PL_domain_error(ld, \"notify_options\", ex)", None),
    ("thread_update/2: the culprit of the domain error is unset (KILL r11)",
     "        PL_put_atom(ld, ex, notify)\n        PL_domain_error", "        PL_domain_error", None),
    ("thread_update/2: a bad notify answers true (KILL r11)",
     "PL_domain_error(ld, \"notify_option\", ex)\n        return FFALSE", "PL_domain_error(ld, \"notify_option\", ex)\n        return FTRUE", None),
    ("thread_update/2: the module option is ignored (KILL r11)",
     "    if vals[2] !== nothing\n        module_ = lookupModule(gd, vals[2]::T)", "    if false\n        module_ = lookupModule(gd, vals[2]::T)", None),
    ("thread_update/2: the waiters are not signalled (KILL r12)",
     "    wakeupThreadsModule(ld, module_, UInt32(0))\n\n    rc = false", "    rc = false", None),
    ("thread_update/2: the goal is not run (KILL r11)",
     "            rc = callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION)\n        finally\n            twf.updating = mc.prev",
     "            rc = true\n        finally\n            twf.updating = mc.prev", None),
    ("thread_update/2: the update cell stays (KILL r11)",
     "            twf.updating = mc.prev\n", "            twf.updating = mc\n", None),
    ("thread_update/2: a failed goal wakes the waiters (KILL r12)",
     "        if rc\n            _cv_wake(", "        if !rc\n            _cv_wake(", None),
    ("thread_update/2: the broadcast is not made (KILL r12)",
     "            _cv_wake(wa.cond, is_broadcast) ", "            _cv_wake(wa.cond, false) ", None),
    ("thread_update/2: the signal is not made (KILL r12)",
     "            _cv_wake(wa.cond, is_broadcast) ", "            is_broadcast && _cv_wake(wa.cond, true) ", None),
    ("thread_update/2: the answer is always true (KILL r11)",
     "    return rc ? FTRUE : FFALSE\nend\n\n# PORT: pl-thread.c freePrologThread",
     "    return FTRUE\nend\n\n# PORT: pl-thread.c freePrologThread", None),
]

MUTANTS = [M(i + 1, what, old, new, tg) for i, (what, old, new, tg) in enumerate(_ROWS)]
# A26-M135 (the outer unregister_waiting) is EQUIVALENT. The one difference it could make is a cell left in `twf.registered` and in the module's chain
# (read by unregister_waiting, register_waiting, signal_waiting_threads, wakeupThreadsModule's `w_head` test and thread_wait/2's "recursive call" test).
# The only `register_waiting(gd, module_, ld)` of a module is src/pl-thread.jl:7563, inside the `try` opened after `lock(wa.mutex)` (:7548), whose `finally`
# already calls unregister_waiting (:7580). A nested thread_wait/2 of the goal is refused while the thread is registered (:7528), and one made before
# the first registration removes its own cell in that same inner `finally`. So at :7586 `twf.registered` is `nothing` on every path, and unregister_waiting
# does nothing then (upstream has the same second call, pl-thread.c:6923). The src/pl-tabling.jl calls are another method (a trie, not a module).
[m for m in MUTANTS if m["id"].startswith("A26-M135 ")][0]["equivalent"] = (
    "src/pl-thread.jl:7580 — the inner finally has unregistered already on every path to the outer call"
)


# ---- THR-A30: the producer side of the wait-area (THR-A29): `setLastModifiedPredicate!` (src/pl-proc.jl), its callers' flags, the transaction commit
# (src/pl-transaction.jl), the closure copy (src/pl-wrap.jl), `$get_predicate_attribute(last_modified_generation)` (src/pl-proc.jl) and the reader
# `_wait_def_last_modified` (src/pl-thread.jl). Rows differ in `file` (the format of mutate_drive.py takes one per row). Every `old` was counted exactly once in its
# own file (python3 -I, no Julia run). KILLED by test/core_lang/test_thra29_swipl.jl (the id names the testset a01-c01). TARGETS are D-0238's: the new file AND every
# older test that reaches the mutated code: test_transaction_swipl.jl (every commit and `last_modified_generation` row of txx05*), test_pr1_swipl.jl (pr99/pr100 read
# `last_modified_generation`; every assert of the file runs the producer), test_module_swipl.jl (the module's generation rises with each assert and retract, :237-240),
# test_thra26_swipl.jl for the reader `_wait_def_last_modified` (r05, r12d), and test_wrap_swipl.jl / test_tabling_tb5wrap_swipl.jl for the closure copy (they build
# closures through `unify_closure`; none reads the copy's generation: only a04 does).
# NO MUTANT HANGS: every waiting row of c01 has a deadline (15 s, or 3 s where nothing may wake it); a dropped wake shows as the 30 s slice cut short by the deadline
# (a false answer), never as a hang; no row touches a loop or a lock.
# NOT MUTATED: `if gen < GEN_TRANSACTION_BASE` made `<=` (a generation equal to the base is a transaction's: no test makes one in the global arm: equivalent in every test);
# `lmm < gen` made `<=` (stores the same value: equivalent); the `transaction_last_modified_predicate(ld, def, def.last_modified)` argument of the inside-transaction
# read of `last_modified_generation` made the module's generation: a SURVIVOR by design (swipl case g05 differs inside a transaction; the rows of txx05* have one predicate, so both
# give the same relations): a missing test, owed with the inside-transaction read.
A29 = "test/core_lang/test_thra29_swipl.jl"
TXN = "test/core_lang/test_transaction_swipl.jl"
PR1 = "test/core_lang/test_pr1_swipl.jl"
MOD = "test/core_lang/test_module_swipl.jl"
WRAP = "test/core_lang/test_wrap_swipl.jl"
TB5WRAP = "test/core_lang/test_tabling_tb5wrap_swipl.jl"
PROC = "src/pl-proc.jl"
TRN = "src/pl-transaction.jl"
WRP = "src/pl-wrap.jl"
PRODUCER = [A29, TXN, PR1, MOD]
TARGETS = [A26, A29, TXN, PR1, MOD, WRAP, TB5WRAP]
ALLOC_TARGETS = TARGETS


def M30(n, what, file, old, new, targets):
    return dict(id="A30-M%d %s" % (n, what), file=file, targets=targets, old=old, new=new)


_ROWS30 = [
    ("setLastModifiedPredicate!: the wake of the waiters is dropped (KILL a02, c01)", PROC,
     "            wakeupThreads(gd, ld, def, flags)\n        end\n    else\n        transaction_set_last_modified(ld, def, gen, flags)",
     "            nothing\n        end\n    else\n        transaction_set_last_modified(ld, def, gen, flags)", PRODUCER),
    ("setLastModifiedPredicate!: a STATIC predicate wakes, a dynamic one does not (KILL a02, c01)", PROC,
     "        if (def.flags & P_DYNAMIC) != 0                 # if ( ison(def, P_DYNAMIC) ) wakeupThreads(def, flags)",
     "        if (def.flags & P_DYNAMIC) == 0                 # if ( ison(def, P_DYNAMIC) ) wakeupThreads(def, flags)", PRODUCER),
    ("setLastModifiedPredicate!: every predicate wakes, also a static one (KILL a02)", PROC,
     "        if (def.flags & P_DYNAMIC) != 0                 # if ( ison(def, P_DYNAMIC) ) wakeupThreads(def, flags)",
     "        if true                                         # if ( ison(def, P_DYNAMIC) ) wakeupThreads(def, flags)", PRODUCER),
    ("setLastModifiedPredicate!: the wake always signals the assert flag (KILL a02 retract row, c01 plus_retract)", PROC,
     "            wakeupThreads(gd, ld, def, flags)",
     "            wakeupThreads(gd, ld, def, TWF_ASSERT)", PRODUCER),
    ("setLastModifiedPredicate!: the wake always signals both flags (KILL a02, c01 plus_retract and minus_assert)", PROC,
     "            wakeupThreads(gd, ld, def, flags)",
     "            wakeupThreads(gd, ld, def, TWF_ASSERT | TWF_RETRACT)", PRODUCER),
    ("setLastModifiedPredicate!: def.last_modified is not set (KILL a01, a02, b01, b02)", PROC,
     "    def.last_modified = gen                             # def->last_modified = gen",
     "    nothing                                             # def->last_modified = gen", PRODUCER),
    ("setLastModifiedPredicate!: def.last_modified only rises (KILL a01: a lower generation is taken as it is)", PROC,
     "    def.last_modified = gen                             # def->last_modified = gen",
     "    def.last_modified = max(def.last_modified, gen)     # def->last_modified = gen", PRODUCER),
    ("setLastModifiedPredicate!: the module's generation rises when the new one is lower (KILL a01)", PROC,
     "        lmm < gen && !COMPARE_AND_SWAP_UINT64(m, Val(:last_modified), lmm, gen) || break",
     "        lmm > gen && !COMPARE_AND_SWAP_UINT64(m, Val(:last_modified), lmm, gen) || break", PRODUCER),
    ("setLastModifiedPredicate!: the transaction arm records nothing (KILL a03, txx05*)", PROC,
     "        transaction_set_last_modified(ld, def, gen, flags)",
     "        nothing", PRODUCER),
    ("assert: the wake carries the retract flag (KILL c01 minus_assert, a02)", PROC,
     "setLastModifiedPredicate!(gd, ld, def, created, TWF_ASSERT)\n",
     "setLastModifiedPredicate!(gd, ld, def, created, TWF_RETRACT)\n", PRODUCER),
    ("retract: the wake carries the assert flag (KILL c01 plus_retract)", PROC,
     "setLastModifiedPredicate!(gd, ld, def, clause.generation_erased, TWF_RETRACT)",
     "setLastModifiedPredicate!(gd, ld, def, clause.generation_erased, TWF_ASSERT)", PRODUCER),
    ("$get_predicate_attribute last_modified_generation: the module's generation (KILL b01, the pre-THR-A29 behaviour)", PROC,
     "            Int(def.last_modified)\n        end\n        return PL_unify_int64(ld, value, g)",
     "            Int(gd.modules[def.module_].last_modified)\n        end\n        return PL_unify_int64(ld, value, g)", PRODUCER),
    ("set_modified: the flags of the commit are lost (KILL a03, c01 commit)", TRN,
     "setLastModifiedPredicate!(gd, ld, def, gen, VAL_GEN_FLAGS(v))",
     "setLastModifiedPredicate!(gd, ld, def, gen, UInt32(0))", PRODUCER),
    ("set_modified: the changed predicates are kept (KILL a03)", TRN,
     "        tr.predicates = nothing\n    end\n    return nothing\nend\n\n# PORT: pl-transaction.c retract_clause_gen",
     "    end\n    return nothing\nend\n\n# PORT: pl-transaction.c retract_clause_gen", PRODUCER),
    ("transaction_set_last_modified: the flags do not accumulate (KILL a03)", TRN,
     "table[def] = LGEN_FLAGS_VAL(tr, gen, oflags | flags)",
     "table[def] = LGEN_FLAGS_VAL(tr, gen, flags)", PRODUCER),
    ("unify_closure: the closure copy has no last_modified (KILL a04)", WRP,
     "    cdef.last_modified = def.last_modified                      # c.def = *def copies it\n",
     "", [A29, WRAP, TB5WRAP]),
    ("_wait_def_last_modified: the module's generation (KILL r05, r12d of thra26; the pre-THR-A29 behaviour)", "src/pl-thread.jl",
     "_wait_def_last_modified(::PL_global_data{T}, def::definition{T}) where {T} =\n    def.last_modified",
     "_wait_def_last_modified(gd::PL_global_data{T}, def::definition{T}) where {T} =\n    gd.modules[def.module_].last_modified", [A26, A29]),
]

MUTANTS += [M30(100 + i + 1, what, f, old, new, tg) for i, (what, f, old, new, tg) in enumerate(_ROWS30)]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thra29_swipl.jl'], ['A26-M4', 'A26-M5', 'A26-M6', 'A26-M7', 'A26-M8', 'A26-M9', 'A26-M10', 'A26-M11', 'A26-M12', 'A26-M13', 'A26-M14', 'A26-M15', 'A26-M89', 'A26-M90', 'A26-M91', 'A26-M92', 'A26-M93', 'A26-M114', 'A26-M115', 'A26-M116', 'A26-M117', 'A26-M118', 'A26-M119', 'A26-M120', 'A26-M121', 'A26-M122', 'A26-M123', 'A26-M124', 'A26-M125', 'A26-M126', 'A26-M127', 'A26-M128', 'A26-M129', 'A26-M130', 'A26-M131', 'A26-M132', 'A26-M133', 'A26-M134', 'A26-M135', 'A26-M136']),
    (['test/core_lang/test_util_clause_no.jl'], ['A30-M111']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
