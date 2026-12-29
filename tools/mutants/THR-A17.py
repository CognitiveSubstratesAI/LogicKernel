# ORIGINAL: THR-A17's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-A17.py — the mutation battery of THR-A17 (src/pl-thread.jl: _access_word, free_local_data, clean_ld_free_list!,
# maybe_free_local_data!, pl_kvs_in_use, pl_atom_table_in_use, pl_atom_bucket_in_use, pl_atom_buckets_in_use, predicates_in_use,
# pl_functor_table_in_use; src/pl-incl.jl: the access_* members the 13-argument constructor of PL_thread_info fills), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as THR-A15.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_thr_a17_swipl.jl (each id names its testset).
# Verdicts: written by the battery, not yet run.
# Every `old` was counted exactly once in its file at wip/thra3 before this file was written (python3 -I str.count, no Julia
# run): RE-FIT any that `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the A17 test, plus the thread tests that run the code the mutants touch: alloc_thread and the
# PL_thread_info constructor (test_thr_t2, t3), the thread table and the queues (t4, t7), the thread status code (a3) and the
# thread local data scans (a7).
# NOT LISTED (with its reason):
#   * `free_local_data` has one statement (`return nothing`): nothing to mutate.
#   * the `access_predicate` default of the constructor (`nothing`): a mutant needs a Definition in src/pl-incl.jl's constructor,
#     which has no database at hand; `predicates_in_use` on a fresh record is covered by r07 (empty answer).
#   * `_query_gd(ld).thread` of pl_functor_table_in_use: the only database an engine has.
TARGETS = [
    "test/core_lang/test_thr_a17_swipl.jl",
    "test/core_lang/test_thr_t2_class_a_swipl.jl",
    "test/core_lang/test_thr_t3_class_a_swipl.jl",
    "test/core_lang/test_thr_t4_class_a_swipl.jl",
    "test/core_lang/test_thr_t7_class_a_swipl.jl",
    "test/core_lang/test_thr_a3_class_a_swipl.jl",
    "test/core_lang/test_thr_a7_class_a_swipl.jl",
]
TH = "src/pl-thread.jl"
IN = "src/pl-incl.jl"
CT = "nothing, nothing, UInt64(0), UInt64(0), nothing, UInt64(0), false, nothing, 0,\n        nothing, 0.0, 0, UInt32(0), nothing\n    )"
MUTANTS = [
    # ---- the access block and the free list start empty (r01) ----
    dict(id="A17-M1 the constructor starts with a KVS in access_kvs (KILL r01)", file=IN, targets=TARGETS,
         old=CT, new="nothing, KVS(0, false, false, 0, nothing, nothing, AtomicMemory{UInt64}(undef, 0)), UInt64(0), UInt64(0), nothing, UInt64(0), false, nothing, 0,\n        nothing, 0.0, 0, UInt32(0), nothing\n    )"),
    dict(id="A17-M2 the constructor starts with access_atom_table 1 (KILL r01)", file=IN, targets=TARGETS,
         old=CT, new="nothing, nothing, UInt64(1), UInt64(0), nothing, UInt64(0), false, nothing, 0,\n        nothing, 0.0, 0, UInt32(0), nothing\n    )"),
    dict(id="A17-M3 the constructor starts with access_atom_bucket 1 (KILL r01)", file=IN, targets=TARGETS,
         old=CT, new="nothing, nothing, UInt64(0), UInt64(1), nothing, UInt64(0), false, nothing, 0,\n        nothing, 0.0, 0, UInt32(0), nothing\n    )"),
    dict(id="A17-M4 the constructor starts with access_functor_table 1 (KILL r01)", file=IN, targets=TARGETS,
         old=CT, new="nothing, nothing, UInt64(0), UInt64(0), nothing, UInt64(1), false, nothing, 0,\n        nothing, 0.0, 0, UInt32(0), nothing\n    )"),
    dict(id="A17-M5 every object has the identity word 0 (KILL r01)", file=TH, targets=TARGETS,
         old="_access_word(x)::UInt64 = UInt64(objectid(x))", new="_access_word(x)::UInt64 = UInt64(0)"),
    dict(id="A17-M6 every object has the identity word 1 (KILL r01: two tables differ)", file=TH, targets=TARGETS,
         old="_access_word(x)::UInt64 = UInt64(objectid(x))", new="_access_word(x)::UInt64 = UInt64(1)"),
    # ---- clean_ld_free_list! (r02) ----
    dict(id="A17-M7 the clean walk removes the entries still owned (KILL r02)", file=TH, targets=TARGETS,
         old="        if !ldata_in_use(gd, ld)\n            deleteat!(list, i)", new="        if ldata_in_use(gd, ld)\n            deleteat!(list, i)"),
    dict(id="A17-M8 the clean walk does not remove an entry (KILL r02)", file=TH, targets=TARGETS,
         old="            deleteat!(list, i)                  # *prev = ld->next_free", new="            i += 1"),
    dict(id="A17-M9 the clean walk skips the entry after a kept one (KILL r02)", file=TH, targets=TARGETS,
         old="            i += 1                              # prev = &ld->next_free", new="            i += 2"),
    dict(id="A17-M10 the clean walk leaves the last entry (KILL r02)", file=TH, targets=TARGETS,
         old="    while i <= length(list)", new="    while i < length(list)"),
    dict(id="A17-M11 the clean walk steps over the entry after a removed one (KILL r02: two in a row)", file=TH, targets=TARGETS,
         old="            deleteat!(list, i)                  # *prev = ld->next_free", new="            deleteat!(list, i)\n            i += 1"),
    # ---- maybe_free_local_data! (r03) ----
    dict(id="A17-M12 data still in use is freed at once and data no thread uses is listed (KILL r03)", file=TH, targets=TARGETS,
         old="    if !ldata_in_use(gd, ld)\n        free_local_data(ld)\n    else\n        PL_LOCK(gd, L_THREAD)",
         new="    if ldata_in_use(gd, ld)\n        free_local_data(ld)\n    else\n        PL_LOCK(gd, L_THREAD)"),
    dict(id="A17-M13 the list is not taken under L_THREAD (KILL r03)", file=TH, targets=TARGETS,
         old="        PL_LOCK(gd, L_THREAD)\n        try\n            clean_ld_free_list!(gd)", new="        try\n            clean_ld_free_list!(gd)"),
    dict(id="A17-M14 the list is not cleaned before the push (KILL r03)", file=TH, targets=TARGETS,
         old="            clean_ld_free_list!(gd)\n            pushfirst!(gd.thread.ld_free_list, ld)", new="            pushfirst!(gd.thread.ld_free_list, ld)"),
    dict(id="A17-M15 the data goes to the end of the list (KILL r03)", file=TH, targets=TARGETS,
         old="pushfirst!(gd.thread.ld_free_list, ld)", new="push!(gd.thread.ld_free_list, ld)"),
    dict(id="A17-M16 L_THREAD stays held (KILL r03)", file=TH, targets=TARGETS,
         old="        finally\n            PL_UNLOCK(gd, L_THREAD)\n        end\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c pl_kvs_in_use",
         new="        finally\n        end\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c pl_kvs_in_use"),
    dict(id="A17-M17 data in use is not put on the list (KILL r03)", file=TH, targets=TARGETS,
         old="        pushfirst!(gd.thread.ld_free_list, ld)  # ld->next_free = ld_free_list", new="        nothing"),
    # ---- pl_kvs_in_use (r04) ----
    dict(id="A17-M18 a map is in use when no thread reads it (KILL r04)", file=TH, targets=TARGETS,
         old="info.access_kvs === kvs", new="info.access_kvs !== kvs"),
    dict(id="A17-M19 the KVS scan passes over the main thread (KILL r04)", file=TH, targets=TARGETS,
         old="    for i in 1:highest_thread_id(ts)\n        info = ts.infos[i]\n        if info !== nothing && info.access_kvs === kvs",
         new="    for i in 2:highest_thread_id(ts)\n        info = ts.infos[i]\n        if info !== nothing && info.access_kvs === kvs"),
    dict(id="A17-M20 the KVS scan passes over the highest thread (KILL r04)", file=TH, targets=TARGETS,
         old="    for i in 1:highest_thread_id(ts)\n        info = ts.infos[i]\n        if info !== nothing && info.access_kvs === kvs",
         new="    for i in 1:(highest_thread_id(ts) - 1)\n        info = ts.infos[i]\n        if info !== nothing && info.access_kvs === kvs"),
    dict(id="A17-M21 a map is never in use (KILL r04)", file=TH, targets=TARGETS,
         old="info.access_kvs === kvs\n            return true", new="info.access_kvs === kvs\n            return false"),
    # ---- pl_atom_table_in_use, pl_atom_bucket_in_use (r05) ----
    dict(id="A17-M22 an atom table is in use when a thread reads another (KILL r05)", file=TH, targets=TARGETS,
         old="(@atomic info.access_atom_table) == w", new="(@atomic info.access_atom_table) != w"),
    dict(id="A17-M23 the atom-table scan passes over the main thread (KILL r05)", file=TH, targets=TARGETS,
         old="    w = _access_word(tbl)\n    for i in 1:highest_thread_id(ts)", new="    w = _access_word(tbl)\n    for i in 2:highest_thread_id(ts)"),
    dict(id="A17-M24 the atom-table scan passes over the highest thread (KILL r05)", file=TH, targets=TARGETS,
         old="    w = _access_word(tbl)\n    for i in 1:highest_thread_id(ts)", new="    w = _access_word(tbl)\n    for i in 1:(highest_thread_id(ts) - 1)"),
    dict(id="A17-M25 the atom-table scan reads the bucket member (KILL r05)", file=TH, targets=TARGETS,
         old="(@atomic info.access_atom_table) == w", new="(@atomic info.access_atom_bucket) == w"),
    dict(id="A17-M26 an atom bucket is in use when a thread reads another (KILL r05)", file=TH, targets=TARGETS,
         old="(@atomic info.access_atom_bucket) == bucket", new="(@atomic info.access_atom_bucket) != bucket"),
    dict(id="A17-M27 the bucket scan passes over the main thread (KILL r05)", file=TH, targets=TARGETS,
         old="    for i in 1:highest_thread_id(ts)\n        info = ts.infos[i]\n        if info !== nothing && (@atomic info.access_atom_bucket) == bucket",
         new="    for i in 2:highest_thread_id(ts)\n        info = ts.infos[i]\n        if info !== nothing && (@atomic info.access_atom_bucket) == bucket"),
    dict(id="A17-M28 a bucket is never in use (KILL r05)", file=TH, targets=TARGETS,
         old="(@atomic info.access_atom_bucket) == bucket\n            return true", new="(@atomic info.access_atom_bucket) == bucket\n            return false"),
    # ---- pl_atom_buckets_in_use (r06) ----
    dict(id="A17-M29 the bucket list holds the threads without a bucket (KILL r06)", file=TH, targets=TARGETS,
         old="bucket != 0 && push!", new="bucket == 0 && push!"),
    dict(id="A17-M30 the bucket list is in reverse thread order (KILL r06)", file=TH, targets=TARGETS,
         old="push!(buckets, bucket)", new="pushfirst!(buckets, bucket)"),
    dict(id="A17-M31 the bucket list passes over the main thread (KILL r06)", file=TH, targets=TARGETS,
         old="    buckets = UInt64[]\n    for i in 1:highest_thread_id(ts)", new="    buckets = UInt64[]\n    for i in 2:highest_thread_id(ts)"),
    dict(id="A17-M32 the bucket list passes over the highest thread (KILL r06)", file=TH, targets=TARGETS,
         old="    buckets = UInt64[]\n    for i in 1:highest_thread_id(ts)", new="    buckets = UInt64[]\n    for i in 1:(highest_thread_id(ts) - 1)"),
    dict(id="A17-M33 the bucket list stops at 32 entries (KILL r06: 40 threads)", file=TH, targets=TARGETS,
         old="bucket != 0 && push!(buckets, bucket)", new="bucket != 0 && length(buckets) < 32 && push!(buckets, bucket)"),
    # ---- predicates_in_use (r07) ----
    dict(id="A17-M34 predicates are answered only while the data is cleaned (KILL r07)", file=TH, targets=TARGETS,
         old="gd.halt_cleaning == CLN_DATA && return nothing", new="gd.halt_cleaning != CLN_DATA && return nothing"),
    dict(id="A17-M35 predicates are answered while the data is cleaned (KILL r07)", file=TH, targets=TARGETS,
         old="gd.halt_cleaning == CLN_DATA && return nothing", new="false && return nothing"),
    dict(id="A17-M36 the predicates are listed for the threads that have none (KILL r07)", file=TH, targets=TARGETS,
         old="            if def !== nothing\n                push!(preds, def)", new="            if def === nothing\n                push!(preds, def)"),
    dict(id="A17-M37 the predicates are in reverse thread order (KILL r07)", file=TH, targets=TARGETS,
         old="push!(preds, def)", new="pushfirst!(preds, def)"),
    dict(id="A17-M38 the predicate scan passes over the main thread (KILL r07)", file=TH, targets=TARGETS,
         old="    preds = Definition{T}[]\n    Threads.atomic_fence()                          # MEMORY_BARRIER(): see acquire_def(). SYNC 11.0.4: 6e18e3242\n    for i in 1:highest_thread_id(ts)", new="    preds = Definition{T}[]\n    Threads.atomic_fence()                          # MEMORY_BARRIER(): see acquire_def(). SYNC 11.0.4: 6e18e3242\n    for i in 2:highest_thread_id(ts)"),
    dict(id="A17-M39 the predicate scan passes over the highest thread (KILL r07)", file=TH, targets=TARGETS,
         old="    preds = Definition{T}[]\n    Threads.atomic_fence()                          # MEMORY_BARRIER(): see acquire_def(). SYNC 11.0.4: 6e18e3242\n    for i in 1:highest_thread_id(ts)", new="    preds = Definition{T}[]\n    Threads.atomic_fence()                          # MEMORY_BARRIER(): see acquire_def(). SYNC 11.0.4: 6e18e3242\n    for i in 1:(highest_thread_id(ts) - 1)"),
    dict(id="A17-M40 a predicate in two threads is listed once (KILL r07)", file=TH, targets=TARGETS,
         old="                push!(preds, def)", new="                any(p -> p === def, preds) || push!(preds, def)"),
    # ---- pl_functor_table_in_use (r08) ----
    dict(id="A17-M41 the functor scan counts the caller's own record (KILL r08)", file=TH, targets=TARGETS,
         old="if i != me && info !== nothing && info.access_functor_table == w", new="if info !== nothing && info.access_functor_table == w"),
    dict(id="A17-M42 the functor scan counts only the caller's record (KILL r08)", file=TH, targets=TARGETS,
         old="if i != me && info !== nothing && info.access_functor_table == w", new="if i == me && info !== nothing && info.access_functor_table == w"),
    dict(id="A17-M43 the functor scan takes thread 1 for the caller (KILL r08: the caller is thread 3)", file=TH, targets=TARGETS,
         old="    me = PL_thread_self(ld)\n    w = _access_word(ft)", new="    me = 1\n    w = _access_word(ft)"),
    dict(id="A17-M44 a functor table is in use when a thread reads another (KILL r08)", file=TH, targets=TARGETS,
         old="info.access_functor_table == w", new="info.access_functor_table != w"),
    dict(id="A17-M45 the functor scan reads the atom-table member (KILL r08)", file=TH, targets=TARGETS,
         old="info.access_functor_table == w", new="(@atomic info.access_atom_table) == w"),
    dict(id="A17-M46 the functor scan passes over the highest thread (KILL r08)", file=TH, targets=TARGETS,
         old="    w = _access_word(ft)\n    for i in 1:highest_thread_id(ts)", new="    w = _access_word(ft)\n    for i in 1:(highest_thread_id(ts) - 1)"),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_a15_swipl.jl'], ['A17-M5', 'A17-M6']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
