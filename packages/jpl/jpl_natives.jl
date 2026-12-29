# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL9 (packages/jpl/src/main/c/jpl.c, lines 3211-3584): the initialisation natives of org.jpl7.fli.Prolog, the
# holder getters and setters, and the table of the natives with the function that registers it.
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled, so no symbol is found by name: the natives are `@cfunction` entries that
#     `jpl_register_natives` hands to `RegisterNatives`.
# (2) an entry finds the database in `jpl_native_state` and the engine of the calling thread with `GET_LD`; `halt`
#     from a thread with no engine throws a JPLException.
# (3) no Julia exception crosses into Java: it becomes a JPLException and the entry returns zero.
# (4) a C out-parameter is returned: a getter answers `(found, value)`.
# (5) `uintptr_t` is held as `jpl_pointer`; the 64-bit branches are the ones followed.
# (6) NOT RUN: no test of this file has been run.

#                    ******************************
#                    *       JAVA UTILITIES       *
#                    ******************************

# PORT: jpl.c getLongValue
# DIVERGES: (1), (4)
"The `.value` of a `LongHolder`, and whether the holder is not null."
function getLongValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject
)::Tuple{Bool, jlong}
    jlong_holder == C_NULL && return (false, jlong(0))
    lv = ccall(
        jni_function(env, jni_env_slot.GetLongField), jlong, (Ptr{Cvoid}, jobject, jobject),
        env, jlong_holder, jpl.jLongHolderValue_f
    )
    return (true, lv)
end

# PORT: jpl.c getUIntPtrValue
# DIVERGES: (4), (5)
"`getLongValue` as a pointer-sized integer; 0 for a null holder."
function getUIntPtrValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject
)::Tuple{Bool, jpl_pointer}
    found, lv = getLongValue(jpl, env, jlong_holder)
    return (found, lv % jpl_pointer)
end

# PORT: jpl.c getTermValue
"The `term_t` of a holder."
function getTermValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject
)::Tuple{Bool, jpl_pointer}
    return getUIntPtrValue(jpl, env, jlong_holder)
end

# PORT: jpl.c getAtomValue
"The `atom_t` of a holder."
function getAtomValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject
)::Tuple{Bool, jpl_pointer}
    return getUIntPtrValue(jpl, env, jlong_holder)
end

# PORT: jpl.c getFunctorValue
"The `functor_t` of a holder."
function getFunctorValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject
)::Tuple{Bool, jpl_pointer}
    return getUIntPtrValue(jpl, env, jlong_holder)
end

# PORT: jpl.c getQIDValue
"The `qid_t` of a holder."
function getQIDValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject
)::Tuple{Bool, jpl_pointer}
    return getUIntPtrValue(jpl, env, jlong_holder)
end

# PORT: jpl.c getFIDValue
"The `fid_t` of a holder."
function getFIDValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject
)::Tuple{Bool, jpl_pointer}
    return getUIntPtrValue(jpl, env, jlong_holder)
end

# PORT: jpl.c getPointerValue
# DIVERGES: (4), (5)
"The `.value` of a `PointerHolder`, and whether the holder is not null; 0 for a null holder."
function getPointerValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jpointer_holder::jobject
)::Tuple{Bool, jpl_pointer}
    jpointer_holder == C_NULL && return (false, jpl_pointer(0))
    pv = ccall(
        jni_function(env, jni_env_slot.GetLongField), jlong, (Ptr{Cvoid}, jobject, jobject),
        env, jpointer_holder, jpl.jPointerHolderValue_f
    )
    return (true, pv % jpl_pointer)
end

# PORT: jpl.c setPointerValue
"Store `pv` in a `PointerHolder`; false for a null holder."
function setPointerValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jpointer_holder::jobject, pv::Integer
)::Bool
    jpointer_holder == C_NULL && return false
    ccall(
        jni_function(env, jni_env_slot.SetLongField), Cvoid,
        (Ptr{Cvoid}, jobject, jobject, jlong),
        env, jpointer_holder, jpl.jPointerHolderValue_f, pv % jlong
    )
    return true
