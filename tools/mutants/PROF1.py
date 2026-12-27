# ORIGINAL: PROF1's mutant list, third piece (pl-prof.c free_relatives, prof_release_def and the module reference of profCall and
# freeProfileNode, lane F) — no swipl-devel counterpart.
# tools/mutants/PROF1.py — format: tools/mutate_drive.py's (as PROF1B.py): `id`, `file`, `old` (EXACTLY once in its file), `new`,
# `targets`, optional `equivalent`. NOT RUN YET: written edit-only on wip/prof1-port, nothing compiled; every `old` was counted exactly once
# with python3 -I against src/pl-prof.jl at the commit that holds the code. The KILL notes name the testsets of
# test/core_lang/test_prof1_release_swipl.jl (R) that must fail.
# TARGETS (audit D-0238): the mutated code is run by R, by test/core_lang/test_prof1_swipl.jl (resetProfiler reaches freeProfileData) and by
# test/core_lang/test_prof_swipl.jl (profCall, freeProfileData and '$prof_procedure_data'/8 under the swipl rows).
R = "test/core_lang/test_prof1_release_swipl.jl"
TP = "test/core_lang/test_prof_swipl.jl"
T1 = "test/core_lang/test_prof1_swipl.jl"
TARGETS = [R, T1, TP]
F = "src/pl-prof.jl"


def m(i, old, new, targets=TARGETS, equivalent=None, file=F):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


ACQ = "    acquireModulePtr(_query_gd(ld), _query_gd(ld).modules[def.module_])\n"
NOP = "    (def.flags & P_NOPROFILE) != 0 && return ld.profile.current\n"
FOREIGN = "        elseif nn.type != 0 && h isa Ptr{Cvoid}\n            release = (_query_gd(ld).profile.types[nn.type]::PL_prof_type_t).release\n            release == C_NULL || ccall(release, Cvoid, (Ptr{Cvoid},), h)\n        end\n"
GUARD = "        if nn.type == PROF_TYPE_DEFAULT && h isa Definition{T}\n"

