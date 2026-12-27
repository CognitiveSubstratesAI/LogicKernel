# ORIGINAL: TAIL5's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/TAIL5.py - the mutation battery of pl-flag.c `freeFlagSymbol` (src/pl-flag.jl) and the loop of `cleanupFlags` that calls it.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. Nothing was compiled or run: the verdicts are the battery's. Every `old` was counted to occur
# exactly once in its file (python3 -I).
# TARGETS (audit D-0238): `freeFlagSymbol` is reached by `cleanupFlags` only, and `cleanupFlags` is reached by test_tail5.jl and by the
# flag tests (test/db/test_flag_swipl.jl, the "LK-ONLY: initFlags, cleanupFlags, freeFlagValue ..." testset); both files are targets.
# EQUIVALENT rows: `freeFlagValue` (src/pl-flag.jl:57) has an empty body (no atom GC: `PL_unregister_atom` has nothing to give back),
# so a call of it, and the key `cleanupFlags` passes (`name` is `(void)` upstream), cannot be told from outside; the rows say so.
# NOT MUTATED: the loop of `cleanupFlags` (its condition is the iteration of the Dict).
T = ["test/core_lang/test_tail5.jl", "test/db/test_flag_swipl.jl"]
TARGETS = T
FL = "src/pl-flag.jl"

CALL = "    freeFlagValue(f)                                    # freeFlagValue(f); freeHeap(f, sizeof(*f)) is the GC's\n"
LOOP = "        freeFlagSymbol(k, f)\n"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # freeFlagSymbol
    m("TAIL5-fs-call-dropped", FL, CALL, "    nothing\n",
      equivalent="src/pl-flag.jl:57 freeFlagValue has an empty body (no atom GC), so skipping the call alters nothing observable"),
    m("TAIL5-fs-clears-integer", FL, CALL, CALL + "    f.i = Int64(0)\n"),
    m("TAIL5-fs-clears-float", FL, CALL, CALL + "    f.f = 0.0\n"),
    m("TAIL5-fs-resets-type", FL, CALL, CALL + "    f.type = FLG_INTEGER\n"),
    m("TAIL5-fs-clears-key", FL, CALL, CALL + "    f.key = UInt64(0)\n"),
    m("TAIL5-fs-clears-atom", FL, CALL, CALL + "    f.a = mk_sym(T, :none)\n"),
    # cleanupFlags: the call and what surrounds it
    m("TAIL5-cl-hook-dropped", FL, LOOP, "        nothing\n",
      equivalent="src/pl-flag.jl:27 freeFlagSymbol only calls the empty freeFlagValue (src/pl-flag.jl:57): the hook leaves the flag as it was"),
    m("TAIL5-cl-hook-other-key", FL, LOOP, "        freeFlagSymbol(UInt64(0), f)\n",
      equivalent="src/pl-flag.jl:27 freeFlagSymbol does not read `name` (the C's is `(void)name` too)"),
    m("TAIL5-cl-hook-then-clears-integer", FL, LOOP, LOOP + "        f.i = Int64(0)\n"),
    m("TAIL5-cl-hook-then-resets-type", FL, LOOP, LOOP + "        f.type = FLG_ATOM\n"),
    m("TAIL5-cl-table-kept", FL, "    empty!(gd.flags_table)                              # GD->flags.table = NULL\n", "    nothing\n"),
]