end

# PORT: jpl.c setIntValue
"Store `iv` in an `IntHolder`; false for a null holder."
function setIntValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jint_holder::jobject, iv::Integer
)::Bool
    jint_holder == C_NULL && return false
    ccall(
        jni_function(env, jni_env_slot.SetIntField), Cvoid,
        (Ptr{Cvoid}, jobject, jobject, jint),
        env, jint_holder, jpl.jIntHolderValue_f, iv % jint
    )
    return true
end

# PORT: jpl.c setLongValue
"Store `lv` in a `LongHolder`; false for a null holder."
function setLongValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject, lv::jlong
)::Bool
    jlong_holder == C_NULL && return false
    ccall(
        jni_function(env, jni_env_slot.SetLongField), Cvoid,
        (Ptr{Cvoid}, jobject, jobject, jlong),
        env, jlong_holder, jpl.jLongHolderValue_f, lv
    )
    return true
end

# PORT: jpl.c setUIntPtrValue
# DIVERGES: (5)
"Store a pointer-sized integer in a `LongHolder`; false for a null holder."
function setUIntPtrValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jlong_holder::jobject, iv::Integer
)::Bool
    return setLongValue(jpl, env, jlong_holder, iv % jlong)
end

# PORT: jpl.c setDoubleValue
"Store `dv` in a `DoubleHolder`; false for a null holder."
function setDoubleValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jdouble_holder::jobject, dv::jdouble
)::Bool
    jdouble_holder == C_NULL && return false
    ccall(
        jni_function(env, jni_env_slot.SetDoubleField), Cvoid,
        (Ptr{Cvoid}, jobject, jobject, jdouble),
        env, jdouble_holder, jpl.jDoubleHolderValue_f, dv
    )
    return true
end

# PORT: jpl.c setStringValue
"Store the Java string `sv` in a `StringHolder`; false for a null holder."
function setStringValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jstring_holder::jobject, sv::jobject
)::Bool
    jstring_holder == C_NULL && return false
    ccall(
        jni_function(env, jni_env_slot.SetObjectField), Cvoid,
        (Ptr{Cvoid}, jobject, jobject, jobject),
        env, jstring_holder, jpl.jStringHolderValue_f, sv
    )
    return true
end

# PORT: jpl.c setObjectValue
"Store `ref` in an `ObjectHolder`; false for a null holder."
function setObjectValue(
    jpl::jpl_statics, env::Ptr{Cvoid}, jobject_holder::jobject, ref::jobject
)::Bool
    jobject_holder == C_NULL && return false
    ccall(
        jni_function(env, jni_env_slot.SetObjectField), Cvoid,
        (Ptr{Cvoid}, jobject, jobject, jobject),
        env, jobject_holder, jpl.jObjectHolderValue_f, ref
    )
    return true
end

#                    ******************************
#                    *       ENTRIES (JAVA)       *
#                    ******************************

# ORIGINAL (S13JPL9, S13JPL12): difference 2; a `JNIEnv` carries no database. One per process, as the JVM is.
"What the `@cfunction` entries of org.jpl7.fli.Prolog work with."
mutable struct jpl_native_state_t
    ldmain::Union{Nothing, AbstractLocalData}   # the main engine, set by `jpl_register_natives`
    const handles::Vector{Union{AbstractLocalData, module_t, procedure}}    # what a Java `PointerHolder` holds
    const lock::ReentrantLock
end

# ORIGINAL (S13JPL9): the one instance of the state.
const jpl_native_state = jpl_native_state_t(
    nothing, Union{AbstractLocalData, module_t, procedure}[], ReentrantLock()
)

