"""Mutants of S13PKLOCK8 (order of the writes another thread may see).

No row for destroyLocalDefinition: it takes the same call as destroyDefinition, and its thread-local instance is not reached by a row
of the new file. No row for the memory order of one load or store: no test can show it for certain. No row for get_message_queue_locked
(its error report) and sizeof_thread: nothing a test can break makes them raise inside the region."""

T = "test/core_lang/test_s13pklock8_wb.jl"
PROC, THR = "src/pl-proc.jl", "src/pl-thread.jl"
T_THR = [T, "test/core_lang/test_thra23_swipl.jl", "test/core_lang/test_thr_a20_swipl.jl"]
T_PROC = [T, "test/core_lang/test_proc6_swipl.jl"]
TARGETS = sorted(set(T_PROC + T_THR + ["test/core_lang/test_cgc_consider_swipl.jl"]))


def m(id_, file, old, new, targets):
    return dict(id="S13PKLOCK8-" + id_, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("I1 destroyDefinition! releases the indexes first (KILL the destroyDefinition! row)", PROC,
      "            deleteIndexesDefinition!(def, gd, ld)\n",
      "            deleteIndexes!(def, def.impl_clauses, true, gd, ld)\n", T_PROC),
    m("P1 considerClauseGC! counts with -1 (KILL the considerClauseGC! row)", PROC,
      "        stats.dirty_pred_clauses == -1 && return false  # already kicked in\n", "",
      [T, "test/core_lang/test_cgc_consider_swipl.jl"]),
    m("T1 create_thread_handle_ keeps the handle mutex after an error (KILL the mutex row)", THR,
      "    th = try\n        current_thread_handle(gd, info)\n    finally\n        unlock(handle_mutex)\n    end\n",
      "    th = current_thread_handle(gd, info)\n    unlock(handle_mutex)\n", T_THR),
    m("T2 thread_thread_property keeps the handle mutex after an error (KILL the mutex row)", THR,
      "                    thread = nothing\n                end\n            end\n        finally\n            unlock(handle_mutex)\n        end\n",
      "                    thread = nothing\n                end\n            end\n            unlock(handle_mutex)\n        finally\n        end\n", T_THR),
    m("T3 markAtomsMessageQueues keeps the queue table's mutex after an error (KILL the mutex row)", THR,
      "                finally\n                    unlock(ts.queueTable_mutex)\n                end\n",
      "                    unlock(ts.queueTable_mutex)\n                finally\n                end\n", T_THR),
]
