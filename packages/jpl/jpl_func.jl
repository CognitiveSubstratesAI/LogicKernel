# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ f225c2a78bc6
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL6 (packages/jpl/src/main/c/jpl.c, lines 2396-2630): `jni_func_0_plc`, `jni_func_1_plc` and `jni_func_2_plc`.
# The case number of each branch is the slot of the JNI function it calls (jpl.jl `jni_env_slot`).
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JNI functions are reached by `ccall` through the `JNIEnv` function table.
# (2) a converter that writes through a pointer returns the value, or `nothing` where it fails; `jni_ensure_jvm`
#     returns the `JNIEnv *` it sets upstream, `C_NULL` where it is false.
# (3) NOT RUN: no test of these predicates has been run.
# (4) the fixed-arity predicates use the varargs convention.

# PORT: jpl.c jni_func_0_plc
# DIVERGES: (1), (2), (4)
"`jni_func(+N, -R)`: no JNI function of no argument is in the switch, so it fails (jpl.c:2396-2413)."
function jni_func_0_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tn = PL__t0
    jpl = _query_gd(ld).jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, tn)
    n === nothing && return FFALSE
    return FFALSE                                           # no case: oughta throw exception (design-time error)
end

# PORT: jpl.c jni_func_1_plc
# DIVERGES: (1), (2), (4)
"`jni_func(+N, +A1, -R)`: the JNI function numbered `N` (its slot in the `JNIEnv` table), its result unified with `R` (jpl.c:2415-2493)."
function jni_func_1_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tn = PL__t0
    ta1 = PL__t0 + 1
    tr = PL__t0 + 2
    jpl = _query_gd(ld).jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, tn)
    n === nothing && return FFALSE
    r = false                                               # Prolog exit/fail outcome
    if n == 6
        if (ch1 = jni_term_to_charP(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.FindClass), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{UInt8}),
                env, [ch1; 0x00]
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)   # *NOT* Unicode
        end
    elseif n == 10
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetSuperclass), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 31
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetObjectClass), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 171
        if (ja1 = jni_term_to_jarray(jpl, ld, ta1, env)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetArrayLength), jsize,
                (Ptr{Cvoid}, Ptr{Cvoid}),
                env, ja1
            )
            r = jni_jint_to_term(jpl, ld, x, tr)
        end
    elseif n == 175
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewBooleanArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 176
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewByteArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 177
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewCharArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 178
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewShortArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 179
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewIntArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 180
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewLongArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 181
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewFloatArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 182
        if (js1 = jni_term_to_non_neg_jsize(jpl, ld, ta1)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.NewDoubleArray), Ptr{Cvoid},
                (Ptr{Cvoid}, jsize),
                env, js1
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    else
        return FFALSE                                       # oughta throw exception (design-time error :-)
    end
    return jni_check_exception(jpl, ld, env) && r ? FTRUE : FFALSE
end

# PORT: jpl.c jni_func_2_plc
# DIVERGES: (1), (2), (4)
"`jni_func(+N, +A1, +A2, -R)`: the JNI function numbered `N` (its slot in the `JNIEnv` table), its result unified with `R` (jpl.c:2495-2628)."
function jni_func_2_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tn = PL__t0
    ta1 = PL__t0 + 1
    ta2 = PL__t0 + 2
    tr = PL__t0 + 3
    jpl = _query_gd(ld).jpl
    env = jni_ensure_jvm(jpl, ld)
    env == C_NULL && return FFALSE
    n = PL_get_integer(ld, tn)
    n === nothing && return FFALSE
    r = false                                               # Prolog exit/fail outcome
    if n == 11
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (c2 = jni_term_to_jclass(jpl, ld, ta2, env)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.IsAssignableFrom), jboolean,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, c2
            )
            r = jni_jboolean_to_term(jpl, ld, x, tr)
        end
    elseif n == 95
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetObjectField), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 96
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetBooleanField), jboolean,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jboolean_to_term(jpl, ld, x, tr)
        end
    elseif n == 97
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetByteField), jbyte,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jbyte_to_term(jpl, ld, x, tr)
        end
    elseif n == 98
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetCharField), jchar,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jchar_to_term(jpl, ld, x, tr)
        end
    elseif n == 99
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetShortField), jshort,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jshort_to_term(jpl, ld, x, tr)
        end
    elseif n == 100
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetIntField), jint,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jint_to_term(jpl, ld, x, tr)
        end
    elseif n == 101
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetLongField), jlong,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jlong_to_term(jpl, ld, x, tr)
        end
    elseif n == 102
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetFloatField), jfloat,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jfloat_to_term(jpl, ld, x, tr)
        end
    elseif n == 103
        if (jo1 = jni_term_to_jobject(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetDoubleField), jdouble,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jo1, jfi2
            )
            r = jni_jdouble_to_term(jpl, ld, x, tr)
        end
    elseif n == 145
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticObjectField), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    elseif n == 146
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticBooleanField), jboolean,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jboolean_to_term(jpl, ld, x, tr)
        end
    elseif n == 147
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticByteField), jbyte,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jbyte_to_term(jpl, ld, x, tr)
        end
    elseif n == 148
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticCharField), jchar,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jchar_to_term(jpl, ld, x, tr)
        end
    elseif n == 149
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticShortField), jshort,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jshort_to_term(jpl, ld, x, tr)
        end
    elseif n == 150
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticIntField), jint,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jint_to_term(jpl, ld, x, tr)
        end
    elseif n == 151
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticLongField), jlong,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jlong_to_term(jpl, ld, x, tr)
        end
    elseif n == 152
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticFloatField), jfloat,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jfloat_to_term(jpl, ld, x, tr)
        end
    elseif n == 153
        if (jc1 = jni_term_to_jclass(jpl, ld, ta1, env)) !== nothing &&
                (jfi2 = jni_term_to_jfieldID(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetStaticDoubleField), jdouble,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                env, jc1, jfi2
            )
            r = jni_jdouble_to_term(jpl, ld, x, tr)
        end
    elseif n == 173
        if (oa1 = jni_term_to_object_jarray(jpl, ld, ta1, env)) !== nothing &&
                (js2 = jni_term_to_jsize(jpl, ld, ta2)) !== nothing
            x = ccall(
                jni_function(env, jni_env_slot.GetObjectArrayElement), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, jsize),
                env, oa1, js2
            )
            r = jni_jobject_to_term(jpl, ld, x, tr, env)
        end
    else
        return FFALSE                                       # oughta throw exception (design-time error :-)
    end
    return jni_check_exception(jpl, ld, env) && r ? FTRUE : FFALSE
end