# ORIGINAL (S13JPL12): C's macro takes `env` only; the engine it needs for the database is decided here, once.
# The call is dynamic: the field has no term type, and inference would go through the whole kernel a second time without it.
"`jpl_ensure_pvm_init` for a native: with the main engine; false before the natives are registered."
function jpl_ensure_pvm_init(jpl::jpl_statics, env::Ptr{Cvoid})::Bool
    jpl.jpl_status == JPL_INIT_OK && return true
    ldmain = jpl_native_state.ldmain
    return ldmain !== nothing &&
           Base.invokelatest(jpl_ensure_pvm_init, jpl, ldmain, env)::Bool
end

# ORIGINAL (S13JPL12): as above, for `jpl_test_pvm_init`.
"`jpl_test_pvm_init` for a native: with the main engine."
function jpl_test_pvm_init(jpl::jpl_statics, env::Ptr{Cvoid})::Bool
    jpl.jpl_status == JPL_INIT_OK && return true
    ldmain = jpl_native_state.ldmain
    return ldmain !== nothing &&
           Base.invokelatest(jpl_test_pvm_init, jpl, ldmain, env)::Bool
end

# ORIGINAL (S13JPL12): as above, for `jpl_do_pvm_init`.
"`jpl_do_pvm_init` for a native: with the main engine."
function jpl_do_pvm_init(jpl::jpl_statics, env::Ptr{Cvoid})::Bool
    ldmain = jpl_native_state.ldmain
    return ldmain !== nothing &&
           Base.invokelatest(jpl_do_pvm_init, jpl, ldmain, env)::Bool
end

# ORIGINAL (S13JPL9): difference 3.
"Run `f(ldmain)` for an entry; `onfail` with a JPLException pending when it throws."
function _jpl_native(f::F, env::Ptr{Cvoid}, onfail::R)::R where {F, R}
    ldmain = jpl_native_state.ldmain
    ldmain === nothing && return onfail
    try
        return Base.invokelatest(f, ldmain)::R
    catch err
        text = Base.invokelatest(sprint, showerror, err)::String
        Base.invokelatest(_jpl_raise, ldmain, env, text)::Nothing
        return onfail
    end
end

# ORIGINAL (S13CIFIX6): the barrier that gives `ldmain` its term type, for `_jpl_native`.
"Leave a JPLException with `text` pending, if its class has been found."
function _jpl_raise(
    ldmain::PL_local_data{T}, env::Ptr{Cvoid}, text::String
)::Nothing where {T}
    jpl = _query_gd(ldmain).jpl
    jpl.jJPLException_c == C_NULL && return nothing                 # no class to raise yet
    return _jpl_throw_new(jpl, env, text)
end

# ORIGINAL (S13JPL9): difference 2.
"Call `f(ld)` with the engine of the calling thread in the database of `ldmain`; throws when it has none."
function _jpl_with_engine(f::F, ldmain::PL_local_data{T}) where {F, T}
    ld = GET_LD(_query_gd(ldmain))
    ld === nothing && error("No Prolog engine is attached to this thread")
    return f(ld)
end

