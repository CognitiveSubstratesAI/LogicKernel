# ORIGINAL: THR-A24's mutant list — no swipl-devel counterpart.
# tools/mutants/THRA24.py — the mutation battery of THR-A24 (src/pl-thread.jl, section "THR-A24": resizeThreadMax!, _handle_engine,
# _symbol_of_tid, get_interactor, activate_interactor, suspend_interactor, PL_create_engine, PL_destroy_engine, unalias_thread!,
# destroy_interactor!, done_interactor!, copy_debug_mode!, attachConsole; and the two edits of `initPrologThreads!`/`alloc_thread`),
# run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's (as THRA23.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# Killed by test/core_lang/test_thra24_swipl.jl (each id names its testset). The rows of `alloc_thread` and `initPrologThreads!` also run the
# other tests that call them (THR-A17, THR-A18, THR-T3, THR-A23: audit D-0238); every other function of the section has no other caller.
# NOT MUTATED, with the reason: `_handle_engine` and the `interactor_query != 0` branch of `destroy_interactor!` (the query path is owed: no
# row of the test reaches them); `attachConsole`'s frame discard and its procedure name (not observable on a database with no
# `user:attach_console/0`); `PL_destroy_engine`'s `e === PL_current_engine()` shortcut and its `code == PL_ENGINE_SET` test (the
# long way gives the same answer: equivalent); `PL_create_engine`'s `>= 0` -> `> 0` (the ids are 2 and up: equivalent).
# NO MUTANT HANGS: none changes `symbol = s2`/`s2 !== nothing` of `get_interactor`'s loop (both would loop for ever); the lock rows
# leave only a lock of the calling task, which that task takes again.
# Verdicts: written by the battery, not yet run. Every `old` was counted exactly once in src/pl-thread.jl (python3 -I, no Julia run).
A24 = "test/core_lang/test_thra24_swipl.jl"
TARGETS = [
    A24,
    "test/core_lang/test_thr_a17_swipl.jl",
    "test/core_lang/test_thr_a18_swipl.jl",
    "test/core_lang/test_thr_t3_class_a_swipl.jl",
    "test/core_lang/test_thra23_swipl.jl",
]
ALLOC_TARGETS = TARGETS
TH = "src/pl-thread.jl"


def M(n, what, old, new, targets=None):
    return dict(id="A24-M%d %s" % (n, what), file=TH, targets=targets or [A24], old=old, new=new)


