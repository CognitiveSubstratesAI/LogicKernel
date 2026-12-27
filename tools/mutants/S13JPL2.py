# ORIGINAL: S13JPL2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL2.py — the mutation battery of S13JPL2 (packages/jpl: jpl.c, piece 2). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl_convert.jl"]
TARGETS = T
R = "packages/jpl/jpl_convert.jl"

MUTANTS = [
    dict(id="JPL2-1 @(true) reads as false", file=R, targets=T,
         old='_sym_is(a, Symbol("true")) && return jboolean(1)', new='_sym_is(a, Symbol("true")) && return jboolean(0)'),
    dict(id="JPL2-2 the jchar range has no lower bound", file=R, targets=T,
         old="i >= JNI_MIN_JCHAR && i <= JNI_MAX_JCHAR", new="i <= JNI_MAX_JCHAR"),
    dict(id="JPL2-3 the jbyte range has no upper bound", file=R, targets=T,
         old="i >= JNI_MIN_JBYTE && i <= JNI_MAX_JBYTE", new="i >= JNI_MIN_JBYTE"),
    dict(id="JPL2-4 a negative jsize is let through", file=R, targets=T,
         old="    if i !== nothing && i >= 0\n", new="    if i !== nothing\n"),
    dict(id="JPL2-5 the buffer type is not checked", file=R, targets=T,
         old="tp !== nothing && compareStandard(tp, type, true) == CMP_EQUAL", new="tp !== nothing"),
    dict(id="JPL2-6 @(null) is no reference", file=R, targets=T,
         old="_sym_is(n, :null) && return C_NULL", new="_sym_is(n, :null) && return nothing"),
    dict(id="JPL2-7 a null object passes as jobject", file=R, targets=T,
         old='''"A reference to a non-null Java object."
function jni_term_to_jobject(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
)::Union{Nothing, jobject} where {T}
    j2 = jni_term_to_ref(jpl, ld, t, env)
    return j2 === nothing || j2 == C_NULL ? nothing : j2''',
         new='''"A reference to a non-null Java object."
function jni_term_to_jobject(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
)::Union{Nothing, jobject} where {T}
    j2 = jni_term_to_ref(jpl, ld, t, env)
    return j2'''),
    dict(id="JPL2-8 the boolean is inverted", file=R, targets=T,
         old='codeunits(jb != 0 ? "true" : "false")', new='codeunits(jb != 0 ? "false" : "true")'),
    dict(id="JPL2-9 null unifies as true", file=R, targets=T,
         old='PL_CHARS,\n            codeunits("null")', new='PL_CHARS, codeunits("true")'),
]
