# ORIGINAL: the mutant list of S13S1104A3 (the fixes of swipl-devel 11.0.4: threads) - no swipl-devel counterpart.
# NOTHING was run when this list was written. The rows of 96e0943d3 and 821c07e15 are in tools/mutants/THRA23.py (their functions' list).
# Equivalent on x86, so no row: the fences of `acquire_def` and `predicates_in_use` (6e18e3242; a seq_cst store is a full barrier there).
#   tools/mutate.sh run tools/mutants/S13S1104A3.py
R = "test/core_lang/test_s13s1104a3_swipl.jl"
P1 = "test/core_lang/test_prof1_tail.jl"
G2 = "test/core_lang/test_s13up_gc2.jl"         # upstream's tests/GC/test_tmp_module_gc.pl
CO = "test/core_lang/test_s13up_checkout.jl"    # upstream's tests/core_lang/test_wrap_predicate.pl
UD = "test/db/test_s13up_db.jl"                 # upstream's tests/db/test_dbref.pl
U1 = "test/thread/test_s13up_thread1.jl"        # upstream's tests/thread/assert_abolish_race.pl
TARGETS = [R, P1, G2, CO, UD, U1]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13S1104A3-1 MonotonicTimeNS: the clock stands still (6e18e3242)", "src/os/pl-os.jl",
      "    return ts[][1] * 1000000000 + ts[][2]\nend", "    return 0\nend", [R]),
    m("S13S1104A3-2 pl_retractall: the `end` event comes after the predicate is released (488b4c5be)", "src/pl-proc.jl",
      "            rc = retractall_event(gd, ld, def, head, :end)  # rc",
      "            popPredicateAccess!(ld, def)\n            rc = retractall_event(gd, ld, def, head, :end)\n            pushPredicateAccessObj!(ld, gd, def)  # rc", [R]),
    m("S13S1104A3-3 moduleProcedureNoPin: a pin is trusted in a temporary module (1c713d277)", "src/pl-proc.jl",
      "            !(flags & PROC_PINNED != 0 && isPermanentModule(m))", "            !(flags & PROC_PINNED != 0)", [R]),
    m("S13S1104A3-4 protectProcedure: a pin is trusted in a temporary module (1c713d277)", "src/pl-proc.jl",
      "        if (@atomic proc.flags) & PROC_PINNED != 0 && isPermanentModule(m)\n", "        if (@atomic proc.flags) & PROC_PINNED != 0\n", [R]),
    m("S13S1104A3-5 assertDefinition_: a clause of the global definition stays its clause (e9b707454)", "src/pl-proc.jl",
      "        localiseClause(gd, ld, clause, def)\n", "        nothing\n", [R]),
    m("S13S1104A3-6 localiseClause: the global definition keeps the count (e9b707454)", "src/pl-proc.jl",
      "    counted && releaseDefinitionClause!(gd, odef, ld)\n", "", [R]),
    m("S13S1104A3-7 unallocDefinition: a thread's copy frees the shared events (1afc5c213)", "src/pl-proc.jl",
      "    if (def.flags & P_LOCALISED) == 0                   # bool owner", "    if true                                             # bool owner", [CO]),
    m("S13S1104A3-8 assertDefinition_: a clause of a thread's copy does not keep the copy (3e6d374f2)", "src/pl-proc.jl",
      "        elseif (clause.flags & CL_DEF_REF) == 0         # See (*******)\n", "        elseif false                                    # See (*******)\n", [UD]),
    m("S13S1104A3-9 destroyLocalDefinition: the owner stays (3e6d374f2)", "src/pl-wam.jl",
      "        ld0.shared = 0                                  # local", "        nothing                                         # local", [UD]),
    m("S13S1104A3-10 $get_clause_attribute: the predicate of a clause of an ended thread (3e6d374f2)", "src/pl-proc.jl",
      "        foreignLocalClause(gd, ld, clause)\n        return FFALSE\n", "        false\n        return FFALSE\n", [UD]),
    m("S13S1104A3-14 abolishProcedure: the definition is the one read before the lock (4c32dfac5)", "src/pl-proc.jl",
      "        def = proc.definition                               # another thread", "        nothing                                             # another thread", [U1]),
    m("S13S1104A3-11 destroyTemporaryModule: thread-local predicates stay (029dff8fd)", "src/pl-modul.jl",
      "soft ? AM_LOCAL | AM_UNPIN : AM_LOCAL)", "soft ? AM_UNPIN : 0x00)", [G2]),
    m("S13S1104A3-12 onlyOwnLocalDefinition: another thread's definition is not seen (029dff8fd)", "src/pl-thread.jl",
      "                d0[t - bs + 1] !== nothing && t != tid && return false\n", "", [G2]),
    m("S13S1104A3-13 localDefinition: an abolished predicate gets a local definition (029dff8fd)", "src/pl-wam.jl",
      "        (def.flags & P_THREAD_LOCAL) == 0 && return def\n        blk = (def.local_::local_definitions{D})",
      "        def.local_ === nothing && (def.local_ = new_ldef_vector(T))\n        blk = (def.local_::local_definitions{D})", [G2]),
    m("S13S1104A3-15 abolishThreadLocalProcedure: the listeners stay (029dff8fd with 969ea5d59)", "src/pl-proc.jl",
      "destroyOwnLocalDefinition(gd, ld, def, local_def)\n    events && clearEventsProcedure(ld, def)             # SYNC 11.0.4: 969ea5d59\n",
      "destroyOwnLocalDefinition(gd, ld, def, local_def)\n", [R]),
]
