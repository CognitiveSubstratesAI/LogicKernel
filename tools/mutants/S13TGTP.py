# ORIGINAL: the mutant list of S13TGTP, the engine repairs the first run of 11.1.0's test files asked for; no swipl-devel counterpart. Each id
# names the testset that kills it. NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13TGTP.py
OS = "test/files/test_sync1110_os.jl"
FLAGS = "test/core_lang/test_s13tgtn_flags_swipl.jl"
TARGETS = [OS, FLAGS]
FLAG = "src/os/pl-prologflag.jl"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13TGTP-1 setGCCode: `:false`, the Boolean, for the atom false (KILL tgo3)", FLAG,
      "    if k == sym_key(mk_sym(T, Symbol(\"false\")))                 # (`:false` is the Bool)\n        level = GC_CODE_FALSE\n",
      "    if k == sym_key(mk_sym(T, :false))\n        level = GC_CODE_FALSE\n", [OS, FLAGS]),
    m("S13TGTP-2 setGCCode: false is no value of the flag (KILL tgo3)", FLAG,
      "    if k == sym_key(mk_sym(T, Symbol(\"false\")))                 # (`:false` is the Bool)\n        level = GC_CODE_FALSE\n",
      "    if false\n        level = GC_CODE_FALSE\n", [OS, FLAGS]),
]
