# ORIGINAL: COMP3's mutant list — no swipl-devel counterpart.
# tools/mutants/COMP3B.py — the mutation battery of COMP3 (pl-comp.c: checkCodeTable, free_compiler_warnings,
# clearVarTable, mergeCount, addMerge, mergeSeq, mergeStep, cleanupMerge, vm_list, stepDynPC, clauseBodyContext,
# wouldBindToDefinition, PL_unify_predicate, output_indirect, redefine_system_predicate, PL_assert), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as MOD3a.py): `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Killed by
# test/core_lang/test_comp3_swipl.jl (testsets c01-c10, named in each id's KILL).
# The `old` strings are written against the formatted source (`tools/warm.sh fmt` ran): RE-FIT any that a later fmt rewraps.
# NOT LISTED (each with its reason):
#   * checkCodeTable's `sysError` arms made unreachable (`if false`) and initWamTable without its `checkCodeTable()` call:
#     EQUIVALENT on the shipped table, read not run — the check's only effect is raising on a table that disagrees with the
#     opcode constants, and the table is a compile-time constant; c01 calls it directly (the raising arms are killed by the
#     COMP3-C2 and C3 mutants, which break the comparison on a correct table).
#   * redefine_system_predicate's `abolishProcedure!` call: the test (c09) names procedures that have no clauses, so abolishing
#     them changes nothing observable; PENDING a row that defines the predicate first.
#   * cleanupWamTable, separate_vmi: one-line `nothing` bodies.
TARGETS = ["test/core_lang/test_comp3_swipl.jl"]
C = "src/pl-comp.jl"
MUTANTS = [
    # ── checkCodeTable ──
    dict(id="COMP3-C2 checkCodeTable compares each slot with its number plus one (KILL c01)", file=C,
         old="        if getglobal(@__MODULE__, info.name)::code != code(n)\n",
         new="        if getglobal(@__MODULE__, info.name)::code != code(n + 1)\n"),
    dict(id="COMP3-C3 checkCodeTable raises when the count IS I_HIGHEST (KILL c01)", file=C,
         old="    n != I_HIGHEST && sysError(\"Mismatch in checkCodeTable()\")\n",
         new="    n == I_HIGHEST && sysError(\"Mismatch in checkCodeTable()\")\n"),
    # ── free_compiler_warnings!, clearVarTable! ──
    dict(id="COMP3-W1 free_compiler_warnings! keeps the warnings (KILL c02)", file=C,
         old="function free_compiler_warnings!(ci::compileInfo)::Nothing\n    ci.warnings = nothing\n",
         new="function free_compiler_warnings!(ci::compileInfo)::Nothing\n    nothing\n"),
    dict(id="COMP3-V1 clearVarTable! clears nothing (KILL c02)", file=C,
         old="    fill!(ci.used_var, false)\n",
         new="    nothing\n"),
    # ── the merge-table builders ──
    dict(id="COMP3-M1 mergeCount stops after one entry (KILL c03)", file=C,
         old="    while m[count + 1].code != I_HIGHEST\n",
         new="    while m[count + 1].code != I_HIGHEST && count < 1\n"),
    dict(id="COMP3-M2 addMerge! overwrites the last real entry (KILL c03)", file=C,
         old="        cur[n + 1] = m\n",
         new="        cur[max(n, 1)] = m\n"),
    dict(id="COMP3-M3 addMerge! pushes no end entry after a second entry (KILL c03)", file=C,
         old="        push!(cur, _merge_end())\n",
         new="        nothing\n"),
    dict(id="COMP3-M4 addMerge! starts a fresh slot without the end entry (KILL c03)", file=C,
         old="        merge_def[Int(c) + 1] = vmi_merge[m, _merge_end()]\n",
         new="        merge_def[Int(c) + 1] = vmi_merge[m]\n"),
    dict(id="COMP3-M5 mergeSeq! keeps the operand also for ac 0 (KILL c03)", file=C,
         old="    m = vmi_merge(c2, VMI_REPLACE, op, ac, ac == 1 ? av : code(0))\n",
         new="    m = vmi_merge(c2, VMI_REPLACE, op, ac, av)\n"),
    dict(id="COMP3-M6 mergeSeq! accepts a second operand (KILL c03)", file=C,
         old="    ac in (0, 1) || throw(",
         new="    true || throw("),
    dict(id="COMP3-M7 mergeSeq! records a step, not a replace (KILL c03)", file=C,
         old="    m = vmi_merge(c2, VMI_REPLACE, op, ac,",
         new="    m = vmi_merge(c2, VMI_STEP_ARGUMENT, op, ac,"),
    dict(id="COMP3-M8 mergeStep! records a replace, not a step (KILL c03)", file=C,
         old="    m = vmi_merge(c2, VMI_STEP_ARGUMENT, code(0), 0, code(0))\n",
         new="    m = vmi_merge(c2, VMI_REPLACE, code(0), 0, code(0))\n"),
    dict(id="COMP3-M9 cleanupMerge! leaves the last slot (KILL c03)", file=C,
         old="    for i in 1:I_HIGHEST\n        merge_def[i] = nothing\n",
         new="    for i in 1:(I_HIGHEST - 1)\n        merge_def[i] = nothing\n"),
    # ── vm_list, stepDynPC ──
    dict(id="COMP3-L1 vm_list prints the absolute position, not the offset from the start (KILL c04)", file=C,
         old="        print(io, rpad(string(PC.pc - start.pc), 3), \" \", info.name, \"\\n\")\n",
         new="        print(io, rpad(string(PC.pc), 3), \" \", info.name, \"\\n\")\n"),
    dict(id="COMP3-L2 vm_list pads the offset to four columns (KILL c04)", file=C,
         old="        print(io, rpad(string(PC.pc - start.pc), 3), \" \", info.name, \"\\n\")\n",
         new="        print(io, rpad(string(PC.pc - start.pc), 4), \" \", info.name, \"\\n\")\n"),
    dict(id="COMP3-L3 vm_list lists the instruction AT `end_` too (KILL c04)", file=C,
         old="    while end_ === nothing || PC.pc < end_.pc\n",
         new="    while end_ === nothing || PC.pc <= end_.pc\n"),
    dict(id="COMP3-L4 vm_list does not stop at I_EXITFACT (KILL c04)", file=C,
         old="            if op == I_EXIT || op == I_EXITFACT || op == I_EXITCATCH",
         new="            if op == I_EXIT || op == I_EXITCATCH"),
    dict(id="COMP3-S1 stepDynPC steps one word too far (KILL c04)", file=C,
         old="    return Code{T}(PC.codes, PC.literals, PC.pc + info.arguments)\n",
         new="    return Code{T}(PC.codes, PC.literals, PC.pc + info.arguments + 1)\n"),
    # ── clauseBodyContext ──
    dict(id="COMP3-B1 clauseBodyContext never reads the context word (KILL c05)", file=C,
         old="    if (cl.flags & CL_BODY_CONTEXT) != 0\n        PC = Code(cl, 1)\n",
         new="    if false\n        PC = Code(cl, 1)\n"),
    dict(id="COMP3-B2 clauseBodyContext takes the predicate's module also for a context word (KILL c05)", file=C,
         old="                return gd.modules[Int(PC.codes[PC.pc + 1])]\n",
         new="                return gd.modules[cl.predicate.module_]\n"),
    dict(id="COMP3-B3 clauseBodyContext defaults to user, not the predicate's module (KILL c05)", file=C,
         old="    return gd.modules[cl.predicate.module_]\nend\n",
         new="    return MODULE_user(gd)\nend\n"),
    # ── wouldBindToDefinition ──
    dict(id="COMP3-D1 wouldBindToDefinition does not accept the same definition at once (KILL c06)", file=C,
         old="            def === to && return true                           # found it\n",
         new="            nothing\n"),
    dict(id="COMP3-D2 wouldBindToDefinition answers true for a defined other definition (KILL c06)", file=C,
         old="                return false                                    # defined and not the same\n",
         new="                return true                                     # defined and not the same\n"),
    dict(id="COMP3-D3 wouldBindToDefinition ignores PROC_DEFINED (KILL c06)", file=C,
         old="            if _impl_any_defined(def) || (def.flags & PROC_DEFINED) != 0 ||\n",
         new="            if _impl_any_defined(def) ||\n"),
    # ── PL_unify_predicate, output_indirect! ──
    dict(id="COMP3-U1 PL_unify_predicate sees the predicate from the system module (KILL c07)", file=C,
         old="    return unify_definition(gd, ld, MODULE_user(gd), head, pred.definition, 0, how)\n",
         new="    return unify_definition(gd, ld, MODULE_system(gd), head, pred.definition, 0, how)\n"),
    dict(id="COMP3-U2 PL_unify_predicate drops the flags (KILL c07)", file=C,
         old="    return unify_definition(gd, ld, MODULE_user(gd), head, pred.definition, 0, how)\n",
         new="    return unify_definition(gd, ld, MODULE_user(gd), head, pred.definition, 0, 0)\n"),
    dict(id="COMP3-O1 output_indirect! emits no literal operand (KILL c08)", file=C,
         old="    Output_1!(ci, op, addLiteral!(ci, t))\n    return true\n",
         new="    return true\n"),
    dict(id="COMP3-O2 output_indirect! answers false (KILL c08)", file=C,
         old="    Output_1!(ci, op, addLiteral!(ci, t))\n    return true\n",
         new="    Output_1!(ci, op, addLiteral!(ci, t))\n    return false\n"),
    # ── PL_assert ──
    dict(id="COMP3-P1 PL_assert puts a PL_ASSERTA clause at the end (KILL c10)", file=C,
         old="    where_ = (f & PL_ASSERTA) != 0 ? CL_START : CL_END\n",
         new="    where_ = (f & PL_ASSERTA) != 0 ? CL_END : CL_END\n"),
    dict(id="COMP3-P2 PL_assert puts a PL_ASSERTZ clause at the start (KILL c10)", file=C,
         old="    where_ = (f & PL_ASSERTA) != 0 ? CL_START : CL_END\n",
         new="    where_ = (f & PL_ASSERTA) != 0 ? CL_START : CL_START\n"),
    dict(id="COMP3-P3 PL_assert answers true whatever assert_term! did (KILL c10)", file=C,
         old="nothing, nothing, f) !== nothing\n",
         new="nothing, nothing, f) === nothing || true\n"),
    dict(id="COMP3-P4 PL_assert drops the creation flags (KILL c10)", file=C,
         old="    f &= (PL_CREATE_THREAD_LOCAL | PL_CREATE_INCREMENTAL)\n",
         new="    f = 0\n"),
    # ── redefine_system_predicate/1 ──
    dict(id="COMP3-R1 redefine_system_predicate does not flag the predicate redefined (KILL c09)", file=C,
         old="    proc.definition.flags |= P_REDEFINED                        # flag as redefined\n",
         new="    nothing\n"),
    dict(id="COMP3-R2 redefine_system_predicate ignores the module qualifier (KILL c09)", file=C,
         old="    m = gd.modules[mi]\n    proc = lookupProcedure(fd[1], fd[2], m)\n    abolishProcedure!(gd, ld, proc, m)\n",
         new="    m = MODULE_user(gd)\n    proc = lookupProcedure(fd[1], fd[2], m)\n    abolishProcedure!(gd, ld, proc, m)\n"),
    dict(id="COMP3-R3 redefine_system_predicate names the wrong type in its error (KILL c09)", file=C,
         old="    if fd === nothing\n        PL_error(ld, ERR_TYPE, mk_sym(T, :callable), pred)\n        return FFALSE\n    end\n    m = gd.modules[mi]\n",
         new="    if fd === nothing\n        PL_error(ld, ERR_TYPE, mk_sym(T, :callabl), pred)\n        return FFALSE\n    end\n    m = gd.modules[mi]\n"),
]
