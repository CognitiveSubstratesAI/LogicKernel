# ORIGINAL: IDG1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/IDG1.py - the mutation battery of the IDG-set stripe lock: pl-idgset.c `lock_set`, `unlock_set` and the three functions that take
# them, `idg_set_add`, `idg_set_delete`, `idg_set_clear` (src/pl-idgset.jl; the field `gd.tries_stripes`, src/pl-incl.jl `trie_stripes`).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no test can tell.
# KILL: the testset of test/core_lang/test_th1_idgset.jl named in the id. Two kinds of kill are claimed, said per row:
#   DETERMINISTIC = a row that fails on every run of the mutant (an identity or a state check, no timing);
#   LIKELY = the held-stripe rows (the main task holds the stripe, a spawned task calls the function and must NOT finish in 0.3 s): they fail on the mutant
#            unless the spawned task is starved for 0.3 s (the correct build never fails them), and the race rows (concurrent add/delete): a lost update
#            fails them, but a race can run clean by luck, so they alone are not counted as a kill.
# NOT MUTATED: loop conditions; the lock WAIT itself (`lock(m)` is the acquire: dropping that call IS mutated, as TABWAIT1.py does); the `try`/`finally`
# (a full pool and the other paths release in the C; the rows of testset 2 would fail on a mutant that does not release).
# TARGETS (audit D-0238): every test file that calls the mutated functions: the thread test, test_tail1.jl (lock_set/unlock_set), the tabling files whose
# graphs use the edge sets (they run the lock for every node that owns a `lingering` list) and the IDG rows of TB6/TB7.
# Every `old` was counted to occur exactly once in src/pl-idgset.jl (python3 -I); nothing was compiled or run: the verdicts are the battery's.
T = ["test/core_lang/test_th1_idgset.jl"]
TARGETS = T + [
    "test/core_lang/test_tail1.jl",
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_tb6rows_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_idg_sets_upstream_swipl.jl",
]
SET = "src/pl-idgset.jl"


def m(i, old, new, equivalent=None, targets=TARGETS):
    d = dict(id=i, file=SET, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


LK_LINE = "    m = lock_set(ld, set, lingering)                    # simpleMutex *m = lock_set(set, lingering)\n"
ADD_LK = LK_LINE + "    added = 1\n"
DEL_LK = LK_LINE + "    deleted = false\n"
CLR_LK = LK_LINE + "    sp = set.single\n"
ADD_UL = "        unlock_set(m)                                   # unlock_set(m): on every path, as the C (a full pool gives -1, :310-314)\n"
DEL_UL = "        unlock_set(m)\n    end\n\n    return deleted\n"
CLR_UL = "    unlock_set(m)                                       # the set is detached: func runs without the stripe (pl-idgset.c:426-430)\n"
IDX = "    m = _query_gd(ld).tries_stripes.locks[Int(h >> (64 - 8)) + 1]\n"

MUTANTS = [
    # -- the lock call dropped in each function (the acquire, not the wait) --
    m("IDG1-add-no-lock (KILL LIKELY `IDG1: a held stripe blocks the writers`: idg_set_add finishes while the stripe is held; the race rows add a LIKELY second kill)",
      ADD_LK, "    m = nothing\n    added = 1\n"),
    m("IDG1-delete-no-lock (KILL LIKELY `IDG1: a held stripe blocks the writers`: idg_set_delete finishes while the stripe is held)",
      DEL_LK, "    m = nothing\n    deleted = false\n"),
    m("IDG1-clear-no-lock (KILL LIKELY `IDG1: a held stripe blocks the writers`: idg_set_clear finishes while the stripe is held)",
      CLR_LK, "    m = nothing\n    sp = set.single\n"),
    # -- the release dropped (a stripe that stays held) --
    m("IDG1-add-no-unlock (KILL DETERMINISTIC `IDG1: idg_set_add, idg_set_delete, idg_set_clear release the stripe`: `!any(islocked, locks)` after the first add)",
      ADD_UL, "        nothing\n"),
    m("IDG1-delete-no-unlock (KILL DETERMINISTIC `IDG1: ... release the stripe`: `!any(islocked, locks)` after the delete)",
      DEL_UL, "    end\n\n    return deleted\n"),
    m("IDG1-clear-no-unlock (KILL DETERMINISTIC `IDG1: ... release the stripe`: the callback's `!any(islocked, locks)`)",
      CLR_UL, "    nothing\n"),
    m("IDG1-unlock-set-no-release (KILL DETERMINISTIC `IDG1 lock_set` `!islocked(m)` after `unlock_set(m)`, and test_tail1's lock_set row)",
      "unlock_set(m::ReentrantLock)::Nothing = unlock(m)\n", "unlock_set(m::ReentrantLock)::Nothing = nothing\n"),
    # -- lock_set --
    m("IDG1-lock-set-no-acquire (KILL DETERMINISTIC `IDG1 lock_set`: `islocked(m)`, and test_tail1's lock_set row)",
      "    lock(m)\n\n    return m\n", "    return m\n"),
    m("IDG1-lock-set-null-lingering-locks (KILL DETERMINISTIC `IDG1 lock_set`: `lock_set(ld, set, nothing) === nothing`; LIKELY the held-stripe rows with lingering NULL)",
      "    lingering === nothing && return nothing\n", "    lingering === nothing && (lingering = :none)\n"),
    m("IDG1-lock-set-fixed-stripe (KILL DETERMINISTIC `IDG1 lock_set`: the stripe is the one of the address hash, over 48 sets; the held-stripe row of another stripe finds `blocked`)",
      IDX, "    m = _query_gd(ld).tries_stripes.locks[1]\n"),
    m("IDG1-lock-set-shift-7 (KILL DETERMINISTIC `IDG1 lock_set`: h >> 57 is a different index for all but one of 256 hash values, over 48 sets)",
      IDX, "    m = _query_gd(ld).tries_stripes.locks[Int(h >> (64 - 7)) + 1]\n"),
    m("IDG1-lock-set-other-multiplier (KILL DETERMINISTIC `IDG1 lock_set`: the index of the pinned multiplier 0x9e3779b97f4a7c15, over 48 sets)",
      "    h = (objectid(set) % UInt64) * 0x9e3779b97f4a7c15\n", "    h = (objectid(set) % UInt64) * 0x9e3779b97f4a7c13\n"),
]
