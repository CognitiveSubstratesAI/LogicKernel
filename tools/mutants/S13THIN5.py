# ORIGINAL: the mutant list of S13THIN5, branches that lacked in the big functions - no swipl-devel counterpart. NOTHING was run when this
# list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN5.py
TH = "test/library/test_s13thin5_swipl.jl"
EU = "test/files/test_expand_user_swipl.jl"
TARGETS = [TH, EU]
E = "src/pl-error.jl"
C = "src/pl-comp.jl"
W = "src/pl-wam.jl"
RW = " (KILL S13THIN5: the rows == swipl 11.1.0, through a program)"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13THIN5-1 PL_error: a failed file operation raises with fileerrors off" + RW, E,
      "    truePrologFlag(ld, PLFLAG_FILEERRORS) || return false       # pl-error.c:128\n", "", [TH, EU]),
    m("S13THIN5-2 compileSubClause: call() does not compile" + RW, C,
      "I_CALLN, (ar - 1) % code) ", "I_CALLN, code(ar - 1)) ", [TH]),
    m("S13THIN5-3 decompileBodyIter: call() is not shown" + RW, C,
      "codes[di.pc] % Int : 0 ", "Int(codes[di.pc]) : 0 ", [TH]),
    m("S13THIN5-4 I_CALLN: call() does not run" + RW, W,
      "    mc_callargs = PCc[PC] % Int ", "    mc_callargs = Int(PCc[PC]) ", [TH]),
]
