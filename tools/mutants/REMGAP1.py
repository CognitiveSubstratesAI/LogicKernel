# ORIGINAL: REMGAP1's mutant list — no swipl-devel counterpart.
# tools/mutants/REMGAP1.py — the mutation battery of REMGAP1 (pl-comp.c getVarDef and put_functor, src/pl-comp.jl; the comparison built-ins
# `<` `>` `=<` `>=` `=\=` `=:=` and the written-out members of the three function macros of pl-arith.c, src/pl-arith.jl; swipl-devel 18168e62).
# The format is tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once in `file`; each `old` below was counted with python3 -I on
# this tree), `new`, optional `equivalent` and `targets`. TARGETS (D-0238) are the new rows (test_remgap1.jl) and the OLDER tests that run the
# mutated code: the analysis, head/body code and decompile tests of test/compile/ and test/db/test_clause_variables.jl + test_clause_swipl.jl
# for getVarDef/put_functor; test_arith_swipl.jl (the function members, the comparison rows), test_arith_curfn_swipl.jl (atan/atan2 rows) and
# test_arith_vmi_swipl.jl + test_arith_preds_swipl.jl (comparisons) for pl-arith.jl. A row's `targets` lists the files that reach ITS code.
# If a comparison-predicate row survives, look first at whether the test rows reach pl_*2_va at all or the VM compiles `<` inline (a test gap,
# not a claim of equivalence: no row below is declared equivalent: each is killed by a named test row if the test is right).
# No loop condition is mutated (none sits in these functions). Written WITHOUT running Julia: the verdicts are for the battery.
TR = ["test/core_lang/test_remgap1.jl"]
CMP = [
    "test/core_lang/test_arith_swipl.jl",
    "test/core_lang/test_arith_vmi_swipl.jl",
    "test/core_lang/test_arith_preds_swipl.jl",
]
FN = ["test/core_lang/test_arith_swipl.jl", "test/core_lang/test_arith_curfn_swipl.jl"]
CMPL = [
    "test/compile/test_analyse_variables_swipl.jl",
    "test/compile/test_head_code_swipl.jl",
    "test/compile/test_body_code_swipl.jl",
    "test/compile/test_decompile.jl",
    "test/db/test_clause_variables.jl",
    "test/db/test_clause_swipl.jl",
]
TARGETS = TR + CMP + FN + CMPL
C = "src/pl-comp.jl"
A = "src/pl-arith.jl"

def cmp_row(name, what, new):
    return dict(id="RG1-%s %s compares as %s" % (name, name, new), file=A, targets=TR + CMP,
                old="compareNumbers(ld, A1, A2, %s) ? FTRUE : FFALSE" % what,
                new="compareNumbers(ld, A1, A2, %s) ? FTRUE : FFALSE" % new)

def fn_row(id_, old, new, targets=None):
    return dict(id=id_, file=A, targets=targets or TR + FN, old=old, new=new)

