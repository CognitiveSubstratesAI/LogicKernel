"""Mutants of S13PKLOCK6 (L_THREAD is given back when an error ends its region).

The memory fences of the step (visibleClause, getLocalProcDefinition, setThreadLocalDefinition!, trie_intern_indirect) have no row: on x86-64
an acquire or release fence only binds the compiler, so no test can show one for certain."""

T = "test/core_lang/test_s13pklock6_wb.jl"
F = "src/pl-thread.jl"
DISCARD = [T, "test/core_lang/test_thra23_swipl.jl"]
FREE = [T, "test/core_lang/test_s13thrc_wb.jl", "test/core_lang/test_s13thx_swipl.jl", "test/core_lang/test_s13procps_swipl.jl", "test/core_lang/test_s13resatom_wb.jl"]
JOIN = [T, "test/core_lang/test_s13thrc_wb.jl", "test/core_lang/test_thr_t9_class_a_swipl.jl"]
TARGETS = sorted(set(DISCARD + FREE + JOIN))

MUTANTS = [
    dict(id="S13PKLOCK6-L1 discard_thread keeps L_THREAD after an error (KILL the discard_thread row)", file=F, targets=DISCARD,
         old="    finally\n        PL_UNLOCK(gd, L_THREAD)\n    end\n    info = info::PL_thread_info{T}\n\n    if !alive\n",
         new="    catch\n        rethrow()\n    end\n    PL_UNLOCK(gd, L_THREAD)\n    info = info::PL_thread_info{T}\n\n    if !alive\n"),
    dict(id="S13PKLOCK6-L2 discard_thread keeps the handles' mutex after an error (KILL the discard_thread row)", file=F, targets=DISCARD,
         old="# see free_thread_info()\n                finally\n                    unlock(handle_mutex)\n                end\n",
         new="# see free_thread_info()\n                    unlock(handle_mutex)\n                finally\n                end\n"),
    dict(id="S13PKLOCK6-L3 freePrologThread! keeps L_THREAD after an error (KILL the freePrologThread! row)", file=F, targets=FREE,
         old="        detached = info.detached                        # see thread_detach/1 (SYNC: 10.1.21)\n    finally\n        after_fork || PL_UNLOCK(gd, L_THREAD)\n    end\n",
         new="        detached = info.detached                        # see thread_detach/1 (SYNC: 10.1.21)\n        after_fork || PL_UNLOCK(gd, L_THREAD)\n    finally\n    end\n"),
    dict(id="S13PKLOCK6-L4 thread_join/2 keeps L_THREAD after an error (KILL the thread_join/2 row)", file=F, targets=JOIN,
         old="    finally\n        PL_UNLOCK(gd, L_THREAD)\n    end\n    info = info::PL_thread_info{T}\n\n    if refused\n",
         new="    catch\n        rethrow()\n    end\n    PL_UNLOCK(gd, L_THREAD)\n    info = info::PL_thread_info{T}\n\n    if refused\n"),
]
