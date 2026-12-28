"""Mutants of S13PKLOCK7 (the L_* mutexes are given back when an error ends their region).

No row for the regions whose code cannot be made to raise by a test: open_shared_object, lingerDefinition, the dirty table's look-up of
markPredicatesInEnvironments!, next_enum_mutex, recorded/2,3 with a bound key (its normal ways out: D2d, S13RECLK); of pl-thread.jl
initPrologThreads!, _set_main_engine!, enableThreads, PL_set_engine, next_enum_queue, message_queue_create/2, the two records of unify_thread_status, the debug mode and the size of a thread,
maybe_free_local_data!, the two CPU clocks, $thread_local_clause_count/3,
$thread_local_predicate_size/3, thread_signal/2 with a number, thread_create/3."""

T = "test/core_lang/test_s13pklock7_wb.jl"
MTX, PROF, PROC, THR = "src/pl-mutex.jl", "src/pl-prof.jl", "src/pl-proc.jl", "src/pl-thread.jl"
T_MTX = [T, "test/core_lang/test_mutex1.jl", "test/core_lang/test_sync10121_mutex.jl"]
T_PROF = [T, "test/core_lang/test_s13divprof1_swipl.jl"]
T_PROC = [T, "test/core_lang/test_thr_t14_class_a_swipl.jl"]
T_THR = [T, "test/core_lang/test_thr_t9_class_a_swipl.jl"]
T_REST = [T, "test/core_lang/test_thr_t9_class_a_swipl.jl", "test/core_lang/test_thr_t10_class_a_swipl.jl", "test/core_lang/test_thr_rest1_class_a_swipl.jl"]
T_INFO = [T, "test/core_lang/test_s13pklock6_wb.jl", "test/core_lang/test_thra23_swipl.jl", "test/core_lang/test_thr_t8_class_a_swipl.jl"]
TARGETS = sorted(set(T_MTX + T_PROF + T_PROC + T_THR + T_INFO + T_REST))


def keep(id_, file, targets, before, lock, ind=4):
    """The unlock moves from the `finally` to the end of the `try`: an error keeps the mutex. `before`: the last line(s) of the body."""
    sp = " " * ind
    return dict(id="S13PKLOCK7-" + id_, file=file, targets=targets,
                old=f"{before}{sp}finally\n{sp}    PL_UNLOCK(gd, {lock})\n{sp}end\n",
                new=f"{before}{sp}    PL_UNLOCK(gd, {lock})\n{sp}finally\n{sp}end\n")


def keep_value(id_, file, targets, before, value, lock):
    """The same for `x = try value finally unlock end`; `before` is the text above, up to the `try`."""
    return dict(id="S13PKLOCK7-" + id_, file=file, targets=targets,
                old=f"{before} = try\n        {value}\n    finally\n        PL_UNLOCK(gd, {lock})\n    end\n",
                new=f"{before} = {value}\n    PL_UNLOCK(gd, {lock})\n")


