# S13CIFIX19's mutant list: a clause search counts the erased clauses it skips (pl-inline.h visibleClauseCNT); the message of a failed
# dlopen is kept for PL_dlerror.
I = "src/pl-index.jl"
L = "src/pl-load.jl"
COUNT = [
    "test/core_lang/test_cgc_consider_swipl.jl",
    "test/core_lang/test_s13gct8_swipl.jl",
    "test/core_lang/test_s13clgchost_wb.jl",
    "test/core_lang/test_thr_a19_swipl.jl",
    "test/db/test_index_context.jl",
]
DL = ["test/foreign/test_s13cifix14_wb.jl", "test/db/test_loadgap1_swipl.jl"]
TARGETS = COUNT + DL

MUTANTS = [
    dict(id="S13CIFIX19-1 a search does not count a clause it skips (KILL cgc_consider: a clause search adds; gct8: space factor 0)",
         file=I, targets=COUNT, old="    ctx.erased_skipped += 1 ", new="    ctx.erased_skipped += 0 "),
    dict(id="S13CIFIX19-2 the search's count does not reach the thread (KILL cgc_consider: a clause search adds)",
         file=I, targets=COUNT, old="    ld.clauses_erased_skipped += ctx.erased_skipped\n", new=""),
    dict(id="S13CIFIX19-3 the search's count is added again by the next search (KILL cgc_consider: counted once)",
         file=I, targets=COUNT, old="    ctx.erased_skipped = 0\n    ctx.active = false\n", new="    ctx.active = false\n"),
    dict(id="S13CIFIX19-4 PL_dlopen keeps no message (KILL cifix14: the message of a failed dlopen)",
         file=L, targets=DL, old="file, flags)\n        _dlerror_keep(buf)\n", new="file, flags)\n"),
    dict(id="S13CIFIX19-5 a dlsym that succeeds leaves the old message (KILL cifix14: the last row)",
         file=L, targets=DL, old="handle, symbol)\n        _dlerror_keep(buf)\n", new="handle, symbol)\n"),
]
