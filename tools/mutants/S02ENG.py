# ORIGINAL: S02-ENG's mutant list — no swipl-devel counterpart.
# tools/mutants/S02ENG.py — the mutation battery of S02-ENG (src/pl-thread.jl, block "S02-ENG": `$engine_create` (pl_engine_create3_va),
# pl_engine_destroy1_va, pl_engine_next2_va, pl_engine_post2_va, pl_engine_post3_va, pl_engine_fetch1_va, pl_is_engine1_va, and the helpers
# interactor_post_answer, interactor_post_answer_nolock, unify_thread_id, _lock_interactor!; the registration rows of
# `PL_predicates_from_thread`; src/pl-prims.jl `swi_statistics` (engines, engines_created); src/pl-error.jl `PL_existence_error3`),
# run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutants/THRA24.py's: `id`, `file`, `old` (must occur EXACTLY once in its file), `new`, `targets`.
# Killed by test/core_lang/test_s02_eng_swipl.jl (each id names its testset r01-r07). Every row also runs test_thra24_swipl.jl (it builds
# engines and handles by hand and calls get_interactor / destroy_interactor! / done_interactor!); the statistics rows run test_sys_swipl.jl
# (the only other file that reads the keys `engines` and `engines_created`); the PL_existence_error3 rows run the sort/4 and dict tests
# (their callers: src/pl-list.jl, src/pl-dict.jl) (audit D-0238).
# NOT MUTATED, with the reason:
#  - `copy_debug_mode!(eld, me)`: both engines have equal debug modes (equivalent).
#  - `th.flags |= TH_INTERACTOR_DONE` of the NOMORE branch: `done_interactor!` set it before (equivalent).
#  - the last argument of `destroy_interactor!(gd, th, false, true)` in engine_destroy: the mutex object is dropped right after (equivalent).
#  - the `catch` + `rethrow()` of PL_next_solution and the default (unknown code) branch of interactor_post_answer_nolock, and the yield
#    branch: no row of the test reaches them (engine_yield/1 is not on this line).
#  - `PL_resource_error` of the no-memory branch, `PL_erase` of the records, `th.interactor_thread = thread_symbol(ld)` (nobody reads it),
#    the `PL_set_engine(new)` assert.
#  - the `islocked(m) && m.locked_by === current_task()` test and its `return false`, and `lock(m)`, of `_lock_interactor!`: a mutant there
#    lets an engine that resumes itself run its own running query again, or waits on a lock its own task holds (it would not return).
#  - the op string `"destroy"` of `_lock_interactor!` in engine_destroy: a refusal there needs engine A to destroy engine B while the task
#    holds B's lock, a case that no row builds.
#  - the predicate name and arity of the context of `engine_fetch/1`'s error (`"engine_fetch", 1`): the test reads the message only.
#  - the registration FLAGS of the seven rows (an earlier ENG-M73..M77 gave `0` for `PL_FA_VARARGS`): such a row gave NO VERDICT in the s04e battery.
#    Read from src/pl-ext.jl and src/pl-supervisor.jl: `registerBuiltins!` gives the entry the supervisor `I_FCALLDET<arity>` when the VARARGS bit is
#    missing, and that supervisor indexes `_FOREIGN_DET` (the `foreigns` table) with the entry's index in `_FOREIGN_VA`: another table, so every call
#    of the predicate (and `_fcall_det`'s `@assert 1 <= i <= length(_FOREIGN_DET)`) leaves the mutation's behaviour undefined: it is a switch of
#    dispatch table and no flag mutation. r01 reads the VARARGS bit of the table row; the arity rows below make the same test fail (the row
#    `(want)` is missing from the table) and the registered predicate is a fresh procedure, so the module loads.
# Verdicts: written by the battery, not yet run. Every `old` was counted exactly once in its file (python3 -I, no Julia run).
ENG = "test/core_lang/test_s02_eng_swipl.jl"
A24 = "test/core_lang/test_thra24_swipl.jl"
SYS = "test/core_lang/test_sys_swipl.jl"
SORT = "test/core_lang/test_sortlist_swipl.jl"
DICT = "test/core_lang/test_dict_preds_swipl.jl"
TARGETS = [ENG, A24, SYS, SORT, DICT]
TH = "src/pl-thread.jl"
PRIMS = "src/pl-prims.jl"
ERR = "src/pl-error.jl"
E = [ENG, A24]


