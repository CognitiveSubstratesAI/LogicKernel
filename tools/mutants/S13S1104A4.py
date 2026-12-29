# ORIGINAL: the mutant list of S13S1104A4 (the fixes of swipl-devel 11.0.4: threads, the rest) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13S1104A4.py
R = "test/core_lang/test_s13s1104a4_swipl.jl"
TL = "test/db/test_thread_local_off_swipl.jl"
SM = "test/core_lang/test_sync1110_small.jl"
PF = "test/core_lang/test_s13prof1_swipl.jl"
DS = "test/core_lang/test_dispatch_signal_swipl.jl"
LC = "test/core_lang/test_sync10121_localcgc.jl"
LA = "test/core_lang/test_sync10121_localatom.jl"
T1 = "test/core_lang/test_thr_t1_class_a_swipl.jl"
UD = "test/db/test_s13up_db.jl"                 # upstream's tests/db/test_db.pl
KY = "test/core_lang/test_s13keys_swipl.jl"     # table undef, row t_signal
UT = "test/thread/test_s13thrup_thread1.jl"     # upstream's tests/thread/test_threads.pl
TARGETS = [R, TL, SM, PF, DS, LC, LA, T1, UD, UT, KY]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13S1104A4-1 setThreadLocalDefinition: a called predicate is not in use (48e33cb0f)", "src/pl-proc.jl",
      "            def.codes !== def.code_data.virgin              # see (*)\n", "            false                                           # see (*)\n", [R, TL, UD]),
    m("S13S1104A4-2 setThreadLocalDefinition: erased clauses are not in use (48e33cb0f)", "src/pl-proc.jl",
      "        elseif def.impl_clauses.first_clause !== nothing || # see (**)\n", "        elseif false || # see (**)\n", [R, TL, UD]),
    m("S13S1104A4-3 setThreadLocalDefinition: erased clauses count as clauses, the older error (48e33cb0f)", "src/pl-proc.jl",
      "            def.impl_clauses.number_of_clauses > 0\n            # ERR_MODIFY_STATIC_PREDICATE, below\n",
      "            true\n            # ERR_MODIFY_STATIC_PREDICATE, below\n", [R, TL, UD]),
    m("S13S1104A4-4 assertDefinition_: a clause goes to the list of a predicate that became thread-local (48e33cb0f)", "src/pl-proc.jl",
      "    if ld !== nothing && (def.flags & P_THREAD_LOCAL) != 0                  # See (********)\n",
      "    if false                                                                # See (********)\n", [UD]),
    m("S13S1104A4-5 PL_error: thread_local_procedure is static_procedure (48e33cb0f)", "src/pl-error.jl",
      "        mk_sym(T, :thread_local_procedure)\n    end\n", "        mk_sym(T, :static_procedure)\n    end\n", [UD]),
    m("S13S1104A4-6 unalias_self: another thread's alias goes too (29054255c)", "src/pl-thread.jl",
      "    if info !== ld.thread_info || info.pl_tid == 1      # not `main`\n", "    if info.pl_tid == 1                                 # not `main`\n", [R, UT]),
    m("S13S1104A4-7 unalias_self: main gives up its alias (29054255c)", "src/pl-thread.jl",
      "    if info !== ld.thread_info || info.pl_tid == 1      # not `main`\n", "    if info !== ld.thread_info                          # not `main`\n", [R, UT]),
    m("S13S1104A4-8 unalias_self: the alias stays (29054255c)", "src/pl-thread.jl",
      "                th === nothing || unalias_thread!(gd, th)\n", "                nothing\n", [UT]),
    m("S13S1104A4-9 freeProfileData: procedure GC stays disabled (79a3eb92a)", "src/pl-prof.jl",
      "        enableProcedureGC(_query_gd(ld))\n", "        nothing\n", [R, SM]),
    m("S13S1104A4-10 activateProfiler: a refused start keeps procedure GC disabled (79a3eb92a)", "src/pl-prof.jl",
      "            p.gc_disabled = false\n            enableProcedureGC(gd)\n", "            nothing\n", [SM]),
    m("S13S1104A4-11 activateProfiler: every start of one thread is counted (79a3eb92a)", "src/pl-prof.jl",
      "    if active != PROF_INACTIVE && !p.gc_disabled\n", "    if active != PROF_INACTIVE\n", [SM]),
    m("S13S1104A4-12 freePrologThread: the profile data of a thread stays (79a3eb92a)", "src/pl-thread.jl",
      "    freeProfileData(ld)                                 # WITH_LD", "    nothing                                             # WITH_LD", [R, PF]),
    m("S13S1104A4-13 register_stream: a closed stream gets a context (964abee0d)", "src/os/pl-file.jl",
      "            closed = stream_is_closed(s)\n            if !closed\n                ctx", "            closed = false\n            if !closed\n                ctx", [R, UT]),
    m("S13S1104A4-14 stream_is_closed: the time between freeStream and the magic is open (964abee0d)", "src/os/pl-file.jl",
      " = s.magic != SIO_MAGIC || s.erased || s.context_closed\n", " = s.magic != SIO_MAGIC || s.erased\n", [R, UT]),
    m("S13S1104A4-15 current_io: the closed stream is the culprit, not the alias (964abee0d)", "src/os/pl-file.jl",
      "        register_stream(ld, cur) || return symbol_no_stream(ld, mk_sym(T, name))\n", "        register_stream(ld, cur) || return closed_stream_error(ld, cur)\n", [R, UT]),
    m("S13S1104A4-16 set_stream: a closed stream gets an alias (964abee0d)", "src/os/pl-file.jl",
      "            closed = stream_is_closed(s)            # SYNC", "            closed = false                          # SYNC", [R]),
    m("S13S1104A4-17 closed_stream_error: the closed stream stays in the table (964abee0d)", "src/os/pl-file.jl",
      "            gd.stream_table[s.context] = nothing\n            gd.stream_erased[s.context] = s\n", "", [R, UT]),
    m("S13S1104A4-18 dispatch_signal: a GC signal waits in a critical section (208da714f)", "src/pl-setup.jl",
      "            (ld.critical != 0 && !is_gc_signal(sig)) ||", "            (ld.critical != 0) ||", [R, DS, LC, LA]),
    m("S13S1104A4-19 is_gc_signal: the clause GC is none (208da714f)", "src/pl-setup.jl",
      "    sig == SIG_GC || sig == SIG_CLAUSE_GC || ", "    sig == SIG_GC || ", [R, LC]),
    m("S13S1104A4-20 handleSignals: the atom GC waits in a critical section (208da714f)", "src/pl-setup.jl",
      "SIG_TUNE_GC, SIG_TRACE_GC, SIG_ATOM_GC)\n            mask", "SIG_TUNE_GC, SIG_TRACE_GC)\n            mask", [LA]),
    m("S13S1104A4-21 handleSignals: ALERT_SIGNAL stays in a critical section (208da714f)", "src/pl-setup.jl",
      "            alertSignal(ld, false)                  # ALERT", "            nothing                                 # ALERT", [T1, KY]),
    m("S13S1104A4-22 endCritical: ALERT_SIGNAL is not set again (208da714f)", "src/pl-setup.jl",
      "        is_signalled(ld) && alertSignal(ld, true)   # see handleSignals()\n", "", [R, T1]),
    m("S13S1104A4-23 alertSignal: clearing sets (208da714f)", "src/pl-wam.jl",
      "        new = on ? alerted | ALERT_SIGNAL : alerted & ~ALERT_SIGNAL\n", "        new = alerted | ALERT_SIGNAL\n", [T1, KY]),
]
