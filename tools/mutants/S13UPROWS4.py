# ORIGINAL: S13UPROWS4's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
VA = "test/compile/test_analyse_variables_swipl.jl"
BC = "test/compile/test_body_code_swipl.jl"
SL = "test/core_lang/test_sync10121_slots.jl"
CO = "test/core_lang/test_s13up_checkout.jl"
TARGETS = [VA, BC, SL, CO]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # VA p10, BC "a variable only inside": each alternative takes slots of its own again
    m("SLOT-every-alternative-its-own-start", "src/pl-comp.jl",
      "        if !d.placed\n            p = nodes[d.parent + 1]\n",
      "        if true\n            p = nodes[d.parent + 1]\n", [VA, BC, SL]),
    # BC "the decompiler rebuilds the arithmetic instructions": emv(A) :- A = f(a), 3 < A loses its unification
    m("MARK-a-var0-is-no-access", "src/pl-comp.jl",
      "        if c == B_VAR0 || c == A_VAR0\n            max = add_bvar_access!(bits, 0, max)\n",
      "        if c == B_VAR0\n            max = add_bvar_access!(bits, 0, max)\n", [BC]),
    # CO files:tmp_directory_halt: the nested directories are tried once only, so some stay
    m("TMP-one-pass-over-the-directories", "src/os/pl-os.jl",
      '                dirs[i] = ""\n                progress = true\n',
      '                dirs[i] = ""\n                progress = false\n', [CO]),
]
