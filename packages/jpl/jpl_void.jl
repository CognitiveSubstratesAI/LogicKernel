# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ f225c2a78bc6
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL6 (packages/jpl/src/main/c/jpl.c, lines 2101-2395): `jni_void_3_plc` and `jni_void_4_plc`. The case number of
# each branch is the slot of the JNI function it calls (jpl.jl `jni_env_slot`).
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JNI functions are reached by `ccall` through the `JNIEnv` function table.
# (2) a converter that writes through a pointer returns the value, or `nothing` where it fails; `jni_ensure_jvm`
#     returns the `JNIEnv *` it sets upstream, `C_NULL` where it is false.
# (3) NOT RUN: no test of these predicates has been run.
# (4) the fixed-arity predicates use the varargs convention.

# PORT: jpl.c jni_void_3_plc
# DIVERGES: (1), (2), (4)
"`jni_void(+N, +A1, +A2, +A3)`: the `void` JNI function numbered `N` (its slot in the `JNIEnv` table) (jpl.c:2101-2249)."
function jni_void_3_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tn = PL__t0
    ta1 = PL__t0 + 1
    ta2 = PL__t0 + 2
    ta3 = PL__t0 + 3
    jpl = _query_gd(ld).jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, tn)
    n === nothing && return FFALSE
    r = false                                               # Prolog exit/fail outcome
    jvp3 = Ptr{jvalue}(C_NULL)                              # a buffer to be freed after the call
    if n == 63
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
                (p3 = jni_term_to_pointer(jpl, ld, ta3)) !== nothing
            jvp3 = p3
            ccall(
                jni_function(env, jni_env_slot.CallVoidMethodA), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{jvalue}),
                env, jo1, jmi2, jvp3
            )
            r = true
        end
    elseif n == 104
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jo3 = jni_term_to_ref(jpl, ld, ta3, env)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetObjectField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2, jo3
            )
            r = true
        end
    elseif n == 105
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jz3 = jni_term_to_jboolean(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetBooleanField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jboolean),
                env, jo1, jfi2, jz3
            )
            r = true
        end
    elseif n == 106
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jb3 = jni_term_to_jbyte(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetByteField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jbyte),
                env, jo1, jfi2, jb3
            )
            r = true
        end
    elseif n == 107
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jc3 = jni_term_to_jchar(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetCharField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jchar),
                env, jo1, jfi2, jc3
            )
            r = true
        end
    elseif n == 108
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jshort(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetShortField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jshort),
                env, jo1, jfi2, js3
            )
            r = true
        end
    elseif n == 109
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (ji3 = jni_term_to_jint(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetIntField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jint),
                env, jo1, jfi2, ji3
            )
            r = true
        end
    elseif n == 110
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jl3 = jni_term_to_jlong(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetLongField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jlong),
                env, jo1, jfi2, jl3
            )
            r = true
        end
    elseif n == 111
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jf3 = jni_term_to_jfloat(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetFloatField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jfloat),
                env, jo1, jfi2, jf3
            )
            r = true
        end
    elseif n == 112
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jd3 = jni_term_to_jdouble(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetDoubleField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jdouble),
                env, jo1, jfi2, jd3
            )
            r = true
        end
    elseif n == 143
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
                (p3 = jni_term_to_pointer(jpl, ld, ta3)) !== nothing
            jvp3 = p3
            ccall(
                jni_function(env, jni_env_slot.CallStaticVoidMethodA), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{jvalue}),
                env, jc1, jmi2, jvp3
            )
            r = true
        end
    elseif n == 154
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jo3 = jni_term_to_ref(jpl, ld, ta3, env)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticObjectField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2, jo3
            )
            r = true
        end
    elseif n == 155
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jz3 = jni_term_to_jboolean(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticBooleanField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jboolean),
                env, jc1, jfi2, jz3
            )
            r = true
        end
    elseif n == 156
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jb3 = jni_term_to_jbyte(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticByteField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jbyte),
                env, jc1, jfi2, jb3
            )
            r = true
        end
    elseif n == 157
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jc3 = jni_term_to_jchar(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticCharField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jchar),
                env, jc1, jfi2, jc3
            )
            r = true
        end
    elseif n == 158
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jshort(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticShortField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jshort),
                env, jc1, jfi2, js3
            )
            r = true
        end
    elseif n == 159
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (ji3 = jni_term_to_jint(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticIntField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jint),
                env, jc1, jfi2, ji3
            )
            r = true
        end
    elseif n == 160
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jl3 = jni_term_to_jlong(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticLongField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jlong),
                env, jc1, jfi2, jl3
            )
            r = true
        end
    elseif n == 161
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jf3 = jni_term_to_jfloat(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticFloatField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jfloat),
                env, jc1, jfi2, jf3
            )
            r = true
        end
    elseif n == 162
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing &&
                (jd3 = jni_term_to_jdouble(jpl, ld, ta3)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetStaticDoubleField), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, jdouble),
                env, jc1, jfi2, jd3
            )
            r = true
        end
    elseif n == 174
        if (oa1 = jni_term_to_object_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (jo3 = jni_term_to_ref(jpl, ld, ta3, env)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetObjectArrayElement), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, Ptr{Cvoid}),
                env, oa1, js2, jo3
            )
            r = true
        end
    else
        return FFALSE                                       # oughta throw exception (design-time error :-)
    end
    jvp3 == C_NULL || Libc.free(jvp3)
    return jni_check_exception(jpl, ld, env) && r ? FTRUE : FFALSE
