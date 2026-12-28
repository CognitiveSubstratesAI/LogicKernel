# ORIGINAL: the mutant list of S13SYNC, the changes of 10.1.20 to 11.1.0 found by reading every upstream commit (the compiler, the VM, the
# clause index, the collectors, arithmetic, the profiler) - no swipl-devel counterpart. NOTHING was run when this list was written. Each id
# names the row of test/core_lang/test_s13sync.jl that kills it.
#   tools/mutate.sh run tools/mutants/S13SYNC.py
T = "test/core_lang/test_s13sync.jl"
P = "test/core_lang/test_prof_swipl.jl"
D = "test/core_lang/test_s13divprof1_swipl.jl"
C = "test/library/test_s13cproc_swipl.jl"
TARGETS = [T, P, D, C]


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


F = "src/pl-prof.jl"
MUTANTS = [
    m("S13SYNC-P1 the clock is not read before the undo (KILL pm1, pm3)", "src/pl-wam.jl",
      "        ld.profile.active != PROF_INACTIVE && profBacktrack(ld)\n", ""),
    m("S13SYNC-P2 what backtracking discards goes to the current node (KILL pm1, pm3)", F,
      "    prof_mem_charge(ld, ld.profile.current, cp_node)\n", "    prof_mem_charge(ld, ld.profile.current, ld.profile.current)\n"),
    m("S13SYNC-P3 the clock leaves out what the collector reclaimed (KILL pm6)", F,
      "        p.profile.mem.gc_reclaimed +=\n            p.gc.stats.totals.global_gained - p.profile.mem.gc_start\n", ""),
    m("S13SYNC-P4 a nested node's memory is not taken from the siblings (KILL pm9)", F,
      "        sum.sibling_mem = sub_prof_mem(sum.sibling_mem, n.mem)\n", ""),
    m("S13SYNC-P5 a second walk adds to the first (KILL pm9)", F,
      "    root.sibling_mem = prof_mem()\n", ""),
    m("S13SYNC-P6 the index outlives a new node (KILL pm9)", F,
      "    idx !== nothing && idx.nodes == ld.profile.nodes && return idx\n", "    idx !== nothing && return idx\n"),
    m("S13SYNC-P7 a node is not left: every later node of its handle counts as nested (KILL pm9)", F,
      "                h.depth -= 1\n", ""),
    m("S13SYNC-P8 the discarded memory is not listed for a relative (KILL pm4)", F,
      "            ld, a, r.mem.allocated, r.sibling_mem.allocated, r.mem.discarded,\n", "            ld, a, r.mem.allocated, r.sibling_mem.allocated, 0,\n", [T, P]),
    m("S13SYNC-P9 '$prof_procedures' stops at the first handle (KILL pm5)", F,
      "        h = h.next\n", "        h = nothing\n"),
    m("S13SYNC-P10 reset_profiler keeps the memory totals (KILL pm7)", F,
      "    ld.profile.mem = ld_profile_mem()                   # memset(&LD->profile.mem, 0, ..)\n", ""),
    m("S13SYNC-E1 a query retried in its own frame keeps the environment of its caller (KILL ef1)", "src/pl-wam.jl",
      "        ld.environment_frame = FR                   # shallow backtracking keeps it (SYNC: 10.1.21 e285ef049)\n", ""),
    m("S13SYNC-C1 the terminal of a child that ended is not repaired (KILL a child adopts the terminal)", "packages/clib/process.jl",
      "    ctty === nothing || PL_restore_ctty(ctty)\n", "", [C]),
    m("S13SYNC-C2 the state stays in the list (KILL a child adopts the terminal)", "packages/clib/process.jl",
      "            deleteat!(ctty_children, i)\n", "", [C]),
    m("S13SYNC-U1 the first goal after an undo sees the database of before it (KILL un1)", "src/pl-wam.jl",
      "        setGenerationFrame(gd, ld, FR)              # see the database as the undo left it (SYNC: 11.1.0 af9e2e7e)\n", ""),
    m("S13SYNC-G1 the collector resets the variable of rational/1 (KILL gr1)", "src/pl-gcwalk.jl",
      "op == I_INTEGER || op == I_RATIONAL ||", "op == I_INTEGER ||"),
    m("S13SYNC-G2 the collector resets the variable rounding mode (KILL gr2)", "src/pl-gcwalk.jl",
      "op == I_SHIFTCP || op == A_ROUNDTOWARDS_V\n", "op == I_SHIFTCP\n"),
    m("S13SYNC-G3 a continuation's environment leaves out the variable of rational/1 (KILL gw)", "src/pl-gc.jl",
      "op == I_INTEGER || op == I_RATIONAL ||", "op == I_INTEGER ||"),
    m("S13SYNC-G4 a continuation's environment leaves out the variable rounding mode (KILL gw)", "src/pl-gc.jl",
      "op == I_SHIFTCP || op == A_ROUNDTOWARDS_V ||\n", "op == I_SHIFTCP ||\n"),
]
