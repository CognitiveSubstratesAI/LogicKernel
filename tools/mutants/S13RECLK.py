# ORIGINAL: S13RECLK's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13RECLK.py - L_RECORD in the walks of a record list, L_SEETELL in see/1 and tell/1. NOT RUN (edit-only).
TQ = "test/core_lang/test_s13reclk_wb.jl"
TR = "test/db/test_record_swipl.jl"
TF = "test/core_lang/test_file6_swipl.jl"
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TARGETS = [TQ, TR, TF, *ROWS]
R = "src/pl-rec.jl"
F = "src/os/pl-file.jl"


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("RK-1 current_key/1 looks at the first record without the lock (KILL r05: it does not wait)", R,
      "            PL_LOCK(gd, L_RECORD)                               # pl-rec.c:2032\n"
      "            record = try\n                firstRecordRecordList(rl)\n            finally\n"
      "                PL_UNLOCK(gd, L_RECORD)                         # pl-rec.c:2034\n            end\n",
      "            record = firstRecordRecordList(rl)\n", [TQ, TR]),
    m("RK-2 the redo of recorded/2,3 does not take the lock (KILL r01: the unlock of a free mutex)", R,
      "        PL_LOCK(gd, L_RECORD)                                   # pl-rec.c:2247\n", "", [TQ, TR]),
    m("RK-3 recorded/2,3 keeps the lock after an answer (KILL r01: the mutex is not free)", R,
      "        PL_UNLOCK(gd, L_RECORD)                                 # pl-rec.c:2293, 2319, 2323, 2336\n",
      "        nothing\n", [TQ, TR]),
    m("RK-4 a cut recorded/2,3 gives its reference back without the lock (KILL r01: the count)", R,
      "        PL_LOCK(gd, L_RECORD)                                   # pl-rec.c:2252\n"
      "        try\n            free_state(ld, k)\n        finally\n"
      "            PL_UNLOCK(gd, L_RECORD)                             # pl-rec.c:2254\n        end\n",
      "        free_state(ld, k)\n", [TQ, TR]),
    m("RK-5 a key without a record leaves the lock held (KILL r01: the mutex is not free)", R,
      "                return _recorded_answer(ld, gd, k, key, term, ref)\n            finally\n                PL_UNLOCK(gd, L_RECORD)",
      "                return _recorded_answer(ld, gd, k, key, term, ref)\n            finally\n                rl === nothing || PL_UNLOCK(gd, L_RECORD)", [TQ, TR]),
    m("RK-6 recorded(-, -, +Ref) copies a record that is gone (KILL r04: an error, not false)", R,
      "                heap === nothing && return FFALSE\n", "", [TQ, TR]),
    m("RK-7 erase/1 unlinks a record that is gone (KILL r04: true, not false)", R,
      "            rref.record === nothing && return FFALSE\n", "", [TQ, TR]),
    m("RK-8 erase/1 takes no lock (KILL r03: it does not wait)", R,
      "        PL_LOCK(gd, L_RECORD)                                   # pl-rec.c:2469\n        try\n",
      "        gd.mutexes[L_RECORD + 1].lock_count > 0 || PL_LOCK(gd, L_RECORD)\n        try\n", [TQ, TR]),
    m("RK-9 the walk that leaves a list does not clean it (KILL r03: the marked record stays)", R,
      "            (rl.references == 0 && (rl.flags & RL_DIRTY) != 0) && cleanRecordList(ld, rl)\n            r = nothing\n",
      "            r = nothing\n", [TQ, TR]),
    m("RK-10 see/1 takes no lock (KILL r06: it does not wait)", F,
      "    taken = PL_LOCK_unheld(gd, L_SEETELL)           # pl-file.c:4498\n", "    taken = false\n", [TQ, TF]),
    m("RK-11 tell/1 takes no lock (KILL r06: it does not wait)", F,
      "    taken = PL_LOCK_unheld(gd, L_SEETELL)           # pl-file.c:4581\n", "    taken = false\n", [TQ, TF]),
    m("RK-12 see/1 keeps the lock (KILL ROWS)", F,
      "        PL_UNLOCK_taken(gd, L_SEETELL, taken)       # pl-file.c:4515, 4524\n", "        nothing\n", ROWS),
    m("RK-13 tell/1 keeps the lock (KILL ROWS)", F,
      "        PL_UNLOCK_taken(gd, L_SEETELL, taken)       # pl-file.c:4598, 4606\n", "        nothing\n", ROWS),
]
