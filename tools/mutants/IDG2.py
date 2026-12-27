# ORIGINAL: IDG2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/IDG2.py - the mutation battery of the trie children write lock: pl-trie.c `lock_children`, `unlock_children` and the callers
# `compact_children`, `delete_child`, `insert_child`, plus the two pruning functions that pass the database to `delete_child` (src/pl-trie.jl).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no test can tell.
# KILL: the testset of test/core_lang/test_idg2.jl named in the id. Two kinds of kill are claimed, said per row:
#   DETERMINISTIC = a row that fails on every run of the mutant (an identity or a state check, no timing);
#   LIKELY = the held-stripe rows (the main task holds the stripe, a spawned task calls the function and must NOT finish in 0.3 s): they fail on the mutant
#            unless the spawned task is starved for 0.3 s (the correct build never fails them), and the race rows (concurrent insert/delete): a lost update
#            fails them, but a race can run clean by luck, so they alone are not counted as a kill.
# NOT MUTATED: loop conditions; the lock WAIT itself (`lock(m)` is the acquire: dropping that call IS mutated); the `compact_children(tr, n, ld)` call of
#   `prune_trie` (the `delete_child` call just before it takes the same stripe: a held stripe stops the task there first, so that row is not reached by a test).
# TARGETS (audit D-0238): every test file that runs the mutated functions: the thread test, the trie white-box file, the trie predicate and generator files
#   (trie_insert/trie_gen go through `follow_node`/`insert_child`), the compiled-trie and attvar files, the TRIECH rows (pool-charged tries) and the tabling files
#   that build tries by `insert_child` directly.
# Every `old` was counted to occur exactly once in src/pl-trie.jl (python3 -I); nothing was compiled or run: the verdicts are the battery's.
T = ["test/core_lang/test_idg2.jl"]
TARGETS = T + [
    "test/core_lang/test_trie_swipl.jl",
    "test/core_lang/test_tabling_triech_swipl.jl",
    "test/core_lang/test_trie_preds_swipl.jl",
    "test/core_lang/test_trie_gen_swipl.jl",
    "test/core_lang/test_trie_attvar_swipl.jl",
    "test/core_lang/test_trie_compiled_swipl.jl",
    "test/core_lang/test_tabling_a1_guard.jl",
    "test/core_lang/test_tabling_tb4rows2_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_transaction_wb_swipl.jl",
]
F = "src/pl-trie.jl"


