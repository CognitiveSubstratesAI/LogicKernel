# ORIGINAL: S13UPROWS8's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
KY = "test/core_lang/test_s13keys_swipl.jl"
TARGETS = [KY]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # KY table undef, row t_signal: a pending signal traps an undefined predicate again (pl-vmi.c depart_alerted)
    m("ALERT-no-trap", "src/pl-wam.jl",
      "        DEF = getProcDefinedDefinition(gd, ld, DEF) # see (*) above\n",
      "", [KY]),
    # KY table undef, row t_last_call: I_LCALL traps before it looks at the supervisor
    m("LCALL-no-trap", "src/pl-wam.jl",
      "    if !_impl_any_defined(DEF) && (DEF.flags & PROC_DEFINED) == 0\n        @SAVE_REGISTERS(QID)\n"
      "        DEF = getProcDefinedDefinition(gd, ld, DEF)\n        @LOAD_REGISTERS(QID)\n"
      "        ld.exception_term != 0 && @goto b_throw         # SYNC: 11.1.3 72d3b05e8: the autoloader raised\n"
      "    end\n    if (DEF.flags & P_TRANSPARENT) != 0",
      "    if (DEF.flags & P_TRANSPARENT) != 0", [KY]),
]
