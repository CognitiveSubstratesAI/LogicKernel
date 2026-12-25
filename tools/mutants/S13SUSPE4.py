# ORIGINAL: S13SUSPE4's mutant list — the repairs found by reading the engine sources against the C; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
T = "test/core_lang/test_s13suspe4_wb.jl"
TARGETS = [T]


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13SUSPE4-E1 a finished thread keeps its exit listeners (KILL 'give their atoms back')", "src/pl-setup.jl",
      "        destroy_event_list!(gd, ld, event_location{T}(PLEV_THIS_THREAD_EXIT, nothing))\n", "        nothing\n"),
    m("S13SUSPE4-E2 the function table is pushed to with no lock (KILL 'the writer waits')", "src/pl-event.jl",
      "    PL_LOCK(gd, L_EVHOOK)                       # the vector is the database's: two threads may register at once\n    index = try\n        length(push!(gd.event_hook.functions, event_function(func, closure)))\n    finally\n        PL_UNLOCK(gd, L_EVHOOK)\n    end\n",
      "    index = length(push!(gd.event_hook.functions, event_function(func, closure)))\n"),
    m("S13SUSPE4-E3 the function table is read with no lock (KILL 'the reader waits')", "src/pl-event.jl",
      "    PL_LOCK(gd, L_EVHOOK)\n    try\n        return gd.event_hook.functions[i]\n    finally\n        PL_UNLOCK(gd, L_EVHOOK)\n    end\n",
      "    return gd.event_hook.functions[i]\n"),
]