#                    ******************************
#                    *   INITIALISATION NATIVES   *
#                    ******************************

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1default_1init_1args
# DIVERGES: (1)
"The default init args as a `String[]`; null once the Prolog VM is initialised."
function Java_org_jpl7_fli_Prolog_get_1default_1init_1args(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject
)::jobject
    jpl_ensure_jpl_init(jpl, env) || return C_NULL
    if jpl.jpl_status == JPL_INIT_JPL_FAILED || jpl.jpl_status == JPL_INIT_PVM_FAILED
        _jpl_throw_new(
            jpl, env,
            "org.jpl7.fli.Prolog.set_default_init_args(): initialisation has already failed"
        )
        return C_NULL
    end
    return jpl_test_pvm_init(jpl, env) ? C_NULL : jpl.pvm_dia
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_set_1default_1init_1args
# DIVERGES: (1)
"Set the default init args; false once the Prolog VM is initialised."
function Java_org_jpl7_fli_Prolog_set_1default_1init_1args(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject, jargs::jobject
)::jboolean
    jpl_ensure_jpl_init(jpl, env) || return jboolean(0)
    if jargs == C_NULL
        _jpl_throw_new(
            jpl, env, "org.jpl7.fli.Prolog.set_default_init_args() called with NULL arg"
        )
        return jboolean(0)
    end
    if jpl.jpl_status == JPL_INIT_JPL_FAILED || jpl.jpl_status == JPL_INIT_PVM_FAILED
        _jpl_throw_new(
            jpl, env,
            "org.jpl7.fli.Prolog.set_default_init_args(): initialisation has already failed"
        )
        return jboolean(0)
    end
    jpl_test_pvm_init(jpl, env) && return jboolean(0)
    jpl.pvm_dia = ccall(
        jni_function(env, jni_env_slot.NewGlobalRef), jobject, (Ptr{Cvoid}, jobject), env,
        jargs
    )
    return jboolean(1)
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1actual_1init_1args
# DIVERGES: (1)
"The actual init args as a `String[]`; null while the Prolog VM is not initialised."
function Java_org_jpl7_fli_Prolog_get_1actual_1init_1args(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject
)::jobject
    jpl_ensure_jpl_init(jpl, env) || return C_NULL
    if jpl.jpl_status == JPL_INIT_JPL_FAILED || jpl.jpl_status == JPL_INIT_PVM_FAILED
        _jpl_throw_new(
            jpl, env,
            "org.jpl7.fli.Prolog.get_actual_init_args(): initialisation has already failed"
        )
        return C_NULL
    end
    return jpl_test_pvm_init(jpl, env) ? jpl.pvm_aia : C_NULL
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_initialise
# DIVERGES: (1)
"Initialise the Prolog VM; false when it already is."
function Java_org_jpl7_fli_Prolog_initialise(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject
)::jboolean
    jpl_ensure_jpl_init(jpl, env) || return jboolean(0)
    if jpl.jpl_status == JPL_INIT_JPL_FAILED || jpl.jpl_status == JPL_INIT_PVM_FAILED
        _jpl_throw_new(
            jpl, env, "org.jpl7.fli.Prolog.initialise(): initialisation has already failed"
        )
        return jboolean(0)
    end
    jpl_test_pvm_init(jpl, env) && return jboolean(0)
    jpl_do_pvm_init(jpl, env)
    return jboolean(jpl_test_pvm_init(jpl, env))
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_halt
# DIVERGES: (1), (2)
"Halt Prolog with `jstatus`."
function Java_org_jpl7_fli_Prolog_halt(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, jProlog::jobject, jstatus::jint
)::Nothing where {T}
    jpl_ensure_pvm_init(jpl, env)
    PL_halt(_query_gd(ld), ld, Int(jstatus))
    return nothing
end

# ORIGINAL (S13JPL9): difference 1; the entry of `Prolog.get_default_init_args`.
function _jpl_get_default_init_args_entry(env::Ptr{Cvoid}, jProlog::jobject)::jobject
    return _jpl_native(env, C_NULL) do ldmain
        Java_org_jpl7_fli_Prolog_get_1default_1init_1args(
            _query_gd(ldmain).jpl, env, jProlog
        )
    end
end

# ORIGINAL (S13JPL9): difference 1; the entry of `Prolog.set_default_init_args`.
function _jpl_set_default_init_args_entry(
    env::Ptr{Cvoid}, jProlog::jobject, jargs::jobject
)::jboolean
    return _jpl_native(env, jboolean(0)) do ldmain
        Java_org_jpl7_fli_Prolog_set_1default_1init_1args(
            _query_gd(ldmain).jpl, env, jProlog, jargs
        )
    end
end

# ORIGINAL (S13JPL9): difference 1; the entry of `Prolog.get_actual_init_args`.
function _jpl_get_actual_init_args_entry(env::Ptr{Cvoid}, jProlog::jobject)::jobject
    return _jpl_native(env, C_NULL) do ldmain
        Java_org_jpl7_fli_Prolog_get_1actual_1init_1args(
            _query_gd(ldmain).jpl, env, jProlog
        )
    end
