# ORIGINAL: the mutant list of S13THIN9, what a second thread sees of an rdf database - no swipl-devel counterpart. NOTHING was run
# when this list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN9.py
TB = "test/library/test_s13rdf13_wb.jl"
TARGETS = [TB]
Y = "packages/semweb/rdf_db_types.jl"
S = "packages/semweb/snapshot.jl"
KP = " (KILL s13thin9: a pool of states has one user at a time)"
KS = " (KILL s13thin9: two threads get two snapshots)"


def m(id, file, old, new):
    return dict(id=id, file=file, old=old, new=new, targets=TARGETS)


def unlocked(body):
    old = "    lock(p.lock)\n    try\n" + body + "    finally\n        unlock(p.lock)\n    end\n"
    return old, body


MUTANTS = [
    m("S13THIN9-1 alloc_foreign_state!: no lock" + KP, Y, *unlocked("        return alloc_foreign_state!(p.pool)\n")),
    m("S13THIN9-2 free_foreign_state!: no lock" + KP, Y, *unlocked("        return free_foreign_state!(p.pool, i)\n")),
    m("S13THIN9-3 rdf_state: no lock" + KP, Y, *unlocked("        return p.pool.states[i]\n")),
    m("S13THIN9-4 rdf_set_state!: no lock" + KP, Y, *unlocked("        p.pool.states[i] = s\n        return nothing\n")),
    m("S13THIN9-5 new_snapshot: the number is taken before the lock" + KS, S,
      "    lock(db.lock_misc)\n    try\n        # the number is taken under the lock: two threads must not get one number\n"
      "        id = length(db.snapshots.table) + 1\n",
      "    id = length(db.snapshots.table) + 1\n    lock(db.lock_misc)\n    try\n"),
]
