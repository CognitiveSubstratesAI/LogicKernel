# ORIGINAL: the mutant list of the rest of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21; pl-comp.c, pl-vmi.c, os/pl-file.c,
# os/pl-stream.c and the small files); the list itself is the kernel's own. tools/mutants/SYNC10121L.py: each id names the testset that kills
# it. NOTHING was run when this list was written.
ASSERTREF = ["test/core_lang/test_sync10121_assertref.jl", "test/core_lang/test_assert_cells.jl", "test/db/test_db.jl"]
ARITHCMP = [
    "test/core_lang/test_sync10121_arithcmp.jl",
    "test/core_lang/test_arith_compile_swipl.jl",
    "test/core_lang/test_arith_gc_swipl.jl",
    "test/compile/test_body_code_swipl.jl",
]
VMI = ["test/core_lang/test_sync10121_vmi.jl", "test/core_lang/test_trie_compiled_swipl.jl"]
TARGETS = [*ASSERTREF, *ARITHCMP, *VMI]
C = 'src/pl-comp.jl'
W = 'src/pl-wam.jl'


def m(id, old, new, file=C, targets=ASSERTREF):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


REF = '''    if ref != 0 && !PL_unify_clref(gd, ld, ref, clause)         # the reference before the clause is visible
        freeClause!(gd, clause, ld)                             # goto derror
        return nothing
    end
'''
ADD = '''    cref = assertDynamicProcedure!(gd, ld, proc, clause, where_)
    cref === nothing && return nothing                          # (SSU1: add_ssu_clause refused it)
'''
MUTANTS = [
    m('SYL-A1 the reference is made after the clause is added (KILL as03)', REF + ADD, ADD + REF),
    m('SYL-A2 no reference is made (KILL as01 as04)', REF, ''),
    m('SYL-A3 a reference that does not unify is let pass (KILL as03)', REF, '    ref != 0 && PL_unify_clref(gd, ld, ref, clause)\n'),
    m('SYL-B1 a variable against a variable compares it with itself (KILL ac01 ac04)', 'code(cmp), VAROFFSET(i1), VAROFFSET(i2))', 'code(cmp), VAROFFSET(i1), VAROFFSET(i1))', targets=ARITHCMP),
    m('SYL-B2 a small integer is not compiled inline (KILL ac01)', '    if kind(a2) === GND && _gnd_code(a2, A_BODY) in (B_SMALLINT, B_PTRINT) # isTaggedInt(*a2)\n        Output_3!', '    if false\n        Output_3!', targets=ARITHCMP),
    m('SYL-B3 an unbound element of a char list is compiled (KILL ac03)', 'if kind(child(arg, 2)) === VAR || kind(child(arg, 3)) === VAR   # canBind', 'if kind(child(arg, 3)) === VAR   # canBind', targets=ARITHCMP),
    m('SYL-B4 an unbound tail of a char list is compiled (KILL ac03)', 'if kind(child(arg, 2)) === VAR || kind(child(arg, 3)) === VAR   # canBind', 'if kind(child(arg, 2)) === VAR   # canBind', targets=ARITHCMP),
    m('SYL-B5 the operands of a function are not scanned (KILL ac03)', '                    push!(stack, child(arg, i))\n', '                    nothing\n', targets=ARITHCMP),
    m('SYL-B6 the instruction is not one of a fast condition (KILL ac04)', '            op == A_CMP_VV || op == A_CMP_VI\n        ) || return false', '            op == A_CMP_VV\n        ) || return false', targets=ARITHCMP),
    m('SYL-B7 cmpFunctor: =< decompiles as < (KILL ac05)', 'cmp == LE && return Symbol("=<")', 'cmp == LE && return Symbol("<")', targets=ARITHCMP),
    m('SYL-B8 the inline comparison: < holds on equal numbers (KILL ac04 t1)', '    cmp == LT && return i1 < i2\n', '    cmp == LT && return i1 <= i2\n', W, ARITHCMP),
    m('SYL-B9 a_cmp_slow takes the integer operand as a variable (KILL ac04)', '        if isvv\n            acs_t2 = varFrameP(acs_base, Int(acs_a2))', '        if true\n            acs_t2 = varFrameP(acs_base, Int(acs_a2))', W, ARITHCMP),
    m('SYL-B10 an error of a_cmp_slow is a failure (KILL ac04)', '    acp_rc && @goto next_instruction\n    ld.exception_term != 0 && @goto b_throw             # THROW_EXCEPTION\n', '    acp_rc && @goto next_instruction\n', W, ARITHCMP),
    m('SYL-B11 the walker leaves the second variable unmarked (KILL t5 of test_arith_gc_swipl)', '            op == A_CMP_VV && mark_frame_var_gc(ld, st, ws, codes[pc + 3])  # <cmp> Var1 Var2\n', '', 'src/pl-gcwalk.jl', ARITHCMP),
    m('SYL-C1 I_CUT takes the short path over an older choice point of the clause (KILL vm01)', 'cu_ch.frame == FR &&\n        (cu_ch.parent == 0 || ld.choices[cu_ch.parent].base <= ld.frames[FR].base)', 'cu_ch.frame == FR', W, VMI),
    m('SYL-C2 I_CUT takes the short path with the choice point of a goal (KILL vm01)', 'cu_ch.frame == FR &&\n        (cu_ch.parent == 0', '(cu_ch.parent == 0', W, VMI),
    m('SYL-C3 any clause reference is a trie (KILL vm02)', '    elseif !is_trie_clause(gd, stg_cl)              # }', '    elseif false              # }', W, VMI),
]
