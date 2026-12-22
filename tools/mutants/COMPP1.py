# ORIGINAL: COMP-P1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/COMPP1.py - the mutation battery of clauseBodyContext (pl-comp.c:5634 at swipl-devel 18168e629eab, src/pl-comp.jl),
# its reader '$get_clause_attribute'(Ref, module, M) (pl-proc.c:4001, src/pl-proc.jl), and the MOD3a code it reads: compileClause's
# P_MFCONTEXT / CL_BODY_CONTEXT / I_CONTEXT lines and the decompiler's `_decompile_context!` (src/pl-comp.jl). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names the rows of
# test/core_lang/test_comp_p1_swipl.jl (bcNN; wb = its white-box testset) EXPECTED to fail: nothing was compiled or run, the
# verdicts are the battery's. Every `old` was counted to occur exactly once in its file (mutchk.py).
# No mutant removes `PC = stepPC(PC)` or moves the walk's start: the first loops forever, the second is equivalent on a head of
# one two-word instruction (both tell nothing).
# TARGETS (audit D-0238): clauseBodyContext is reached only through '$get_clause_attribute'/3's `module` branch: the step's file and
# test/db/test_nth_clause_swipl.jl (its module row); test_cont_run_swipl.jl calls the same foreign predicate (`predicate`). The MOD3a
# mutants reach every rule compiled across modules and every clause/3 on one: the module tests of MOD3a are added for them.
T = [
    "test/core_lang/test_comp_p1_swipl.jl",
    "test/db/test_nth_clause_swipl.jl",
    "test/core_lang/test_cont_run_swipl.jl",
]
MOD3A = T + [
    "test/core_lang/test_colon_body_swipl.jl",
    "test/core_lang/test_context_module_swipl.jl",
]
CBC = T + ["test/core_lang/test_comp3_swipl.jl"]   # clauseBodyContext is also called by COMP3's c05 (D-0238; COMP3's second copy was deleted, COMP8)
TARGETS = MOD3A + ["test/core_lang/test_comp3_swipl.jl"]   # the baseline's (mutate_ci.py plan reads TARGETS): the union
C = "src/pl-comp.jl"
P = "src/pl-proc.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


FLAG = "    if (clause.flags & CL_BODY_CONTEXT) != 0                # ison(cl, CL_BODY_CONTEXT)\n"
FOUND = "            op == I_CONTEXT && return Int(PC.codes[PC.pc + 1])  # code2ptr(Module, PC[1])\n"
EXITS = "            if op == I_EXIT || op == I_EXITFACT\n"
ERR = "                error(\"clauseBodyContext: CL_BODY_CONTEXT clause without I_CONTEXT\")  # assert(0)\n"
PRED = "    return Int(clause.predicate.module_)                    # cl->predicate->module\n"
READ = "        return if PL_unify_atom(ld, value, gd.modules[clauseBodyContext(gd, clause)].atom)\n"
MF = (
    "        if (sdef.flags & P_MFCONTEXT) == 0 &&\n"
    "            (m.index != sdef.module_ || (proc.definition.flags & P_MULTIFILE) != 0)\n"
)
SETMF = "            sdef.flags |= P_MFCONTEXT                          # set(def, P_MFCONTEXT)\n"
ISMF = "        if (sdef.flags & P_MFCONTEXT) != 0\n            flags |= CL_BODY_CONTEXT"
SETCL = "            flags |= CL_BODY_CONTEXT                           # set(&clause, CL_BODY_CONTEXT)\n"
OUT = "            Output_1!(ci, I_CONTEXT, code(m.index))            # ptr2code(ci->module)\n"
DC_TEST = "    fetchop(_query_gd(ld), clause.codes, pc) == I_CONTEXT || return pc\n"
DC_MOD = "    context = (ld.GD::PL_global_data{T}).modules[Int(clause.codes[pc + 1])]\n"
DC_RET = "    _PL_get_arg(ld, 2, body, body)\n    return pc + 2\nend\n"

