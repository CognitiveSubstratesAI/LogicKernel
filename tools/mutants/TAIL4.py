# ORIGINAL: TAIL4's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/TAIL4.py - the mutation battery of the seven names TAIL4 wrote: pl-funct.c `FUNCTOR`, pl-termwalk.c
# `ac_clearTermAgenda`, pl-prof.c `prof_clear_environments` and `prof_clear_choicepoints`, pl-tabling.c `sdg_init`,
# pl-variant.c `add_node_buffer`, pl-rec.c `markAtomsRecord`.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. Nothing was compiled or run: the verdicts are the battery's. Every `old` was counted to occur
# exactly once in its file (python3 -I).
# TARGETS (audit D-0238): the six names other than `add_node_buffer` have no caller in the kernel, so the only test that reaches them
# is test_tail4.jl. `add_node_buffer` is called by `vt_node_id` and `var_id`, which every variant check runs; see T below.
# NOT MUTATED: the loops of `ac_clearTermAgenda`, `prof_clear_environments` and `prof_clear_choicepoints` (a loop condition).
# MARK-MOVE3 added pl-prof.c `prof_clear_stacks` (3 rows, TAIL4-ps-*; no caller, so TARGETS is test_tail4.jl); the verdicts of those rows are the battery's.
T = ["test/core_lang/test_tail4.jl"]
# `add_node_buffer` is a plain append, and its testset in test_tail4.jl asks the append itself, its answer, its order and the number its caller
# `vt_node_id` reads off it: a fault there is seen by that file. Until S13MUT10 the row TAIL4-nb-push also named the 37 files that run the cell
# walk of pl-variant.jl (the list CELLS of tools/mutants/TAB8.py, whose rows change the walk): that run without a fault did not end in the
# job's 100 minutes, so 20 rows had no verdict.
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
F = "src/pl-funct.jl"
W = "src/pl-termwalk.jl"
P = "src/pl-prof.jl"
S = "src/pl-tabling.jl"
VA = "src/pl-variant.jl"
R = "src/pl-rec.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # FUNCTOR
    m("TAIL4-fn-swap", F, "(Int(n), Int(a))     # { n, a }", "(Int(a), Int(n))     # { n, a }"),
    # ac_clearTermAgenda
    m("TAIL4-ac-nowork", W, "        a.work = pop!(a.stack)\n    end\n    return nothing\nend\n\n# ── the LR agenda on CELLS",
      "        pop!(a.stack)\n    end\n    return nothing\nend\n\n# ── the LR agenda on CELLS"),
    # prof_clear_environments
    m("TAIL4-pe-null", P, "    fr == 0 && return 0\n    while true\n        f = ld.frames[fr]\n",
      "    fr == 0 && return 1\n    while true\n        f = ld.frames[fr]\n"),
    m("TAIL4-pe-marked", P, "(f.flags & UInt32(FR_MARKED)) != 0 && return 0\n        f.flags |= UInt32(FR_MARKED)",
      "(f.flags & UInt32(FR_MARKED)) == 0 && return 0\n        f.flags |= UInt32(FR_MARKED)"),
    m("TAIL4-pe-nomark", P, "        f.flags |= UInt32(FR_MARKED)\n        f.prof_node = 0",
      "        f.flags |= UInt32(0)\n        f.prof_node = 0"),
    m("TAIL4-pe-node", P, "        f.prof_node = 0                                 # fr->prof_node = NULL\n", ""),
    m("TAIL4-pe-top", P, "f.parent != 0 || return queryOfFrame(ld, fr)", "f.parent == 0 || return queryOfFrame(ld, fr)"),
    m("TAIL4-pe-query", P, "f.parent != 0 || return queryOfFrame(ld, fr)", "f.parent != 0 || return 0"),
    # prof_clear_choicepoints
    m("TAIL4-pc-frame", P, "        prof_clear_environments(ld, c.frame)\n", "        prof_clear_environments(ld, c.parent)\n"),
    m("TAIL4-pc-next", P, "        ch = c.parent\n    end\n    return nothing", "        ch = 0\n    end\n    return nothing"),
    # prof_clear_stacks
    m("TAIL4-ps-null", P, "    while fr != 0\n        qf = prof_clear_environments(ld, fr)", "    while fr == 0\n        qf = prof_clear_environments(ld, fr)"),
    m("TAIL4-ps-choices", P, "        prof_clear_choicepoints(ld, ch)\n        q = ld.queries[qf]", "        q = ld.queries[qf]"),
    m("TAIL4-ps-frame", P, "        qf = prof_clear_environments(ld, fr)\n        qf == 0", "        qf = prof_clear_environments(ld, ch)\n        qf == 0"),
    # sdg_init
    m("TAIL4-sdg-guard", S, "if st.dependency5 == 0 ", "if st.dependency5 != 0 "),
    m("TAIL4-sdg-name", S, "Symbol(SDG_ATOM_NAMES[i])", "Symbol(SDG_ATOM_NAMES[1])"),
    m("TAIL4-sdg-table", S, "st.table5 = lookupFunctorDef(ld.functors, new_atom(:table), 5)",
      "st.table5 = lookupFunctorDef(ld.functors, new_atom(:table), 4)"),
    m("TAIL4-sdg-edge", S, "st.edge4 = lookupFunctorDef(ld.functors, new_atom(:edge), 4)",
      "st.edge4 = lookupFunctorDef(ld.functors, new_atom(:scc), 4)"),
    m("TAIL4-sdg-scc", S, "st.scc3 = lookupFunctorDef(ld.functors, new_atom(:scc), 3)",
      "st.scc3 = lookupFunctorDef(ld.functors, new_atom(:scc), 2)"),
    # add_node_buffer
    m("TAIL4-nb-push", VA, "    push!(b, obj)  ", "    pushfirst!(b, obj)  "),
    m("TAIL4-nb-ret", VA, "    return true\nend\n\n# PORT: pl-variant.c term_id as vt_node_id",
      "    return false\nend\n\n# PORT: pl-variant.c term_id as vt_node_id"),
    # markAtomsRecord
    m("TAIL4-mr-noop", R, "    scanAtomsRecord(ld, record, markAtom)               # ci.version_map",
      "    scanAtomsRecord(ld, record, w -> nothing)           # ci.version_map"),
]
