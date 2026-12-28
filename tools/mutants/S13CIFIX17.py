# ORIGINAL: S13CIFIX17 — no swipl-devel counterpart.
# tools/mutants/S13CIFIX17.py — the mutation list of the waits that no longer need Julia's event loop to end.
TARGETS = [
    "test/library/test_s13stuck_wb.jl",
    "test/library/test_s13plt_json.jl",
    "test/library/test_s13plt_http.jl",
    "test/library/test_s13plpk_pengines_upstream.jl",

    "test/core_lang/test_tabling_tbl_sdg_upstream_swipl.jl",
    "test/core_lang/test_s13rows12_wb.jl",
]
WB = ["test/library/test_s13stuck_wb.jl"]
MUTANTS = [
    dict(id="S13CIFIX17-1 a message wait ends with the event loop (KILL: cv_timedwait's row; json_http's second request)",
         file="src/pl-thread.jl", targets=TARGETS,
         old="            _timer_stop(timer)\n", new="            close(timer)\n"),
    dict(id="S13CIFIX17-2 the alarm scheduler's sleep is not ended by a signal (KILL: _alarm_timedwait's row)",
         file="packages/clib/time.jl", targets=WB,
         old="        while !w.signalled && rc == 0 ", new="        while rc == 0 "),
    dict(id="S13CIFIX17-3 a mutex wait ends with the event loop (KILL: sys_mutex_timedlock's row)",
         file="src/pl-mutex.jl", targets=WB,
         old="                _timer_stop(timer)\n", new="                close(timer)\n"),
    dict(id="S13CIFIX17-4 the timer is not stopped (KILL: !isopen, fired == 0)",
         file="src/pl-thread.jl", targets=WB,
         old="        if t.handle != C_NULL && t.isopen\n", new="        if t.handle == C_NULL && t.isopen\n"),
    dict(id="S13CIFIX17-5 pl-tabling.c's PL_recorded checks its reference (KILL: sdg03 ends the process)",
         file="src/pl-tabling.jl", targets=["test/core_lang/test_s13rows12_wb.jl"],
         old="    return copyRecordToGlobal(ld, t, r, ALLOW_GC)\n", new="    return PL_recorded(ld, r, t)\n"),
]
