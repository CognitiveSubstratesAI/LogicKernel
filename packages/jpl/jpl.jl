# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL1 (packages/jpl/src/main/c/jpl.c, lines 115-457): the UTF-16 helper, the constants, the JNI function table by
# slot, `jni_env` and the two version predicates. The records are in jpl_types.jl. The rest of jpl.c is in the other jpl_*.jl files.
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JVM is reached by `ccall` through the function tables of its `JNIEnv` and `JavaVM`.
# (2) the C statics are one `jpl_statics` record per kernel, the first argument of the functions that need them.
# (3) `utf16_decode`, `utf16_encode` and the surrogate tests are those of src/pl-string.jl (jpl.c copies them from
#     pl-utf8.h).
# (4) the fixed-arity predicates use the varargs convention.
# (5) the `DEBUG()` messages are not written.
# (6) NOT RUN: no test of this library has been run.
# (7) a call that may run Java code, or wait for it, is `gc_safe` (`@jni_waits`): a method, a constructor, what loads or initialises a
#     class, the start of the VM and the attaching of a thread. The C has no collector that waits for the thread: here a Java thread
#     that runs Prolog while this one waits in Java (`Thread.join`) could start a collection, and neither would go on.

#                    ******************************
#                    *           UTF-16           *
#                    ******************************

# PORT: jpl.c utf16_put_jchar
# DIVERGES: (3); `out` grows where upstream advances a pointer.
"Append the code point `chr` to `out` as UTF-16."
function utf16_put_jchar(out::Vector{jchar}, chr::Int)::Vector{jchar}
    if chr <= 0xffff
        push!(out, chr % jchar)
    else
        l, t = utf16_encode(chr)
        push!(out, l % jchar)
        push!(out, t % jchar)
    end
    return out
end

#                    ******************************
#                    *          CONSTANTS         *
#                    ******************************
# PORT: jpl.c JNI_MIN_JCHAR
const JNI_MIN_JCHAR = 0
# PORT: jpl.c JNI_MAX_JCHAR
const JNI_MAX_JCHAR = 65535
# PORT: jpl.c JNI_MIN_JBYTE
const JNI_MIN_JBYTE = -128
# PORT: jpl.c JNI_MAX_JBYTE
const JNI_MAX_JBYTE = 127
# PORT: jpl.c JNI_MIN_JSHORT
const JNI_MIN_JSHORT = -32768
# PORT: jpl.c JNI_MAX_JSHORT
const JNI_MAX_JSHORT = 32767
# PORT: jpl.c JNI_XPUT_VOID
const JNI_XPUT_VOID = 0
# PORT: jpl.c JNI_XPUT_BOOLEAN
const JNI_XPUT_BOOLEAN = 1
# PORT: jpl.c JNI_XPUT_BYTE
const JNI_XPUT_BYTE = 2
# PORT: jpl.c JNI_XPUT_CHAR
const JNI_XPUT_CHAR = 3
# PORT: jpl.c JNI_XPUT_SHORT
const JNI_XPUT_SHORT = 4
# PORT: jpl.c JNI_XPUT_INT
const JNI_XPUT_INT = 5
# PORT: jpl.c JNI_XPUT_LONG
const JNI_XPUT_LONG = 6
# PORT: jpl.c JNI_XPUT_FLOAT
const JNI_XPUT_FLOAT = 7
# PORT: jpl.c JNI_XPUT_DOUBLE
const JNI_XPUT_DOUBLE = 8
# PORT: jpl.c JNI_XPUT_FLOAT_TO_DOUBLE
const JNI_XPUT_FLOAT_TO_DOUBLE = 9
# PORT: jpl.c JNI_XPUT_LONG_TO_FLOAT
const JNI_XPUT_LONG_TO_FLOAT = 10
# PORT: jpl.c JNI_XPUT_LONG_TO_DOUBLE
const JNI_XPUT_LONG_TO_DOUBLE = 11
# PORT: jpl.c JNI_XPUT_REF
const JNI_XPUT_REF = 12
# PORT: jpl.c JNI_XPUT_ATOM
const JNI_XPUT_ATOM = 13
# PORT: jpl.c JNI_XPUT_JVALUEP
const JNI_XPUT_JVALUEP = 14
# PORT: jpl.c JNI_XPUT_JVALUE
const JNI_XPUT_JVALUE = 15
# PORT: jpl.c JNI_XPUT_RATIONAL
const JNI_XPUT_RATIONAL = 15
# PORT: jpl.c JNI_HR_LOAD_FACTOR
const JNI_HR_LOAD_FACTOR = 0.75
# PORT: jpl.c JNI_HR_ADD_FAIL
const JNI_HR_ADD_FAIL = -1
# PORT: jpl.c JNI_HR_ADD_NEW
const JNI_HR_ADD_NEW = 0
# PORT: jpl.c JNI_HR_ADD_OLD
const JNI_HR_ADD_OLD = 1
# PORT: jpl.c JPL_INIT_PVM_MAYBE
const JPL_INIT_PVM_MAYBE = 102
# PORT: jpl.c JPL_INIT_OK
const JPL_INIT_OK = 103
# PORT: jpl.c JPL_INIT_JPL_FAILED
const JPL_INIT_JPL_FAILED = 104
# PORT: jpl.c JPL_INIT_PVM_FAILED
const JPL_INIT_PVM_FAILED = 105
# PORT: jpl.c JPL_MAX_POOL_ENGINES
const JPL_MAX_POOL_ENGINES = 10
# PORT: jpl.c JPL_INITIAL_POOL_ENGINES
const JPL_INITIAL_POOL_ENGINES = 1
# PORT: jpl.c JPL_SYNTAX_TRADITIONAL
const JPL_SYNTAX_TRADITIONAL = 202
# PORT: jpl.c JPL_SYNTAX_MODERN
const JPL_SYNTAX_MODERN = 203