_ROWS = [
    # ---- thread_max (r01) ----
    ("resizeThreadMax!: the count grows by 2 (KILL r01)",
     "newmax = ts.thread_max * 2                      # int newmax", "newmax = ts.thread_max + 2                      # int newmax", None),
    ("resizeThreadMax!: the count is not stored (KILL r01)",
     "ts.thread_max = newmax                          # GD->thread.thread_max = newmax;",
     "ts.thread_max = ts.thread_max                   # GD->thread.thread_max = newmax;", None),
    ("alloc_thread: the test of the capacity is inverted (KILL r01)",
     "i == ts.thread_max && resizeThreadMax!(gd)", "i != ts.thread_max && resizeThreadMax!(gd)", ALLOC_TARGETS),
    ("alloc_thread: the array is never resized (KILL r01)",
     "i == ts.thread_max && resizeThreadMax!(gd)", "false && resizeThreadMax!(gd)", ALLOC_TARGETS),
    ("alloc_thread: the array is resized one id late (KILL r01)",
     "i == ts.thread_max && resizeThreadMax!(gd)", "i == ts.thread_max + 1 && resizeThreadMax!(gd)", ALLOC_TARGETS),
    ("initPrologThreads!: the capacity starts at 8 (KILL r01)",
     "ts.thread_max = 4                               # GD->thread.thread_max = 4;",
     "ts.thread_max = 8                               # GD->thread.thread_max = 4;", ALLOC_TARGETS),
    # ---- the alias on the handle (r03, r05, r06) ----
    ('aliasThread!: the table does not hold the symbol of the handle (KILL r05)',
     'blob_handle(th.symbol::T)  # addNewHTable',
     'sym_key(name)  # addNewHTable', None),
    ('aliasThread!: the handle has no alias (KILL r06)',
     '                th.alias = name\n',
     '', None),
    ('info_alias: the alias of the handle is not read (KILL r03)',
     '        th === nothing || (alias = th.alias)\n',
     '', None),
    # ---- get_interactor (r05) ----
    ("get_interactor: a non-atom raises nothing (KILL r05)",
     "        warn && PL_type_error(ld, \"engine\", t)      # PL_type_error(\"engine\", t)\n",
     "        PL_type_error(ld, \"engine\", t)             # PL_type_error(\"engine\", t)\n", None),
    ("get_interactor: a handle that is no interactor is taken (KILL r05)",
     "if th !== nothing && (th.flags & TH_IS_INTERACTOR) != 0", "if th !== nothing", None),
    ("get_interactor: an interactor without a record is returned (KILL r05)",
     "if th.info !== nothing ||\n                (th.flags & (TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)) != 0", "if true", None),
    ("get_interactor: a finished interactor without a record is refused (KILL r05)",
     "if th.info !== nothing ||\n                (th.flags & (TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)) != 0", "if th.info !== nothing", None),
    ("get_interactor: the finished flags are anded (KILL r05)",
     "(th.flags & (TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)) != 0", "(th.flags & (TH_INTERACTOR_NOMORE & TH_INTERACTOR_DONE)) != 0", None),
    ("get_interactor: the existence error of a missing record is not raised (KILL r05)",
     "            warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), t)\n            return nothing\n        elseif",
     "            return nothing\n        elseif", None),
    ("get_interactor: a text atom is taken for a blob (KILL r05)",
     "elseif isTextAtom(symbol)\n", "elseif is_blob(symbol)\n", None),
    ('get_interactor: the alias table is not read (KILL r05)',
     'w = get(gd.thread.thread_table, sym_key(symbol), UInt64(0)) ',
     'w = UInt64(0) ', None),
    ('get_interactor: the alias test is inverted (KILL r05)',
     '            if w != 0\n                symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)       # symbol = word2atom(w); goto from_symbol\n',
     '            if w == 0\n                symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)       # symbol = word2atom(w); goto from_symbol\n', None),
    ("get_interactor: the alias's handle is not followed (KILL r05)",
     '                symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)       # symbol = word2atom(w); goto from_symbol\n                continue\n',
     '                symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)       # symbol = word2atom(w); goto from_symbol\n', None),
    ('get_interactor: an atom that is no alias is a type error (KILL r05)',
     '                continue\n            end\n            warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), t)\n',
     '                continue\n            end\n            warn && PL_type_error(ld, "engine", t)\n', None),
    ("get_interactor: a handle that is no interactor is an existence error (KILL r05)",
     "        else\n            warn && PL_type_error(ld, \"engine\", t)\n            return nothing\n        end\n    end\nend",
     "        else\n            warn && PL_error(ld, ERR_EXISTENCE, mk_sym(T, :engine), t)\n            return nothing\n        end\n    end\nend", None),
    # ---- activate_interactor / suspend_interactor (r04) ----
    ("activate_interactor: the slot is not set (KILL r04)",
     "    TLD_set_LD(ld)                                  # TLD_set_LD(ld);\n    set_system_thread_id", "    set_system_thread_id", None),
    ("activate_interactor: the thread id is not set (KILL r04)",
     "    set_system_thread_id(ld.thread_info)            # ld->thread.info->tid", "    nothing                                         # ld->thread.info->tid", None),
    ("suspend_interactor: the engine is not detached (KILL r04)",
     "detach_engine!(info.thread_data::PL_local_data)         # detach_engine(th->info->thread_data)",
     "nothing                                                 # detach_engine(th->info->thread_data)", None),
    ("suspend_interactor: the record test is inverted (KILL r04)",
     "    info = th.info\n    if info !== nothing\n        detach_engine!", "    info = th.info\n    if info === nothing\n        detach_engine!", None),
    ("suspend_interactor: the slot is not restored (KILL r04)",
     "    TLD_set_LD(me)                                  # TLD_set_LD(me);\n    return me", "    return me", None),
    ("suspend_interactor: answers nothing (KILL r04)",
     "    return me\nend\n\n# PORT: pl-thread.c PL_create_engine", "    return nothing\nend\n\n# PORT: pl-thread.c PL_create_engine", None),
    # ---- PL_create_engine (r02) ----
    ("PL_create_engine: the current engine is not left (KILL r02)",
     "_, current = PL_set_engine(nothing)             # PL_set_engine(NULL, &current);",
     "current = PL_current_engine()                   # PL_set_engine(NULL, &current);", None),
    ("PL_create_engine: only ids from 3 are accepted (KILL r02)",
     "if PL_thread_attach_engine(ldmain, attributes) >= 0", "if PL_thread_attach_engine(ldmain, attributes) >= 3", None),
    ("PL_create_engine: a failed attach counts as made (KILL r02)",
     "if PL_thread_attach_engine(ldmain, attributes) >= 0", "if PL_thread_attach_engine(ldmain, attributes) < 0", None),
    ("PL_create_engine: the task is not attached to its engine again (KILL r02)",
     "    _set_engine(current)                            # PL_set_engine(current, NULL);\n    return e isa",
     "    return e isa", None),
    ("PL_create_engine: answers nothing (KILL r02)",
     "return e isa PL_local_data{T} ? e : nothing", "return nothing", None),
    # ---- PL_destroy_engine (r03) ----
    ("PL_destroy_engine: the engine is not destroyed (KILL r03)",
     "        rc = PL_thread_destroy_engine()\n        _set_engine(current)", "        rc = true\n        _set_engine(current)", None),
    ("PL_destroy_engine: the task is not attached to its engine again (KILL r03)",
     "        _set_engine(current)                        # PL_set_engine(current, NULL);\n        return rc",
     "        return rc", None),
    ("PL_destroy_engine: an engine that cannot be set answers true (KILL r03)",
     "        return rc\n    end\n    return false\nend", "        return rc\n    end\n    return true\nend", None),
    # ---- unalias_thread! (r08) ----
    ("unalias_thread!: the alias test is inverted (KILL r08)",
     "    name = th.alias\n    if name !== nothing", "    name = th.alias\n    if name === nothing", None),
    ("unalias_thread!: the table's answer is inverted (KILL r08)",
     '        if symbol != 0\n            th.alias = nothing',
     '        if symbol == 0\n            th.alias = nothing', None),
    ("unalias_thread!: the handle keeps its alias (KILL r08)",
     "            th.alias = nothing                      # th->alias = NULL_ATOM;\n", "", None),
    # ---- destroy_interactor! (r07) ----
    ('destroy_interactor!: the record test is inverted (KILL r07)',
     '    info = th.info\n    if info !== nothing\n        PL_destroy_engine(',
     '    info = th.info\n    if info === nothing\n        PL_destroy_engine(', None),
    ('free_thread_info: the alias of an engine goes with its record (KILL r06)',
     '(th.alias !== nothing && !info.is_engine) && unalias_thread!(gd, th)',
     'th.alias !== nothing && unalias_thread!(gd, th)', None),
    ("destroy_interactor!: the engine is not destroyed (KILL r07)",
     "        PL_destroy_engine(info.thread_data::Union{Nothing, PL_local_data{T}})   # PL_destroy_engine(th->info->thread_data);\n", "", None),
    ("destroy_interactor!: the engine is not counted (KILL r07)",
     "        @atomic gd.thread.engines_finished += 1     # ATOMIC_INC(&GD->statistics.engines_finished);\n        th.info = nothing                           # assert(th->info == NULL || gc)",
     "        th.info = nothing                           # assert(th->info == NULL || gc)", None),
    ("destroy_interactor!: the engine is counted twice (KILL r07)",
     "        @atomic gd.thread.engines_finished += 1     # ATOMIC_INC(&GD->statistics.engines_finished);\n        th.info = nothing                           # assert(th->info == NULL || gc)",
     "        @atomic gd.thread.engines_finished += 2     # ATOMIC_INC(&GD->statistics.engines_finished);\n        th.info = nothing                           # assert(th->info == NULL || gc)", None),
    ("destroy_interactor!: the record stays on the handle (KILL r07)",
     "        th.info = nothing                           # assert(th->info == NULL || gc): free_thread_info does it upstream\n    end\n    package = th.interactor_package",
     "    end\n    package = th.interactor_package", None),
    ("destroy_interactor!: the package is kept (KILL r07)",
     "    th.interactor_package = nothing                 # PL_erase", "    nothing                                         # PL_erase", None),
    ("destroy_interactor!: the flags are kept (KILL r07)",
     "    clear(th, TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)    # clear(th,", "    clear(th, UInt32(0))                        # clear(th,", None),
    ("destroy_interactor!: only NOMORE is cleared (KILL r07)",
     "    clear(th, TH_INTERACTOR_NOMORE | TH_INTERACTOR_DONE)    # clear(th,", "    clear(th, TH_INTERACTOR_NOMORE)             # clear(th,", None),
    ("destroy_interactor!: the lock is always released (KILL r07)",
     "if unlock && mutex !== nothing", "if mutex !== nothing", None),
    ("destroy_interactor!: the lock is never released (KILL r07)",
     "if unlock && mutex !== nothing", "if false && mutex !== nothing", None),
    ("destroy_interactor!: the mutex is kept (KILL r07)",
     "        th.interactor_mutex = nothing               # it is deleted by release_thread_handle()\n",
     "", None),
    ('destroy_interactor!: the alias is not removed (KILL r07)',
     '    unalias_thread!(gd, th)                         # unalias_thread(th);\n    return nothing',
     '    return nothing', None),
    # ---- done_interactor! (r06) ----
    ("done_interactor!: DONE is not set (KILL r06)",
     "    set(th, TH_INTERACTOR_DONE)                  # set(th, TH_INTERACTOR_DONE);\n", "", None),
    ('free_thread_info: the test for an engine is inverted (KILL r06)',
     '(th.alias !== nothing && !info.is_engine) && unalias_thread!(gd, th)',
     '(th.alias !== nothing && info.is_engine) && unalias_thread!(gd, th)', None),
    ("done_interactor!: the engine is not destroyed (KILL r06)",
     "    PL_thread_destroy_engine()                      # PL_thread_destroy_engine();\n    @atomic gd.thread.engines_finished += 1         # ATOMIC_INC",
     "    @atomic gd.thread.engines_finished += 1         # ATOMIC_INC", None),
    ("done_interactor!: the engine is not counted (KILL r06)",
     "    @atomic gd.thread.engines_finished += 1         # ATOMIC_INC(&GD->statistics.engines_finished);\n    th.info = nothing                               # assert(th->info == NULL): free_thread_info does it upstream",
     "    th.info = nothing                               # assert(th->info == NULL): free_thread_info does it upstream", None),
    ("done_interactor!: the record stays on the handle (KILL r06)",
     "    th.info = nothing                               # assert(th->info == NULL): free_thread_info does it upstream\n    return nothing",
     "    return nothing", None),
    # ---- copy_debug_mode! (r09) ----
    ("copy_debug_mode!: the debug test is inverted (KILL r09)",
     "if to.debugstatus_debugging != from.debugstatus_debugging", "if to.debugstatus_debugging == from.debugstatus_debugging", None),
    ("copy_debug_mode!: the trace test is inverted (KILL r09)",
     "if to.debugstatus_tracing != from.debugstatus_tracing", "if to.debugstatus_tracing == from.debugstatus_tracing", None),
    ("copy_debug_mode!: the debug mode is always on (KILL r09)",
     "debugmode(to, from.debugstatus_debugging, nothing, UInt32(0))", "debugmode(to, true, nothing, UInt32(0))", None),
    ("copy_debug_mode!: the trace mode is always off (KILL r09)",
     "tracemode(to, from.debugstatus_tracing, nothing)", "tracemode(to, false, nothing)", None),
    # ---- attachConsole (r10) ----
    ("attachConsole: answers true (KILL r10)",
     "    PL_discard_foreign_frame(ld, fid)               # PL_discard_foreign_frame(fid);\n    return rval",
     "    PL_discard_foreign_frame(ld, fid)               # PL_discard_foreign_frame(fid);\n    return true", None),
]