def m(i, old, new, equivalent=None, targets=TARGETS):
    d = dict(id=i, file=F, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


INS_LK = "    m = lock_children(ld, tr, nid)\n    try\n        if m !== nothing\n"
INS_UL = "        return child\n    finally\n        unlock_children(m)\n    end\nend\n"
DEL_LK = "    m = lock_children(ld, tr, pid)\n    empty = true\n"
DEL_UL = "    finally\n        unlock_children(m)\n    end\n    return empty\nend\n"
CMP_LK = "    m = lock_children(ld, tr, nid)\n    try\n        c = tr.nodes[nid].children\n"
CMP_UL = "    finally\n        unlock_children(m)\n    end\n    return nothing\nend\n\n# PORT: pl-trie.c delete_child\n"
IDX = "    m = _query_gd(ld).tries_stripes.locks[Int(h >> (64 - 8)) + 1]\n"

MUTANTS = [
    # -- the lock call dropped in each caller (the acquire, not the wait) --
    m("IDG2-insert-no-lock (KILL DETERMINISTIC `IDG2: ... release the stripe`: the existing key is no longer found under the lock, so insert_child adds a second child; LIKELY `IDG2: a held stripe blocks`: insert_child finishes while the stripe is held)",
      INS_LK, "    m = nothing\n    try\n        if m !== nothing\n"),
    m("IDG2-delete-no-lock (KILL LIKELY `IDG2: a held stripe blocks the writers`: delete_child finishes while the stripe is held; the race rows add a LIKELY second kill)",
      DEL_LK, "    m = nothing\n    empty = true\n"),
    m("IDG2-compact-no-lock (KILL LIKELY `IDG2: a held stripe blocks the writers`: compact_children finishes while the stripe is held)",
      CMP_LK, "    m = nothing\n    try\n        c = tr.nodes[nid].children\n"),
    # -- the release dropped (a stripe that stays held) --
    m("IDG2-insert-no-unlock (KILL DETERMINISTIC `IDG2: ... release the stripe`: `!any(islocked, locks)` after the first insert_child)",
      INS_UL, "        return child\n    finally\n        nothing\n    end\nend\n"),
    m("IDG2-delete-no-unlock (KILL DETERMINISTIC `IDG2: ... release the stripe`: `!any(islocked, locks)` after the first delete_child)",
      DEL_UL, "    finally\n        nothing\n    end\n    return empty\nend\n"),
    m("IDG2-compact-no-unlock (KILL DETERMINISTIC `IDG2: ... release the stripe`: `!any(islocked, locks)` after compact_children)",
      CMP_UL, "    finally\n        nothing\n    end\n    return nothing\nend\n\n# PORT: pl-trie.c delete_child\n"),
    m("IDG2-unlock-no-release (KILL DETERMINISTIC `IDG2 lock_children` `!islocked(m)` after `unlock_children(m)`, and test_trie_swipl.jl's accessor row)",
      "unlock_children(m::ReentrantLock)::Nothing = unlock(m)\n", "unlock_children(m::ReentrantLock)::Nothing = nothing\n"),
    # -- lock_children --
    m("IDG2-lock-no-acquire (KILL DETERMINISTIC `IDG2 lock_children`: `islocked(m)`, and test_trie_swipl.jl's accessor row)",
      "    lock(m)\n\n    return m\nend\n\n# PORT: pl-trie.c unlock_children\n", "    return m\nend\n\n# PORT: pl-trie.c unlock_children\n"),
    m("IDG2-lock-non-concurrent-locks (KILL DETERMINISTIC `IDG2 lock_children`: `lock_children(ld, plain, pid) === nothing`; LIKELY the held-stripe row of a plain trie)",
      "    (tr.flags & TRIE_CONCURRENT) == 0 && return nothing\n    ld === nothing && return nothing\n", "    ld === nothing && return nothing\n"),
    m("IDG2-lock-null-ld-guard-dropped (KILL DETERMINISTIC `IDG2 lock_children`: `lock_children(nothing, tr, ...) === nothing` raises instead; LIKELY the `ld` nothing row of the held-stripe testset)",
      "    ld === nothing && return nothing\n    h = (objectid", "    nothing\n    h = (objectid"),
    m("IDG2-lock-stripe-of-the-trie (KILL DETERMINISTIC `IDG2 lock_children`: the stripe is the one of the NODE address, over 48 nodes)",
      "    h = (objectid(tr.nodes[nid]) % UInt64) * 0x9e3779b97f4a7c15\n", "    h = (objectid(tr) % UInt64) * 0x9e3779b97f4a7c15\n"),
    m("IDG2-lock-fixed-stripe (KILL DETERMINISTIC `IDG2 lock_children`: the stripe is the one of the address hash, over 48 nodes; the held-stripe row of another node finds `blocked`)",
      IDX, "    m = _query_gd(ld).tries_stripes.locks[1]\n"),
    m("IDG2-lock-shift-7 (KILL DETERMINISTIC `IDG2 lock_children`: h >> 57 is a different index for all but one of 256 hash values, over 48 nodes)",
      IDX, "    m = _query_gd(ld).tries_stripes.locks[Int(h >> (64 - 7)) + 1]\n"),
    m("IDG2-lock-other-multiplier (KILL DETERMINISTIC `IDG2 lock_children`: the index of the pinned multiplier 0x9e3779b97f4a7c15, over 48 nodes)",
      "    h = (objectid(tr.nodes[nid]) % UInt64) * 0x9e3779b97f4a7c15\n", "    h = (objectid(tr.nodes[nid]) % UInt64) * 0x9e3779b97f4a7c13\n"),
    # -- insert_child: the look-up under the lock (:1566) --
    m("IDG2-insert-no-recheck (KILL DETERMINISTIC `IDG2: ... release the stripe`: `insert_child(tr, p, key) == c1` for an existing key; LIKELY the same-keys race row)",
      "            c != 0 && return c\n", "            c != 0 && (c = 0)\n"),
    m("IDG2-insert-recheck-without-lock (KILL DETERMINISTIC `IDG2: ... release the stripe`: an existing key in a trie where the lock is taken is added a second time, as `m !== nothing` is now true only when no lock was taken)",
      "        if m !== nothing\n            c = get_child(tr, nid, key)", "        if m === nothing\n            c = get_child(tr, nid, key)"),
    # -- the pruning functions pass the database to delete_child --
    m("IDG2-prune-node-no-ld (KILL LIKELY `IDG2: a held stripe blocks the writers`: prune_node finishes while the stripe of the parent is held)",
      "        empty = delete_child(tr, p, nid, true, ld)\n", "        empty = delete_child(tr, p, nid, true)\n"),
    m("IDG2-prune-trie-no-ld (KILL LIKELY `IDG2: a held stripe blocks the writers`: prune_trie finishes while the stripe of the root is held)",
      "            delete_child(tr, p, n, false, ld)\n", "            delete_child(tr, p, n, false)\n"),
]
