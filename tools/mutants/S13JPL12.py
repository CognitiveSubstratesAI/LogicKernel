# ORIGINAL: S13JPL12's mutant list, no swipl-devel counterpart. NOT RUN.
"""Mutants of S13JPL12 (packages/jpl made one program): the shared registration table and state."""

T = ["test/foreign/test_jpl_natives.jl"]
TARGETS = T
N = "packages/jpl/jpl_natives.jl"
P = "packages/jpl/jpl_pool.jl"

MUTANTS = [
    dict(id="JPL12-1 the other files' rows are not registered", file=N, targets=T,
         old="    for (name, signature, pointer_of) in (jpl_fli_natives..., jpl_pool_natives...)\n",
         new="    for (name, signature, pointer_of) in ()\n"),
    dict(id="JPL12-2 thread_self has the wrong signature", file=P, targets=T,
         old='("thread_self", "()I",', new='("thread_self", "()J",'),
    dict(id="JPL12-3 the native initialiser forgets an initialised Prolog", file=N, targets=T,
         old="    jpl.jpl_status == JPL_INIT_OK && return true\n    ldmain = jpl_native_state.ldmain\n    return ldmain !== nothing &&\n           Base.invokelatest(jpl_ensure_pvm_init, jpl, ldmain, env)::Bool\n",
         new="    return false\n"),
]