# PORT: jpl.c size as jni_size
"The size of the JNI type of each `JNI_XPUT_*`, at index `JNI_XPUT_* + 1`; 0 where there is none."
const jni_size = (
    0, sizeof(jboolean), sizeof(jbyte), sizeof(jchar), sizeof(jshort), sizeof(jint),
    sizeof(jlong), sizeof(jfloat),
    sizeof(jdouble), 0, 0, 0, 0, 0, 0, sizeof(jvalue)
)

# PORT: jpl.c default_args
const default_args = ("swipl", "-g", "true", "--no-signals")

# ORIGINAL (S13JPL1): <jni.h> JNI_OK.
const JNI_OK = jint(0)
# ORIGINAL (S13JPL1): <jni.h> JNI_EDETACHED.
const JNI_EDETACHED = jint(-2)
# ORIGINAL (S13JPL1): <jni.h> JNI_VERSION_1_2.
const JNI_VERSION_1_2 = jint(0x00010002)

#                    ******************************
#                    *     JNI FUNCTION TABLES    *
#                    ******************************

# ORIGINAL (S13JPL1): the slots (0-based) of the members of `struct JNINativeInterface_` that jpl.c calls, and of
# RegisterNatives, read from the jni.h of JDK 17 (DIVERGES (1)).
"Slots of the `JNIEnv` function table."
const jni_env_slot = (
    FindClass=6,
    GetSuperclass=10,
    IsAssignableFrom=11,
    ThrowNew=14,
    ExceptionOccurred=15,
    ExceptionClear=17,
    FatalError=18,
    NewGlobalRef=21,
    DeleteGlobalRef=22,
    DeleteLocalRef=23,
    IsSameObject=24,
    AllocObject=27,
    NewObjectA=30,
    GetObjectClass=31,
    IsInstanceOf=32,
    GetMethodID=33,
    CallObjectMethod=34,
    CallObjectMethodA=36,
    CallBooleanMethodA=39,
    CallByteMethodA=42,
    CallCharMethodA=45,
    CallShortMethodA=48,
    CallIntMethodA=51,
    CallLongMethodA=54,
    CallFloatMethodA=57,
    CallDoubleMethodA=60,
    CallVoidMethodA=63,
    GetFieldID=94,
    GetObjectField=95,
    GetBooleanField=96,
    GetByteField=97,
    GetCharField=98,
    GetShortField=99,
    GetIntField=100,
    GetLongField=101,
    GetFloatField=102,
    GetDoubleField=103,
    SetObjectField=104,
    SetBooleanField=105,
    SetByteField=106,
    SetCharField=107,
    SetShortField=108,
    SetIntField=109,
    SetLongField=110,
    SetFloatField=111,
    SetDoubleField=112,
    GetStaticMethodID=113,
    CallStaticObjectMethod=114,
    CallStaticObjectMethodA=116,
    CallStaticBooleanMethodA=119,
    CallStaticByteMethodA=122,
    CallStaticCharMethodA=125,
    CallStaticShortMethodA=128,
    CallStaticIntMethod=129,
    CallStaticIntMethodA=131,
    CallStaticLongMethodA=134,
    CallStaticFloatMethodA=137,
    CallStaticDoubleMethodA=140,
    CallStaticVoidMethod=141,
    CallStaticVoidMethodA=143,
    GetStaticFieldID=144,
    GetStaticObjectField=145,
    GetStaticBooleanField=146,
    GetStaticByteField=147,
    GetStaticCharField=148,
    GetStaticShortField=149,
    GetStaticIntField=150,
    GetStaticLongField=151,
    GetStaticFloatField=152,
    GetStaticDoubleField=153,
    SetStaticObjectField=154,
    SetStaticBooleanField=155,
    SetStaticByteField=156,
    SetStaticCharField=157,
    SetStaticShortField=158,
    SetStaticIntField=159,
    SetStaticLongField=160,
    SetStaticFloatField=161,
    SetStaticDoubleField=162,
    NewString=163,
    GetStringLength=164,
    GetStringChars=165,
    ReleaseStringChars=166,
    NewStringUTF=167,
    GetStringUTFChars=169,
    ReleaseStringUTFChars=170,
    GetArrayLength=171,
    NewObjectArray=172,
    GetObjectArrayElement=173,
    SetObjectArrayElement=174,
    NewBooleanArray=175,
    NewByteArray=176,
    NewCharArray=177,
    NewShortArray=178,
    NewIntArray=179,
    NewLongArray=180,
    NewFloatArray=181,
    NewDoubleArray=182,
    GetBooleanArrayRegion=199,
    GetByteArrayRegion=200,
    GetCharArrayRegion=201,
    GetShortArrayRegion=202,
    GetIntArrayRegion=203,
    GetLongArrayRegion=204,
    GetFloatArrayRegion=205,
    GetDoubleArrayRegion=206,
    SetBooleanArrayRegion=207,
    SetByteArrayRegion=208,
    SetCharArrayRegion=209,
    SetShortArrayRegion=210,
    SetIntArrayRegion=211,
    SetLongArrayRegion=212,
    SetFloatArrayRegion=213,
    SetDoubleArrayRegion=214,
    RegisterNatives=215
)

