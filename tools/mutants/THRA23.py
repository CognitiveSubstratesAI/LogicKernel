# ORIGINAL: THR-A23's mutant list — no swipl-devel counterpart.
# tools/mutants/THRA23.py — the mutation battery of THR-A23 (src/pl-thread.jl, section "THR-A23": the thread handle blob group:
# create_thread_handle, symbol_thread_handle, _free_thread_handle!, write_thread_handle, gc_thread, release_thread_handle, save_thread,
# load_thread, discard_thread, thread_gc_loop, start_thread_gc_thread), run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's (as THR-A22.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. Killed by
# test/core_lang/test_thra23_swipl.jl (each id names its testset); the A24 test also calls these functions (its handles are made by
# create_thread_handle, its engines end through discard-free paths), so both files are TARGETS (audit D-0238).
# Verdicts: written by the battery, not yet run. Every `old` was counted exactly once in src/pl-thread.jl (python3 -I, no Julia run).
# NO MUTANT HANGS: none drops `schedule(t)` before `wait(t)`, the pop of `thread_gc_loop` is kept (a dropped pop would loop for ever),
# `while info.thread_data !== nothing` becomes `while false` only, and no row drops a `PL_UNLOCK` (a lock leaked by the collector's
# task would block a later task of the same database).
TARGETS = [
    "test/core_lang/test_thra23_swipl.jl",
    "test/core_lang/test_thra24_swipl.jl",
]
TH = "src/pl-thread.jl"


def M(n, what, old, new):
    return dict(id="A23-M%d %s" % (n, what), file=TH, targets=TARGETS, old=old, new=new)


