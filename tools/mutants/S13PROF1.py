# ORIGINAL: S13PROF1's mutant list (the profiler hooks of garbageCollect, freePrologThread and PL_cleanup; pl-prof.c's foreign profile
# types) — no swipl-devel counterpart.
# tools/mutants/S13PROF1.py — format: tools/mutate_drive.py's (as PROF1.py): `id`, `file`, `old` (EXACTLY once in its file), `new`,
# `targets`, optional `equivalent`. NOT RUN YET: written edit-only on wip/s13-prof2, nothing compiled. The KILL notes name the testsets of
# test/core_lang/test_s13prof1_swipl.jl (S) that must fail.
# TARGETS (audit D-0238): S and, per mutated code, the other files that run it: the collector (GD), the thread exit (THR), the clean-up
# (HALT) and the call tree (TP, T1, R).
S = "test/core_lang/test_s13prof1_swipl.jl"
GD = "test/core_lang/test_gc_driver.jl"
THR = "test/core_lang/test_thr_t3_class_a_swipl.jl"
HALT = "test/core_lang/test_halt_swipl.jl"
TP = "test/core_lang/test_prof_swipl.jl"
T1 = "test/core_lang/test_prof1_swipl.jl"
R = "test/core_lang/test_prof1_release_swipl.jl"
TARGETS = [S, GD, THR, HALT, TP, T1, R]
GC = "src/pl-gcdriver.jl"
TH = "src/pl-thread.jl"
IN = "src/pl-init.jl"
PF = "src/pl-prof.jl"
INCL = "src/pl-incl.jl"