MUTANTS = [
    # ---- pl-arith.c lt, gt, leq, geq, neq, eq (PRED_IMPL): the comparison asked for
    cmp_row("LT", "LT", "LE"),
    cmp_row("GT", "GT", "GE"),
    cmp_row("LE", "LE", "LT"),
    cmp_row("GE", "GE", "GT"),
    cmp_row("NE", "NE", "EQ"),
    cmp_row("EQ", "EQ", "NE"),
    dict(id="RG1-CMP7 `<` answers the opposite way round", file=A, targets=TR + CMP,
         old="compareNumbers(ld, A1, A2, LT) ? FTRUE : FFALSE", new="compareNumbers(ld, A1, A2, LT) ? FFALSE : FTRUE"),
    dict(id="RG1-CMP8 `=:=` evaluates its operands the other way round", file=A, targets=TR + CMP,
         old="compareNumbers(ld, A1, A2, EQ) ? FTRUE : FFALSE", new="compareNumbers(ld, A2, A1, EQ) ? FTRUE : FFALSE"),
    dict(id="RG1-CMP9 `<` compares its operands the other way round (a < b becomes b < a; the error rows name the left operand first)", file=A,
         targets=TR + CMP,
         old="compareNumbers(ld, A1, A2, LT) ? FTRUE : FFALSE", new="compareNumbers(ld, A2, A1, LT) ? FTRUE : FFALSE"),
    # ---- UNAIRY_FLOAT_FUNCTION members: the libm function called (pl-arith.c ar_sin ... ar_erfc)
    fn_row("RG1-F1 sin calls cos", "r.f = _libm_sin(n1.f)", "r.f = _libm_cos(n1.f)"),
    fn_row("RG1-F2 cos calls sin", "r.f = _libm_cos(n1.f)", "r.f = _libm_sin(n1.f)"),
    fn_row("RG1-F3 tan calls sin", "r.f = _libm_tan(n1.f)", "r.f = _libm_sin(n1.f)"),
    fn_row("RG1-F4 atan calls tan", "r.f = _libm_atan(n1.f)", "r.f = _libm_tan(n1.f)"),
    fn_row("RG1-F5 exp calls log", "r.f = _libm_exp(n1.f)", "r.f = _libm_log(n1.f)"),
    fn_row("RG1-F6 sinh calls cosh", "r.f = _libm_sinh(n1.f)", "r.f = _libm_cosh(n1.f)"),
    fn_row("RG1-F7 cosh calls sinh", "r.f = _libm_cosh(n1.f)", "r.f = _libm_sinh(n1.f)"),
    fn_row("RG1-F8 tanh calls sinh", "r.f = _libm_tanh(n1.f)", "r.f = _libm_sinh(n1.f)"),
    fn_row("RG1-F9 asinh calls sinh", "r.f = _libm_asinh(n1.f)", "r.f = _libm_sinh(n1.f)"),
    fn_row("RG1-F10 acosh calls cosh", "r.f = _libm_acosh(n1.f)", "r.f = _libm_cosh(n1.f)"),
    fn_row("RG1-F11 atanh calls tanh", "r.f = _libm_atanh(n1.f)", "r.f = _libm_tanh(n1.f)"),
    fn_row("RG1-F12 erf calls erfc", "r.f = _libm_erf(n1.f)", "r.f = _libm_erfc(n1.f)"),
    fn_row("RG1-F13 erfc calls erf", "r.f = _libm_erfc(n1.f)", "r.f = _libm_erf(n1.f)"),
    # ---- BINAIRY_FLOAT_FUNCTION: atan2 (pl-arith.c ar_atan2)
    fn_row("RG1-F14 atan2 swaps its operands", "_libm_atan2(n1.f, n2.f)", "_libm_atan2(n2.f, n1.f)"),
    fn_row("RG1-F15 atan2 promotes only its first operand", "(promoteToFloatNumber(ld, n1) && promoteToFloatNumber(ld, n2)) || return false\n    r.f = _libm_atan2",
           "promoteToFloatNumber(ld, n1) || return false\n    r.f = _libm_atan2"),
    # ---- BINAIRY_INT_FUNCTION: \/, /\, xor (pl-arith.c ar_disjunct, ar_conjunct, ar_xor); the Julia source has two backslashes in "\\/" and "/\\"
    fn_row("RG1-I1 \\/ is a bitwise and (V_INTEGER)", "r.i = n1.i | n2.i", "r.i = n1.i & n2.i"),
    fn_row("RG1-I2 \\/ is a bitwise and (V_MPZ)", "r.mpz = n1.mpz | n2.mpz", "r.mpz = n1.mpz & n2.mpz"),
    fn_row("RG1-I3 /\\ is a bitwise or (V_INTEGER)", "r.i = n1.i & n2.i", "r.i = n1.i | n2.i"),
    fn_row("RG1-I4 /\\ is a bitwise or (V_MPZ)", "r.mpz = n1.mpz & n2.mpz", "r.mpz = n1.mpz | n2.mpz"),
    fn_row("RG1-I5 xor is a bitwise or (V_INTEGER)", "r.i = xor(n1.i, n2.i)", "r.i = n1.i | n2.i"),
    fn_row("RG1-I6 xor is a bitwise or (V_MPZ)", "r.mpz = xor(n1.mpz, n2.mpz)", "r.mpz = n1.mpz | n2.mpz"),
    fn_row("RG1-I7 \\/ names the right operand in its type error", r'"\\/", 2, "", ERR_AR_TYPE, mk_sym(T, :integer), n1)',
           r'"\\/", 2, "", ERR_AR_TYPE, mk_sym(T, :integer), n2)'),
    fn_row("RG1-I8 /\\ names the right operand in its type error", r'"/\\", 2, "", ERR_AR_TYPE, mk_sym(T, :integer), n1)',
           r'"/\\", 2, "", ERR_AR_TYPE, mk_sym(T, :integer), n2)'),
    fn_row("RG1-I9 xor names the right operand in its type error", '"xor", 2, "", ERR_AR_TYPE, mk_sym(T, :integer), n1)',
           '"xor", 2, "", ERR_AR_TYPE, mk_sym(T, :integer), n2)'),
    # ---- pl-comp.c getVarDef: the record of a slot's variable as first met (white-box rows pin each field)
    dict(id="RG1-V1 getVarDef gives the slot next to the one asked for", file=C, targets=TR + CMPL,
         old="VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)", new="VarDef(index + 1, -1, 1, UInt32(0), 0, nothing, 0, -1)"),
    dict(id="RG1-V2 getVarDef starts the offset at 0", file=C, targets=TR,
         old="VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)", new="VarDef(index, 0, 1, UInt32(0), 0, nothing, 0, -1)"),
    dict(id="RG1-V3 getVarDef counts no first occurrence (a void variable then has times 0, a singleton times 1)", file=C, targets=TR + CMPL,
         old="VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)", new="VarDef(index, -1, 0, UInt32(0), 0, nothing, 0, -1)"),
    dict(id="RG1-V4 getVarDef counts two first occurrences (no variable is void)", file=C, targets=TR + CMPL,
         old="VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)", new="VarDef(index, -1, 2, UInt32(0), 0, nothing, 0, -1)"),
    dict(id="RG1-V5 getVarDef sets a flag (VD_MAYBE_SINGLETON)", file=C, targets=TR + CMPL,
         old="VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)", new="VarDef(index, -1, 1, VD_MAYBE_SINGLETON, 0, nothing, 0, -1)"),
    dict(id="RG1-V6 getVarDef starts the =/2 goal's ordinal at 1", file=C, targets=TR + CMPL,
         old="VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)", new="VarDef(index, -1, 1, UInt32(0), 1, nothing, 0, -1)"),
    dict(id="RG1-V7 getVarDef starts with a name", file=C, targets=TR,
         old="VarDef(index, -1, 1, UInt32(0), 0, nothing, 0, -1)", new="VarDef(index, -1, 1, UInt32(0), 0, :_G, 0, -1)"),
    dict(id="RG1-V8 analyseVariables2! takes the record of the next slot", file=C, targets=TR + CMPL,
         old="vd = getVarDef(index)", new="vd = getVarDef(index + 1)"),
    # ---- pl-comp.c put_functor: the compound's functor word and arity unbound cells at the top of the global stack
    dict(id="RG1-P1 put_functor reserves one cell too many", file=C, targets=TR + CMPL,
         old="return _alloc_compound!(ld, f, arityFunctor(ld.functors, f))", new="return _alloc_compound!(ld, f, arityFunctor(ld.functors, f) + 1)"),
    dict(id="RG1-P2 put_functor reserves one cell too few", file=C, targets=TR + CMPL,
         old="return _alloc_compound!(ld, f, arityFunctor(ld.functors, f))", new="return _alloc_compound!(ld, f, arityFunctor(ld.functors, f) - 1)"),
    dict(id="RG1-P3 put_functor reserves the functor word only", file=C, targets=TR + CMPL,
         old="return _alloc_compound!(ld, f, arityFunctor(ld.functors, f))", new="return _alloc_compound!(ld, f, 0)"),
    dict(id="RG1-P4 put_functor returns the position of the next cell", file=C, targets=TR + CMPL,
         old="return _alloc_compound!(ld, f, arityFunctor(ld.functors, f))", new="return _alloc_compound!(ld, f, arityFunctor(ld.functors, f)) + 1"),
    dict(id="RG1-P5 the decompiler's compound is a list cell word, not a compound word", file=C, targets=TR + CMPL,
         old="a = put_functor(di.ld, f)\n    _dpush!(di, consPtr(a, TAG_COMPOUND | STG_GLOBAL))",
         new="a = put_functor(di.ld, f)\n    _dpush!(di, consPtr(a + 1, TAG_COMPOUND | STG_GLOBAL))"),
]