def M(n, what, old, new, targets=None, file=TH):
    return dict(id="ENG-M%d %s" % (n, what), file=file, targets=targets or E, old=old, new=new)


_ROWS = [
    # ---- $engine_create (r02, r03) ----
    ("create: the stack limit is bytes / 4 (KILL r02)",
     "        ld.stacks_limit = min(info.stack_limit ÷ 8, typemax(Int) >> 8)", "        ld.stacks_limit = min(info.stack_limit ÷ 4, typemax(Int) >> 8)", None, TH),
    ("create: the test of a given stack limit is inverted (KILL r02)",
     "    if stack != 0\n        attrs.stack_limit = stack", "    if stack == 0\n        attrs.stack_limit = stack", None, TH),
    ("create: the option stack_limit is not read (KILL r02)",
     "stack = vals[1] === nothing ? 0 : vals[1]::Int", "stack = 0", None, TH),
    ("create: the option alias is not read (KILL r02)",
     "alias = vals[2] === nothing ? nothing : vals[2]::T", "alias = nothing", None, TH),
    ("create: the limit of the creator is halved (KILL r02)",
     "        attrs.stack_limit = _stack_limit_bytes(ld) ", "        attrs.stack_limit = _stack_limit_bytes(ld) ÷ 2 ", None, TH),
    ("create: the engine's stack limit is not stored (KILL r02)",
     "        attrs.stack_limit = stack ", "        nothing ", None, TH),
    ("create: the record is not marked as an engine (KILL r02)",
     "info.is_engine = true ", "info.is_engine = false", None, TH),
    ("create: the handle is not marked as an interactor (KILL r02)",
     "th.flags |= TH_IS_INTERACTOR ", "th.flags |= zero(th.flags) ", None, TH),
    ("create: the created counter grows by 2 (KILL r02)",
     "gd.thread.engines_created += 1 ", "gd.thread.engines_created += 2 ", None, TH),
    ("create: the created counter is not incremented (KILL r02)",
     "gd.thread.engines_created += 1 ", "gd.thread.engines_created += 0 ", None, TH),
    ("create: the alias is made for a thread, not an engine (KILL r02)",
     "aliasThread!(ld, info.pl_tid, mk_sym(T, :engine), alias)", "aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias)", None, TH),
    ("create: a refused alias leaves the engine alive (KILL r02)",
     "            destroy_interactor!(gd, th, false, false)\n            return FFALSE\n        end\n    end\n\n    if !unify_thread_id",
     "            return FFALSE\n        end\n    end\n\n    if !unify_thread_id", None, TH),
    ("create: the uninstantiation error test is inverted (KILL r02)",
     "        destroy_interactor!(gd, th, false, false)\n        if PL_exception(ld, 0) == 0\n",
     "        destroy_interactor!(gd, th, false, false)\n        if PL_exception(ld, 0) != 0\n", None, TH),
    ("create: the goal is taken from argument 2 twice (KILL r03)",
     "_PL_get_arg(new, 1, t, argv) &&", "_PL_get_arg(new, 2, t, argv) &&", None, TH),
    ("create: the answer is the goal's term (KILL r03)",
     "th.interactor_argv = argv\n", "th.interactor_argv = argv + 1\n", None, TH),
    ("create: the query does not ask for the extended status (KILL r03)",
     "PL_Q_CATCH_EXCEPTION | PL_Q_ALLOW_YIELD | PL_Q_EXT_STATUS,", "PL_Q_CATCH_EXCEPTION | PL_Q_ALLOW_YIELD,", None, TH),
    ("create: the creator's engine is not made current again (KILL r02)",
     "        _set_engine(me)                             # PL_set_engine(me, NULL)\n    else\n",
     "        nothing\n    else\n", None, TH),
    ("create: the goal is run through ignore/1 (KILL r03)",
     "lookupProcedure(mk_sym(T, :call), 1, MODULE_system(gd))     # _PL_predicate",
     "lookupProcedure(mk_sym(T, :ignore), 1, MODULE_system(gd))     # _PL_predicate", None, TH),
    # ---- is_engine (r02, r03, r05) ----
    ("is_engine: the answer is inverted (KILL r02)",
     "get_interactor(_query_gd(ld), ld, PL__t0, false) !== nothing ? FTRUE : FFALSE",
     "get_interactor(_query_gd(ld), ld, PL__t0, false) === nothing ? FTRUE : FFALSE", None, TH),
    ("is_engine: an unknown atom raises (KILL r02)",
     "get_interactor(_query_gd(ld), ld, PL__t0, false) !== nothing", "get_interactor(_query_gd(ld), ld, PL__t0, true) !== nothing", None, TH),
    # ---- engine_destroy (r05) ----
    ("destroy: the test of the engine itself is inverted (KILL r05)",
     "if th.info === ld.thread_info ", "if th.info !== ld.thread_info ", None, TH),
    ("destroy: the engine itself raises the error of resume (KILL r05)",
     "PL_permission_error(ld, \"destroy\", \"engine\", A1) ? FTRUE : FFALSE", "PL_permission_error(ld, \"resume\", \"engine\", A1) ? FTRUE : FFALSE", None, TH),
    ("destroy: an unknown engine succeeds (KILL r05)",
     "    th === nothing && return FFALSE                 # if ( get_interactor(A1, &th, true) )\n    if th.info === ld.thread_info",
     "    th === nothing && return FTRUE                  # if ( get_interactor(A1, &th, true) )\n    if th.info === ld.thread_info", None, TH),
    ("destroy: the engine is not destroyed (KILL r05)",
     "    destroy_interactor!(gd, th, false, true)        # destroy_interactor(th, false, true): it unlocks\n",
     "    nothing\n", None, TH),
    # ---- interactor_post_answer_nolock (r03, r04) ----
    ("nolock: the second post is refused when no package is pending (KILL r04)",
     "if package !== nothing && th.interactor_package !== nothing", "if package !== nothing || th.interactor_package !== nothing", None, TH),
    ("nolock: the test of a closed query is inverted (KILL r03)",
     "    if th.interactor_query == 0\n        if (th.flags & TH_INTERACTOR_NOMORE) != 0",
     "    if th.interactor_query != 0\n        if (th.flags & TH_INTERACTOR_NOMORE) != 0", None, TH),
    ("nolock: the test of the NOMORE flag is inverted (KILL r03)",
     "        if (th.flags & TH_INTERACTOR_NOMORE) != 0\n            th.flags &= ~TH_INTERACTOR_NOMORE",
     "        if (th.flags & TH_INTERACTOR_NOMORE) == 0\n            th.flags &= ~TH_INTERACTOR_NOMORE", None, TH),
    ("nolock: the NOMORE flag is not cleared (KILL r03)",
     "            th.flags &= ~TH_INTERACTOR_NOMORE       # clear(th, TH_INTERACTOR_NOMORE)\n",
     "            nothing\n", None, TH),
    ("nolock: the existence error names a thread (KILL r03)",
     "return PL_existence_error(ld, \"engine\", ref)", "return PL_existence_error(ld, \"thread\", ref)", None, TH),
    ("nolock: the package is not recorded (KILL r04)",
     "        th.interactor_package = PL_record(ld, package)\n", "        nothing\n", None, TH),
    ("nolock: the answer of a true status is the goal's slot (KILL r03)",
     "    if rc == PL_S_TRUE\n        r = PL_record(eld, th.interactor_argv)", "    if rc == PL_S_TRUE\n        r = PL_record(eld, th.interactor_argv + 1)", None, TH),
    ("nolock: the last answer is the goal's slot (KILL r03)",
     "    elseif rc == PL_S_LAST\n        r = PL_record(eld, th.interactor_argv)", "    elseif rc == PL_S_LAST\n        r = PL_record(eld, th.interactor_argv + 1)", None, TH),
    ("nolock: the last answer sets DONE, not NOMORE (KILL r03)",
     "th.flags |= TH_INTERACTOR_NOMORE            # set(th, TH_INTERACTOR_NOMORE)", "th.flags |= TH_INTERACTOR_DONE              # set(th, TH_INTERACTOR_NOMORE)", None, TH),
    ("nolock: the last answer leaves the query number (KILL r03)",
     "        th.interactor_query = 0\n        done_interactor!(gd, th)\n        th.flags |= TH_INTERACTOR_NOMORE",
     "        done_interactor!(gd, th)\n        th.flags |= TH_INTERACTOR_NOMORE", None, TH),
    ("nolock: the last answer does not finish the engine (KILL r03)",
     "        done_interactor!(gd, th)\n        th.flags |= TH_INTERACTOR_NOMORE", "        th.flags |= TH_INTERACTOR_NOMORE", None, TH),
    ("nolock: a failed engine keeps its query number (KILL r03)",
     "        th.interactor_query = 0\n        done_interactor!(gd, th)\n        suspend_interactor(me, th)\n        return false",
     "        done_interactor!(gd, th)\n        suspend_interactor(me, th)\n        return false", None, TH),
    ("nolock: a failed engine is not finished (KILL r03)",
     "        done_interactor!(gd, th)\n        suspend_interactor(me, th)\n        return false",
     "        suspend_interactor(me, th)\n        return false", None, TH),
    ("nolock: a failed engine is not suspended (KILL r03)",
     "        suspend_interactor(me, th)\n        return false", "        return false", None, TH),
    ("nolock: a failed engine succeeds (KILL r03)",
     "        suspend_interactor(me, th)\n        return false", "        suspend_interactor(me, th)\n        return true", None, TH),
    ("nolock: an exception engine keeps its query number (KILL r03)",
     "        th.interactor_query = 0\n        done_interactor!(gd, th)\n        suspend_interactor(me, th)                  # WITH_LD",
     "        done_interactor!(gd, th)\n        suspend_interactor(me, th)                  # WITH_LD", None, TH),
    ("nolock: an exception engine is not finished (KILL r03)",
     "        done_interactor!(gd, th)\n        suspend_interactor(me, th)                  # WITH_LD",
     "        suspend_interactor(me, th)                  # WITH_LD", None, TH),
    ("nolock: an exception engine is not suspended (KILL r03)",
     "        suspend_interactor(me, th)                  # WITH_LD(suspend_interactor(me, th))\n        ex = PL_new_term_ref(ld)\n        ok = ",
     "        ex = PL_new_term_ref(ld)\n        ok = ", None, TH),
    ("nolock: the ball is not raised in the caller (KILL r03)",
     "PL_recorded(ld, er, ex) && PL_raise_exception(ld, ex)", "PL_recorded(ld, er, ex) && true", None, TH),
    ("nolock: the caller's engine is not made current again (KILL r03)",
     "    suspend_interactor(me, th)                      # WITH_LD(suspend_interactor(me, th))\n    t = PL_new_term_ref(ld)",
     "    t = PL_new_term_ref(ld)", None, TH),
    ("nolock: the answer is not unified (KILL r03)",
     "PL_recorded(ld, r, t) && PL_unify(ld, term, t)", "PL_recorded(ld, r, t) && true", None, TH),
    # ---- interactor_post_answer (r03, r06) ----
    ("post_answer: an unknown engine succeeds (KILL r03)",
     "    th === nothing && return false                  # if ( get_interactor(ref, &th, true) )\n    _lock_interactor!",
     "    th === nothing && return true                   # if ( get_interactor(ref, &th, true) )\n    _lock_interactor!", None, TH),
    ("post_answer: the refusal names post_to (KILL r06)",
     "_lock_interactor!(ld, th, \"resume\", ref)", "_lock_interactor!(ld, th, \"post_to\", ref)", None, TH),
    ("post_answer: the running thread is not cleared (KILL r03)",
     "        th.interactor_thread = nothing              # th->interactor.thread = NULL_ATOM\n", "        nothing\n", None, TH),
    ("post_answer: the mutex is not released (KILL r03)",
     "        unlock(mutex)                               # simpleMutexUnlock(th->interactor.mutex)\n    end\nend\n\n# PORT: pl-thread.c engine_next",
     "        nothing\n    end\nend\n\n# PORT: pl-thread.c engine_next", None, TH),
    # ---- engine_next / engine_post (r03, r04, r06) ----
    ("engine_next: the answer is unified with the handle (KILL r03)",
     "interactor_post_answer(_query_gd(ld), ld, A1, nothing, A2)", "interactor_post_answer(_query_gd(ld), ld, A1, nothing, A1)", None, TH),
    ("engine_post/2: the test of a pending package is inverted (KILL r04)",
     "if th.interactor_package === nothing        # if ( !th->interactor.package )", "if th.interactor_package !== nothing        # if ( !th->interactor.package )", None, TH),
    ("engine_post/2: the engine gets the handle as package (KILL r04)",
     "th.interactor_package = PL_record(ld, A2)\n            return FTRUE", "th.interactor_package = PL_record(ld, A1)\n            return FTRUE", None, TH),
    ("engine_post/2: the second post names resume (KILL r04)",
     "PL_permission_error(ld, \"post_to\", \"engine\", A1) ? FTRUE : FFALSE\n    finally",
     "PL_permission_error(ld, \"resume\", \"engine\", A1) ? FTRUE : FFALSE\n    finally", None, TH),
    ("engine_post/2: the refusal of the engine itself names resume (KILL r06)",
     "_lock_interactor!(ld, th, \"post_to\", A1)", "_lock_interactor!(ld, th, \"resume\", A1)", None, TH),
    ("engine_post/2: the mutex is not released (KILL r04)",
     "        unlock(mutex)                               # simpleMutexUnlock(th->interactor.mutex)\n    end\nend\n\n# PORT: pl-thread.c engine_post as pl_engine_post3_va",
     "        nothing\n    end\nend\n\n# PORT: pl-thread.c engine_post as pl_engine_post3_va", None, TH),
    ("engine_post/3: the package is not passed (KILL r04)",
     "interactor_post_answer(_query_gd(ld), ld, A1, A2, A3)", "interactor_post_answer(_query_gd(ld), ld, A1, nothing, A3)", None, TH),
    ("engine_post/3: the answer is unified with the package (KILL r04)",
     "interactor_post_answer(_query_gd(ld), ld, A1, A2, A3)", "interactor_post_answer(_query_gd(ld), ld, A1, A2, A2)", None, TH),
    # ---- engine_fetch (r04) ----
    ("engine_fetch: the test of an engine is inverted (KILL r04)",
     "    if info.is_engine\n        a = _blob_term!", "    if !info.is_engine\n        a = _blob_term!", None, TH),
    ("engine_fetch: the test of a package is inverted (KILL r04)",
     "if th.interactor_package !== nothing        # if ( th->interactor.package )", "if th.interactor_package === nothing        # if ( th->interactor.package )", None, TH),
    ("engine_fetch: the package is not unified (KILL r04)",
     "PL_unify(ld, A1, tmp)\n", "true\n", None, TH),
    ("engine_fetch: the package is not cleared (KILL r04)",
     "            th.interactor_package = nothing         # th->interactor.package = 0\n", "            nothing\n", None, TH),
    ("engine_fetch: the error names a different term (KILL r04)",
     "PL_unify_atom(ld, exv, mk_sym(T, :delivery))", "PL_unify_atom(ld, exv, mk_sym(T, :delivered))", None, TH),
    ("engine_fetch: the error's third argument is not unified (KILL r04)",
     "        unify_thread_id(ld, exv + 1, info) &&\n", "        true &&\n", None, TH),
    ("engine_fetch: the message is for engine_post/2 only (KILL r04)",
     "\"engine_fetch\", 1, \"Use engine_post/2,3\"", "\"engine_fetch\", 1, \"Use engine_post/2\"", None, TH),
    # ---- helpers (r02, r04, r06) ----
    ("unify_thread_id: the alias is not preferred (KILL r02)",
     "    info.alias !== nothing && return PL_unify_atom(ld, id, info.alias::T)", "", None, TH),
    ("unify_thread_id: the integer id is given (KILL r02)",
     "    return PL_unify_atom(ld, id, th.symbol::T)\n", "    return PL_unify_integer(ld, id, info.pl_tid)\n", None, TH),
    ("_lock_interactor!: the refusal is a thread error (KILL r06)",
     "PL_permission_error(ld, op, \"engine\", ref)", "PL_permission_error(ld, op, \"thread\", ref)", None, TH),
    # ---- statistics (r02, r07) ----
    ("statistics engines: the finished engines are added (KILL r07)",
     "v.i = (@atomic ts.engines_created) - (@atomic ts.engines_finished)", "v.i = (@atomic ts.engines_created) + (@atomic ts.engines_finished)", [ENG, SYS], PRIMS),
    ("statistics engines_created: reads the finished counter (KILL r07)",
     "v.i = @atomic _query_gd(ld).thread.engines_created", "v.i = @atomic _query_gd(ld).thread.engines_finished", [ENG, SYS], PRIMS),
    # ---- PL_existence_error3 (r04; sort/4 and the dict predicates call it) ----
    ("PL_existence_error3: the object and the container are swapped (KILL r04)",
     "_err_atom(ld, type), obj, in\n    )", "_err_atom(ld, type), in, obj\n    )", [ENG, A24, SORT, DICT], ERR),
    ("PL_existence_error3: the predicate and the message are not given (KILL r04)",
     "return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)\nend\n\n# PORT: pl-error.c PL_error as PL_not_implemented_proc",
     "return _PL_error_close!(ld, caller, fid, except, formal, swi, \"\", 0, \"\")\nend\n\n# PORT: pl-error.c PL_error as PL_not_implemented_proc",
     [ENG, A24, SORT, DICT], ERR),
    # ---- registration (r01) ----
    ("registration: engine_post/3 is registered with arity 4 (KILL r01)",   # arity 2 (the earlier row) registers engine_post/2 twice and trips registerBuiltins!'s `is not a new procedure` assert at every setup
     "PL_extension(\"engine_post\", 3, pl_engine_post3_va, PL_FA_VARARGS)", "PL_extension(\"engine_post\", 4, pl_engine_post3_va, PL_FA_VARARGS)", None, TH),
    ("registration: engine_fetch/1 is registered with arity 2 (KILL r01)",
     "PL_extension(\"engine_fetch\", 1, pl_engine_fetch1_va, PL_FA_VARARGS)", "PL_extension(\"engine_fetch\", 2, pl_engine_fetch1_va, PL_FA_VARARGS)", None, TH),
    ("registration: engine_next/2 is registered with arity 3 (KILL r01)",
     "PL_extension(\"engine_next\", 2, pl_engine_next2_va, PL_FA_VARARGS)", "PL_extension(\"engine_next\", 3, pl_engine_next2_va, PL_FA_VARARGS)", None, TH),
    ("registration: engine_destroy/1 is registered with arity 2 (KILL r01)",
     "PL_extension(\"engine_destroy\", 1, pl_engine_destroy1_va, PL_FA_VARARGS)", "PL_extension(\"engine_destroy\", 2, pl_engine_destroy1_va, PL_FA_VARARGS)", None, TH),
    ("registration: is_engine/1 is registered with arity 2 (KILL r01)",
     "PL_extension(\"is_engine\", 1, pl_is_engine1_va, PL_FA_VARARGS)", "PL_extension(\"is_engine\", 2, pl_is_engine1_va, PL_FA_VARARGS)", None, TH),
    ("registration: $engine_create/3 is registered with arity 4 (KILL r01)",
     "PL_extension(\"\\$engine_create\", 3, pl_engine_create3_va, PL_FA_VARARGS)", "PL_extension(\"\\$engine_create\", 4, pl_engine_create3_va, PL_FA_VARARGS)", None, TH),
]

MUTANTS = [M(i + 1, what, old, new, tg, fl) for i, (what, old, new, tg, fl) in enumerate(_ROWS)]