# ORIGINAL (S13JPL1): the slots (0-based) of `struct JNIInvokeInterface_` that jpl.c calls (DIVERGES (1)).
"Slots of the `JavaVM` function table."
const jni_invoke_slot = (
    AttachCurrentThread=4,
    GetEnv=6
)

# ORIGINAL (S13JPL1): C's `(*env)->f` and `(*jvm)->f`: `p` points at a pointer to the table (DIVERGES (1)).
"The function in `slot` of the table of the `JNIEnv *` or `JavaVM *` `p`."
function jni_function(p::Ptr{Cvoid}, slot::Int)::Ptr{Cvoid}
    table = unsafe_load(Ptr{Ptr{Ptr{Cvoid}}}(p))
    return unsafe_load(table, slot + 1)
end

# ORIGINAL: difference (7).
"The `ccall(f, R, (T, …), a, …)` given as a call during which another thread's garbage collection does not wait for this one."
macro jni_waits(call)
    f, R, types = call.args[2:4]
    args = call.args[5:end]
    (call.args[1] === :ccall && length(types.args) == length(args)) ||
        error("@jni_waits: a ccall with one type for each argument is expected")
    typed = [Expr(:(::), a, t) for (a, t) in zip(args, types.args)]
    return esc(:(@ccall gc_safe = true $(Expr(:$, f))($(typed...))::$R))