end

# PORT: jpl.c jni_void_4_plc
# DIVERGES: (1), (2), (4)
"`jni_void(+N, +A1, +A2, +A3, +A4)`: the `void` JNI function numbered `N` (its slot in the `JNIEnv` table) (jpl.c:2251-2394)."
function jni_void_4_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tn = PL__t0
    ta1 = PL__t0 + 1
    ta2 = PL__t0 + 2
    ta3 = PL__t0 + 3
    ta4 = PL__t0 + 4
    jpl = _query_gd(ld).jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, tn)
    n === nothing && return FFALSE
    r = false                                               # Prolog exit/fail outcome
    if n == 199
        if (za1 = jni_term_to_boolean_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jint(jpl, ld, ta3)) !== nothing &&
                (jzp4 = jni_term_to_jboolean_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetBooleanArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jint, Ptr{jboolean}),
                env, za1, js2, js3, jzp4
            )
            r = true
        end
    elseif n == 200
        if (ba1 = jni_term_to_byte_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jbp4 = jni_term_to_jbyte_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetByteArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jbyte}),
                env, ba1, js2, js3, jbp4
            )
            r = true
        end
    elseif n == 201
        if (ca1 = jni_term_to_char_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jcp4 = jni_term_to_jchar_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetCharArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jchar}),
                env, ca1, js2, js3, jcp4
            )
            r = true
        end
    elseif n == 202
        if (sa1 = jni_term_to_short_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jsp4 = jni_term_to_jshort_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetShortArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jshort}),
                env, sa1, js2, js3, jsp4
            )
            r = true
        end
    elseif n == 203
        if (ia1 = jni_term_to_int_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jip4 = jni_term_to_jint_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetIntArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jint}),
                env, ia1, js2, js3, jip4
            )
            r = true
        end
    elseif n == 204
        if (la1 = jni_term_to_long_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jlp4 = jni_term_to_jlong_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetLongArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jlong}),
                env, la1, js2, js3, jlp4
            )
            r = true
        end
    elseif n == 205
        if (fa1 = jni_term_to_float_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jfp4 = jni_term_to_jfloat_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetFloatArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jfloat}),
                env, fa1, js2, js3, jfp4
            )
            r = true
        end
    elseif n == 206
        if (da1 = jni_term_to_double_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jdp4 = jni_term_to_jdouble_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.GetDoubleArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jdouble}),
                env, da1, js2, js3, jdp4
            )
            r = true
        end
    elseif n == 207
        if (za1 = jni_term_to_boolean_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jzp4 = jni_term_to_jboolean_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetBooleanArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jboolean}),
                env, za1, js2, js3, jzp4
            )
            r = true
        end
    elseif n == 208
        if (ba1 = jni_term_to_byte_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jbp4 = jni_term_to_jbyte_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetByteArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jbyte}),
                env, ba1, js2, js3, jbp4
            )
            r = true
        end
    elseif n == 209
        if (ca1 = jni_term_to_char_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jcp4 = jni_term_to_jchar_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetCharArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jchar}),
                env, ca1, js2, js3, jcp4
            )
            r = true
        end
    elseif n == 210
        if (sa1 = jni_term_to_short_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jsp4 = jni_term_to_jshort_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetShortArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jshort}),
                env, sa1, js2, js3, jsp4
            )
            r = true
        end
    elseif n == 211
        if (ia1 = jni_term_to_int_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jip4 = jni_term_to_jint_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetIntArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jint}),
                env, ia1, js2, js3, jip4
            )
            r = true
        end
    elseif n == 212
        if (la1 = jni_term_to_long_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jlp4 = jni_term_to_jlong_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetLongArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jlong}),
                env, la1, js2, js3, jlp4
            )
            r = true
        end
    elseif n == 213
        if (fa1 = jni_term_to_float_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jfp4 = jni_term_to_jfloat_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetFloatArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jfloat}),
                env, fa1, js2, js3, jfp4
            )
            r = true
        end
    elseif n == 214
        if (da1 = jni_term_to_double_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing &&
                (js3 = jni_term_to_jsize(jpl, ld, ta3)) !== nothing &&
                (jdp4 = jni_term_to_jdouble_buf(jpl, ld, ta4)) !== nothing
            ccall(
                jni_function(env, jni_env_slot.SetDoubleArrayRegion), Cvoid,
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize, jsize, Ptr{jdouble}),
                env, da1, js2, js3, jdp4
            )
            r = true
        end
    else
        return FFALSE                                       # oughta throw exception (design-time error :-)
    end
    return jni_check_exception(jpl, ld, env) && r ? FTRUE : FFALSE
end