MUTANTS = [
    # ---- clauseBodyContext (src/pl-comp.jl)
    m("COMPP1-flag-negated (KILL bc01 bc05 wb)", C, FLAG, FLAG.replace("!= 0 ", "== 0 "), CBC),
    m("COMPP1-flag-wrong-bit (KILL bc01 wb)", C, FLAG, FLAG.replace("clause.flags & CL_BODY_CONTEXT", "clause.flags & UNIT_CLAUSE"), CBC),
    m("COMPP1-flag-ignored (KILL bc03 bc05 wb)", C, FLAG, "    if true\n", CBC),
    m("COMPP1-flag-never (KILL bc01 bc09 wb)", C, FLAG, "    if false\n", CBC),
    m("COMPP1-operand-is-opcode (KILL bc01 wb)", C, FOUND, FOUND.replace("PC.pc + 1]", "PC.pc]"), CBC),
    m("COMPP1-operand-plus-one (KILL bc01 wb)", C, FOUND, FOUND.replace("return Int(PC.codes[PC.pc + 1])", "return Int(PC.codes[PC.pc + 1]) + 1"), CBC),
    m("COMPP1-match-enter (KILL bc01 wb)", C, FOUND, FOUND.replace("op == I_CONTEXT", "op == I_ENTER"), CBC),
    m("COMPP1-no-match (KILL bc01 wb)", C, FOUND, "            op == I_CONTEXT && nothing\n", CBC),
    m("COMPP1-exit-only-fact (KILL wb: bc05 with the flag)", C, EXITS, "            if op == I_EXITFACT\n", CBC),
    m("COMPP1-exit-only-rule (KILL wb: bc03 with the flag)", C, EXITS, "            if op == I_EXIT\n", CBC),
    m("COMPP1-no-error-pred (KILL wb)", C, ERR, "                return Int(clause.predicate.module_)\n", CBC),
    m("COMPP1-pred-is-user (KILL bc03 bc05 wb)", C, PRED, "    return 1\n", CBC),
    m("COMPP1-pred-plus-one (KILL bc03 bc05 wb)", C, PRED, "    return Int(clause.predicate.module_) + 1\n", CBC),
    # ---- '$get_clause_attribute'(module) (src/pl-proc.jl)
    m("COMPP1-attr-predicate-module (KILL bc01 bc04 bc13 bc16 nth module row)", P, READ,
      READ.replace("clauseBodyContext(clause)", "clause.predicate.module_")),
    m("COMPP1-attr-always-true (KILL bc15)", P, READ + "            FTRUE\n        else\n            FFALSE\n",
      READ + "            FTRUE\n        else\n            FTRUE\n"),
    m("COMPP1-attr-key (KILL bc01-bc16 nth module row)", P,
      "    elseif k == sym_key(mk_sym(T, :module))\n", "    elseif k == sym_key(mk_sym(T, :modulx))\n"),
    # ---- MOD3a: compileClause sets P_MFCONTEXT, CL_BODY_CONTEXT and writes I_CONTEXT (src/pl-comp.jl)
    m("COMPP1-mf-guard-negated (KILL bc01 wb)", C, MF, MF.replace("P_MFCONTEXT) == 0", "P_MFCONTEXT) != 0"), MOD3A),
    m("COMPP1-mf-same-module (KILL bc01 bc05)", C, MF, MF.replace("m.index != sdef.module_", "m.index == sdef.module_"), MOD3A),
    m("COMPP1-mf-not-set (KILL bc02 bc12 wb)", C, SETMF, "", MOD3A),
    m("COMPP1-cl-flag-test-negated (KILL bc01 bc05)", C, ISMF, ISMF.replace("P_MFCONTEXT) != 0", "P_MFCONTEXT) == 0"), MOD3A),
    m("COMPP1-cl-flag-not-set (KILL bc01 bc09 wb)", C, SETCL, "", MOD3A),
    m("COMPP1-context-is-predicate (KILL bc01 bc09 bc11)", C, OUT, OUT.replace("code(m.index)", "code(def.module_)"), MOD3A),
    # ---- the decompiler's I_CONTEXT (src/pl-comp.jl `_decompile_context!`)
    m("COMPP1-decompile-no-context (KILL bc01 bc02 bc16)", C, DC_TEST, "    return pc\n", MOD3A),
    m("COMPP1-decompile-module-opcode (KILL bc01 bc02)", C, DC_MOD, DC_MOD.replace("pc + 1]", "pc]"), MOD3A),
    m("COMPP1-decompile-step-one (KILL bc01 bc02)", C, DC_RET, DC_RET.replace("return pc + 2", "return pc + 1"), MOD3A),
]