def m(i, file, old, new, targets, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


TGC, TTH, TIN, TPF = [S, GD], [S, THR], [S, HALT], [S, TP, T1, R]
CALL = "        prof_node = profCall(ld, prof_def)\n"
EXIT = "        profExit(ld, prof_node)                     # profiler adds the gained memory\n"

MUTANTS = [
    m("S13PROF1-gc-no-call (KILL a collection is a call: no '<recursive>' caller; garbageCollect calls and exits its node)",
      GC, CALL, "        prof_node = 0\n", TGC),
    m("S13PROF1-gc-call-always (KILL garbageCollect: a node while inactive)",
      GC, "    prof_def = if ld.profile.active != PROF_INACTIVE ", "    prof_def = if true ", TGC),
    m("S13PROF1-gc-no-exit (KILL garbageCollect calls and exits its node: the current node stays the collection's)",
      GC, EXIT, "        nothing\n", TGC),
    m("S13PROF1-thread-no-stop (KILL a thread that exits stops its profiler)",
      TH, "            stopProfiler(ld)\n        end\n    end\n    freeProfileData(ld)                                 # WITH_LD(ld) freeProfileData() (SYNC 11.0.4: 79a3eb92a)\n\n    cleanupLocalDefinitions(gd, ld)",
      "            nothing\n        end\n    end\n    freeProfileData(ld)                                 # WITH_LD(ld) freeProfileData() (SYNC 11.0.4: 79a3eb92a)\n\n    cleanupLocalDefinitions(gd, ld)", TTH),
    m("S13PROF1-thread-stop-unguarded (KILL the exit of a thread that is not profiled)",
      TH, "    if ld.profile.active != PROF_INACTIVE               # #ifdef O_PROFILE (pl-thread.c:783-790",
      "    if true                                             # #ifdef O_PROFILE (pl-thread.c:783-790", TTH),
    m("S13PROF1-cleanup-no-stop (KILL PL_cleanup stops the profile of another engine)",
      IN, "    stopProfiler(ld)                                    # #ifdef O_PROFILE",
      "                                                        # #ifdef O_PROFILE", TIN),
    m("S13PROF1-cleanup-no-reset (KILL PL_cleanup stops the profiler and frees the call tree)",
      IN, "        resetProfiler(ld)\n        stopped = exitPrologThreads!(gd, ld)", "        stopped = exitPrologThreads!(gd, ld)", TIN),
    m("S13PROF1-table-no-default (KILL PL_register_profile_type: the first slot is the default type)",
      INCL, "        C_NULL, C_NULL, C_NULL, C_NULL, true, PROFTYPE_MAGIC\n", "        C_NULL, C_NULL, C_NULL, C_NULL, true, 0\n", TPF),
    m("S13PROF1-register-twice (KILL PL_register_profile_type registers once)",
      PF, "        types[i] === type && return true\n", "        types[i] === type && break\n", [S]),
    m("S13PROF1-register-no-magic (KILL PL_register_profile_type registers once; a registered type's unify)",
      PF, "            type.magic = PROFTYPE_MAGIC\n", "", [S]),
    m("S13PROF1-register-full-true (KILL 10 slots: the eleventh type is an assertion error)",
      PF, "    @assert false \"PL_register_profile_type: more than $MAX_PROF_TYPES profile types\"\n    return false\n",
      "    return true\n", [S]),
    m("S13PROF1-prof-call-default-type (KILL a registered type's unify: the node's type is the foreign one)",
      PF, "    return prof_call(ld, handle, i)\n", "    return prof_call(ld, handle, PROF_TYPE_DEFAULT)\n", [S]),
    m("S13PROF1-prof-call-no-reuse (KILL a type never registered keeps one place)",
      PF, "    i = findfirst(ty -> ty === type, types)\n", "    i = nothing\n", [S]),
    m("S13PROF1-prof-exit-no-guard (KILL PL_prof_exit: a freed node is ignored)",
      PF, "    n = prof_node_at(ld, node)\n    n === nothing && return nothing\n    profResumeParent(ld, n.parent)\n",
      "    n = prof_node_at(ld, node)\n    profResumeParent(ld, n.parent)\n", [S]),
    m("S13PROF1-prof-exit-stays (KILL PL_prof_exit returns to the parent)",
      PF, "    n = prof_node_at(ld, node)\n    n === nothing && return nothing\n    profResumeParent(ld, n.parent)\n",
      "    n = prof_node_at(ld, node)\n    n === nothing && return nothing\n    profResumeParent(ld, node)\n", [S]),
    m("S13PROF1-unify-node-ignores-magic (KILL a type never registered is written as an integer)",
      PF, "    if (gd.profile.types[n.type]::PL_prof_type_t).magic == PROFTYPE_MAGIC\n", "    if true\n", TPF),
    m("S13PROF1-unify-foreign-pointer (KILL a registered type's unify is called)",
      PF, "    return ccall(ty.unify, Bool, (term_t, Ptr{Cvoid}), t, n.handle::Ptr{Cvoid})\n",
      "    return PL_unify_pointer(ld, t, UInt(n.handle::Ptr{Cvoid}) % Int)\n", [S]),
    m("S13PROF1-get-handle-no-foreign (KILL a registered type's get is called)",
      PF, "        elseif ty.get != C_NULL\n", "        elseif false\n", TPF),
    m("S13PROF1-release-skipped (KILL the release of a child's handle)",
      PF, "            release == C_NULL || ccall(release, Cvoid, (Ptr{Cvoid},), h)\n", "            nothing\n", TPF),
    m("S13PROF1-ref-null-not-spontaneous (KILL the handles 0 and 1: <spontaneous>)",
      PF, "    handle == C_NULL && return PROF_REF_SPONTANEOUS\n", "", [S]),
    m("S13PROF1-ref-one-not-recursive (KILL the handles 0 and 1: <recursive>)",
      PF, "    return handle == Ptr{Cvoid}(1) ? PROF_REF_RECURSIVE : PROF_REF_DEF\n", "    return PROF_REF_DEF\n", [S]),
    m("S13PROF1-redo-signed (KILL t4: the redo count without ports is an unsigned number)",
      PF, "PL_unify_uint64(ld, PL__t0 + 3, (n.exits + n.fails - n.calls) % UInt64)",
      "PL_unify_int64(ld, PL__t0 + 3, n.exits + n.fails - n.calls)", [S]),
    m("S13PROF1-activate-not-called (KILL activateProfiler calls the `activate` function of each registered profile type)",
      PF, '            ccall(ty.activate, Cvoid, (Bool,), active != PROF_INACTIVE)\n', "            nothing\n", [S]),
    m("S13PROF1-activate-always-true (KILL the same testset: the second call says false)",
      PF, '            ccall(ty.activate, Cvoid, (Bool,), active != PROF_INACTIVE)\n', '            ccall(ty.activate, Cvoid, (Bool,), true)\n', [S]),
]
