# ORIGINAL: TABGAP1's mutant list: no swipl-devel counterpart.
# Mutation battery of TABGAP1: the REAL-GAP functions of pl-tabling.c at 18168e62 in src/pl-tabling.jl (pair_map_init/free/find,
# dep_free_queue, free_node_array, new_trie_array/free_trie_array, table_needs_work, claim_answer_table, cleanupTabling). Run once, in CI.
# NOT RUN: every KILL is an EXPECTATION read off test/core_lang/test_tabgap1_swipl.jl (tg01..tg08), none observed.
# Callers: pair_map_init/free/find are reached through `$idg_predicate_edges/3` (test_tabling_idg_sets_upstream_swipl.jl runs it and
# test_tabgap1_swipl.jl tg01 compares six program rows with swipl); free_mdep calls dep_free_queue (the files that free a monotonic
# dependency are listed in FM); clear_variant_table calls free_node_array (the abolish/variant files are listed in CVT, D-0238).
# new_trie_array, free_trie_array and cleanupTabling have no caller, claim_answer_table and table_needs_work only the shared tables' path:
# test_shared_tables_swipl.jl has the rows of that path, its mutants are in SHTAB.py.
# No mutant here can loop: each edits a flag test, a returned value or drops an `empty!`; a wrong pair_map index ends in a BoundsError.
# cleanupTabling is a no-op: no mutant of its body would alter a result (nothing to mutate), so it has no row.
import os
import re
T = "test/core_lang/test_tabgap1_swipl.jl"
IDG = "test/core_lang/test_tabling_idg_sets_upstream_swipl.jl"
FM = [
    "test/core_lang/test_tabling_tb7rows_swipl.jl", "test/core_lang/test_tabling_w2_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl", "test/core_lang/test_tabling_transaction_wb_swipl.jl",
    "test/core_lang/test_trie_property_idg_swipl.jl"
]
CVT = [
    "test/core_lang/test_tabling_abolish_swipl.jl", "test/core_lang/test_tabling_tb5rows_swipl.jl",
    "test/core_lang/test_tabling_variant_swipl.jl"
]
SRC = "src/pl-tabling.jl"
# TAB-S08C (audit D-0238): the callers' reach is wider than FM and CVT above.
#   * free_mdep is run by `free_mdep_chain` (an edge's dependencies freed) and by `idg_add_child_dep` (a failed index insert): every file that builds
#     monotonic tables with dependencies (the `as monotonic` files, `$idg_add_monotonic_dep`) joins FM.
#   * free_node_array / clear_variant_table are run by `clearThreadTablingData`, i.e. by every abolish_all_tables / abolish_private_tables /
#     `$tbl_abolish_local_tables` call: CVT is read off the test tree (the .jl files naming one of them; the static-analysis manifest only lists names).
FM = FM + [
    "test/core_lang/test_tabling_monotonic_swipl.jl", "test/core_lang/test_tabling_tb9rows_swipl.jl",
    "test/core_lang/test_tabling_mono_reuse_upstream_swipl.jl", "test/core_lang/test_tabling_mono_subsumptive_upstream_swipl.jl",
    "test/core_lang/test_tabling_monotonic_lazy_upstream_swipl.jl", "test/core_lang/test_tabling_monotonic_upstream_swipl.jl",
    "test/core_lang/test_tabling_triech_swipl.jl", "test/core_lang/test_tabling_transaction_swipl.jl",
    "test/core_lang/test_tabling_events_swipl.jl", "test/core_lang/test_tabling_abolish_bulk_upstream_swipl.jl",
]
_ABOLISH_RE = re.compile(r"abolish_all_tables|tbl_abolish_local_tables|abolish_private_tables|clear_variant_table|clearThreadTablingData")
CVT = CVT + sorted(
    f"test/{d}/{n}" for d in os.listdir("test") if os.path.isdir(f"test/{d}")
    for n in os.listdir(f"test/{d}")
    if n.endswith(".jl") and f"test/{d}/{n}" not in CVT and f"test/{d}/{n}" != T
    and _ABOLISH_RE.search(open(f"test/{d}/{n}", encoding="utf-8", errors="replace").read())
)
OWN = [T]
PM = [T, IDG]
MUTANTS = [
    # ---- pair_map_free ----
    dict(id='TABGAP1-PF1 pair_map_free leaves the entries a (KILL tg02)',
         file=SRC, targets=PM,
         old="    empty!(m.a)\n    empty!(m.b)\n    empty!(m.count)",
         new="    empty!(m.b)\n    empty!(m.count)"),
    dict(id='TABGAP1-PF2 pair_map_free leaves the entries b (KILL tg02)',
         file=SRC, targets=PM,
         old="    empty!(m.b)\n    empty!(m.count)",
         new="    empty!(m.count)"),
    dict(id='TABGAP1-PF3 pair_map_free leaves the counts (KILL tg02)',
         file=SRC, targets=PM,
         old="    empty!(m.count)\n    empty!(m.invalid)\n    empty!(m.index)",
         new="    empty!(m.invalid)\n    empty!(m.index)"),
    dict(id='TABGAP1-PF4 pair_map_free leaves the invalid counts (KILL tg02)',
         file=SRC, targets=PM,
         old="    empty!(m.invalid)\n    empty!(m.index)",
         new="    empty!(m.index)"),
    dict(id='TABGAP1-PF5 pair_map_free leaves the index: a freed pair is still found (KILL tg02)',
         file=SRC, targets=PM,
         old="    empty!(m.invalid)\n    empty!(m.index)\n\n    return nothing",
         new="    empty!(m.invalid)\n\n    return nothing"),
    dict(id='TABGAP1-PF6 (equivalent) `$idg_predicate_edges/3` does not free its two local maps',
         file=SRC, targets=PM,
         equivalent='src/pl-tabling.jl:7996-7997: `nodes` and `edges` are locals of pl_idg_predicate_edges3_va, read by no statement after the two pair_map_free calls (the return is `rc ? FTRUE : FFALSE`), and the Julia collector frees the vectors; upstream frees the malloc-ed entry arrays (a leak otherwise), here there is nothing observable to leak. No input separates the mutant from the original',
         old="    pair_map_free(nodes)\n    pair_map_free(edges)\n",
         new="    nothing\n"),
    # ---- pair_map_find ----
    dict(id='TABGAP1-PFD1 pair_map_find answers 1 for a pair that is not there (KILL tg02)',
         file=SRC, targets=PM,
         old="return get(m.index, (objectid(a), b === nothing ? UInt(0) : objectid(b)), 0)",
         new="return get(m.index, (objectid(a), b === nothing ? UInt(0) : objectid(b)), 1)"),
    dict(id='TABGAP1-PFD2 pair_map_find looks the pair up swapped (KILL tg02)',
         file=SRC, targets=PM,
         old="return get(m.index, (objectid(a), b === nothing ? UInt(0) : objectid(b)), 0)",
         new="return get(m.index, (b === nothing ? UInt(0) : objectid(b), objectid(a)), 0)"),
    dict(id='TABGAP1-PFD3 pair_map_find reads a missing right definition as the left one (KILL tg02)',
         file=SRC, targets=PM,
         old="return get(m.index, (objectid(a), b === nothing ? UInt(0) : objectid(b)), 0)",
         new="return get(m.index, (objectid(a), b === nothing ? objectid(a) : objectid(b)), 0)"),
    dict(id='TABGAP1-PFD4 pair_map_find never finds a pair (KILL tg02 tg01)',
         file=SRC, targets=PM,
         old="return get(m.index, (objectid(a), b === nothing ? UInt(0) : objectid(b)), 0)",
         new="return 0"),
    # ---- pair_map_get on pair_map_find ----
    dict(id='TABGAP1-PG1 pair_map_get adds the entry when it is found (KILL tg02)',
         file=SRC, targets=PM,
         old="    e = pair_map_find(m, a, b)\n\n    if e == 0\n        key =",
         new="    e = pair_map_find(m, a, b)\n\n    if e != 0\n        key ="),
    dict(id='TABGAP1-PG2 pair_map_get adds a second entry for a known pair (KILL tg02)',
         file=SRC, targets=PM,
         old="    e = pair_map_find(m, a, b)\n\n    if e == 0\n        key =",
         new="    e = 0\n\n    if e == 0\n        key ="),
    # ---- pair_map_init ----
    dict(id='TABGAP1-PI1 pair_map_init answers a map that already has an entry (KILL tg02)',
         file=SRC, targets=PM,
         old="function pair_map_init(::Type{T})::pair_map{T} where {T}\n    return pair_map{T}()\nend",
         new="function pair_map_init(::Type{T})::pair_map{T} where {T}\n    m = pair_map{T}()\n    push!(m.count, 0)\n    return m\nend"),
    # ---- dep_free_queue / free_mdep ----
    dict(id='TABGAP1-DQ1 dep_free_queue leaves the queue (KILL tg03 tg05)',
         file=SRC, targets=[T] + FM,
         old="function dep_free_queue(queue::Vector{Int})::Nothing\n    empty!(queue)\n",
         new="function dep_free_queue(queue::Vector{Int})::Nothing\n"),
    dict(id='TABGAP1-DQ2 free_mdep does not free the queue (KILL tg05)',
         file=SRC, targets=[T] + FM,
         old="    dep_free_queue(m.queue)\n    m.magic = Int32(0)",
         new="    m.magic = Int32(0)"),
    # ---- free_node_array / clear_variant_table ----
    dict(id='TABGAP1-FN1 free_node_array leaves the array (KILL tg03 tg04)',
         file=SRC, targets=[T] + CVT,
         old="function free_node_array(a::Vector{Int})::Nothing\n    empty!(a)\n",
         new="function free_node_array(a::Vector{Int})::Nothing\n"),
    dict(id='TABGAP1-FN2 clear_variant_table drops the start-node cache without freeing it (KILL tg04)',
         file=SRC, targets=[T] + CVT,
         old="        free_node_array(sn)                             # the nodes are in vtrie\n",
         new="        nothing                                         # the nodes are in vtrie\n"),
    dict(id='TABGAP1-FN3 clear_variant_table keeps the start-node cache (KILL tg04 and the abolish rows)',
         file=SRC, targets=[T] + CVT,
         old="    ld.tabling.start_nodes = nothing\n\n    return nothing\nend\n\n# PORT: pl-tabling.c clear_variant_table as clear_shared_variant_table",
         new="\n    return nothing\nend\n\n# PORT: pl-tabling.c clear_variant_table as clear_shared_variant_table"),
    # ---- trie arrays ----
    dict(id='TABGAP1-TA1 free_trie_array leaves the array (KILL tg03)',
         file=SRC, targets=OWN,
         old="function free_trie_array(a::Vector{Int})::Nothing\n    empty!(a)\n",
         new="function free_trie_array(a::Vector{Int})::Nothing\n"),
    dict(id='TABGAP1-TA2 new_trie_array starts with an entry (KILL tg03)',
         file=SRC, targets=OWN,
         old="new_trie_array()::Vector{Int} = Int[]",
         new="new_trie_array()::Vector{Int} = Int[0]"),
    # ---- table_needs_work ----
    dict(id='TABGAP1-NW1 table_needs_work reads the complete flag the wrong way round (KILL tg06)',
         file=SRC, targets=OWN,
         old="function table_needs_work(atrie::trie{T})::Bool where {T}\n    if (atrie.flags & TRIE_COMPLETE) != 0",
         new="function table_needs_work(atrie::trie{T})::Bool where {T}\n    if (atrie.flags & TRIE_COMPLETE) == 0"),
    dict(id='TABGAP1-NW2 table_needs_work: a complete table with an IDG node always needs work (KILL tg06)',
         file=SRC, targets=OWN,
         old="            if n.falsecount > 0 ||                          # invalid\n                n.reevaluating                               # fresh (re-evaluating)\n",
         new="            if true ||                                      # invalid\n                n.reevaluating                               # fresh (re-evaluating)\n"),
    dict(id='TABGAP1-NW3 table_needs_work ignores the invalid count (KILL tg06)',
         file=SRC, targets=OWN,
         old="            if n.falsecount > 0 ||                          # invalid\n",
         new="            if false ||                                     # invalid\n"),
    dict(id='TABGAP1-NW4 table_needs_work ignores the re-evaluation (KILL tg06)',
         file=SRC, targets=OWN,
         old="               n.reevaluating                               # fresh (re-evaluating)\n",
         new="               false                                        # fresh (re-evaluating)\n"),
    dict(id='TABGAP1-NW5 table_needs_work wants a positive invalid count of 2 or more (KILL tg06: falsecount 1)',
         file=SRC, targets=OWN,
         old="            if n.falsecount > 0 ||                          # invalid\n",
         new="            if n.falsecount > 1 ||                          # invalid\n"),
    dict(id='TABGAP1-NW6 table_needs_work: a complete table without a node needs work (KILL tg06)',
         file=SRC, targets=OWN,
         old="        end\n\n        return false\n    end\n\n    return true\nend",
         new="        end\n\n        return true\n    end\n\n    return true\nend"),
    dict(id='TABGAP1-NW7 table_needs_work: an incomplete table needs no work (KILL tg06)',
         file=SRC, targets=OWN,
         old="        return false\n    end\n\n    return true\nend",
         new="        return false\n    end\n\n    return false\nend"),
    # ---- claim_answer_table ----
    dict(id='TABGAP1-CL1 claim_answer_table claims a private table, not a shared one (KILL tg07: the private table gets a tid)',
         file=SRC, targets=OWN,
         old="    if (atrie.flags & TRIE_ISSHARED) != 0 && (flags & AT_NOCLAIM) == 0\n        gd = _query_gd(ld)\n        mytid",
         new="    if (atrie.flags & TRIE_ISSHARED) == 0 && (flags & AT_NOCLAIM) == 0\n        gd = _query_gd(ld)\n        mytid"),
    dict(id='TABGAP1-CL2 claim_answer_table claims with AT_NOCLAIM too (KILL tg07: tid stays 0 with AT_NOCLAIM)',
         file=SRC, targets=OWN,
         old="    if (atrie.flags & TRIE_ISSHARED) != 0 && (flags & AT_NOCLAIM) == 0\n        gd = _query_gd(ld)\n        mytid",
         new="    if (atrie.flags & TRIE_ISSHARED) != 0\n        gd = _query_gd(ld)\n        mytid"),
    dict(id="TABGAP1-CL3 claim_answer_table never claims (KILL tg07: tid is the thread's own after the claim)",
         file=SRC, targets=OWN,
         old="    if (atrie.flags & TRIE_ISSHARED) != 0 && (flags & AT_NOCLAIM) == 0\n        gd = _query_gd(ld)\n        mytid",
         new="    if false\n        gd = _query_gd(ld)\n        mytid"),
    dict(id='TABGAP1-CL4 claim_answer_table takes a complete table (KILL tg07: tid stays 0, the clause is handed out)',
         file=SRC, targets=OWN,
         old="                elseif table_needs_work(atrie)\n                    take_trie(atrie, mytid)                 # claiming\n",
         new="                else\n                    take_trie(atrie, mytid)                 # claiming\n"),
    dict(id='TABGAP1-CL5 a deadlock leaves the thread registered (KILL tg07b: thread_waits_for_trie is nothing)',
         file=SRC, targets=OWN,
         old="                        unregister_waiting(gd, mytid, atrie)\n                        ex = PL_new_term_ref(ld)\n",
         new="                        ex = PL_new_term_ref(ld)\n"),
    dict(id='TABGAP1-CL6 a deadlock answers true (KILL tg07b)',
         file=SRC, targets=OWN,
         old="                            PL_raise_exception(ld, ex)\n                        return false\n                    end\n                    atrie.stats_wait",
         new="                            PL_raise_exception(ld, ex)\n                        return true\n                    end\n                    atrie.stats_wait"),
    dict(id='TABGAP1-CL7 the clause reference is not handed out (KILL tg07: clref[] is `fail`)',
         file=SRC, targets=OWN,
         old="                    clrefp[] = clref\n                    return true\n",
         new="                    return true\n"),
    dict(id="TABGAP1-IR1 idg_reader_registry reads the thread record's field, empty for the main thread before its engine is entered (KILL tg01: no edges)",
         file=SRC, targets=[T, IDG],
         old="        data = info === nothing ? nothing : _thread_ld(ld, info)\n        if data !== nothing\n            reg = ",
         new="        data = info === nothing ? nothing : info.thread_data\n        if data !== nothing\n            reg = "),
]
TARGETS = list(dict.fromkeys([T, IDG] + FM + CVT))
