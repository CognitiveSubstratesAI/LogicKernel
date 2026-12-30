# ORIGINAL: the mutant list of S13S1104RED1 (the red files of the first run at swipl-devel V11.0.4) - no swipl-devel counterpart.
#   tools/mutate.sh run tools/mutants/S13S1104RED1.py
TL = "test/core_lang/test_tabling_triech_swipl.jl"
R = "test/core_lang/test_s13s1104a_swipl.jl"
I12 = "test/core_lang/test_init12_swipl.jl"
CL = "test/library/test_s13plt_clib.jl"
TARGETS = [TL, R, I12, CL]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13S1104RED1-1 requestLocalSweep: no sweep is asked for (40ffd489f; LIM m01)", "src/pl-atom.jl",
      "        ld.atoms_local.units_due = true\n        raiseSignal(ld, SIG_ATOM_GC)                    # handled by agc_handler()\n",
      "", [TL]),
    m("S13S1104RED1-2 requestLocalSweep: agc_margin 0 does not turn the sweep off (40ffd489f; LIM m02)", "src/pl-atom.jl",
      "    if ld.atoms.margin != 0 && !ld.atoms_local.units_due\n        ld.atoms_local.units_due = true\n",
      "    if !ld.atoms_local.units_due\n        ld.atoms_local.units_due = true\n", [TL]),
    m("S13S1104RED1-3 findHome: --home asks the booted home for an ABI file (stream_keeps_fd of packages/clib/test_process.pl)", "src/pl-init.jl",
      "            rc = home == gd.defaults_home ? 1 : check_home(home, abi)\n", "            rc = check_home(home, abi)\n", [I12, CL]),
]