MUTANTS = [
    m("PROF1R-free-relatives-keeps-chain (KILL free_relatives)",
      "    empty!(refs)\n    return nothing\n", "    return nothing\n"),
    m("PROF1R-free-relatives-first-only (KILL free_relatives: a chain of three)",
      "    empty!(refs)\n    return nothing\n",
      "    isempty(refs) || popfirst!(refs)\n    return nothing\n"),
    m("PROF1R-procedure-data-frees-before-unify (KILL t/k rows of test_prof_swipl.jl with callers: the list comes back nil)",
      "    rc = (\n        PL_unify_uint64(ld, PL__t0 + 1, sum.ticks % UInt64) &&\n",
      "    free_relatives(sum.callers)\n    rc = (\n        PL_unify_uint64(ld, PL__t0 + 1, sum.ticks % UInt64) &&\n"),
    m("PROF1R-procedure-data-no-free (EQUIVALENT: nothing reads the local summary after the unifications)",
      "    free_relatives(sum.callers)\n    free_relatives(sum.callees)\n\n    return rc ? FTRUE : FFALSE\n",
      "    return rc ? FTRUE : FFALSE\n",
      equivalent="`sum` is a local of pl_prof_procedure_data8_va and is not read after the unifications; the Vectors are the garbage collector's (src/pl-prof.jl, file-wide 5)"),
    m("PROF1R-release-def-nothing (KILL prof_release_def, freeProfileData)",
      "    releaseModule(gd, ld, gd.modules[def.module_])\n    return nothing\n", "    return nothing\n"),
    m("PROF1R-release-def-twice (KILL prof_release_def: 2 -> 1)",
      "    releaseModule(gd, ld, gd.modules[def.module_])\n    return nothing\n",
      "    releaseModule(gd, ld, gd.modules[def.module_])\n    releaseModule(gd, ld, gd.modules[def.module_])\n    return nothing\n"),
    m("PROF1R-release-def-user-module (KILL prof_release_def: the definition's own module is released)",
      "    releaseModule(gd, ld, gd.modules[def.module_])\n    return nothing\n",
      "    releaseModule(gd, ld, MODULE_user(gd))\n    return nothing\n"),
    m("PROF1R-profcall-no-acquire (KILL profCall: the reference count)",
      NOP + "\n" + ACQ, NOP + "\n"),
    m("PROF1R-profcall-acquire-twice (KILL profCall: the reference count)",
      ACQ, ACQ + ACQ),
    m("PROF1R-profcall-acquire-user (KILL profCall: a temporary module is counted)",
      ACQ, "    acquireModulePtr(_query_gd(ld), MODULE_user(_query_gd(ld)))\n"),
    m("PROF1R-profcall-acquire-before-noprofile (KILL profCall of a P_NOPROFILE definition)",
      NOP + "\n" + ACQ, ACQ + NOP + "\n"),
    m("PROF1R-profcall-acquire-after-call (EQUIVALENT: prof_call reads no module reference count)",
      ACQ + "\n    return prof_call(ld, def, PROF_TYPE_DEFAULT)\n",
      "    r = prof_call(ld, def, PROF_TYPE_DEFAULT)\n" + ACQ + "    return r\n",
      equivalent="prof_call (src/pl-prof.jl) reads and writes call nodes only, never `module_t.references`, so the order of the two statements is not observable"),
    m("PROF1R-free-node-no-release (KILL freeProfileNode: the child's reference stays)",
      GUARD, "        if false && h isa Definition{T}\n"),
    m("PROF1R-free-node-release-other-type (KILL freeProfileNode: a node of type 0 is not released, a default one is)",
      GUARD, "        if nn.type != PROF_TYPE_DEFAULT && h isa Definition{T}\n"),
    m("PROF1R-free-node-ignore-type (KILL freeProfileNode: the node of type 0)",
      GUARD, "        if h isa Definition{T}\n"),
    m("PROF1R-free-node-ignore-handle (KILL freeProfileNode: a child with no handle reaches prof_release_def)",
      GUARD, "        if nn.type == PROF_TYPE_DEFAULT\n"),
    m("PROF1R-free-node-release-parent (KILL freeProfileNode: each child's own module, not the freed node's)",
      "            prof_release_def(_query_gd(ld), ld, h)              # (*n->type->release)(n->handle)\n",
      "            ph = node.handle\n            ph isa Definition{T} && prof_release_def(_query_gd(ld), ld, ph)\n"),
    m("PROF1R-free-data-releases-roots (KILL freeProfileData: a root's reference is never released, as upstream)",
      "    while n != 0\n        nxt = (prof_node_at(ld, n)::call_node{T}).next\n        freeProfileNode(ld, n)\n",
      "    while n != 0\n        rn = prof_node_at(ld, n)::call_node{T}\n        nxt = rn.next\n"
      "        rh = rn.handle\n        rh isa Definition{T} && prof_release_def(_query_gd(ld), ld, rh)\n"
      "        freeProfileNode(ld, n)\n"),
    m("PROF1R-free-node-release-after-free (EQUIVALENT: the release reads the module of the definition, not the node)",
      "        h = nn.handle\n" + GUARD + "            prof_release_def(_query_gd(ld), ld, h)              # (*n->type->release)(n->handle)\n" + FOREIGN + "\n        freeProfileNode(ld, n)\n",
      "        h = nn.handle\n        freeProfileNode(ld, n)\n" + GUARD + "            prof_release_def(_query_gd(ld), ld, h)\n" + FOREIGN,
      equivalent="`h` is read before the subtree is freed and the release touches the definition's module only; freeProfileNode(ld, n) clears the node's slot, not the module (src/pl-prof.jl freeProfileNode)"),
]
