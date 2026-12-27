# ORIGINAL: S13JPL9's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL9.py — the mutation battery of S13JPL9 (packages/jpl/jpl_natives.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl_natives.jl"]
TARGETS = T
R = "packages/jpl/jpl_natives.jl"

MUTANTS = [
    dict(id="JPL9-1 a null LongHolder is found", file=R, targets=T,
         old="    jlong_holder == C_NULL && return (false, jlong(0))\n",
         new="    jlong_holder == C_NULL && return (true, jlong(0))\n"),
    dict(id="JPL9-2 the pointer setter writes the long field", file=R, targets=T,
         old="env, jpointer_holder, jpl.jPointerHolderValue_f, pv % jlong",
         new="env, jpointer_holder, jpl.jLongHolderValue_f, pv % jlong"),
    dict(id="JPL9-3 a null arg is accepted", file=R, targets=T,
         old="    if jargs == C_NULL\n", new="    if false\n"),
    dict(id="JPL9-4 the default args stay open", file=R, targets=T,
         old="return jpl_test_pvm_init(jpl, env) ? C_NULL : jpl.pvm_dia", new="return jpl.pvm_dia"),
    dict(id="JPL9-5 an entry's exception is swallowed", file=R, targets=T,
         old="        _jpl_throw_new(_query_gd(ldmain).jpl, env, sprint(showerror, err))\n", new=""),
    dict(id="JPL9-6 a missing class registers", file=R, targets=T,
         old="    cls == C_NULL && return false\n", new=""),
    dict(id="JPL9-7 halt has the wrong signature", file=R, targets=T,
         old='("halt", "(I)V",', new='("halt", "()V",'),
]
