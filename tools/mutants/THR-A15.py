# ORIGINAL: THR-A15's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-A15.py — the mutation battery of THR-A15 (src/pl-thread.jl: ThError, round_pages, ldata_in_use,
# forThreadLocalDataUnsuspended, init/free_predicate_references!, def_ref, _mqref_serial, _record_size, sizeof_message_queue,
# write_message_queue_ref, release_message_queue_ref!, save_message_queue, load_message_queue; src/pl-incl.jl: the 13-argument
# constructor of PL_thread_info), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as THR-A11.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_thr_a15_swipl.jl (each id names its testset).
# Verdicts: written by the battery, not yet run.
# Every `old` was counted exactly once in its file at wip/thra3 before this file was written (python3 -I str.count, no Julia
# run): RE-FIT any that `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the A15 test, plus the thread tests that run the code the mutants touch: alloc_thread and the
# PL_thread_info constructor (test_thr_t2, t3), the queue table and its blob (t4), the message predicates that read the queue
# blob (t7), the thread status code (a3) and the thread local data scans (a7).
# NOT LISTED (with its reason):
#   * `lock(queue.gc_mutex)` of sizeof_message_queue and `lock(ts.queueTable_mutex)` of release_message_queue_ref!: one task
#     runs, so a missing lock changes no answer; the UNLOCK of sizeof_message_queue has its mutant (the lock stays held).
#   * `init_predicate_references!` and `free_predicate_references!` have the same body (`empty!`): each has its own mutant.
TARGETS = [
    "test/core_lang/test_thr_a15_swipl.jl",
    "test/core_lang/test_thr_t2_class_a_swipl.jl",
    "test/core_lang/test_thr_t3_class_a_swipl.jl",
    "test/core_lang/test_thr_t4_class_a_swipl.jl",
    "test/core_lang/test_thr_t7_class_a_swipl.jl",
    "test/core_lang/test_thr_a3_class_a_swipl.jl",
    "test/core_lang/test_thr_a7_class_a_swipl.jl",
]
TH = "src/pl-thread.jl"
IN = "src/pl-incl.jl"
MUTANTS = [
    # ---- the members of the record (testset r01) ----
    dict(id="A15-M1 the constructor starts with in_exit_hooks true (KILL r01)", file=IN, targets=TARGETS,
         old="return_value, false, false, 0, UInt64(0), nothing,\n        0, stats,", new="return_value, true, false, 0, UInt64(0), nothing,\n        0, stats,"),
    dict(id="A15-M2 the constructor starts with joined_by_creator true (KILL r01)", file=IN, targets=TARGETS,
         old="return_value, false, false, 0, UInt64(0), nothing,\n        0, stats,", new="return_value, false, true, 0, UInt64(0), nothing,\n        0, stats,"),
    dict(id="A15-M3 the constructor starts with joining_by 1 (KILL r01)", file=IN, targets=TARGETS,
         old="return_value, false, false, 0, UInt64(0), nothing,\n        0, stats,", new="return_value, false, false, 1, UInt64(0), nothing,\n        0, stats,"),
    dict(id="A15-M4 the constructor starts with symbol 1 (KILL r01)", file=IN, targets=TARGETS,
         old="return_value, false, false, 0, UInt64(0), nothing,\n        0, stats,", new="return_value, false, false, 0, UInt64(1), nothing,\n        0, stats,"),
    dict(id="A15-M5 the final cputime starts at 1.0 (KILL r01)", file=IN, targets=TARGETS,
         old="stats = PL_thread_final_statistics(0.0, UInt64(0))", new="stats = PL_thread_final_statistics(1.0, UInt64(0))"),
    dict(id="A15-M6 the final inferences start at 1 (KILL r01)", file=IN, targets=TARGETS,
         old="stats = PL_thread_final_statistics(0.0, UInt64(0))", new="stats = PL_thread_final_statistics(0.0, UInt64(1))"),
    dict(id="A15-M7 the constructor starts with a task (KILL r01)", file=IN, targets=TARGETS,
         old="UInt64(0), nothing,\n        0, stats,\n        nothing, nothing, UInt64(0)", new="UInt64(0), nothing,\n        0, stats,\n        Task(() -> nothing), nothing, UInt64(0)"),
    # ---- ThError, round_pages (r02) ----
    dict(id="A15-M8 ThError reads the next error number (KILL r02)", file=TH, targets=TARGETS,
         old="return Libc.strerror(Int(e))", new="return Libc.strerror(Int(e) + 1)"),
    dict(id="A15-M9 round_pages adds a whole page (KILL r02: round_pages(psize))", file=TH, targets=TARGETS,
         old="return (Int(n) + psize - 1) & ~(psize - 1)", new="return (Int(n) + psize) & ~(psize - 1)"),
    dict(id="A15-M10 round_pages does not mask (KILL r02: round_pages(1))", file=TH, targets=TARGETS,
         old="return (Int(n) + psize - 1) & ~(psize - 1)", new="return Int(n) + psize - 1"),
    dict(id="A15-M11 round_pages keeps the low bits (KILL r02)", file=TH, targets=TARGETS,
         old="return (Int(n) + psize - 1) & ~(psize - 1)", new="return (Int(n) + psize - 1) & (psize - 1)"),
    # ---- ldata_in_use (r03) ----
    dict(id="A15-M12 ldata_in_use is true for local data no record owns (KILL r03)", file=TH, targets=TARGETS,
         old="if info !== nothing && info.thread_data === ld", new="if info !== nothing && info.thread_data !== ld"),
    dict(id="A15-M13 ldata_in_use passes over the highest record (KILL r03)", file=TH, targets=TARGETS,
         old="    ts = gd.thread\n    for i in 1:highest_thread_id(ts)\n        info = ts.infos[i]\n        if info !== nothing && info.thread_data === ld",
         new="    ts = gd.thread\n    for i in 1:(highest_thread_id(ts) - 1)\n        info = ts.infos[i]\n        if info !== nothing && info.thread_data === ld"),
    dict(id="A15-M14 ldata_in_use answers true for no record at all (KILL r03)", file=TH, targets=TARGETS,
         old="            return true\n        end\n    end\n    return false\nend\n\n# PORT: pl-thread.c forThreadLocalDataUnsuspended",
         new="            return true\n        end\n    end\n    return true\nend\n\n# PORT: pl-thread.c forThreadLocalDataUnsuspended"),
    # ---- forThreadLocalDataUnsuspended (r04) ----
    dict(id="A15-M15 the scan visits the caller (KILL r04)", file=TH, targets=TARGETS,
         old="        if i != me\n", new="        if i != 0\n"),
    dict(id="A15-M16 the scan needs a running thread that is also in its exit hooks (KILL r04)", file=TH, targets=TARGETS,
         old="(info.status == PL_THREAD_RUNNING || info.in_exit_hooks)\n                tld = _acquire_ldata", new="(info.status == PL_THREAD_RUNNING && info.in_exit_hooks)\n                tld = _acquire_ldata"),
    dict(id="A15-M17 the scan ignores the exit hooks (KILL r04)", file=TH, targets=TARGETS,
         old="(info.status == PL_THREAD_RUNNING || info.in_exit_hooks)\n                tld = _acquire_ldata", new="(info.status == PL_THREAD_RUNNING)\n                tld = _acquire_ldata"),
    dict(id="A15-M18 the scan takes every status from RUNNING up (KILL r04: an EXITED thread)", file=TH, targets=TARGETS,
         old="(info.status == PL_THREAD_RUNNING || info.in_exit_hooks)\n                tld = _acquire_ldata", new="(info.status >= PL_THREAD_RUNNING || info.in_exit_hooks)\n                tld = _acquire_ldata"),
    dict(id="A15-M19 the scan calls the callback for a thread with no local data (KILL r04: caller is thread 2)", file=TH, targets=TARGETS,
         old="                if tld !== nothing\n                    lock(tld.scan_lock)", new="                if true\n                    lock(tld.scan_lock)"),
    dict(id="A15-M20 the scan reads no thread at all (KILL r04)", file=TH, targets=TARGETS,
         old="    me = PL_thread_self(ld)\n    for i in 1:highest_thread_id(ts)\n        if i != me", new="    me = PL_thread_self(ld)\n    for i in 1:0\n        if i != me"),
    # ---- the predicate references (r05) ----
    dict(id="A15-M21 init_predicate_references! leaves the references (KILL r05)", file=TH, targets=TARGETS,
         old="function init_predicate_references!(ld::PL_local_data{T})::Nothing where {T}\n    refs = ld.predicate_references\n",
         new="function init_predicate_references!(ld::PL_local_data{T})::Nothing where {T}\n    refs = ld.predicate_references\n    return nothing\n"),
    dict(id="A15-M21b copy_local_data! keeps the references of the new engine (KILL r05)", file=TH, targets=TARGETS,
         old="    init_predicate_references!(ldnew)\n", new=""),
    dict(id="A15-M22 free_predicate_references! leaves the references (KILL r05)", file=TH, targets=TARGETS,
         old="function free_predicate_references!(ld::PL_local_data)::Nothing\n    refs = ld.predicate_references\n",
         new="function free_predicate_references!(ld::PL_local_data)::Nothing\n    refs = ld.predicate_references\n    return nothing\n"),
    dict(id="A15-M23 def_ref answers the last reference (KILL r05)", file=TH, targets=TARGETS,
         old="    top > 0 || throw(BoundsError(refs, top))\n", new="    top > 0 || throw(BoundsError(refs, top))\n    top = length(refs)\n"),
    # ---- _record_size, sizeof_message_queue (r06) ----
    dict(id="A15-M24 a record's size counts 4 bytes a value (KILL r06)", file=TH, targets=TARGETS,
         old="return length(r.code) + 8 * length(r.values)", new="return length(r.code) + 4 * length(r.values)"),
    dict(id="A15-M25 a record's size leaves the values out (KILL r06)", file=TH, targets=TARGETS,
         old="return length(r.code) + 8 * length(r.values)", new="return length(r.code)"),
    dict(id="A15-M26 a record's size leaves the code out (KILL r06)", file=TH, targets=TARGETS,
         old="return length(r.code) + 8 * length(r.values)", new="return 8 * length(r.values)"),
    dict(id="A15-M27 the message struct counts 16 bytes (KILL r06)", file=TH, targets=TARGETS,
         old="size += 32 ", new="size += 16 "),
    dict(id="A15-M28 the queue size leaves the records out (KILL r06)", file=TH, targets=TARGETS,
         old="message === nothing || (size += _record_size(message))", new="message === nothing || (size += 0)"),
    dict(id="A15-M29 the queue size stops after the first message (KILL r06)", file=TH, targets=TARGETS,
         old="            msgp = msgp.next\n        end\n    finally\n        unlock(queue.gc_mutex)",
         new="            msgp = nothing\n        end\n    finally\n        unlock(queue.gc_mutex)"),
    dict(id="A15-M30 the queue size leaves gc_mutex locked (KILL r06)", file=TH, targets=TARGETS,
         old="    finally\n        unlock(queue.gc_mutex)\n    end\n    return size", new="    finally\n        nothing\n    end\n    return size"),
    # ---- _mqref_serial, write_message_queue_ref (r07) ----
    dict(id="A15-M31 the queue number is read one too high (KILL r07)", file=TH, targets=TARGETS,
         old="return Int(reinterpret(Int64, at.name[1:8])[1])", new="return Int(reinterpret(Int64, at.name[1:8])[1]) + 1"),
    dict(id="A15-M32 a text atom is taken for a queue blob (KILL r07)", file=TH, targets=TARGETS,
         old="    is_blob(a) || return 0\n", new="    nothing\n"),
    dict(id="A15-M33 the text of a queue ref has no 0x (KILL r07)", file=TH, targets=TARGETS,
         old="Sfputs(\"<message_queue>(0x\" * string(serial; base=16) * \")\", s)", new="Sfputs(\"<message_queue>(\" * string(serial; base=16) * \")\", s)"),
    dict(id="A15-M34 the number of a queue ref is decimal (KILL r07: queue 12)", file=TH, targets=TARGETS,
         old="Sfputs(\"<message_queue>(0x\" * string(serial; base=16) * \")\", s)", new="Sfputs(\"<message_queue>(0x\" * string(serial; base=10) * \")\", s)"),
    dict(id="A15-M35 write_message_queue_ref answers false (KILL r07)", file=TH, targets=TARGETS,
         old=" * \")\", s)\n    return true", new=" * \")\", s)\n    return false"),
    # ---- release_message_queue_ref! (r08) ----
    dict(id="A15-M36 release leaves the queue initialised (KILL r08)", file=TH, targets=TARGETS,
         old="        destroy_message_queue!(qq)                      # can be called twice", new="        nothing"),
    dict(id="A15-M37 release deletes a destroyed queue from the table and keeps a live one (KILL r08)", file=TH, targets=TARGETS,
         old="            if !qq.destroyed\n                deleteHTable(", new="            if qq.destroyed\n                deleteHTable("),
    dict(id="A15-M38 release keeps the queue in its slot (KILL r08)", file=TH, targets=TARGETS,
         old="        ts.queue_refs[serial] = nothing ", new="        nothing "),
    dict(id="A15-M39 release does not delete the table entry (KILL r08)", file=TH, targets=TARGETS,
         old="                deleteHTable(ts.queue_table::QueueTable{T}, sym_key(qq.id::T))", new="                nothing"),
    dict(id="A15-M40 release takes a non-queue atom for a queue (KILL r08: the named queue)", file=TH, targets=TARGETS,
         old="    if q !== nothing\n        qq = q::message_queue{T}", new="    if true\n        qq = q::message_queue{T}"),
    dict(id="A15-M41 release answers false (KILL r08)", file=TH, targets=TARGETS,
         old="PL_free(q)\n    end\n    return true", new="PL_free(q)\n    end\n    return false"),
    # ---- save_message_queue, load_message_queue (r09) ----
    dict(id="A15-M42 save answers true after the warning (KILL r09)", file=TH, targets=TARGETS,
         old="    return PL_warningX(gd, ld, msg)", new="    PL_warningX(gd, ld, msg)\n    return true"),
    dict(id="A15-M43 the save warning has no 0x (KILL r09)", file=TH, targets=TARGETS,
         old="msg = \"Cannot save reference to <message_queue>(0x\" * string(serial; base=16) * \")\"",
         new="msg = \"Cannot save reference to <message_queue>(\" * string(serial; base=16) * \")\""),
    dict(id="A15-M44 the save warning writes the number in decimal (KILL r09: queue 11)", file=TH, targets=TARGETS,
         old="msg = \"Cannot save reference to <message_queue>(0x\" * string(serial; base=16) * \")\"",
         new="msg = \"Cannot save reference to <message_queue>(0x\" * string(serial; base=10) * \")\""),
    dict(id="A15-M45 the save warning leaves the text out (KILL r09)", file=TH, targets=TARGETS,
         old="msg = \"Cannot save reference to <message_queue>(0x\"", new="msg = \"Cannot save <message_queue>(0x\""),
    dict(id="A15-M46 a loaded queue reference has another name (KILL r09)", file=TH, targets=TARGETS,
         old="codeunits(\"<saved-message-queue-ref>\")", new="codeunits(\"<saved-message-queue>\")"),
    dict(id="A15-M47 a loaded queue reference is cut short (KILL r09)", file=TH, targets=TARGETS,
         old="codeunits(\"<saved-message-queue-ref>\")", new="codeunits(\"<saved-\")"),
]
