# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL7 (packages/jpl/src/main/c/jpl.c, lines 2631-2856): jni_func_3_plc and jni_func_4_plc.
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JVM is reached by `ccall` through the function table of its `JNIEnv`.
# (2) the fixed-arity predicates use the varargs convention; a C out-argument of a `jni_term_to_*` is the value
#     answered, `nothing` where the C answers FALSE.
# (3) NOT RUN: no test of this library has been run.

# PORT: jpl.c jni_func_3_plc
# DIVERGES: (1), (2)
"`jni_func(+N, +Arg1, +Arg2, +Arg3, -Result)`: the JNI function with index `N`, of three arguments."
function jni_func_3_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = ld.GD.jpl
    tn, ta1, ta2, ta3, tr = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, tn)
    n === nothing && return FFALSE
    jvp3 = Ptr{jvalue}(C_NULL)                 # if this is given a buffer, it will be freed after the call
    r = false                                  # Prolog exit/fail outcome

    if n == 30
        r =
            (jc1 = jni_term_to_non_array_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jobject_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.NewObjectA), jobject,
                        (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr,
                env
            )
    elseif n == 33
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (ch2 = jni_term_to_charP(jpl, ld, ta2)) !== nothing &&
            (ch3 = jni_term_to_charP(jpl, ld, ta3)) !== nothing &&
            jni_jmethodID_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.GetMethodID), jobject,
                        (Ptr{Cvoid}, jobject, Cstring, Cstring),
                        env, jc1, String(ch2), String(ch3)
                    )
                ),
                tr
            )
    elseif n == 36
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jobject_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallObjectMethodA),
                        jobject, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr,
                env
            )
    elseif n == 39
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jboolean_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallBooleanMethodA),
                        jboolean, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 42
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jbyte_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallByteMethodA), jbyte,
                        (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 45
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jchar_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallCharMethodA), jchar,
                        (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 48
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jshort_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallShortMethodA),
                        jshort, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 51
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jint_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallIntMethodA), jint,
                        (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 54
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jlong_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallLongMethodA), jlong,
                        (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 57
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jfloat_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallFloatMethodA),
                        jfloat, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 60
        r =
            (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jdouble_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallDoubleMethodA),
                        jdouble, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jo1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 94
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (ch2 = jni_term_to_charP(jpl, ld, ta2)) !== nothing &&
            (ch3 = jni_term_to_charP(jpl, ld, ta3)) !== nothing &&
            jni_jfieldID_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.GetFieldID), jobject,
                        (Ptr{Cvoid}, jobject, Cstring, Cstring),
                        env, jc1, String(ch2), String(ch3)
                    )
                ),
                tr
            )
    elseif n == 113
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (ch2 = jni_term_to_charP(jpl, ld, ta2)) !== nothing &&
            (ch3 = jni_term_to_charP(jpl, ld, ta3)) !== nothing &&
            jni_jmethodID_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.GetStaticMethodID), jobject,
                        (Ptr{Cvoid}, jobject, Cstring, Cstring),
                        env, jc1, String(ch2), String(ch3)
                    )
                ),
                tr
            )
    elseif n == 116
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jobject_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticObjectMethodA),
                        jobject, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr,
                env
            )
    elseif n == 119
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jboolean_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticBooleanMethodA),
                        jboolean, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 122
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jbyte_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticByteMethodA),
                        jbyte, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 125
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jchar_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticCharMethodA),
                        jchar, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 128
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jshort_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticShortMethodA),
                        jshort, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 131
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jint_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticIntMethodA),
                        jint, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 134
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jlong_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticLongMethodA),
                        jlong, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 137
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jfloat_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticFloatMethodA),
                        jfloat, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 140
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (jmi2 = jni_term_to_jmethodID(jpl, ld, ta2)) !== nothing &&
            (p = jni_term_to_pointer(jpl, ld, ta3)) !== nothing &&
            (jvp3=Ptr{jvalue}(p); true) &&
            jni_jdouble_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.CallStaticDoubleMethodA),
                        jdouble, (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
                        env, jc1, jmi2, jvp3
                    )
                ),
                tr
            )
    elseif n == 144
        r =
            (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
            (ch2 = jni_term_to_charP(jpl, ld, ta2)) !== nothing &&
            (ch3 = jni_term_to_charP(jpl, ld, ta3)) !== nothing &&
            jni_jfieldID_to_term(
                jpl, ld,
                @jni_waits(
                    ccall(
                        jni_function(env, jni_env_slot.GetStaticFieldID), jobject,
                        (Ptr{Cvoid}, jobject, Cstring, Cstring),
                        env, jc1, String(ch2), String(ch3)
                    )
                ),
                tr
            )
    elseif n == 172
        r =
            (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing &&
            (c2 = jni_term_to_jclass(jpl, ld, ta2, env)) !== nothing &&
            (jo3 = jni_term_to_ref(jpl, ld, ta3, env)) !== nothing &&
            jni_jobject_to_term(
                jpl, ld,
                ccall(
                    jni_function(env, jni_env_slot.NewObjectArray), jobject,
                    (Ptr{Cvoid}, jsize, jobject, jobject),
                    env, js1, c2, jo3
                ), tr, env
            )
    else
        return FFALSE                                   # oughta throw exception (design-time error :-)
    end

    jvp3 == C_NULL || Libc.free(jvp3)
    return jni_check_exception(jpl, ld, env) && r ? FTRUE : FFALSE
end

# PORT: jpl.c jni_func_4_plc
# DIVERGES: (2); upstream's switch has no case, so what follows it is never reached and is not written.
"`jni_func(+N, +Arg1, +Arg2, +Arg3, +Arg4, -Result)`: no JNI function takes four arguments here; fails."
function jni_func_4_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = ld.GD.jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    PL_get_integer(ld, PL__t0) === nothing && return FFALSE
    return FFALSE                              # oughta throw exception (design-time error :-)
end
