# ORIGINAL: S13PIN6's mutant list: no swipl-devel counterpart.
# Mutation battery of the tables used by several threads (src/os/pl-table.jl). Format: tools/mutate_drive.py's. Run once, in CI.
# NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
# NOT LISTED: `GC.safepoint` in `htable_copy_kvs` (without it a collection may wait for ever: no row can wait for that), an atomic add
# made a read and a write (killed only when two threads meet: not certain).
TAB = "src/os/pl-table.jl"
TARGETS = [
    "test/core_lang/test_htable.jl",
    "test/core_lang/test_thr_t4_class_a_swipl.jl",
    "test/core_lang/test_thr_t12_class_a_swipl.jl",
    "test/core_lang/test_coverage_run.jl",
    "test/core_lang/test_qlf2_classa.jl",
]
MUTANTS = [
    dict(id="S13PIN6-1 the copy of a table has the map of the original (KILL `cm !== km`, `lookupHTable(ht, 1) == 10`)",
         file=TAB, targets=TARGETS,
         old="    kvs = Base.deepcopy_internal((@atomic ht.kvs), stay)::KVS\n",
         new="    kvs = @atomic ht.kvs\n"),
    dict(id="S13PIN6-2 htable_cas_name sets the name without a compare (KILL `!htable_cas_name(b1, 0, 0, 8)`)",
         file=TAB, targets=TARGETS,
         old="    return (@atomicreplace kvs.entries[2 * idx + 1] exp => name).success\n",
         new="    @atomic kvs.entries[2 * idx + 1] = name\n    return true\n"),
    dict(id="S13PIN6-3 the copy of a table frees with the hook of the original (KILL `cpfreed == [...]`, `isempty(freed)`)",
         file=TAB, targets=TARGETS,
         old="    y.free_symbol = Base.deepcopy_internal(ht.free_symbol, stay)::FS\n",
         new=""),
    dict(id="S13PIN6-4 the copy keeps a value that has no name (KILL `htable_value(deepcopy(a), 1) == NULL_VALUE`)",
         file=TAB, targets=TARGETS,
         old="        n == NULL_KEY && continue\n        v = htable_value(kvs, i)\n",
         new="        v = htable_value(kvs, i)\n"),
    dict(id="S13PIN6-5 the copy of a map forgets the map before it (KILL `cprev !== nothing`)",
         file=TAB, targets=TARGETS,
         old="    prv === nothing || (@atomic y.prev = Base.deepcopy_internal(prv, stay)::KVS)\n",
         new=""),
]
