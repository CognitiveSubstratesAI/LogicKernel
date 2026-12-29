# ORIGINAL: S13BI's mutant list: no swipl-devel counterpart.
# tools/mutants/S13BI.py: the mutation battery of copy_predicate_clauses/2 (pl-proc.c copy_predicate_clauses and remoduleClause,
# src/pl-proc.jl). Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py): `id`, `file`, `old` (must occur EXACTLY
# once), `new`, optional `equivalent` and `targets`. Verdicts: written by the battery, not yet run (NOT RUN). Every `old` was
# counted once in src/pl-proc.jl by a text count (python3 -I), no Julia.
# TARGETS (audit D-0238): the two functions are reached by the predicate only; no boot file calls it, so the one test file that
# runs it is listed. "row tN" names the case of test_copy_predicate_clauses_swipl.jl (counted from t0) that fails.
T = ["test/db/test_copy_predicate_clauses_swipl.jl"]
M14 = ["test/core_lang/test_s13mut14.jl"]            # rows of their own (S13MUT14)
TARGETS = T + M14
P = "src/pl-proc.jl"


C = "src/pl-comp.jl"         # dupClause (swipl-devel 389c44ade)


def m(n, what, old, new, targets=T, file=P, **kw):
    return dict(id=f"S13BI-{n} {what}", file=file, targets=targets, old=old, new=new, **kw)


MUTANTS = [
    m(1, "no trapUndefined: append/3 is not found by autoloading (KILL row t0)",
      "        trapUndefined(gd, ld, getProcDefinition(gd, ld, from))\n    end\n    def = getProcDefinition(gd, ld, from)\n    generation = global_generation(gd)",
      "        nothing\n    end\n    def = getProcDefinition(gd, ld, from)\n    generation = global_generation(gd)"),
    m(2, "no P_FOREIGN check on From (KILL row t13: atom_length/2 to a2/2 succeeds)",
      "    if (def.flags & P_FOREIGN) != 0\n        PL_error(\n            ld, ERR_PERMISSION_PROC",
      "    if false\n        PL_error(\n            ld, ERR_PERMISSION_PROC"),
    m(3, "no P_FOREIGN check on To",
      "    if (copy_def.flags & P_FOREIGN) != 0",
      "    if false",
      equivalent="a foreign predicate is defined and not dynamic, so the next test (`P_DYNAMIC` off, `isDefinedProcedure`) raises the same ERR_MODIFY_STATIC_PROC on `to` (src/pl-proc.jl, pl_copy_predicate_clauses2_va)"),
    m(4, "a defined static target is accepted (KILL row t16: s/1)",
      "        if isDefinedProcedure(gd, to)\n            PL_error(ld, ERR_MODIFY_STATIC_PROC, to)",
      "        if false\n            PL_error(ld, ERR_MODIFY_STATIC_PROC, to)"),
    m(5, "the target is not made dynamic (KILL rows t1 and t12: f2/1 and n2/1 are static)",
      "        setDynamicDefinition!(gd, copy_def, true) || return FFALSE\n    end\n\n    # (*) We must",
      "        true || return FFALSE\n    end\n\n    # (*) We must"),
    m(6, "the erased clause is copied (KILL test_s13mut14.jl: m14_e2/1 holds 1 too; row t1, a copy to itself, does not end)",
      "        if visibleClause(ld, cl, generation)\n            copy_cl",
      "        if true\n            copy_cl", M14),
    m(7, "the current generation for the global snapshot (KILL row t37: the clause of the open transaction is copied)",
      "    generation = global_generation(gd)                  # take a consistent snapshot",
      "    generation = current_generation(gd, ld, def)"),
    m(8, "clauses added at the start (KILL row t1: f2/1 is reversed)",
      "            rc = assertProcedure!(gd, ld, to, copy_cl, CL_END)",
      "            rc = assertProcedure!(gd, ld, to, copy_cl, CL_START)"),
    m(9, "only the first clause is copied (KILL row t1)",
      "        cref = cref.next\n    end\n    release_def(ld)\n\n    rc = true",
      "        break\n    end\n    release_def(ld)\n\n    rc = true"),
    m(10, "remoduleClause! is not called (KILL rows t4 m2:len, t7 m4:k, t8 m6:mq, t10 m5:sr)",
      "            if def.module_ != copy_def.module_\n                remoduleClause!(",
      "            if false\n                remoduleClause!("),
    m(11, "the procedure vector is shared with the original (KILL row t4: len/2 calls m2:len/2, 102)",
      "copy(clause.procedures), clause.line_no",
      "clause.procedures, clause.line_no", file=C),
    m(12, "the code vector is shared with the original (KILL test_s13mut14.jl: m14_at/1 then answers m14_m)",
      "clause.flags, copy(clause.codes),\n",
      "clause.flags, clause.codes,\n", M14, C),
    m(13, "system's predicates are looked up again too (KILL row t11: m8 imports from no module)",
      "                    if def.module_ != system\n",
      "                    if true\n"),
    m(14, "every module operand is renamed (KILL row t9: cm/1 runs zz:context_module in m7)",
      "                    Int(codes[pc + an]) == old.index && (codes[pc + an] = code(new.index))",
      "                    codes[pc + an] = code(new.index)"),
    m(15, "no module operand is renamed (KILL test_s13mut14.jl: m14_m:m14_at/1 answers user)",
      "                    Int(codes[pc + an]) == old.index && (codes[pc + an] = code(new.index))",
      "                    nothing", M14),
    m(16, "line_no of the copy is 0 (KILL rows t42 and t43: line_count)",
      "copy(clause.procedures), clause.line_no",
      "copy(clause.procedures), zero(clause.line_no)", file=C),
    m(17, "the copy has no source file (KILL rows t42 and t43: file and source)",
      "            clause.source_no, clause.owner_no, clause.shared_base\n",
      "            zero(clause.source_no), zero(clause.owner_no), clause.shared_base\n", file=C),
]
