# ORIGINAL: MISC2's mutant list - no swipl-devel counterpart.
# tools/mutants/MISC2.py - the mutation battery of MISC2 (pl-supervisor.c allocCodes, freeCodesMem, freeCodes, free_codes_ptr, copyCodes, freeSupervisor;
# pl-indirect.c rehash_indirect_table). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's
# (as SUPGAP1.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`, `targets`. Written edit-only (no Julia ran); the kill each id
# names is the assertion DESIGNED to fail in T = test/core_lang/test_misc2.jl (its white-box testsets, named in the id).
# `old` was counted EXACTLY once in its file by a python3 -I script at the tip of wip/misc2b; RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238): every test file that runs the mutated code. `allocCodes`, `copyCodes`, `free_codes_ptr` and `rehash_indirect_table` have no caller
# yet, so T alone runs them. `freeSupervisor` / `freeCodes` are reached by `freeCodesDefinition!` (every predicate update): T, test_wrap_swipl.jl (wrapper
# supervisors are freed), test_tabling_min_swipl.jl (`_shared_supervisor` and the wrapper blocks). The intern_indirect table is built by every trie
# test (test_trie_swipl.jl, test_leftrows12.jl): a table whose buckets are rebuilt in a wrong order would show there, but `rehash_indirect_table` is not called by
# them, so T alone is its target.
# MISC3 rows (K1-K6, pl-proc.jl `pl_garbage_collect_clauses!` counters, pl-prims.jl statistics keys): killed by T's row t_cgc_count (the delta of
# `statistics(cgc, N)` around one explicit collection is 1; `cgc_gained` >= 1; `clause_garbage_collection` agrees with both keys) and by the white-box
# lines after the t_* rows (gd.clauses_cgc_count >= 3, gd.clauses_cgc_reclaimed >= 1, gd.clauses_cgc_time > 0.0). NOT LISTED: `removed +=` as `removed =`
# (only observable when two predicates are cleaned in one run and the counts differ: T's row has one), the `* 1000.0` of the clause_garbage_collection
# ms value and the `cgc_time` statistics key (T reads them only as `integer`/`>=`).
# NOT LISTED: the wildcard branch of `rehash_indirect_table` (`k === nothing`): the reference term type keys every value, so no row of T reaches it
# (its stale-list clearing is driven by the pushed 999); the order inside one bucket (no row of T builds two values with one key).
# EQUIVALENT, with the code reason:
#   * MISC2-F1, F2, F4, F5, F6: `freeCodes`, `freeCodesMem`, `free_codes_ptr`, `freeSupervisor` release nothing (src/pl-supervisor.jl:64 `freeCodesMem` is
#     `nothing`, src/pl-wrap.jl:131 `unregisterWrappedSupervisor` is `nothing`; freeCodes is lines 68-72, free_codes_ptr 77, freeSupervisor 85-92), so which of them is skipped or called is not observable.
T = "test/core_lang/test_misc2.jl"
W = "test/core_lang/test_wrap_swipl.jl"
M = "test/core_lang/test_tabling_min_swipl.jl"
P = "src/pl-supervisor.jl"
R = "src/pl-trie.jl"
Q = "src/pl-proc.jl"
S = "src/pl-prims.jl"
GE = "test/core_lang/test_event_swipl.jl"
GP = "test/core_lang/test_pr1_swipl.jl"
GS = "test/core_lang/test_sys_swipl.jl"
GU = "test/db/test_update_view_gc.jl"
GI = "test/db/test_index_swipl.jl"
GJ = "test/db/test_jit.jl"
GC_TARGETS = [T, GE, GP, GS, GU, GI, GJ]    # every test file that calls garbage_collect_clauses/0 (pl_garbage_collect_clauses!)
TARGETS = [T, W, M, GE, GP, GS, GU, GI, GJ]    # the baseline runs every file any row names


def m(id, file, old, new, targets, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets, **kw)


AC = "allocCodes(n::Integer)::Vector{code} = zeros(code, n)\n"
CC = "    copyto!(dest, 1, src, 1, count)\n    return nothing\n"
FC = "    unregisterWrappedSupervisor(codes)  # holds atom_t references\n    freeCodesMem(codes)\n    return nothing\n"
FS = "    if !_shared_supervisor(def.code_data, codes)    # size > 0\n        if !do_linger\n            freeCodes(codes)    # (do_linger: linger(&def->lingering, free_codes_ptr, codes))\n        end\n    end\n    return nothing\n"
RH = "    empty!(tab.buckets)\n    empty!(tab.wild)\n    for i in eachindex(tab.values)\n        k = gnd_key(tab.values[i])\n        if k === nothing\n            push!(tab.wild, i)\n        else\n            push!(get!(() -> Int[], tab.buckets, k), i)\n        end\n    end\n    return nothing\n"

