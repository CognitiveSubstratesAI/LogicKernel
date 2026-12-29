# ORIGINAL: the mutant list of S13TGTLINT, module-level state on the 11.1.0 line: what the lint of globals names, and the two locks that are the
# database's - no swipl-devel counterpart. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13TGTLINT.py
TL = "test/test_lint_globals.jl"
TS = "test/core_lang/test_supgap1.jl"
TY = "test/library/test_yaml_events.jl"
TARGETS = [TL, TS, TY]
G = "tools/lint_globals.jl"
S = "src/pl-supervisor.jl"
Y = "packages/yaml/yaml4pl.jl"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13TGTLINT-M1 Julia's mark of an entry point is reported (KILL LogicKernel has no module-level mutable state)", G,
      '        n === Symbol("#__main_is_entrypoint__#") && v === true && continue\n', '', [TL]),
    m("S13TGTLINT-M2 the mark's name is exempt with any value (KILL Julia's mark of an entry point is exempt only as the Bool it is)", G,
      '"#__main_is_entrypoint__#") && v === true && continue', '"#__main_is_entrypoint__#") && continue', [TL]),
    m("S13TGTLINT-1 the declaration scan misses an indented const (KILL groups: the count of a group is compared with its list)", G,
      'r"^(?:[ \\t]*(?:const|global)', 'r"^(?:(?:const|global)', [TL]),
    m("S13TGTLINT-2 a documented lock keeps a second binding (KILL LogicKernel has no module-level mutable state)", "packages/clib/process.jl",
      "const ctty_mutex = ReentrantLock()\n", '"The lock."\nconst ctty_mutex = ReentrantLock()\n', [TL]),
    m("S13TGTLINT-3 installed_supervisor waits for no lock (KILL installed_supervisor: code and side table are of one supervisor)", S,
      "    lock(cd.supervisor_lock)                            # one is being stored: wait for its end\n    try\n"
      "        return _supervisor_fields(h)\n    finally\n        unlock(cd.supervisor_lock)\n    end\n",
      "    return _supervisor_fields(h)\n", [TS]),
    m("S13TGTLINT-4 yaml_emitter_at: no lock (KILL s13thin10: one thread at a time in the table of the emitters)", Y,
      "    lock(gd.yaml_emitters_lock)\n    try\n        return gd.yaml_emitters[bytes]\n    finally\n        unlock(gd.yaml_emitters_lock)\n    end\n",
      "    return gd.yaml_emitters[bytes]\n", [TY]),
]