_ROWS = [
    # ---- create_thread_handle / _thread_handle_bytes / symbol_thread_handle (r01, r02) ----
    ("create_thread_handle: the test of an existing symbol is inverted (KILL r02)",
     '(info.status == PL_THREAD_UNUSED || symbol == 0) && return nothing',
     '(info.status == PL_THREAD_UNUSED || symbol != 0) && return nothing'),
    ("create_thread_handle: the mutex rule is swapped (KILL r02)",
     "    info.is_engine && init_interactor_mutex(ref)\n", "    info.is_engine || init_interactor_mutex(ref)\n"),
    ("create_thread_handle: engine_id is the id + 1 (KILL r02)",
     'nothing, nothing, nothing, info.pl_tid, UInt32(0), 0, 0, 0, nothing, nothing,',
     'nothing, nothing, nothing, info.pl_tid + 1, UInt32(0), 0, 0, 0, nothing, nothing,'),
    ("create_thread_handle: the serial is the length + 1 (KILL r02)",
     "ref.serial = registry_add!(gd.thread.handles, ref)", "ref.serial = registry_add!(gd.thread.handles, ref) + 1"),
    ("create_thread_handle: the handle is not pushed (KILL r02)",
     "    ref.serial = registry_add!(gd.thread.handles, ref)", "    ref.serial = length(gd.thread.handles) + 1"),
    ("create_thread_handle: info.symbol is not set (KILL r02)",
     '            info.symbol = w                         # info->symbol = ref->symbol\n', ""),
    ("create_thread_handle: ref.symbol stays nothing (KILL r02)",
     "ref.symbol = _blob_term!(gd.atoms, gd.atom_symbols, T, w)", "ref.symbol = nothing"),
    ("_thread_handle_bytes: the payload is the serial + 1 (KILL r01)",
     "_thread_handle_bytes(serial::Int)::Vector{UInt8} =\n    collect(reinterpret(UInt8, Int64[serial]))",
     "_thread_handle_bytes(serial::Int)::Vector{UInt8} =\n    collect(reinterpret(UInt8, Int64[serial + 1]))"),
    ("symbol_thread_handle: a text atom is not refused up front (KILL r02)",
     "is_blob(a) || return nothing                    # a && (data=PL_blob_data(a, &len, &type))",
     "true || return nothing                          # a && (data=PL_blob_data(a, &len, &type))"),
    ("symbol_thread_handle: the blob type is not tested (KILL r02)",
     '    (at.type === thread_blob && length(at.name) >= 8) || return nothing     # type == &thread_blob\n',
     '    length(at.name) >= 8 || return nothing\n'),
    ("symbol_thread_handle: the lower bound admits 0 (KILL r02)",
     "(1 <= serial <= length(gd.thread.handles))", "(0 <= serial <= length(gd.thread.handles))"),
    ("symbol_thread_handle: the upper bound excludes the last (KILL r02)",
     "(1 <= serial <= length(gd.thread.handles))", "(1 <= serial < length(gd.thread.handles))"),
    ("symbol_thread_handle: the lower bound is dropped (KILL r02)",
     "(1 <= serial <= length(gd.thread.handles))", "(serial <= length(gd.thread.handles))"),
    # ---- _free_thread_handle! (r02) ----
    ("_free_thread_handle!: the slot test is dropped (KILL r02)",
     "if 1 <= ref.serial <= length(gd.thread.handles) && gd.thread.handles[ref.serial] === ref",
     "if 1 <= ref.serial <= length(gd.thread.handles)"),
    ("_free_thread_handle!: the slot is not cleared (KILL r02)",
     "        gd.thread.handles[ref.serial] = nothing\n", "        nothing\n"),
    # ---- write_thread_handle (r03) ----
    ("write_thread_handle: engine and thread are swapped (KILL r03)",
     "kind = (ref.flags & TH_IS_INTERACTOR) != 0 ? \"engine\" : \"thread\"\n    print(s,",
     "kind = (ref.flags & TH_IS_INTERACTOR) != 0 ? \"thread\" : \"engine\"\n    print(s,"),
    ("write_thread_handle: the id is the serial (KILL r03)",
     "print(s, \"<\", kind, \">(\", ref.engine_id, \",0x\"", "print(s, \"<\", kind, \">(\", ref.serial, \",0x\""),
    ("write_thread_handle: the pointer is in decimal (KILL r03)",
     "string(ref.serial; base=16), \")\")\n    return true", "string(ref.serial; base=10), \")\")\n    return true"),
    ("write_thread_handle: answers false (KILL r03)",
     "string(ref.serial; base=16), \")\")\n    return true", "string(ref.serial; base=16), \")\")\n    return false"),
    # ---- save_thread / load_thread (r04) ----
    ("save_thread: engine and thread are swapped (KILL r04)",
     "kind = (ref.flags & TH_IS_INTERACTOR) != 0 ? \"engine\" : \"thread\"\n    return PL_warningX(",
     "kind = (ref.flags & TH_IS_INTERACTOR) != 0 ? \"thread\" : \"engine\"\n    return PL_warningX("),
    ("save_thread: the text differs (KILL r04)",
     "\"Cannot save reference to <\"", "\"Cannot save ref to <\""),
    ("save_thread: the id is the serial (KILL r04)",
     "\"Cannot save reference to <\", kind, \">(\", ref.engine_id, \",0x\",",
     "\"Cannot save reference to <\", kind, \">(\", ref.serial, \",0x\","),
    ("save_thread: the pointer is in decimal (KILL r04)",
     "string(ref.serial; base=16), \")\"\n        )", "string(ref.serial; base=10), \")\"\n        )"),
    ("load_thread: the atom's text differs (KILL r04)",
     "codeunits(\"<saved-thread-handle>\")", "codeunits(\"<saved-handle>\")"),
    # ---- gc_thread / release_thread_handle (r05, r06) ----
    ("gc_thread: the halt test is inverted (KILL r05)",
     "if gd.halt_cleaning == CLN_NORMAL               # otherwise we are terminating",
     "if gd.halt_cleaning != CLN_NORMAL               # otherwise we are terminating"),
    ("gc_thread: next_free is nothing (KILL r05)",
     "ref.next_free = ts.gced_threads::Union{Nothing, thread_handle{T}}", "ref.next_free = nothing"),
    ("gc_thread: the chain head is not set (KILL r05)",
     "            ts.gced_threads = ref\n        finally", "        finally"),
    ("gc_thread: the collector is not started (KILL r05)",
     "        start_thread_gc_thread(gd)\n    else\n        free_released_handle(gd, ref)", "    else\n        free_released_handle(gd, ref)"),
    ("gc_thread: a terminating system does not free the handle (KILL r05)",
     "        free_released_handle(gd, ref)               # SYNC", "        nothing                                     # SYNC"),
    ("release_thread_handle: a blob without a handle answers false (KILL r05)",
     "ref === nothing && return true", "ref === nothing && return false"),
    ("release_thread_handle: info.symbol is not cleared (KILL r05)",
     '        info.symbol = 0                             # free_thread_info() clears ref.info\n', ''),
    ("release_thread_handle: the info test is inverted (KILL r05)",
     "if info !== nothing                             # if ( (info=ref->info) )",
     "if info === nothing                             # if ( (info=ref->info) )"),
    ("release_thread_handle: a thread's handle is freed at once (KILL r05)",
     "        gc_thread(gd, ref)\n    else", "        _free_thread_handle!(gd, ref)\n    else"),
    ("release_thread_handle: a handle without a record is not freed (KILL r05)",
     "_free_thread_handle!(gd, ref)               # PL_free(ref)\n    end\n    return true",
     "nothing                                     # PL_free(ref)\n    end\n    return true"),
    ("release_thread_handle: answers false (KILL r05)",
     "    return true\nend\n\n# PORT: pl-thread.c save_thread", "    return false\nend\n\n# PORT: pl-thread.c save_thread"),
    # ---- discard_thread (r07) ----
    ("discard_thread: the interactor is destroyed without gc (KILL r07)",
     "destroy_interactor(h, true, false)          # cannot be running", "destroy_interactor(h, false, false)         # cannot be running"),
    ("discard_thread: the interactor is destroyed with unlock (KILL r07)",
     "destroy_interactor(h, true, false)          # cannot be running", "destroy_interactor(h, true, true)           # cannot be running"),
    ("discard_thread: an interactor goes on after destroy_interactor (KILL r07)",
     "destroy_interactor(h, true, false)          # cannot be running\n        return nothing\n",
     "destroy_interactor(h, true, false)          # cannot be running\n"),
    ("discard_thread: alive is negated (KILL r07)",
     "alive = is_alive(info.status)", "alive = !is_alive(info.status)"),
    ("discard_thread: an alive thread that is detached is detached (KILL r07)",
     'if alive && !info.detached\n            if info.has_tid', 'if alive && info.detached\n            if info.has_tid'),
    ("discard_thread: the thread id test is negated (KILL r07)",
     'if info.has_tid\n                lock(handle_mutex)', 'if !info.has_tid\n                lock(handle_mutex)'),
    ("discard_thread: detach is dropped (KILL r07)",
     'info.detached = true                    # pthread_detach(info->tid) == 0', 'nothing                                 # pthread_detach(info->tid) == 0'),
    ("discard_thread: the record guard is dropped (KILL r07)",
     '    if info === nothing                             # already reclaimed\n', '    if false                                        # already reclaimed\n'),
    ("discard_thread: only a thread that is not joined is finished (KILL r07)",
     "    if join                                         # SYNC 11.0.4: 96e0943d3", "    if !join                                        # SYNC 11.0.4: 96e0943d3"),
    ("discard_thread: a detached thread is joined (KILL r07)",
     '        elseif !alive && !info.detached\n            join = ',
     '        elseif !alive\n            join = '),
    ("discard_thread: a thread somebody joins is joined again (KILL r07)",
     '        join = info.joining_by == 0                 # COMP',
     '        join = true                                 # COMP'),
    ("discard_thread: joining_by is set to 1 (KILL r07)",
     '                info.joining_by = -1\n            else ', '                info.joining_by = 1\n            else '),
    ("discard_thread: join is not set (KILL r07)",
     '                info.joining_by = -1\n            else ', '                join = false\n            else '),
    ("discard_thread: a detached thread that has completed is reclaimed (KILL r07; 96e0943d3)",
     "    if join                                         # SYNC 11.0.4: 96e0943d3", "    if !alive                                       # SYNC 11.0.4: 96e0943d3"),
    ("discard_thread: the task is not waited for (KILL r07)",
     "wait(info.task::Task)               # pthread_join", "nothing                             # pthread_join"),
    ("discard_thread: a failed task is rethrown (KILL r07)",
     "err isa TaskFailedException || rethrow()", "false || rethrow()"),
    ("discard_thread: the thread's data is not waited for (KILL r07)",
     "while info.thread_data !== nothing", "while false"),
    ("discard_thread: the record is not freed (KILL r07)",
     "        free_thread_info(gd, info)\n    end\n    return nothing\nend\n\n# ORIGINAL: the default",
     "        nothing\n    end\n    return nothing\nend\n\n# ORIGINAL: the default"),
    ("_no_destroy_interactor: the default does not raise (KILL r07)",
     "error(\"destroy_interactor: the caller did not supply it\")", "nothing"),
    # ---- thread_gc_loop / start_thread_gc_thread (r08) ----
    ("thread_gc_loop: the halt test is inverted (KILL r08)",
     "if gd.halt_cleaning == CLN_NORMAL\n                discard_thread(", "if gd.halt_cleaning != CLN_NORMAL\n                discard_thread("),
    ("thread_gc_loop: the interactor argument is not passed (KILL r08)",
     "discard_thread(gd, h, destroy_interactor)", "discard_thread(gd, h)"),
    ("thread_gc_loop: the handle is not freed (KILL r08)",
     "                _free_thread_handle!(gd, h)         # PL_free(h)", "                nothing                             # PL_free(h)"),
    ("thread_gc_loop: the thread of a freed handle remembers it (KILL r08; 821c07e15)",
     "                free_released_handle(gd, h)         # SYNC 11.0.4: 821c07e15", "                _free_thread_handle!(gd, h)         # SYNC 11.0.4: 821c07e15"),
    ("gc_thread: the thread of a freed handle remembers it (KILL r05; 821c07e15)",
     "        free_released_handle(gd, ref)               # SYNC", "        _free_thread_handle!(gd, ref)               # SYNC"),
    ("thread_gc_loop: the running flag is not cleared (KILL r08)",
     "    ts.thread_gc_running = false\n    return nothing\nend\n\n# PORT: pl-thread.c start_thread_gc_thread",
     "    return nothing\nend\n\n# PORT: pl-thread.c start_thread_gc_thread"),
    ("thread_gc_loop: the pop sets the chain to nothing (KILL r08)",
     "h === nothing || (ts.gced_threads = h.next_free)", "h === nothing || (ts.gced_threads = nothing)"),
    ("start_thread_gc_thread: the running test is inverted (KILL r08)",
     "if !ts.thread_gc_running\n        ts.thread_gc_running = true", "if ts.thread_gc_running\n        ts.thread_gc_running = true"),
    ("start_thread_gc_thread: the flag is not set (KILL r08)",
     "        ts.thread_gc_running = true\n        destroy =", "        destroy ="),
    ("start_thread_gc_thread: the task does nothing (KILL r08)",
     "t = Task(() -> thread_gc_loop(gd, destroy))", "t = Task(() -> nothing)"),
    ("start_thread_gc_thread: the answer is nothing (KILL r08)",
     "        schedule(t)\n        return t", "        schedule(t)\n        return nothing"),
]

MUTANTS = [M(i + 1, what, old, new) for i, (what, old, new) in enumerate(_ROWS)]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_mutex4.jl'], ['A23-M8']),
    (['test/core_lang/test_prolog_flag_swipl.jl'], ['A23-M25', 'A23-M26', 'A23-M27', 'A23-M28', 'A23-M29']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