GCOLD = "        gd.clauses_cgc_count += 1                       # GD->clauses.cgc_count++\n"
RECOLD = "        gd.clauses_cgc_reclaimed += removed             # cgc_reclaimed += removed\n"
TIMEOLD = "        gd.clauses_cgc_time += ThreadCPUTime(CPU_USER) - t0     # cgc_time += ThreadCPUTime(CPU_USER) - t0\n"

MUTANTS = [
    m("MISC2-A1 allocCodes gives one word too many (aimed by T's testset allocCodes, copyCodes: length(c) == 3)", P,
      AC, "allocCodes(n::Integer)::Vector{code} = zeros(code, n + 1)\n", [T]),
    m("MISC2-A2 allocCodes fills the block with ones (aimed by T: all(==(code(0)), c))", P,
      AC, "allocCodes(n::Integer)::Vector{code} = ones(code, n)\n", [T]),
    m("MISC2-A3 allocCodes gives the same block each time (aimed by T: !(allocCodes(2) === allocCodes(2)))", P,
      AC, "const _MISC2_BLOCK = code[0, 0]\nallocCodes(n::Integer)::Vector{code} = n == 2 ? _MISC2_BLOCK : zeros(code, n)\n", [T]),
    m("MISC2-C1 copyCodes copies one word too few (aimed by T: dest == [1, 2, 3, 9, 9])", P,
      CC, CC.replace("src, 1, count)", "src, 1, count - 1)"), [T]),
    m("MISC2-C2 copyCodes copies the whole source (aimed by T: the fourth word of dest stays 9)", P,
      CC, CC.replace("src, 1, count)", "src, 1, length(src))"), [T]),
    m("MISC2-C3 copyCodes writes from the second word of dest (aimed by T: dest == [1, 2, 3, 9, 9])", P,
      CC, CC.replace("copyto!(dest, 1,", "copyto!(dest, 2,"), [T]),
    m("MISC2-C4 copyCodes reads from the second word of src (aimed by T: dest == [1, 2, 3, 9, 9])", P,
      CC, CC.replace("src, 1, count)", "src, 2, count)"), [T]),
    m("MISC2-C5 copyCodes returns dest (aimed by T: copyCodes(...) === nothing)", P,
      CC, CC.replace("return nothing", "return dest"), [T]),
    m("MISC2-F1 freeCodes does not release the wrapper atoms", P,
      FC, FC.replace("    unregisterWrappedSupervisor(codes)  # holds atom_t references\n", ""), [T, W, M],
      equivalent="src/pl-supervisor.jl:69 + src/pl-wrap.jl:131 - unregisterWrappedSupervisor is `nothing` (atoms live for ever), so the dropped call is not observable"),
    m("MISC2-F2 freeCodes does not release the memory", P,
      FC, FC.replace("    freeCodesMem(codes)\n", ""), [T, W, M],
      equivalent="src/pl-supervisor.jl:64,70 - freeCodesMem is `nothing` (the block is Julia's, kept by the GC while referenced), so the dropped call is not observable"),
    m("MISC2-F3 freeCodes empties the block (aimed by T: blk == [S_TRUSTME, 1] after freeCodes)", P,
      FC, FC.replace("    freeCodesMem(codes)\n", "    empty!(codes)\n"), [T]),
    m("MISC2-F4 free_codes_ptr releases the memory only", P,
      "free_codes_ptr(ptr::Vector{code})::Nothing = freeCodes(ptr)\n", "free_codes_ptr(ptr::Vector{code})::Nothing = freeCodesMem(ptr)\n", [T, W, M],
      equivalent="src/pl-supervisor.jl:77 - freeCodes (lines 68-72) adds only unregisterWrappedSupervisor (src/pl-wrap.jl:131, `nothing`) to freeCodesMem (line 64, `nothing`), so both callbacks do the same"),
    m("MISC2-F5 freeSupervisor frees a shared block and keeps the others", P,
      FS, FS.replace("if !_shared_supervisor(", "if _shared_supervisor("), [T, W, M],
      equivalent="src/pl-supervisor.jl:86-90 - freeCodes (lines 68-72) releases nothing, so which set of blocks it is called on is not observable"),
    m("MISC2-F6 freeSupervisor frees a lingered block and keeps the others", P,
      FS, FS.replace("if !do_linger\n", "if do_linger\n"), [T, W, M],
      equivalent="src/pl-supervisor.jl:86-90 - freeCodes (lines 68-72) releases nothing, so which set of blocks it is called on is not observable"),
    m("MISC2-F7 freeSupervisor empties the block it frees (aimed by T: copyblk == [S_STATIC, I_EXIT] after freeSupervisor(three, copyblk, false))", P,
      FS, FS.replace("freeCodes(codes)    #", "empty!(codes)    #"), [T]),
    m("MISC2-F8 freeSupervisor empties a shared block (aimed by T: shared == [S_STATIC, I_EXIT])", P,
      FS, FS.replace("    if !_shared_supervisor(", "    _shared_supervisor(def.code_data, codes) && empty!(codes)\n    if !_shared_supervisor("), [T]),
    m("MISC2-R1 rehash_indirect_table keeps the old buckets (aimed by T's testset rehash_indirect_table: the buckets are the same after a rehash)", R,
      RH, RH.replace("    empty!(tab.buckets)\n", ""), [T]),
    m("MISC2-R2 rehash_indirect_table keeps the old wildcard list (aimed by T: the pushed 999 is dropped)", R,
      RH, RH.replace("    empty!(tab.wild)\n", ""), [T]),
    m("MISC2-R3 rehash_indirect_table puts every value in the wildcard list (aimed by T: the buckets are b0 again)", R,
      RH, RH.replace("if k === nothing", "if k !== nothing"), [T]),
    m("MISC2-R4 rehash_indirect_table leaves out the first value (aimed by T: the buckets are b0 again, a lost bucket is found again)", R,
      RH, RH.replace("for i in eachindex(tab.values)", "for i in 2:length(tab.values)"), [T]),
    m("MISC2-R5 rehash_indirect_table leaves out the last value (aimed by T: intern_indirect(tab, v, false) == h for every value)", R,
      RH, RH.replace("for i in eachindex(tab.values)", "for i in 1:(length(tab.values) - 1)"), [T]),
    m("MISC2-R6 rehash_indirect_table files each value under the key of the next (aimed by T: the buckets are b0 again)", R,
      RH, RH.replace("        k = gnd_key(tab.values[i])\n", "        k = gnd_key(tab.values[mod1(i + 1, length(tab.values))])\n"), [T]),
    m("MISC2-R7 rehash_indirect_table empties the values (aimed by T: tab.values == vs0)", R,
      RH, RH.replace("    return nothing\n", "    empty!(tab.values)\n    return nothing\n"), [T]),
    m("MISC3-K1 pl_garbage_collect_clauses! does not count the run (aimed by T t_cgc_count: Dc == 1; gd.clauses_cgc_count >= 3)", Q,
      GCOLD, GCOLD.replace("+= 1", "+= 0"), GC_TARGETS),
    m("MISC3-K2 pl_garbage_collect_clauses! counts a run twice (aimed by T t_cgc_count: Dc == 1)", Q,
      GCOLD, GCOLD.replace("+= 1", "+= 2"), GC_TARGETS),
    m("MISC3-K3 pl_garbage_collect_clauses! does not add the removed clauses (aimed by T: cgc_gained delta >= 1; gd.clauses_cgc_reclaimed >= 1)", Q,
      RECOLD, RECOLD.replace("+= removed ", "+= 0       "), GC_TARGETS),
    m("MISC3-K4 pl_garbage_collect_clauses! does not add the run's time (aimed by T: gd.clauses_cgc_time > 0.0)", Q,
      TIMEOLD, TIMEOLD.replace("+= ThreadCPUTime(CPU_USER) - t0 ", "+= 0.0 "), GC_TARGETS),
    m("MISC3-K5 statistics(cgc, N) answers the reclaimed clauses (aimed by T t_cgc_count: Dc == 1)", S,
      "        v.i = _query_gd(ld).clauses_cgc_count\n", "        v.i = _query_gd(ld).clauses_cgc_reclaimed\n", GC_TARGETS),
    m("MISC3-K6 clause_garbage_collection's second value is the count (aimed by T t_cgc_count: Re == G1)", S,
      "        v[2] = gd.clauses_cgc_reclaimed\n", "        v[2] = gd.clauses_cgc_count\n", GC_TARGETS),
]