end

#                    ******************************
#                    *      COMMON FUNCTIONS      *
#                    ******************************

# PORT: jpl.c jni_env
# DIVERGES: (2), (5)
"The `JNIEnv *` of this thread, attaching it if need be; `C_NULL` on error. `jpl.jvm` must be set."
function jni_env(jpl::jpl_statics)::Ptr{Cvoid}
    env = Ref{Ptr{Cvoid}}(C_NULL)
    f = jni_function(jpl.jvm, jni_invoke_slot.GetEnv)
    rc = ccall(f, jint, (Ptr{Cvoid}, Ref{Ptr{Cvoid}}, jint), jpl.jvm, env, JNI_VERSION_1_2)
    rc == JNI_OK && return env[]
    if rc == JNI_EDETACHED
        g = jni_function(jpl.jvm, jni_invoke_slot.AttachCurrentThread)
        rc = @jni_waits ccall(
            g, jint, (Ptr{Cvoid}, Ref{Ptr{Cvoid}}, Ptr{Cvoid}), jpl.jvm, env, C_NULL
        )
        _note_c_stack_floor!()                          # the VM may have shortened the C stack
        return rc == 0 ? env[] : C_NULL
    end
    return C_NULL
end

# PORT: jpl.c JPL_C_LIB_VERSION_MAJOR
const JPL_C_LIB_VERSION_MAJOR = 7
# PORT: jpl.c JPL_C_LIB_VERSION_MINOR
const JPL_C_LIB_VERSION_MINOR = 6
# PORT: jpl.c JPL_C_LIB_VERSION_PATCH
const JPL_C_LIB_VERSION_PATCH = 1
# PORT: jpl.c JPL_C_LIB_VERSION_STATUS
const JPL_C_LIB_VERSION_STATUS = "stable"

# PORT: jpl.c jpl_c_lib_version
# DIVERGES: the text is made at each call where upstream keeps it in a static.
"This library's version, e.g. `7.6.1-stable`."
function jpl_c_lib_version()::String
    return string(
        JPL_C_LIB_VERSION_MAJOR, ".", JPL_C_LIB_VERSION_MINOR, ".", JPL_C_LIB_VERSION_PATCH,
        "-",
        JPL_C_LIB_VERSION_STATUS
    )
end

# PORT: jpl.c jpl_c_lib_version_1_plc
# DIVERGES: (4)
"`jpl_c_lib_version(-Version)`: this library's version as an atom."
function jpl_c_lib_version_1_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return PL_unify_atom_chars(ld, PL__t0, codeunits(jpl_c_lib_version())) ? FTRUE : FFALSE
end

# PORT: jpl.c jpl_c_lib_version_4_plc
# DIVERGES: (4)
"`jpl_c_lib_version(-Major, -Minor, -Patch, -Status)`."
function jpl_c_lib_version_4_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ok =
        PL_unify_integer(ld, PL__t0, JPL_C_LIB_VERSION_MAJOR) &&
        PL_unify_integer(ld, PL__t0 + 1, JPL_C_LIB_VERSION_MINOR) &&
        PL_unify_integer(ld, PL__t0 + 2, JPL_C_LIB_VERSION_PATCH) &&
        PL_unify_atom_chars(ld, PL__t0 + 3, codeunits(JPL_C_LIB_VERSION_STATUS))
    return ok ? FTRUE : FFALSE
end