end

# ORIGINAL (S13JPL9): difference 1; the entry of `Prolog.initialise`.
function _jpl_initialise_entry(env::Ptr{Cvoid}, jProlog::jobject)::jboolean
    return _jpl_native(env, jboolean(0)) do ldmain
        Java_org_jpl7_fli_Prolog_initialise(_query_gd(ldmain).jpl, env, jProlog)
    end
end

# ORIGINAL (S13JPL9): difference 1; the entry of `Prolog.halt`.
function _jpl_halt_entry(env::Ptr{Cvoid}, jProlog::jobject, jstatus::jint)::Cvoid
    _jpl_native(env, nothing) do ldmain
        _jpl_with_engine(
            ld ->
                Java_org_jpl7_fli_Prolog_halt(_query_gd(ld).jpl, ld, env, jProlog, jstatus),
            ldmain
        )
    end
    return nothing
end

#                    ******************************
#                    *        REGISTRATION        *
#                    ******************************

# ORIGINAL (S13JPL9): difference 1; <jni.h> `JNINativeMethod`.
struct JNINativeMethod
    name::Cstring
    signature::Cstring
    fnPtr::Ptr{Cvoid}
end

# ORIGINAL (S13JPL9): difference 1; the ONE table of the natives of org.jpl7.fli.Prolog.
"`(Java name, JNI signature, entry)` of every registered native."
function jpl_native_methods()::Vector{Tuple{String, String, Ptr{Cvoid}}}
    rows = Tuple{String, String, Ptr{Cvoid}}[
        # initialisation natives (S13JPL9)
        (
            "get_default_init_args", "()[Ljava/lang/String;",
            @cfunction(_jpl_get_default_init_args_entry, jobject, (Ptr{Cvoid}, jobject))
        ),
        (
            "set_default_init_args", "([Ljava/lang/String;)Z",
            @cfunction(
                _jpl_set_default_init_args_entry, jboolean, (Ptr{Cvoid}, jobject, jobject)
            )
        ),
        (
            "get_actual_init_args", "()[Ljava/lang/String;",
            @cfunction(_jpl_get_actual_init_args_entry, jobject, (Ptr{Cvoid}, jobject))
        ),
        (
            "initialise",
            "()Z",
            @cfunction(_jpl_initialise_entry, jboolean, (Ptr{Cvoid}, jobject))
        ),
        ("halt", "(I)V", @cfunction(_jpl_halt_entry, Cvoid, (Ptr{Cvoid}, jobject, jint)))
    ]
    for (name, signature, pointer_of) in (jpl_fli_natives..., jpl_pool_natives...)
        push!(rows, (name, signature, Base.invokelatest(pointer_of)::Ptr{Cvoid}))
    end
    return rows
end

# ORIGINAL (S13JPL9): difference 1.
"Register `jpl_native_methods()` on org.jpl7.fli.Prolog and remember `ld` for the entries; false when it fails."
function jpl_register_natives(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Bool where {T}
    jpl_native_state.ldmain = ld
    cls = @jni_waits ccall(
        jni_function(env, jni_env_slot.FindClass), jobject, (Ptr{Cvoid}, Cstring), env,
        "org/jpl7/fli/Prolog"
    )
    cls == C_NULL && return false
    table = jpl_native_methods()
    GC.@preserve table begin
        methods = JNINativeMethod[
            JNINativeMethod(
                Base.unsafe_convert(Cstring, name), Base.unsafe_convert(Cstring, signature),
                fnPtr
            ) for (name, signature, fnPtr) in table
        ]
        rc = ccall(
            jni_function(env, jni_env_slot.RegisterNatives), jint,
            (Ptr{Cvoid}, jobject, Ptr{JNINativeMethod}, jint), env, cls, methods,
            length(methods) % jint
        )
    end
    return rc == 0
end
