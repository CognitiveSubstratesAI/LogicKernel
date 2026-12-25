# ORIGINAL: S13JPL6's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL6.py — the mutation battery of S13JPL6 (packages/jpl: jni_void_3/4, jni_func_0..2). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl_call.jl"]
TARGETS = T
V = "packages/jpl/jpl_void.jl"
F = "packages/jpl/jpl_func.jl"

MUTANTS = [
    dict(id="JPL6-1 GetIntArrayRegion swaps start and length", file=V, targets=T,
         old="jni_env_slot.GetIntArrayRegion), Cvoid,\n                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jint}),\n                env, ia1, js2, js3, jip4",
         new="jni_env_slot.GetIntArrayRegion), Cvoid,\n                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jint}),\n                env, ia1, js3, js2, jip4"),
    dict(id="JPL6-2 case 203 is not in the switch", file=V, targets=T,
         old="    elseif n == 203\n", new="    elseif n == -203\n"),
    dict(id="JPL6-3 GetArrayLength answers one more", file=F, targets=T,
         old="            r = jni_jint_to_term(jpl, ld, x, tr)\n        end\n    elseif n == 175\n",
         new="            r = jni_jint_to_term(jpl, ld, x + Int32(1), tr)\n        end\n    elseif n == 175\n"),
]
