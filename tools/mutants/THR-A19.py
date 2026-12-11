# ORIGINAL: THR-A19's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-A19.py — the mutation battery of THR-A19 (src/pl-thread.jl, section "THR-A19": cgc_stats, signalGCThread,
# isSignalledGCThread, _acquire_ldata, cgc_thread_stats, get_cpuset, set_affinity; src/os/pl-os.jl: CpuCount), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as THR-A18.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_thr_a19_swipl.jl (each id names its testset).
# Verdicts: written by the battery, not yet run.
# Every `old` is counted exactly once in its file by `python3 -I ~/backups/lk-reports/mutchk.py` (no Julia run): RE-FIT any that
# `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the A19 test only: the code of this piece has no other user (no existing test calls the new functions).
# NOT LISTED (with its reason):
#   * the `n - 1 == 100` test of `get_cpuset` (the cyclic-list check at the 101st element): every variant is either equivalent for the
#     lists of the test or makes the walk of a cyclic list never end (a TIMEOUT, not a verdict; mutate_drive.py: TIMEOUT blocks a commit).
#   * `Cint(83)` for `Cint(84)` in CpuCount (_SC_NPROCESSORS_CONF, the configured count): the same number as the online count on a host
#     with every CPU online, so no test can tell them apart.
#   * `tail = PL_copy_term_ref(ld, affinity)` -> `affinity`: the walk would overwrite the caller's reference, which no test reads after.
TARGETS = [
    "test/core_lang/test_thr_a19_swipl.jl",
]
TH = "src/pl-thread.jl"
OS = "src/os/pl-os.jl"
MUTANTS = [
    # ---- CpuCount and cgc_stats (r01) ----
    dict(id="A19-M1 CpuCount asks for _SC_NPROCESSORS_ONLN 85 (KILL r01)", file=OS, targets=TARGETS,
         old="Cint(84)))     # (int)sysconf", new="Cint(85)))     # (int)sysconf"),
    dict(id="A19-M2 CpuCount is one too many (KILL r01)", file=OS, targets=TARGETS,
         old="return Int(ccall((:sysconf, LIBC), Clong, (Cint,), Cint(84)))", new="return Int(ccall((:sysconf, LIBC), Clong, (Cint,), Cint(84))) + 1"),
    dict(id="A19-M3 cgc_stats() starts with one thread (KILL r01)", file=TH, targets=TARGETS,
         old="cgc_stats() = cgc_stats(0, 0, 0, 0)", new="cgc_stats() = cgc_stats(1, 0, 0, 0)"),
    dict(id="A19-M4 cgc_stats() starts with erased_skipped 1 (KILL r01)", file=TH, targets=TARGETS,
         old="cgc_stats() = cgc_stats(0, 0, 0, 0)", new="cgc_stats() = cgc_stats(0, 0, 0, 1)"),
    # ---- signalGCThread (r02) ----
    dict(id="A19-M5 signalGCThread: flag OR not-boot (KILL r02)", file=TH, targets=TARGETS,
         old="if truePrologFlag(ld, PLFLAG_GCTHREAD) && !gd.bootsession", new="if truePrologFlag(ld, PLFLAG_GCTHREAD) || !gd.bootsession"),
    dict(id="A19-M6 signalGCThread: flag negated (KILL r02)", file=TH, targets=TARGETS,
         old="if truePrologFlag(ld, PLFLAG_GCTHREAD) && !gd.bootsession", new="if !truePrologFlag(ld, PLFLAG_GCTHREAD) && !gd.bootsession"),
    dict(id="A19-M7 signalGCThread: boot session does not stop it (KILL r02)", file=TH, targets=TARGETS,
         old="if truePrologFlag(ld, PLFLAG_GCTHREAD) && !gd.bootsession", new="if truePrologFlag(ld, PLFLAG_GCTHREAD) && gd.bootsession"),
    dict(id="A19-M8 signalGCThread: tid >= 0 (KILL r02)", file=TH, targets=TARGETS,
         old="if tid > 0 && signalGCThreadCond(gd, tid, sig)", new="if tid >= 0 && signalGCThreadCond(gd, tid, sig)"),
    dict(id="A19-M9 signalGCThread: tid > 0 OR cond (KILL r02)", file=TH, targets=TARGETS,
         old="if tid > 0 && signalGCThreadCond(gd, tid, sig)", new="if tid > 0 || signalGCThreadCond(gd, tid, sig)"),
    dict(id="A19-M10 signalGCThread: the cond is not asked (KILL r02)", file=TH, targets=TARGETS,
         old="if tid > 0 && signalGCThreadCond(gd, tid, sig)", new="if tid > 0"),
    dict(id="A19-M11 signalGCThread: the fall-through only answers true (KILL r02)", file=TH, targets=TARGETS,
         old="return raiseGcSignal!(ld, sig)                  # raiseSignal(LD, sig)", new="return true"),
    dict(id="A19-M12 signalGCThread: the thread id is gc_id, GCthread not called (KILL r02)", file=TH, targets=TARGETS,
         old="tid = GCthread(gd)                          # (tid = GCthread()) > 0", new="tid = gd.thread.gc_id"),
    dict(id="A19-M13 signalGCThread: the success branch raises too (KILL r02)", file=TH, targets=TARGETS,
         old="            return true\n        end\n    end\n    return raiseGcSignal!(ld, sig)",
         new="            raiseGcSignal!(ld, sig)\n            return true\n        end\n    end\n    return raiseGcSignal!(ld, sig)"),
    # ---- isSignalledGCThread (r03) ----
    dict(id="A19-M14 isSignalledGCThread: running test negated (KILL r03)", file=TH, targets=TARGETS,
         old="if gc_running(gd) != 0\n        return (gd.thread.gc_requests", new="if gc_running(gd) == 0\n        return (gd.thread.gc_requests"),
    dict(id="A19-M15 isSignalledGCThread: running test > 2 (KILL r03)", file=TH, targets=TARGETS,
         old="if gc_running(gd) != 0\n        return (gd.thread.gc_requests", new="if gc_running(gd) > 2\n        return (gd.thread.gc_requests"),
    dict(id="A19-M16 isSignalledGCThread: request word compared == 0 (KILL r03)", file=TH, targets=TARGETS,
         old="return (gd.thread.gc_requests & gc_sig_request(sig)) != 0", new="return (gd.thread.gc_requests & gc_sig_request(sig)) == 0"),
    dict(id="A19-M17 isSignalledGCThread: request word OR the bit (KILL r03)", file=TH, targets=TARGETS,
         old="return (gd.thread.gc_requests & gc_sig_request(sig)) != 0", new="return (gd.thread.gc_requests | gc_sig_request(sig)) != 0"),
    dict(id="A19-M18 isSignalledGCThread: no thread, always false (KILL r03)", file=TH, targets=TARGETS,
         old="return pendingGcSignal(ld, sig)                 # PL_pending(sig) == true", new="return false"),
    dict(id="A19-M19 isSignalledGCThread: no thread, pending negated (KILL r03)", file=TH, targets=TARGETS,
         old="return pendingGcSignal(ld, sig)                 # PL_pending(sig) == true", new="return !pendingGcSignal(ld, sig)"),
    # ---- _acquire_ldata (r04) ----
    dict(id="A19-M20 _acquire_ldata: the own record has no local data (KILL r04)", file=TH, targets=TARGETS,
         old="tld === nothing || return tld::PL_local_data{T}\n    return ld.thread_info === info ? ld : nothing", new="tld === nothing || return tld::PL_local_data{T}\n    return nothing"),
    dict(id="A19-M21 _acquire_ldata: every record without data is the caller's (KILL r04)", file=TH, targets=TARGETS,
         old="tld === nothing || return tld::PL_local_data{T}\n    return ld.thread_info === info ? ld : nothing", new="tld === nothing || return tld::PL_local_data{T}\n    return ld"),
    dict(id="A19-M22 _acquire_ldata: the record's own data is never used (KILL r04)", file=TH, targets=TARGETS,
         old="tld === nothing || return tld::PL_local_data{T}", new="true || return tld::PL_local_data{T}"),
    dict(id="A19-M23 _acquire_ldata: a nothing record data is returned as is (KILL r04)", file=TH, targets=TARGETS,
         old="tld === nothing || return tld::PL_local_data{T}", new="false || return tld::PL_local_data{T}"),
    # ---- cgc_thread_stats (r04) ----
    dict(id="A19-M24 cgc_thread_stats: the main thread is skipped (KILL r04)", file=TH, targets=TARGETS,
         old="for i in 1:ts.highest_id\n        info = ts.infos[i]\n        if info !== nothing\n            tld = _acquire_ldata", new="for i in 2:ts.highest_id\n        info = ts.infos[i]\n        if info !== nothing\n            tld = _acquire_ldata"),
    dict(id="A19-M25 cgc_thread_stats: a freed slot is not skipped (KILL r04)", file=TH, targets=TARGETS,
         old="        if info !== nothing\n            tld = _acquire_ldata(ld, info)", new="        if true\n            tld = _acquire_ldata(ld, info)"),
    dict(id="A19-M26 cgc_thread_stats: a thread without local data is not skipped (KILL r04)", file=TH, targets=TARGETS,
         old="            if tld !== nothing\n                size", new="            if true\n                size"),
    dict(id="A19-M27 cgc_thread_stats: an empty stack counts (KILL r04)", file=TH, targets=TARGETS,
         old="if size > 0                         # if ( ltop > lbase )", new="if size >= 0                        # if ( ltop > lbase )"),
    dict(id="A19-M28 cgc_thread_stats: the size is replaced, not added (KILL r04)", file=TH, targets=TARGETS,
         old="stats.local_size += size", new="stats.local_size = size"),
    dict(id="A19-M29 cgc_thread_stats: the thread count is replaced, not added (KILL r04)", file=TH, targets=TARGETS,
         old="stats.threads += 1", new="stats.threads = 1"),
    dict(id="A19-M30 cgc_thread_stats: the global stack is measured (KILL r04)", file=TH, targets=TARGETS,
         old="size = _used_stack(tld, :local)", new="size = _used_stack(tld, :global)"),
    dict(id="A19-M31 cgc_thread_stats: clause GC never stops it (KILL r04)", file=TH, targets=TARGETS,
         old="if gd.clauses_cgc_active                    # if", new="if false                    # if"),
    dict(id="A19-M32 cgc_thread_stats: clause GC test negated (KILL r04)", file=TH, targets=TARGETS,
         old="if gd.clauses_cgc_active                    # if", new="if !gd.clauses_cgc_active                    # if"),
    dict(id="A19-M33 cgc_thread_stats: clause GC stops only after the first thread (KILL r04)", file=TH, targets=TARGETS,
         old="if gd.clauses_cgc_active                    # if", new="if gd.clauses_cgc_active && i > 1                    # if"),
    dict(id="A19-M34 cgc_thread_stats: the answer is false (KILL r04)", file=TH, targets=TARGETS,
         old="            return false\n        end\n    end\n    return true\nend\n\n# PORT: pl-thread.c get_cpuset",
         new="            return false\n        end\n    end\n    return false\nend\n\n# PORT: pl-thread.c get_cpuset"),
    # ---- get_cpuset (r05) ----
    dict(id="A19-M35 get_cpuset: CPU 0 is negative (KILL r05)", file=TH, targets=TARGETS,
         old="        if i < 0\n", new="        if i <= 0\n"),
    dict(id="A19-M36 get_cpuset: the count itself is a CPU (KILL r05)", file=TH, targets=TARGETS,
         old="if i >= cpu_count\n", new="if i > cpu_count\n"),
    dict(id="A19-M37 get_cpuset: the last CPU does not exist (KILL r05)", file=TH, targets=TARGETS,
         old="if i >= cpu_count\n", new="if i >= cpu_count - 1\n"),
    dict(id="A19-M38 get_cpuset: the count is one too many (KILL r05)", file=TH, targets=TARGETS,
         old="cpu_count = CpuCount()\n    tail", new="cpu_count = CpuCount() + 1\n    tail"),
    dict(id="A19-M39 get_cpuset: the set holds i + 1 (KILL r05)", file=TH, targets=TARGETS,
         old="push!(set, i)                               # CPU_SET(i, set)", new="push!(set, i + 1)                           # CPU_SET(i, set)"),
    dict(id="A19-M40 get_cpuset: a non-integer element goes on (KILL r05)", file=TH, targets=TARGETS,
         old="i === nothing && return nothing", new="i === nothing && return set"),
    dict(id="A19-M41 get_cpuset: the cyclic test is positive (KILL r05)", file=TH, targets=TARGETS,
         old="&& !is_acyclic_cells(ld, -(tail + 1))", new="&& is_acyclic_cells(ld, -(tail + 1))"),
    dict(id="A19-M42 get_cpuset: a cyclic list is a domain error (KILL r05)", file=TH, targets=TARGETS,
         old='PL_type_error(ld, "list", tail)\n            return nothing', new='PL_domain_error(ld, "list", tail)\n            return nothing'),
    dict(id="A19-M43 get_cpuset: the end of the list is not checked (KILL r05)", file=TH, targets=TARGETS,
         old="PL_get_nil_ex(ld, tail) || return nothing", new="PL_get_nil_ex(ld, tail)"),
    dict(id="A19-M44 get_cpuset: one element counts as empty (KILL r05)", file=TH, targets=TARGETS,
         old="    if n == 0\n        PL_domain_error", new="    if n == 1\n        PL_domain_error"),
    dict(id="A19-M45 get_cpuset: the elements are not counted (KILL r05)", file=TH, targets=TARGETS,
         old="        n += 1\n        if n - 1 == 100", new="        n += 0\n        if n - 1 == 100"),
    dict(id="A19-M46 get_cpuset: the empty-list domain is misspelled (KILL r05)", file=TH, targets=TARGETS,
         old='PL_domain_error(ld, "cpu_affinity", affinity)', new='PL_domain_error(ld, "cpu_affinities", affinity)'),
    dict(id="A19-M47 get_cpuset: the empty-list culprit is the head (KILL r05)", file=TH, targets=TARGETS,
         old='PL_domain_error(ld, "cpu_affinity", affinity)', new='PL_domain_error(ld, "cpu_affinity", head)'),
    dict(id="A19-M48 get_cpuset: the negative-CPU domain is misspelled (KILL r05)", file=TH, targets=TARGETS,
         old='PL_domain_error(ld, "not_less_than_zero", head)', new='PL_domain_error(ld, "not_less_than_one", head)'),
    dict(id="A19-M49 get_cpuset: the negative-CPU culprit is the list (KILL r05)", file=TH, targets=TARGETS,
         old='PL_domain_error(ld, "not_less_than_zero", head)', new='PL_domain_error(ld, "not_less_than_zero", affinity)'),
    dict(id="A19-M50 get_cpuset: the missing CPU is named :cpus (KILL r05)", file=TH, targets=TARGETS,
         old="PL_error(ld, ERR_EXISTENCE, mk_sym(T, :cpu), head)", new="PL_error(ld, ERR_EXISTENCE, mk_sym(T, :cpus), head)"),
    dict(id="A19-M51 get_cpuset: the missing CPU's culprit is the list (KILL r05)", file=TH, targets=TARGETS,
         old="PL_error(ld, ERR_EXISTENCE, mk_sym(T, :cpu), head)", new="PL_error(ld, ERR_EXISTENCE, mk_sym(T, :cpu), affinity)"),
    # ---- set_affinity (r06) ----
    dict(id="A19-M52 set_affinity: a failure answers 0 (KILL r06)", file=TH, targets=TARGETS,
         old="get_cpuset(ld, affinity) === nothing && return EINVAL", new="get_cpuset(ld, affinity) === nothing && return 0"),
    dict(id="A19-M53 set_affinity: the failure test is negated (KILL r06)", file=TH, targets=TARGETS,
         old="get_cpuset(ld, affinity) === nothing && return EINVAL", new="get_cpuset(ld, affinity) !== nothing && return EINVAL"),
    dict(id="A19-M54 set_affinity: success answers EINVAL (KILL r06)", file=TH, targets=TARGETS,
         old="get_cpuset(ld, affinity) === nothing && return EINVAL\n    return 0", new="get_cpuset(ld, affinity) === nothing && return EINVAL\n    return EINVAL"),
]
