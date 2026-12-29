# ORIGINAL: the mutant list of S13TGTPRIM (the red files of flags, strings and foreign libraries on the 11.1.0 line); no swipl-devel
# counterpart. Each id names the row that kills it. NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13TGTPRIM.py
BLOB = "test/core_lang/test_s13blobtxt_swipl.jl"
CI = "test/db/test_ci_flags_swipl.jl"
TARGETS = [BLOB, CI]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13TGTPRIM-1 bind_varnames reads the text of a blob (KILL row 34 of R1)", "src/pl-write.jl",
      "            if is_blob(name) || !atomIsAnyVarName(sym_text(name)) ",
      "            if !atomIsAnyVarName(sym_text(name)) ", [BLOB]),
    m("S13TGTPRIM-2 a blob is a variable name (KILL row 34 of R1)", "src/pl-write.jl",
      "            if is_blob(name) || !atomIsAnyVarName(sym_text(name)) ",
      "            if !is_blob(name) && !atomIsAnyVarName(sym_text(name)) ", [BLOB]),
    m("S13TGTPRIM-3 the fraction of variable clauses alone refuses an index (KILL e of the LK-ONLY testset)", "src/pl-index.jl",
      " > MAX_VAR_FRAC(conf) &&\n            Int(a.var_count) * a.size > clause_count\n",
      " > MAX_VAR_FRAC(conf)\n", [CI]),
    m("S13TGTPRIM-4 the fraction is not asked (KILL d of the LK-ONLY testset)", "src/pl-index.jl",
      "        if Float32(a.var_count) / Float32(a.size) > MAX_VAR_FRAC(conf) &&\n            Int(a.var_count) * a.size > clause_count\n",
      "        if Int(a.var_count) * a.size > clause_count\n", [CI]),
]
