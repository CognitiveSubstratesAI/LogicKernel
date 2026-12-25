# ORIGINAL: S13JPL10's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL10.py — the mutation battery of S13JPL10 (packages/jpl: jpl.c 3585-4590). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_s13jpl10_wb.jl"]
TARGETS = T
R = "packages/jpl/jpl_fli.jl"

MUTANTS = [
    dict(id="JPL10-1 an object gets a new number each time", file=R, targets=T,
         old="        i === nothing || return i\n", new=""),
    dict(id="JPL10-2 number 0 is looked up", file=R, targets=T,
         old='return if 1 <= h <= length', new='return if 0 <= h <= length'),
    dict(id="JPL10-3 an exception reaches the caller", file=R, targets=T,
         old="        println(Core.stderr)\n        return onerror\n",
         new="        println(Core.stderr)\n        rethrow()\n"),
    dict(id="JPL10-4 the exception is not written", file=R, targets=T,
         old="        Base.invokelatest(showerror, Core.stderr, err)\n", new=""),
    dict(id="JPL10-5 the characters are not released", file=R, targets=T,
         old="    ccall(g, Cvoid, (Ptr{Cvoid}, jobject, Ptr{UInt8}), env, s, p)\n", new=""),
    dict(id="JPL10-6 a null string is read", file=R, targets=T,
         old="    s == C_NULL && return nothing\n", new=""),
    dict(id="JPL10-7 compare fails with 0", file=R, targets=T,
         old="    return _jpl_engine_native(jint(-2)) do jpl, gd, ld\n        jpl_ensure_pvm_init(jpl, env) || return jint(-2)\n        term1 = ",
         new="    return _jpl_engine_native(jint(0)) do jpl, gd, ld\n        jpl_ensure_pvm_init(jpl, env) || return jint(-2)\n        term1 = "),
    dict(id="JPL10-8 cons_functor_v fails with FALSE", file=R, targets=T,
         old="    return _jpl_engine_native(jboolean(1)) do jpl, gd, ld\n",
         new="    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld\n"),
    dict(id="JPL10-9 predicate takes a long arity", file=R, targets=T,
         old='    ("predicate", "(Ljava/lang/String;ILjava/lang/String;)',
         new='    ("predicate", "(Ljava/lang/String;JLjava/lang/String;)'),
    dict(id="JPL10-10 a row is missing", file=R, targets=T,
         old='    ("action_abort", "()I",\n        () -> @cfunction(Java_org_jpl7_fli_Prolog_action_1abort, jint,\n            (Ptr{Cvoid}, jobject))),\n',
         new=""),
]