MUTANTS = [M(i + 1, what, old, new, tg) for i, (what, old, new, tg) in enumerate(_ROWS)]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_a15_swipl.jl', 'test/core_lang/test_thr_a19_swipl.jl', 'test/core_lang/test_thr_a3_class_a_swipl.jl', 'test/core_lang/test_thr_t10_class_a_swipl.jl', 'test/core_lang/test_thr_t2_class_a_swipl.jl', 'test/core_lang/test_thr_t4_class_a_swipl.jl', 'test/core_lang/test_thr_t6_class_a_swipl.jl', 'test/core_lang/test_thr_t8_class_a_swipl.jl', 'test/core_lang/test_thr_t9_class_a_swipl.jl'], ['A24-M3', 'A24-M4', 'A24-M5']),
    (['test/core_lang/test_mutex3.jl', 'test/core_lang/test_mutex4.jl', 'test/core_lang/test_thr_t2_class_a_swipl.jl'], ['A24-M6']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))

# Read in evidence/S13R1110D (S13FAULTTAB): no program and no test can tell these faults from the code.
_EQUIVALENT = {
    "A24-M44": "src/pl-thread.jl:344 free_thread_info has cleared the handle's link before this second clearing (pl-thread.c done_interactor asserts th->info == NULL)",
    "A24-M56": "src/pl-thread.jl:344 free_thread_info has cleared the handle's link before this second clearing (pl-thread.c done_interactor asserts th->info == NULL)",
}
for _m in MUTANTS:
    if _m["id"].split()[0] in _EQUIVALENT:
        _m["equivalent"] = _EQUIVALENT[_m["id"].split()[0]]