CREATE = "    PL_LOCK(gd, L_UMUTEX)\n    rval"
MUTANTS = [
    keep_value("M1 mutex_create/1 keeps L_UMUTEX after an error (KILL the mutex_create row)", MTX, T_MTX,
               "function mutex_create1(ld::PL_local_data, A1::term_t)::Bool\n    gd = _query_gd(ld)\n" + CREATE,
               "unlocked_pl_mutex_create(ld, A1) !== nothing", "L_UMUTEX"),
    keep_value("M2 mutex_create/2 keeps L_UMUTEX after an error (KILL the mutex_create row)", MTX, T_MTX,
               "        end\n    end\n\n    gd = _query_gd(ld)\n" + CREATE, "unlocked_pl_mutex_create(ld, A1) !== nothing", "L_UMUTEX"),
    keep("M3 mutex_destroy/1 keeps L_UMUTEX after an error (KILL the mutex_destroy row)", MTX, T_MTX,
         "            m.auto_destroy = true\n        end\n", "L_UMUTEX"),
    keep("M4 put_mutex keeps L_UMUTEX after an error (KILL the put_mutex row)", MTX, T_MTX,
         "            try_really_destroy_mutex(ld, m)\n        end\n", "L_UMUTEX"),
    dict(id="S13PKLOCK7-M5 get_mutex keeps L_UMUTEX after an error (KILL the get_mutex row)", file=MTX, targets=T_MTX,
         old="            return m\n        end\n    finally\n        PL_UNLOCK(gd, L_UMUTEX)\n    end\n",
         new="            PL_UNLOCK(gd, L_UMUTEX)\n            return m\n        end\n        PL_UNLOCK(gd, L_UMUTEX)\n    finally\n    end\n"),
    dict(id="S13PKLOCK7-M6 get_mutex answers a missing name without an error (KILL the get_mutex row: no exception is pending)", file=MTX, targets=T_MTX,
         old="    if missing_ || m !== nothing\n", new="    if m !== nothing\n"),
    keep("M7 unlock_mutexes_of_thread keeps L_UMUTEX after an error (KILL its row)", MTX, T_MTX,
         "        freeTableEnum(e)\n", "L_UMUTEX"),
    keep("P1 activateProfiler keeps L_THREAD after an error (KILL the profiler row)", PROF, T_PROF,
         "                gd.profile.thread = nothing\n            end\n        end\n", "L_THREAD"),
    dict(id="S13PKLOCK7-P2 activateProfiler raises no error when another thread profiles (KILL the refusal row)", file=PROF, targets=T_PROF,
         old="    if refused\n        return PL_error(", new="    if false\n        return PL_error("),
    keep("D1 $local_definitions/2 keeps L_THREAD after an error (KILL its row)", PROC, T_PROC,
         "ld, pair, _message_term(ld, :-, tit, _err_int(ld, cc))\n                                )\n                        end\n                    end\n", "L_THREAD", 16),
    keep_value("Q1 message_queue_create/1 keeps L_THREAD after an error (KILL the queue row)", THR, T_THR,
               "    PL_LOCK(gd, L_THREAD)\n    rval", "unlocked_message_queue_create(ld, A1, 0) !== nothing", "L_THREAD"),
    keep_value("Q2 get_message_queue keeps L_THREAD after an error (KILL the queue row)", THR, T_THR,
               "    PL_LOCK(gd, L_THREAD)\n    q", "get_message_queue_locked(ld, t)", "L_THREAD"),
    keep("Q3 is_message_queue/1 keeps L_THREAD after an error (KILL the queue row)", THR, T_THR,
         "                rc = q2 !== nothing && !(q2::message_queue{T}).destroyed\n            end\n", "L_THREAD", 8),
    dict(id="S13PKLOCK7-S1 unify_thread_status keeps L_THREAD after an error (KILL the status row)", file=THR, targets=T_THR,
         old="                    rc = unify_engine_status(ld, status, info)\n                end\n            finally\n                lock && PL_UNLOCK(gd, L_THREAD)\n            end\n",
         new="                    rc = unify_engine_status(ld, status, info)\n                end\n                lock && PL_UNLOCK(gd, L_THREAD)\n            finally\n            end\n"),
    keep("S2 set_thread_completion keeps L_THREAD after an error (KILL the status row)", THR, T_THR,
         "            info.status = PL_THREAD_FAILED\n        end\n", "L_THREAD"),
    keep("I1 free_thread_info keeps L_THREAD after an error (KILL the record row)", THR, T_INFO,
         "        push!(ts.free, info.pl_tid)                     # info->next_free = GD->thread.free; GD->thread.free = info\n", "L_THREAD"),
    dict(id="S13PKLOCK7-I2 free_thread_info keeps the handles' mutex after an error (KILL the record row)", file=THR, targets=T_INFO,
         old="                info.symbol = 0\n            end\n        finally\n            unlock(ts.handle_mutex)\n        end\n",
         new="                info.symbol = 0\n            end\n            unlock(ts.handle_mutex)\n        finally\n        end\n"),
    dict(id="S13PKLOCK7-I3 alloc_thread keeps L_THREAD after an error (KILL the record row)", file=THR, targets=T_INFO,
         old="        return info\n    finally\n        PL_UNLOCK(gd, L_THREAD)\n    end\n",
         new="        PL_UNLOCK(gd, L_THREAD)\n        return info\n    finally\n    end\n"),
    dict(id="S13PKLOCK7-I4 aliasThread! keeps L_THREAD after an error (KILL the record row)", file=THR, targets=T_INFO,
         old="    finally\n        PL_UNLOCK(gd, L_THREAD)\n    end\n    taken || return PL_no_memory(ld)\n",
         new="        PL_UNLOCK(gd, L_THREAD)\n    catch\n        rethrow()\n    end\n    taken || return PL_no_memory(ld)\n"),
    dict(id="S13PKLOCK7-I5 a taken alias is an exhausted memory (KILL the row of the taken alias in test_thr_t8, b11)", file=THR, targets=T_INFO,
         old="    taken || return PL_no_memory(ld)\n", new="    return PL_no_memory(ld)\n"),
    dict(id="S13PKLOCK7-Q4 message_queue_destroy/1 keeps L_THREAD after an error (KILL the queue row)", file=THR, targets=T_THR,
         old="    finally\n        PL_UNLOCK(gd, L_THREAD)\n    end\n    q === nothing && return FFALSE\n\n    if thread_queue\n",
         new="        PL_UNLOCK(gd, L_THREAD)\n    catch\n        rethrow()\n    end\n    q === nothing && return FFALSE\n\n    if thread_queue\n"),
    keep("D2 thread_detach/1 keeps L_THREAD after an error (KILL the detach row)", THR, T_REST,
         "                finally\n                    unlock(gd.thread.handle_mutex)\n                end\n            end\n        end\n", "L_THREAD"),
    dict(id="S13PKLOCK7-D3 thread_detach/1 keeps the handles' mutex after an error (KILL the detach row)", file=THR, targets=T_REST,
         old="info.symbol, ld)\n                    end\n                finally\n                    unlock(gd.thread.handle_mutex)\n",
         new="info.symbol, ld)\n                    end\n                    unlock(gd.thread.handle_mutex)\n                finally\n"),
    keep("G1 thread_signal/2 with a goal keeps L_THREAD after an error (KILL the signal row)", THR, T_REST,
         "            PL_erase(ld, sg.goal::record{T})                    # PL_erase(sg->goal); freeHeap(sg)\n        end\n", "L_THREAD"),
    keep("G2 thread_statistics/3 keeps L_THREAD after an error (KILL the statistics row)", THR, T_REST,
         "                return pl_statistics_ld(ld, tld, A2, A3) ? FTRUE : FFALSE\n            end\n        end\n", "L_THREAD"),
]
