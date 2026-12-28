# ORIGINAL: S13UPROWS10's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
DP = "test/core_lang/test_s13divproc_wb.jl"
MW = "test/core_lang/test_memberchk_wb.jl"
TARGETS = [DP, MW]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # DP "ddi_is_garbage: a clause a transaction erased": erased at `start` is garbage
    m("DDI-erased-at-start-kept", "src/pl-proc.jl",
      "    if erased > start\n        if erased >= GEN_TRANSACTION_BASE",
      "    if erased >= start\n        if erased >= GEN_TRANSACTION_BASE", [DP]),
    # MW "'$seek_list'/4": with an exception pending the signals stay and the walk goes on
    m("SIGNALS-exception-pending-fails", "src/pl-setup.jl",
      "    ld.exception_term != 0 && return 0              #",
      "    ld.exception_term != 0 && return -1              #", [MW]),
]
